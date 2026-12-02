"""Tests of the line of glazed tiles below a coping (tiles.py, textures.pool_tiles).  cd tools/art && ../../.venv/bin/python -W ignore -m unittest test_tiles"""
import json
import os
import sys
import unittest

import cv2
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import anchors
import tiles
from test_paint import bowl, quarter
from world import WORK


def surface(V, N, T, name="conc_smooth"):
    return anchors.Surface(V, N, T, np.zeros(len(T), int), [name])


def lip_of_quarter(r=2.5, width=12.0, turn=84.0):
    a = np.radians(turn)
    return np.array([(x, r * (1 - np.cos(a)), -r * np.sin(a)) for x in np.linspace(0, width, 13)])


def lip_of_bowl(R=5.0, r=1.6, n=48):
    a = np.radians(80)
    rr, y = R - r + r * np.sin(a), r * (1 - np.cos(a))
    th = np.linspace(0, 2 * np.pi, n + 1)
    return np.column_stack([rr * np.cos(th), np.full(n + 1, y), rr * np.sin(th)])


def area(V, T):
    p = V[T]
    return np.linalg.norm(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]), axis=1) / 2


class Strip(unittest.TestCase):
    def straight(self):
        V, N, T = quarter(turn=84.0, nseg=24)
        b = tiles.Band(surface(V, N, T), seed=1)
        b.line(lip_of_quarter(), "tile_pool")
        return b.arrays()

    def round_(self):
        V, N, T = bowl(nseg=96, rings=24)
        b = tiles.Band(surface(V, N, T), seed=1)
        b.line(lip_of_bowl(), "tile_pool", closed=True)
        return b.arrays()

    def test_covers_a_straight_wall(self):
        a = self.straight()
        self.assertAlmostEqual(area(a["V"], a["T"]).sum() / (12.0 * tiles.HIGH), 1.0, delta=0.03)
        self.assertGreater(a["V"][:, 0].max(), 11.9)
        self.assertLess(a["V"][:, 0].min(), 0.1)
        top = 2.5 * (1 - np.cos(np.radians(84)))
        self.assertAlmostEqual(a["V"][:, 1].max(), top - tiles.BELOW, delta=0.012)
        self.assertAlmostEqual(a["V"][:, 1].min(), top - tiles.BELOW - tiles.HIGH, delta=0.015)

    def test_goes_round_a_bowl(self):
        a = self.round_()
        r = np.hypot(a["V"][:, 0], a["V"][:, 2]).mean()
        self.assertAlmostEqual(area(a["V"], a["T"]).sum() / (2 * np.pi * r * tiles.HIGH), 1.0, delta=0.03)
        inward = -(a["N"][:, [0, 2]] * a["V"][:, [0, 2]]).sum(1) / np.hypot(a["V"][:, 0], a["V"][:, 2])
        self.assertGreater(inward.min(), 0.85)

    def test_lies_on_the_wall(self):
        a = self.straight()
        d = np.hypot(a["V"][:, 1] - 2.5, a["V"][:, 2])                     # the wall is a cylinder of 2.5 about this line
        self.assertLess(np.abs(2.5 - d - tiles.OFF).max(), 0.004)

    def test_tiles_are_to_scale_and_cut_at_joints(self):
        for a in (self.straight(), self.round_()):
            U = a["UV"][a["T"]]
            e, f = U[:, 1] - U[:, 0], U[:, 2] - U[:, 0]
            s = np.abs(e[:, 0] * f[:, 1] - e[:, 1] * f[:, 0]) / 2 * tiles.TILE ** 2
            A = area(a["V"], a["T"])
            big = A > 1e-4
            self.assertLess(np.abs(s[big].sum() / A[big].sum() - 1), 0.03)
            self.assertLess(np.abs(s[big] / A[big] - 1).max(), 0.25)
            # the ends of every piece and the band's top lie in a joint
            n = round(tiles.TILE / tiles.SIDE)
            for k, piece in enumerate(a["pieces"]):
                u = a["UV"][piece[0]:piece[1], 0] * n
                for x in (u.min(), u.max()):
                    if piece[2]:                                          # a whole piece, not one cut short at the end of the wall
                        self.assertLess(abs(x - round(x)), 0.06, k)
                v = a["UV"][piece[0]:piece[1], 1] * n
                self.assertLess(abs(v.min() - round(v.min())), 0.06)

    def test_not_the_same_tile_every_metre(self):
        a = self.straight()
        starts = {int(round(a["UV"][p[0]:p[1], 0].min() * 8)) % 8 + 8 * (int(round(a["UV"][p[0]:p[1], 1].min() * 8)) % 8) for p in a["pieces"]}
        self.assertGreater(len(starts), 8)

    def test_only_on_what_stands_nearly_upright(self):
        V, N, T = quarter(turn=40.0, nseg=12)
        a = np.radians(40)
        lip = np.array([(x, 2.5 * (1 - np.cos(a)), -2.5 * np.sin(a)) for x in np.linspace(0, 12, 13)])
        b = tiles.Band(surface(V, N, T), seed=1)
        b.line(lip, "tile_pool")
        self.assertEqual(len(b.arrays()["T"]), 0)

    def test_only_on_concrete(self):
        V, N, T = quarter(turn=84.0, nseg=24)
        b = tiles.Band(surface(V, N, T, "brick_wall"), seed=1)
        b.line(lip_of_quarter(), "tile_pool")
        self.assertEqual(len(b.arrays()["T"]), 0)

    def test_light_of_the_wall_behind(self):
        V, N, T = quarter(turn=84.0, nseg=24)
        uv2 = np.column_stack([V[:, 0] / 12.0, V[:, 1] / 3.0])
        b = tiles.Band(surface(V, N, T), seed=1, uv2=uv2, page=np.full(len(V), 2))
        b.line(lip_of_quarter(), "tile_pool")
        a = b.arrays()
        self.assertLess(np.abs(a["UV2"][:, 0] - 2 - a["V"][:, 0] / 12.0).max(), 0.002)
        self.assertLess(np.abs(a["UV2"][:, 1] - a["V"][:, 1] / 3.0).max(), 0.002)


