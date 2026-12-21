#!/usr/bin/env python3
"""Tests for the design-token generator.

    python3 -m unittest tools/design/test_generate_tokens.py

Besides the generator itself, this checks that Theme.swift and Theme.kt
take their values from the generated DesignTokens, and that no screen writes
out a colour that design/tokens.json already names.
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


if __name__ == "__main__":
    unittest.main()
