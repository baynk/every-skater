"""Tests of what is painted on the place: the letters' atlas, finding places by name, cutting a mark to the triangles below it, coats, and the built skin itself.
Run: .venv/bin/python -W ignore -m unittest tools/art/test_paint.py"""
import json
import os
import re
import sys
import unittest

import cv2
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import anchors
from world import ROOT, WORK


def quarter(r=2.5, width=12.0, turn=70.0, nseg=9, x0=0.0):
    """A bank that curves up: along x, rising towards -z (its face looks at +z), smooth normals."""
    a = np.radians(np.linspace(0, turn, nseg + 1))
    z, y = -r * np.sin(a), r * (1 - np.cos(a))
    nz, ny = np.sin(a), np.cos(a)
    V, N, T = [], [], []
    for i in range(nseg + 1):
        for x in (x0, x0 + width):
            V.append((x, y[i], z[i]))
            N.append((0, ny[i], nz[i]))
    for i in range(nseg):
        p, q, s, t = 2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2
        T += [(p, q, s), (p, s, t)]
    return np.array(V), np.array(N), np.array(T)


def bowl(R=5.0, r=1.6, nseg=48, rings=8):
    """The inside of a round bowl: flat floor edge at radius R - r, up to vertical-ish at R."""
    a = np.linspace(0, np.radians(80), rings + 1)
    th = np.linspace(0, 2 * np.pi, nseg + 1)
    V, N, T = [], [], []
    for i, x in enumerate(a):
        rr, y = R - r + r * np.sin(x), r * (1 - np.cos(x))
        for t in th:
            V.append((rr * np.cos(t), y, rr * np.sin(t)))
            N.append((-np.sin(x) * np.cos(t), np.cos(x), -np.sin(x) * np.sin(t)))
    m = nseg + 1
    for i in range(rings):
        for j in range(nseg):
            p, q, s, t = i * m + j, i * m + j + 1, (i + 1) * m + j + 1, (i + 1) * m + j
            T += [(p, s, q), (p, t, s)]
    V, N, T = np.array(V), np.array(N), np.array(T)
    n = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    if (n * N[T].mean(1)).sum() < 0:
        T = T[:, [0, 2, 1]]
    return V, N, T


def surf(V, N, T):
    return anchors.Surface(V, N, T, np.zeros(len(T), int), ["conc"])


class Letters(unittest.TestCase):
    def setUp(self):
        self.im = cv2.imread(os.path.join(WORK, "tex", "letters.png"), cv2.IMREAD_UNCHANGED)
        self.meta = json.load(open(os.path.join(WORK, "geo", "letters.json")))

    def test_has_all(self):
        for c in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-/&+":
            self.assertIn(c, self.meta)
        for c in ("bar", "disc", "ring", "arrow", "tri", "solid"):
            self.assertIn(c, self.meta)

    def test_nothing_runs_into_the_next_cell(self):
        h, w = self.im.shape[:2]
        for c, q in self.meta.items():
            if c in ("bar", "solid"):
                continue
            x0, y0, x1, y1 = (int(round(v * s)) for v, s in zip(q["uv"], (w, h, w, h)))
            cell = self.im[y0:y1, x0:x1, 2]
            rim = np.concatenate([cell[0], cell[-1], cell[:, 0], cell[:, -1]])
            self.assertLess(rim.max(), 60, c)                        # well under half: outside the outline
            self.assertGreater((cell > 127).mean(), 0.005, c)

    def test_stencil_is_inside_the_letter(self):
        self.assertTrue((self.im[..., 1].astype(int) <= self.im[..., 2].astype(int) + 8).all())

    def test_ink_boxes(self):
        for c in "AHOQ1.":
            q = self.meta[c]["ink"]
            self.assertEqual(len(q), 4, c)                          # x0, x1, y0, y1 in cap heights from the cell's middle
            self.assertLess(q[0], q[1])
            self.assertLess(q[2], q[3])
        self.assertAlmostEqual(self.meta["H"]["ink"][3] - self.meta["H"]["ink"][2], 1.0, delta=0.03)


class Cut(unittest.TestCase):
    def setUp(self):
        self.s = surf(*quarter())

    def frame(self, x=6.0, rise=30.0):
        a = np.radians(rise)
        p = np.array([x, 2.5 * (1 - np.cos(a)), -2.5 * np.sin(a)])
        f = self.s.on(p, np.array([0, np.cos(a), np.sin(a)]))
        self.assertIsNotNone(f)
        return f

    def test_frame(self):
        f = self.frame()
        self.assertTrue(np.allclose(f.h, [1, 0, 0], atol=1e-3))      # the bank looks at +z; who looks at it has +x on the right
        self.assertTrue(np.allclose(f.n, [0, np.cos(np.radians(30)), np.sin(np.radians(30))], atol=0.06))
        self.assertGreater(f.u[1], 0.4)
        self.assertTrue(np.allclose(np.cross(f.h, f.u), f.n, atol=1e-6))

    def test_area_and_distance(self):
        f = self.frame()
        q = self.s.decal(f, (-0.4, -0.5, 0.4, 0.5))
        flat = sum(anchors.area2(xy) for _, _, xy, _ in q)
        self.assertAlmostEqual(flat, 0.8, delta=0.004)               # all of the rectangle is covered, nothing twice
        for X, n, xy, t in q:
            d = ((X - self.s.V[self.s.T[t, 0]]) @ self.s.FN[t])
            self.assertTrue(((d > 0.0015) & (d < 0.0045)).all(), d)
            self.assertTrue((n @ self.s.FN[t] > 0.9).all())

    def test_turned_away_is_left_out(self):
        f = self.frame(rise=4)
        q = self.s.decal(f, (-0.4, -0.2, 0.4, 2.4), depth=3.0)       # the rectangle would reach up the steep part
        self.assertTrue(all(self.s.FN[t] @ f.n > 0.5 for _, _, _, t in q))

    def test_walk_straight(self):
        f = self.frame(x=3)
        g = self.s.walk(f, 4.0)
        self.assertAlmostEqual(g.p[0], 7.0, delta=0.02)
        self.assertAlmostEqual(g.p[1], f.p[1], delta=0.004)
        self.assertTrue(np.allclose(g.n, f.n, atol=0.02))

    def test_climb(self):
        f = self.frame(rise=20)
        g = self.s.climb(f, 1.0)
        a = np.arccos(1 - g.p[1] / 2.5)
        self.assertAlmostEqual(np.degrees(a) - 20, np.degrees(1.0 / 2.5), delta=1.5)

    def test_walk_round_a_bowl(self):
        s = surf(*bowl())
        a = np.radians(45)
        R = 5 - 1.6 + 1.6 * np.sin(a)
        f = s.on(np.array([R, 1.6 * (1 - np.cos(a)), 0]), np.array([-np.sin(a), np.cos(a), 0]))
        g = s.walk(f, 4.0)
        self.assertAlmostEqual(g.p[1], f.p[1], delta=0.01)
        self.assertAlmostEqual(np.hypot(g.p[0], g.p[2]), R, delta=0.04)
        turned = abs(np.arctan2(g.p[2], g.p[0])) * R
        self.assertAlmostEqual(turned, 4.0, delta=0.12)
        self.assertGreater(g.n @ np.array([-g.p[0], 0, -g.p[2]]), 0.3)


