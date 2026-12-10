#!/usr/bin/env python3
"""Tests for the design-token generator.

    python3 -m unittest tools/design/test_generate_tokens.py

Besides the generator itself, this checks that design/tokens.json says the
same as the hand-written Theme.swift and Theme.kt the screens use today, so
moving Theme onto the generated DesignTokens changes nothing on screen.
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


def swift_theme_colors() -> dict[str, tuple[str, float]]:
    text = THEME_SWIFT.read_text(encoding="utf-8")
    out = {}
    for name, hex_, alpha in re.findall(
            r"static let (\w+) = Color\(hex: 0x([0-9A-Fa-f]{6})(?:, alpha: ([\d.]+))?\)", text):
        out[name] = ("#" + hex_.upper(), float(alpha) if alpha else 1.0)
    for name, alias in re.findall(r"static let (\w+) = (\w+)\s*$", text, re.M):
        if alias in out:
            out[name] = out[alias]
    return out


def kotlin_theme_colors() -> dict[str, tuple[str, float]]:
    text = THEME_KT.read_text(encoding="utf-8")
    out = {}
    for name, hex_ in re.findall(r"val (\w+) = Color\(0xFF([0-9A-Fa-f]{6})\)", text):
        out[name] = ("#" + hex_.upper(), 1.0)
    for name, alpha in re.findall(r"val (\w+) = Color\.White\.copy\(alpha = ([\d.]+)f\)", text):
        out[name] = ("#FFFFFF", float(alpha))
    for name, alias in re.findall(r"val (\w+) = (\w+)\s*$", text, re.M):
        if alias in out:
            out[name] = out[alias]
    return out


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


class SameAsThemeTests(unittest.TestCase):
    """Dark mode in tokens.json == today's Theme.swift and Theme.kt."""

    @classmethod
    def setUpClass(cls):
        cls.tokens = gen.load()
        cls.dark = {t["code"]: gen.resolve_color(cls.tokens, t["dark"])[:2]
                    for t in cls.tokens["semantic"]["color"].values()}

    def check_colors(self, theme: dict, platform: str):
        compared = 0
        for code, value in self.dark.items():
            if code in theme:
                compared += 1
                with self.subTest(platform=platform, token=code):
                    self.assertEqual(value, theme[code])
        self.assertGreaterEqual(compared, 25, f"too few {platform} colours matched — did Theme change shape?")

    def test_dark_colors_equal_theme_swift(self):
        self.check_colors(swift_theme_colors(), "iOS")

    def test_dark_colors_equal_theme_kt(self):
        self.check_colors(kotlin_theme_colors(), "Android")

    def test_hairlines_equal_theme_function(self):
        for code in ("hairline05", "hairline08", "hairline12"):
            hex_, alpha = self.dark[code]
            self.assertEqual(hex_, "#FFFFFF")
            self.assertAlmostEqual(alpha, int(code[-2:]) / 100)

    def test_spacing_and_radius_equal_theme(self):
        sem = self.tokens["semantic"]
        for block, section, path, suffix in (
                ("Spacing", "spacing", THEME_SWIFT, ""), ("Radius", "radius", THEME_SWIFT, ""),
                ("Spacing", "spacing", THEME_KT, r"\.dp"), ("Radius", "radius", THEME_KT, r"\.dp")):
            theme = theme_numbers(path, block, suffix)
            ours = {t["code"]: gen.resolve_number(self.tokens, t["value"]) for t in sem[section].values()}
            for code, value in theme.items():
                with self.subTest(file=path.name, token=f"{block}.{code}"):
                    self.assertIn(code, ours)
                    self.assertEqual(ours[code], value)

    def test_text_styles_equal_theme(self):
        swift = THEME_SWIFT.read_text(encoding="utf-8")
        kt = THEME_KT.read_text(encoding="utf-8")
        weights = {"extraBold": ("extraBold", "ExtraBold"), "semibold": ("semibold", "SemiBold"),
                   "regular": ("regular", "Normal"), "bold": ("bold", "Bold")}
        styles = self.tokens["typography"]["styles"]
        for group in ("Heading", "Copy"):
            for name in re.findall(rf"(?:enum|object) {group} \{{(.*?)\}}", swift, re.S)[0].split("static let ")[1:]:
                member = name.split(" ")[0]
                key = f"{group}/{member[:1].upper()}{member[1:]}"
                with self.subTest(style=key):
                    self.assertIn(key, styles)
                    s = styles[key]
                    size = gen.resolve_number(self.tokens, s["size"])
                    sw, kw = weights[s["weight"]]
                    self.assertRegex(swift, rf"static let {member} = Manrope\.{sw}\(size: {size}, relativeTo: \.{s['iosRelativeTo']}\)")
                    self.assertRegex(kt, rf"val {member} = manrope\({size}f, FontWeight\.{kw}\)")

    def test_layout_column_equals_theme(self):
        sem = self.tokens["semantic"]["layout"]
        self.assertIn("isMac ? 720 : 640", THEME_SWIFT.read_text(encoding="utf-8"))
        self.assertEqual(sem["layout/content-column"]["value"], 640)
        self.assertEqual(sem["layout/content-column-mac"]["value"], 720)
        self.assertEqual(self.tokens["typography"]["macScale"], 1.15)


if __name__ == "__main__":
    unittest.main()
