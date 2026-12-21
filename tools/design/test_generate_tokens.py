#!/usr/bin/env python3
"""Tests for the design-token generator.

    python3 -m unittest tools/design/test_generate_tokens.py

Besides the generator itself, this checks that Theme.swift and Theme.kt
take their values from the generated DesignTokens, that no screen writes out a
colour that design/tokens.json already names, and that text and corners on the
screens use the text styles and radii (Theme.Typography, Theme.Radius).
"""
from __future__ import annotations

import re
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import generate_tokens as gen  # noqa: E402

ROOT = gen.ROOT
THEME_SWIFT = ROOT / "SlowDownRadijo" / "DesignSystem" / "Theme.swift"
THEME_KT = ROOT / "android" / "app" / "src" / "main" / "kotlin" / "cz" / "slowdownradijo" / "app" / "ui" / "theme" / "Theme.kt"


def theme_numbers(path: Path, block: str, suffix: str) -> dict[str, float]:
    text = path.read_text(encoding="utf-8")
    m = re.search(rf"(?:enum|object) {block} \{{(.*?)\}}", text, re.S)
    assert m, f"{block} not found in {path.name}"
    return {k: float(v) for k, v in re.findall(rf"(\w+)(?:: CGFloat)? = ([\d.]+){suffix}", m.group(1))}


class GeneratorTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tokens = gen.load()

    def test_generated_files_are_up_to_date(self):
        for path, text in gen.outputs(self.tokens).items():
            with self.subTest(path=path.name):
                self.assertTrue(path.exists(), f"{path} missing — run the generator")
                self.assertEqual(path.read_text(encoding="utf-8"), text, f"{path.name} is stale")

    def test_generation_is_deterministic(self):
        self.assertEqual(gen.outputs(self.tokens), gen.outputs(gen.load()))

    def test_every_semantic_color_resolves_in_both_modes(self):
        for key, t in self.tokens["semantic"]["color"].items():
            for mode in gen.MODES:
                with self.subTest(token=key, mode=mode):
                    hex_, alpha, _ = gen.resolve_color(self.tokens, t[mode])
                    self.assertRegex(hex_, r"^#[0-9A-F]{6}$")
                    self.assertTrue(0 < alpha <= 1)

    def test_code_names_are_unique(self):
        for section in ("color", "spacing", "radius", "layout", "opacity"):
            codes = [t["code"] for t in self.tokens["semantic"][section].values()]
            self.assertEqual(len(codes), len(set(codes)), section)

    def test_numbers_and_text_sizes_resolve(self):
        for section in ("spacing", "radius", "layout"):
            for key, t in self.tokens["semantic"][section].items():
                self.assertGreater(gen.resolve_number(self.tokens, t["value"]), 0, key)
        for key, s in self.tokens["typography"]["styles"].items():
            self.assertIn(s["weight"], self.tokens["typography"]["fonts"], key)
            self.assertGreater(gen.resolve_number(self.tokens, s["size"]), 0, key)

    def test_unknown_reference_fails_loudly(self):
        with self.assertRaises(KeyError):
            gen.resolve_color(self.tokens, "purple.123")

    def test_camel_names(self):
        self.assertEqual(gen.camel("purple.950"), "purple950")
        self.assertEqual(gen.camel("red.onAir"), "redOnAir")
        self.assertEqual(gen.camel("white"), "white")


SCREENS = (
    (ROOT / "SlowDownRadijo", "*.swift", r"Color\(hex: 0x([0-9A-Fa-f]{6})", "DesignSystem"),
    (ROOT / "android" / "app" / "src" / "main" / "kotlin", "*.kt", r"Color\(0xFF([0-9A-Fa-f]{6})\)", "ui/theme"),
)