class Words(unittest.TestCase):
    def setUp(self):
        import paintwork
        self.pw = paintwork
        self.s = surf(*quarter(r=4.0, width=20.0, turn=50))
        self.w = paintwork.Painter(self.s, {"conc": [0.175, 0.17, 0.16]})
        a = np.radians(25)
        self.f = self.s.on(np.array([10.0, 4 * (1 - np.cos(a)), -4 * np.sin(a)]), np.array([0, np.cos(a), np.sin(a)]))

    def test_reads_from_left_to_right(self):
        n = self.w.text(self.f, "TAIL", 0.8, "white", slots=["conc"])
        self.assertEqual(n, 4)
        self.assertEqual(len(self.w.glyphs), 4)
        x = [g["x"][0] for g in self.w.glyphs]
        self.assertEqual(x, sorted(x))
        wide = x[-1] - x[0]
        self.assertTrue(1.0 < wide < 2.6, wide)

    def test_factor_makes_the_paint(self):
        self.w.text(self.f, "I", 0.8, "white", slots=["conc"], wear=0.2)
        a = self.w.arrays()
        want = np.array(self.pw.PAINT["white"]) / np.array([0.175, 0.17, 0.16])
        self.assertTrue(np.allclose(a["COL"][:, :3] * 4, np.clip(want, 0.04, 3.9), atol=0.02))
        self.assertTrue(((a["COL"] >= 0) & (a["COL"] <= 1)).all())

    def test_faces_out(self):
        self.w.text(self.f, "AB", 0.8, "white", slots=["conc"])
        a = self.w.arrays()
        p = a["V"][a["T"]]
        n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
        self.assertTrue(((n * a["N"][a["T"]].mean(1)).sum(1) > 0).all())

    def test_no_room_no_word(self):
        f = self.s.on(np.array([0.2, 4 * (1 - np.cos(0.4)), -4 * np.sin(0.4)]), np.array([0, np.cos(0.4), np.sin(0.4)]))
        self.assertEqual(self.w.text(f, "TAIL", 0.8, "white", slots=["conc"], shift=0.0), 0)
        self.assertEqual(len(self.w.glyphs), 0)

    def test_two_words_do_not_lie_on_one_another(self):
        self.assertGreater(self.w.text(self.f, "TAIL", 0.8, "white", slots=["conc"]), 0)
        self.assertEqual(self.w.text(self.f, "RACE", 0.8, "white", slots=["conc"], shift=0.0), 0)

    def test_stripe_is_whole(self):
        L = self.w.stripe(self.f, 6.0, 0.08, "red", slots=["conc"])
        self.assertAlmostEqual(L, 6.0, delta=0.3)
        a = self.w.arrays()
        p = a["V"][a["T"]]
        ar = 0.5 * np.linalg.norm(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]), axis=1).sum()
        self.assertAlmostEqual(ar, 6.0 * 0.08 * self.pw.RAGGED, delta=0.06)

    def test_bands_that_meet_lie_side_by_side(self):
        """Two bands that come from two sides and have a name in common make one: whole, and nothing painted twice (twice is darker)."""
        for shift in (1.0, 2.0, 2.23, 2.5, 3.1):
            w = self.pw.Painter(self.s, {"conc": [0.175, 0.17, 0.16]})
            g = self.s.walk(self.f, shift)
            w.stripe(self.f, 4.0, 0.24, "red", slots=["conc"], once="band")
            w.stripe(g, 4.0, 0.24, "red", slots=["conc"], once="band")
            a = w.arrays()
            p = a["V"][a["T"]]
            ar = 0.5 * np.linalg.norm(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]), axis=1).sum()
            x = p.mean(1)[:, 0]
            self.assertAlmostEqual(ar, (4.0 + shift) * 2 * self.pw.ragged(0.24)[1], delta=0.02, msg=str(shift))
            h = np.histogram(x, bins=np.arange(10.0 - 2.0, 10.0 + shift + 2.0 + 0.01, 0.5))[0]
            self.assertTrue((h > 0).all(), (shift, h))

    def test_corners_that_are_the_same_are_kept_once(self):
        """Every corner costs the card its sums: marks that follow a finely cut bank share theirs, and nothing of the picture changes."""
        self.w.tide(range(len(self.s.T)), 1.0, 0.9, "damp", 0.3, down=True)
        self.w.stripe(self.f, 3.0, 0.2, "red", slots=["conc"])
        self.w.text(self.s.climb(self.f, 0.6), "TAIL", 0.4, "white", slots=["conc"])
        a = self.w.arrays()
        b = self.pw.weld(a)
        self.assertEqual(len(b["T"]), len(a["T"]))
        self.assertLess(len(b["V"]), 0.6 * len(a["V"]))                      # (this quarter is coarse; on the place's own banks it is less than a third)
        for k, e in (("V", 2e-5), ("N", 4e-3), ("UV", 3e-4), ("UV2", 3e-3), ("COL", 6e-4)):
            self.assertLess(np.abs(b[k][b["T"]] - a[k][a["T"]]).max(), e, k)
        self.assertEqual(len(b["slot"]), len(b["T"]))
        # in the order in which they are first needed: what is near in the picture is near in memory
        first = np.full(len(b["V"]), len(b["T"]))
        np.minimum.at(first, b["T"].ravel(), np.repeat(np.arange(len(b["T"])), 3))
        self.assertTrue((np.diff(first) >= 0).mean() > 0.95)

    def test_run_goes_down(self):
        self.w.run(self.f, 0.3, 1.2, "rust", slots=["conc"])
        a = self.w.arrays()
        self.assertGreater(len(a["T"]), 0)
        v = a["UV"][:, 1]
        self.assertTrue(v.min() >= -1e-6 and v.max() <= 1 + 1e-6)
        top, low = a["V"][v < 0.1][:, 1].mean(), a["V"][v > 0.8][:, 1].mean()
        self.assertGreater(top, low + 0.2)
        self.assertTrue((a["UV"][:, 0] <= -2).all())


