"""Tests of the things that stand about (things.py).  cd tools/art && ../../.venv/bin/python -W ignore -m unittest test_things"""
import json
import os
import sys
import unittest

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import things
from meshkit import Mesh

UP = np.array([0, 1.0, 0])


def made(kind, size, shape="box", yaw=0.0, axis="y", pos=(0, 0, 0), **more):
    M, K = Mesh(), things.Marks()
    things.make(M, K, dict(name="X", kind=kind, shape=shape, size=list(size), pos=list(pos), yaw=yaw, axis=axis, **more), 5)
    return M.arrays(), K.arrays()


def local(V, yaw):
    c, s = np.cos(np.radians(yaw)), np.sin(np.radians(yaw))
    X, Z = np.array([c, 0, -s]), np.array([s, 0, c])
    return np.column_stack([V @ X, V[:, 1], V @ Z])


class Every(unittest.TestCase):
    """What the level is told a thing's size is, is the size it is drawn in."""

    def each(self):
        for q in things.CATALOGUE:
            a, k = made(q["kind"], q["size"], q.get("shape", "box"), axis=q.get("axis", "y"))
            yield q, a, k

    def test_it_stays_in_its_box(self):
        for q, a, k in self.each():
            h = np.array(q["size"]) / 2
            for what, V in (("drawn", a["V"]), ("marks", k["V"])):
                if not len(V):
                    continue
                o = V - [0, h[1], 0]
                out = (np.abs(o) - h).max(0)
                lim = 0.003 if what == "marks" else 0.0011                     # a mark lies 2 mm in front of what it is on
                free = q.get("over", 0.0)                                      # a stove pipe may stand over the roof, out of reach
                self.assertLessEqual(out[0], lim, (q["kind"], what, out))
                self.assertLessEqual(out[2], lim, (q["kind"], what, out))
                self.assertLessEqual(out[1], lim + free, (q["kind"], what, out))

    def test_it_fills_its_box(self):
        for q, a, k in self.each():
            lo, hi = a["V"].min(0), a["V"].max(0)
            h = np.array(q["size"]) / 2
            if q.get("over"):
                hi[1] = min(hi[1], q["size"][1])
            miss = np.maximum(h * [1, 2, 1] - hi, lo - (-h * [1, 0, 1]))
            self.assertLessEqual(miss.max(), 0.020, (q["kind"], miss))

    def test_what_is_ground_or_stood_on_is_where_the_level_says(self):
        """Of every edge that is ground, and of every pad, the drawn face is within 1 cm of the box."""
        for q, a, k in self.each():
            for name in q.get("faces", ()):
                i = "xyz".index(name[1])
                side = 1 if name[0] == "+" else -1
                h = np.array(q["size"]) / 2
                V = a["V"] - [0, h[1], 0]
                T = a["T"]
                P = V[T]
                n = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
                A = np.linalg.norm(n, axis=1) / 2
                n /= np.maximum(2 * A[:, None], 1e-12)
                on = (n[:, i] * side > 0.95) & (np.abs(P[:, :, i].mean(1) - side * h[i]) < 0.010)
                full = np.prod([2 * h[j] for j in range(3) if j != i])
                self.assertGreater(A[on].sum() / full, 0.80, (q["kind"], name, A[on].sum() / full))

    def test_normals_look_out(self):
        for q, a, k in self.each():
            V, N, T = a["V"], a["N"], a["T"]
            P = V[T]
            n = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
            A = np.linalg.norm(n, axis=1)
            good = A > 1e-9
            d = (n[good] / A[good][:, None] * N[T][good].mean(1)).sum(1)
            self.assertGreater(d.min(), 0.2, (q["kind"], int((d <= 0.2).sum()), len(d)))
            self.assertLess((~good).mean(), 0.01, q["kind"])
            self.assertLess(abs(np.linalg.norm(N, axis=1) - 1).max(), 1e-3, q["kind"])

    def test_texture_is_to_scale(self):
        """A metre of surface is a metre of texture (but on wheels, lamps and such little turned things)."""
        for q, a, k in self.each():
            V, UV, T = a["V"], a["UV"], a["T"]
            P, U = V[T], UV[T]
            A = np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=1) / 2
            e, f = U[:, 1] - U[:, 0], U[:, 2] - U[:, 0]
            B = np.abs(e[:, 0] * f[:, 1] - e[:, 1] * f[:, 0]) / 2
            big = A > 0.004
            r = B[big] / A[big]
            bad = (r < 0.5) | (r > 2.0)
            self.assertLess(A[big][bad].sum() / A.sum(), 0.10, (q["kind"], A[big][bad].sum() / A.sum()))

    def test_not_too_dear(self):
        for q, a, k in self.each():
            self.assertLessEqual(len(a["T"]) + len(k["T"]), q.get("most", 4000), q["kind"])

    def test_slots_have_materials(self):
        src = open(os.path.join(things.ROOT, os.environ.get("GAME", "game"), "src", "art", "materials.gd")).read()
        for q, a, k in self.each():
            for s in a["slots"]:
                self.assertTrue('"%s"' % s in src or str(s) in ("pane", "glow", "dark_gap"), (q["kind"], s))

    def test_nothing_in_the_same_plane(self):
        """No two faces of a thing lie in the same place looking the same way (they would flicker)."""
        for q, a, k in self.each():
            V, T = a["V"], a["T"]
            P = V[T]
            n = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
            A = np.linalg.norm(n, axis=1) / 2
            n /= np.maximum(2 * A[:, None], 1e-12)
            c = P.mean(1)
            rng = np.random.default_rng(1)
            idx = np.flatnonzero(A > 0.0025)
            idx = rng.permutation(idx)[:500]
            for i in idx:
                d = np.abs((P[:, 0] - c[i]) @ n[i])
                near = np.flatnonzero((np.abs(n @ n[i]) > 0.999) & ((n @ n[i]) > 0) & (d < 0.0009) & (np.arange(len(T)) != i) & (A > 1e-6))
                for j in near:
                    # is the middle of i inside j?
                    b, e, f = P[j]
                    m = np.linalg.lstsq(np.column_stack([e - b, f - b]), c[i] - b, rcond=None)[0]
                    self.assertFalse(m[0] > 0.02 and m[1] > 0.02 and m.sum() < 0.98, (q["kind"], c[i].round(3), n[i].round(2)))