class ThemeUsesTokensTests(unittest.TestCase):
    """Theme.swift and Theme.kt read design/tokens.json (through DesignTokens),
    and no screen writes out a colour that has a token."""

    @classmethod
    def setUpClass(cls):
        cls.tokens = gen.load()
        cls.codes = {t["code"] for t in cls.tokens["semantic"]["color"].values()}
        cls.dark = {gen.resolve_color(cls.tokens, t["dark"])[0]: t["code"]
                    for t in cls.tokens["semantic"]["color"].values()
                    if gen.resolve_color(cls.tokens, t["dark"])[1] == 1}

    def test_theme_has_no_written_out_colours(self):
        self.assertNotRegex(THEME_SWIFT.read_text(encoding="utf-8"), r"Color\(hex:")
        self.assertNotRegex(THEME_KT.read_text(encoding="utf-8"), r"Color\(0x")

    def test_theme_colours_are_tokens(self):
        for path, pattern in ((THEME_SWIFT, r"static let (\w+) = colors\.(\w+)"),
                              (THEME_KT, r"val (\w+) = colors\.(\w+)")):
            pairs = re.findall(pattern, path.read_text(encoding="utf-8"))
            self.assertGreaterEqual(len(pairs), 25, path.name)
            for name, code in pairs:
                with self.subTest(file=path.name, colour=name):
                    self.assertEqual(name, code)
                    self.assertIn(code, self.codes)

    def test_screens_use_tokens_for_token_colours(self):
        for root, glob, pattern, skip in SCREENS:
            for path in root.rglob(glob):
                if skip in path.as_posix():
                    continue
                for hex_ in re.findall(pattern, path.read_text(encoding="utf-8")):
                    key = "#" + hex_.upper()
                    with self.subTest(file=path.relative_to(ROOT).as_posix(), colour=key):
                        self.assertNotIn(key, self.dark, f"use Theme.{self.dark.get(key)}")

    def test_spacing_and_radius_come_from_tokens(self):
        for path in (THEME_SWIFT, THEME_KT):
            text = path.read_text(encoding="utf-8")
            for block in ("Spacing", "Radius"):
                with self.subTest(file=path.name, block=block):
                    body = re.search(rf"(?:enum|object) {block} \{{(.*?)\}}", text, re.S).group(1)
                    self.assertNotRegex(body, r"= [\d.]+(\.dp)?\s*$")
                    self.assertIn(f"DesignTokens.{block}.", body)

    def test_text_styles_come_from_tokens(self):
        styles = self.tokens["typography"]["styles"]
        for path, pattern in ((THEME_SWIFT, r"static let (\w+) = DesignTokens\.Typography\.(heading|copy)(\w+)\.font"),
                              (THEME_KT, r"val (\w+) = manrope\(DesignTokens\.Typography\.(heading|copy)(\w+)\)")):
            found = re.findall(pattern, path.read_text(encoding="utf-8"))
            self.assertGreaterEqual(len(found), 9, path.name)
            for member, group, style in found:
                with self.subTest(file=path.name, style=member):
                    self.assertEqual(member, style[:1].lower() + style[1:])
                    self.assertIn(f"{group.capitalize()}/{style}", styles)

    def test_layout_column_and_mac_scale(self):
        sem = self.tokens["semantic"]["layout"]
        self.assertIn("DesignTokens.Layout.contentColumnWidthMac", THEME_SWIFT.read_text(encoding="utf-8"))
        self.assertEqual(sem["layout/content-column"]["value"], 640)
        self.assertEqual(sem["layout/content-column-mac"]["value"], 720)
        self.assertEqual(self.tokens["typography"]["macScale"], 1.15)


IOS = ROOT / "SlowDownRadijo"
ANDROID = ROOT / "android" / "app" / "src" / "main" / "kotlin" / "cz" / "slowdownradijo" / "app"
# Theme itself, generated code, and Android's home-screen widget (Glance can't
# use the app's fonts). The iOS widget is a target of its own, outside IOS.
SKIP = ("/DesignSystem/", "/ui/theme/", "/widget/")

# Text that has no text style on purpose: file -> (how many times, why).
# A new one belongs here only when it really is a drawing or a counter;
# anything else uses Theme.Typography, or gets a style in design/tokens.json.
FONT_EXCEPTIONS = {
    "RootTabView.swift": (2, "UIKit's navigation bar takes a UIFont"),
    "HofProfileViews.swift": (1, "the count on a medal, a drawing"),
    "HofBadgeViews.swift": (1, "the text on a medal, a drawing"),
    "HofStoryFrame.swift": (5, "a frame of the story video, fixed size"),
    "ShowDetailView.swift": (1, "initials, sized by their circle"),
    "StatsComponents.swift": (2, "the listening counter, sized by its card"),
    "RootScreen.kt": (1, "the tab label, sized by a layout token"),
    "HofComponents.kt": (2, "the text on a medal, a drawing"),
    "HofChat.kt": (1, "the slanted headline, shrinks to fit"),
    "HubScreen.kt": (2, "the Threads and Facebook logos"),
    "ShowPages.kt": (1, "initials, sized by their circle"),
    "StatsUi.kt": (3, "the listening counter, sized by its card"),
}
# Emoji and symbols drawn as text: a size, but no typeface to choose.
EMOJI_FONT_EXCEPTIONS = {
    "ChatComponents.swift": (4, "emoji of a message and its reactions"),
    "ChatSheetView.swift": (2, "the emoji row"),
    "SocialLinksRow.swift": (1, "the Facebook logo"),
    "ChatUi.kt": (4, "emoji of a message and its reactions"),
    "ChatSheet.kt": (2, "the emoji row"),
}
# Corners at or above the smallest token that aren't a radius from the scale.
# Smaller ones (0-5: chart bars, progress tracks, covers) are always fine.
RADIUS_EXCEPTIONS = {
    "SocialLinksRow.swift": ([6, 7], "the YouTube and Instagram logos"),
    "MacWeekChart.swift": ([6, 6], "the tops of chart bars"),
    "HubScreen.kt": ([6, 7], "the YouTube and Instagram logos"),
    "HofCongrats.kt": ([28, 28], "the system's own sheet corners, iOS doesn't set them either"),
}

