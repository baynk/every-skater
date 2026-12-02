"""What against.py measures of a picture, on pictures whose measures are known."""
import os
import tempfile
import unittest

import cv2
import numpy as np

import against


def lab(L, a=0.0, b=0.0, h=720, w=1280):
    q = np.zeros((h, w, 3), np.float32)
    q[...] = (L, a, b)
    return q


class Measures(unittest.TestCase):
    def test_one_value_is_flat_and_has_no_detail(self):
        m = against.measure_lab(lab(50))
        self.assertAlmostEqual(m["L"], 50, places=3)
        self.assertEqual(m["flat"], 100)
        self.assertEqual(m["strong"], 0)
        self.assertLess(m["fine"], 1e-3)
        self.assertEqual(m["hues"], 0)

    def test_light_and_shade(self):
        q = lab(20, 2, -8)
        q[:, 640:] = (80, 2, 14)
        m = against.measure_lab(q)
        self.assertAlmostEqual(m["split"], 22, delta=0.5)                     # warm light less cool shade
        self.assertAlmostEqual(m["shade C"], np.hypot(2, 8), delta=0.1)
        self.assertAlmostEqual(m["p95"] - m["p5"], 60, delta=0.5)

    def test_hues_are_counted_once_each(self):
        q = lab(50)
        for i, d in enumerate((0, 90, 180)):
            x = slice(i * 200, i * 200 + 150)
            q[:, x] = (50, 30 * np.cos(np.radians(d + 15)), 30 * np.sin(np.radians(d + 15)))
        self.assertEqual(against.measure_lab(q)["hues"], 3)

    def test_white_and_black(self):
        q = lab(50)
        q[:, :128] = (99, 0, 0)
        q[:, -64:] = (2, 0, 0)
        m = against.measure_lab(q)
        self.assertAlmostEqual(m["white"], 10, delta=0.3)
        self.assertAlmostEqual(m["black"], 5, delta=0.3)

    def test_grain_is_fine_and_a_slow_shade_is_not(self):
        r = np.random.default_rng(1)
        q = lab(50)
        q[..., 0] += r.normal(0, 3, q.shape[:2])
        s = lab(50)
        s[..., 0] += np.linspace(-20, 20, 1280)[None]
        self.assertGreater(against.measure_lab(q)["fine"], 10 * against.measure_lab(s)["fine"])

    def test_the_games_own_words_are_not_measured(self):
        a = np.full((720, 1280, 3), 128, np.uint8)
        a[:80] = (0, 255, 255)
        a[-120:] = (0, 0, 255)
        a[:, -80:] = (255, 0, 0)
        with tempfile.TemporaryDirectory() as d:
            p = os.path.join(d, "x.png")
            cv2.imwrite(p, a)
            m = against.measure(p)
        self.assertLess(m["colour"], 0.5)


if __name__ == "__main__":
    unittest.main()
