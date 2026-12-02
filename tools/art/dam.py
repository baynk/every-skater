"""The dams that stand beyond the walls: masonry, water that comes down its face, mist at its foot. None of it can be reached.

A dam is a curved wall of stone between two hills. Its crest is an arc in plan; from it the face goes down and out (u: metres outwards, level; y: height).
Part of the crest is the spillway: bays between piers that carry a road over on arches. The rest is wall.
  dam.py                 builds DAMS into work/art/geo/skin_dam.npz (+ dam.json), and their light and dirt into work/art/tex/dam_light.png
Vertices of the faces carry UV (metres along the crest, metres down the face) and UV2 (their texel in dam_light); everything else has UV2.x < 0 and its light in COLOR.
COLOR of a face: r how much water comes down here, g 1 on the apron, b which dam. COLOR of the rest: r sun that reaches it, g sky that reaches it, b tone, a 0 stone 0.5 roof 1 iron.
"""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from meshkit import Mesh
from world import WORK

GEO = os.path.join(WORK, "geo")
ATLAS = (2048, 1024)
SITE = (-52.0, 67.5, -59.0, 37.0)                                      # x, x, z, z: the place and its walls
RIVER = (37.0, 95.0)                                                   # z

# a, b: ends of the crest (x, z) as one sees it from downstream, left to right; sag: how far its middle lies upstream of the straight line; lip: height of the spillway's crest;
# foot: the water below; slope: metres out for every metre down; spill: share of the crest that spills (from, to); pitch: from pier to pier; road: the deck over the lip
DAMS = [
    # behind the gates: the pool at its foot is what the gates let in. In the evening sun all of it
    dict(name="intake", a=(91.0, -126.0), b=(124.0, -38.0), sag=12.0, lip=37.0, foot=4.5, slope=0.30, spill=(0.20, 0.80), pitch=10.4, road=5.6, towers=(0.5,), wet=(0.95, 0.35, 0.9, 0.2, 1.0), fall=((0.30, 260.0), (0.86, 120.0)), wide=330.0,
         eyes=((-38.0, 7.0, -37.0), (-20.0, 6.6, -28.0), (17.0, 4.4, -36.0), (38.0, 6.6, -42.0), (55.0, 2.6, -4.0), (62.0, 5.0, 6.0))),
    # across the river: the old works' long wall, looked at from the steps, the fish ladder, the forecourt and the levee, the sun along it
    dict(name="upper", a=(100.0, 235.0), b=(0.0, 396.0), sag=30.0, lip=58.0, foot=2.5, slope=0.55, spill=(0.13, 0.90), pitch=10.0, road=6.4, towers=(0.30, 0.72), fine=3.6, fore=(0.20, 0.03), run=(14.0, 5.0), wide=360.0, crest=8.0, low=0.36, fall=((0.80, 170.0), (0.45, 220.0)),
         wet=(1.0, 0.85, 0.0, 0.25, 0.0, 0.8, 1.0, 0.55, 0.0, 0.0, 0.35, 1.0, 0.7, 0.0, 0.9, 0.45),
         eyes=((-22.0, 7.0, -37.0), (-39.0, 7.0, -48.0), (-20.0, 2.6, -8.0), (0.0, 2.4, 14.0), (55.0, 5.0, -20.0))),
]


def arc(a, b, sag, n):
    """n points of the arc from a to b that bulges by `sag` away from the side one looks from (to the left of a->b is upstream), and their normals to the downstream side."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    c = b - a
    L = np.linalg.norm(c)
    d = c / L
    up = np.array([d[1], -d[0]])                                      # upstream
    t = np.linspace(0.0, 1.0, n)
    if abs(sag) < 1e-6:
        return a + c * t[:, None], np.tile(-up, (n, 1)), L
    R = (L * L / 4 + sag * sag) / (2 * sag)
    o = (a + b) / 2 - up * (R - sag)                                  # the arc's centre lies downstream
    half = np.arcsin(min(L / 2 / R, 1.0))
    ang = (t * 2 - 1) * half
    r = up[None] * np.cos(ang)[:, None] + d[None] * np.sin(ang)[:, None]
    return o + r * R, -r, 2 * half * R


def profile(H, slope, step=1.3, ogee=2.2, toe=4.5):
    """The face of the spillway from its lip to the water: (u, y below the lip) and the arc's length at each."""
    q = [(-1.0, -0.05), (0.0, 0.0)]
    # the crest bends over
    for k in range(1, 6):
        f = k / 5
        q.append((ogee * f * (0.35 + 0.65 * f) * 0.8, -ogee * f * f))
    u, y = q[-1]
    yt = -(H - toe)
    n = max(1, int(np.ceil((y - yt) / step)))
    for k in range(1, n + 1):
        f = k / n
        q.append((u + (y - yt) * f * slope, y + (yt - y) * f))
    u, y = q[-1]
    # and the foot runs out level
    for k in range(1, 6):
        f = k / 5
        q.append((u + toe * slope * f + toe * 0.9 * f * f, y - toe * (f - 0.10 * f * f) / 0.90))
    q = np.array(q)
    s = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))])
    return q, s - s[1]