class Rides(unittest.TestCase):
    """What wheels leave on a wall that is ridden: two broken lines, up and down again."""

    def setUp(self):
        import paintwork
        V = np.array([(0, 0, 0), (12, 0, 0), (12, 4, 0), (0, 4, 0)], float)
        self.s = surf(V, np.tile((0, 0, 1.0), (4, 1)), np.array([(0, 1, 2), (0, 2, 3)]))
        self.w = paintwork.Painter(self.s, {"conc": [0.175, 0.17, 0.16]})

    def test_up_and_down_again(self):
        f = self.s.on(np.array([6, 0.35, 0.0]), np.array([0, 0, 1.0]))
        L = self.w.ride(f, 3.0, 0.6, slots=["conc"])
        self.assertGreater(L, 4.5)                                   # two lines of 3 m and a little, not all of it there
        V = np.vstack(self.w.V)
        self.assertTrue(((V[:, 2] > 0.0015) & (V[:, 2] < 0.0045)).all())
        self.assertAlmostEqual(V[:, 1].max(), 0.35 + 0.6 + 0.085, delta=0.06)
        self.assertGreater(V[:, 1].min(), 0.02)
        self.assertTrue((np.abs(V[:, 0] - 6) < 1.75).all())
        mid = V[np.abs(V[:, 0] - 6) < 0.3][:, 1]                      # at the top of it the two lines are a truck's width apart
        lo, hi = mid[mid < mid.mean()], mid[mid > mid.mean()]
        self.assertAlmostEqual(hi.mean() - lo.mean(), 0.17, delta=0.04)

    def test_dark_and_thin(self):
        f = self.s.on(np.array([6, 0.35, 0.0]), np.array([0, 0, 1.0]))
        self.w.ride(f, 3.0, 0.6, slots=["conc"])
        C = np.vstack(self.w.C)
        self.assertLess(C[:, :3].max() * 4, 0.8)
        V, T = np.vstack(self.w.V), np.vstack(self.w.T)
        A = np.linalg.norm(np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]), axis=1).sum() / 2
        self.assertLess(A, 0.45)                                     # 6 m of about 5 cm

    def test_smeared_not_drawn(self):
        """Broad, with soft edges and torn along the way (the shader's smear): what is thin and sharp looks drawn with a pen."""
        f = self.s.on(np.array([6, 0.35, 0.0]), np.array([0, 0, 1.0]))
        self.w.ride(f, 3.0, 0.6, slots=["conc"])
        uv = np.vstack(self.w.UV)
        self.assertTrue(((uv[:, 0] > -1.0) & (uv[:, 0] < -0.5)).all())
        self.assertAlmostEqual(np.abs(uv[:, 1]).max(), 1.0, delta=0.01)
        V, T = np.vstack(self.w.V), np.vstack(self.w.T)
        e = np.linalg.norm(V[T[:, [1, 2, 0]]] - V[T], axis=2).min(1)        # a ribbon's triangles are as narrow as it is wide
        self.assertGreater(np.median(e), 0.05)
        self.assertLess(np.median(e), 0.09)

    def test_pale_on_dark_brick_dark_on_pale_walls(self):
        import paintwork
        self.assertGreater(min(paintwork.RUN["dust on brick"]), 1.2)
        self.assertLess(max(paintwork.RUN["rubber"]), 0.7)

    def test_not_beyond_the_wall(self):
        f = self.s.on(np.array([11.4, 0.35, 0.0]), np.array([0, 0, 1.0]))
        self.w.ride(f, 3.0, 0.6, slots=["conc"])
        if self.w.V:
            self.assertLess(np.vstack(self.w.V)[:, 0].max(), 12.001)


class Tide(unittest.TestCase):
    """Where water stood: an edge at one height on whatever is there, dark below it and less so downwards."""

    def setUp(self):
        import paintwork
        self.s = surf(*quarter(r=4.0, width=20.0, turn=50))
        self.w = paintwork.Painter(self.s, {"conc": [0.175, 0.17, 0.16]})
        self.L = self.w.tide(np.arange(len(self.s.T)), 1.2, 0.5, "dark", wear=0.3, centre=(10.0, 0.0, 3.0))
        self.a = self.w.arrays()

    def test_at_one_height_all_along(self):
        self.assertAlmostEqual(self.L, 20.0, delta=0.2)
        u, v = self.a["UV"].T
        y = self.a["V"][:, 1]
        self.assertTrue(((u > -5) & (u < -4)).all())
        self.assertTrue((np.abs(y - (1.2 - 0.5 * v)) < 0.004).all())
        self.assertTrue((v.min() < -0.1) and (v.max() > 0.99) and v.min() > -0.2 and v.max() < 1.01)
        self.assertGreater(np.ptp(self.a["V"][np.abs(v) < 0.13][:, 0]), 19.5)

    def test_lies_on_what_is_there(self):
        p = self.a["V"][self.a["T"]].mean(1)
        n = self.a["N"][self.a["T"]].mean(1)
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        t, i = self.s.R.cast(p + n * 0.05, -n, 0.2)
        self.assertTrue((i >= 0).all())
        self.assertTrue((np.abs(t - 0.05 - anchors.OFF) < 0.003).all())

    def test_goes_on_without_a_jump(self):
        """Neighbouring pieces share their noise: the same place has the same UV2."""
        q = {}
        for X, w in zip(self.a["V"].round(3), self.a["UV2"]):
            q.setdefault(tuple(X), []).append(w)
        for k, w in q.items():
            self.assertLess(np.ptp(np.array(w), axis=0).max(), 0.01, k)