IOS_FONT = re.compile(
    r"Manrope\.(?:light|regular|medium|semibold|bold|extraBold)\(|Manrope\.uiFont\(|\.custom\(|Font\.system\("
    r"|UIFont\(|\.systemFont\(")
ANDROID_FONT = re.compile(
    r"\bmanrope\(|\bTextStyle\(|\bfontSize\s*=(?!\s*Theme\.Typography\.)|\bfontFamily\s*=|MaterialTheme\.typography")
SYSTEM_FONT = re.compile(r"\.font\(\.(?:system\(|largeTitle|title|headline|subheadline|body|callout|footnote|caption)")
EMOJI_TEXT = re.compile(r"\bText\((?:\w+\.)?emoji, fontSize = ")

NUMBER = re.compile(r"(?<![\w.])(\d+(?:\.\d+)?)(?![\w%]|\.\d)")
IOS_RADIUS = re.compile(
    r"(?:\bcornerRadius(?:: CGFloat)?\s*[:=]|\b(?:top|bottom)(?:Leading|Trailing)Radius:|\.(?:presentationCornerRadius|cornerRadius)\()"
    r"([^,)\n]*)")
ANDROID_RADIUS = re.compile(
    r"\bRoundedCornerShape\(((?:[^()]|\([^()]*\))*)\)|\bCornerRadius\(((?:[^()]|\([^()]*\))*)\)"
    r"|\b(?:radius|cornerRadius)(?:: Dp)?\s*=\s*(if \([^)]*\) [^\n]*|\d[\d.]*\.dp)[ ,)]*$", re.M)
ANDROID_DP = re.compile(r"(?<![\w.])(\d+(?:\.\d+)?)\.dp\b")


def strip_comments(text: str) -> str:
    """Blank out comments, keeping every line where it was."""
    text = re.sub(r"/\*.*?\*/", lambda m: "\n" * m.group().count("\n"), text, flags=re.S)
    return re.sub(r"(?<!:)//[^\n]*", "", text)


def system_font_on_text(text: str) -> list[int]:
    """Lines where SwiftUI's system font is put on a `Text` (on an `Image` it
    only sizes the symbol)."""
    lines, found = text.split("\n"), []
    for i, line in enumerate(lines):
        for m in SYSTEM_FONT.finditer(line):
            before = line[:m.start()]
            j = i
            if not before.strip():  # a modifier on its own line: find its view
                indent = len(line) - len(line.lstrip())
                j -= 1
                while j > 0 and (not lines[j].strip() or lines[j].lstrip()[0] in ".)}"
                                 or len(lines[j]) - len(lines[j].lstrip()) >= indent):
                    j -= 1
                before = lines[j]
            if re.search(r"\bText\((?!Image\()", before) or re.search(r"\bTextField\(|\bTextEditor\(", before):
                found.append(i + 1)
    return found


def raw_fonts(text: str, swift: bool) -> list[int]:
    text = strip_comments(text)
    return [text.count("\n", 0, m.start()) + 1 for m in (IOS_FONT if swift else ANDROID_FONT).finditer(text)
            if swift or not EMOJI_TEXT.search(text[text.rfind("\n", 0, m.start()) + 1:m.end() + 1])]


def emoji_fonts(text: str, swift: bool) -> list[int]:
    text = strip_comments(text)
    if swift:
        return system_font_on_text(text)
    return [text.count("\n", 0, m.start()) + 1 for m in EMOJI_TEXT.finditer(text)]


def raw_radii(text: str, swift: bool, smallest: float) -> list[float]:
    text, found = strip_comments(text), []
    for m in (IOS_RADIUS if swift else ANDROID_RADIUS).finditer(text):
        value = next(g for g in m.groups() if g is not None)
        if swift:
            # `height > 48 ? a : b` compares with 48, `size * 0.2` scales
            value = re.sub(r"[<>=]=?\s*[\d.]+|[*/]\s*[\d.]+", "", value)
            numbers = NUMBER.findall(value)
        else:
            numbers = ANDROID_DP.findall(re.sub(r"if \([^)]*\)", "", value))
        found += [float(n) for n in numbers if float(n) >= smallest]
    return found