class Dam:
    def __init__(self, spec):
        self.k = spec
        self.H = spec["lip"] - spec["foot"]
        _, _, self.L = arc(spec["a"], spec["b"], spec["sag"], 2)
        n = int(np.ceil(self.L / 1.4)) + 1
        self.s = np.linspace(0, self.L, n)
        self.P, self.N, _ = arc(spec["a"], spec["b"], spec["sag"], n)
        self.prof, self.down = profile(self.H, spec["slope"])
        s0, s1 = (np.array(spec["spill"]) * self.L).tolist()
        m = max(1, int(round((s1 - s0) / spec["pitch"])))
        self.piers = np.linspace(s0, s1, m + 1)
        self.yroad = spec["lip"] + spec["road"]

    def at(self, s, u, y):
        """A point: s along the crest, u out from it, height y."""
        s = np.asarray(s, float)
        p = np.stack([np.interp(s, self.s, self.P[:, k]) for k in (0, 1)], -1)
        n = np.stack([np.interp(s, self.s, self.N[:, k]) for k in (0, 1)], -1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        q = p + n * np.asarray(u, float)[..., None]
        return np.stack([q[..., 0], np.broadcast_to(np.asarray(y, float), q[..., 0].shape), q[..., 1]], -1)

    def frame(self, s):
        """(along, up, out) at s."""
        n = np.array([np.interp(s, self.s, self.N[:, k]) for k in (0, 1)])
        n /= np.linalg.norm(n)
        out = np.array([n[0], 0, n[1]])
        up = np.array([0, 1.0, 0])
        al = np.cross(up, out)
        return al, up, out

    def face(self):
        """(V, N, UV, T, COL): the face as one grid; where it does not spill it goes on up to the road."""
        k = self.k
        wet = np.zeros(len(self.s))
        for i in range(len(self.piers) - 1):
            a, b = self.piers[i] + 1.15, self.piers[i + 1] - 1.15
            wet = np.maximum(wet, np.clip((self.s - a) / 0.4 + 1, 0, 1) * np.clip((b - self.s) / 0.4 + 1, 0, 1) * k["wet"][i % len(k["wet"])])
        n, m = len(self.s), len(self.prof)
        u = np.tile(self.prof[:, 0], (n, 1))
        y = k["lip"] + np.tile(self.prof[:, 1], (n, 1))
        V = self.at(np.repeat(self.s[:, None], m, 1), u, y)
        ds, dt = np.gradient(V, axis=0), np.gradient(V, axis=1)
        N = np.cross(ds, dt)
        N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)
        out = np.stack([self.N[:, 0], np.zeros(n), self.N[:, 1]], -1)
        N *= np.sign((N * out[:, None]).sum(2, keepdims=True) + N[..., 1:2] + 1e-9)
        UV = np.dstack([np.repeat(self.s[:, None], m, 1), np.tile(self.down, (n, 1))])
        C = np.zeros((n, m, 4))
        C[..., 0] = wet[:, None]
        C[..., 3] = 1
        a = (np.arange(n - 1)[:, None] * m + np.arange(m - 1)[None]).ravel()
        T = np.concatenate([np.stack([a, a + 1, a + m], 1), np.stack([a + 1, a + m + 1, a + m], 1)])
        p = V.reshape(-1, 3)[T]
        g = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
        flip = (g * N.reshape(-1, 3)[T].mean(1)).sum(1) < 0
        T[flip] = T[flip][:, [0, 2, 1]]
        return V.reshape(-1, 3), N.reshape(-1, 3), UV.reshape(-1, 2), T, C.reshape(-1, 4)

    def stone(self):
        """Walls at both ends, piers, arches, road, parapets, towers: a Mesh in world slots' names; its light comes later."""
        k = self.k
        m = Mesh()
        lip, yr = k["lip"], self.yroad
        depth = 5.4                                                   # of road and piers
        # solid parts: from the lip's line up to the road, in pieces of some metres
        for s0, s1 in ((0.0, self.piers[0] + 1.1), (self.piers[-1] - 1.1, self.L)):
            q = np.linspace(s0, s1, max(2, int((s1 - s0) / 3.0) + 1))
            for a, b in zip(q[:-1], q[1:]):
                for y0, y1 in ((lip - 0.6, lip + 2.4), (lip + 2.4, yr)):
                    A, B = self.at(a, 0.05, y0), self.at(b, 0.05, y0)
                    C, D = self.at(b, 0.05, y1), self.at(a, 0.05, y1)
                    self.face_quad(m, A, B, C, D, s=(a, b), v=(lip - y0, lip - y1))
        # piers with noses that reach down the face
        for i, s in enumerate(self.piers):
            al, up, out = self.frame(s)
            end = i in (0, len(self.piers) - 1)
            w = 3.0 if end else 2.2
            reach = 2.6 if end else 1.5
            c = self.at(s, 0.0, 0)
            base = lip - (9.0 if end else 6.0)
            self.block(m, c + out * ((reach - depth) / 2) + up * ((yr + base) / 2), al, up, out, (w, yr - base, depth + reach), tone=0.45)
            # the nose: a half octagon, capped
            q = [(-w / 2, reach), (-w / 4, reach + 0.8), (w / 4, reach + 0.8), (w / 2, reach)]
            yc = lip + 2.2
            for a, b in zip(q[:-1], q[1:]):
                for y0, y1 in ((base - 1.2, (base + yc) / 2), ((base + yc) / 2, yc)):
                    self.face_quad(m, c + al * a[0] + out * a[1] + up * y0, c + al * b[0] + out * b[1] + up * y0, c + al * b[0] + out * b[1] + up * y1, c + al * a[0] + out * a[1] + up * y1, tone=0.5)
                tip = c + out * (reach - 0.1) + up * (yc + 1.0)
                self.tri(m, c + al * a[0] + out * a[1] + up * yc, c + al * b[0] + out * b[1] + up * yc, tip, tone=0.62)
        # arches between them
        rise0, crown = lip + 1.9, yr - 0.75
        for i in range(len(self.piers) - 1):
            a, b = self.piers[i] + 1.1, self.piers[i + 1] - 1.1
            nseg = 10
            f = np.linspace(-1, 1, nseg + 1)
            ya = rise0 + (crown - rise0) * np.sqrt(np.maximum(1 - f * f * 0.97, 0))
            sa = (a + b) / 2 + f * (b - a) / 2
            for j in range(nseg):
                for side, u in ((1, 0.35), (-1, 0.35 - depth)):
                    A, B = self.at(sa[j], u, ya[j]), self.at(sa[j + 1], u, ya[j + 1])
                    C, D = self.at(sa[j + 1], u, yr), self.at(sa[j], u, yr)
                    if side > 0:
                        self.face_quad(m, A, B, C, D, tone=0.5)
                        # the ring of stones round the opening stands proud and paler
                        E, F = self.at(sa[j], u + 0.14, ya[j]), self.at(sa[j + 1], u + 0.14, ya[j + 1])
                        G, H = self.at(sa[j + 1], u + 0.14, min(ya[j + 1] + 0.62, yr)), self.at(sa[j], u + 0.14, min(ya[j] + 0.62, yr))
                        self.face_quad(m, E, F, G, H, tone=0.66)
                    else:
                        self.face_quad(m, B, A, D, C, tone=0.5)
                A, B = self.at(sa[j], 0.49, ya[j]), self.at(sa[j + 1], 0.49, ya[j + 1])
                C, D = self.at(sa[j + 1], 0.35 - depth, ya[j + 1]), self.at(sa[j], 0.35 - depth, ya[j])
                self.face_quad(m, B, A, D, C, tone=0.45)
        # road: a string course, corbels under it, a parapet with a coping
        q = np.linspace(0, self.L, max(3, int(self.L / 2.6)))
        for a, b in zip(q[:-1], q[1:]):
            def band(u0, y0, y1, tone):
                self.face_quad(m, self.at(a, u0, y0), self.at(b, u0, y0), self.at(b, u0, y1), self.at(a, u0, y1), s=(a, b), v=(lip - y0, lip - y1), tone=tone)
                return u0

            def top(u0, u1, y, tone):
                self.face_quad(m, self.at(a, u1, y), self.at(b, u1, y), self.at(b, u0, y), self.at(a, u0, y), tone=tone)
            band(0.75, yr - 0.30, yr + 0.30, 0.68)                    # string course
            top(0.35, 0.75, yr + 0.30, 0.68)
            self.face_quad(m, self.at(a, 0.35, yr - 0.30), self.at(b, 0.35, yr - 0.30), self.at(b, 0.75, yr - 0.30), self.at(a, 0.75, yr - 0.30), tone=0.4)
            band(0.50, yr + 0.30, yr + 1.25, 0.55)                    # parapet
            band(0.64, yr + 1.25, yr + 1.50, 0.70)
            top(0.0, 0.64, yr + 1.50, 0.70)
            self.face_quad(m, self.at(b, 0.0, yr + 0.2), self.at(a, 0.0, yr + 0.2), self.at(a, 0.0, yr + 1.5), self.at(b, 0.0, yr + 1.5), tone=0.5)
            # the far parapet, seen over the road from above only
            self.face_quad(m, self.at(a, -depth + 0.6, yr + 0.2), self.at(b, -depth + 0.6, yr + 0.2), self.at(b, -depth + 0.6, yr + 1.5), self.at(a, -depth + 0.6, yr + 1.5), tone=0.5)
            top(-depth + 0.2, -depth + 0.6, yr + 1.5, 0.66)
            top(-depth + 0.6, 0.0, yr + 0.2, 0.35)
        for s in np.arange(1.0, self.L, 1.3):                         # corbels
            al, up, out = self.frame(s)
            c = self.at(s, 0.55, yr - 0.55)
            self.block(m, c, al, up, out, (0.42, 0.5, 0.40), tone=0.6, skip=("-z", "+y"))
        # lamps' posts along the road
        for s in self.piers:
            al, up, out = self.frame(s)
            p = self.at(s, 0.3, yr + 1.5)
            self.block(m, p + up * 1.5, al, up, out, (0.14, 3.0, 0.14), tone=0.2, kind=1.0)
            self.block(m, p + up * 3.2, al, up, out, (0.45, 0.5, 0.45), tone=0.25, kind=1.0)
        for f in k.get("towers", ()):
            self.tower(m, f * self.L)
        # stone houses where it meets the hills
        return m

    def tower(self, m, s):
        """A valve tower: it stands on the road's upstream side."""
        al, up, out = self.frame(s)
        yr = self.yroad
        W, Hh = 6.4, 8.6
        c = self.at(s, -2.9, 0)
        base, top = self.k["lip"] - 1.0, yr + Hh
        self.block(m, c + up * ((base + top) / 2), al, up, out, (W, top - base, W), tone=0.55)
        for y, w, h in ((yr + 0.6, W + 0.5, 0.5), (top - 0.35, W + 0.9, 0.7)):
            self.block(m, c + up * y, al, up, out, (w, h, w), tone=0.7)
        # windows: deep dark slots with a pale surround, three to a side on the two sides one sees
        for side, (x, z) in (((1), (al, out)), ((-1), (al, out))):
            pass
        for d, e in ((out, al), (al, -out), (-al, out)):
            for x in (-1.7, 0.0, 1.7):
                o = c + d * (W / 2 + 0.03) + e * x + up * (yr + 4.6)
                self.face_quad(m, o - e * 0.42 - up * 1.5, o + e * 0.42 - up * 1.5, o + e * 0.42 + up * 1.2, o - e * 0.42 + up * 1.2, tone=0.02, kind=0.0)
                self.block(m, o + up * 1.42, e, up, d, (1.2, 0.35, 0.2), tone=0.7)
        # the roof: four slopes, a finial
        r = W / 2 + 0.75
        tip = c + up * (top + 5.6)
        q = [c + al * a * r + out * b * r + up * top for a, b in ((-1, 1), (1, 1), (1, -1), (-1, -1))]
        for i in range(4):
            self.tri(m, q[i], q[(i + 1) % 4], tip, tone=0.4, kind=0.5)
        self.face_quad(m, q[3], q[2], q[1], q[0], tone=0.3)            # the eaves from below
        self.block(m, tip + up * 0.8, al, up, out, (0.16, 1.8, 0.16), tone=0.2, kind=1.0)

    # ---- pieces
    def face_quad(self, m, a, b, c, d, s=None, v=None, tone=0.5, kind=0.0):
        uv = None
        if s is not None:
            uv = [(s[0], v[0]), (s[1], v[0]), (s[1], v[1]), (s[0], v[1])]
        m.quad(a, b, c, d, "dam", (0, 0, tone, kind), uv=uv)

    def tri(self, m, a, b, c, tone=0.5, kind=0.0):
        a, b, c = (np.asarray(x, float) for x in (a, b, c))
        n = np.cross(b - a, c - a)
        n /= np.linalg.norm(n)
        w = np.linalg.norm(b - a)
        m.add([a, b, c], n, [(0, 0), (w, 0), (w / 2, -np.linalg.norm(c - (a + b) / 2))], [(0, 1, 2)], "dam", (0, 0, tone, kind))

    def block(self, m, c, ax, ay, az, size, tone=0.5, kind=0.0, skip=()):
        m.box(c, ax, ay, az, size, "dam", (0, 0, tone, kind), skip=skip)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def local(spec, x, z):
    """(along the crest from its middle, upstream of it) of places in plan."""
    a, b = np.asarray(spec["a"], float), np.asarray(spec["b"], float)
    L = np.linalg.norm(b - a)
    d = (b - a) / L
    up = np.array([d[1], -d[0]])
    c = (a + b) / 2
    return (x - c[0]) * d[0] + (z - c[1]) * d[1], (x - c[0]) * up[0] + (z - c[1]) * up[1], L


