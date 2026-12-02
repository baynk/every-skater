"""Tests of the far trees' shade (export.in_shade).  ART_WORK=... .venv/bin/python tools/art/test_far.py"""
import json
import os
import sys
import unittest

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import export
import json
from world import WORK

SUN = np.array(json.load(open(os.path.join(WORK, "sky", "sky.json")))["dir"])
SD = SUN[[0, 2]] / np.linalg.norm(SUN[[0, 2]])


def at(*along):
    """Trees on one line towards the sun."""
    return np.array([[SD[0] * t, 0.0, SD[1] * t] for t in along])


class Shade(unittest.TestCase):
    def test_alone(self):
        self.assertEqual(export.in_shade(at(0), np.array([12.0]))[0], 0)

    def test_behind_another(self):
        d = export.in_shade(at(0, 10), np.array([12.0, 12.0]))
        tan = SUN[1] / np.linalg.norm(SUN[[0, 2]])
        self.assertAlmostEqual(d[0], (12 - 10 * tan) / 12, places=2)
        self.assertEqual(d[1], 0)                                      # the one on the sun's side

    def test_too_far_or_beside(self):
        self.assertEqual(export.in_shade(at(0, 35), np.array([12.0, 12.0]))[0], 0)
        P = np.array([[0, 0, 0], [SD[1] * 12, 0, -SD[0] * 12]], float)
        self.assertEqual(export.in_shade(P, np.array([12.0, 12.0])).max(), 0)

    def test_never_all_of_it(self):
        self.assertLessEqual(export.in_shade(at(0, 3), np.array([8.0, 40.0])).max(), 0.9)


class Crowns(unittest.TestCase):
    def test_no_comb(self):
        import land
        n, step = 2400, 1.3
        for con in (np.ones(n), np.zeros(n)):
            y = land.crowns(n, step, con, np.random.default_rng(1))
            top = np.flatnonzero((y > np.roll(y, 1)) & (y >= np.roll(y, -1)))
            gap = np.diff(top) * step
            self.assertGreater(gap.std() / gap.mean(), 0.35)           # no two the same way apart
            self.assertGreater(y[top].std() / y[top].mean(), 0.15)     # nor the same height
            f = np.abs(np.fft.rfft(y - y.mean()))
            self.assertLess(f.max() / np.sqrt((f ** 2).sum()), 0.25)   # no period stands out
        a, b = (land.crowns(n, step, np.full(n, c), np.random.default_rng(2)) for c in (1.0, 0.0))
        self.assertGreater(a.max(), b.max())                           # firs stand up


GEO = os.path.join(WORK, "geo")


@unittest.skipUnless(os.path.exists(os.path.join(GEO, "trees_far.json")), "not built")
class Woods(unittest.TestCase):
    def test_on_the_hills_at_least_three_kinds_of_every_age_and_none_like_a_ball(self):
        import dam
        far = json.load(open(os.path.join(GEO, "far.json")))
        kinds = json.load(open(os.path.join(GEO, "trees_far.json")))
        P = np.array([f[:3] for f in far], float)
        h = np.array([f[3] for f in far], float)
        k = np.array([kinds[int(f[4])]["kind"] for f in far])
        hue = np.array([f[6] for f in far], float)
        for sp in dam.DAMS:
            on = dam.shoulder(sp, P[:, 0], P[:, 2])[0] > 0.45
            self.assertGreater(on.sum(), 800, sp["name"])
            q = {n: int((on & (k == n)).sum()) for n in set(k[on])}
            many = [n for n, c in q.items() if c >= 15]
            larch = int((on & (k == "spruce") & (hue > 1.2)).sum())
            self.assertGreaterEqual(len(many) + (larch >= 15), 3, "%s: %s, larches %d" % (sp["name"], q, larch))
            fir = on & (k == "spruce")
            lo, hi = np.percentile(h[fir], [8, 95])
            self.assertGreater(hi / max(lo, 0.1), 2.2, "all of an age")
            # a storm has been there: some are broken off, some dead, and there are gaps, so that a ridge is no saw
            broken = int((fir & (hue < -1.5)).sum())
            self.assertTrue(0.04 < broken / fir.sum() < 0.16, "%s: %d of %d broken" % (sp["name"], broken, fir.sum()))
            self.assertGreater((on & (k == "bare")).sum(), 0.02 * on.sum())
            # (judges, Nov 28: "the same cone tree many times") one in seven is no fir but stands in colour between them
            other = on & (np.isin(k, ["grove", "poplar", "lime", "maple", "birch"]) | ((k == "spruce") & (hue > 1.2)))
            self.assertGreater(other.sum(), 0.14 * on.sum(), "%s: %d of %d in colour" % (sp["name"], other.sum(), on.sum()))
            # what has a round crown and autumn's colours stands in groves low down, not by itself among the firs
            rnd = np.flatnonzero(on & np.isin(k, ["grove", "poplar", "lime", "maple", "birch"]))
            if len(rnd) > 4:
                X = P[rnd][:, [0, 2]]
                d = np.sort(np.linalg.norm(X[:, None] - X[None], axis=2), axis=1)[:, 2]
                self.assertLess((d > 16.0).mean(), 0.06, "%s: single balls" % sp["name"])


