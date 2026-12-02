"""What lies outside the walls: ground, river, weir, far bank, woods, power line, the viaduct going on.

Everything is placed from the site's own outline and the level's water sheet. None of it can be reached.
Writes work/art/geo/skin_land.npz, skin_river.npz, skin_far.npz (game only), woods.json (trees as models), far.json (trees as cards)."""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ivy import fbm
from meshkit import Mesh
from survey import Survey
from world import LEVEL, WORK

GEO = os.path.join(WORK, "geo")


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def crowns(n, step, con, rng):
    """How far the tops of trees stand up out of a wood's line at n places, `step` metres apart, round a ring. con: 1 where they are firs."""
    out = np.zeros(n)
    x = 0.0
    while x < n * step:
        i = int(x / step) % n
        fir = rng.random() < con[i]
        h = (rng.gamma(5.0, 1.15) + 2.0) if fir else rng.uniform(2.0, 5.0)
        w = rng.uniform(0.17, 0.26) * h + 0.9 if fir else rng.uniform(2.2, 4.2)
        for j in range(int((x - w) / step), int((x + w) / step) + 1):
            d = abs(j * step - x) / w
            if d < 1:
                out[j % n] = max(out[j % n], h * ((1 - d) if fir else np.sqrt(1 - d * d)))
        x += rng.gamma(3.0, 0.75) + 0.6
    return out


def figure(m, p, facing, pose, coat, tall=1.74):
    """Somebody far off (he is twenty pixels high): turned shapes, no face. p: where his feet are; facing (x, z); pose: leans (on a rail before him), walks, fishes."""
    p = np.asarray(p, float)
    f = np.array([facing[0], 0.0, facing[1]]) / np.hypot(*facing)
    r = np.cross(f, (0.0, 1.0, 0.0))
    k = tall / 1.74

    def at(side, up, ahead):
        return p + (r * side + np.array([0, 1.0, 0]) * up + f * ahead) * k
    lean = {"leans": 0.16, "walks": 0.04, "fishes": -0.02}[pose]
    step = {"leans": (0.05, -0.02), "walks": (0.26, -0.24), "fishes": (0.10, -0.06)}[pose]
    dark = (0, 0, 0, 0.5)
    for sg, a in zip((-1, 1), step):
        m.tube([at(0.10 * sg, 0.04, a + 0.12), at(0.10 * sg, 0.05, a), at(0.11 * sg, 0.46, a * 0.5 + 0.03), at(0.09 * sg, 0.86, 0.0)], np.array([0.04, 0.05, 0.075, 0.10]) * k, "steel_dark", 6, dark, caps=True)
    m.tube([at(0, 0.80, 0.0), at(0, 0.98, lean * 0.2), at(0, 1.25, lean * 0.6), at(0, 1.40, lean), at(0, 1.50, lean * 1.05)], np.array([0.15, 0.17, 0.205, 0.17, 0.06]) * k, coat, 8, (0, 0, 0, 0.4), caps=True)
    hand = {"leans": ((-0.22, 1.08, 0.42), (0.22, 1.08, 0.42)), "walks": ((-0.26, 0.86, -0.18), (0.26, 0.90, 0.24)), "fishes": ((-0.10, 1.05, 0.40), (0.14, 1.10, 0.46))}[pose]
    for sg, h in zip((-1, 1), hand):
        m.tube([at(0.20 * sg, 1.40, lean), at(0.27 * sg, 1.17, lean * 0.5 + 0.06), at(*h)], np.array([0.065, 0.055, 0.04]) * k, coat, 6, (0, 0, 0, 0.6), caps=True)
    h = at(0, 1.50, lean * 1.2 + 0.02)
    m.lathe(h, (0, 1, 0), [(0.045 * k, -0.04 * k), (0.085 * k, 0.02 * k), (0.10 * k, 0.11 * k), (0.085 * k, 0.19 * k), (0.0, 0.235 * k)], "brick_clay", 8, (0, 0, 0, 0.5))
    if pose == "fishes":
        a, b = at(0.02, 1.05, 0.42), at(0.10, 2.9, 3.6)
        m.tube([a, (a + b) / 2 + (0, 0.10, 0), b], [0.018, 0.012, 0.007], "timber_dark", 5, dark)


def no_lone(far, kinds):
    """Out of the list go round-crowned trees of the hills that stand by themselves among the firs: from afar each is a ball of colour on a green cone's side."""
    import dam
    P = np.array([f[:3] for f in far], float)
    k = np.array([kinds[int(f[4])]["kind"] for f in far])
    on = np.zeros(len(far), bool)
    for sp in dam.DAMS:
        on |= dam.shoulder(sp, P[:, 0], P[:, 2])[0] > 0.40
    round_ = np.isin(k, ["grove", "poplar", "lime", "oak", "maple", "birch"])
    i = np.flatnonzero(on & round_)
    out = np.ones(len(far), bool)
    for _ in range(3):                                                # (what is left may stand alone then)
        j = i[out[i]]
        if len(j) < 4:
            break
        X = P[j][:, [0, 2]]
        d = np.sort(np.linalg.norm(X[:, None] - X[None], axis=2), axis=1)[:, 2]
        out[j[d > 14.0]] = False
    return [f for f, o in zip(far, out) if o]