class TideAlong(unittest.TestCase):
    """Where water ran: an edge at one height over a floor that falls."""

    def setUp(self):
        import paintwork
        # a floor that falls 1 in 5 for 10 m and is level for 10 more, and a wall along it
        F = [((0, 2, 0), (0, 2, 2), (10, 0, 2), (10, 0, 0)), ((10, 0, 0), (10, 0, 2), (20, 0, 2), (20, 0, 0))]
        W = [((0, 1, 0), (20, -1, 0), (20, 4, 0), (0, 4, 0))]
        V, T = [], []
        for q in F + W:
            k = len(V)
            V += q
            T += [(k, k + 1, k + 2), (k, k + 2, k + 3)]
        V, T = np.array(V, float), np.array(T)
        n = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        N = np.zeros_like(V)
        for t, m in zip(T, n):
            N[t] = m
        self.s = anchors.Surface(V, N, T, np.zeros(len(T), int), ["conc"])
        self.w = paintwork.Painter(self.s, {"conc": [0.175, 0.17, 0.16]})
        self.L = self.w.tide_along(np.array([4, 5]), 0.6, 0.6, "dark", wear=0.3)
        self.a = self.w.arrays()

    def floor(self, x):
        return np.where(x < 10, 2 - x / 5, 0.0)

    def test_so_high_over_the_floor(self):
        X, v = self.a["V"], self.a["UV"][:, 1]
        self.assertGreater(len(X), 20)
        self.assertTrue((np.abs(X[:, 1] - (self.floor(X[:, 0]) + 0.6 - 0.6 * v)) < 0.02).all())
        self.assertGreater(np.ptp(X[:, 0]), 19.5)
        self.assertGreater(X[:, 1].min() - self.floor(X[X[:, 1].argmin()][0]), -0.02)
        self.assertAlmostEqual(self.L, np.hypot(10, 2) + 10, delta=0.6)

    def test_only_where_there_is_a_floor(self):
        import paintwork
        w = paintwork.Painter(anchors.Surface(self.s.V + [0, 0, 0], self.s.VN, self.s.T[4:], np.zeros(2, int), ["conc"]), {"conc": [0.175, 0.17, 0.16]})
        self.assertEqual(w.tide_along(np.array([0, 1]), 0.6, 0.6, "dark"), 0.0)

    def test_faces_out(self):
        a = self.a
        p = a["V"][a["T"]]
        n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
        self.assertTrue(((n * a["N"][a["T"]].mean(1)).sum(1) > 0).all())


class TwoColours(unittest.TestCase):
    """A piece of a letter that lies across a change of colour is two pieces."""

    def test_two_parts(self):
        from paintwork import split
        X = np.array([(0, 0, 0), (2, 0, 0), (2, 2, 0), (0, 2, 0)], float)
        n = np.repeat([[0, 0, 1.0]], 4, 0)
        xy = X[:, :2] * 10
        q = split((X, n, xy, 7), 0.5)
        self.assertEqual(len(q), 2)
        area = [abs(sum(P[i][0] * P[(i + 1) % len(P)][1] - P[(i + 1) % len(P)][0] * P[i][1] for i in range(len(P)))) / 2 for P, _, _, _ in q]
        self.assertAlmostEqual(min(area), 1.0)
        self.assertAlmostEqual(max(area), 3.0)
        for P, N, u, t in q:
            self.assertEqual(t, 7)
            np.testing.assert_allclose(u, P[:, :2] * 10)
            self.assertTrue((P[:, 1] <= 0.5 + 1e-9).all() or (P[:, 1] >= 0.5 - 1e-9).all())

    def test_one_part(self):
        from paintwork import split
        X = np.array([(0, 0, 0), (2, 0, 0), (2, 2, 0)], float)
        for y in (-1, 0, 2, 3):
            self.assertEqual(len(split((X, X, X[:, :2], 1), y)), 1)


class Coats(unittest.TestCase):
    def test_every_coat_is_a_material(self):
        import coats
        src = open(os.path.join(ROOT, os.environ.get("GAME", "game"), "src", "art", "materials.gd")).read()
        for r in coats.RULES:
            self.assertRegex(src, r'"%s": \[' % r["to"], r["to"])
            self.assertTrue(re.search(r'"%s": \["\w*coat' % r["to"], src) or r.get("plain"), r["to"])

    def test_colours_are_the_materials(self):
        import coats
        src = open(os.path.join(ROOT, os.environ.get("GAME", "game"), "src", "art", "materials.gd")).read()
        for n, (y, a, b) in coats.COLORS.items():
            line = re.search(r'"%s": \[.*' % n, src).group(0)
            if "coat_a" in line:
                self.assertIn('"coat_a": Color("%s")' % a, line)
                self.assertIn('"coat_b": Color("%s")' % b, line)
                self.assertAlmostEqual(float(re.search(r'"coat_y": Vector4\([^,]*, ([^,]*),', line).group(1)), y)

    def test_only_what_is_meant(self):
        import coats
        g = np.load(os.path.join(WORK, "geo", "world.npz"))
        info = json.load(open(os.path.join(WORK, "geo", "world.json")))
        slot, names = coats.apply(g, info)
        self.assertEqual(names[:len(info["slots"])], info["slots"])
        ch = slot != g["slot"]
        self.assertGreater(ch.sum(), 0)
        here = {q["name"] for q in json.load(open(os.path.join(coats.LEVEL, "meta.json")))["groups"].values()}
        for r in coats.RULES:
            if "near" in r and not here & set(r["near"]):
                continue
            k = slot == names.index(r["to"])
            self.assertGreater(k.sum(), 0, r["to"])
            self.assertTrue(set(np.array(info["slots"])[np.unique(g["slot"][k])]) <= set(r["slots"]), r["to"])
            if r.get("zones"):
                self.assertTrue(set(np.array(info["zones"])[np.unique(g["zone"][k])]) <= set(r["zones"]), r["to"])
            if r.get("away"):
                p = g["V"].astype(float)[g["T"][k]]
                n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
                n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
                self.assertLess((n @ coats.sun()).max(), -0.2, r["to"])


class BigWalls(unittest.TestCase):
    """coats.big(): walls, not kerbs and not steps of them."""


    def test_patches_of_a_grid_are_found_without_scipy(self):
        """Blender's Python (bl_bake.py) has no scipy."""
        import coats
        from scipy import ndimage as ndi
        rng = np.random.default_rng(4)
        for shape, f in (((40, 60), 0.35), ((7, 90), 0.5), ((30, 30), 0.62), ((1, 12), 0.5), ((12, 1), 0.5), ((5, 5), 0.0), ((5, 5), 1.0)):
            g = rng.random(shape) < f
            a, m = coats.label(g)
            b, k = ndi.label(g, np.ones((3, 3)))
            self.assertEqual(m, k)
            self.assertEqual(len({(int(x), int(y)) for x, y in zip(a[g], b[g])}), m)          # the same patches, whatever their numbers
            self.assertTrue((a[~g] == 0).all())
        self.assertNotIn("scipy", open(coats.__file__).read())

    def test_walls_only(self):
        import coats

        def quad(x0, x1, y0, y1, z, m=1):
            xs = np.linspace(x0, x1, m + 1)
            v, t = [], []
            for a, b in zip(xs[:-1], xs[1:]):
                k = len(v)
                v += [(a, y0, z), (b, y0, z), (b, y1, z), (a, y1, z)]
                t += [(k, k + 1, k + 2), (k, k + 2, k + 3)]
            return np.array(v, float), np.array(t)
        parts = [quad(0, 8, 0, 3, 0, 4),                     # a wall
                 quad(10, 40, 0, 0.45, 0, 5),                # a kerb in its plane
                 quad(50, 52, 0, 2, 0),                      # a short one
                 quad(60, 70, 0, 1.0, 2.0), quad(60, 70, 1.5, 2.4, 2.0)]        # two low ones over one another
        V, T, n, which = [], [], 0, []
        for j, (v, t) in enumerate(parts):
            V.append(v); T.append(t + n); which += [j] * len(t)
            n += len(v)
        V, T, which = np.vstack(V), np.vstack(T), np.array(which)
        k = coats.big(V[T], np.ones(len(T), bool), 6.0, 1.1)
        self.assertEqual(sorted(set(which[k])), [0])
        self.assertEqual(int(k.sum()), 8)
        # a floor is none
        F = V[T][:, :, [0, 2, 1]]
        self.assertFalse(coats.big(F, np.ones(len(T), bool), 6.0, 1.1).any())

    def test_in_the_level(self):
        import coats
        g = np.load(os.path.join(WORK, "geo", "world.npz"))
        info = json.load(open(os.path.join(WORK, "geo", "world.json")))
        slot, names = coats.apply(g, info)
        self.assertIn("conc_pour", names)
        k = slot == names.index("conc_pour")
        p = g["V"].astype(float)[g["T"][k]]
        n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
        A = np.linalg.norm(n, axis=1) / 2
        self.assertGreater(A.sum(), 600.0)
        self.assertLess(np.abs(n[:, 1] / np.maximum(2 * A, 1e-12)).max(), 0.21)


