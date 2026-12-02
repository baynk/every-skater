"""What tools/art/outside.py draws is solid where it is drawn (on the level of the game, not on the art's older copy of it), and what is solid for it is drawn.
    ART_WORK=... .venv/bin/python -W ignore tools/art/test_outside.py"""
import json
import os
import sys
import unittest

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import outside
from rays import Rays
from world import WORK

F = os.path.join(WORK, "geo", "extra_outside.npz")
NAMES = ("Gatehouse back", "Gatehouse eaves", "Gatehouse floor", "Upper Haul mortar", "Boundary foot", "Boundary rails", "Boundary screen", "Boundary coping", "Ground outside")


@unittest.skipUnless(os.path.exists(F), "not built")
class Outside(unittest.TestCase):
    def setUp(self):
        z = np.load(F)
        self.V, self.T, self.slot, self.slots = z["V"].astype(float), z["T"], z["slot"], [str(s) for s in z["slots"]]

    def part(self, *names):
        return np.isin(self.slot, [self.slots.index(n) for n in names if n in self.slots])

    def test_drawn_where_it_is_solid(self):
        s = np.concatenate([outside.solid(n) for n in NAMES])
        near = (s[:, :, 2].max(1) < -30) | (s[:, :, 2].min(1) > 20) | (np.abs(s[:, :, 0]).max(1) > 50)
        s = s[near & (np.abs(s[:, :, 0]).max(1) < 90) & (s[:, :, 2].min(1) > -75)]
        R = Rays(s.reshape(-1, 3), np.arange(len(s) * 3).reshape(-1, 3))
        p = self.V[self.T[~self.part("steel_works")]]
        n = outside.normals(p)
        w = np.array([(1, 1, 1), (4, 1, 1), (1, 4, 1), (1, 1, 4)], float)
        w /= w.sum(1)[:, None]
        P = np.einsum("wc,tcx->twx", w, p).reshape(-1, 3)
        N = np.repeat(n, len(w), 0)
        d, i = R.cast(P + N * 0.05, -N, 0.10)
        self.assertEqual(int((i < 0).sum()), 0, P[i < 0][:3].round(2))
        self.assertLess(np.abs(d - 0.05).max(), 0.02, P[np.abs(d - 0.05).argmax()].round(2))                # (the strip is cut where the land's lines are: a hair)

    def test_the_pipes_lie_in_what_is_solid_for_them(self):
        t = outside.solid("Boundary rails")
        V = self.V[np.unique(self.T[self.part("steel_works")])]
        self.assertGreater(len(V), 200)
        for side in (-1, 1):
            p = V[(np.sign(V[:, 0]) == side) & (V[:, 1] < 9.6)]                # (what is higher is the screen's: below)
            q = t[np.sign(t[:, :, 0].mean(1)) == side].reshape(-1, 3)
            inner = q[:, 0].max() if side < 0 else q[:, 0].min()
            deep = (p[:, 0] - inner) * side
            self.assertGreater(deep.min(), 0.005, "flush with the wall's inner face, not before it")
            self.assertLess(deep.max(), 0.12)
            self.assertLess(p[:, 1].max(), q[:, 1].max())
            self.assertGreaterEqual(p[:, 2].min(), q[:, 2].min() - 0.01)
            # nobody gets between two: from the wall's top to the coping less than 0.36 m between the middles
            ys = np.unique(np.round([p[p[:, 1] > y][:, 1].min() for y in np.arange(p[:, 1].min() - 0.01, p[:, 1].max() - 0.05, 0.05)], 2))
            self.assertLess(np.diff(ys).max(), 0.36)

    def test_the_screen_s_pipes_lie_in_what_is_solid_for_them(self):
        """The higher pipes at the Outfall's ends: every point of them inside the solid (not before its inner face, not over its top, which leans back), no gap of more than 0.36 m between two, and
        the sloping top is drawn too."""
        t = outside.solid("Boundary screen")
        V = self.V[np.unique(self.T[self.part("steel_works")])]
        self.assertGreater(len(t), 8)
        for side in (-1, 1):
            q = t[np.sign(t[:, :, 0].mean(1)) == side].reshape(-1, 3)
            p = V[(np.sign(V[:, 0]) == side) & (V[:, 1] > 9.6)]
            self.assertGreater(len(p), 200)
            inner = q[:, 0].max() if side < 0 else q[:, 0].min()
            deep = (p[:, 0] - inner) * side                           # from the inner face into the wall
            lo, hi, t0 = q[np.abs(q[:, 0] - inner) < 0.01][:, 1].max(), q[:, 1].max(), np.abs(q[:, 0] - inner).max()
            self.assertGreater(deep.min(), 0.003, "before the face")
            self.assertLess(deep.max(), t0 + 0.001)
            self.assertLess((p[:, 1] - (lo + (hi - lo) * np.maximum(deep, 0) / t0)).max(), 0.02, "over the sloping top")
            self.assertGreaterEqual(p[:, 2].min(), q[:, 2].min() - 0.01)
            self.assertLessEqual(p[:, 2].max(), q[:, 2].max() + 0.01)
            ys = np.unique(np.round(p[deep < 0.13][:, 1], 2))
            self.assertLess(np.diff(ys).max(), 0.36)
            self.assertGreater(p[:, 1].max(), hi - 0.25, "the top is drawn")

    def test_every_run_of_it_is_drawn(self):
        k = ~self.part("steel_works", "land")
        R = Rays(self.V, self.T[k])
        for n in ("Upper Haul mortar", "Boundary foot", "Gatehouse eaves", "Boundary coping"):
            t = outside.solid(n)
            if n == "Boundary coping" and not len(t):
                continue
            c, m = t.mean(1), outside.normals(t)
            d, i = R.cast(c + m * 0.01, -m, 0.03)
            self.assertEqual(int((i < 0).sum()), 0, n)

    def test_the_strip_is_the_land_s_own_ground(self):
        d = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "level", "outside.json")))
        self.assertEqual(int(self.part("land").sum()), d["strip"])
        z = np.load(os.path.join(WORK, "geo", "skin_land.npz"))
        V, T = np.array(d["v"]), np.array(d["t"])[:-d["strip"]]
        c = V[T].mean(1)
        keep = (np.abs(c[:, 0] - 7.75) < 110) & (c[:, 2] > -110) & (c[:, 2] < 36) & (c[:, 1] > -2.2) & ((c[:, 0] < -58) | (c[:, 0] > 74) | (c[:, 2] < -64))
        R = Rays(z["V"].astype(float), z["T"])
        dd, i = R.cast(c[keep] + [0, 5.0, 0], np.tile([0, -1.0, 0], (int(keep.sum()), 1)), 12.0)
        self.assertEqual(int((i < 0).sum()), 0)
        self.assertLess(np.abs(dd - 5.0).max(), 0.05, "solid where the land is drawn")                # (prove_drawn's measure; the grid's line at each side wall is moved to the wall's face)
        self.assertLess(np.percentile(np.abs(dd - 5.0), 98), 0.003)


if __name__ == "__main__":
    unittest.main()
