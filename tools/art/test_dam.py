"""Tests of dam.py: the shape alone (no bake, no work folder wanted).  .venv/bin/python tools/art/test_dam.py"""
import os
import sys
import unittest

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import dam

SITE = ((-51.5, -58.5), (67.0, 37.0))                                  # what can be ridden, and the walls round it
MID = np.array([8.0, -10.0])


class Arc(unittest.TestCase):
    def test_straight_and_bent(self):
        p, n, L = dam.arc((0, 0), (10, 0), 0, 5)
        self.assertAlmostEqual(L, 10)
        p2, n2, L2 = dam.arc((0, 0), (10, 0), 2, 21)
        self.assertGreater(L2, 10)
        np.testing.assert_allclose(p2[[0, -1]], [(0, 0), (10, 0)], atol=1e-6)
        mid = p2[10]
        self.assertAlmostEqual(abs(mid[1]), 2, places=5)
        self.assertGreater(n2[10] @ -mid, 0)                           # bulges away from where its faces look
        np.testing.assert_allclose(np.linalg.norm(n2, axis=1), 1, atol=1e-9)

    def test_they_look_at_the_place(self):
        for s in dam.DAMS:
            p, n, _ = dam.arc(s["a"], s["b"], s["sag"], 41)
            to = MID - p
            c = (n * to).sum(1) / np.linalg.norm(to, axis=1)
            self.assertGreater(c.min(), 0.15, s["name"])
            up = p[20] - (np.array(s["a"]) + s["b"]) / 2
            self.assertLess(up @ (MID - p[20]), 0, s["name"] + " bulges towards the place")


class Profile(unittest.TestCase):
    def test_down_and_out(self):
        q, s = dam.profile(29.0, 0.3)
        self.assertTrue((np.diff(q[1:, 1]) < 0).all())
        self.assertTrue((np.diff(q[1:, 0]) >= -1e-9).all())
        self.assertAlmostEqual(q[-1, 1], -29.0, places=3)
        self.assertAlmostEqual(s[1], 0.0)
        self.assertLess(np.diff(s).max(), 3.2)


class Shape(unittest.TestCase):
    def setUp(self):
        self.d = [dam.Dam(s) for s in dam.DAMS]

    def test_the_face_faces_out(self):
        for d in self.d:
            V, N, UV, T, C = d.face()
            p = V[T]
            g = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
            self.assertTrue(((g * N[T].mean(1)).sum(1) > 0).all())
            mid = len(d.s) // 2
            out = np.array([d.N[mid, 0], 0, d.N[mid, 1]])
            self.assertGreater((N @ out).mean(), 0.5)
            self.assertAlmostEqual(V[:, 1].max(), d.k["lip"], delta=0.02)
            self.assertAlmostEqual(V[:, 1].min(), d.k["foot"], delta=0.02)

    def test_water_comes_down_between_the_piers_only(self):
        for d in self.d:
            V, N, UV, T, C = d.face()
            wet = C[:, 0] > 0.01
            s = UV[wet, 0]
            self.assertGreater(wet.sum(), 100)
            self.assertGreater(s.min(), d.piers[0])
            self.assertLess(s.max(), d.piers[-1])
            near = np.abs(UV[:, 0][:, None] - d.piers[None]).min(1) < 0.6
            self.assertEqual(C[near, 0].max(), 0)

    def test_the_stones_lie_the_right_way_round(self):
        for d in self.d:
            m = d.stone().arrays()
            p = m["V"][m["T"]]
            g = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
            L = np.linalg.norm(g, axis=1)
            self.assertGreater(L.min(), 1e-6)
            c = (g / L[:, None] * m["N"][m["T"]].mean(1)).sum(1)
            self.assertGreater(c.min(), 0.9)

    def test_it_is_out_of_reach(self):
        for d in self.d:
            for V in (d.face()[0], d.stone().arrays()["V"]):
                dx = np.maximum(np.maximum(SITE[0][0] - V[:, 0], V[:, 0] - SITE[1][0]), 0)
                dz = np.maximum(np.maximum(SITE[0][1] - V[:, 2], V[:, 2] - SITE[1][1]), 0)
                self.assertGreater(np.hypot(dx, dz).min(), 12.0, d.k["name"])

    def test_not_too_much_of_it(self):
        n = 0
        for d in self.d:
            m = d.stone().arrays()
            T = dam.split(m["V"], m["N"], m["UV"], m["T"], m["COL"], d.k.get("fine", 2.6))[3]
            n += len(d.face()[3]) + len(T)
            self.assertLess(len(d.face()[3]) + len(T), 32000, d.k["name"])
        print("triangles", n)


class Split(unittest.TestCase):
    def test_no_side_too_long_and_no_area_lost(self):
        V = np.array([[0, 0, 0], [8, 0, 0], [0, 6, 0]], float)
        N = np.tile([0, 0, 1.0], (3, 1))
        v, n, uv, t, c = dam.split(V, N, V[:, :2], [(0, 1, 2)], np.zeros((3, 4)), 2.0)
        p = v[t]
        e = np.linalg.norm(p - np.roll(p, 1, 1), axis=2)
        self.assertLessEqual(e.max(), 2.0 + 1e-9)
        a = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
        self.assertTrue((a[:, 2] > 0).all())
        self.assertAlmostEqual(a[:, 2].sum() / 2, 24.0)