class Built(unittest.TestCase):
    """What is in work/art/geo/skin_paint.npz."""

    def test_plain_starts_have_something_before_them(self):
        n, t = self.info["notes"], [q["text"] for q in self.info["words"]]
        self.assertGreater(n.get("at the landing", 0), 20)
        self.assertGreater(n.get("on the crest", 0), 20)
        # (large clean planes: judges of Nov 28) what has run down the sluice gates and stands before them, and on the brick bank
        self.assertGreater(n.get("runs on the gates", 0), 50)
        self.assertGreater(n.get("before the gates", 0), 40)
        self.assertGreater(n.get("on the brick banks", 0), 60)
        self.assertGreater(n.get("on the terrace", 0), 12)
        self.assertGreater(n.get("on the levee", 0), 12)
        for w, least in (("BOATS ONLY", 1), ("STAND BACK", 2), ("BARROWS LOWER BY ROPE", 1), ("LEVEE PATH", 1)):
            self.assertGreaterEqual(t.count(w), least, w)
        V, T, C = self.z["V"], self.z["T"], self.z["COL"]
        c = V[T].mean(1)
        a = np.linalg.norm(np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]), axis=1) / 2
        for lo, hi in (((-50.5, 21.0), (-36.0, 27.2)), ((47.0, -52.4), (66.5, -48.0))):
            k = (c[:, [0, 2]] > lo).all(1) & (c[:, [0, 2]] < hi).all(1)
            self.assertGreater(a[k].sum(), 25.0)                                                    # square metres of paint and dirt

    def test_level_marks_are_drawn_without_points_they_do_not_need(self):
        p = os.path.join(WORK, "out", "world.json")
        if not os.path.exists(p):
            self.skipTest("not exported")
        self.assertLess(sum(q["t"] for q in json.load(open(p))["surfaces"] if q["mesh"].startswith("x_skin_paint")), 0.75 * len(self.z["T"]))

    def setUp(self):
        p = os.path.join(WORK, "geo", "skin_paint.npz")
        if not os.path.exists(p):
            self.skipTest("not built")
        self.z = np.load(p)
        self.info = json.load(open(os.path.join(WORK, "geo", "paint.json")))
        self.P = anchors.Place()

    def test_lies_on_the_surface(self):
        V, N, T = self.z["V"], self.z["N"], self.z["T"]
        c = V[T].mean(1)
        n = N[T].mean(1)
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        t, i = self.P.R.cast(c + n * 0.05, -n, 0.2)
        d = t - 0.05
        self.assertTrue((i >= 0).all())
        bad = (d < 0.0010) | (d > 0.0085)
        self.assertEqual(int(bad.sum()), 0, (d[bad][:8], c[bad][:8].round(3).tolist()))

    def test_the_banks_of_the_bed_are_paler_below_the_water_line(self):
        """What the river left on them has dried: pale under a dark edge. Dark all the way down it made the levee, whose bank has no sun, nearly black."""
        P = self.P
        kinds = ("bank", "hip", "quarter")
        near = [n for n in P.names if P.kinds[n] in kinds and P.zone_of[n] in ("outfall", "channel") and P.face(n) is not None]
        bed = float(np.median([P.heights(n)[0] for n in near]))
        z = self.z
        T = z["T"]
        ux = z["UV"][T][..., 0].mean(1)
        tide = (ux < -4.0) & (ux > -5.1)
        p = z["V"][T]
        A = np.linalg.norm(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]), axis=1) / 2
        c = p.mean(1)
        m = np.zeros(len(T), bool)
        for n in near:
            y0, y1 = P.heights(n)
            if abs(y0 - bed) < 0.06 and y1 - y0 > 1.2:
                lo, hi = P.box(n)
                m |= tide & (c > lo - 0.05).all(1) & (c < hi + 0.05).all(1)
        col = z["COL"][T].mean(1)
        eff = 1 + (col[:, :3].mean(1) * 4 - 1) * (1 - col[:, 3])
        low = m & (c[:, 1] > bed + 0.05) & (c[:, 1] < bed + 0.60)
        self.assertGreater(A[low].sum(), 60.0)
        self.assertGreater((A * eff)[low].sum() / A[low].sum(), 1.25)
        self.assertGreater(A[m & (np.abs(ux + 4.2) < 0.02)].sum(), 120.0)                          # its edge is drawn dark (mark.gdshader)

    def test_corners_are_shared(self):
        import paintwork
        b = paintwork.weld(self.z)
        self.assertEqual(len(b["V"]), len(self.z["V"]))
        self.assertLess(len(self.z["V"]), 1.15 * len(self.z["T"]))

    def test_paint_is_paint(self):
        C = self.z["COL"]
        self.assertTrue(((C >= 0) & (C <= 1)).all())
        self.assertGreater((C[:, :3] * 4).min(), 0.02)

    def test_not_in_the_way(self):
        # nothing here stands out of a surface at all
        self.assertTrue(set(self.z["slots"]) <= {"x_mark"})

    def test_words_are_whole(self):
        for w in self.info["words"]:
            self.assertEqual(w["drawn"], len(w["text"].replace(" ", "")), w)

    def test_letters_are_in_sight(self):
        """No part of a letter lies behind what is fixed to the wall (piers, sills, plates, pipes)."""
        from rays import Rays
        import paintwork
        V, T = paintwork.fixed_to_walls()
        R = Rays(V, T)
        k = (self.z["UV"][self.z["T"]][..., 0] > -0.5).all(1)
        tri = self.z["V"].astype(float)[self.z["T"][k]]
        n = self.z["N"][self.z["T"][k]].mean(1)
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        A = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1) / 2
        W = np.array([(1 / 3, 1 / 3, 1 / 3), (0.8, 0.1, 0.1), (0.1, 0.8, 0.1), (0.1, 0.1, 0.8)])
        hid = np.mean([R.cast(np.einsum("k,nkj->nj", w, tri) + n * 0.3, -n, 0.2985)[1] >= 0 for w in W], 0)
        area = float((A * hid).sum())
        where = [(w["text"], [round(x, 1) for x in w["p"]]) for w in self.info["words"] if (np.linalg.norm(tri.mean(1)[hid > 0] - w["p"], axis=1) < w["r"] + w["cap"]).any()]
        self.assertLess(area, 0.004, (round(area, 3), where))

    def test_every_letter_is_one_colour(self):
        """What a letter makes of what is below it is the colour it is meant to be, on either side of a coat's change of colour."""
        import coats
        import paintwork
        g = np.load(os.path.join(WORK, "geo", "world.npz"))
        info = json.load(open(os.path.join(WORK, "geo", "world.json")))
        albedo = json.load(open(os.path.join(WORK, "geo", "albedo.json")))
        slot, names = coats.apply(g, info)
        lin = {n: (y, np.array(paintwork.lin(a)) * 0.9, np.array(paintwork.lin(b)) * 0.9) for n, (y, a, b) in coats.COLORS.items()}
        T = self.z["T"]
        k = (self.z["UV"][T][..., 0] > -0.5).all(1)
        tri = self.z["V"].astype(float)[T[k]]
        n = self.z["N"][T[k]].mean(1)
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        c = tri.mean(1)
        f = self.z["COL"][T[k]][:, 0, :3] * 4
        A = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1) / 2
        i = self.P.R.cast(c + n * 0.05, -n, 0.2)[1]
        base = np.zeros((len(c), 3))
        for j in np.unique(slot[i]):
            m = slot[i] == j
            if names[j] in lin:
                y, a, b = lin[names[j]]
                base[m] = np.where((c[m, 1] < y)[:, None], a, b)
            else:
                base[m] = albedo.get(info["slots"][j] if j < len(info["slots"]) else names[j], [0.18, 0.18, 0.17])[:3]
        seen = base * f
        paints = np.array(list(paintwork.PAINT.values()))
        free = np.where(f > 3.88, 0.0, 1.0)[:, None, :]                            # as bright as it gets: it may come out darker
        over = np.maximum(seen[:, None] / paints[None] - 1, 0)
        under = np.maximum(paints[None] / np.maximum(seen[:, None], 1e-4) - 1, 0) * free
        off = np.maximum(over, under).max(2).min(1)
        bad = (off > 0.5) & (A > 2e-5) & (f.min(1) > 0.0405)
        self.assertLess(A[bad].sum(), 1e-3, (round(float(A[bad].sum()), 4), np.c_[c[bad], f[bad]].round(2)[:8].tolist()))

    def test_every_district_has_some(self):
        zones = {w["zone"] for w in self.info["words"]}
        for z in ("outfall", "forecourt", "hall", "terrace", "channel", "basin", "spillway", "fishladder"):
            self.assertIn(z, zones)

    def test_walls_that_are_ridden_show_it(self):
        rides = self.info.get("rides", [])
        self.assertGreater(len(rides), 10)
        for q in rides:
            t, i = self.P.R.cast([np.array(q["p"]) + np.array(q["n"]) * 0.7], (0, -1, 0), 4)
            self.assertTrue(i[0] >= 0 and 0.05 < t[0] < 1.0, q)       # it begins within reach of who comes along the ground
        # where one goes up, others do: they lie in bundles
        p = np.array([q["p"] for q in rides])
        d = np.linalg.norm(p[:, None] - p[None], axis=2) + np.eye(len(p)) * 99
        self.assertGreater((d.min(1) < 0.7).mean(), 0.6)

    def test_low_arches_are_marked(self):
        """An arch under which a tall man on a board would hit his head says so, on every face where there is room for it."""
        low = self.info.get("low", [])
        self.assertEqual(self.info["notes"].get("low arches", 0), len(low))
        self.assertTrue(all(q["marked"] > 1.0 for q in low), low)
        if low:                                                              # and nothing lies over the way in: the words are to be seen from where one rides
            import geometry
            from rays import Rays
            _, tri = geometry.collision()
            R = Rays(tri.reshape(-1, 3), np.arange(3 * len(tri)).reshape(-1, 3))
            for q in low:
                p = np.array(q["p"]) + [0, 0.5, 0]
                t, i = R.cast([p], (0, -1, 0), 20)
                self.assertTrue(i[0] >= 0 and 1.9 < t[0] < 2.9, (q, t[0]))

    def test_the_slip_shows_where_the_water_stood(self):
        if "The Slip" not in self.P.names:
            self.skipTest("no slip in this level")
        self.assertGreater(self.info["notes"].get("metres of water line", 0), 10.0)
        # it is a wash (no stripes: those read as planks lying there), whole across the slip
        lo, hi = self.P.box("The Slip")
        c = self.z["V"].astype(float)[self.z["T"]].mean(1)
        u = self.z["UV"][self.z["T"]][:, 0, 0]
        on = np.all((c > lo - [0.1, 0.1, 0.1]) & (c < hi + [0.1, -0.2, 0.1]), axis=1)
        self.assertEqual(int((on & (u > -1.99) & (u < -0.5)).sum()), 0)
        wash = c[on & (u < -3.5) & (u > -6)]
        self.assertGreater(len(wash), 40)
        self.assertGreater(np.ptp(wash[:, 2]), 0.8 * (hi - lo)[2])

    def test_big_plain_surfaces_have_been_mended(self):
        """Patches of other ages on walls and floors, in every district that has much bare concrete; none over a word; level or upright, whole."""
        q = self.info["patches"]
        walls, floors = [x for x in q if x["on"] == "wall"], [x for x in q if x["on"] == "floor"]
        self.assertGreater(len(walls), 30)
        self.assertGreater(len(floors), 60)
        zones = {x["zone"] for x in floors}
        for z in ("channel", "forecourt", "terrace", "spillway", "fishladder", "outfall"):
            self.assertIn(z, zones)
        # no letter lies under one (the letters themselves: a circle round a word four metres long takes in two metres of bare floor on either side of it)
        k = (self.z["UV"][self.z["T"]][..., 0] > -0.5).all(1)
        L = self.z["V"].astype(float)[self.z["T"][k]]
        lo, hi = L.min(1), L.max(1)
        W = np.array([(1 / 3, 1 / 3, 1 / 3), (0.8, 0.1, 0.1), (0.1, 0.8, 0.1), (0.1, 0.1, 0.8)])
        for x in q:
            p, n, u = (np.array(x[k]) for k in ("p", "n", "u"))
            r = 0.5 * np.hypot(x["w"], x["h"])
            m = np.all((lo < p + r) & (hi > p - r), axis=1)
            d = np.einsum("wk,nkj->nwj", W, L[m]).reshape(-1, 3) - p
            on = (np.abs(d @ n) < 0.06) & (np.abs(d @ u) < x["w"] / 2) & (np.abs(d @ np.cross(n, u)) < x["h"] / 2)
            self.assertEqual(int(on.sum()), 0, x)

    def test_a_patch_is_one_slab_or_less(self):
        """The joint of a slab does not run on inside a patch that was cut into it, and no patch lies on a painted floor (the panel: tinted see-through rectangles)."""
        floors = [x for x in self.info["patches"] if x["on"] == "floor"]
        self.assertTrue(all("cells" in x for x in floors))
        self.assertEqual([x for x in floors if x["cells"] != 1], [])
        self.assertEqual([x for x in floors if x["zone"] in ("basin", "hall")], [])

    def test_lorries_have_been_here(self):
        n = self.info["notes"]
        self.assertGreater(n.get("metres of tyre tracks", 0), 120.0)
        self.assertGreater(n.get("silt", 0), 25)
        # whoever skates here has left something, not a wallpaper of it
        self.assertTrue(60 < n.get("stickers", 0) < 320, n.get("stickers"))
        self.assertTrue(8 <= n.get("tries counted", 0) <= 16, n.get("tries counted"))
        self.assertTrue(8 <= n.get("crosses in chalk", 0) <= 18, n.get("crosses in chalk"))
        self.assertGreater(n.get("sand in the basin", 0), 12)

    def test_water_stood_along_walls(self):
        self.assertGreater(self.info["notes"].get("metres of water line along walls", 0), 120.0)
        self.assertGreater(self.info["notes"].get("metres of water line on banks", 0), 100.0)
        self.assertGreater(self.info["notes"].get("metres of water line in pits", 0), 25.0)

    def test_letters_can_be_read(self):
        """Where everybody rides a word is worn, but every letter of it is there."""
        k = (self.z["UV"][self.z["T"]][..., 0] > -0.5).all(1)
        self.assertLessEqual(float(self.z["COL"][self.z["T"][k]][..., 3].max()), 0.601)

    def test_words_do_not_overlap(self):
        b = [(np.array(w["p"]), w["r"]) for w in self.info["words"]]
        for i in range(len(b)):
            for j in range(i):
                self.assertGreater(np.linalg.norm(b[i][0] - b[j][0]), 0.25 * min(b[i][1], b[j][1]), (self.info["words"][i], self.info["words"][j]))


