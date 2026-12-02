"""Tests of motion.py's numbers (made-up films; no game).  .venv/bin/python tools/art/test_motion.py"""
import os
import sys
import unittest

import cv2
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import motion


def film(n=10, v=(12.0, 0.0), h=360, w=640):
    """A rough ground that goes by at v pixels a picture."""
    rng = np.random.default_rng(1)
    g = cv2.GaussianBlur(rng.random((h + 80, w + 400)).astype(np.float32), (0, 0), 1.6)
    g = np.clip((g - 0.5) * 2.2 + 0.5, 0, 1)
    out = []
    for k in range(n):
        m = np.float32([[1, 0, -k * v[0]], [0, 1, -k * v[1]]])
        out.append(cv2.warpAffine(g, m, (w + 200, h), flags=cv2.INTER_CUBIC)[:, 60:60 + w])
    return out


class Numbers(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.ref = film()
        cls.fl = motion.flows(cls.ref)
        cls.same = motion.numbers(cls.ref, cls.ref, cls.fl)

    def test_the_truth_is_the_truth(self):
        r = self.same
        self.assertEqual(r["err"], 0)
        self.assertAlmostEqual(r["along"], 1, places=5)
        self.assertAlmostEqual(r["across"], 1, places=5)

    def test_flicker_is_seen(self):
        m = [x + (0.02 if k % 2 else -0.02) for k, x in enumerate(self.ref)]
        r = motion.numbers(m, self.ref, self.fl)
        self.assertGreater(r["flick"], self.same["flick"] + 25)
        self.assertGreater(r["blink"], 500)

    def test_a_streak_is_seen_along_and_not_across(self):
        k = np.ones((1, 9), np.float32) / 9
        r = motion.numbers([cv2.filter2D(x, -1, k) for x in self.ref], self.ref, self.fl)
        self.assertLess(r["along"], 0.7)
        self.assertGreater(r["across"], r["along"] + 0.15)
        self.assertLess(abs(r["flick"] - self.same["flick"]), 4)

    def test_softness_is_seen_both_ways(self):
        r = motion.numbers([cv2.GaussianBlur(x, (0, 0), 1.2) for x in self.ref], self.ref, self.fl)
        self.assertLess(r["along"], 0.9)
        self.assertLess(r["across"], 0.9)
        self.assertLess(abs(r["along"] - r["across"]), 0.1)


if __name__ == "__main__":
    unittest.main()