class Turned(unittest.TestCase):
    def test_yaw_and_place(self):
        for yaw in (0, 90, 37):
            a, k = made("cabinet", (1.2, 1.6, 0.45), yaw=yaw, pos=(10, 2, -5))
            L = local(a["V"] - [10, 2, -5], yaw)
            self.assertLess(np.abs(L[:, 0]).max(), 0.6011)
            self.assertLess(np.abs(L[:, 2]).max(), 0.2261)
            self.assertGreater(np.abs(L[:, 0]).max(), 0.58)

    def test_another_size_fits_too(self):
        """The builder may change the sizes a little."""
        for kind, size in (("timber", (1.3, 0.62, 4.2)), ("barrier", (2.5, 0.80, 0.62)), ("pallets", (1.2, 0.58, 0.8)), ("stoplogs", (0.6, 0.5, 2.4)), ("crates", (1.8, 0.8, 0.9)), ("hut", (2.2, 2.6, 3.4))):
            a, k = made(kind, size)
            h = np.array(size) / 2
            V = a["V"][a["V"][:, 1] < size[1] + 0.0011] - [0, h[1], 0]
            self.assertLessEqual((np.abs(V) - h).max(), 0.0011, kind)
            self.assertLessEqual((h - np.abs(V).max(0)).max(), 0.02, kind)