def shoulder(k, x, z):
    """(how much of the hill that a dam leans on stands at a place 0..1, how far upstream, how far outside its end)."""
    a, b, L = local(k, x, z)
    half = L / 2
    b = b - k["sag"] * (1 - np.clip(a / half, -1, 1) ** 2)            # the wall's own line
    out = np.abs(a) - half
    bank = z > RIVER[1] if k["a"][1] + k["b"][1] > RIVER[0] + RIVER[1] else z < RIVER[0]
    # it ends soon downstream: what stood before the wall's end would hide the wall
    fore, run = (np.where(a < 0, q[0], q[1]) if isinstance(q, tuple) else q for q in (k.get("fore", 0.35), k.get("run", 22.0)))          # (at either end its own: one that stands between the wall and the sun is short)
    w = bank * smooth(-fore * half - run - fore * np.clip(out, 0, 80), np.minimum(-5.0, -0.4 * run), b) * (1 - smooth(1.3 * half + 60, 2.6 * half + 160, np.abs(a))) * (1 - smooth(300, 520, b))
    # nor does it go on for ever beside the wall
    w = w * (1 - smooth(k.get("wide", 120.0) * 0.4, k.get("wide", 120.0), out))
    return smooth(-0.26 * half, 0.5, out) * w, w, b, out