class Texture(unittest.TestCase):
    def maps(self, name):
        a = cv2.imread(os.path.join(WORK, "tex", name + "_a.png"), cv2.IMREAD_UNCHANGED)[..., [2, 1, 0, 3]].astype(float) / 255
        n = cv2.imread(os.path.join(WORK, "tex", name + "_n.png"), cv2.IMREAD_UNCHANGED)[..., [2, 1, 0, 3]].astype(float) / 255
        return a, n

    def test_glaze_and_joints(self):
        for name in ("tile_pool", "tile_ox"):
            a, n = self.maps(name)
            size = a.shape[0]
            m = round(tiles.TILE / tiles.SIDE)
            step = size // m
            joint = n[:, np.arange(m) * step, 2]
            mid = n[step // 2::step, step // 2::step, 2]
            self.assertGreater(np.median(joint), 0.6, name)               # mortar is dull
            self.assertLess(np.median(mid), 0.30, name)                   # glaze shines
            lum = a[..., :3] @ [0.30, 0.59, 0.11]
            self.assertGreater(np.median(lum[:, np.arange(m) * step]) / np.median(lum[step // 2::step, step // 2::step]), 1.5, name)
            dull = (n[..., 2] > 0.6).mean()
            self.assertGreater(dull, 0.05, name)                          # some are chipped or gone
            self.assertLess(dull, 0.25, name)

    def test_it_repeats(self):
        for name in ("tile_pool", "tile_ox"):
            a, _ = self.maps(name)
            d = np.abs(a[:, 0, :3] - a[:, -1, :3]).mean()
            e = np.abs(a[:, 5, :3] - a[:, 4, :3]).mean()
            self.assertLess(d, 4 * e + 0.05, name)


class Built(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        f = os.path.join(WORK, "geo", "skin_tiles.npz")
        if not os.path.exists(f):
            raise unittest.SkipTest("not built")
        cls.z = np.load(f)
        cls.P = anchors.Place()
        cls.note = json.load(open(os.path.join(WORK, "geo", "tiles.json")))

    def test_every_pool_has_its_line(self):
        for zone in ("basin", "hall", "plaza"):
            self.assertGreater(self.note["metres"].get(zone, 0), 10, zone)

    def test_on_the_drawn_wall_and_nothing_over_it(self):
        V, N, T = self.z["V"].astype(float), self.z["N"].astype(float), self.z["T"]
        c, n = V[T].mean(1), N[T].mean(1)
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        t, i = self.P.R.cast(c + n * 0.05, -n, 0.2)
        self.assertTrue((i >= 0).all())
        gap = t - 0.05
        self.assertGreater(gap.min(), 0.0005)
        self.assertLess(gap.max(), 0.012)

    def test_cheap(self):
        self.assertLess(len(self.z["T"]), 40000)


if __name__ == "__main__":
    unittest.main()