class Van(unittest.TestCase):
    def test_its_bonnet_is_where_the_level_has_it(self):
        """The level builds it as two boxes: the lower one whole, the upper one set back from the bonnet."""
        for end in (1, -1):
            for yaw in (0.0, 90.0, 180.0):
                q = dict(name="Works Van", kind="van", shape="box", pos=[-48.2, 5.0, -48.4], yaw=yaw, size=[4.6, 2.1, 1.9])
                a = np.radians(yaw)
                X, Z = np.array([np.cos(a), 0, -np.sin(a)]), np.array([np.sin(a), 0, np.cos(a)])
                M = Mesh()
                c = np.array(q["pos"])
                M.box(c + UP * 0.55, X, UP, Z, (4.6, 1.1, 1.9), "prop")
                M.box(c + UP * 1.595 - X * end * 0.625, X, UP, Z, (3.35, 1.01, 1.8), "prop")
                k = M.arrays()
                self.assertEqual(things.nose(q, k["V"], k["T"], k["slots"], k["slot"]), end, (end, yaw))


class Strapped(unittest.TestCase):
    """Drums that touch are solid as if a band went round them: one is drawn."""

    def groups(self):
        four = [dict(name="D%d" % i, kind="drums", shape="cyl", pos=[x, 2.6, z], yaw=0, size=[0.58, 0.88, 0.58]) for i, (x, z) in enumerate(((0, 0), (0.576, 0), (0, 0.576), (0.576, 0.576)))]
        three = [dict(name="H%d" % i, kind="drums", shape="cyl", pos=[10 + x, 2.6, z], yaw=0, size=[0.58, 0.88, 0.58]) for i, (x, z) in enumerate(((0, 0), (0.576, 0), (0.288, -0.4988)))]
        alone = [dict(name="A", kind="drums", shape="cyl", pos=[20, 2.6, 0], yaw=0, size=[0.58, 0.88, 0.58])]
        return four, three, alone

    def test_who_belongs_together(self):
        four, three, alone = self.groups()
        g = things.strapped(four + three + alone + [dict(name="B", kind="bin", shape="cyl", pos=[0.3, 2.6, 0.9], yaw=0, size=[0.5, 0.8, 0.5])])
        self.assertEqual(sorted(sorted(q["name"] for q in x) for x in g), [["D0", "D1", "D2", "D3"], ["H0", "H1", "H2"]])

    def test_it_goes_round_and_not_through(self):
        for g in self.groups()[:2]:
            M = Mesh()
            things.strap(M, g)
            a = M.arrays()
            V, T = a["V"], a["T"]
            C = np.array([q["pos"] for q in g])
            r = np.hypot(V[:, None, 0] - C[None, :, 0], V[:, None, 2] - C[None, :, 2]).min(1)
            self.assertGreater(r.min(), 0.29 - 0.009 - 1e-4)                            # not in a drum's body
            for f in np.linspace(0.05, 0.95, 19):                                        # nor between one corner of it and the next
                for a, b in ((0, 1), (1, 2), (2, 0)):
                    m = V[T[:, a]] * f + V[T[:, b]] * (1 - f)
                    r = np.hypot(m[:, None, 0] - C[None, :, 0], m[:, None, 2] - C[None, :, 2]).min(1)
                    self.assertGreater(r.min(), 0.29 - 0.009 + 0.0005)
            from scipy.spatial import ConvexHull
            ang = np.linspace(0, 2 * np.pi, 361)
            ring = (C[:, None, [0, 2]] + 0.29 * np.column_stack([np.cos(ang), np.sin(ang)])[None]).reshape(-1, 2)
            h = ConvexHull(ring)
            self.assertLessEqual((h.equations[:, :2] @ V[:, [0, 2]].T + h.equations[:, 2:]).max(), 1e-3)          # nor out of what is solid
            P = V[T]
            n = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
            A = np.linalg.norm(n, axis=1) / 2
            c = P.mean(1) - C.mean(0)
            face = np.abs(n[:, 1]) < 0.3 * 2 * A
            self.assertGreater(((n[:, 0] * c[:, 0] + n[:, 2] * c[:, 2])[face] > 0).mean(), 0.9)                    # looks out
            b = 0.29 - 0.0075
            hull = 2 * np.pi * b + {4: 4 * 0.576, 3: 3 * 0.576}[len(g)]
            self.assertLess(abs(A[face].sum() / (hull * things.STRAP) - 1), 0.12)
            self.assertLess(len(T), 400)