def screens():
    for root, glob in ((IOS, "*.swift"), (ANDROID, "*.kt")):
        for path in sorted(root.rglob(glob)):
            if not any(part in path.as_posix() for part in SKIP):
                yield path, path.read_text(encoding="utf-8")


class ScreensUseStylesTests(unittest.TestCase):
    """Text on the screens uses the text styles, corners use the radii."""

    @classmethod
    def setUpClass(cls):
        tokens = gen.load()
        cls.radii = {gen.resolve_number(tokens, t["value"]): t["code"]
                     for t in tokens["semantic"]["radius"].values()}
        cls.files = list(screens())

    def test_every_screen_is_read(self):
        names = [p.name for p, _ in self.files]
        self.assertGreater(sum(n.endswith(".swift") for n in names), 60)
        self.assertGreater(sum(n.endswith(".kt") for n in names), 40)

    def check_counts(self, finder, exceptions, hint):
        seen = {}
        for path, text in self.files:
            lines = finder(text, path.suffix == ".swift")
            if lines:
                seen.setdefault(path.name, []).extend(f"{path.relative_to(ROOT).as_posix()}:{n}" for n in lines)
        for name in sorted(set(seen) | set(exceptions)):
            allowed = exceptions.get(name, (0, ""))[0]
            with self.subTest(file=name):
                self.assertEqual(len(seen.get(name, [])), allowed, f"{hint}; found: {seen.get(name, [])}")

    def test_text_uses_text_styles(self):
        self.check_counts(raw_fonts, FONT_EXCEPTIONS,
                          "use a style from Theme.Typography (or update FONT_EXCEPTIONS)")

    def test_system_font_only_on_emoji(self):
        self.check_counts(emoji_fonts, EMOJI_FONT_EXCEPTIONS,
                          "text uses Theme.Typography, only emoji take a plain size")

    def test_corners_use_radius_tokens(self):
        seen = {}
        for path, text in self.files:
            found = raw_radii(text, path.suffix == ".swift", min(self.radii))
            if found:
                seen.setdefault(path.name, []).extend(found)
        for name in sorted(set(seen) | set(RADIUS_EXCEPTIONS)):
            hints = [f"{r:g} = Theme.Radius.{self.radii[r]}" for r in seen.get(name, []) if r in self.radii]
            with self.subTest(file=name):
                self.assertEqual(sorted(seen.get(name, [])), sorted(RADIUS_EXCEPTIONS.get(name, ([], ""))[0]),
                                 f"use Theme.Radius (or update RADIUS_EXCEPTIONS) {hints}")

    def test_the_checks_catch_a_slip(self):
        for swift, code in ((True, '.font(Theme.Typography.Manrope.bold(size: 18))'),
                            (True, '.font(.custom("Manrope", size: 12))'),
                            (False, "Text(a, style = Theme.Typography.manrope(18f, FontWeight.Bold))"),
                            (False, "Text(a, fontSize = 18.sp)")):
            self.assertEqual(raw_fonts(code, swift), [1], code)
        self.assertEqual(raw_fonts("Text(a, style = Theme.Typography.Copy.body)", False), [])
        self.assertEqual(raw_fonts("// manrope(18f)", False), [])
        self.assertEqual(system_font_on_text('Text("a")\n    .padding(4)\n    .font(.system(size: 14))'), [3])
        self.assertEqual(system_font_on_text('Text("a").font(.footnote)'), [1])
        self.assertEqual(system_font_on_text('Image(systemName: "x")\n    .font(.system(size: 14))'), [])
        for swift, code, radii in (
                (True, "RoundedRectangle(cornerRadius: 16, style: .continuous)", [16]),
                (True, ".presentationCornerRadius(24)", [24]),
                (True, "var cornerRadius: CGFloat = 8", [8]),
                (True, "RoundedRectangle(cornerRadius: big ? 24 : 22)", [24, 22]),
                (True, "RoundedRectangle(cornerRadius: h > 48 ? Theme.Radius.option : Theme.Radius.toast)", []),
                (True, "RoundedRectangle(cornerRadius: 3)", []),
                (False, "RoundedCornerShape(16.dp)", [16]),
                (False, "RoundedCornerShape(topStart = 24.dp, topEnd = 24.dp)", [24, 24]),
                (False, "CornerRadius(10.dp.toPx())", [10]),
                (False, "val radius = if (member) 24.dp else 22.dp", [24, 22]),
                (False, "RoundedCornerShape(Theme.Radius.card)", []),
                (False, "RoundedCornerShape(50)", [])):
            self.assertEqual(raw_radii(code, swift, 6), radii, code)


if __name__ == "__main__":
    unittest.main()