class Hamlet(unittest.TestCase):
    def test_it_stands_on_the_ground_every_face_looks_out_and_is_not_dear(self):
        import hamlet
        import land
        from meshkit import Mesh
        L = land.Land()
        m = Mesh()
        hamlet.build(m, L)
        a = m.arrays()
        self.assertLess(len(a["T"]), 9000)
        p = a["V"][a["T"]]
        g = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
        ok = np.linalg.norm(g, axis=1) > 1e-8
        self.assertLess(((g * a["N"][a["T"]].mean(1)).sum(1)[ok] < 0).mean(), 0.005)
        for h in hamlet.HOUSES + [hamlet.CHAPEL]:
            y = hamlet.ground(L, h[0], h[1])
            around = [hamlet.ground(L, h[0] + dx, h[1] + dz) for dx in (-4, 4) for dz in (-3, 3)]
            self.assertLess(max(around) - y, 1.0, h)                         # the ground does not come up to the sills
            self.assertGreater(min(around), y - 1.2, h)                      # nor is a foundation in the air
            self.assertGreater(float(L.outside(h[0], h[1])), 55.0)
        # nothing is in another's house
        H = [(h[0], h[1], max(h[2], h[3]) / 2) for h in hamlet.HOUSES] + [(hamlet.CHAPEL[0], hamlet.CHAPEL[1], 6.5)]
        for i in range(len(H)):
            for j in range(i):
                self.assertGreater(np.hypot(H[i][0] - H[j][0], H[i][1] - H[j][1]), 0.8 * (H[i][2] + H[j][2]), (i, j))

    def test_no_tree_is_in_its_way(self):
        import hamlet
        if not os.path.exists(os.path.join(GEO, "far.json")):
            self.skipTest("not built")
        for f in json.load(open(os.path.join(GEO, "far.json"))):
            self.assertFalse(hamlet.clear(f[0], f[2], f[3]), f[:4])


class People(unittest.TestCase):
    def test_a_figure_is_a_mans_size_and_stands_on_the_ground(self):
        import land
        from meshkit import Mesh
        for pose in ("leans", "walks", "fishes"):
            m = Mesh()
            land.figure(m, (3.0, 2.0, 5.0), (0.0, 1.0), pose, "steel_red")
            a = m.arrays()
            V = a["V"]
            body = np.isin(a["slot"], [list(a["slots"]).index(s) for s in ("steel_red", "steel_dark", "brick_clay")])
            b = V[np.unique(a["T"][body])]
            self.assertAlmostEqual(b[:, 1].min(), 2.0, delta=0.04)
            self.assertTrue(1.5 < b[:, 1].max() - 2.0 < 1.95, pose)
            self.assertLess(np.hypot(b[:, 0] - 3, b[:, 2] - 5).max(), 0.95)
            self.assertLess(len(a["T"]), 900)

    def test_they_stand_where_nobody_rides(self):
        import land
        L = land.Land()
        for p, d, pose, coat in L.figures():
            self.assertGreater(float(L.outside(p[0], p[2])), 20.0)


if __name__ == "__main__":
    unittest.main()