class Drifts(unittest.TestCase):
    """Leaves the wind has left at the feet of walls (work/art/geo/skin_drifts.npz)."""

    def setUp(self):
        p = os.path.join(WORK, "geo", "skin_drifts.npz")
        if not os.path.exists(p):
            self.skipTest("not built")
        self.z = np.load(p)
        self.P = anchors.Place()

    def test_low_and_on_the_ground(self):
        V, T = self.z["V"], self.z["T"]
        out = (self.z["COL"][T][..., 1] < 0.5).all(1)                    # the row at the wall is tucked 12 mm into it: nothing is under that
        c = V[T[out]].mean(1)
        t, i = self.P.R.cast(c + [0, 0.15, 0], np.tile([0, -1.0, 0], (len(c), 1)), 2.0)
        h = t - 0.15                                                    # over the ground
        self.assertTrue((i >= 0).all())
        self.assertGreater(h.min(), 0.0)
        self.assertLess(h.max(), 0.13)                                   # ankle high at the wall

    def test_not_where_one_rides(self):
        import paintwork
        tr = paintwork.traffic_map()
        V = self.z["V"]
        self.assertLess(float(np.percentile(tr(V[:, 0], V[:, 2]), 99)), 0.35)

    def test_outdoors(self):
        V = self.z["V"][::7]
        for q in self.P.meta.get("volumes", []):
            lo, hi = np.array(q["box"], float)
            self.assertFalse(((V > lo + 0.02) & (V < hi - 0.02)).all(1).any(), q["name"])          # the rooms' boxes end at their walls' outer faces

    def test_at_a_wall(self):
        # the high side of every drift leans on something upright
        V, C = self.z["V"], self.z["COL"]
        k = np.flatnonzero(C[:, 1] > 0.9)[::5]
        self.assertGreater(len(k), 50)
        best = np.full(len(k), 9.0)
        for a in np.arange(0, 2 * np.pi, np.pi / 8):
            d = np.array([np.cos(a), 0, np.sin(a)])
            t, _ = self.P.R.cast(V[k] + [0, 0.10, 0] - d * 0.10, np.tile(d, (len(k), 1)), 0.5)
            best = np.minimum(best, np.abs(t - 0.10))
        self.assertLess(float(np.percentile(best, 97)), 0.12)

    def test_enough_of_them(self):
        V, T = self.z["V"], self.z["T"]
        a = np.linalg.norm(np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]), axis=1).sum() / 2
        self.assertGreater(a, 60)
        self.assertLess(len(T), 60000)