def ground(h, x, z, specs=None):
    """The land h (heights at x, z) with the hills the dams stand between, and the valley floor below them. The place and the river stay as they are."""
    from ivy import fbm
    x, z, h = (np.asarray(q, float) for q in (x, z, h))
    was = h
    q = np.column_stack([np.ravel(x), np.ravel(z)])
    n1, n2, n3 = fbm(q, 0.021, 61).reshape(x.shape), fbm(q, 0.075, 62).reshape(x.shape), fbm(q, 0.0125, 67).reshape(x.shape)
    for k in (DAMS if specs is None else specs):
        full, w, b, out = shoulder(k, x, z)
        a, _, L = local(k, x, z)
        half = L / 2
        road = k["lip"] + k["road"]
        side = smooth(-0.26 * half, 0.5, out)
        # beside the wall the valley's side is as high as its road, and goes down from there, long and uneven, with spurs and gullies (fall: how much of its height, over how many metres; at either end)
        (s0, l0), (s1, l1) = k.get("fall", ((0.0, 100.0), (0.0, 100.0)))
        down = np.where(a < 0, s0 * smooth(10.0, l0, out), s1 * smooth(10.0, l1, out))
        hill = k["foot"] - 0.5 + (road + 4.0 - k["foot"]) * side * (1 - down) + k.get("crest", 24.0) * smooth(4, 110, out) * (1 - down)
        hill = hill + (16.0 * smooth(20, 160, b) + 26.0 * smooth(60, 320, b)) * side
        spur = 1 - np.abs(2 * n3 - 1) * 2.2
        hill = hill + ((n1 - 0.5) * 30.0 + (n2 - 0.5) * 11.0 + (spur - 0.5) * 20.0) * smooth(6.0, 46.0, out) * side
        hill = hill + (spur - 0.5) * 22.0 * smooth(50.0, 200.0, b) * side
        lake = (k["lip"] - 1.5) * (b > 6)
        t = np.where((b > 3) & (out < 0), np.maximum(hill, np.where(b > 6, lake, hill)), hill)
        h = h + np.maximum(t - h, 0) * w
        # nothing stands in front of the foot
        flat = smooth(-1.6 * half, -1.0 * half, b) * (1 - smooth(-2.0, 1.0, b)) * (1 - smooth(0.62 * half, 0.80 * half, np.abs(a)))
        h = h + np.minimum(k["foot"] - 0.4 - h, 0) * flat
    far = np.hypot(np.maximum(np.maximum(SITE[0] - x, x - SITE[1]), 0), np.maximum(np.maximum(SITE[2] - z, z - SITE[3]), 0))
    wet = np.maximum(np.maximum(RIVER[0] - z, z - RIVER[1]), 0)
    return was + (h - was) * smooth(4.0, 38.0, far) * smooth(2.0, 22.0, wet)


