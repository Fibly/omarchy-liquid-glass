from pathlib import Path
import json
import math
import os
import shutil
import sys
import tempfile
import unittest
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "components/common"))
import wallpaper as color


def rgb(hex_value):
    return tuple(bytes.fromhex(hex_value[1:]))


def hue(pixel):
    _, a, b = color.lab(pixel)
    return math.degrees(math.atan2(b, a)) % 360


def luminance(pixel):
    return sum(color.LINEAR[p] * w for p, w in zip(pixel, (.2126, .7152, .0722)))


class Accents(unittest.TestCase):
    def assert_contrast(self, palette):
        base = luminance(rgb(palette["base"]))
        for role in ("text", "rim", "accent"):
            self.assertGreater((luminance(rgb(palette[role])) + .05) / (base + .05), 7, role)
        self.assertTrue(all(0 <= x <= 1 for x in palette["strip"]))

    def test_dominant_body_and_vivid_edge(self):
        body, edge = (82, 105, 152), (255, 72, 30)
        palette = color.palette(([body] * 88 + [edge] * 12) * 60, 100, 60)
        self.assertLess(color.distance(hue(body), hue(rgb(palette["glow"]))), 4)
        self.assertLess(color.distance(hue(edge), hue(rgb(palette["flash"]))), 4)
        self.assert_contrast(palette)

    def test_specks_do_not_steal_the_accent(self):
        blue = (80, 125, 183)
        palette = color.palette([blue] * 5997 + [(255, 8, 23)] * 3, 100, 60)
        self.assertLess(color.distance(hue(blue), hue(rgb(palette["accent"]))), 6)

    def test_neutral_fallback_and_bright_strip(self):
        for value in (0, 125, 255):
            palette = color.palette([(value,) * 3] * 600, 30, 20)
            self.assertLess(math.hypot(*color.lab(rgb(palette["glow"]))[1:]), .04)
            self.assert_contrast(palette)
        row = [(255,) * 3] * 34 + [(125,) * 3] * 32 + [(0,) * 3] * 34
        left, center, right = color.palette(row * 48, 100, 48)["strip"]
        self.assertGreater(left, center)
        self.assertGreater(center, right)
        self.assertGreater(left, .99)
        self.assertLess(right, .01)

    def test_gamut_and_contrast(self):
        for r in (0, 64, 160, 255):
            for g in (0, 64, 160, 255):
                for b in (0, 64, 160, 255):
                    palette = color.palette([(r, g, b)] * 400, 20, 20)
                    self.assert_contrast(palette)

    @unittest.skipUnless(shutil.which("magick"), "ImageMagick required for integration test")
    def test_published_samples(self):
        first, aurora = sorted((ROOT / "backgrounds").glob("*.jpg"))
        with mock.patch.dict(os.environ, XDG_RUNTIME_DIR=""):
            a, b = color.detect(first), color.detect(aurora)
            self.assertLess(color.distance(hue(rgb(a["flash"])), 35), 25)
            self.assertLess(color.distance(hue(rgb(b["flash"])), 145), 25)
            self.assert_contrast(a)
            self.assert_contrast(b)

    def test_cache_and_preview_do_not_publish_stale_wallpaper(self):
        with tempfile.TemporaryDirectory() as raw, mock.patch.dict(os.environ, XDG_RUNTIME_DIR=raw, XDG_STATE_HOME=raw):
            root = Path(raw)
            active = root / "omarchy-glass-active.json"
            cache = root / "omarchy-glass-colors.json"
            current = root / "omarchy/current/background"
            current.parent.mkdir(parents=True)
            a, b = root / "a.jpg", root / "b.jpg"
            a.touch()
            b.touch()
            current.symlink_to(a)
            cache.write_text("interrupted")
            pixels = [(50, 100, 240)] * (color.WIDTH * color.HEIGHT)
            with mock.patch.object(color, "sample", return_value=pixels) as sampler:
                color.detect(a)
                self.assertFalse(active.exists())
                result = color.detect(current)
                self.assertEqual(color.detect(current), result)
                self.assertEqual(sampler.call_count, 1)
                self.assertEqual(json.loads(active.read_bytes()), result)
                self.assertNotIn(str(root), cache.read_text())
            current.unlink()
            current.symlink_to(b)

            def race(_):
                current.unlink()
                current.symlink_to(a)
                return [(255, 0, 20)] * len(pixels)
            with mock.patch.object(color, "sample", side_effect=race):
                self.assertEqual(color.detect(current), {"stale": True})
            self.assertEqual(json.loads(active.read_text()), result)

    def test_reject_incomplete_frame(self):
        with self.assertRaisesRegex(ValueError, "Incomplete image"):
            color.palette([(10, 20, 30)], 10, 10)


if __name__ == "__main__":
    unittest.main()
