"""Tests of traces.py (shapes alone).  .venv/bin/python tools/art/test_traces.py"""
import json
import os
import sys
import unittest

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import traces
from meshkit import Mesh
from world import LEVEL


class D:
    def __init__(self):
        self.M, self.meta, self.notes = Mesh(), json.load(open(os.path.join(LEVEL, "meta.json"))), {}

    def count(self, k, n=1):
        self.notes[k] = n


class Traces(unittest.TestCase):
    def test_every_face_looks_out(self):
        for make in (lambda m, r: traces.bag(m, (0, 0, 0), (0, 0, 1), "a", "b", r), lambda m, r: traces.jumper(m, (0, 1, 0), (1, 0, 0), (0, 0, 1), "a", r), lambda m, r: traces.board(m, (0, 0, 0), (1, 0, 0), (0, 1, 0), "a", r),
                     lambda m, r: traces.bottle(m, (0, 0, 0), r), lambda m, r: traces.radio(m, (0, 0, 0), (0, 0, 1), r)):
            m = Mesh()
            make(m, np.random.default_rng(1))
            a = m.arrays()
            p = a["V"][a["T"]]
            g = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
            ok = np.linalg.norm(g, axis=1) > 1e-8
            c = (g * a["N"][a["T"]].mean(1)).sum(1)[ok]
            self.assertLess((c < 0).mean(), 0.01)
            self.assertTrue(np.isfinite(a["V"]).all() and np.isfinite(a["N"]).all())

    def test_sizes(self):
        for make, lo, hi in ((lambda m, r: traces.bag(m, (0, 0, 0), (0, 0, 1), "a", "b", r), (0.28, 0.40, 0.2), (0.40, 0.56, 0.36)), (lambda m, r: traces.board(m, (0, 0, 0), (1, 0, 0), (0, 1, 0), "a", r), (0.78, 0.07, 0.18), (0.84, 0.20, 0.23)),
                             (lambda m, r: traces.bottle(m, (0, 0, 0), r), (0.05, 0.2, 0.05), (0.08, 0.24, 0.08))):
            m = Mesh()
            make(m, np.random.default_rng(1))
            s = np.ptp(m.arrays()["V"], axis=0)
            self.assertTrue((s >= lo).all() and (s <= hi).all(), s)

    def test_the_rails_lie_in_a_level_floor(self):
        d = D()
        self.assertGreater(traces.tracks(d), 6)
        a = d.M.arrays()
        self.assertTrue((a["N"][:, 1] > 0.99).all())
        p = a["V"][a["T"]]
        self.assertTrue((np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])[:, 1] > 0).all())
        C = np.fromfile(os.path.join(LEVEL, "col.bin"), "<f4").reshape(-1, 3, 3).astype(float)
        from rays import Rays
        R = Rays(C.reshape(-1, 3), np.arange(len(C) * 3).reshape(-1, 3))
        V = a["V"]
        t, i = R.cast(V + [0, 1.0, 0], np.tile([0, -1.0, 0], (len(V), 1)), 5.0)
        up = V[:, 1] - (V[:, 1] + 1.0 - t)
        self.assertTrue((i >= 0).all())
        self.assertGreater(up.min(), 0.0005)                          # none is under the floor
        self.assertLess(up.max(), 0.012)                              # and none stands out of it

    def test_they_lie_on_what_nobody_rides(self):
        """What stands up lies out of everybody's reach (walls' tops over 9 m, the hut's and the van's roofs); on a drum only what is flat, and within its lid."""
        d = D()
        n = traces.fit(d)
        self.assertGreaterEqual(n, 7)
        a = d.M.arrays()
        self.assertLess(len(a["T"]), 16000)
        V = a["V"]
        left = V[:, 1] < 9.0
        for q in d.meta["props"]:
            if q["kind"] not in traces.ON or not left.any():
                continue
            r = np.hypot(V[:, 0] - q["pos"][0], V[:, 2] - q["pos"][2])
            up = V[:, 1] - (q["pos"][1] + q["size"][1])
            half = max(q["size"][0], q["size"][2]) / 2
            if q["kind"] == "drums":
                on = left & (r < half) & (up > -0.01) & (up < 0.05)
            elif q["kind"] in ("hut", "van"):
                on = left & (r < half * 1.5) & (up > -0.02) & (up < 0.5)
            else:
                continue
            left &= ~on
        self.assertEqual(int(left.sum()), 0, V[left][:5])



if __name__ == "__main__":
    unittest.main()