def wooded(p):
    """How much of a place (x, z) is the slope of a dam's hill, 0..1: those are dark with firs."""
    return max(float(smooth(0.03, 0.22, shoulder(k, np.array([p[0]]), np.array([p[1]]))[0][0])) for k in DAMS)


def cap(p, specs=None, low=0.18, margin=0.02):
    """How high (y) a tree at p (x, z) may reach so that the dams' falling water is seen from their eyes: from a sixth of their height up. Infinity where it is in nobody's way."""
    best = np.inf
    for k in (DAMS if specs is None else specs):
        a, b = np.asarray(k["a"], float), np.asarray(k["b"], float)
        y = k["foot"] + (k["lip"] - k["foot"]) * k.get("low", low)
        s0, s1 = k.get("spill", (0.0, 1.0))
        for e in k["eyes"]:
            o = np.array([e[0], e[2]])
            v = np.asarray(p, float) - o
            # where the line through p meets the wall's straight line
            d = b - a
            den = v[0] * d[1] - v[1] * d[0]
            if abs(den) < 1e-9:
                continue
            w = a - o
            t = (w[0] * d[1] - w[1] * d[0]) / den
            s = (w[0] * v[1] - w[1] * v[0]) / den
            if t <= 1.0 or s < s0 - margin or s > s1 + margin:
                continue
            best = min(best, e[1] + (y - e[1]) / t)
    return best


