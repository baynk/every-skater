#!/usr/bin/env python3
"""Tests for the clock of the photo bursts (written before burst.py).

  .venv/bin/python -I tools/track/tests/test_burst.py
"""
import os
import sys
import unittest
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import numpy as np


class TestRate(unittest.TestCase):
    """A camera writes the second, not the fraction: how many photographs fall into each second bounds the rate."""

    def test_the_true_rate_is_inside(self):
        import burst
        rng = np.random.default_rng(3)
        for r in (9.6, 10.0, 10.4):
            s = np.floor(rng.uniform(0, 1) + 100 + np.arange(69) / r).astype(int).tolist()
            lo, hi = burst.rate_bounds(s)
            self.assertLessEqual(lo, r + 1e-6)
            self.assertGreaterEqual(hi, r - 1e-6)
            self.assertLess(hi - lo, 0.45)

    def test_a_pause_is_another_burst(self):
        import burst
        a = np.floor(0.3 + np.arange(25) / 10).astype(int).tolist()
        b = np.floor(7.8 + np.arange(18) / 10).astype(int).tolist()
        runs = burst.split(list(range(100, 143)), a + b)
        self.assertEqual([(r[0], r[-1]) for r in runs], [(100, 124), (125, 142)])

    def test_a_missing_number_is_another_burst(self):
        import burst
        s = np.floor(0.3 + np.arange(30) / 10).astype(int).tolist()
        nums = list(range(10)) + list(range(12, 32))
        runs = burst.split(nums, s)
        self.assertEqual((runs[0][0], runs[0][-1]), (0, 9))


class TestHolds(unittest.TestCase):
    def test_hold_lengths(self):
        import burst
        d = np.full(200, 0.1)
        d[[23, 47, 71, 95, 119, 143, 167, 191]] = 20.0
        self.assertEqual(burst.holds(d), [24] * 7)


class TestShift(unittest.TestCase):
    """How far the camera turned between two photographs: from the background, not from the rider in front of it."""

    def test_background_shift(self):
        import burst
        import cv2
        rng = np.random.default_rng(5)
        im = cv2.GaussianBlur((rng.random((900, 1200)) * 255).astype(np.uint8), (0, 0), 3)
        im = cv2.normalize(im, None, 0, 255, cv2.NORM_MINMAX)
        M = np.float32([[1, 0, 37.4], [0, 1, -12.2]])
        im2 = cv2.warpAffine(im, M, (1200, 900))
        rider = cv2.GaussianBlur((rng.random((300, 150)) * 255).astype(np.uint8), (0, 0), 2)
        im[300:600, 500:650] = rider
        im2[320:620, 505:655] = rider                           # the rider goes the other way
        dx, dy, sc, rot = burst.shift(im, im2, (480, 280, 670, 620), (485, 300, 675, 640))
        self.assertAlmostEqual(dx, 37.4, delta=0.3)
        self.assertAlmostEqual(dy, -12.2, delta=0.3)
        self.assertAlmostEqual(sc, 1.0, delta=0.002)
        self.assertAlmostEqual(rot, 0.0, delta=0.2)


    def test_lettering_laid_over_the_film_is_left_out(self):
        """Lettering that stands still on the screen would say that the camera never moved."""
        import burst
        import cv2
        rng = np.random.default_rng(6)
        im = cv2.normalize(cv2.GaussianBlur((rng.random((900, 1200)) * 255).astype(np.uint8), (0, 0), 3), None, 0, 255, cv2.NORM_MINMAX)
        im2 = cv2.warpAffine(im, np.float32([[1, 0, 25], [0, 1, 8]]), (1200, 900))
        for q in (im, im2):
            for k in range(4):
                cv2.putText(q, "SKATE 2023 TOKYO ARIAKE", (10, 30 + 25 * k), cv2.FONT_HERSHEY_SIMPLEX, 0.9, 255, 2)
        dx, dy, sc, rot = burst.shift(im, im2, (500, 300, 700, 600), (500, 300, 700, 600), out=[(0, 0, 450, 120)])
        self.assertAlmostEqual(dx, 25, delta=0.3)
        self.assertAlmostEqual(dy, 8, delta=0.3)


