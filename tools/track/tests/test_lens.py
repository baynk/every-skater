#!/usr/bin/env python3
"""Tests for the wide lens (written before lens.py).

  .venv/bin/python -I tools/track/tests/test_lens.py
"""
import os
import sys
import unittest
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import cv2
import numpy as np

W, H, F = 1280, 720, 540.0


def seen(P, f=F):
    """Points (N,3), z ahead, in the picture of an equidistant lens."""
    r = np.hypot(P[:, 0], P[:, 1])
    th = np.arctan2(r, P[:, 2])
    s = f * th / np.maximum(r, 1e-9)
    return np.column_stack([P[:, 0] * s + (W - 1) / 2, P[:, 1] * s + (H - 1) / 2])


def paving(f=F, seed=0):
    """A floor of flagstones 1.2 x 0.6 m, 1 m under the camera, which looks 25 degrees down and 20 to the side: (lines (M,4), picture)."""
    rng = np.random.default_rng(seed)
    a, b = np.radians(25), np.radians(20)
    R = np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]]) @ np.array([[np.cos(b), 0, -np.sin(b)], [0, 1, 0], [np.sin(b), 0, np.cos(b)]])
    out = []
    for k in range(-8, 9):
        for m in range(-8, 9):
            for p, q in (((1.2 * k, .6 * m), (1.2 * (k + 1), .6 * m)), ((1.2 * k + .6 * (m % 2), .6 * m), (1.2 * k + .6 * (m % 2), .6 * (m + 1)))):
                A = np.array([[p[0], 1.0, p[1]], [q[0], 1.0, q[1]]]) @ R.T
                if (A[:, 2] < .3).any():
                    continue
                s = seen(A, f)
                if (s[:, 0] > 5).all() and (s[:, 0] < W - 5).all() and (s[:, 1] > 5).all() and (s[:, 1] < H - 5).all() and np.hypot(*(s[1] - s[0])) > 28:
                    out.append(np.r_[s[0], s[1]] + rng.normal(0, .4, 4))
    return np.array(out)


class TestStraight(unittest.TestCase):
    def test_a_straight_edge_comes_out_straight(self):
        """It is bowed by more than 60 pixels in the film and by less than half a pixel afterwards."""
        import lens
        t = np.linspace(-1, 1, 400)[:, None]
        P = np.array([0, .55, 1.0]) + t * np.array([1.4, .15, .1])
        s = seen(P)
        self.assertGreater(bow(s), 60)
        q = lens.to_straight(s, (W, H), F, 500.0, (1800, 1100))
        self.assertLess(bow(q), 0.5)

    def test_the_picture_goes_where_the_points_go(self):
        import lens
        im = np.zeros((H, W, 3), np.uint8)
        at = np.array([[200.0, 150.0], [640.0, 360.0], [1000.0, 560.0], [760.0, 60.0]])
        for x, y in at:
            cv2.circle(im, (int(x), int(y)), 6, (255, 255, 255), -1, cv2.LINE_AA)
        out = lens.straighten(im, F, 500.0, (1800, 1100))
        self.assertEqual(out.shape, (1100, 1800, 3))
        for p in lens.to_straight(at, (W, H), F, 500.0, (1800, 1100)):
            x, y = np.round(p).astype(int)
            w = out[y - 25:y + 26, x - 25:x + 26, 0].astype(float)
            yy, xx = np.mgrid[-25:26, -25:26]
            self.assertAlmostEqual(x + (w * xx).sum() / w.sum(), p[0], delta=0.8)
            self.assertAlmostEqual(y + (w * yy).sum() / w.sum(), p[1], delta=0.8)

    def test_an_angle_is_its_tangent(self):
        """30 degrees to the side of the axis: f * angle in the film, f * tangent in the straight picture."""
        import lens
        p = np.array([[(W - 1) / 2 + F * np.radians(30), (H - 1) / 2]])
        q = lens.to_straight(p, (W, H), F, 500.0, (1800, 1100))
        self.assertAlmostEqual(q[0, 0], 1799 / 2 + 500 * np.tan(np.radians(30)), places=6)
        self.assertAlmostEqual(q[0, 1], 1099 / 2, places=6)

    def test_outside_the_film_is_black(self):
        import lens
        out = lens.straighten(np.full((H, W, 3), 200, np.uint8), F, 400.0, (2400, 1100))
        self.assertEqual(int(out[500:600, :40].max()), 0)          # not in the corners: there the film reaches further
        self.assertEqual(int(out[550, 1200].min()), 200)


class TestCalibration(unittest.TestCase):
    """The focal length that makes the seams of a pavement run to two points at right angles."""

    def test_found_within_three_percent(self):
        import lens
        for f in (480.0, 540.0, 620.0):
            got = lens.focal_from_lines(paving(f), (W, H))
            self.assertLess(abs(got["f"] / f - 1), .03, got)
            self.assertGreater(got["score"], 1.4 * got["score_pinhole"], got)
            self.assertAlmostEqual(got["angle"], 90, delta=2.5)

    def test_segments_filmed_with_it_use_what_was_found(self):
        """Every segment that names a wide lens uses the focal length measured on its film, to four percent."""
        import lens
        from segs import SEGS
        names = [k for k, s in SEGS.items() if "fisheye" in s and "alias" not in s]
        self.assertTrue(names)
        for k in names:
            rec = lens.measured(SEGS[k]["file"])
            self.assertLess(abs(SEGS[k]["fisheye"][0] / rec["f"] - 1), .04, k)


def bow(s):
    """Greatest distance of a run of points from the straight line between its ends."""
    d = (s[-1] - s[0]) / np.linalg.norm(s[-1] - s[0])
    return np.abs((s - s[0]) @ np.array([-d[1], d[0]])).max()


if __name__ == "__main__":
    unittest.main(verbosity=1)