def room(p, y, specs=None, **kw):
    """How tall a tree at p (x, z), on ground at height y, may be: cap, but for where the land itself already stands in the way (then it may be as tall as it likes)."""
    c = cap(p, specs, **kw) - y
    return np.inf if c < 0 else c


def cards(spec, rng):
    """Where the mist stands: (x, y, z, half its size, its time, how thick)."""
    d = Dam(spec)
    out = []
    n = max(6, int((d.piers[-1] - d.piers[0]) / 7.5))
    for i in range(n):
        s = d.piers[0] + (d.piers[-1] - d.piers[0]) * (i + 0.5 + rng.uniform(-0.3, 0.3)) / n
        big = rng.uniform(0.75, 1.35)
        r = min(0.26 * d.H * big + 1.5, 15.0)
        p = d.at(s, d.prof[-1, 0] + rng.uniform(2.5, 8.0), spec["foot"] + r * 0.55)
        out.append((*p, r, rng.random(), rng.uniform(0.35, 0.60)))
        if i % 3 == 0:                                                # and some that has gone up
            q = d.at(s + rng.uniform(-6, 6), d.prof[-1, 0] + rng.uniform(5.0, 14.0), spec["foot"] + r * 1.7)
            out.append((*q, r * 1.5, rng.random(), rng.uniform(0.12, 0.22)))
    return out


def split(V, N, UV, T, C, most):
    """Triangles cut in halves along their longest side until no side is longer than `most` (light is held in their corners)."""
    V, N, UV, C = list(V), list(N), list(UV), list(C)
    T = [tuple(t) for t in T]
    out, mid = [], {}

    def half(i, j):
        key = (min(i, j), max(i, j))
        if key not in mid:
            mid[key] = len(V)
            V.append((V[i] + V[j]) / 2)
            n = N[i] + N[j]
            N.append(n / max(np.linalg.norm(n), 1e-9))
            UV.append((UV[i] + UV[j]) / 2)
            C.append((C[i] + C[j]) / 2)
        return mid[key]
    while T:
        t = T.pop()
        e = [np.linalg.norm(V[t[k]] - V[t[(k + 1) % 3]]) for k in range(3)]
        k = int(np.argmax(e))
        if e[k] <= most:
            out.append(t)
            continue
        i, j, l = t[k], t[(k + 1) % 3], t[(k + 2) % 3]
        h = half(i, j)
        T += [(i, h, l), (h, j, l)]
    return np.array(V), np.array(N), np.array(UV), np.array(out), np.array(C)


def hemisphere(n, seed=5):
    """n directions over the +y half space, more of them up (by the cosine)."""
    i = np.arange(n) + 0.5
    r = np.sqrt(i / n)
    a = np.pi * (1 + 5 ** 0.5) * i + seed
    return np.stack([r * np.cos(a), np.sqrt(np.maximum(1 - r * r, 0)), r * np.sin(a)], 1)