class Land:
    def __init__(self):
        self.s = s = Survey()
        outside = np.isin(s.zone, [s.zones.index(z) for z in s.zones if z == "bounds"])
        v = s.V[s.T[~outside]].reshape(-1, 3)
        self.lo, self.hi = v.min(0), v.max(0)                          # the site
        bv = s.V[s.T[outside]].reshape(-1, 3)
        W = [np.array(w["tris"]).reshape(-1, 3) for w in s.info["info"]["water"]]
        self.river = max(W, key=lambda q: np.ptp(q[:, 0]) * np.ptp(q[:, 2])) if W else None
        r = self.river
        self.y = float(r[:, 1].mean())
        self.rx0, self.rx1 = float(r[:, 0].min()), float(r[:, 0].max())
        self.rz0, self.rz1 = float(r[:, 2].min()), float(r[:, 2].max())
        self.half = (self.rz1 - self.rz0) / 2
        self.zmid = (self.rz0 + self.rz1) / 2
        self.xmid = (self.rx0 + self.rx1) / 2
        self.up = 2.75                                                 # the weir's fall
        self.xw = self.rx0                                             # it stands at the sheet's upstream (west) end
        self.sun = np.array(json.load(open(os.path.join(WORK, "sky", "sky.json")))["dir"])
        top = bv[(bv[:, 1] < 12)]
        self.wall_top = float(np.percentile(top[:, 1], 98)) if len(top) else 9.6

    def zc(self, x):
        d = np.maximum(np.abs(x - self.xmid) - (self.rx1 - self.rx0) / 2 - 8, 0)
        return self.zmid + 0.0011 * d * d

    def water(self, x):
        return np.where(x < self.xw, self.y + self.up, self.y)

    def outside(self, x, z):
        dx = np.maximum(np.maximum(self.lo[0] - x, x - self.hi[0]), 0)
        dz = np.maximum(np.maximum(self.lo[2] - z, z - self.hi[2]), 0)
        return np.hypot(dx, dz)

    def h(self, x, z):
        x, z = np.asarray(x, float), np.asarray(z, float)
        q = np.column_stack([x.ravel(), z.ravel()])
        n1 = fbm(q, 0.012, 31).reshape(x.shape)
        n2 = fbm(q, 0.05, 32).reshape(x.shape)
        n3 = fbm(q, 0.21, 33).reshape(x.shape)
        d = self.outside(x, z)
        base = 4.4 + (0.6 - 4.4) * smooth(self.lo[2] + 8, self.hi[2] - 4, z)
        near = base + 0.06 * d + 15 * smooth(45, 260, d) * (0.35 + 1.1 * n1) + (n2 - 0.5) * np.minimum(0.06 * d, 3.5) + (n3 - 0.5) * np.minimum(0.04 * d, 0.6)
        r = np.abs(z - self.zc(x)) - self.half
        w = self.water(x)
        bank_n = np.where(r < 0, w - 0.25 + 0.16 * np.maximum(r, -12), w - 0.25 + 2.9 * smooth(0, 7.5, r) + 0.10 * np.maximum(r - 7.5, 0)) + (n3 - 0.5) * 0.5
        bank_s = np.where(r < 0, w - 0.25 + 0.16 * np.maximum(r, -12), w - 0.25 + 2.3 * smooth(0, 6, r) + 0.035 * np.maximum(r - 6, 0) + 30 * smooth(50, 300, r) * (0.3 + 1.1 * n1)) + (n3 - 0.5) * 0.6 + (n2 - 0.5) * np.clip(r * 0.05, 0, 3)
        import dam
        return dam.ground(np.where(z < self.zc(x), smin(near, bank_n, 1.2), bank_s), x, z)

    # ---- ground
    def lines(self, lo, hi, keys, step, far, grow=1.13, fine=0.0):
        """Where the ground's grid has its lines: every `step` from lo to hi, then wider and wider (by `grow` for the first `fine` metres beyond hi)."""
        a = list(np.arange(lo, hi + step * 0.5, step))
        g = step
        p = hi
        while p < hi + far:
            g *= grow if p < hi + fine else 1.13
            p += g
            a.append(p)
        g, p = step, lo
        while p > lo - far:
            g *= 1.13
            p -= g
            a.append(p)
        a = [q for q in a if min(abs(q - k) for k in keys) > step * 0.45] + list(keys)
        return np.array(sorted(a))

    def ground(self):
        kx = [self.lo[0] - 0.3, self.hi[0] + 0.3]                      # in the thickness of the walls: nothing of it comes out of them
        kz = [self.lo[2] + 0.35, self.hi[2] - 0.6]
        X = self.lines(self.lo[0] - 56, self.hi[0] + 56, kx, 3.0, 620, 1.06, 90.0)
        Z = self.lines(self.lo[2] - 50, self.rz1 + 56, kz, 3.0, 620, 1.045, 290.0)          # (a dam and its hills stand over there)
        GX, GZ = np.meshgrid(X, Z, indexing="ij")
        H = self.h(GX, GZ)
        e = 0.5
        NX = -(self.h(GX + e, GZ) - self.h(GX - e, GZ)) / (2 * e)
        NZ = -(self.h(GX, GZ + e) - self.h(GX, GZ - e)) / (2 * e)
        N = np.stack([NX, np.ones_like(H), NZ], -1)
        N /= np.linalg.norm(N, axis=-1, keepdims=True)
        V = np.stack([GX, H, GZ], -1)
        nx, nz = len(X), len(Z)
        idx = np.arange(nx * nz).reshape(nx, nz)
        a, b, c, d = idx[:-1, :-1], idx[1:, :-1], idx[1:, 1:], idx[:-1, 1:]
        cx, cz = (GX[:-1, :-1] + GX[1:, 1:]) / 2, (GZ[:-1, :-1] + GZ[1:, 1:]) / 2
        keep = ~((cx > kx[0]) & (cx < kx[1]) & (cz > kz[0]) & (cz < kz[1]))
        T = np.concatenate([np.stack([a, d, b], -1)[keep], np.stack([b, d, c], -1)[keep]])
        # colour: r wetness by the water, g meadow, b dark under trees
        r = np.abs(GZ - self.zc(GX)) - self.half
        wet = 1 - smooth(0.0, 2.5, H - self.water(GX) )
        import dam
        wood = self.wood(GX, GZ)
        for k in dam.DAMS:
            wood = np.maximum(wood, smooth(0.03, 0.22, dam.shoulder(k, GX, GZ)[0]))
        C = np.stack([wet * (r < 14), 1 - wood, wood, np.ones_like(H)], -1)
        return V.reshape(-1, 3), N.reshape(-1, 3), T, C.reshape(-1, 4)

    def wood(self, x, z, back=0.0):
        """Share of ground under trees, 0..1. back: how far the trees along the water stand back from it."""
        x, z = np.asarray(x, float), np.asarray(z, float)
        q = np.column_stack([x.ravel(), z.ravel()])
        n = fbm(q, 0.016, 41).reshape(x.shape)
        d = self.outside(x, z)
        r = np.abs(z - self.zc(x)) - self.half
        far = smooth(0.36, 0.50, n)
        belt = smooth(26, 10, d)
        w = np.maximum(far, belt * 0.95)
        south = z > self.zc(x)
        w = np.where(south, np.maximum(smooth(0.40, 0.52, n), smooth(18, 9, r) * 0.6) * smooth(back - 3.0, back + 3.0, r), w)
        return w * smooth(1.0, 4.0, r)

    def save(self, name, parts, slots):
        """parts: (V, N, UV, T, slot index, COL)"""
        V, N, UV, T, S, C, n = [], [], [], [], [], [], 0
        for v, nn, uv, t, sl, c in parts:
            V.append(v), N.append(nn), UV.append(uv), T.append(t + n), S.append(np.full(len(t), sl)), C.append(c)
            n += len(v)
        np.savez(os.path.join(GEO, "skin_%s.npz" % name), V=np.vstack(V), N=np.vstack(N), UV=np.vstack(UV), T=np.vstack(T), slot=np.concatenate(S), COL=np.vstack(C), slots=np.array(slots))
        print("skin_" + name, sum(len(t) for t in T), "triangles")

    # ---- river and weir
    def sheet(self):
        parts = []

        def strip(xs, y0, off0, off1, sl):
            z0, z1 = self.zc(xs) - self.half + off0, self.zc(xs) + self.half + off1
            m = 6
            V = np.array([[x, y0, a + (b - a) * k / m] for x, a, b in zip(xs, z0, z1) for k in range(m + 1)])
            T = []
            for i in range(len(xs) - 1):
                for k in range(m):
                    a = i * (m + 1) + k
                    T += [(a, a + 1, a + m + 1), (a + 1, a + m + 2, a + m + 1)]
            parts.append((V, np.tile([0, 1.0, 0], (len(V), 1)), V[:, [0, 2]].copy(), np.array(T), sl, np.ones((len(V), 4))))
        down = np.concatenate([np.arange(self.xw + 5.0, self.rx1 + 8, 12.0), np.arange(self.rx1 + 12, self.rx1 + 460, 24.0)])
        up = np.concatenate([np.arange(self.xw - 460, self.xw - 20, 24.0), [self.xw - 8, self.xw - 1.2]])
        strip(down, self.y, -2.4, 2.4, 0)
        strip(up, self.y + self.up, -2.4, 2.4, 0)
        # falling sheet and the broken water at its foot: u along the weir, v down the fall
        prof = [(-1.2, self.up), (-0.5, self.up - 0.04), (0.1, self.up - 0.14), (0.7, self.up - 0.42), (1.4, self.up - 0.95), (2.2, self.up - 1.62), (3.0, self.up - 2.25), (3.8, self.up - 2.62), (4.8, 0.10), (7.0, 0.05), (10.5, 0.035), (16.0, 0.03), (24, 0.02)]
        z0, z1 = self.rz0 - 0.4, self.rz1 + 0.4
        m = 24
        V, N, UV, C, T, s = [], [], [], [], [], 0.0
        for j, (px, py) in enumerate(prof):
            if j:
                s += np.hypot(px - prof[j - 1][0], py - prof[j - 1][1])
            a, b = prof[max(j - 1, 0)], prof[min(j + 1, len(prof) - 1)]
            n = np.array([-(b[1] - a[1]), b[0] - a[0]])
            n /= np.linalg.norm(n)
            for k in range(m + 1):
                z = z0 + (z1 - z0) * k / m
                V.append((self.xw + px, self.y + py + 0.04, z))
                N.append((n[0], n[1], 0))
                UV.append((z, s))
                fall = np.clip((self.up - py) / self.up, 0, 1)
                foam = np.clip(fall * 1.3, 0, 1) * (1 - smooth(7, 24, px))
                C.append((foam, fall, 0, 1))
        for j in range(len(prof) - 1):
            for k in range(m):
                a = j * (m + 1) + k
                T += [(a, a + 1, a + m + 1), (a + 1, a + m + 2, a + m + 1)]
        parts.append((np.array(V), np.array(N, float), np.array(UV), np.array(T), 1, np.array(C, float)))
        self.save("river", parts, ["water", "weirwater"])

    def weir(self, m):
        col = (0, 0, 0, 0.4)
        z0, z1 = self.rz0 - 0.5, self.rz1 + 0.5
        y = self.y
        prof = [(-2.0, -3.0), (-1.2, self.up - 0.35), (-0.3, self.up - 0.22), (0.5, self.up - 0.45), (1.3, self.up - 1.1), (3.0, self.up - 2.5), (4.2, -0.35), (8.0, -0.6)]
        for a, b in zip(prof[:-1], prof[1:]):
            m.quad((self.xw + a[0], y + a[1], z1), (self.xw + a[0], y + a[1], z0), (self.xw + b[0], y + b[1], z0), (self.xw + b[0], y + b[1], z1), "conc_wall", col)
        # piers with a walkway over
        n = 5
        for k in range(n + 1):
            z = z0 + (z1 - z0) * k / n
            end = k in (0, n)
            w = 2.6 if end else 1.3
            m.box((self.xw + 0.6, y + self.up * 0.5 + 0.4, z + (-0.8 if k == 0 else 0.8 if k == n else 0)), (1, 0, 0), (0, 1, 0), (0, 0, 1), (6.4 if not end else 12.0, self.up + 5.4, w if not end else 2.2), "granite_ashlar", (0, 0, 0, 0.1 + 0.13 * k))
            m.box((self.xw + 0.6, y + self.up + 3.25, z + (-0.8 if k == 0 else 0.8 if k == n else 0)), (1, 0, 0), (0, 1, 0), (0, 0, 1), (6.8 if not end else 12.4, 0.3, w + 0.35 if not end else 2.6), "stone_trim", (0, 0, 0, 0.3))
        zz = np.linspace(z0, z1, n + 1)
        top = y + self.up + 3.4
        for sx in (-0.75, 0.75):
            m.box((self.xw + 0.4 + sx, top + 0.2, (z0 + z1) / 2), (1, 0, 0), (0, 1, 0), (0, 0, 1), (0.16, 0.4, z1 - z0), "steel_brown", (0, 0, 0, 0.5))
            for h in (0.95, 1.45):
                m.box((self.xw + 0.4 + sx, top + h, (z0 + z1) / 2), (1, 0, 0), (0, 1, 0), (0, 0, 1), (0.05, 0.05, z1 - z0), "steel_dark", (0, 0, 0, 0.5))
            for z in np.arange(z0, z1, 2.2):
                m.box((self.xw + 0.4 + sx, top + 0.95, z), (1, 0, 0), (0, 1, 0), (0, 0, 1), (0.05, 1.1, 0.05), "steel_dark", (0, 0, 0, 0.5))
        m.box((self.xw + 0.4, top + 0.42, (z0 + z1) / 2), (1, 0, 0), (0, 1, 0), (0, 0, 1), (1.7, 0.06, z1 - z0), "timber_dark", (0, 0, 0, 0.5))
        # gates with their hoists between the piers: two leaves shut, the rest up
        for k in range(n):
            z = (zz[k] + zz[k + 1]) / 2
            w = zz[k + 1] - zz[k] - 1.5
            lift = 0.0 if k in (1,) else 1.75
            if k % 2 == 1:
                m.box((self.xw - 1.6, y + self.up + 0.05 + lift, z), (1, 0, 0), (0, 1, 0), (0, 0, 1), (0.16, 1.3, w), "steel_dark", (0, 0, 0, 0.5))
            for dz in (-w * 0.3, w * 0.3):
                m.box((self.xw + 0.4, top + 0.95, z + dz), (1, 0, 0), (0, 1, 0), (0, 0, 1), (0.5, 0.9, 0.45), "machine_green", (0, 0, 0, 0.3))
                m.box((self.xw - 1.6, top + 0.2, z + dz), (1, 0, 0), (0, 1, 0), (0, 0, 1), (0.10, 2.6, 0.12), "steel_dark", (0, 0, 0, 0.3))

    def figures(self):
        """Who is about: two on the weir's walkway (one leans on its rail), one who fishes from the far bank."""
        top = self.y + self.up + 3.4 + 0.45
        out = []
        for z, d, pose, coat in ((self.rz0 + 33.0, (1.0, -0.2), "leans", "steel_red"), (self.rz0 + 20.5, (0.1, 1.0), "walks", "steel_brown")):
            out.append(((self.xw + 0.4 + (0.32 if pose == "leans" else -0.1), top, z), d, pose, coat))
        x = 12.0
        z = float(self.zc(x)) + self.half + 3.4
        out.append(((x, float(self.h(np.array([x]), np.array([z]))[0]), z), (-0.35, -1.0), "fishes", "steel_red"))
        return out

    def viaduct(self):
        """The level's viaduct stops outside the walls: carry it on both ways by copies of itself."""
        s = self.s
        zi = s.zones.index("bounds")
        m = np.flatnonzero((s.zone == zi) & np.isin(s.slot, [s.slots.index(x) for x in ("steel_brown",) if x in s.slots]))
        V = s.V[s.T[m]]
        tall = V[..., 1].min(1) > 8
        m, V = m[tall], V[tall]
        if not len(m):
            return []
        L = np.ptp(V[..., 0])
        a, b, c = V[:, 0], V[:, 1], V[:, 2]
        n = np.cross(b - a, c - a)
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        big = np.abs(n)
        out = []
        for sh in (-L, L):
            W = V + np.array([sh, 0, 0])
            uv = np.where(big[:, None, :1] > 0.7, W[..., [2, 1]], np.where(big[:, None, 1:2] > 0.7, W[..., [0, 2]], W[..., [0, 1]]))
            out.append((W.reshape(-1, 3), np.repeat(n, 3, 0), uv.reshape(-1, 2), np.arange(len(W) * 3).reshape(-1, 3), "steel_brown", np.tile([0, 0, 0, 0.5], (len(W) * 3, 1))))
        return out

    # ---- what closes the view: wooded ridges, one behind the other, each paler
    def ridges(self):
        parts = []
        c = np.array([8.0, 10.0])
        # mean distance, how high over the river on the whole, how wavy, columns to the ring, how deep its slope
        # (and one nearer, only behind the gates' dam and its hill, so that hill is the foot of something)
        for k, (R0, H0, dH, n, deep, only) in enumerate(((470.0, 62.0, 34.0, 2200, 120.0, None), (640.0, 104.0, 46.0, 2400, 130.0, None), (815.0, 150.0, 60.0, 2400, 110.0, None), (312.0, 82.0, 26.0, 1500, 100.0, (-0.30, 0.46)))):
            a = np.arange(n) / n * 2 * np.pi
            ring = np.column_stack([np.cos(a), np.sin(a)])
            q = ring * R0
            lo = fbm(q, 0.0040, 101 + 7 * k)
            mid = fbm(q, 0.013, 102 + 7 * k)
            H = H0 + dH * 2.4 * (lo - 0.5) + 14.0 * (mid - 0.5)
            # the river comes out of a gap in the west and leaves by one in the south-east
            for az, w, deep_ in ((np.pi, 0.20, 0.62), (0.55, 0.16, 0.55), (np.pi / 2 - 0.32, 0.12, 0.25)):
                d = np.abs((a - az + np.pi) % (2 * np.pi) - np.pi)
                H *= 1 - deep_ * np.exp(-(d / w) ** 2)
            if only is not None:
                d = np.abs((a - only[0] + np.pi) % (2 * np.pi) - np.pi)
                H = H * np.exp(-(d / only[1]) ** 2) - 8.0
            R = R0 * (1 + 0.10 * (fbm(q, 0.006, 104 + 7 * k) - 0.5))
            R = np.minimum(R, 830.0)
            # its line is the tops of single trees, no two alike: firs are pointed, the others round
            con = smooth(0.45, 0.60, fbm(q, 0.02, 105 + 7 * k))
            top = H + crowns(n, 2 * np.pi * R0 / n, con, np.random.default_rng(900 + k)) - 3.0
            rows = [(1.0, top), (1.0 - 0.02 * deep / 100, H - 5.0), (1.0 - 0.30 * deep / R0, H * 0.70), (1.0 - 0.65 * deep / R0, H * 0.34), (1.0 - deep / R0, np.full(n, -6.0))]
            m = len(rows)
            V = np.zeros((n + 1, m, 3))
            for j, (f, y) in enumerate(rows):
                rr = R * f
                P = c + ring * rr[:, None]
                V[:n, j] = np.column_stack([P[:, 0], y, P[:, 1]])
            V[n] = V[0]
            e = np.roll(V[:n], -1, 0) - np.roll(V[:n], 1, 0)
            e = np.vstack([e, e[:1]])
            t = np.gradient(V, axis=1)
            N = np.cross(e, t)
            N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)
            inward = np.dstack([-np.repeat(ring[np.r_[0:n, 0], 0][:, None], m, 1), np.zeros((n + 1, m)), -np.repeat(ring[np.r_[0:n, 0], 1][:, None], m, 1)])
            N *= np.sign((N * inward).sum(2, keepdims=True) + 1e-9)
            N[:, 0] = N[:, 1]
            UV = V[..., [0, 2]]
            C = np.zeros((n + 1, m, 4))
            C[..., 0] = 0.0 if only is not None else k / 2.0              # which ring: the farther, the more haze
            C[..., 1] = con[np.r_[0:n, 0]][:, None]
            C[..., 2] = (np.arange(m)[None] == 0)
            C[..., 3] = 1
            idx = (np.arange(n)[:, None] * m + np.arange(m - 1)[None]).ravel()
            T = np.concatenate([np.stack([idx, idx + 1, idx + m], 1), np.stack([idx + 1, idx + m + 1, idx + m], 1)])
            v = V.reshape(-1, 3)
            g = np.cross(v[T[:, 1]] - v[T[:, 0]], v[T[:, 2]] - v[T[:, 0]])
            flip = (g * N.reshape(-1, 3)[T].mean(1)).sum(1) < 0
            T[flip] = T[flip][:, [0, 2, 1]]
            parts.append((v, N.reshape(-1, 3), UV.reshape(-1, 2), T, 0, C.reshape(-1, 4)))
        self.save("ridge", parts, ["x_ridge"])

    # ---- power line
    def pylon(self, m, p, ax, H):
        """Lattice tower; ax is the line's direction (unit, level). Returns the points the wires hang from."""
        ax = np.array([ax[0], 0, ax[1]])
        cr = np.array([-ax[2], 0, ax[0]])
        p = np.asarray(p, float)
        hb, hw, ht = 0.085 * H, 0.030 * H, 0.016 * H
        lv = [0, 0.14, 0.27, 0.39, 0.50, 0.60, 0.68, 0.76, 0.84, 0.92, 1.0]
        half = lambda f: hb + (hw - hb) * min(f / 0.6, 1) if f < 0.6 else hw + (ht - hw) * (f - 0.6) / 0.4
        cor = lambda f: [p + np.array([0, f * H, 0]) + (ax * i + cr * j) * half(f) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        col = (0, 0, 0, 0.5)

        def bar(a, b, w):
            d = (b - a) / np.linalg.norm(b - a)
            u = np.cross(d, [0, 1, 0]) if abs(d[1]) < 0.95 else np.array([1.0, 0, 0])
            u /= np.linalg.norm(u)
            v = np.cross(d, u)
            m.bar(a, b, u, v, w, w, "pylon", col)
        for a, b in zip(lv[:-1], lv[1:]):
            A, B = cor(a), cor(b)
            for k in range(4):
                bar(A[k], B[k], 0.16)
                j = (k + 1) % 4
                bar(A[k], B[j], 0.085)
                bar(A[j], B[k], 0.085)
                bar(B[k], B[j], 0.085)
        tips = []
        for f, w in ((0.72, 0.135), (0.83, 0.115), (0.94, 0.095)):
            c = p + np.array([0, f * H, 0])
            for s in (-1, 1):
                tip = c + cr * s * w * H
                for i in (-1, 1):
                    r0 = c + (ax * i + cr * s) * half(f)
                    bar(r0, tip, 0.10)
                    bar(r0 + np.array([0, 0.045 * H, 0]), tip, 0.07)
                    mid = (r0 + tip) / 2
                    bar(mid, (r0 + np.array([0, 0.045 * H, 0]) + tip) / 2, 0.06)
                # the insulator string
                q = tip - np.array([0, 1.5, 0])
                m.bar(tip, q, ax, cr, 0.05, 0.05, "pylon", col)
                for t in np.arange(0.25, 1.4, 0.16):
                    m.box(tip - np.array([0, t, 0]), ax, (0, 1, 0), cr, (0.22, 0.05, 0.22), "porcelain", col)
                tips.append(q)
        tips.append(p + np.array([0, H + 0.1, 0]))
        return tips

    def wire(self, out, a, b, sag, k=14, r=0.016):
        a, b = np.asarray(a, float), np.asarray(b, float)
        t = np.linspace(0, 1, k + 1)
        P = a + (b - a) * t[:, None]
        P[:, 1] -= sag * 4 * t * (1 - t)
        D = np.gradient(P, axis=0)
        D /= np.linalg.norm(D, axis=1, keepdims=True)
        V = np.repeat(P, 2, 0)
        N = np.repeat(D, 2, 0)                                           # the shader widens the ribbon across its direction
        UV = np.array([(s, r) for _ in range(k + 1) for s in (-1.0, 1.0)])
        T = []
        for i in range(k):
            q = i * 2
            T += [(q, q + 1, q + 2), (q + 1, q + 3, q + 2)]
        out.append((V, N, UV, np.array(T), "wire", np.ones((len(V), 4))))

    def line(self, m, wires):
        """One line goes off over the hill behind the gatehouse to the north-east, one over the river to the south-east; both start at the hall's back wall or roof."""
        s = self.s
        H = [g for g in s.walls(zones=["hall"], min_len=14, min_h=2, min_area=40) if abs(g["n"][1]) < 0.1]
        rooms = [v for v in json.load(open(os.path.join(LEVEL, "meta.json"))).get("volumes", []) if v.get("name", "").lower().startswith("turbine")]
        lo, hi = np.array(rooms[0]["box"], float) if rooms else (self.lo, self.hi)
        eave = max(g["y1"] for g in H)
        n_wall = min(H, key=lambda g: g["n"][2] * 100 + g["o"] * 0)          # faces north
        p0 = []
        for k in range(3):
            x = lo[0] + (hi[0] - lo[0]) * (0.60 + 0.045 * k)
            z = min(lo[2], hi[2]) - 0.75
            q = np.array([x, min(eave, 12.6) - 0.5, z])
            m.bar(q + np.array([0, 0.05, 1.0]), q + np.array([0, 0.05, -0.15]), (1, 0, 0), (0, 1, 0), 0.10, 0.10, "steel_dark", (0, 0, 0, 0.4))
            m.lathe(q, (0, 1, 0), [(0.0, 0.06), (0.05, 0.14), (0.10, 0.07), (0.16, 0.13), (0.22, 0.065), (0.28, 0.12), (0.34, 0.06), (0.40, 0.10), (0.46, 0.05), (0.60, 0.03)], "porcelain", 10, (0, 0, 0, 0.5))
            p0.append(q + np.array([0, 0.60, 0]))
        def run(pts, starts, Hs):
            tips0 = None
            for k, (x, z) in enumerate(pts):
                a = np.array(pts[min(k + 1, len(pts) - 1)], float) - np.array(pts[max(k - 1, 0)], float)
                a /= np.linalg.norm(a)
                tips = self.pylon(m, (x, float(self.h(np.array([x]), np.array([z]))[0]) - 0.4, z), a, Hs)
                if tips0 is None:
                    for i, q in enumerate(starts):
                        e = min(tips[:6:1], key=lambda t: np.linalg.norm(t - q) + 3 * abs(i - tips.index(t) if False else 0))
                        e = sorted(tips[:6], key=lambda t: np.linalg.norm(t - q))[i % 3]
                        self.wire(wires, q, e, 1.6)
                else:
                    for i in range(7):
                        self.wire(wires, tips0[i], tips[i], np.linalg.norm(np.array(tips[i]) - tips0[i]) * 0.035)
                tips0 = tips
        x0 = (lo[0] + hi[0]) / 2 + 6
        zN = self.lo[2] - 27
        run([(x0, zN), (x0 + 48, zN - 74), (x0 + 100, zN - 160), (x0 + 160, zN - 250)], p0, 31.0)
        run([(self.hi[0] + 24, self.lo[2] + 96), (self.hi[0] + 58, self.rz1 + 26), (self.hi[0] + 84, self.rz1 + 118), (self.hi[0] + 112, self.rz1 + 215)], [], 29.0)

    # ---- woods
    def trees(self):
        import dam
        rng = np.random.default_rng(17)
        near, far = [], []
        pts = []
        cell = {}

        def free(p, r):
            i, j = int(p[0] // 4), int(p[1] // 4)
            for a in range(i - 2, i + 3):
                for b in range(j - 2, j + 3):
                    for q in cell.get((a, b), []):
                        if (q[0] - p[0]) ** 2 + (q[1] - p[1]) ** 2 < r * r:
                            return False
            cell.setdefault((i, j), []).append(p)
            return True
        sd = self.sun[[0, 2]] / np.linalg.norm(self.sun[[0, 2]])
        cen = np.array([(self.lo[0] + self.hi[0]) / 2, (self.lo[2] + self.hi[2]) / 2])
        tan = self.sun[1] / np.linalg.norm(self.sun[[0, 2]])
        x0, x1, z0, z1 = self.lo[0] - 30, self.hi[0] + 30, self.lo[2] - 30, self.hi[2] + 2
        fb = lambda p, f, s: float(fbm(np.array([p]), f, s)[0])
        for _ in range(9000):                                        # models, up to 26 m outside the walls
            p = np.array([rng.uniform(x0, x1), rng.uniform(z0, z1)])
            d = float(self.outside(p[0], p[1]))
            r = abs(p[1] - float(self.zc(p[0]))) - self.half
            if d < 4.2 or d > 27 or r < 3.0 or (p[1] > self.rz0 - 4 and self.rx0 < p[0] < self.rx1 and p[1] > self.hi[2]):
                continue
            if abs(p[1] - 20.5) < 4.5:                               # under the viaduct
                continue
            con = fb(p, 0.035, 51) + 0.10 * rng.normal()
            kind = "spruce" if con > 0.53 else "lime"
            gap = (3.0 if kind == "spruce" else 4.4) * (1.0 if d < 14 else 1.25)
            if not free(p, gap):
                continue
            y = float(self.h(p[0:1], p[1:2])[0]) - 0.15
            sunny = float((p - cen) @ sd) > 18                        # between the sun and the site
            want = rng.uniform(13, 21) if kind == "lime" else rng.uniform(14, 25)
            if sunny:
                cap = self.wall_top + tan * (d + rng.uniform(6, 14)) - (0 if rng.random() > 0.14 else -3)
                want = min(want, cap - y)
            want = min(want, dam.room(p, y))                          # what stands before a dam is low
            if want < 7:
                continue
            near.append(dict(kind=kind, v=int(rng.integers(3)), p=[float(p[0]), y, float(p[1])], a=float(rng.uniform(0, 6.283)), h=float(want)))
        n_near = len(near)
        kinds = json.load(open(os.path.join(GEO, "trees_far.json"))) if os.path.exists(os.path.join(GEO, "trees_far.json")) else []
        by = {}
        for k in kinds:
            by.setdefault(k["kind"], []).append(k)

        def card(kind, p, y, h, tone=None, hue=None):
            k = by[kind][rng.integers(len(by[kind]))]
            f = {"lime": 13.6, "oak": 14.0, "grove": 10.0, "poplar": 19.0, "spruce": k["size"] / 1.02, "bare": 13.5, "shrub": k["size"] / 1.02}[kind]
            t_, u_ = rng.uniform(0.56, 0.98), rng.uniform(-1, 1)
            far.append((float(p[0]), y - 0.1, float(p[1]), float(k["size"] * h / f), k["cell"] + (0.5 if rng.random() < 0.5 else 0.0), float(t_ if tone is None else tone), float(u_ if hue is None else hue)))
        # cards: woods out to the hills. They stand in companies: each of one or two kinds, of one age, with a way between it and the next; an edge is never a line
        kinds_far = ["lime", "oak", "grove", "bare", "poplar", "spruce"]
        for _ in range(76000):
            u = rng.random()
            R = 24 * (1 + 22 * u ** 1.7)
            a = rng.uniform(0, 2 * np.pi)
            # a point R outside the site's outline, all round
            c, s = np.cos(a), np.sin(a)
            hx, hz = (self.hi[0] - self.lo[0]) / 2, (self.rz1 - self.lo[2]) / 2
            cc = np.array([(self.hi[0] + self.lo[0]) / 2, (self.rz1 + self.lo[2]) / 2])
            k = min(hx / max(abs(c), 1e-6), hz / max(abs(s), 1e-6))
            p = cc + np.array([c, s]) * (k + R)
            d = float(self.outside(p[0], p[1]))
            r = abs(p[1] - float(self.zc(p[0]))) - self.half
            south = p[1] > float(self.zc(p[0]))
            if r < 2.5 or (d < 25 and not south):
                continue
            back = 26.0 * fb(p, 0.022, 81) - 9.0                        # how far the wood's edge stands back from the water here
            w = float(self.wood(p[0:1], p[1:2], back)[0])
            hill = dam.wooded(p)
            if hill > 0.35:
                continue                                              # (see below)
            w = max(w, hill)
            co = fb(p, 0.030, 82)                                       # companies, 30 m or so, and the gaps between them
            gap = max(float(smooth(0.40, 0.47, fb(p, 0.041, 83))), 0.75 * hill)
            if rng.random() > (0.05 + 0.95 * w) * (0.16 + 0.84 * gap):
                continue
            if not free(p, 2.9 + 0.010 * R + (0 if w > 0.5 else 4)):
                continue
            y = float(self.h(p[0:1], p[1:2])[0])
            con = fb(p, 0.02, 51) + 0.07 * rng.normal() + 0.0006 * max(y, 0) * 10
            age = 0.62 + 0.80 * fb(p, 0.026, 84) + 0.16 * rng.normal()
            if con + 0.10 * hill > 0.545 and not (r < 9 and south):
                kind = "spruce"
            else:
                i = int(co * 997) % 5
                own = [("oak", "lime"), ("grove", "bare"), ("lime", "oak"), ("poplar", "grove"), ("oak", "bare")][i]
                kind = own[0] if rng.random() < 0.62 else own[1] if rng.random() < 0.55 else str(rng.choice(["lime", "oak", "grove", "poplar", "bare", "spruce"], p=[0.22, 0.28, 0.22, 0.06, 0.12, 0.10]))
            h = {"lime": 13.5, "oak": 14.0, "grove": 9.5, "poplar": 17.5, "spruce": 18.0, "bare": 11.0}[kind] * float(np.clip(age, 0.5, 1.6)) * rng.uniform(0.86, 1.14)
            c = dam.room(p, y)
            if c < h:                                                 # in the way of a dam: lower, but no toy trees; along the water a small birch or alder here and there all the same
                if c >= 7.0:
                    h = c
                elif south and r < 34 and kind != "spruce" and rng.random() < 0.5:
                    h = float(rng.uniform(6.5, 9.0))
                else:
                    continue
            card(kind, p, y, h)
        # the hills the dams lean on: firs of every age, dark; larches turned gold, in groves; aspens and poplars where it is damp and at the foot; dead ones; a gully here and there with none
        kinds_here = {}
        for spec in dam.DAMS:
            a, b = np.array(spec["a"]), np.array(spec["b"])
            half = np.linalg.norm(b - a) / 2
            ax, mid = (b - a) / (2 * half), (a + b) / 2
            up = np.array([ax[1], -ax[0]])
            far_out = half + min(spec.get("wide", 120.0), 330.0)
            q = mid + ax * rng.uniform(-far_out, far_out, (110000, 1)) + up * rng.uniform(-110, 250, (110000, 1))
            wd = np.array(smooth(0.03, 0.22, dam.shoulder(spec, q[:, 0], q[:, 1])[0]))
            ok = (rng.random(len(q)) < wd * 1.15) & (self.outside(q[:, 0], q[:, 1]) > 22)
            q, n = q[ok], 0
            grove, damp, age, gully, deep, blown = (fbm(q, f, sd_) for f, sd_ in ((0.0165, 91), (0.034, 92), (0.026, 86), (0.047, 93), (0.011, 94), (0.085, 95)))
            Y = self.h(q[:, 0], q[:, 1])
            for p, gv, dm, ag, gu, dp, bl, y in zip(q, grove, damp, age, gully, deep, blown, Y):
                away = np.linalg.norm(p - cen)
                if gu < 0.335 or not free(p, (2.3 + 2.2 * max(0.0, ag - 0.35)) * (1.0 + 0.0030 * max(0.0, away - 120.0))):
                    continue
                # what a storm laid: gaps of two or three trees, and at their edge what it broke off or killed
                if bl < 0.345 and min(np.hypot(*(p - a)), np.hypot(*(p - b))) > 48.0:                # (not where a dam goes into its hill: there they hide its bare end)
                    continue
                y = float(y)
                r, hue = rng.random(), None
                if gv > 0.535 and y < 60 + 18 * rng.normal():          # a grove of those that lose their leaves, never one alone
                    kind = "grove" if r < 0.50 else "poplar" if r < 0.76 else "bare" if r < 0.88 else "lime"
                    h = {"grove": 9.0, "poplar": 14.0, "bare": 10.0, "lime": 9.5}[kind] * (0.7 + 0.75 * ag) * rng.uniform(0.75, 1.25)
                    tone = rng.uniform(0.40, 0.72)
                elif gv < 0.425 and dm > 0.42:                          # larches
                    kind, h, hue, tone = "spruce", 15.0 * (0.55 + 0.95 * ag) * rng.uniform(0.75, 1.2), 2.0 + rng.uniform(-0.6, 0.8), rng.uniform(0.6, 0.95)
                else:
                    edge = bl < 0.400
                    kind = "bare" if r < (0.14 if edge else 0.045) else "spruce"
                    h = 17.0 * (0.42 + 1.15 * ag) * rng.uniform(0.70, 1.24) * (1.40 if r > 0.955 else 1.0) * (0.62 if rng.random() < 0.22 else 1.0)
                    tone = rng.uniform(0.50, 0.80) + 0.40 * (dp - 0.5) + 0.22 * (dm - 0.5)
                    if kind == "spruce" and rng.random() < (0.30 if edge else 0.07):          # broken off (treecard.gdshader: a hue below -1.5)
                        hue = -2.0 + rng.uniform(-0.4, 0.4)
                    elif kind == "spruce":
                        hue = rng.uniform(-1, 1)
                c = dam.room(p, y)
                if c < h:
                    if c < 6.0:
                        continue
                    h = c
                card(kind, p, y, h, tone, hue)
                name = kind if hue is None or abs(hue) <= 1.0 else "larch" if hue > 0 else "broken"
                kinds_here[name] = kinds_here.get(name, 0) + 1
                n += 1
            print("on the hills of", spec["name"], n)
        print("kinds there", kinds_here)
        # undergrowth along the near walls' outside and the far bank's edge
        for _ in range(5200):
            x = rng.uniform(self.rx0 - 200, self.rx1 + 200)
            p = np.array([x, float(self.zc(x)) + self.half + abs(rng.normal(0, 3.0)) + 0.6])
            if rng.random() > 0.35 + 0.65 * (fb(p, 0.06, 61) > 0.46):
                continue
            card("shrub", p, float(self.h(p[0:1], p[1:2])[0]), rng.uniform(0.9, 2.8))
        for _ in range(1400):
            x = rng.choice([rng.uniform(self.rx1 - 2, self.rx1 + 200), rng.uniform(self.rx0 - 200, self.rx0 + 2)])
            p = np.array([x, float(self.zc(x)) - self.half - abs(rng.normal(0, 3.0)) - 0.6])
            card("shrub", p, float(self.h(p[0:1], p[1:2])[0]), rng.uniform(0.9, 2.6))
        far = no_lone(far, kinds)
        import hamlet
        far = [f for f in far if not hamlet.clear(f[0], f[2], f[3])]
        near = [q for q in near if not hamlet.clear(q["p"][0], q["p"][2], q["h"])]
        json.dump(near, open(os.path.join(GEO, "woods.json"), "w"))
        json.dump(far, open(os.path.join(GEO, "far.json"), "w"))
        print("woods", n_near, "models", len(far), "cards")


def main():
    L = Land()
    V, N, T, C = L.ground()
    L.save("land", [(V, N, V[:, [0, 2]].copy(), T, 0, C)], ["land"])
    L.sheet()
    m = Mesh()
    L.weir(m)
    for p, d, pose, coat in L.figures():
        figure(m, p, d, pose, coat)
    import hamlet
    hamlet.build(m, L)
    wires = []
    L.line(m, wires)
    a = m.arrays()
    slots = list(m.slots)
    parts = [(a["V"], a["N"], a["UV"], a["T"][a["slot"] == i], i, a["COL"]) for i in range(len(slots))]
    out = []
    for v, n, uv, t, i, c in parts:
        used, inv = np.unique(t, return_inverse=True)
        out.append((v[used], n[used], uv[used], inv.reshape(-1, 3), i, c[used]))
    for v, n, uv, t, sl, c in L.viaduct() + wires:
        if sl not in slots:
            slots.append(sl)
        out.append((v, n, uv, t, slots.index(sl), c))
    L.save("far", out, slots)
    L.ridges()
    L.trees()


if __name__ == "__main__":
    main()
