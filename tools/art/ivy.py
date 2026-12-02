"""Ivy and Virginia creeper on walls: leaf by leaf, hung like shingles, with the stems that carry them.

Where: rules on walls (slot, height, ends of buildings, tops of boundary walls). Writes work/art/geo/skin_ivynear.npz and
skin_ivyfar.npz (fewer, larger leaves for the distance)."""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from meshkit import Mesh
from scipy import ndimage as ndi
from survey import Survey
from world import LEVEL, WORK

UP = np.array([0, 1.0, 0])


def vn(p, f, seed):
    g = np.random.default_rng(seed).random((64, 64)).astype(np.float32)
    g = ndi.gaussian_filter(g, 0.6, mode="wrap")
    g = (g - g.min()) / np.ptp(g)
    return ndi.map_coordinates(g, (p * f).T % 64, order=1, mode="wrap")


def fbm(p, f, seed):
    return 0.55 * vn(p, f, seed) + 0.28 * vn(p, f * 2.3, seed + 1) + 0.17 * vn(p, f * 5.1, seed + 2)


class Ivy:
    def __init__(self):
        self.s = Survey()
        self.rng = np.random.default_rng(41)
        self.leaves = []                                          # P, down, normal, size, cell, tone
        self.M = Mesh()
        v = self.s.V[self.s.T[self.s.zone != self.s.zones.index("bounds")]].reshape(-1, 3) if "bounds" in self.s.zones else self.s.V
        self.mid = (v.min(0) + v.max(0)) / 2

    def inner(self, w):
        return float(w["n"] @ (self.mid - self.s.on(w, (w["u0"] + w["u1"]) / 2, 0))) > 0

    def above(self, w, u, y, d=0.5):
        p = self.s.on(w, u, y, d)
        g, _ = self.s.ground(p[0], p[2], p[1])
        return 99.0 if g is None else y - g

    def grow(self, w, kind, uc, width, height, y0, top, rng):
        """Strands of a climber as lists of points (u, y): they climb, wander and fork, or hang from the top of the wall."""
        out, todo = [], []
        step = 0.09
        if kind == "climb":
            for _ in range(int(3 + width * 1.1)):
                u = uc + rng.normal(0, width * 0.17)
                todo.append((u, y0 + 0.02, rng.normal(0, 0.45) + 0.35 * (u - uc) / max(width, 0.5), height * rng.choice([1.05, 0.8, 0.55, 0.35], p=[0.3, 0.3, 0.2, 0.2]) * rng.uniform(0.85, 1.1), 1.0))
        else:
            knots = uc + (rng.random(max(2, int(width * 0.55))) - 0.5) * width          # where it comes over in quantity
            for _ in range(int(width * 5.5)):
                if rng.random() < 0.6:
                    u = rng.choice(knots) + rng.normal(0, 0.45)
                    L = height * min(rng.exponential(0.38), 1.15)
                else:
                    u = uc + (rng.random() - 0.5) * width
                    L = height * min(rng.exponential(0.14), 0.6) + 0.12
                a = abs(u - uc) / (width / 2)
                todo.append((u, top + 0.05, np.pi + rng.normal(0, 0.18), L * (1 - 0.5 * min(a, 1.2) ** 3), 1.0))
        total = 0
        while todo and total < 9000:
            u, y, ang, left, thick = todo.pop(0)
            full = left
            q = [(u, y)]
            home = 0.0 if kind == "climb" else np.pi
            lean = ang - home
            while left > 0:
                lean = lean * (0.95 if kind == "climb" else 0.88) + rng.normal(0, 0.16 if kind == "climb" else 0.10)
                u += np.sin(home + lean) * step
                y += np.cos(home + lean) * step
                if not (y0 - 0.02 < y < top + 0.10 and w["u0"] + 0.05 < u < w["u1"] - 0.05):
                    break
                q.append((u, y))
                left -= step
                fork = 0.075 * (0.4 + 0.6 * left / full) if kind == "climb" else 0.03
                if rng.random() < fork and left > 0.35:
                    todo.append((u, y, home + lean + rng.choice([-1, 1]) * rng.uniform(0.5, 1.25), left * rng.uniform(0.3, 0.85), thick * 0.7))
            if len(q) > 2:
                out.append((np.array(q), thick))
                total += len(q)
        return out

    def patch(self, w, uc, width, kind, height, species, dense=1.0):
        """kind: climb (from the ground) or hang (from the top)."""
        s, rng = self.s, self.rng
        h = self.above(w, np.clip(uc, w["u0"] + 0.4, w["u1"] - 0.4), w["y1"] - 0.15, 0.8)
        if h > 30:
            return
        y0 = max(w["y0"], w["y1"] - 0.15 - h)
        top = w["y1"]
        strands = []
        for q, thick in self.grow(w, kind, uc, width, height, y0, top, rng):
            f = s.flat(w, q[:, 0], np.minimum(q[:, 1], top - 0.03), 0.45, 0.04)
            if not f.all():
                q = q[:int(np.argmin(f))]
            if len(q) > 2:
                strands.append((q, thick))
        if not strands:
            return
        # leaves stand along the strands, thickest near where they come from
        P2, age = [], []
        per = (3.4 if species == "creeper" else 5.2) * dense
        for q, thick in strands:
            f = np.linspace(0, 1, len(q))
            n = rng.poisson(per * (1.15 - 0.55 * f))
            i = np.repeat(np.arange(len(q)), n)
            sp = 0.085 + 0.06 * (1 - f[i])
            P2.append(q[i] + rng.normal(0, 1, (len(i), 2)) * sp[:, None])
            age.append(f[i])
        P2, age = np.vstack(P2), np.concatenate(age)
        ok = (P2[:, 1] > y0 + 0.02) & (P2[:, 1] < top + (0.12 if kind == "hang" else 0.0)) & (P2[:, 0] > w["u0"] + 0.03) & (P2[:, 0] < w["u1"] - 0.03)
        P2, age = P2[ok], age[ok]
        if not len(P2):
            return
        from scipy.spatial import cKDTree
        tr = cKDTree(P2)
        near = np.array([len(x) for x in tr.query_ball_point(P2, 0.22)], float)
        c = np.clip(near / (30.0 if species == "creeper" else 42.0), 0, 1.3)
        keep = rng.random(len(c)) < np.where(c > 1.0, 1.0 / c, 1.0)               # no thicker than a wall of leaves
        P2, age, c = P2[keep], age[keep], np.clip(c[keep], 0, 1)
        ok = s.flat(w, P2[:, 0], np.minimum(P2[:, 1], top - 0.03), 0.55, 0.04)
        P2, age, c = P2[ok], age[ok], c[ok]
        k = len(P2)
        U, Y = P2[:, 0], P2[:, 1]
        hi = np.clip((Y - y0 - 3.5) / 1.5, 0, 1)                     # may stand further out where nobody rides
        bulge = c * (0.045 + 0.15 * hi * (0.4 + 0.9 * rng.random(k)))
        d = 0.015 + bulge * rng.random(k) ** 0.6
        if kind == "hang":
            over = Y > top - 0.02
            d = np.where(over, d + 0.10, d + 0.06 * np.clip(1 - (top - Y) / 0.6, 0, 1))
        P = w["u"] * U[:, None] + w["n"] * (w["o"] + d)[:, None] + UP * Y[:, None]
        yaw = rng.normal(0, 0.55, k)
        tilt = rng.normal(0.55, 0.28, k) + 0.25 * c
        side = w["u"] * np.cos(yaw)[:, None] + w["n"] * np.sin(yaw)[:, None]
        nrm = w["n"] * np.cos(yaw)[:, None] - w["u"] * np.sin(yaw)[:, None]
        nn = nrm * np.cos(tilt)[:, None] + UP * np.sin(tilt)[:, None]
        down = np.cross(side, nn)
        down = np.where((down @ UP)[:, None] > 0, -down, down)
        roll = rng.normal(0, 0.40, k)
        down2 = down * np.cos(roll)[:, None] + np.cross(nn, down) * np.sin(roll)[:, None]
        fr = np.clip(c / 0.45, 0, 1)
        if species == "ivy":
            size = rng.uniform(0.050, 0.082, k) * (0.75 + 0.45 * fr)
            cell = rng.integers(0, 8, k)
            g = rng.normal(1.0, 0.18, k)
            tone = np.column_stack([g * 0.80, g * 0.80, g * 0.62]) * (0.50 + 0.40 * fr)[:, None]
            yl = rng.random(k) < 0.05 * (1.2 - fr)
            tone[yl] *= np.array([2.1, 1.5, 0.6])
        else:
            size = rng.uniform(0.070, 0.125, k) * (0.8 + 0.4 * fr)
            cell = 8 + rng.integers(0, 8, k)
            g = np.clip(rng.normal(0.82, 0.22, k), 0.25, 1.5)
            turn = np.clip(fbm(P2 + 71, 0.5, int(rng.integers(1, 999))) * 1.6 - 0.45 + rng.normal(0, 0.18, k) + 0.15 * age, 0, 1)
            red, gold = np.array([0.95, 0.68, 0.75]), np.array([1.1, 1.45, 0.95])
            tone = (red * (1 - turn)[:, None] + gold * turn[:, None]) * g[:, None]
            dull = rng.random(k) < 0.14                                          # browned ones
            tone[dull] *= np.array([0.55, 0.62, 0.7])
            gr = (rng.random(k) < 0.25 * np.clip(0.9 - (Y - y0) / max(height, 1), 0, 1)) if kind == "climb" else rng.random(k) < 0.08
            cell[gr] = rng.integers(0, 8, gr.sum())
        inner = 1.0 - np.clip((bulge - (d - 0.015)) / 0.10, 0, 0.65)      # leaves behind others are dimmer
        tone = np.clip(tone * inner[:, None], 0.05, 2.5)
        self.leaves.append((P, down2, nn, size, cell, tone, c))
        for q, thick in strands:
            if len(q) < 9 or thick < 0.55:
                continue
            r = np.linspace(rng.uniform(0.004, 0.012) * thick + 0.002, 0.002, len(q))
            j = np.unique(np.r_[np.arange(0, len(q), 3), len(q) - 1])
            self.M.tube([s.on(w, a, b, 0.010) for a, b in q[j]], r[j], "bark_stem", 3, (0, 0, 0, float(rng.random())), up=w["n"])
        print("  %-12s %-6s %-7s at u %.1f of %s n(%.0f %.0f): %d leaves, %d strands" % (w["slot"], kind, species, uc, w["zone"], w["n"][0], w["n"][2], k, len(strands)), flush=True)

    def place(self):
        s, rng = self.s, self.rng
        # ends of buildings
        for w in s.walls(slots=["granite_rust"], min_len=20, min_h=5, min_area=100):
            if self.inner(w):
                self.patch(w, w["u1"] - 1.6, 5.2, "climb", 8.2, "creeper")
                self.patch(w, w["u0"] + 1.0, 3.6, "climb", 6.0, "ivy")
        n = 0
        for w in s.walls(slots=["brick_wall"], min_len=12, min_h=6, min_area=60):
            L = w["u1"] - w["u0"]
            if L < 30:
                self.patch(w, w["u0"] + 1.6, 5.0, "climb", 9.5, "creeper" if n % 2 == 0 else "ivy")
                if n % 2:
                    self.patch(w, w["u1"] - 2.2, 4.0, "climb", 6.5, "creeper")
            else:
                self.patch(w, w["u1"] - 2.0, 4.5, "climb", 8.0, "ivy")
                if w["n"][2] < 0:
                    self.patch(w, w["u0"] + 12.0, 4.0, "climb", 6.5, "creeper", 0.9)
            n += 1
        # boundary walls: mostly draped over from behind
        for w in s.walls(slots=["stone_wall"], min_len=8, min_h=2.5, min_area=20):
            if not self.inner(w):
                continue
            h = np.median([self.above(w, u, w["y1"] - 0.2, 0.8) for u in np.linspace(w["u0"] + 1, w["u1"] - 1, 7)])
            if h > 12 or h < 2.2:
                continue
            x = w["u0"] + rng.uniform(1, 5)
            while x < w["u1"] - 1:
                wd = rng.uniform(4, 10)
                sp = "creeper" if rng.random() < 0.45 else "ivy"
                if rng.random() < 0.75:
                    self.patch(w, x + wd / 2, wd, "hang", min(h * rng.uniform(0.45, 0.95), 4.2), sp)
                else:
                    self.patch(w, x + wd / 2, wd * 0.7, "climb", min(h * 0.95, 4.5), sp)
                x += wd + rng.uniform(5, 13)
        # water walls: here and there over the edge
        for w in s.walls(slots=["granite_ashlar", "granite", "conc_board"], zones=["spillway", "outfall", "haulroad", "fishladder", "basin"], min_len=8, min_h=2.2, min_area=20):
            h = self.above(w, (w["u0"] + w["u1"]) / 2, w["y1"] - 0.1, 0.8)
            if h > 8 or h < 1.8 or rng.random() < 0.35:
                continue
            # only where nothing is ridden on top
            x = rng.uniform(w["u0"] + 2, max(w["u1"] - 2, w["u0"] + 2.1))
            p = s.on(w, x, w["y1"] + 1.5, -0.6)
            g, t = s.ground(p[0], p[2], p[1])
            if g is not None and w["y1"] - g < 0.6 and t >= 0 and s.slots[s.slot[t]] not in ("grass", "gravel", "leaves", "stone_wall"):
                continue
            self.patch(w, x, rng.uniform(3, 6), "hang", min(h * 0.7, 2.4), "ivy")

    def mesh(self, near):
        M = Mesh()
        rng = np.random.default_rng(7)
        for P, down, nn, size, cell, tone, c in self.leaves:
            if not near:
                k = rng.random(len(P)) < 0.30
                P, down, nn, size, cell, tone = P[k], down[k], nn[k], size[k] * 1.75, cell[k], tone[k]
            side = np.cross(down, nn)
            h = size[:, None]
            # stalk end up: the card hangs from P
            a, b = P - side * h / 2, P + side * h / 2
            c2, d = b + down * h, a + down * h
            V = np.stack([d, c2, b, a], 1).reshape(-1, 3)
            # bent down at the tip a little
            V[0::4] -= nn * (h * 0.14)
            V[1::4] -= nn * (h * 0.14)
            cx, cy = (cell % 4) / 4, (cell // 4) / 4
            e = 0.006
            uv = np.stack([np.column_stack([cx + e, cy + 0.25 - e]), np.column_stack([cx + 0.25 - e, cy + 0.25 - e]), np.column_stack([cx + 0.25 - e, cy + e]), np.column_stack([cx + e, cy + e])], 1).reshape(-1, 2)
            N = np.repeat(nn * 0.75 + UP * 0.25, 4, 0)
            N /= np.linalg.norm(N, axis=1, keepdims=True)
            col = np.column_stack([np.repeat(tone / 2.5, 4, 0), np.repeat(rng.random(len(P)), 4)])
            n = len(P)
            if n == 0:
                continue
            T = np.arange(n)[:, None] * 4
            T = np.concatenate([T + [[0, 1, 2]], T + [[0, 2, 3]]])
            # anticlockwise seen along the normal
            t0 = T[0]
            if n and np.cross(V[t0[1]] - V[t0[0]], V[t0[2]] - V[t0[0]]) @ nn[0] < 0:
                T = T[:, [0, 2, 1]]
            M.add(V, N, uv, T, "x_ivy", col)
        return M

    def build(self):
        self.place()
        g = os.path.join(WORK, "geo")
        near, far = self.mesh(True), self.mesh(False)
        for m in (self.M,):
            a = m.arrays()
        near.save(os.path.join(g, "skin_ivynear.npz"))
        far.save(os.path.join(g, "skin_ivyfar.npz"))
        self.M.save(os.path.join(g, "skin_ivystem.npz"))
        print("leaves", sum(len(l[0]) for l in self.leaves), "near tris", len(near.arrays()["T"]), "far", len(far.arrays()["T"]), "stems", len(self.M.arrays()["T"]))


if __name__ == "__main__":
    Ivy().build()