def points_on(V, T, step):
    """Points all over triangles, at most `step` apart."""
    out = []
    P = np.asarray(V, float)[np.asarray(T)]
    long = np.linalg.norm(P[:, [1, 2, 0]] - P, axis=2).max(1)
    n = np.clip(np.ceil(long / step).astype(int), 1, 400)
    for k in np.unique(n):
        i, j = np.meshgrid(np.arange(k + 1), np.arange(k + 1), indexing="ij")
        m = i + j <= k
        a, b = i[m] / k, j[m] / k
        q = P[n == k]
        out.append((q[:, None, 0] * (1 - a - b)[None, :, None] + q[:, None, 1] * a[None, :, None] + q[:, None, 2] * b[None, :, None]).reshape(-1, 3))
    return np.vstack(out)


def to_triangles(P, V, T, chunk=400):
    """Exact distance of points to the nearest triangle."""
    A, B, C = (np.asarray(V, float)[np.asarray(T)[:, k]] for k in range(3))
    ab, ac, n = B - A, C - A, np.cross(B - A, C - A)
    nn = np.maximum((n * n).sum(1), 1e-18)

    def seg(p, a, d):
        t = np.clip(((p[:, None] - a) * d).sum(2) / np.maximum((d * d).sum(1), 1e-18), 0, 1)
        return np.linalg.norm(p[:, None] - (a + t[..., None] * d), axis=2)
    out = []
    for k in range(0, len(P), chunk):
        p = P[k:k + chunk]
        w = p[:, None] - A
        u, v = (np.cross(w, ac) * n).sum(2) / nn, (np.cross(ab, w) * n).sum(2) / nn
        inside = (u >= 0) & (v >= 0) & (u + v <= 1)
        d = np.minimum(np.minimum(seg(p, A, ab), seg(p, A, ac)), seg(p, B, C - B))
        out.append(np.where(inside, np.abs((w * n).sum(2)) / np.sqrt(nn), d).min(1))
    return np.concatenate(out) if out else np.zeros(0)


def off_drawn(P, V, T, step=0.03):
    """How far points are off what is drawn; exact where it is more than 4 cm."""
    from scipy.spatial import cKDTree
    d = cKDTree(points_on(V, T, step)).query(P)[0]
    m = d > 0.04
    # what is near has few triangles
    for k in range(0, int(m.sum()), 2000):
        i = np.flatnonzero(m)[k:k + 2000]
        lo, hi = P[i].min(0) - d[i].max(), P[i].max(0) + d[i].max()
        W = np.asarray(V)[np.asarray(T)]
        near = (W.max(1) >= lo).all(1) & (W.min(1) <= hi).all(1)
        d[i] = to_triangles(P[i], V, np.asarray(T)[near])
    return d


def boxes_of(q):
    """What the level makes solid of a thing that is no cylinder: boxes (middle, half size), standing on y = 0. A van is two."""
    w, h, d = q["size"]
    if q["kind"] == "van":
        return [((0, 0.55, 0), (w / 2, 0.55, d / 2)), ((-0.625, 1.6, 0), (3.35 / 2, 0.5, 0.9))]
    return [((0, h / 2, 0), (w / 2, h / 2, d / 2))]