def turned(N, d):
    """Directions d (k, 3; y up) turned into the half spaces over the normals N (n, 3): (n, k, 3)."""
    N = np.asarray(N, float)
    t = np.where(np.abs(N[:, 1:2]) < 0.9, np.array([[0, 1.0, 0]]), np.array([[1.0, 0, 0]]))
    x = np.cross(t, N)
    x /= np.linalg.norm(x, axis=1, keepdims=True)
    z = np.cross(x, N)
    return x[:, None] * d[None, :, :1] + N[:, None] * d[None, :, 1:2] + z[:, None] * d[None, :, 2:]


def light_at(R, P, N, sun, rays=48, spread=0.02):
    """(sun that reaches a point 0..1, share of an even sky it sees 0..1)."""
    O = P + N * 0.06
    rng = np.random.default_rng(2)
    s = np.zeros(len(P))
    for k in range(4):
        d = sun + rng.normal(0, spread, 3)
        d /= np.linalg.norm(d)
        _, i = R.cast(O, np.tile(d, (len(P), 1)), 400.0)
        s += (i < 0) * 0.25
    s *= (N @ sun > 0)
    D = turned(N, hemisphere(rays))
    up = D[..., 1] > 0
    a = np.zeros(len(P))
    for k in range(rays):
        _, i = R.cast(O, D[:, k], 120.0)
        a += np.where(up[:, k], i < 0, 0.35)                           # what looks down sees ground and water, a third as bright
    return s, a / rays


