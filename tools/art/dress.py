"""Building details the level leaves to the art: arch rings, sills, pilasters, gutters, copings, letters, roof steel, hall fittings, stains.

Everything is found from the geometry by rule (survey.py): slots, zones, rooms, openings, eaves. The level's own rule is kept:
what stands out more than 5 cm is at least 4 m above ground that can be ridden, or inside something already solid.
Writes work/art/geo/extra_dress.npz (solid: also in the bakes) and skin_dress.npz (thin: only in the game).
"""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import coats
from meshkit import Mesh
from survey import Survey
from world import LEVEL, WORK

UP = np.array([0, 1.0, 0])
HIGH = 4.0
FLAT = 0.048


def weld(V, T, q=500):
    P = np.round(V * q).astype(np.int64)
    _, inv = np.unique(P, axis=0, return_inverse=True)
    return inv.reshape(-1)[T]


class Dress:
    def __init__(self):
        self.s = Survey()
        self.M, self.K = Mesh(), Mesh()
        self.kuv2 = []                                            # second coordinates of the skins, in step with K
        self.meta = json.load(open(os.path.join(LEVEL, "meta.json")))
        self.rng = np.random.default_rng(2026)
        v = self.s.V[self.s.T[self.s.zone != self.s.zones.index("bounds")]].reshape(-1, 3) if "bounds" in self.s.zones else self.s.V
        self.mid = (v.min(0) + v.max(0)) / 2
        self.windows = json.load(open(os.path.join(WORK, "geo", "windows.json")))
        g = np.load(os.path.join(WORK, "geo", "world.npz"))
        self.UV, self.UV2, self.PAGE = g["UV"].astype(float), g["UV2"].astype(float), g["PAGE"]
        self.notes = {}
        self.fixed = []                                           # plates, ties and lamps on walls: what was put where
        self.ghosts = []                                          # and where paintwork.py is to paint the works' mottoes

    # ---- small helpers
    def col(self):
        return (0, 0, 0, float(self.rng.random()))

    def prism(self, w, poly, d0, d1, slot, col=None, M=None, sides=True):
        """A flat shape on a wall, given in (u, y) anticlockwise, standing from d0 to d1 in front of it."""
        s, M = self.s, M or self.M
        col = col or self.col()
        f = [s.on(w, u, y, d1) for u, y in poly]
        uv = np.array(poly) * [1, -1]
        M.add(f, w["n"], uv, [(0, i, i + 1) for i in range(1, len(f) - 1)], slot, col)
        if sides:
            b = [s.on(w, u, y, d0) for u, y in poly]
            for k in range(len(f)):
                j = (k + 1) % len(f)
                M.quad(b[k], b[j], f[j], f[k], slot, col)

    def wbox(self, w, u0, u1, y0, y1, d0, d1, slot, col=None, bevel=0.0, skip=()):
        s = self.s
        self.M.box(s.on(w, (u0 + u1) / 2, (y0 + y1) / 2, (d0 + d1) / 2), w["u"], UP, w["n"], (u1 - u0, y1 - y0, d1 - d0), slot, col or self.col(), skip, bevel)

    def above(self, w, u, y, d=0.5):
        """Height over the ground in front of a wall."""
        p = self.s.on(w, u, y, d)
        g, _ = self.s.ground(p[0], p[2], p[1])
        return 99.0 if g is None else y - g

    def inner(self, w):
        p = self.s.on(w, (w["u0"] + w["u1"]) / 2, 0)
        return float(w["n"] @ (self.mid - p)) > 0

    def skin(self, V, n, uv, T, slot, uv2, col=(1, 0, 0, 0)):
        self.K.add(V, n, uv, T, slot, col)
        self.kuv2.append(np.broadcast_to(np.asarray(uv2, float), (len(np.asarray(V).reshape(-1, 3)), 2)).copy())

    def light_at(self, P, n, reach=0.2):
        """Lightmap coordinates of what lies behind points P (looking along -n); None where the pieces are not one chart."""
        P = np.asarray(P, float)
        t, tri = self.s.R.cast(P + n * 0.05, -np.asarray(n, float), reach)
        if (tri < 0).any():
            return None
        out = np.empty((len(P), 2))
        pg = set()
        for k in range(len(P)):
            vi = self.s.T[tri[k]]
            a, b, c = self.s.V[vi]
            q = P[k]
            m = np.column_stack([b - a, c - a])
            uvw, *_ = np.linalg.lstsq(m, q - a, rcond=None)
            w = np.array([1 - uvw.sum(), *uvw])
            p = int(self.PAGE[vi[0]])
            pg.add(p)
            e = w @ self.UV2[vi]
            out[k] = (e[0] + p, e[1]) if p >= 0 else (-1, -1)
        if len(pg) != 1:
            return None
        return out

    def count(self, k, n=1):
        self.notes[k] = self.notes.get(k, 0) + n

    # ---- openings
    def arches(self):
        for w in self.s.walls(slots=["brick_wall", "granite_rust"], min_len=3, min_h=2, min_area=10):
            for a in self.s.arcs(w):
                cu, cy = a["c"]
                hi = self.above(w, cu, cy + a["r"]) - 0.6 > HIGH + (a["r"] > 2)
                if w["slot"] == "brick_wall":
                    self.brick_arch(w, a)
                    self.keystone(w, a, 0.34 if a["r"] < 2.6 else 0.48, FLAT, "stone_trim")
                else:
                    self.stone_arch(w, a)
                self.count("arches")

    def brick_arch(self, w, a):
        rings = [(0.0, 0.215, 0.026, 0.085)]
        if a["r"] > 1.0:
            rings.append((0.228, 0.103, 0.045, 0.085))
        if a["r"] > 2.0:
            rings.insert(1, (0.228, 0.215, 0.026, 0.085))
            rings[-1] = (0.456, 0.103, 0.045, 0.085)
        key = 0.20 / a["r"]
        am = np.pi / 2
        # joints: a bed of mortar just proud of the wall
        ro = a["r"] + rings[-1][0] + rings[-1][1] + 0.01
        N = max(8, int((a["a1"] - a["a0"]) * ro / 0.18))
        th = np.linspace(a["a0"], a["a1"], N + 1)
        for i in range(N):
            q = [(a["c"][0] + r * np.cos(t), a["c"][1] + r * np.sin(t)) for r, t in ((a["r"], th[i]), (ro, th[i]), (ro, th[i + 1]), (a["r"], th[i + 1]))]
            self.prism(w, q, 0, 0.012, "mortar", (0, 0, 0, 0.5), sides=False)
        for off, dep, proud, pitch in rings:
            r0 = a["r"] + off
            mid = r0 + dep * 0.3
            n = max(4, int(round((a["a1"] - a["a0"]) * mid / pitch)))
            g = 0.0055 / mid
            for i in range(n):
                t0, t1 = a["a0"] + (a["a1"] - a["a0"]) * i / n, a["a0"] + (a["a1"] - a["a0"]) * (i + 1) / n
                if abs((t0 + t1) / 2 - am) < key:
                    continue
                d = proud + self.rng.normal(0, 0.0015)
                q = [(a["c"][0] + r * np.cos(t), a["c"][1] + r * np.sin(t)) for r, t in ((r0, t0 + g), (r0 + dep, t0 + g), (r0 + dep, t1 - g), (r0, t1 - g))]
                self.prism(w, q, 0, d, "brick_clay")

    def keystone(self, w, a, h, proud, slot):
        r0, r1 = a["r"] - 0.012, a["r"] + h + 0.06
        for lo, hi, k in ((r0, r1, 1.0),):
            q = []
            for r, sg in ((lo, 1), (hi, 1), (hi, -1), (lo, -1)):
                half = (0.135 if a["r"] < 2.6 else 0.19) * (1.0 if r == lo else 1.35)
                q.append((a["c"][0] - sg * half, a["c"][1] + np.sqrt(max(r * r - half * half, 0))))
            q = [q[0], q[3], q[2], q[1]]
            self.prism(w, q, -0.25, proud, slot)
        # springers
        for e, s in ((a["a0"], 1), (a["a1"], -1)):
            if abs(np.sin(e)) < 0.25 and a["r"] > 1.0:
                u = a["c"][0] + a["r"] * np.cos(e)
                d = 1 if s > 0 else -1
                u0, u1 = sorted((u, u + d * (h + 0.02)))
                y = a["c"][1] + a["r"] * np.sin(e)
                self.wbox(w, u0, u1, y - 0.20, y, -0.05, FLAT, slot, bevel=0.006)

    def stone_arch(self, w, a):
        """Rusticated voussoirs: odd number, the middle one is the key."""
        dep = 0.62
        n = int(round((a["a1"] - a["a0"]) * (a["r"] + dep * 0.5) / 0.46)) // 2 * 2 + 1
        g = 0.010 / (a["r"] + dep * 0.5)
        for i in range(n):
            t0, t1 = a["a0"] + (a["a1"] - a["a0"]) * i / n + g, a["a0"] + (a["a1"] - a["a0"]) * (i + 1) / n - g
            key = i == n // 2
            r0, r1 = a["r"] - (0.02 if key else 0), a["r"] + dep + (0.16 if key else 0.05 * (i % 2))
            d = 0.10 if key else 0.048
            P = lambda r, t: (a["c"][0] + r * np.cos(t), a["c"][1] + r * np.sin(t))
            c = self.col()
            m = 0.022
            mt = m / (a["r"] + dep * 0.5)
            outer = [P(r0, t0), P(r1, t0), P(r1, t1), P(r0, t1)]
            inner = [P(r0 + m, t0 + mt), P(r1 - m, t0 + mt), P(r1 - m, t1 - mt), P(r0 + m, t1 - mt)]
            self.prism(w, outer, -0.02, d - m, "stone_trim", c)
            fo = [self.s.on(w, u, y, d - m) for u, y in outer]
            fi = [self.s.on(w, u, y, d) for u, y in inner]
            self.M.add(fi, w["n"], np.array(inner) * [1, -1], [(0, 1, 2), (0, 2, 3)], "stone_trim", c)
            for k in range(4):
                j = (k + 1) % 4
                self.M.quad(fo[k], fo[j], fi[j], fi[k], "stone_trim", (0.5, 0, 0, c[3]))

    def sills(self):
        walls = self.s.walls(min_len=2.5, min_h=1.5, min_area=6)
        for q in self.windows:
            if q["roof"]:
                continue
            c, n = np.array(q["center"]), np.array(q["n"])
            lo, hi = np.array(q["lo"]), np.array(q["hi"])
            for w in walls:
                if abs(abs(w["n"] @ n) - 1) > 0.01:
                    continue
                gap = w["o"] - c @ w["n"]
                u = c @ w["u"]
                if not (0.02 < gap < 0.9 and w["u0"] < u < w["u1"] and w["y0"] < c[1] + lo[1] + 0.5 < w["y1"]):
                    continue
                half = (hi[0] - lo[0]) / 2
                y = c[1] + lo[1]
                out = w["slot"] != "plaster"
                h = self.above(w, u, y)
                proud = (0.10 if h > HIGH + 0.3 else FLAT) if out else FLAT * 0.8
                self.wbox(w, u - half - (0.16 if out else 0.08), u + half + (0.16 if out else 0.08), y - (0.16 if out else 0.05), y + 0.015, -gap + 0.03, proud, "stone_trim" if out else "slate_trim", bevel=0.008)
                if not out:
                    break
                self.run_down(w, u - half - 0.2, u + half + 0.2, y - 0.16, min(2.6, h - 0.3), int(self.rng.integers(0, 2)), 0.75)
                self.count("sills")
                break

    def run_down(self, w, u0, u1, y, length, row, amount, step=0.25, d=0.006):
        """Stains running down from y: strips of a repeating row of the atlas, each as long as the wall below is whole."""
        if length < 0.3:
            return
        n = max(1, int(round((u1 - u0) / step)))
        us = np.linspace(u0, u1, n + 1)
        off = self.rng.random()
        ys = np.arange(y - 0.04, y - length, -0.2)
        ok = self.s.flat(w, np.repeat(((us[:-1] + us[1:]) / 2)[:, None], len(ys), 1), np.repeat(ys[None], n, 0), 0.5, 0.03)
        for i in range(n):
            k = len(ys) if ok[i].all() else int(np.argmin(ok[i]))
            L = min(length, k * 0.2)
            if L < 0.3:
                continue
            f = L / length
            v0, v1 = (row * 512 + 8) / 2048, (row * 512 + 8 + 496 * f) / 2048
            V = [self.s.on(w, us[i], y - L, d), self.s.on(w, us[i + 1], y - L, d), self.s.on(w, us[i + 1], y, d), self.s.on(w, us[i], y, d)]
            a0, a1 = us[i] / 4.0 + off, us[i + 1] / 4.0 + off
            e = lambda u: min(1.0, (u - u0) / 0.3, (u1 - u) / 0.3)
            cols = [(amount * max(e(us[i]), 0), 0, 0, 0), (amount * max(e(us[i + 1]), 0), 0, 0, 0)] * 2
            cols = [cols[0], cols[1], cols[1], cols[0]]
            self.skin(V, w["n"], [(a0, v1), (a1, v1), (a1, v0), (a0, v0)], [(0, 1, 2), (0, 2, 3)], "x_stain", (-1, -1), np.array(cols))
            self.count("stain strips")

    def mark(self, w, u, y, wd, h, cell, amount=0.8, d=0.006):
        """One of the single marks in the atlas's last row: cell = (first texel, texels)."""
        if not self.s.flat(w, [u - wd / 3, u, u + wd / 3, u], [y - h * 0.5, y - h * 0.9, y - h * 0.5, y - 0.02], 0.5, 0.03).all():
            return
        x0, x1 = (cell[0] + 6) / 2048, (cell[0] + cell[1] - 6) / 2048
        V = [self.s.on(w, u - wd / 2, y - h, d), self.s.on(w, u + wd / 2, y - h, d), self.s.on(w, u + wd / 2, y, d), self.s.on(w, u - wd / 2, y, d)]
        self.skin(V, w["n"], [(x0, 1 - 8 / 2048), (x1, 1 - 8 / 2048), (x1, 0.75 + 8 / 2048), (x0, 0.75 + 8 / 2048)], [(0, 1, 2), (0, 2, 3)], "x_stain", (-1, -1), (amount, 0, 0, 0))

    # ---- walls
    def gaps(self, w, y0, y1, step=0.1):
        """Stretches of u where the wall is whole between two heights."""
        us = np.arange(w["u0"] + 0.05, w["u1"] - 0.02, step)
        ys = np.arange(y0 + 0.1, y1, 0.25)
        ok = self.s.flat(w, np.repeat(us[:, None], len(ys), 1), np.repeat(ys[None], len(us), 0), 0.5, 0.03).all(1)
        out, st = [], None
        for i, k in enumerate(list(ok) + [False]):
            if k and st is None:
                st = us[i]
            if not k and st is not None:
                out.append((st, us[i - 1]))
                st = None
        return out

    def pilasters(self):
        for w in self.s.walls(slots=["brick_wall"], min_len=12, min_h=6, min_area=60):
            top = self.band_top(w)
            g = [x for x in self.gaps(w, w["y0"], top) if x[1] - x[0] > 1.1]
            for a, b in g:
                m, wd = (a + b) / 2, min(0.80, b - a - 0.5)
                if a < w["u0"] + 0.3:
                    m = w["u0"] + 0.45
                    wd = 0.9
                elif b > w["u1"] - 0.3:
                    m = w["u1"] - 0.45
                    wd = 0.9
                k = [m] if b - a < 5 or wd == 0.9 else list(np.linspace(a + 1.2, b - 1.2, max(2, int((b - a) / 4.5))))
                for m in k:
                    self.brickbox(w, m - wd / 2, m + wd / 2, w["y0"], top, FLAT)
                    self.count("pilasters")

    def band_top(self, w):
        return w["y1"] - 0.62 if w["y1"] - w["y0"] < 12 and not self.gable(w) else min(w["y1"], self.eave_y(w)) - 0.62

    def gable(self, w):
        return w["area"] < 0.93 * (w["u1"] - w["u0"]) * (w["y1"] - w["y0"]) and w["y1"] - w["y0"] > 12

    def eave_y(self, w):
        y = [e["p"][1] for e in self.eaves if np.abs(e["p"] - self.s.on(w, (w["u0"] + w["u1"]) / 2, w["y1"]))[[0, 2]].max() < 60]
        return min(y) if y else w["y1"]

    def brickbox(self, w, u0, u1, y0, y1, d, slot="brick_wall", dd=0.0, ends=True):
        """A projecting piece of brickwork whose courses run on from the wall's own (texture from the wall's triangles)."""
        f = self.wall_uv(w, (u0 + u1) / 2, (y0 + y1) / 2)
        s = self.s
        c = (0, 0, 0, float(self.rng.random()))

        def q(pts, uvp, n):
            V = [s.on(w, u, y, z) for u, y, z in pts]
            self.M.add(V, n, [f(*p) for p in uvp], [(0, 1, 2), (0, 2, 3)], slot, c)
        q([(u0, y0, d), (u1, y0, d), (u1, y1, d), (u0, y1, d)], [(u0, y0), (u1, y0), (u1, y1), (u0, y1)], w["n"])
        q([(u0, y0, -0.02), (u0, y0, d), (u0, y1, d), (u0, y1, -0.02)], [(u0 - d, y0), (u0, y0), (u0, y1), (u0 - d, y1)], -w["u"])
        q([(u1, y0, d), (u1, y0, -0.02), (u1, y1, -0.02), (u1, y1, d)], [(u1, y0), (u1 + d, y0), (u1 + d, y1), (u1, y1)], w["u"])
        if ends:
            q([(u0, y1, d), (u1, y1, d), (u1, y1, -0.02), (u0, y1, -0.02)], [(u0, y1), (u1, y1), (u1, y1 + d), (u0, y1 + d)], UP)
            q([(u0, y0, -0.02), (u1, y0, -0.02), (u1, y0, d), (u0, y0, d)], [(u0, y0 - d), (u1, y0 - d), (u1, y0), (u0, y0)], -UP)

    def wall_uv(self, w, u, y):
        """How the wall's texture lies: function (u, y) -> uv in metres, from the triangle at that place (or any of its triangles)."""
        p = self.s.on(w, u, y, 0.3)
        t, tri = self.s.R.cast([p], -w["n"], 0.6)
        k = int(tri[0])
        if k < 0 or k not in set(w["tris"].tolist()):
            k = int(w["tris"][np.argmax(self.s.A[w["tris"]])])
        vi = self.s.T[k]
        P = self.s.V[vi]
        A = np.column_stack([P @ w["u"], P[:, 1], np.ones(3)])
        C = np.linalg.solve(A, self.UV[vi])
        return lambda a, b: (np.array([a, b, 1.0]) @ C)

    def bands(self):
        """Corbelled courses and dentils under the eaves of brick walls."""
        for w in self.s.walls(slots=["brick_wall"], min_len=12, min_h=6, min_area=60):
            if self.gable(w):
                continue
            top, u0, u1 = w["y1"], w["u0"], w["u1"]
            self.brickbox(w, u0, u1, top - 0.62, top - 0.47, 0.055)
            n = int((u1 - u0) / 0.23)
            for i in range(n):
                u = u0 + (i + 0.5) * (u1 - u0) / n
                self.wbox(w, u - 0.057, u + 0.057, top - 0.47, top - 0.31, 0, 0.105, "brick_clay", skip=("-z", "+y"))
            self.brickbox(w, u0 - 0.11, u1 + 0.11, top - 0.31, top - 0.23, 0.12)
            self.brickbox(w, u0 - 0.15, u1 + 0.15, top - 0.23, top - 0.15, 0.155)
            self.brickbox(w, u0 - 0.19, u1 + 0.19, top - 0.15, top + 0.0, 0.19)
            self.run_down(w, u0 + 0.1, u1 - 0.1, top - 0.62, 1.3, 1, 0.5)
            self.count("bands")

    def find_eaves(self):
        """Low edges of slate roofs (horizontal) and their verges (sloping): dicts p q out kind."""
        s = self.s
        self.eaves, self.verges = [], []
        idx = np.flatnonzero((s.slot == s.slots.index("slate")) & (s.N[:, 1] > 0.2)) if "slate" in s.slots else []
        if not len(idx):
            return
        T = weld(s.V, s.T[idx])
        from charts import components
        lab = components(T, int(T.max()) + 1)
        for l in np.unique(lab):
            t = np.flatnonzero(lab == l)
            lo = s.V[s.T[idx[t]]].reshape(-1, 3)[:, 1].min()
            cnt = {}
            for i in t:
                for k in range(3):
                    e = (T[i, k], T[i, (k + 1) % 3])
                    cnt.setdefault(tuple(sorted(e)), []).append((i, k))
            for e, uses in cnt.items():
                nn = [tuple(np.round(s.N[idx[i]], 2)) for i, _ in uses]
                if len(uses) > 1:
                    continue
                i, k = uses[0]
                p, q = s.V[s.T[idx[i], k]], s.V[s.T[idx[i], (k + 1) % 3]]
                L = np.linalg.norm(q - p)
                if L < 2:
                    continue
                n = s.N[idx[i]]
                h = np.array([n[0], 0, n[2]])
                h /= max(np.linalg.norm(h), 1e-9)
                if abs(p[1] - q[1]) < 0.02 and p[1] < lo + 0.05:
                    self.eaves.append(dict(p=p, q=q, out=h))
                elif abs(p[1] - q[1]) > 0.5:
                    d = (q - p) / L
                    o = np.cross(d, n)
                    o[1] = 0
                    self.verges.append(dict(p=p, q=q, out=o / max(np.linalg.norm(o), 1e-9), n=n))
        # pieces of one line are joined
        self.eaves = self._join(self.eaves)
        self.verges = self._join(self.verges)

    @staticmethod
    def _join(es):
        out = []
        for e in es:
            for f in out:
                d = (f["q"] - f["p"]) / np.linalg.norm(f["q"] - f["p"])
                g = (e["q"] - e["p"]) / np.linalg.norm(e["q"] - e["p"])
                if abs(d @ g) > 0.999 and np.linalg.norm(np.cross(e["p"] - f["p"], d)) < 0.03 and f["out"] @ e["out"] > 0.99:
                    pts = [f["p"], f["q"], e["p"], e["q"]]
                    t = [x @ d for x in pts]
                    f["p"], f["q"] = pts[int(np.argmin(t))], pts[int(np.argmax(t))]
                    break
            else:
                out.append(dict(e))
        return out

    def gutters(self):
        walls = self.s.walls(slots=["brick_wall", "granite_rust", "granite_ashlar", "plinth_white"], min_len=3, min_h=2, min_area=10)
        for e in self.eaves:
            p, q, o = e["p"], e["q"], e["out"]
            L = np.linalg.norm(q - p)
            d = (q - p) / L
            # half-round trough
            th = np.linspace(np.pi, 2 * np.pi, 7)
            ring = [(0.085 * np.cos(t), 0.085 * np.sin(t)) for t in th]
            c = o * 0.075 + UP * 0.035
            for a, b, inside in ((0.085, 0.085, False),):
                path = np.array([p + c, q + c])
                side = np.cross(d, UP)
                sg = 1.0 if side @ o > 0 else -1.0
                prof = [(x * sg, y) for x, y in ring]
                prof = prof if sg > 0 else prof
                self.M.sweep(path, prof if sg > 0 else prof[::-1], "gutter", col=(0, 0, 0, 0.3))
                self.M.sweep(path, [(x * 0.93, y * 0.93) for x, y in (prof[::-1] if sg > 0 else prof)], "gutter", col=(0, 0, 0, 0.3))
                self.M.tube([path[0] + o * 0.085, path[1] + o * 0.085], 0.011, "gutter", 5)
            for i in range(int(L / 0.9) + 1):                            # brackets
                b = p + d * min(0.2 + i * 0.9, L - 0.1) + c
                self.M.bar(b - o * 0.09 - UP * 0.005, b - o * 0.09 - UP * 0.10, d, o, 0.03, 0.012, "gutter")
                for k in range(6):
                    t0, t1 = th[k], th[k + 1]
                    a_ = b + o * 0.09 * np.cos(t0) + UP * 0.09 * np.sin(t0)
                    b_ = b + o * 0.09 * np.cos(t1) + UP * 0.09 * np.sin(t1)
                    nn = (a_ + b_) / 2 - b
                    nn /= np.linalg.norm(nn)
                    self.M.bar(a_, b_, d, nn, 0.03, 0.010, "gutter")
            self.count("gutters")
            # downpipes
            best = [w for w in walls if w["n"] @ o > 0.99 and -0.1 < (p @ o) - w["o"] < 1.3 and min(p @ w["u"], q @ w["u"]) < w["u1"] and max(p @ w["u"], q @ w["u"]) > w["u0"]]
            if not best:
                continue
            w = max(best, key=lambda x: x["area"])
            g = self.gaps(w, w["y0"], p[1] - 0.9, 0.1)
            a0, a1 = max(w["u0"], min(p @ w["u"], q @ w["u"])), min(w["u1"], max(p @ w["u"], q @ w["u"]))
            k = max(2, int(round((a1 - a0) / 15.0)) + 1)
            for u in np.linspace(a0 + 0.95, a1 - 0.95, k):
                c_ = [(min(max(u, x0 + 0.12), x1 - 0.12), x0, x1) for x0, x1 in g if x1 - x0 > 0.3]
                if not c_:
                    continue
                best_u = min((x[0] for x in c_), key=lambda x: abs(x - u))
                if abs(best_u - u) < 4:
                    self.downpipe(w, best_u, p[1], (p @ o) + 0.075 - w["o"])

    def downpipe(self, w, u, y, gut):
        s = self.s
        pr = s.on(w, u, y - 0.5, 0.4)
        g, _ = s.ground(pr[0], pr[2], pr[1])
        if g is None:
            return
        y0, y1 = g + 0.18, y - 1.05
        c = (0, 0, 0, float(self.rng.random()))
        d = FLAT
        self.wbox(w, u - 0.05, u + 0.05, y0, y1, 0.004, d, "gutter", c, skip=("-z",))
        # shoe, collars
        for v in np.arange(y0 + 0.25, y1, 1.83):
            self.wbox(w, u - 0.062, u + 0.062, v, v + 0.075, 0, d + 0.006, "gutter", c, skip=("-z",))
            self.wbox(w, u - 0.105, u + 0.105, v + 0.022, v + 0.052, 0, 0.012, "gutter", c, skip=("-z",))
        # hopper head
        for a, b, hw0, hw1, d0, d1 in ((y1 - 0.02, y1 + 0.14, 0.06, 0.15, d, 0.17), (y1 + 0.14, y1 + 0.28, 0.15, 0.15, 0.17, 0.17), (y1 + 0.28, y1 + 0.32, 0.17, 0.17, 0.19, 0.19)):
            lo = [s.on(w, u + x * hw0, a, z) for x, z in ((-1, 0), (1, 0), (1, d0), (-1, d0))]
            hi = [s.on(w, u + x * hw1, b, z) for x, z in ((-1, 0), (1, 0), (1, d1), (-1, d1))]
            for k in (1, 2, 3):
                j = (k + 1) % 4
                self.M.quad(lo[j], lo[k], hi[k], hi[j], "gutter", c)
        t = [s.on(w, u + x * 0.17, y1 + 0.32, z) for x, z in ((-1, 0.19), (1, 0.19), (1, 0), (-1, 0))]
        self.M.quad(*t, "gutter", c)
        # neck from the gutter
        a, b = s.on(w, u, y1 + 0.30, 0.09), s.on(w, u, y - 0.03, gut)
        self.M.tube([b, b - UP * 0.14, a + UP * 0.18 + w["n"] * 0.02, a], 0.05, "gutter", 8, c)
        self.run_down(w, u - 0.4, u + 0.4, y1 + 0.1, min(3.0, y1 - g - 0.2), 0, 0.55, 0.2)
        self.count("downpipes")

    def verge(self):
        for e in self.verges:
            p, q, o, n = e["p"], e["q"], e["out"], e["n"]
            d = (q - p) / np.linalg.norm(q - p)
            # a stone coping laid on the gable's slope, in lengths
            L = np.linalg.norm(q - p)
            k = max(1, int(round(L / 1.1)))
            for i in range(k):
                a, b = p + d * (L * i / k + 0.004), p + d * (L * (i + 1) / k - 0.004)
                c = (a + b) / 2 - o * 0.16 + n * 0.05
                ax = d
                az = np.cross(ax, n)
                self.M.box(c, ax, n, az, (np.linalg.norm(b - a), 0.12, 0.46), "stone_trim", self.col(), (), 0.012)
            self.count("verges")

    def copings(self):
        W = self.s.walls(slots=["stone_wall"], min_len=6, min_h=2, min_area=12)
        for w in W:
            if not self.inner(w):
                continue
            um = (w["u0"] + w["u1"]) / 2
            h = max(self.above(w, u, w["y1"] - 0.2, 0.8) for u in np.linspace(w["u0"] + 1, w["u1"] - 1, 5))
            if h > 40 or h < 1.5:
                continue
            back = [x for x in W if x["n"] @ w["n"] < -0.99 and 0.2 < w["o"] + x["o"] < 1.6 and abs(x["y1"] - w["y1"]) < 0.3 and min(-x["u0"], w["u1"]) - max(-x["u1"], w["u0"]) > 2]
            th = min(x["o"] + w["o"] for x in back) if back else 0.5
            L = w["u1"] - w["u0"]
            n = max(1, int(round(L / 1.15)))
            hi = h > HIGH - 0.2
            ov = 0.07 if hi else FLAT
            for i in range(n):
                a, b = w["u0"] + L * i / n + 0.005, w["u0"] + L * (i + 1) / n - 0.005
                y = w["y1"] + self.rng.normal(0, 0.003)
                self.saddle(w, a, b, y, -th - ov, ov, 0.13, 0.06)
            self.run_down(w, w["u0"], w["u1"], w["y1"], min(1.9, h - 0.4), 0, 0.85, 0.5)
            # piers
            if L > 12:
                k = int(round(L / 7.5))
                for i in range(k + 1):
                    u = w["u0"] + 0.52 + (L - 1.04) * i / k                # (its corner inside the wall's end: what is solid ends a hand's breadth before what is drawn)
                    y0 = w["y1"] - h - 0.05
                    self.brickbox(w, u - 0.4, u + 0.4, max(y0, w["y0"]), w["y1"], FLAT, "stone_lime" if w["n"] @ coats.sun() < -0.2 and any(r["to"] == "stone_lime" for r in coats.RULES) else "stone_wall")
                    m = self.s.on(w, u, w["y1"] + 0.19, -th / 2)
                    self.M.box(m, w["u"], UP, w["n"], (0.94, 0.16, th + 0.22), "stone_trim", self.col(), (), 0.015)
                    t = [m + w["u"] * 0.47 * a + w["n"] * (th / 2 + 0.11) * b + UP * 0.08 for a, b in ((-1, 1), (1, 1), (1, -1), (-1, -1))]
                    ap = m + UP * 0.30
                    for j in range(4):
                        self.M.add([t[j], t[(j + 1) % 4], ap], self._n(t[j], t[(j + 1) % 4], ap), [(0, 0), (0.9, 0), (0.45, 0.6)], [(0, 1, 2)], "stone_trim", self.col())
            self.count("copings")

    @staticmethod
    def _n(a, b, c):
        n = np.cross(b - a, c - a)
        return n / np.linalg.norm(n)

    def saddle(self, w, u0, u1, y, d0, d1, h, rise):
        """Coping stone with a ridge."""
        s = self.s
        c = self.col()
        m = (d0 + d1) / 2
        P = lambda u: [s.on(w, u, y, d1), s.on(w, u, y + h, d1), s.on(w, u, y + h + rise, m), s.on(w, u, y + h, d0), s.on(w, u, y, d0)]
        a, b = P(u0), P(u1)
        for k in range(4):
            self.M.quad(a[k], b[k], b[k + 1], a[k + 1], "stone_trim", c)
        self.M.quad(a[4], b[4], b[0], a[0], "stone_trim", c)
        for e, f in ((a, False), (b, True)):
            t = [(0, 1, 2), (0, 2, 3), (0, 3, 4)]
            V = np.array(e)
            nn = -w["u"] if not f else w["u"]
            if np.cross(V[1] - V[0], V[2] - V[0]) @ nn < 0:
                t = [(i, k, j) for i, j, k in t]
            self.M.add(V, nn, V[:, [0, 1]], t, "stone_trim", c)

    # ---- letters
    def letters(self):
        z = np.load(os.path.join(WORK, "geo", "text.npz"))
        for w in self.s.walls(slots=["granite_rust"], min_len=20, min_h=5, min_area=100):
            ar = self.s.arcs(w)
            if not ar or not self.inner(w):
                continue
            top = max(a["c"][1] + a["r"] for a in ar) + 0.75
            um = (w["u0"] + w["u1"]) / 2
            ys = np.arange(top, w["y1"], 0.05)
            ok = [self.s.flat(w, np.linspace(um - 11, um + 11, 24), y, 0.5, 0.03).all() for y in ys]
            if not ok[0]:
                continue
            n = ok.index(False) if False in ok else len(ok)
            band = n * 0.05
            V, T = z["frieze_V"], z["frieze_T"]
            cap = min(0.78, band * 0.62, 0.62 * (w["u1"] - w["u0"]) / np.ptp(V[:, 0]))
            y = top + (band - cap) / 2
            P = np.array([self.s.on(w, um + v[0] * cap, y + v[1] * cap, v[2] * cap) for v in V])
            self.solid(P, T, "bronze")
            for x in np.linspace(um - np.ptp(V[:, 0]) * cap * 0.5, um + np.ptp(V[:, 0]) * cap * 0.5, 24):
                self.mark(w, x + self.rng.normal(0, 0.1), y + 0.05, 0.5, 0.9, (1024, 512), 0.35)
            self.count("bronze letters")
            # date stone over the middle arch
            mid = min(ar, key=lambda a: abs(a["c"][0] - um))
        # painted words: along the top of long brick walls, and on the gable that looks at the town
        for w in self.s.walls(slots=["brick_wall"], min_len=12, min_h=6, min_area=60):
            ar = self.s.arcs(w)
            if self.gable(w):
                if w["n"][0] > -0.9:
                    continue
                y0 = max((a["c"][1] + a["r"] for a in ar if a["r"] < 2.5), default=w["y0"]) + 0.55
                W, H = 11.0, 2.75
                self.paint(w, (w["u0"] + w["u1"]) / 2, y0, W, H, "x_paint_gable")
            elif w["n"][2] > 0.9 and w["u1"] - w["u0"] > 30:
                y0 = max((a["c"][1] + a["r"] for a in ar), default=w["y0"]) + 0.42
                top = self.band_top(w) - 0.1
                h = min(top - y0, 1.5)
                self.paint(w, (w["u0"] + w["u1"]) / 2, y0 + (top - y0 - h) / 2, h * 18.0, h, "x_paint_frieze")

    def paint(self, w, u, y, W, H, slot):
        f = self.wall_uv(w, u, y + H / 2)
        nx, ny = max(1, int(W / 2)), 1
        us = np.linspace(u - W / 2, u + W / 2, nx + 1)
        for i in range(nx):
            q = [(us[i], y), (us[i + 1], y), (us[i + 1], y + H), (us[i], y + H)]
            V = [self.s.on(w, a, b, 0.005) for a, b in q]
            uv = [((a - u + W / 2) / W, 1 - (b - y) / H) for a, b in q]
            self.K.add(V, w["n"], uv, [(0, 1, 2), (0, 2, 3)], slot, (1, 0, 0, 0))
            self.kuv2.append(np.array([f(a, b) for a, b in q]))
        self.count("painted words")

    def solid(self, P, T, slot, col=(0, 0, 0, 0.5), M=None):
        """Triangles with flat normals."""
        a, b, c = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]
        n = np.cross(b - a, c - a)
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        V = np.stack([a, b, c], 1).reshape(-1, 3)
        N = np.repeat(n, 3, 0)
        ax = np.argmax(np.abs(N), 1)
        uv = np.where(ax[:, None] == 1, V[:, [0, 2]], np.where(ax[:, None] == 0, V[:, [2, 1]], V[:, [0, 1]]))
        (M or self.M).add(V, N, uv, np.arange(len(V)).reshape(-1, 3), slot, col)

    # ---- floor
    def floor_spot(self, x, z, y, half, slots, tol=0.004, middle=True):
        """Four corners and the middle on one flat floor of these slots: returns its height or None."""
        c, s_ = half
        P = np.array(([[x, y, z]] if middle else []) + [[x + a * c, y, z + b * s_] for a in (-1, 1) for b in (-1, 1)] + [[x + c, y, z], [x - c, y, z], [x, y, z + s_], [x, y, z - s_]])
        t, i = self.s.R.cast(P, (0, -1, 0), 40)
        if (i < 0).any():
            return None
        h = y - t
        if np.ptp(h) > tol or (self.s.N[i, 1] < 0.9995).any() or not all(self.s.slots[self.s.slot[k]] in slots for k in i):
            return None
        return float(h.mean())

    def flat_quad(self, x, z, y, hx, hz, ang, slot, uv, d=0.004, light=True, col=(1, 0, 0, 0)):
        ca, sa = np.cos(ang), np.sin(ang)
        P = []
        for a, b in ((-1, 1), (1, 1), (1, -1), (-1, -1)):              # anticlockwise seen from above: +z is towards the viewer
            P.append([x + ca * a * hx - sa * b * hz, y + d, z + sa * a * hx + ca * b * hz])
        P = np.array(P)
        l = self.light_at(P, UP) if light else np.full((4, 2), -1.0)
        if l is None:
            return False
        u0, v0, u1, v1 = uv
        self.skin(P, UP, [(u0, v1), (u1, v1), (u1, v0), (u0, v0)], [(0, 1, 2), (0, 2, 3)], slot, l, col)
        return True

    def covers(self):
        info = json.load(open(os.path.join(WORK, "geo", "covers.json")))
        lo, hi = self.s.V.min(0), self.s.V.max(0)
        got = []
        rooms = [np.array(v["box"]) for v in self.meta.get("volumes", [])]
        rules = [({"brick_paving"}, "square", 9.0, 0.45), ({"conc_slab", "conc_worn"}, "round", 11.0, 0.40), ({"conc_smooth"}, "round", 16.0, 0.40), ({"tile_floor"}, "plate", 7.5, 0.45), ({"conc_worn", "conc_slab"}, "plate", 15.0, 0.45)]
        for slots, name, gap, half in rules:
            n = 0
            for _ in range(5000):
                x, z = self.rng.uniform(max(lo[0], -60), min(hi[0], 70)), self.rng.uniform(max(lo[2], -60), min(hi[2], 40))
                top = self.s.R.cast([[x, 12.4, z]], (0, -1, 0), 30)
                if top[1][0] < 0:
                    continue
                y = 12.4 - top[0][0] + 0.5
                if any(np.hypot(x - a, z - b) < gap for a, b in got):
                    continue
                h = self.floor_spot(x, z, y, (half * 1.6, half * 1.6), slots)
                if h is None:
                    continue
                q = info[name]
                ok = self.flat_quad(x, z, h, half, half, int(self.rng.integers(4)) * np.pi / 2 if name != "round" else self.rng.uniform(0, 6.28), "p_covers", q["uv"])
                if ok:
                    got.append((x, z))
                    n += 1
            self.count("covers " + name, n)

    def gratings(self):
        """An iron grating round every tree that stands in the open pavement."""
        info = json.load(open(os.path.join(WORK, "geo", "covers.json")))["grate"]
        half = info["size"][0]
        n = 0
        for t in json.load(open(os.path.join(WORK, "geo", "world.json")))["info"]["trees"]:
            x, _, z = t["pos"]
            h = self.floor_spot(x, z, t["pos"][1] + 2.0, (half, half), {"brick_paving", "brick_sett", "conc_slab", "conc_worn"}, tol=0.02, middle=False)
            if h is None:
                continue
            u0, v0, u1, v1 = info["uv"]
            for k in range(4):
                a = k * np.pi / 2
                ca, sa = np.cos(a), np.sin(a)
                P = []
                for i, j in ((0, 1), (1, 1), (1, 0), (0, 0)):
                    lx, lz = i * half, j * half
                    P.append([x + ca * lx - sa * lz, h + 0.004, z + sa * lx + ca * lz])
                P = np.array(P)
                l = self.light_at(P, UP)
                if l is None:
                    l = np.full((4, 2), -1.0)
                self.skin(P, UP, [(u0, v1), (u1, v1), (u1, v0), (u0, v0)], [(0, 1, 2), (0, 2, 3)], "p_covers", l, (1, 0, 0, 0))
            n += 1
        self.count("tree gratings", n)

    def cracks(self):
        """Cracks, tar and oil on plain concrete: multiplied, so any light will do."""
        cells = [("crack", (0.005, 0.0, 0.075, 0.5), 1.6, 0.22, 60), ("crack", (0.285, 0.01, 0.335, 0.32), 1.0, 0.16, 50), ("crack", (0.35, 0.10, 0.45, 0.31), 0.7, 0.33, 40),
                 ("crack", (0.12, 0.40, 0.17, 0.49), 0.4, 0.2, 30), ("tar", (0.0, 0.5, 0.08, 1.0), 1.9, 0.13, 22), ("tar", (0.285, 0.58, 0.33, 0.83), 1.2, 0.09, 16), ("oil", (0.5, 0.5, 1.0, 1.0), 0.6, 0.6, 40)]
        where = {"crack": {"conc_slab", "conc_worn", "conc_smooth"}, "tar": {"conc_worn", "conc_slab"}, "oil": {"conc_worn", "conc_slab", "tile_floor", "brick_paving", "brick_sett"}}
        for kind, uv, hl, hw, n in cells:
            k = 0
            for _ in range(n * 40):
                if k >= n:
                    break
                x, z = self.rng.uniform(-51, 67), self.rng.uniform(-57, 37)
                top = self.s.R.cast([[x, 12.4, z]], (0, -1, 0), 30)
                if top[1][0] < 0:
                    continue
                y = 12.4 - top[0][0] + 0.3
                sc = self.rng.uniform(0.8, 1.5) if kind != "oil" else self.rng.uniform(0.4, 1.4)
                a = self.rng.uniform(0, 6.28) if kind != "tar" else int(self.rng.integers(2)) * np.pi / 2 + self.rng.normal(0, 0.02)
                ux, uz = np.sin(a) * hl * sc, np.cos(a) * hl * sc
                P = [[x + ux * t, y, z + uz * t] for t in (-1, -0.5, 0, 0.5, 1)]
                t, i = self.s.R.cast(P, (0, -1, 0), 3)
                if (i < 0).any() or np.ptp(t) > 0.006 or (self.s.N[i, 1] < 0.9995).any() or not all(self.s.slots[self.s.slot[j]] in where[kind] for j in i):
                    continue
                amt = {"crack": 0.8, "tar": 1.0, "oil": 0.55}[kind] * self.rng.uniform(0.6, 1.0)
                self.flat_quad(x, z, y - t[2], hw * sc, hl * sc, -a if False else a * -1.0, "x_crack", uv, 0.003, False, (amt, 0, 0, 0))
                k += 1
            self.count("floor " + kind, k)

    # ---- roof steel
    def member(self, p, q, size, slot="steel_dark", double=True):
        """Two angles back to back, one above the other on the line p-q."""
        p, q = np.asarray(p, float), np.asarray(q, float)
        d = (q - p) / np.linalg.norm(q - p)
        a = np.cross(d, UP)
        a = a / np.linalg.norm(a) if np.linalg.norm(a) > 1e-3 else np.array([1.0, 0, 0])
        b = np.cross(a, d)
        t = 0.012
        c = self.col()
        for sg in ((1, -1) if double else (1,)):
            o = a * sg * 0.008
            self.M.bar(p + o + a * sg * t / 2, q + o + a * sg * t / 2, a * sg, b * sg, t, size, slot, c)             # the upright legs
            f = b * (-size / 2 + t / 2) + a * sg * (0.008 + size * 0.375)
            self.M.bar(p + f, q + f, a * sg, b * sg, size * 0.75, t, slot, c)                                          # the flat legs

    def rivet(self, p, n, r=0.016, slot="steel_dark", col=(0, 0, 0, 0.4)):
        self.M.lathe(p, n, [(r, 0.0), (r * 0.8, r * 0.55), (0.0, r * 0.85)], slot, 6, col, smooth=60)

    def trusses(self):
        bars = self.s.info["info"].get("bars", [])
        z = [b for b in bars if b["size"][0] < 0.3 and b["size"][1] < 0.3]
        big = [b for b in bars if b not in z]
        ends = {}
        for b in z:
            p, q = np.array(b["p"]), np.array(b["q"])
            s = {True: 0.13, False: 0.085}[max(b["size"]) > 0.145]
            self.member(p, q, s)
            for e in (p, q):
                ends.setdefault(tuple(np.round(e / 0.6).astype(int)), []).append(e)
        # members in one plane with a tie and rafters: add the diagonals a real truss has, and plates at the joints
        planes = {}
        for b in z:
            p, q = np.array(b["p"]), np.array(b["q"])
            ax = int(np.argmin(np.abs(q - p)[[0, 2]]))
            planes.setdefault((ax, round(float(((p + q) / 2)[[0, 2][ax]]), 1)), []).append((p, q))
        for (ax, c), ms in planes.items():
            ties = [m for m in ms if abs(m[0][1] - m[1][1]) < 0.05 and np.linalg.norm(m[1] - m[0]) > 8]
            posts = [m for m in ms if np.linalg.norm((m[1] - m[0])[[0, 2]]) < 0.1]
            used = {id(m) for m in ties + posts}
            raf = [m for m in ms if id(m) not in used]
            if not ties or len(raf) < 2:
                continue
            k = 2 if ax == 0 else 0                                     # the horizontal axis in the truss's plane
            ty = ties[0][0][1]
            xs = sorted(set(round(float(m[0][k]), 2) for m in posts))
            ra = sorted(raf, key=lambda m: min(m[0][k], m[1][k]))

            def top(x):
                for m in ra:
                    a, b = sorted(m, key=lambda v: v[k])
                    if a[k] - 0.05 <= x <= b[k] + 0.05:
                        return a[1] + (b[1] - a[1]) * (x - a[k]) / (b[k] - a[k])
                return ty
            lo, hi = min(min(m[0][k], m[1][k]) for m in raf), max(max(m[0][k], m[1][k]) for m in raf)
            stops = [lo] + xs + [hi]
            # more posts where the bays are long
            extra = []
            for a, b in zip(stops[:-1], stops[1:]):
                if b - a > 4.0:
                    extra.append((a + b) / 2)
            P = lambda x, y: np.array([c, y, x]) if ax == 0 else np.array([x, y, c])
            for x in extra:
                self.member(P(x, ty), P(x, top(x)), 0.085)
            al = sorted(stops + extra)
            mid = (lo + hi) / 2
            for a, b in zip(al[:-1], al[1:]):                            # diagonals fall towards the middle
                i, o = (b, a) if (a + b) / 2 < mid else (a, b)
                if abs(top(o) - ty) > 0.4:
                    self.member(P(o, top(o)), P(i, ty), 0.085)
            n = np.array([1.0, 0, 0]) if ax == 0 else np.array([0, 0, 1.0])
            for x in al:
                for y, hh in ((ty, 1), (top(x), -1)):
                    g = P(x, y)
                    u = np.array([0, 0, 1.0]) if ax == 0 else np.array([1.0, 0, 0])
                    # a plate cut to a trapezium, longer along the chord
                    sh = [(-0.24, -0.06), (0.24, -0.06), (0.24, 0.05), (0.12, 0.22), (-0.12, 0.22), (-0.24, 0.05)]
                    cc = self.col()
                    for sg in (1, -1):
                        V = [g + u * a + UP * b * hh + n * sg * 0.009 for a, b in sh]
                        T = [(0, i, i + 1) for i in range(1, 5)]
                        if np.cross(V[1] - V[0], V[2] - V[0]) @ (n * sg) < 0:
                            T = [(a, d, b) for a, b, d in T]
                        self.M.add(V, n * sg, np.array(sh), T, "steel_dark", cc)
                        for rx, ry in ((-0.18, 0.0), (-0.06, 0.0), (0.06, 0.0), (0.18, 0.0), (-0.07, 0.12), (0.07, 0.12)):
                            self.rivet(g + UP * ry * hh + u * rx + n * sg * 0.009, n * sg)
            self.count("trusses")
            self.ties = getattr(self, "ties", []) + [dict(axis=ax, at=c, lo=float(lo), hi=float(hi), y=float(ty))]
        for b in big:
            self.girder(np.array(b["p"]), np.array(b["q"]), b["size"])

    def girder(self, p, q, size):
        """Crane runway: an I beam with stiffeners, a rail on it, and brackets to the wall behind."""
        d = (q - p) / np.linalg.norm(q - p)
        a = np.cross(d, UP)
        a /= np.linalg.norm(a)
        w, h = size
        L = np.linalg.norm(q - p)
        self.M.bar(p, q, a, UP, 0.02, h, "steel_dark")
        for sg in (1, -1):
            self.M.bar(p + UP * sg * (h / 2 - 0.0125), q + UP * sg * (h / 2 - 0.0125), a, UP, w, 0.025, "steel_dark")
        self.M.bar(p + UP * (h / 2 + 0.03), q + UP * (h / 2 + 0.03), a, UP, 0.07, 0.06, "rail_top")
        for i in range(int(L / 1.1) + 1):
            m = p + d * min(0.2 + i * 1.1, L - 0.1)
            for sg in (1, -1):
                self.M.bar(m - UP * (h / 2 - 0.03) + a * sg * w * 0.26, m + UP * (h / 2 - 0.03) + a * sg * w * 0.26, d, a, 0.016, w * 0.46, "steel_dark")
        self.count("girders")

    def purlins(self):
        s = self.s
        if "timber" not in s.slots:
            return
        idx = np.flatnonzero((s.slot == s.slots.index("timber")) & (s.N[:, 1] < -0.5) & (s.N[:, 1] > -0.995) & (s.A > 5))
        seen = {}
        for i in idx:
            k = (tuple(np.round(s.N[i], 2)), round(float(s.N[i] @ s.C[i]), 1))
            seen.setdefault(k, []).append(i)
        for (n, o), t in seen.items():
            n = s.N[t[0]]
            P = s.V[s.T[t]].reshape(-1, 3)
            run = np.cross(n, UP)
            run /= np.linalg.norm(run)
            sl = np.cross(run, n)
            if sl[1] < 0:
                sl = -sl
            b = P @ sl
            r = P @ run
            base = n * float((P @ n).mean())
            k = int(np.ptp(b) / 1.55)
            for j in range(k + 1):
                y = b.min() + 0.35 + (np.ptp(b) - 0.7) * j / max(k, 1)
                p0 = base + sl * y + run * (r.min() + 0.3) + n * 0.085
                p1 = base + sl * y + run * (r.max() - 0.3) + n * 0.085
                self.M.bar(p0, p1, sl, n, 0.10, 0.17, "timber_dark", self.col())
            # boards' battens, finer, the other way
            m = int(np.ptp(r) / 1.475)
            for j in range(m + 1):
                x = r.min() + 0.4 + (np.ptp(r) - 0.8) * j / max(m, 1)
                p0 = base + run * x + sl * (b.min() + 0.2) + n * 0.03
                p1 = base + run * x + sl * (b.max() - 0.2) + n * 0.03
                self.M.bar(p0, p1, run, n, 0.06, 0.06, "timber_dark", self.col())
            self.count("purlins", k + 1)

    def build(self):
        self.find_eaves()
        self.arches()
        self.sills()
        self.pilasters()
        self.bands()
        self.gutters()
        self.verge()
        self.copings()
        self.letters()
        self.trusses()
        self.purlins()
        self.covers()
        self.gratings()
        self.cracks()
        import hallfit
        hallfit.fit(self)
        import lamps
        lamps.fit(self)
        import gatework
        gatework.fit(self)
        import plates
        plates.fit(self)
        import traces
        traces.fit(self)
        traces.forks(self)
        traces.tracks(self)
        g = os.path.join(WORK, "geo")
        self.M.save(os.path.join(g, "extra_dress.npz"))
        self.K.save(os.path.join(g, "skin_dress.npz"), UV2=np.vstack(self.kuv2) if self.kuv2 else np.zeros((0, 2)))
        json.dump(dict(notes=self.notes, ties=getattr(self, "ties", []), lamps=getattr(self, "lamps", []), fixed=self.fixed, ghosts=self.ghosts), open(os.path.join(g, "dress.json"), "w"))
        a = self.M.arrays()
        print(len(a["T"]), "solid triangles,", len(self.K.arrays()["T"]), "thin;", self.notes)


if __name__ == "__main__":
    Dress().build()