class Land(unittest.TestCase):
    def test_hills_meet_the_wall_and_the_floor_is_free(self):
        for d in dam.DAMS:
            D = dam.Dam(d)
            ends = np.array([D.P[0], D.P[-1]])
            h = dam.ground(np.full(2, 3.0), ends[:, 0], ends[:, 1])
            self.assertGreater(h.min(), d["lip"] + d["road"] - 2.0, d["name"])
            foot = D.at(np.linspace(0.3, 0.7, 9) * D.L, np.full(9, D.prof[-1, 0] + 12.0), d["foot"])
            h = dam.ground(np.full(9, 6.0), foot[:, 0], foot[:, 2])
            self.assertLess(h.max(), d["foot"] + 0.3, d["name"])

    def test_the_place_itself_stays_as_it_is(self):
        x, z = np.meshgrid(np.linspace(-54, 69, 60), np.linspace(-58, 60, 60))
        h = np.full(x.shape, 4.0)
        np.testing.assert_allclose(dam.ground(h, x, z), h, atol=0.35)

    def test_trees_in_the_way_are_low(self):
        k = dict(a=(100.0, -50.0), b=(100.0, 50.0), lip=40.0, foot=0.0, eyes=((0.0, 4.0, 0.0),))
        self.assertAlmostEqual(dam.cap((50.0, 0.0), [k], low=0.5), 12.0)
        self.assertEqual(dam.cap((50.0, 60.0), [k]), np.inf)
        self.assertEqual(dam.cap((120.0, 0.0), [k]), np.inf)           # behind it


    def test_where_the_land_itself_is_in_the_way_trees_are_as_tall_as_they_like(self):
        k = dict(a=(100.0, -50.0), b=(100.0, 50.0), lip=40.0, foot=0.0, eyes=((0.0, 4.0, 0.0),))
        self.assertAlmostEqual(dam.room((50.0, 0.0), 3.0, [k], low=0.5), 9.0)
        self.assertEqual(dam.room((50.0, 0.0), 13.0, [k], low=0.5), np.inf)
        self.assertEqual(dam.room((50.0, 60.0), 3.0, [k]), np.inf)

    def test_no_hill_stands_before_the_river_view(self):
        # (580, the panel's "model for every other view": from the parapet over the weir into the valley. What closes it on the left is no higher than a wood's edge, but for the last eighth of the picture)
        eye = np.array([56.3, 4.4, 32.4])
        f = np.arctan2(-0.54, 0.84)
        best = 0.0
        for a in np.radians(np.linspace(-38, 47, 60)):
            d = np.array([np.sin(f - a), np.cos(f - a)])
            t = np.linspace(40, 420, 90)
            h = dam.ground(np.full(t.shape, 3.0), eye[0] + d[0] * t, eye[2] + d[1] * t)
            best = max(best, np.degrees(np.arctan2(h - eye[1], t)).max())
        self.assertLess(best, 14.0)

    def test_the_hills_have_an_outline_of_their_own(self):
        """Round hills with a tree on every metre looked like a model railway (critic of round 2): seen from the place, each has several tops, not alike."""
        import land
        L = land.Land()
        for sp, e in ((dam.DAMS[0], (17.0, 6.0, -36.0)), (dam.DAMS[1], (-20.0, 4.0, -8.0))):
            a, b = np.array(sp["a"]), np.array(sp["b"])
            mid = (a + b) / 2
            az = np.arctan2(mid[1] - e[2], mid[0] - e[0]) + np.radians(np.arange(-50, 50, 0.25))
            r = np.arange(40, 420, 3.0)
            Y = L.h(e[0] + np.cos(az)[:, None] * r, e[2] + np.sin(az)[:, None] * r)
            el = np.degrees(np.arctan2(Y - e[1], r)).max(1)
            i = np.arange(1, len(el) - 1)
            tops = i[(el[i] > el[i - 1]) & (el[i] >= el[i + 1])]
            tops = [k for k in tops if el[k] - max(el[max(0, k - 60):k].min(), el[k + 1:k + 61].min()) > 0.35]
            self.assertGreaterEqual(len(tops), 3, sp["name"])
            # no even curve fits it: what is left over a dome (a parabola through it) is more than a degree somewhere
            x = np.linspace(-1, 1, len(el))
            self.assertGreater(np.abs(el - np.polyval(np.polyfit(x, el, 2), x)).max(), 1.0, sp["name"])

    def test_the_sun_reaches_the_falls(self):
        sun = np.array([-0.7254, 0.3907, 0.5667])
        for spec, least in zip(dam.DAMS, (0.55, 0.60)):
            d = dam.Dam(spec)
            s = np.linspace(d.piers[0], d.piers[-1], 15)
            got = []
            for f in (0.25, 0.5, 0.75):
                y = spec["lip"] - f * d.H
                p = d.at(s, np.interp(-f * d.H, d.prof[::-1, 1], d.prof[::-1, 0]) + 0.5, y)
                n = np.array([d.frame(q)[2] for q in s])
                t = np.linspace(2, 260, 90)
                q = p[:, None] + sun * t[None, :, None]
                h = dam.ground(np.full(q.shape[:2], 3.0), q[..., 0], q[..., 2])
                got.append(((h < q[..., 1]).all(1)) & (n @ sun > -0.2))
            self.assertGreater(np.mean(got), least, spec["name"])


class Light(unittest.TestCase):
    def test_turned(self):
        d = dam.hemisphere(64)
        self.assertGreater(d[:, 1].min(), 0)
        N = np.array([[0, 0, 1.0], [0.6, 0.8, 0]])
        q = dam.turned(N, d)
        self.assertTrue(((q * N[:, None]).sum(2) > 0).all())


if __name__ == "__main__":
    unittest.main()
