"""What the level looks like to the art: its flat walls, eaves, floors and openings, found from the geometry (no coordinates are written down)."""
import json
import os

import numpy as np

from rays import Rays
from world import WORK


class Survey:
    def __init__(self):
        g = np.load(os.path.join(WORK, "geo", "world.npz"))
        self.info = json.load(open(os.path.join(WORK, "geo", "world.json")))
        self.V, self.T, self.slot, self.zone = g["V"].astype(float), g["T"], g["slot"], g["zone"]
        self.slots, self.zones = self.info["slots"], self.info["zones"]
        p = self.V[self.T]
        n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
        self.A = np.linalg.norm(n, axis=1) / 2
        self.N = n / np.maximum(2 * self.A, 1e-12)[:, None]
        self.C = p.mean(1)
        self.R = Rays(self.V, self.T)

    def walls(self, slots=None, zones=None, min_len=3.0, min_h=1.5, min_area=4.0):
        """Flat vertical faces: dicts with n (outward), o (offset along n), u axis, u0 u1 y0 y1, area, slot, zone, tris."""
        k = (np.abs(self.N[:, 1]) < 0.05) & (self.A > 1e-5)
        if slots:
            k &= np.isin(self.slot, [self.slots.index(s) for s in slots if s in self.slots])
        if zones:
            k &= np.isin(self.zone, [self.zones.index(z) for z in zones if z in self.zones])
        idx = np.flatnonzero(k)
        n = self.N[idx]
        ang = np.round(np.degrees(np.arctan2(n[:, 2], n[:, 0])) / 2.0).astype(int) % 180
        off = np.round((self.C[idx] * n).sum(1) / 0.04).astype(int)
        key = np.stack([self.slot[idx], self.zone[idx], ang, off], 1)
        u, inv = np.unique(key, axis=0, return_inverse=True)
        inv = inv.reshape(-1)
        out = []
        for j in range(len(u)):
            t = idx[inv == j]
            a = self.A[t].sum()
            if a < min_area:
                continue
            nn = (self.N[t] * self.A[t][:, None]).sum(0)
            nn[1] = 0
            nn /= np.linalg.norm(nn)
            ax = np.array([nn[2], 0, -nn[0]])                      # to the right for someone looking at the wall: up x n
            p = self.V[self.T[t]].reshape(-1, 3)
            uu = p @ ax
            w = dict(n=nn, u=ax, o=float((p @ nn).mean()), u0=float(uu.min()), u1=float(uu.max()), y0=float(p[:, 1].min()), y1=float(p[:, 1].max()), area=float(a),
                     slot=self.slots[u[j][0]], zone=self.zones[u[j][1]], tris=t)
            if w["u1"] - w["u0"] >= min_len and w["y1"] - w["y0"] >= min_h:
                out.append(w)
        return sorted(out, key=lambda w: -w["area"])

    def on(self, w, u, y, d=0.0):
        """Point on (or d in front of) a wall at u along it and height y."""
        return w["u"] * u + w["n"] * (w["o"] + d) + np.array([0, y, 0.0])

    def flat(self, w, u, y, d=0.6, tol=0.02):
        """Is the wall really there, unbroken, at these points: rays from d in front hit at d."""
        u, y = np.broadcast_arrays(np.asarray(u, float), np.asarray(y, float))
        P = w["u"][None] * u.reshape(-1, 1) + w["n"][None] * (w["o"] + d) + np.array([0, 1.0, 0])[None] * y.reshape(-1, 1)
        t, i = self.R.cast(P, -w["n"], d + 0.5)
        return (np.abs(t - d) < tol).reshape(u.shape)

    def loops(self, w):
        """Outline of a wall and of the openings in it, in (u, y): closed chains of points; the wall is on the left."""
        t = self.T[w["tris"]]
        p = self.V[t].reshape(-1, 3)
        q = np.column_stack([p @ w["u"], p[:, 1]])
        key = np.round(q * 250).astype(np.int64)
        _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
        inv = inv.reshape(-1, 3)
        pts = q[first]
        # counter-clockwise for someone looking at the wall
        a, b, c = pts[inv[:, 0]], pts[inv[:, 1]], pts[inv[:, 2]]
        area = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (c[:, 0] - a[:, 0])
        inv = np.where(area[:, None] < 0, inv[:, ::-1], inv)
        inv = inv[np.abs(area) > 1e-9]
        e = {}
        for tri in inv:
            for k in range(3):
                x, y = int(tri[k]), int(tri[(k + 1) % 3])
                if (y, x) in e:
                    e[(y, x)] -= 1
                    if e[(y, x)] == 0:
                        del e[(y, x)]
                else:
                    e[(x, y)] = e.get((x, y), 0) + 1
        nxt = {}
        for (x, y), n in e.items():
            for _ in range(n):
                nxt.setdefault(x, []).append(y)
        out = []
        while nxt:
            s0 = next(iter(nxt))
            loop = [s0]
            cur = s0
            while cur in nxt:
                cand = nxt[cur]
                if len(cand) > 1 and len(loop) > 1:                 # where chains touch, take the tightest turn
                    d0 = pts[cur] - pts[loop[-2]]
                    ang = [np.arctan2(d0[0] * (pts[k] - pts[cur])[1] - d0[1] * (pts[k] - pts[cur])[0], d0 @ (pts[k] - pts[cur])) for k in cand]
                    k = cand[int(np.argmin(ang))]
                else:
                    k = cand[0]
                cand.remove(k)
                if not cand:
                    del nxt[cur]
                cur = k
                if cur == s0:
                    break
                loop.append(cur)
            if len(loop) >= 3:
                out.append(pts[loop])
        return out

    def arcs(self, w, min_turn=50.0):
        """Round heads of the openings in a wall: dicts with c (u, y) centre, r, a0 a1 angles in radians from the left spring (pi side) to the right, spring points."""
        out = []
        for L in self.loops(w):
            n = len(L)
            if n < 8:
                continue
            d = np.roll(L, -1, 0) - L
            ln = np.linalg.norm(d, axis=1)
            th = np.arctan2(d[:, 1], d[:, 0])
            turn = np.array([(th[i] - th[i - 1] + np.pi) % (2 * np.pi) - np.pi for i in range(n)])      # at point i
            # an opening's head turns clockwise (the wall is on the left of the chain)
            ok = (turn < -np.radians(1.0)) & (turn > -np.radians(25))
            if not ok.any():
                continue
            st = 0
            if ok.all():
                runs = [list(range(n))]
            else:
                st = int(np.flatnonzero(~ok)[0])
                runs, cur = [], []
                for k in range(n):
                    i = (st + k) % n
                    if ok[i]:
                        cur.append(i)
                    elif cur:
                        runs.append(cur)
                        cur = []
                if cur:
                    runs.append(cur)
            for r in runs:
                if len(r) < 5 or np.degrees(-turn[r].sum()) < min_turn:
                    continue
                P = L[r]
                A = np.column_stack([2 * P, np.ones(len(P))])
                s_, *_ = np.linalg.lstsq(A, (P ** 2).sum(1), rcond=None)
                c = s_[:2]
                rad = float(np.sqrt(max(s_[2] + c @ c, 1e-9)))
                err = np.abs(np.linalg.norm(P - c, axis=1) - rad).max()
                if err > 0.06 or rad > 8 or P[:, 1].mean() < c[1]:
                    continue
                # the chain's neighbours continue the arc to the springing
                lo = L[(r[0] - 1) % n], L[(r[-1] + 1) % n]
                ends = [P[0], P[-1]]
                for k, q in enumerate(lo):
                    if abs(np.linalg.norm(q - c) - rad) < 0.03:
                        ends[k] = q
                a = sorted(float((np.arctan2(q[1] - c[1], q[0] - c[0]) + np.pi / 2) % (2 * np.pi) - np.pi / 2) for q in ends)
                out.append(dict(c=c, r=rad, a0=a[0], a1=a[1]))
        return out

    def ground(self, x, z, y):
        t, i = self.R.cast([[x, y, z]], (0, -1, 0), 60)
        return (y - t[0], int(i[0])) if i[0] >= 0 else (None, -1)


if __name__ == "__main__":
    s = Survey()
    print(s.zones)
    for w in s.walls(min_len=4, min_h=2.0, min_area=8)[:70]:
        ar = s.arcs(w)
        print("%-10s %-14s n(%.2f %.2f) o %.2f u %.1f..%.1f y %.2f..%.2f area %.0f" % (w["zone"], w["slot"], w["n"][0], w["n"][2], w["o"], w["u0"], w["u1"], w["y0"], w["y1"], w["area"]),
              " ".join("(%.1f,%.1f r%.2f %d..%d)" % (a["c"][0], a["c"][1], a["r"], np.degrees(a["a0"]), np.degrees(a["a1"])) for a in ar))
