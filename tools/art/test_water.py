"""Tests of the wet floors and the thread of water (puddles.py).  ART_WORK=... .venv/bin/python tools/art/test_water.py"""
import json
import os
import sys
import unittest

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from world import WORK

GEO = os.path.join(WORK, "geo")


@unittest.skipUnless(os.path.exists(os.path.join(GEO, "skin_flow.npz")), "not built")
class Flow(unittest.TestCase):
    def setUp(self):
        self.z = np.load(os.path.join(GEO, "skin_flow.npz"))

    def test_it_lies_on_the_ground_and_is_seen_from_above(self):
        from rays import Rays
        g = np.load(os.path.join(GEO, "world.npz"))
        R = Rays(g["V"].astype(float), g["T"])
        V, T = self.z["V"], self.z["T"]
        c = V[T].mean(1)
        t, i = R.cast(c + [0, 0.5, 0], np.tile([0, -1.0, 0], (len(c), 1)), 2.0)
        self.assertLess(np.abs(t - 0.5 - 0.004).max(), 0.004)
        n = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
        self.assertTrue((n[:, 1] > 0).all())

    def test_it_runs_most_of_the_channel(self):
        x = self.z["V"][np.unique(self.z["T"])][:, 0]
        self.assertGreater(np.ptp(x), 70.0)


@unittest.skipUnless(os.path.exists(os.path.join(GEO, "wet.json")), "not built")
class Rooms(unittest.TestCase):
    def test_the_cellar_is_wet_and_mirrors_what_is_near(self):
        q = json.load(open(os.path.join(GEO, "wet.json")))
        self.assertGreaterEqual(sum(x["zone"] == "Undercroft" for x in q), 3)
        z = np.load(os.path.join(GEO, "skin_wet.npz"))
        far = z["COL"][:, 1] * 28.0
        k = np.round(z["COL"][:, 0] * 255).astype(int)
        for n, x in enumerate(q):
            if (k == n).any():
                self.assertAlmostEqual(float(far[k == n].mean()), 5.0 if x["zone"] in ("Undercroft", "Turbine hall") else 14.0, delta=0.2)


if __name__ == "__main__":
    unittest.main()
