"""Other people: numbers of them. .venv/bin/python -W ignore tools/art/test_people.py"""
import os
import sys
import unittest

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import people as P  # noqa: E402

RAW = os.path.join(P.WORK, "people")
HAVE = os.path.exists(os.path.join(RAW, "raw_%s.npz" % P.CAST[0]["who"]))


class Pure(unittest.TestCase):
    def test_polar_gives_rotations(self):
        rng = np.random.default_rng(1)
        R = P.polar(rng.normal(size=(50, 3, 3)))
        self.assertLess(np.abs(R @ R.transpose(0, 2, 1) - np.eye(3)).max(), 1e-9)
        self.assertTrue((np.linalg.det(R) > 0.99).all())

    def test_a_clip_has_no_seam(self):
        n = 90
        G = np.tile(np.eye(4), (n, 1, 1, 1))
        G[:, 0, 0, 3] = np.linspace(0, 1, n)                 # it drifts: end and beginning are a metre apart
        S = P.seamless(G)
        step = np.abs(np.diff(np.append(S[:, 0, 0, 3], S[0, 0, 0, 3])))
        self.assertLess(step.max(), 0.15)

    def test_uv_of_parts_do_not_meet(self):
        uv = np.random.default_rng(2).uniform(0, 1, (300, 2))
        k = np.repeat([0, 1, 2], 100)
        q = P.place_uv(uv, k)
        self.assertTrue((q[:100, 1] < 0.667).all() and (q[100:, 1] > 0.666).all())
        self.assertTrue((q[100:200, 0] < 0.5).all() and (q[200:, 0] > 0.5).all())


@unittest.skipUnless(HAVE, "not read yet (bl_people.py)")
class Built(unittest.TestCase):
    def test_each_is_a_persons_size_on_the_ground_and_whole(self):
        for c in P.CAST:
            raw = dict(np.load(os.path.join(RAW, "raw_%s.npz" % c["who"])))
            self.assertTrue(1.6 < np.ptp(raw["P"][:, 1]) < 1.95, c["id"])
            # its left is at +x, it looks to +z
            names = [str(n) for n in raw["names"]]
            self.assertGreater(raw["rest"][names.index("Bip01 L UpperArm")][0, 3], 0.05)
            toe, foot = raw["rest"][names.index("Bip01 L Toe0")][2, 3], raw["rest"][names.index("Bip01 L Foot")][2, 3]
            self.assertGreater(toe, foot)
            # normals look out: the faces' own turn agrees
            t = raw["T"]
            f = np.cross(raw["P"][t[:, 1]] - raw["P"][t[:, 0]], raw["P"][t[:, 2]] - raw["P"][t[:, 0]])
            self.assertGreater(((f * raw["N"][t].mean(1)).sum(1) > 0).mean(), 0.97, c["id"])
            for what in ("does", "glad"):
                if not c[what]:
                    continue
                k = np.load(os.path.join(RAW, "clip_%s.npz" % c[what]))
                G = P.fit(raw, k["G"], k["names"])
                S = P.skins(raw, P.seamless(G) if what == "does" else G)
                P.settle(raw, S)
                low = np.array([P.shape(raw, S[j])[:, 1].min() for j in range(0, len(S), 7)])
                self.assertLess(np.abs(low).max(), 0.09, "%s %s leaves the ground" % (c["id"], what))
                X = P.shape(raw, S[len(S) // 2])
                self.assertLess(np.ptp(X[:, 0]), 1.9)
                self.assertLess(np.ptp(X[:, 1]), 2.3)
                # no bone is torn off: edges keep their length nearly
                e = t[:, :2]
                a = np.linalg.norm(raw["P"][e[:, 0]] - raw["P"][e[:, 1]], axis=1)
                b = np.linalg.norm(X[e[:, 0]] - X[e[:, 1]], axis=1)
                self.assertLess(np.percentile(np.abs(b - a), 99.0), 0.05, "%s %s" % (c["id"], what))
                # from picture to picture nothing goes faster than the clip itself has it (clapping hands go five metres a second)
                R = P.skins(raw, G)
                P.settle(raw, R)
                own = max(np.percentile(np.linalg.norm(P.shape(raw, R[j + 1]) - P.shape(raw, R[j]), axis=1), 99.5) for j in range(len(R) - 1))
                self.assertLess(own, 0.40)
                q = [P.shape(raw, S[j]) for j in (0, 1, 2, len(S) - 1)]
                for a_, b_ in ((0, 1), (1, 2)):
                    self.assertLess(np.percentile(np.linalg.norm(q[b_] - q[a_], axis=1), 99.5), max(0.14, 1.05 * own), "%s %s" % (c["id"], what))
                if what == "does":
                    self.assertLess(np.percentile(np.linalg.norm(q[0] - q[3], axis=1), 99.5), 0.14, "%s: a seam" % c["id"])


if __name__ == "__main__":
    unittest.main()