class TestSteps(unittest.TestCase):
    """The rider does not jump: a photograph that comes late shows as one long step."""

    def test_a_late_photo_is_found(self):
        import burst
        x = np.array([0, 0.52, 1.01, 1.55, 3.4, 3.93, 4.41, 4.95])
        self.assertEqual(burst.late(np.diff(x)), [3])

    def test_even_photos(self):
        import burst
        self.assertEqual(burst.late([0.52, 0.49, 0.54, 0.6, 0.47, 0.5]), [])
        self.assertEqual(burst.late([0.50, 0.46, 0.41, 0.36, 0.33, 0.30, 0.26]), [])       # he slows down


class TestFall(unittest.TestCase):
    def test_photo_seconds(self):
        """A body that falls 9.81 m/s2 in real metres, seen by a rider scaled up by 1.1 at 10 photos a second."""
        import burst
        k = np.arange(8)
        t = k * 0.1
        h = 1.1 * (0.5 + 2.4 * t - 0.5 * 9.81 * t * t)
        G, err = burst.fall(k, h)
        self.assertAlmostEqual(burst.photo_seconds(G, 1.1), 0.100, delta=1e-6)
        h2 = h + np.random.default_rng(2).normal(0, 0.01, 8)
        G, err = burst.fall(k, h2)
        self.assertLess(abs(burst.photo_seconds(G, 1.1) - 0.1), 0.01)
        self.assertGreater(err, 0)

    def test_three_photos_have_an_error_too(self):
        """With three photographs the parabola leaves no misfit: the error then comes from what the long flights miss by."""
        import burst
        G, err = burst.fall(np.arange(3), np.array([0.0, 0.05, 0.0]))
        self.assertAlmostEqual(G, 0.1, delta=1e-9)
        self.assertAlmostEqual(err, np.sqrt(6) * burst.SIGMA, delta=1e-9)

    def test_combined(self):
        import burst
        r = burst.combine([dict(seconds_per_photo=.10, error=.002), dict(seconds_per_photo=.096, error=.004), dict(seconds_per_photo=.104, error=.004), dict(seconds_per_photo=None, error=None)])
        self.assertAlmostEqual(r["seconds_per_photo"], .1, delta=.0005)
        self.assertEqual(r["flights"], 3)
        self.assertGreater(r["standard_error"], 0.001)

    def test_height_with_a_turning_camera(self):
        """The camera tilts up while it follows: the height comes out the same as with a camera that stands still."""
        import burst
        k = np.arange(7)
        y = 1.0 + 0.3 * k - 0.05 * k * k                         # metres above the camera's height
        z = 20.0 - 0.2 * k
        x = 0.4 * k - 1.0
        f = 10000.0
        tilt = np.radians(np.array([3.0, 2.6, 2.1, 1.7, 1.6, 1.9, 2.4]))   # looking down
        pan = np.radians(np.array([0, 0.5, 1.1, 1.6, 2.0, 2.2, 2.1]))
        C, sh = [], []
        for i in range(7):
            # the world turned into this camera: first about the vertical, then about the camera's own x axis
            cy, sy, ct, st = np.cos(-pan[i]), np.sin(-pan[i]), np.cos(tilt[i]), np.sin(tilt[i])
            p = np.array([x[i], -y[i], z[i]])
            q = np.array([cy * p[0] + sy * p[2], p[1], -sy * p[0] + cy * p[2]])
            C.append([q[0], ct * q[1] - st * q[2], st * q[1] + ct * q[2]])
            sh.append([-f * pan[i], -f * tilt[i]])
        C = np.array(C)
        d = np.diff(np.array(sh), axis=0)                        # what the registration of one photo on the one before sees
        g0 = np.array([0, np.cos(tilt[3]), np.sin(tilt[3])])
        h = burst.heights(C, np.c_[d, np.ones(6), np.zeros(6)], np.full(7, f), g0, mid=3)
        np.testing.assert_allclose(h - h[0], y - y[0], atol=0.02)


if __name__ == "__main__":
    unittest.main(verbosity=2)
