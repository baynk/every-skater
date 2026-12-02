"""Leaves where the wind has left them: low banks of them at the feet of walls, most of all in corners and on the side the wind comes from. Nothing is placed by hand:
walls, floors and corners are found on the drawn world, what is ridden (traffic.json) and what is under a roof stays free.

Writes work/art/geo/skin_drifts.npz (slot x_litter: game/art/shaders/litter.gdshader). COL: r how thick there (1 at the wall, 0 at the edge and the ends), g 1 on the row
at the wall, b which leaves, a light of the corner it lies in. UV metres, plan.
  .venv/bin/python -W ignore tools/art/drifts.py
"""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import anchors
from anchors import UP
from leaves import vnoise
from world import WORK

GROUND = ["conc_smooth", "conc_worn", "conc_slab", "conc_board", "conc_pale", "brick_paving", "brick_sett", "granite", "granite_nosing", "gravel", "grass"]
WIND = np.array([0.857, 0, -0.514])                # the way it blows (leaf_wind.gdshader)
STEP = 0.12
ROWS = [0.0, 0.12, 0.28, 0.48, 0.72, 1.0]
MOST = 0.11                                        # metres high at the wall


class Drifts:
    def __init__(self, P, traffic, seed=7):
        self.P, self.traffic, self.rng = P, traffic, np.random.default_rng(seed)
        self.rooms = [np.array(q["box"], float) for q in P.meta.get("volumes", [])]
        self.trees = np.array([t["p"] for t in json.load(open(os.path.join(WORK, "geo", "trees.json"))) if t.get("kind", "lime") == "lime" and t.get("near")]).reshape(-1, 3)
        self.out = []

    def feet(self, w):
        """Along a wall: u, foot points on the ground, and how much the wind brings there (0: nothing may lie there)."""
        P, s = self.P, self.P.s
        u = np.arange(w["u0"] + 0.03, w["u1"] - 0.02, STEP)
        if len(u) < 4:
            return None
        n, ax = w["n"], w["u"]
        top = s.on(w, 0.0, w["y1"] - 0.05, 0.10)[None] + ax[None] * u[:, None]
        down = np.tile([0, -1.0, 0], (len(u), 1))
        t, i = P.R.cast(top, down, w["y1"] - w["y0"] + 1.0)
        ok = i >= 0
        y = top[:, 1] - t
        y[~ok] = 0
        i = np.maximum(i, 0)
        ok &= P.FN[i, 1] > 0.995
        ok &= np.isin(P.slot[i], [P.slots.index(q) for q in GROUND if q in P.slots])
        ok &= w["y1"] - y > 0.22
        foot = s.on(w, 0.0, 0.0, 0.0)[None] + ax[None] * u[:, None]
        foot[:, 1] = y
        # the wall is there, down to the ground
        O = foot + n * 0.12 + UP * 0.06
        t, j = P.R.cast(O, np.tile(-n, (len(u), 1)), 0.4)
        ok &= np.abs(t - 0.12) < 0.02
        # the same level a good way out: a ledge is no place for leaves, nor the top of a stair
        for d in (0.35, 0.8, 1.3):
            t, j = P.R.cast(foot + n * d + UP * 0.30, down, 0.6)
            ok &= np.abs(t - 0.30) < 0.02
        # open sky
        for d in (0.3, 0.9):
            t, j = P.R.cast(foot + n * d + UP * 0.25, np.tile(UP, (len(u), 1)), 5.0)
            ok &= j < 0
        for lo, hi in self.rooms:
            ok &= ~((foot + n * 0.2 > lo - 0.2) & (foot + n * 0.2 < hi + 0.2)).all(1)
        q = foot + n * 0.35
        ok &= self.traffic(q[:, 0], q[:, 2]) < 0.22
        q = foot + n * 0.7
        ok &= self.traffic(q[:, 0], q[:, 2]) < 0.30
        # corners
        c = np.zeros(len(u))
        for sg in (1, -1):
            t, j = P.R.cast(foot + n * 0.22 + UP * 0.10, np.tile(ax * sg, (len(u), 1)), 1.6)
            near = (j >= 0) & (np.abs(P.FN[np.maximum(j, 0), 1]) < 0.3)
            c = np.maximum(c, np.where(near, 1 - np.clip(t / 1.6, 0, 1), 0))
        plan = foot[:, [0, 2]]
        d = 0.62 * vnoise(plan, 0.11, 21) + 0.30 * vnoise(plan, 0.43, 22) + 0.85 * c
        d += 0.22 * max(0.0, float(-n @ WIND)) - 0.06
        if len(self.trees):
            r = np.hypot(foot[:, None, 0] - self.trees[None, :, 0], foot[:, None, 2] - self.trees[None, :, 2]).min(1)
            d += 0.30 * np.exp(-(r / 8.0) ** 2)
        return u, foot, np.where(ok, d, 0.0), c

    def wall(self, w):
        q = self.feet(w)
        if q is None:
            return
        u, foot, d, c = q
        thick = np.clip((d - 0.42) / 0.45, 0, 1)
        # runs, with their ends tapered
        on = thick > 0
        k = 0
        while k < len(u):
            if not on[k]:
                k += 1
                continue
            e = k
            while e + 1 < len(u) and on[e + 1] and abs(foot[e + 1, 1] - foot[e, 1]) < 0.02:
                e += 1
            if e - k >= 4:
                self.bank(w, u[k:e + 1], foot[k:e + 1], thick[k:e + 1], d[k:e + 1], c[k:e + 1])
            k = e + 1

    def bank(self, w, u, foot, th, d, corner):
        P, n, ax = self.P, w["n"], w["u"]
        m = len(u)
        x = np.arange(m) * STEP
        # an end in a corner is not an end
        taper = np.minimum(np.clip(x / 0.5, 0, 1) if corner[0] < 0.85 else 1.0, np.clip((x[-1] - x) / 0.5, 0, 1) if corner[-1] < 0.85 else 1.0) * np.ones(m)
        a = np.sqrt(th) * taper
        plan = foot[:, [0, 2]]
        W = a * (0.22 + 0.62 * vnoise(plan, 0.9, 23) + 0.25 * th)
        H = np.minimum(W * (0.10 + 0.10 * vnoise(plan, 1.3, 24)), MOST) * np.clip(a * 1.6, 0, 1)
        # not into what is ridden
        for frac in (1.0, 0.7):
            q = foot + n * (W * frac)[:, None]
            W = np.where(self.traffic(q[:, 0], q[:, 2]) > 0.28, W * 0.6, W)
        W = np.maximum(W, 0.02)
        V, C = [], []
        rnd = vnoise(plan + 31.7, 2.6, 25)
        for j, r in enumerate(ROWS):
            h = H * (1 - r) ** 1.4 * (0.75 + 0.5 * vnoise(plan + j * 5.3, 3.1, 26 + j))
            p = foot + n * (W * r + (0.004 if j else -0.012))[:, None] + UP * h[:, None]
            p[:, 1] += 0.004 if j < len(ROWS) - 1 else 0.0015
            V.append(p)
            edge = (1 - r) * np.clip(a * 1.5, 0, 1)
            C.append(np.column_stack([np.clip(edge + 0.10 * (rnd - 0.5), 0, 1), np.full(m, 1.0 if j == 0 else 0.0), np.clip(vnoise(plan, 0.23, 29), 0, 1), 0.62 + 0.38 * min(r * 1.6, 1.0) - 0.15 * corner]))
        V = np.array(V).reshape(-1, 3)
        C = np.clip(np.array(C).reshape(-1, 4), 0, 1)
        R = len(ROWS)
        T = []
        for j in range(R - 1):
            for i in range(m - 1):
                a0, a1, b0, b1 = j * m + i, j * m + i + 1, (j + 1) * m + i, (j + 1) * m + i + 1
                T += [(a0, b0, b1), (a0, b1, a1)]
        T = np.array(T)
        fn = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
        if fn[:, 1].sum() < 0:
            T = T[:, ::-1]
            fn = -fn
        N = np.zeros_like(V)
        for j in range(3):
            np.add.at(N, T[:, j], fn)
        N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)
        self.out.append((V, N, C, T))

    def build(self):
        for w in self.P.s.walls(min_len=0.8, min_h=0.25, min_area=0.3):
            if w["slot"] in ("pane", "glass", "leaves", "land"):
                continue
            self.wall(w)
        return self

    def arrays(self):
        n, V, N, C, T = 0, [], [], [], []
        for v, nn, c, t in self.out:
            V.append(v); N.append(nn); C.append(c); T.append(t + n)
            n += len(v)
        V, N, C, T = np.vstack(V), np.vstack(N), np.vstack(C), np.vstack(T)
        return dict(V=V, N=N, UV=V[:, [0, 2]], UV2=np.full((len(V), 2), -1.0), COL=C, T=T, slot=np.zeros(len(T), int), slots=np.array(["x_litter"]))


def main():
    from paintwork import traffic_map
    P = anchors.Place()
    d = Drifts(P, traffic_map()).build()
    a = d.arrays()
    np.savez(os.path.join(WORK, "geo", "skin_drifts.npz"), **a)
    V, T = a["V"], a["T"]
    print(len(d.out), "drifts,", len(T), "triangles, %.0f m2" % (np.linalg.norm(np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]), axis=1).sum() / 2))


if __name__ == "__main__":
    main()
