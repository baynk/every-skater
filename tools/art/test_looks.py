"""Test of looks.py.  .venv/bin/python tools/art/test_looks.py"""
import os
import sys
import tempfile
import unittest

import cv2
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import looks


class Measure(unittest.TestCase):
    def of(self, a):
        with tempfile.TemporaryDirectory() as d:
            f = os.path.join(d, "a.png")
            cv2.imwrite(f, a)
            return looks.measure(f)

    def test_one_value(self):
        L, spread, colour, strong, flat = self.of(np.full((720, 1280, 3), 119, np.uint8))
        self.assertAlmostEqual(L, 50, delta=1)
        self.assertLess(spread + colour + strong, 0.1)
        self.assertEqual(flat, 100)

    def test_stripes_are_not_flat(self):
        a = np.full((720, 1280, 3), 60, np.uint8)
        a[:, (np.arange(1280) // 24) % 2 == 0] = (40, 60, 170)                     # a strong red, 24 pixels wide
        L, spread, colour, strong, flat = self.of(a)
        self.assertEqual(flat, 0)
        self.assertAlmostEqual(strong, 50, delta=2)
        self.assertGreater(spread, 10)

    def test_grain_is_not_a_tone(self):
        rng = np.random.default_rng(1)
        a = np.clip(119 + rng.normal(0, 6, (720, 1280, 1)), 0, 255).astype(np.uint8).repeat(3, 2)
        self.assertEqual(self.of(a)[4], 100)

    def test_bright_sky_does_not_count(self):
        a = np.full((720, 1280, 3), 60, np.uint8)
        a[:360] = 235
        self.assertAlmostEqual(self.of(a)[0], 25, delta=1)


if __name__ == "__main__":
    unittest.main()
