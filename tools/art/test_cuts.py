"""Tests of cuts.py.  .venv/bin/python tools/art/test_cuts.py"""
import os
import sys
import unittest

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cuts

BOX = [dict(name="x", lo=(1.0, 1.0, -0.1), hi=(2.0, 3.0, 0.1))]


def area(V, T):
    p = V[T]
    return np.linalg.norm(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]), axis=1).sum() / 2


class Cuts(unittest.TestCase):
    def wall(self, z=0.0):
        x, y = np.meshgrid(np.linspace(0, 4, 3), np.linspace(0, 4, 4), indexing="ij")
        V = np.column_stack([x.ravel(), y.ravel(), np.full(x.size, z)])
        T = []
        for i in range(2):
            for j in range(3):
                a = i * 4 + j
                T += [(a, a + 4, a + 1), (a + 1, a + 4, a + 5)]
        return V, np.array(T)

    def test_the_hole_is_as_big_as_the_cut_and_everything_else_stays(self):
        V, T = self.wall()
        (P, U), T2 = cuts.apply([V, V[:, :2] * 0.5], T, BOX)
        self.assertAlmostEqual(area(P, T2), 16.0 - 2.0, places=6)
        c = P[T2].mean(1)
        self.assertFalse(((c[:, 0] > 1) & (c[:, 0] < 2) & (c[:, 1] > 1) & (c[:, 1] < 3)).any())
        self.assertTrue(np.allclose(U, P[:, :2] * 0.5))                       # what goes along is right at the new corners
        n = np.cross(P[T2][:, 1] - P[T2][:, 0], P[T2][:, 2] - P[T2][:, 0])
        self.assertTrue((n[:, 2] * np.sign(np.cross(V[T[0]][1] - V[T[0]][0], V[T[0]][2] - V[T[0]][0])[2]) > 0).all())      # none is turned round

    def test_what_lies_elsewhere_is_not_touched(self):
        V, T = self.wall(5.0)
        (P,), T2 = cuts.apply([V], T, BOX)
        self.assertIs(P, V)
        self.assertIs(T2, T)
        # a floor that goes through under it neither
        F = V[:, [0, 2, 1]] - [0, 4, 2]
        (P,), T2 = cuts.apply([F], T, BOX)
        self.assertEqual(len(T2), len(T))

    def test_whoever_paints_there_is_told(self):
        b = cuts.CUTS[0]
        mid = (np.array(b["lo"]) + b["hi"]) / 2
        self.assertTrue(cuts.covers(mid)[0])
        self.assertFalse(cuts.covers(mid + [3, 0, 0])[0])


class Grille(unittest.TestCase):
    """The bars are drawn with the place and throw shadows as the rectifier's own: the same bars."""

    def test_it_is_the_one_the_rectifier_has(self):
        import re
        g = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "src", "art", "rectifier.gd")).read()
        val = lambda n: float(re.search(r"const %s := ([\d.]+)" % n, g)[1])
        self.assertEqual((val("SPACING"), val("THICK"), val("FACE")), (cuts.SPACING, cuts.THICK, cuts.FACE))
        self.assertEqual(tuple(float(x) for x in re.search(r"const RAILS := \[([\d., ]+)\]", g)[1].split(",")), cuts.RAILS)
        self.assertIn("SHADOWS_ONLY", g)
        self.assertIn("var n := roundi((HI.x - LO.x) / SPACING)", g)                                              # (as many of them: a different rounding made one more, and their shadows beat)
        self.assertAlmostEqual((cuts.CUTS[0]["hi"][0] - cuts.CUTS[0]["lo"][0]) / cuts.SPACING, 25.0, places=6)

    def test_it_is_flush_and_nobody_gets_through(self):
        a = cuts.grille().arrays()
        V, T = a["V"], a["T"]
        self.assertLess(len(T), 1400)
        lo, hi = np.array(cuts.CUTS[0]["lo"]), np.array(cuts.CUTS[0]["hi"])
        self.assertTrue((V[:, :2] >= lo[:2] - 1e-6).all() and (V[:, :2] <= hi[:2] + 1e-6).all())
        self.assertTrue((V[:, 2] >= cuts.FACE - 0.001).all() and (V[:, 2] <= cuts.FACE + 0.051).all())          # within the wall, nothing proud of it
        from rays import Rays
        R = Rays(V, T)
        x = np.arange(lo[0] + 0.05, hi[0] - 0.05, 0.004)
        t, i = R.cast(np.column_stack([x, np.full(len(x), 1.35), np.full(len(x), 8.6)]), np.tile([0, 0, 1.0], (len(x), 1)), 3.0)
        open_ = np.flatnonzero(i < 0)
        runs = np.split(open_, np.flatnonzero(np.diff(open_) > 1) + 1)
        self.assertLess(max(len(r) for r in runs) * 0.004, 0.077)
        n = np.cross(V[T][:, 1] - V[T][:, 0], V[T][:, 2] - V[T][:, 0])
        self.assertGreater((np.einsum("ij,ij->i", n, a["N"][T].sum(1)) > 0).mean(), 0.99)


class Place(unittest.TestCase):
    def test_behind_the_rectifiers_grille_there_is_room_in_the_wall(self):
        """The cell lies wholly within what is solid: nothing of it comes out on the other side or under the bank."""
        from world import LEVEL
        from rays import Rays
        C = np.fromfile(os.path.join(LEVEL, "col.bin"), "<f4").reshape(-1, 3, 3).astype(float)
        R = Rays(C.reshape(-1, 3), np.arange(len(C) * 3).reshape(-1, 3))
        lo, hi = np.array(cuts.CUTS[0]["lo"]), np.array(cuts.CUTS[0]["hi"])
        for x in np.linspace(lo[0], hi[0], 7):
            for y in np.linspace(lo[1], hi[1], 5):
                t, i = R.cast(np.array([[x, y, 8.6]]), np.array([[0, 0, 1.0]]), 3.0)
                self.assertTrue(i[0] >= 0 and abs(8.6 + t[0] - 9.5) < 0.004, (x, y, 8.6 + t[0]))           # the wall's face is there, flat
            for z in (9.6, 10.0, 10.36):
                t, i = R.cast(np.array([[x, 6.0, z]]), np.array([[0, -1.0, 0]]), 8.0)
                self.assertGreater(6.0 - t[0], hi[1] + 0.25, (x, z))                                      # the deck over it


    def test_nothing_is_fixed_over_it(self):
        import json
        from world import WORK
        p = os.path.join(WORK, "geo", "dress.json")
        if not os.path.exists(p):
            self.skipTest("not built")
        lo, hi = np.array(cuts.CUTS[0]["lo"]) - [0, 0, 0.1], np.array(cuts.CUTS[0]["hi"]) + [0, 0, 0.1]
        for q in json.load(open(p))["fixed"]:
            c, h = np.array(q["p"]), np.array([q["w"] / 2, q["h"] / 2, 0.02])
            self.assertFalse(((c + h > lo) & (c - h < hi)).all() and abs(q["n"][2]) > 0.9, q)


if __name__ == "__main__":
    unittest.main()