class Solid(unittest.TestCase):
    """What the level makes solid of a thing is drawn within 5 cm, and what is drawn is solid within 5.6 cm: as the proving program
    (game/tests/prove/lib/drawn.gd) looks at it, up to 2 m over the ground. The ground itself is drawn and solid."""

    def skin(self, q):
        """Points on a thing's solid outside, its underside left out."""
        w, h, d = q["size"]
        g = lambda a, b: np.linspace(a, b, max(2, int(np.ceil(abs(b - a) / 0.02)) + 1))
        out = []
        if q.get("shape") == "cyl" and q.get("axis", "y") == "y":
            R = w / 2
            a, y = np.meshgrid(np.arange(0, 2 * np.pi, 0.02 / R), g(0.0, h))
            out.append(np.column_stack([R * np.cos(a.ravel()), y.ravel(), R * np.sin(a.ravel())]))
            x, z = np.meshgrid(g(-R, R), g(-R, R))
            m = np.hypot(x, z) <= R
            out.append(np.column_stack([x[m], np.full(m.sum(), h), z[m]]))
        elif q.get("shape") == "cyl":
            R = h / 2
            a, x = np.meshgrid(np.arange(0, 2 * np.pi, 0.02 / R), g(-w / 2, w / 2))
            out.append(np.column_stack([x.ravel(), R + R * np.cos(a.ravel()), R * np.sin(a.ravel())]))
            y, z = np.meshgrid(g(-R, R), g(-R, R))
            m = np.hypot(y, z) <= R
            for s in (-1, 1):
                out.append(np.column_stack([np.full(m.sum(), s * w / 2), R + y[m], z[m]]))
        else:
            for c, s in boxes_of(q):
                for i in range(3):
                    j, k = [n for n in range(3) if n != i]
                    for side in (-1, 1):
                        if i == 1 and side < 0:
                            continue
                        u, v = np.meshgrid(g(-s[j], s[j]), g(-s[k], s[k]))
                        P = np.zeros((u.size, 3))
                        P[:, i], P[:, j], P[:, k] = side * s[i], u.ravel(), v.ravel()
                        P = P + c
                        for c2, s2 in boxes_of(q):                                        # what is inside another box is no outside
                            P = P[~(np.abs(P - c2) < np.array(s2) - 1e-6).all(1)]
                        out.append(P)
        P = np.vstack(out)
        return P[(P[:, 1] > 0.001) & (P[:, 1] < 2.0)]

    def out_of(self, q, P):
        """How far points stand out of a thing's solid."""
        w, h, d = q["size"]
        if q.get("shape") == "cyl" and q.get("axis", "y") == "y":
            return np.hypot(np.maximum(np.hypot(P[:, 0], P[:, 2]) - w / 2, 0), np.maximum(np.maximum(P[:, 1] - h, -P[:, 1]), 0))
        if q.get("shape") == "cyl":
            return np.hypot(np.maximum(np.hypot(P[:, 1] - h / 2, P[:, 2]) - h / 2, 0), np.maximum(np.abs(P[:, 0]) - w / 2, 0))
        return np.min([np.linalg.norm(np.maximum(np.abs(P - c) - s, 0), axis=1) for c, s in boxes_of(q)], axis=0)

    def test_what_is_solid_is_drawn(self):
        for q in things.CATALOGUE:
            with self.subTest(q["kind"]):
                a, k = made(q["kind"], q["size"], q.get("shape", "box"), axis=q.get("axis", "y"))
                P = self.skin(q)
                far = np.minimum(off_drawn(P, a["V"], a["T"]), P[:, 1])
                bad = far > 0.05
                self.assertEqual(int(bad.sum()), 0, (q["kind"], far.max().round(3), P[far.argmax()].round(3), int(bad.sum()) * 0.0004))

    def test_what_is_drawn_is_solid(self):
        for q in things.CATALOGUE:
            with self.subTest(q["kind"]):
                a, k = made(q["kind"], q["size"], q.get("shape", "box"), axis=q.get("axis", "y"))
                P = points_on(a["V"], a["T"], 0.02)
                P = P[P[:, 1] < 2.0]
                far = np.minimum(self.out_of(q, P), np.abs(P[:, 1]))
                self.assertLess(far.max(), 0.056, (q["kind"], P[far.argmax()].round(3)))

    def test_drums_in_a_group(self):
        """Between drums that touch the level is solid as far as a band would reach: something has to be seen there."""
        from scipy.spatial import ConvexHull
        for g in Strapped.groups(None)[:2]:
            M, K = Mesh(), things.Marks()
            for q in g:
                things.make(M, K, q)
            things.strap(M, g)
            things.packers(M, g)
            a = M.arrays()
            C = np.array([q["pos"] for q in g])
            ang = np.linspace(0, 2 * np.pi, 361)
            ring = (C[:, None, [0, 2]] + 0.29 * np.column_stack([np.cos(ang), np.sin(ang)])[None]).reshape(-1, 2)
            o = ring[ConvexHull(ring).vertices]
            o = np.vstack([o, o[:1]])
            s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(o, axis=0), axis=1))])
            u = np.arange(0, s[-1], 0.01)
            edge = np.column_stack([np.interp(u, s, o[:, 0]), np.interp(u, s, o[:, 1])])
            y = np.arange(0.02, 0.88, 0.02)
            P = np.column_stack([np.repeat(edge[:, 0], len(y)), 2.6 + np.tile(y, len(edge)), np.repeat(edge[:, 1], len(y))])
            far = np.minimum(off_drawn(P, a["V"], a["T"]), P[:, 1] - 2.6)
            bad = far > 0.05
            self.assertEqual(int(bad.sum()), 0, (far.max().round(3), P[far.argmax()].round(3), int(bad.sum()) * 0.0002))
            h = ConvexHull(ring)
            # from above too: the level is closed there (prove_drawn found the hole in the middle of four, Nov 29)
            gx, gz = np.meshgrid(np.arange(o[:, 0].min(), o[:, 0].max(), 0.01), np.arange(o[:, 1].min(), o[:, 1].max(), 0.01))
            G = np.column_stack([gx.ravel(), gz.ravel()])
            G = G[(h.equations[:, :2] @ G.T + h.equations[:, 2:]).max(0) < -0.03]
            top = np.column_stack([G[:, 0], np.full(len(G), 2.6 + 0.88), G[:, 1]])
            far = off_drawn(top, a["V"], a["T"])
            self.assertLess(far.max(), 0.05, ("top", top[far.argmax()].round(3)))
            out = points_on(a["V"], a["T"], 0.02)
            self.assertLessEqual((h.equations[:, :2] @ out[:, [0, 2]].T + h.equations[:, 2:]).max(), 2e-3)            # and nothing of it stands out