def main(which=None):
    import cv2
    from rays import Rays
    from land import Land
    sun = np.array(json.load(open(os.path.join(WORK, "sky", "sky.json")))["dir"])
    land = Land()
    gv, gn, gt, _ = land.ground()
    parts, info, atlas = [], [], np.zeros((ATLAS[1], ATLAS[0], 4), np.float32)
    row = 0
    for k, spec in enumerate(DAMS):
        d = Dam(spec)
        fv, fn, fuv, ft, fc = d.face()
        m = d.stone().arrays()
        v, n, uv, t, c = split(m["V"], m["N"], m["UV"], m["T"], m["COL"], spec.get("fine", 2.6))
        near = np.linalg.norm(gv[:, [0, 2]] - d.P.mean(0), axis=1) < d.L * 1.6 + 60
        keep = near[gt].all(1)
        R = Rays(np.vstack([fv, v, gv]), np.vstack([ft, t + len(fv), gt[keep] + len(fv) + len(v)]))
        s, a = light_at(R, v, n, sun, 32)
        c = c.copy()
        c[:, 0], c[:, 1] = s, a
        # the face: its own piece of the atlas, a texel every 0.12 m or so
        w = ATLAS[0]
        h = min(int(round(w * (d.down[-1] + 1) / d.L)), ATLAS[1] // len(DAMS) - 2)
        S, Q = np.meshgrid((np.arange(w) + 0.5) / w * d.L, (np.arange(h) + 0.5) / h * (d.down[-1] - d.down[0]) + d.down[0])
        uu, yy = np.interp(Q, d.down, d.prof[:, 0]), np.interp(Q, d.down, d.prof[:, 1]) + spec["lip"]
        P = d.at(S, uu, yy)
        ga, gb = np.gradient(P, axis=1), np.gradient(P, axis=0)
        nn = np.cross(ga, gb)
        nn /= np.maximum(np.linalg.norm(nn, axis=2, keepdims=True), 1e-9)
        out = np.stack([np.interp(S[0], d.s, d.N[:, 0]), np.zeros(w), np.interp(S[0], d.s, d.N[:, 1])], -1)
        nn *= np.sign((nn * out[None]).sum(2, keepdims=True) + nn[..., 1:2] + 1e-9)
        q = P[::2, ::2].reshape(-1, 3), nn[::2, ::2].reshape(-1, 3)
        s2, a2 = light_at(R, q[0], q[1], sun, 48)
        up = lambda f: cv2.resize(f.reshape(P[::2, ::2].shape[:2]).astype(np.float32), (w, h), interpolation=cv2.INTER_LINEAR)
        s2, a2 = cv2.GaussianBlur(up(s2), (0, 0), 0.8), cv2.GaussianBlur(up(a2), (0, 0), 2.0)
        dirt, moss = weather(d, S, Q)
        atlas[row:row + h, :, 0], atlas[row:row + h, :, 1], atlas[row:row + h, :, 2], atlas[row:row + h, :, 3] = s2, a2, dirt, moss
        u2 = np.column_stack([fuv[:, 0] / d.L, (row + 0.5 + (fuv[:, 1] - d.down[0]) / (d.down[-1] - d.down[0]) * (h - 1)) / ATLAS[1]])
        u2[:, 0] = np.clip(u2[:, 0], 0.5 / w, 1 - 0.5 / w)
        fc = fc.copy()
        fc[:, 2] = k
        parts.append((fv, fn, fuv, u2, ft, fc))
        parts.append((v, n, uv, np.full((len(v), 2), -1.0), t, c))
        info.append(dict(name=spec["name"], foot=float(spec["foot"]), lip=float(spec["lip"]), length=float(d.L), triangles=int(len(ft) + len(t)),
                         toe=d.at(d.s, np.full(len(d.s), d.prof[-1, 0]), spec["foot"])[:: max(1, len(d.s) // 24)].round(2).tolist(), spill=[float(d.piers[0] / d.L), float(d.piers[-1] / d.L)]))
        row += h + 2
        print(spec["name"], "length %.0f, face %.0f m, %d triangles, sun on %.0f %% of the face" % (d.L, d.down[-1], info[-1]["triangles"], 100 * s2.mean()))
    rng = np.random.default_rng(12)
    cs = [c for s in DAMS for c in cards(s, rng)]
    import hamlet
    import land
    cs += hamlet.smoke(land.Land(), np.random.default_rng(62))
    q = np.array([(-1, -1), (1, -1), (1, 1), (-1, 1)], float)
    mv = np.repeat(np.array([c[:3] for c in cs]), 4, 0)
    mc = np.repeat(np.array([(c[3] / 40.0, c[4], c[5], 1.0) for c in cs]), 4, 0)
    mt = (np.arange(len(cs))[:, None, None] * 4 + np.array([(0, 1, 2), (0, 2, 3)])[None]).reshape(-1, 3)
    parts.append((mv, np.tile([0, 1.0, 0], (len(mv), 1)), np.tile(q, (len(cs), 1)), np.full((len(mv), 2), -1.0), mt, mc))
    slot = np.concatenate([np.full(len(p[4]), int(i == len(parts) - 1)) for i, p in enumerate(parts)])
    V = np.vstack([p[0] for p in parts])
    off = np.cumsum([0] + [len(p[0]) for p in parts])
    np.savez(os.path.join(GEO, "skin_dam.npz"), V=V, N=np.vstack([p[1] for p in parts]), UV=np.vstack([p[2] for p in parts]), UV2=np.vstack([p[3] for p in parts]),
             T=np.vstack([p[4] + o for p, o in zip(parts, off)]), slot=slot, COL=np.vstack([p[5] for p in parts]), slots=np.array(["x_dam", "x_mist"]))
    json.dump(info, open(os.path.join(GEO, "dam.json"), "w"), indent=1)
    im = (np.clip(atlas, 0, 1) * 255 + 0.5).astype(np.uint8)
    cv2.imwrite(os.path.join(WORK, "tex", "dam_light.png"), cv2.cvtColor(im, cv2.COLOR_RGBA2BGRA))


def weather(d, S, Q):
    """Dirt (dark streaks, lime) and moss of a face, 0..1: from what runs down it."""
    from ivy import fbm
    p = np.column_stack([S.ravel(), Q.ravel()])
    run = fbm(p * [1.0, 0.06], 0.55, 71).reshape(S.shape)
    fine = fbm(p * [1.0, 0.10], 1.9, 72).reshape(S.shape)
    big = fbm(p, 0.05, 73).reshape(S.shape)
    beside = np.min(np.abs(S[..., None] - d.piers[None, None]), axis=2)
    by_pier = np.exp(-(beside / 1.6) ** 2)
    dirt = np.clip(0.55 * np.clip((run - 0.46) * 4, 0, 1) + 0.35 * np.clip((fine - 0.5) * 4, 0, 1) + 0.35 * by_pier * np.clip(Q / 4, 0, 1) + (big - 0.5) * 0.6, 0, 1)
    foot = np.clip((Q - d.down[-1] + 14) / 14, 0, 1)
    in_spill = (S > d.piers[0]) & (S < d.piers[-1])
    moss = np.clip((big - 0.42) * 2.2 + foot * 0.5 + by_pier * 0.35 * in_spill - 0.15, 0, 1) * np.clip(0.4 + run, 0, 1)
    return dirt.astype(np.float32), moss.astype(np.float32)


if __name__ == "__main__":
    main()