class Puddles(unittest.TestCase):
    """Wet patches (work/art/geo/skin_wet.npz, wet.json) and what they mirror (work/art/out/wet.bin)."""

    def setUp(self):
        p = os.path.join(WORK, "geo", "wet.json")
        if not os.path.exists(p):
            self.skipTest("not built")
        self.info = json.load(open(p))
        self.z = np.load(os.path.join(WORK, "geo", "skin_wet.npz"))
        self.P = anchors.Place()

    def test_lie_on_level_ground_under_the_sky(self):
        V, T = self.z["V"], self.z["T"]
        c = V[T].mean(1)                                                # corners lie on the seams of what is under them: the middles
        down = np.tile([0, -1.0, 0], (len(c), 1))
        t, i = self.P.R.cast(c + [0, 0.3, 0], down, 1.0)
        self.assertTrue((i >= 0).all())
        d = t - 0.3
        self.assertGreater(d.min(), 0.001)
        self.assertLess(d.max(), 0.008)
        for n, q in enumerate(self.info):
            k = np.abs(self.z["COL"][:, 0] * 255 - n) < 0.4
            self.assertGreater(k.sum(), 2, q)
            self.assertLess(float(np.ptp(V[k][:, 1])), 0.012, q)
        # under the sky, but for those that are asked for in a room (puddles.ROOMS)
        import puddles
        up = np.array([q["c"] for q in self.info]) + [0, 0.2, 0]
        t, i = self.P.R.cast(up, np.tile([0, 1.0, 0], (len(up), 1)), 6.0)
        room = np.array([q["zone"] in [r[0] for r in puddles.ROOMS] for q in self.info])
        self.assertTrue((i[~room] < 0).all())
        self.assertTrue((i[room] >= 0).all())

    def test_spread_over_the_place(self):
        self.assertGreaterEqual(len(self.info), 10)
        self.assertLessEqual(len(self.info), 24)
        self.assertGreaterEqual(len({q["zone"] for q in self.info}), 6)
        c = np.array([q["c"] for q in self.info])
        for i in range(len(c)):
            for j in range(i):
                self.assertGreater(np.linalg.norm(c[i] - c[j]), 6.0)

    def test_where_they_are_asked_for(self):
        import puddles
        for name, what in puddles.AT:
            if name not in self.P.names:
                continue
            lo, hi = self.P.box(name)
            d = [np.linalg.norm(np.maximum(np.maximum(lo - q["c"], np.array(q["c"]) - hi), 0)[[0, 2]]) for q in self.info]
            self.assertLess(min(d), 3.0, name)
            if what == "in":                                              # in it, not somewhere on it: at the bottom
                self.assertLess(self.info[int(np.argmin([x + abs(q["c"][1] - lo[1]) for x, q in zip(d, self.info)]))]["c"][1], lo[1] + 0.06, name)
        _, _, at, far = puddles.LEAK                                      # what the gates let through
        self.assertLess(min(np.hypot(q["c"][0] - at[0], q["c"][2] - at[1]) for q in self.info), far)

    def test_mirror_what_is_there(self):
        f = os.path.join(WORK, "out", "wet.bin")
        if not os.path.exists(f):
            self.skipTest("not taken yet")
        import puddles
        a = np.fromfile(f, np.float32).reshape(len(self.info), puddles.SIZE, puddles.SIZE, 3)
        self.assertTrue(np.isfinite(a).all())
        sun = np.array(json.load(open(os.path.join(WORK, "sky", "sky.json")))["dir"], float)
        sun /= np.linalg.norm(sun)
        seen = 0
        for k, q in enumerate(self.info):
            L = a[k].mean(-1)
            self.assertGreater(L.max() / max(np.median(L), 1e-6), 1.2, q)
            y, x = np.unravel_index(np.argmax(L), L.shape)
            d = puddles.direction((x + 0.5) / puddles.SIZE, (y + 0.5) / puddles.SIZE)
            if np.degrees(np.arccos(np.clip(d @ sun, -1, 1))) < 3.0:
                seen += 1
        self.assertGreaterEqual(seen, 4)                              # the sun stands where it should in those that see it

    def test_round_trip(self):
        import puddles
        rng = np.random.default_rng(1)
        for _ in range(200):
            d = rng.normal(size=3)
            d[1] = abs(d[1])
            d /= np.linalg.norm(d)
            u, v = puddles.square(d)
            self.assertLess(np.linalg.norm(puddles.direction(u, v) - d), 1e-6)