class Replaced(unittest.TestCase):
    """Which of the level's own faces are left out: those of the boxes that have a model, and no others."""

    def world(self, *boxes):
        M = Mesh()
        for c, size, slot in boxes:
            M.box(np.array(c) + [0, size[1] / 2, 0], (1, 0, 0), UP, (0, 0, 1), size, slot)
        a = M.arrays()
        return a["V"], a["T"], np.array(a["slots"])[a["slot"]]

    def test_boxes_with_a_model(self):
        props = [dict(name="A", kind="crates", shape="box", pos=[5, 1, 5], yaw=0, size=[0.9, 0.9, 0.9]), dict(name="B", kind="unheard_of", shape="box", pos=[9, 1, 5], yaw=0, size=[1, 1, 1])]
        V, T, slot = self.world(((5, 1, 5), (0.9, 0.9, 0.9), "prop"), ((9, 1, 5), (1, 1, 1), "prop"), ((5, 0, 5), (8, 1, 8), "conc_slab"), ((5.0, 1, 6.2), (0.9, 0.9, 0.9), "prop"))
        m = things.replaced(V, T, slot == "prop", props)
        self.assertEqual(m.reshape(4, 12).all(1).tolist(), [True, False, False, False])
        self.assertEqual(int(m.sum()), 12)

    def test_turned_and_sunk(self):
        props = [dict(name="A", kind="barrier", shape="box", pos=[5, 1, 5], yaw=90, size=[2.0, 0.82, 0.6])]
        V, T, slot = self.world(((5, 0.6, 5), (0.6, 1.22, 2.0), "prop"))                  # built down into the ground, its long side along z
        self.assertTrue(things.replaced(V, T, slot == "prop", props).all())

    def test_a_lying_cylinder_and_three_that_touch(self):
        props = [dict(name="P%d" % i, kind="pipes", shape="cyl", axis="x", pos=[5, y, z], yaw=0, size=[1.8, 1.0, 1.0]) for i, (y, z) in enumerate(((1, 4.5), (1, 5.5), (1.866, 5.0)))]
        M = Mesh()
        for q in props:
            M.lathe(np.array(q["pos"]) + [-0.9, 0.5, 0], (1, 0, 0), [(0, 0), (0.5, 0), (0.5, 1.8), (0, 1.8)], "prop", 24)
        a = M.arrays()
        self.assertTrue(things.replaced(a["V"], a["T"], np.ones(len(a["T"]), bool), props).all())


if __name__ == "__main__":
    unittest.main()