class Lamps(unittest.TestCase):
    """Lamps with a colour: in the bake's list, on their glass, and in a light made over without a bake."""

    def test_tint(self):
        import relight
        bulb = (1.0, 0.8, 0.55)
        warm = [dict(p=[0, 2, 0], w=0.8), dict(p=[6, 2, 0], w=0.8)]
        P = np.array([[0, 0, 0], [3, 0, 0], [6, 0, 0], [0, 1.0, 3.0]], float)
        N = np.tile([0, 1.0, 0], (4, 1))
        np.testing.assert_allclose(relight.tint(P, N, warm, bulb), 1.0, atol=1e-5)
        red = [dict(warm[0], color=[1.0, 0.1, 0.05]), warm[1]]
        t = relight.tint(P, N, red, bulb) * bulb
        self.assertLess(t[0][1], 0.40)                                  # red under the red one
        self.assertGreater(t[2][1], 0.65)                               # hardly under the other
        self.assertTrue(t[0][1] < t[1][1] < t[2][1])
        up = relight.tint(P[:1], [[0, -1.0, 0]], red, bulb) * bulb      # turned away from both: what comes round corners, still tinged
        self.assertTrue(0.1 < up[0][1] < 0.75)

    def test_the_volume_is_the_same_for_the_same_look(self):
        import tempfile
        import probes
        f = os.path.join(WORK, "bake", "hi", "P16.npz")
        if not os.path.exists(f):
            self.skipTest("not kept")
        z = np.load(f)
        look = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "look.json")))
        if any("color" in q for q in json.load(open(os.path.join(WORK, "geo", "lamps.json")))):
            self.skipTest("lamps have colours that the kept bake has not")
        with tempfile.TemporaryDirectory() as d:
            probes.pack({k: z[k].astype(np.float32) for k in z.files}, look=look, out=d)
            a = np.fromfile(os.path.join(d, "vol.bin"), np.float16).astype(float)
        b = np.fromfile(os.path.join(WORK, "light", "vol.bin"), np.float16).astype(float)
        self.assertLess(np.abs(a - b).max(), 0.02)

    def test_the_glass_has_the_lamps_colour(self):
        L = json.load(open(os.path.join(WORK, "geo", "lamps.json")))
        hued = [q for q in L if "color" in q]
        if not hued:
            self.skipTest("built before lamps had colours")
        z = np.load(os.path.join(WORK, "geo", "extra_dress.npz"), allow_pickle=True)
        V, C, T = z["V"], z["COL"], z["T"]
        k = np.unique(T[z["slot"] == list(z["slots"]).index("glow")])
        for q in L:
            near = k[(np.hypot(V[k, 0] - q["p"][0], V[k, 2] - q["p"][2]) < 0.2) & (np.abs(V[k, 1] - q["p"][1] - 0.1) < 0.4)]
            if "cone" in q or "area" in q:
                continue
            self.assertGreater(len(near), 20)
            np.testing.assert_allclose(C[near][:, :3], np.tile(q.get("color", (0, 0, 0)), (len(near), 1)), atol=0.01)


if __name__ == "__main__":
    unittest.main()
