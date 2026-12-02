"""What stands about the place: pallets, drums, baulks, a hut, a van, barriers, pipes, crates, bins, a cabinet. The level makes each one a solid box or cylinder
(material slot `prop`) and lists it in meta.json under `props`; here a thing of that size is built in its place, so nothing is drawn that is not solid and nothing
is solid that is not drawn. A thing that moves in the level moves here.

meta.json: {"name", "kind", "shape": "box" | "cyl", "pos": [x, y, z] (middle of its foot), "yaw": degrees, "size": [w, h, d], "axis": "x" | "z" for a cylinder that lies}
Writes work/art/geo/extra_things.npz (solid: in the bakes too) and skin_things.npz (what is stencilled on them).
  .venv/bin/python -W ignore tools/art/things.py [--list FILE.json]          FILE: another list of props (a trial)

Local frame: x to the right, y up, z to the front, the middle of the foot at 0. Boxes' corners may be cut by a few millimetres, nothing stands out.
"""
import json
import os
import sys
import zlib

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from meshkit import Mesh, clip_convex
from paintwork import PAINT, ragged
from world import LEVEL, ROOT, WORK

UP = np.array([0.0, 1.0, 0.0])
X, Z = np.array([1.0, 0, 0]), np.array([0, 0, 1.0])
# where one plank ends and the next begins in the timber set (metres across a tile of 2 m)
GAPS = np.array([0.121, 0.335, 0.559, 0.787, 1.009, 1.231, 1.457, 1.683, 1.901])
INSIDE = 0.015                                                    # so far from a gap a board may begin

# what there is, in the size it was asked for (w, h, d); faces: what is stood on or ground; over: what may stand over it, out of reach
CATALOGUE = [
    dict(name="Pallets", kind="pallets", size=(1.20, 0.43, 0.80), faces=["+y"], most=3500),
    dict(name="Yard Drum", kind="drums", shape="cyl", size=(0.58, 0.88, 0.58), most=1700),
    dict(name="Cable Drum", kind="cable_drum", shape="cyl", axis="x", size=(1.00, 1.80, 1.80), most=2600),
    dict(name="Timber Stack", kind="timber", size=(1.10, 0.70, 3.60), faces=["+y"], most=1500),
    dict(name="Works Hut", kind="hut", size=(2.40, 2.60, 4.00), over=1.0, most=7000),
    dict(name="Barrier", kind="barrier", size=(2.00, 0.82, 0.60), faces=["+y"], most=600),
    dict(name="Pipe", kind="pipes", shape="cyl", axis="x", size=(1.80, 1.00, 1.00), most=1500),
    dict(name="Stoplogs", kind="stoplogs", size=(0.60, 0.50, 3.00), faces=["+y"], most=1500),
    dict(name="Bin", kind="bin", shape="cyl", size=(0.50, 0.80, 0.50), most=1900),
    dict(name="Works Van", kind="van", size=(4.60, 2.10, 1.90), most=5000),
    dict(name="Crates", kind="crates", size=(1.80, 0.43, 0.90), faces=["+y"], most=1600),
    dict(name="Switch Cabinet", kind="cabinet", size=(1.20, 1.60, 0.45), most=900),
]


def albedo(slot, cache={}):
    """Mean colour of a slot, for paint that multiplies it."""
    if not cache:
        cache.update(json.load(open(os.path.join(WORK, "geo", "albedo.json"))))
    return np.array(cache.get(slot, OWN.get(slot, [0.17, 0.17, 0.16]))[:3])


# slots that are newer than the last list of albedos
OWN = {"board": [0.20, 0.165, 0.12], "board_new": [0.25, 0.165, 0.085], "board_dark": [0.06, 0.045, 0.03], "board_red": [0.14, 0.028, 0.02], "board_green": [0.05, 0.10, 0.065], "board_cream": [0.40, 0.35, 0.24],
       "steel_works": [0.086, 0.165, 0.17], "steel_red": [0.19, 0.03, 0.02], "sheet_red": [0.10, 0.03, 0.02], "steel_yellow": [0.345, 0.19, 0.031], "steel_cream": [0.45, 0.40, 0.27], "precast": [0.20, 0.195, 0.18],
       "pylon": [0.26, 0.24, 0.21], "glass_dark": [0.02, 0.02, 0.02]}


class Marks:
    """Stencils and painted lines on flat faces: the same meshes as the place's own (game/art/shaders/mark.gdshader)."""

    def __init__(self):
        self.V, self.N, self.UV, self.UV2, self.C, self.T = [], [], [], [], [], []
        self.n = 0
        self.meta = json.load(open(os.path.join(WORK, "geo", "letters.json")))

    def quad(self, p, right, up, rect, uv, paint, slot, wear, uv2):
        x0, y0, x1, y1 = rect
        c = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
        f = np.clip(np.array(PAINT[paint]) / np.maximum(albedo(slot), 0.01), 0.04, 3.9) / 4
        self.V.append(np.array([p + right * a + up * b for a, b in c]))
        self.N.append(np.repeat(np.cross(right, up)[None], 4, 0))
        self.UV.append(np.array([uv(a, b) for a, b in c]))
        self.UV2.append(np.array(c) + uv2)
        self.C.append(np.repeat(np.r_[f, np.clip(wear, 0, 1)][None], 4, 0))
        self.T.append(np.array([(0, 1, 2), (0, 2, 3)]) + self.n)
        self.n += 4

    def text(self, p, right, up, text, cap, paint, slot, wear=0.35, track=0.07, stencil=True, rng=None, width=None):
        """A word with its middle at p; width: made smaller until it goes in."""
        p, right, up = (np.asarray(a, float) for a in (p, right, up))
        adv = lambda c: 0.36 if c == " " else self.meta[c]["adv"] + track
        w = sum(adv(c) for c in text) - track
        if width and w * cap > width:
            cap = width / w
        x = -w * cap / 2
        o = rng.uniform(0, 7, 2) if rng is not None else np.zeros(2)
        for c in text:
            if c != " ":
                self.glyph(p + right * (x + self.meta[c]["adv"] * cap / 2), right, up, c, cap, paint, slot, wear, 10.0 if stencil else 0.0, o + [x, 0])
            x += adv(c) * cap
        return cap

    def glyph(self, p, right, up, name, cap, paint, slot, wear=0.35, add=0.0, o=0.0):
        m = self.meta[name]
        x0, x1, y0, y1 = (v * cap for v in m["ink"])
        g = 0.04 * cap
        u0, v0, u1, v1 = m["uv"]
        bw, bh = m["box"][0] * cap, m["box"][1] * cap
        self.quad(np.asarray(p, float), np.asarray(right, float), np.asarray(up, float), (x0 - g, y0 - g, x1 + g, y1 + g),
                  lambda a, b: ((u0 + u1) / 2 + a * (u1 - u0) / bw + add, (v0 + v1) / 2 - b * (v1 - v0) / bh), paint, slot, wear, o)

    def stripe(self, p, right, up, length, width, paint, slot, wear=0.3, rng=None):
        amp, hw = ragged(width)
        self.quad(np.asarray(p, float), np.asarray(right, float), np.asarray(up, float), (-length / 2, -hw, length / 2, hw), lambda a, b: (amp - 2.0, b / (width / 2)), paint, slot, wear,
                  rng.uniform(0, 7, 2) if rng is not None else 0.0)

    def arrays(self):
        z = lambda l, k: np.vstack(l) if l else np.zeros((0, k))
        T = np.vstack(self.T) if self.T else np.zeros((0, 3), int)
        return dict(V=z(self.V, 3), N=z(self.N, 3), UV=z(self.UV, 2), UV2=z(self.UV2, 2), T=T, slot=np.zeros(len(T), int), COL=z(self.C, 4), slots=np.array(["x_mark"]))


class Thing:
    def __init__(self, size, rng, name=""):
        self.w, self.h, self.d = (float(v) for v in size)
        self.x, self.z = self.w / 2, self.d / 2
        self.M, self.K, self.rng, self.name = Mesh(), Marks(), rng, name

    def col(self, edge=0.0, wax=0.0):
        return (edge, wax, 0.0, float(self.rng.random()))

    def box(self, lo, hi, slot, bevel=0.0, skip=(), col=None):
        lo, hi = np.asarray(lo, float), np.asarray(hi, float)
        self.M.box((lo + hi) / 2, X, UP, Z, hi - lo, slot, col or self.col(), skip, bevel)

    def plank(self, width):
        """Where a board's width lies in the timber set: (u at its edge, metres of the set to a metre of the board)."""
        k = int(self.rng.integers(0, len(GAPS) - 1))
        a, b = GAPS[k] + INSIDE, GAPS[k + 1] - INSIDE
        if width <= b - a:
            return a + self.rng.random() * (b - a - width), 1.0
        return a, (b - a) / width

    def board(self, lo, hi, slot, along=None, bevel=0.0, skip=(), wax=0.0, ends=None):
        """A sawn piece of wood: one plank of the timber set to every face, the grain along it. ends: another slot for its two ends (painted)."""
        lo, hi = np.asarray(lo, float), np.asarray(hi, float)
        along = int(np.argmax(hi - lo)) if along is None else along
        c, h = (lo + hi) / 2, (hi - lo) / 2
        A = np.eye(3)
        b = min(bevel, h.min() * 0.9)
        col = self.col()
        v0 = float(self.rng.uniform(0, 2.0))

        def face(q, i, j, k, slot, col):
            q = np.array(q)
            if i == along:
                across, run = j, k
            else:
                across, run = (k, along) if j == along else (j, along)
            u0, s = self.plank(2 * h[across])
            uv = np.column_stack([u0 + (q[:, across] - lo[across]) * s, (q[:, run] - lo[run]) + v0])
            # the set's u must run so that the face is not mirrored: that does not show on wood
            self.M.quad(*q, slot, col, uv=uv)
        for i, n in enumerate("xyz"):
            j, k = (i + 1) % 3, (i + 2) % 3
            for s in (1, -1):
                if ("+" if s > 0 else "-") + n in skip:
                    continue
                o = c + A[i] * h[i] * s
                u, v = A[j] * (h[j] - b), A[k] * (h[k] - b)
                q = [o - u - v, o + u - v, o + u + v, o - u + v]
                if s < 0:
                    q = [q[1], q[0], q[3], q[2]]
                face(q, i, j, k, ends if (ends and i == along) else slot, col)
        if b > 0:
            for i in range(3):
                j, k = (i + 1) % 3, (i + 2) % 3
                for sj in (1, -1):
                    for sk in (1, -1):
                        p0 = c + A[j] * h[j] * sj + A[k] * (h[k] - b) * sk
                        p1 = c + A[j] * (h[j] - b) * sj + A[k] * h[k] * sk
                        e = A[i] * (h[i] - b)
                        q = np.array([p0 - e, p0 + e, p1 + e, p1 - e])
                        n = A[j] * sj + A[k] * sk
                        if np.dot(np.cross(q[1] - q[0], q[3] - q[0]), n) < 0:
                            q = q[::-1]
                        u0, _ = self.plank(0.01)
                        uv = np.column_stack([u0 + np.array([0, 0, 1, 1]) * b, q[:, i] - lo[i] + v0])
                        self.M.quad(*q, slot, (1.0, wax if n[1] > 0 and i == along else 0.0, 0, col[3]), uv=uv)

    def rbox(self, lo, hi, r, slot, seg=2, skip=(), worn=0.35):
        """A box with rolled edges, as sheet is pressed: smooth normals round them."""
        lo, hi = np.asarray(lo, float), np.asarray(hi, float)
        c, h = (lo + hi) / 2, (hi - lo) / 2
        r = min(r, h.min() * 0.95)
        inner = h - r
        a = r * np.tan(np.radians(np.linspace(45, 0, seg + 1)))
        col, A = self.col(), np.eye(3)
        for i, n in enumerate("xyz"):
            j, k = (i + 1) % 3, (i + 2) % 3
            gj = np.concatenate([-inner[j] - a, inner[j] + a[::-1]])
            gk = np.concatenate([-inner[k] - a, inner[k] + a[::-1]])
            for s in (1, -1):
                if ("+" if s > 0 else "-") + n in skip:
                    continue
                P = np.array([[A[i] * h[i] * s + A[j] * u + A[k] * v for v in gk] for u in gj])
                In = np.clip(P, -inner, inner)
                N = P - In
                N /= np.linalg.norm(N, axis=2, keepdims=True)
                Q = c + In + N * r
                for x in range(len(gj) - 1):
                    for y in range(len(gk) - 1):
                        ix = [(x, y), (x + 1, y), (x + 1, y + 1), (x, y + 1)]
                        if s < 0:
                            ix = ix[::-1]
                        flat = x == seg and y == seg
                        self.M.add([Q[e] for e in ix], [N[e] for e in ix], [(gj[e[0]] + h[j], h[k] - gk[e[1]]) for e in ix], [(0, 1, 2), (0, 2, 3)], slot,
                                   (0.0 if flat else worn, 0, 0, col[3]))

    def disc(self, c, axis, up, r, slot, sides=24, col=None, hole=0.0):
        """A flat disc (or ring) that looks along axis, its set laid flat on it."""
        c, axis, up = (np.asarray(a, float) for a in (c, axis, up))
        u = np.cross(up, axis)
        a = np.linspace(0, 2 * np.pi, sides + 1)[:-1]
        ring = np.cos(a)[:, None] * u + np.sin(a)[:, None] * up
        uv = np.column_stack([np.cos(a), -np.sin(a)])
        if hole <= 0:
            self.M.add(np.vstack([c, c + ring * r]), axis, np.vstack([[0, 0], uv * r]), [(0, 1 + i, 1 + (i + 1) % sides) for i in range(sides)], slot, col or self.col())
        else:
            T = [(i, (i + 1) % sides, sides + (i + 1) % sides) for i in range(sides)] + [(i, sides + (i + 1) % sides, sides + i) for i in range(sides)]
            self.M.add(np.vstack([c + ring * hole, c + ring * r]), axis, np.vstack([uv * hole, uv * r]), [(a_, c_, b_) for a_, b_, c_ in T], slot, col or self.col())

    def boarded(self, c, axis, up, r, slot, turn=20.0, width=0.19, gap=0.005, sides=48, thick=0.02):
        """A round end made of boards: the boards, with the gaps between them dark."""
        c, axis, up = (np.asarray(a, float) for a in (c, axis, up))
        side = np.cross(up, axis)
        t = np.radians(turn)
        e, f = side * np.cos(t) + up * np.sin(t), up * np.cos(t) - side * np.sin(t)      # across the boards, along them
        n = int(np.ceil(2 * r / width))
        w = 2 * r / n
        a = np.linspace(0, 2 * np.pi, sides + 1)[:-1]
        ring = [(np.cos(v) * r, np.sin(v) * r) for v in a]
        self.disc(c - axis * thick, axis, up, r * 0.999, "dark_gap", 24)
        for i in range(n):
            x0, x1 = -r + i * w + gap / 2, -r + (i + 1) * w - gap / 2
            p = clip_convex(clip_convex(ring, -1, 0, -x0), 1, 0, x1)
            if len(p) < 3:
                continue
            p = np.array(p)
            u0, s = self.plank(x1 - x0)
            uv = np.column_stack([u0 + (p[:, 0] - x0) * s, -p[:, 1] + self.rng.uniform(0, 2)])
            m = -axis * self.rng.uniform(0, 0.003)
            col = self.col()
            self.M.add(c + m + p[:, :1] * e + p[:, 1:] * f, axis, uv, [(0, k, k + 1) for k in range(1, len(p) - 1)], slot, col)
            # the side of a board, seen through the gap
            for xs, sg in ((x0, -1), (x1, 1)):
                y = np.sqrt(max(r * r - xs * xs, 0.0))
                b0, b1 = c + m + e * xs - f * y, c + m + e * xs + f * y
                q = [b0, b0 - axis * thick * 0.8, b1 - axis * thick * 0.8, b1] if sg < 0 else [b1, b1 - axis * thick * 0.8, b0 - axis * thick * 0.8, b0]
                if y > 0.02:
                    nn = np.cross(np.subtract(q[1], q[0]), np.subtract(q[3], q[0]))
                    if nn @ (e * sg) < 0:
                        q = q[::-1]
                    self.M.quad(*q, "board_dark", col, uv=[(u0, 0), (u0 + thick, 0), (u0 + thick, 2 * y), (u0, 2 * y)])

    def lathe(self, base, axis, prof, slot, sides=24, col=None, smooth=40.0):
        self.M.lathe(base, axis, prof, slot, sides, col or self.col(), smooth=smooth)

    def bolt(self, p, axis, r=0.016, h=0.010, slot="iron"):
        p, axis = np.asarray(p, float), np.asarray(axis, float)
        u = UP if abs(axis[1]) < 0.9 else Z
        self.M.lathe(p, axis, [(r, 0), (r, h)], slot, 6, self.col(0.4), up=np.cross(u, axis), smooth=10)
        self.disc(p + axis * h, axis, u, r, slot, 6, self.col(0.4))

    def pane(self, lo, hi, axis, bars=(1, 1), frame=0.045, deep=0.02, slot="board", glass="glass_dark", bar=0.022):
        """A window flat in a wall: frame, bars and glass; lo, hi: its outline (the same on the axis it looks along), axis: which way it looks ("+x"...)."""
        i = "xyz".index(axis[1])
        s = 1 if axis[0] == "+" else -1
        n = np.eye(3)[i] * s
        j = 2 if i == 0 else 0
        lo, hi = np.asarray(lo, float), np.asarray(hi, float)
        at = lo[i]

        def piece(a0, a1, y0, y1, d0, d1, sl):
            p, q = np.zeros(3), np.zeros(3)
            p[j], q[j], p[1], q[1] = a0, a1, y0, y1
            p[i], q[i] = sorted((at + s * d0, at + s * d1))
            back = ("-" if s > 0 else "+") + "xyz"[i]
            (self.board if sl.startswith("board") else self.box)(p, q, sl, skip=(back,)) if sl != glass else self.box(p, q, sl, skip=tuple(f for f in ("+x", "-x", "+y", "-y", "+z", "-z") if f != axis))
        a0, a1, y0, y1 = lo[j], hi[j], lo[1], hi[1]
        piece(a0, a1, y0, y0 + frame, -deep, 0, slot)
        piece(a0, a1, y1 - frame, y1, -deep, 0, slot)
        piece(a0, a0 + frame, y0 + frame, y1 - frame, -deep, 0, slot)
        piece(a1 - frame, a1, y0 + frame, y1 - frame, -deep, 0, slot)
        nx, ny = bars
        for k in range(1, nx):
            c = a0 + frame + (a1 - a0 - 2 * frame) * k / nx
            piece(c - bar / 2, c + bar / 2, y0 + frame, y1 - frame, -deep, -0.004, slot)
        for k in range(1, ny):
            c = y0 + frame + (y1 - y0 - 2 * frame) * k / ny
            piece(a0 + frame, a1 - frame, c - bar / 2, c + bar / 2, -deep, -0.005, slot)
        piece(a0 + frame, a1 - frame, y0 + frame, y1 - frame, -deep - 0.001, -deep + 0.001, glass)


# ---- the things

def pallets(t):
    n = max(1, int(round(t.h / 0.144)))
    ph = t.h / n
    turn = t.d > t.w                                              # boards lie along the longer side
    L, B = (t.d, t.w) if turn else (t.w, t.d)

    def at(a0, a1, y0, y1, c0, c1, slot, along):
        lo, hi = ((c0, y0, a0), (c1, y1, a1)) if turn else ((a0, y0, c0), (a1, y1, c1))
        t.board(lo, hi, slot, {"a": 2 if turn else 0, "c": 0 if turn else 2, "y": 1}[along])
    for i in range(n):
        y = i * ph
        sa, sc = (0.0, 0.0) if i == 0 else t.rng.uniform(-0.006, 0.006, 2)
        l, b = L / 2 - 0.006, B / 2 - 0.006
        if i == 0:
            l, b = L / 2, B / 2
        th = 0.0245 * ph / 0.144                                      # the openings in its sides are under 10 cm high: solid, and nothing of it 5 cm off
        slot = "board"
        top = np.array([0.150, 0.118, 0.150, 0.118, 0.150]) * B / 0.8
        gap = (2 * b - top.sum()) / 4
        c = -b
        for k, w in enumerate(top):
            e = 0.0 if i == n - 1 and k in (0, 4) else t.rng.uniform(0, 0.006)
            at(-l + sa + e, l + sa - e, y + ph - th - 0.0002, y + ph, c + sc, c + w + sc, slot, "a")
            c += w + gap
        for a in (-l, -0.0725, l - 0.145):
            at(a + sa, a + 0.145 + sa, y + ph - 2 * th, y + ph - th - 0.0004, -b + sc + 0.001, b + sc - 0.001, slot, "c")
            for k, w in ((-b, 0.10), (-0.0725, 0.145), (b - 0.10, 0.10)):
                at(a + sa + 0.001, a + 0.144 + sa, y + th, y + ph - 2 * th - 0.0002, k + sc + 0.0005, k + w + sc - 0.0005, slot, "y")
        for k, w in ((-b, 0.10), (-0.0725, 0.145), (b - 0.10, 0.10)):
            at(-l + sa + 0.0005, l + sa - 0.0005, y, y + th - 0.0002, k + sc + 0.0003, k + w + sc - 0.0003, slot, "a")


def drum(t, slot=None):
    R, H = t.w / 2, t.h
    if slot is None:
        slot = ["steel_works", "steel_red", "steel_works", "steel_brown", "steel_yellow", "steel_dark"][number(t.name, 6)]
    b = R - 0.009
    P = [(R - 0.014, 0.0), (R - 0.002, 0.002), (R, 0.012), (R - 0.002, 0.022), (b, 0.030)]
    for f in (0.335, 0.665):
        y = H * f
        P += [(b, y - 0.026), (b + 0.004, y - 0.016), (R, y - 0.004), (R, y + 0.004), (b + 0.004, y + 0.016), (b, y + 0.026)]
    P += [(b, H - 0.030), (R - 0.002, H - 0.022), (R, H - 0.012), (R - 0.002, H - 0.002), (R - 0.006, H), (R - 0.012, H - 0.002), (R - 0.016, H - 0.014)]
    t.lathe((0, 0, 0), UP, P, slot, 32, smooth=50)
    t.disc((0, H - 0.014, 0), UP, Z, R - 0.0155, slot, 32)
    a = t.rng.uniform(0, 6.28)
    for r, rr, s in ((0.66, 0.036, 1), (0.66, 0.018, -1)):
        p = np.array([np.cos(a) * R * r * s, H - 0.014, np.sin(a) * R * r * s])
        t.lathe(p, UP, [(rr, 0), (rr, 0.006), (rr * 0.8, 0.010)], "pylon", 12, smooth=20)
        t.disc(p + UP * 0.010, UP, Z, rr * 0.8, "pylon", 12)


def number(name, n):
    """A thing's own number: what it ends in, or something that stays the same for the name."""
    last = name.split()[-1] if name.split() else ""
    words = {"One": 1, "Two": 2, "Three": 3, "Four": 4, "Five": 5, "Six": 6}
    k = words.get(last, int(last) if last.isdigit() else zlib.crc32(name.encode()))
    return (k - 1) % n if last in words or last.isdigit() else k % n


def cable_drum(t):
    L, R = t.w, t.h / 2
    c = np.array([0, R, 0])
    n = 44
    r = R - 0.0015
    for k in range(n):
        a0, a1 = 2 * np.pi * (k + 0.5) / n, 2 * np.pi * (k + 1.5) / n
        g = 0.004 / r / 2
        rr = r - t.rng.uniform(0, 0.004)
        p = [c + rr * np.array([0, np.cos(a), np.sin(a)]) for a in (a0 + g, a1 - g)]
        q = [c + (rr - 0.028) * np.array([0, np.cos(a), np.sin(a)]) for a in (a0 + g, a1 - g)]
        e = [np.array([s * (L / 2 - (0 if k % 11 == 0 else t.rng.uniform(0, 0.006))), 0, 0]) for s in (-1, 1)]
        w = float(np.linalg.norm(p[1] - p[0]))
        u0, s = t.plank(w)
        v = t.rng.uniform(0, 2)
        col = t.col()
        t.M.quad(p[0] + e[0], p[0] + e[1], p[1] + e[1], p[1] + e[0], "board", col, uv=[(u0, v), (u0, v + L), (u0 + w * s, v + L), (u0 + w * s, v)], n=None)
        for sg in (0, 1):
            f = [p[0] + e[sg], p[1] + e[sg], q[1] + e[sg], q[0] + e[sg]]
            if (np.cross(f[1] - f[0], f[3] - f[0]) @ X) * (1 if sg else -1) < 0:
                f = f[::-1]
            t.M.quad(*f, "board", col, uv=[(u0, 0), (u0 + w * s, 0), (u0 + w * s, 0.028), (u0, 0.028)])
        for a, pp, qq in ((-1, p[0], q[0]), (1, p[1], q[1])):
            f = [pp + e[0], pp + e[1], qq + e[1], qq + e[0]]
            tang = np.array([0, -np.sin(a0), np.cos(a0)]) * a
            if np.cross(f[1] - f[0], f[3] - f[0]) @ tang < 0:
                f = f[::-1]
            t.M.quad(*f, "board_dark", col, uv=[(u0, v), (u0, v + L), (u0 + 0.028, v + L), (u0 + 0.028, v)])
    # two bands of strap iron round it
    for x in (-L * 0.27, L * 0.27):
        t.lathe(c + X * (x - 0.018), X, [(R - 0.004, 0), (R, 0.0005), (R, 0.0355), (R - 0.004, 0.036)], "steel_brown", n, smooth=20)
    turn = float(t.rng.uniform(0, 360))
    for s in (-1, 1):
        ax = X * s
        f = c + ax * (L / 2 - 0.014)
        up = np.array([0, np.cos(np.radians(turn)), np.sin(np.radians(turn))])
        t.boarded(f, ax, up, R - 0.034, "board", 0.0, 0.185, 0.006, 64, 0.03)
        t.lathe(f, ax, [(0.20, 0.0), (0.20, 0.005), (0.195, 0.006), (0.052, 0.006), (0.052, -0.02)], "steel_brown", 24, smooth=20)
        t.disc(f + ax * 0.0035, ax, up, 0.052, "dark_gap", 16)
        right = np.cross(up, ax)
        for k in range(6):
            a = np.pi * k / 3
            t.bolt(f + ax * 0.006 + (right * np.cos(a) + up * np.sin(a)) * 0.15, ax, 0.016, 0.007)
        for k in range(8):
            a = np.pi * (k + 0.5) / 4
            p = f + (right * np.cos(a) + up * np.sin(a)) * R * 0.60
            t.disc(p + ax * 0.004, ax, up, 0.034, "steel_brown", 10)
            t.bolt(p + ax * 0.004, ax, 0.016, 0.008, "steel_brown")
        m = f + ax * 0.003
        t.K.text(m + up * R * 0.76, right, up, "CABLE 3X70", 0.095, "black", "board", 0.30, rng=t.rng)
        t.K.text(m - up * R * 0.78, right, up, "400 M", 0.095, "black", "board", 0.34, rng=t.rng)
        t.K.glyph(m + right * R * 0.40, right, up, "arrow", 0.24, "black", "board", 0.32)
        t.K.text(m - right * R * 0.42 - up * 0.02, right, up, "7", 0.22, "red", "board", 0.30, rng=t.rng)
    # chocks under its curve
    for s in (-1, 1):
        z0, z1 = R * 0.30, R * 0.49                                # no further out: solid is the drum alone
        y = lambda z: R - np.sqrt(max(R * R - z * z, 0.0)) - 0.006
        for x in (-L * 0.30, L * 0.30):
            a, b = x - 0.06, x + 0.06
            zz = np.linspace(z0, z1, 4)
            pts = [(y(z), z) for z in zz]
            top = [np.array([[a, py, s * pz], [b, py, s * pz]]) for py, pz in pts]
            for k in range(3):
                q = [top[k][0], top[k][1], top[k + 1][1], top[k + 1][0]]
                if np.cross(q[1] - q[0], q[3] - q[0])[1] < 0:
                    q = q[::-1]
                t.M.quad(*q, "board", t.col(), uv=[(0.15, 0), (0.15, 0.12), (0.23, 0.12), (0.23, 0)])
            yb = pts[-1][0]
            q = [np.array([a, 0, s * z1]), np.array([b, 0, s * z1]), np.array([b, yb, s * z1]), np.array([a, yb, s * z1])]
            if np.cross(q[1] - q[0], q[3] - q[0])[2] * s < 0:
                q = q[::-1]
            t.M.quad(*q, "board", t.col(), uv=[(0.15, 0), (0.15, 0.12), (0.27, 0.12), (0.27, 0)])
            for xx, sg in ((a, -1), (b, 1)):
                P = [np.array([xx, 0, s * z1])] + [np.array([xx, py, s * pz]) for py, pz in pts[::-1]] + [np.array([xx, 0, s * z0])]
                if np.cross(P[1] - P[0], P[2] - P[0])[0] * sg < 0:
                    P = P[:1] + P[1:][::-1]
                P = np.array(P)
                t.M.add(P, X * sg, np.column_stack([0.15 + np.abs(P[:, 2]) - z0, P[:, 1]]), [(0, k, k + 1) for k in range(1, len(P) - 1)], "board", t.col())


def lengthwise(t):
    """(length, breadth, at): at(a0, a1, y0, y1, c0, c1) -> lo, hi with a along the longer side."""
    if t.d >= t.w:
        return t.d, t.w, (lambda a0, a1, y0, y1, c0, c1: ((c0, y0, a0), (c1, y1, a1))), 2, 0
    return t.w, t.d, (lambda a0, a1, y0, y1, c0, c1: ((a0, y0, c0), (a1, y1, c1))), 0, 2


def timber(t):
    """Squared baulks: bearers, two courses with laths between; their ends are painted, as a yard does it."""
    L, B, at, ia, ic = lengthwise(t)
    l, b = L / 2, B / 2
    bearer, lath = 0.095 * t.h / 0.70, 0.07 * t.h / 0.70          # gaps under 10 cm, ends set back by no more than 4: the level's box is solid right out to its sides
    low = (t.h - bearer - lath) * 0.48
    y1 = bearer
    for a in (-l + 0.45, 0.02, l - 0.50):
        lo, hi = at(a - 0.07, a + 0.07, 0, bearer - 0.0005, -b + 0.012, b - 0.012)
        t.board(lo, hi, "board_dark", ic, 0.004, ("-y",))
    n = max(2, int(round(B / 0.275)))
    for course, (y0, h) in enumerate(((y1, low), (y1 + low + lath, t.h - y1 - low - lath))):
        w = B / n
        for k in range(n):
            g = 0.004
            c0 = -b + k * w + (0 if k == 0 else g)
            c1 = -b + (k + 1) * w - (0 if k == n - 1 else g)
            outer = k in (0, n - 1)
            if course == 1:
                e0, e1 = (0.0, 0.0) if outer else t.rng.uniform(0, 0.015, 2)
                dy = 0.0 if outer else t.rng.uniform(0, 0.003)
            else:
                e0, e1 = t.rng.uniform(0.0, 0.025, 2)
                dy = 0.0
                c0, c1 = c0 + (0.006 if k == 0 else 0), c1 - (0.006 if k == n - 1 else 0)
            lo, hi = at(-l + e0, l - e1, y0, y0 + h - dy, c0, c1)
            t.board(lo, hi, "board_new", ia, 0.008, wax=0.55 if course == 1 and outer else 0.0, ends="board_red")
        if course == 0:
            for a in (-l + 0.50, -0.03, l - 0.46):
                lo, hi = at(a - 0.04, a + 0.04, y0 + h + 0.0005, y0 + h + lath - 0.0005, -b + 0.03, b - 0.02)
                t.board(lo, hi, "board", ic)
    for s in (-1, 1):
        n_ = np.eye(3)[ia] * s
        right = np.cross(UP, n_)
        for k in range(n):
            p = n_ * (l + 0.002) + np.eye(3)[ic] * (-b + (k + 0.5) * B / n) + UP * (t.h - 0.5 * (t.h - y1 - low - lath))
            if k in (0, n - 1):
                t.K.text(p, right, UP, str(int(t.rng.integers(11, 99))), 0.085, "white", "board_red", 0.25, rng=t.rng)


def corrugate(t, p0, p1, y0, y1, slot, pitch=0.076, deep=0.016, seg=6, col=None):
    """A wall of corrugated sheet from p0 to p1 (x, z), seen from the right of that way; its crests on that line. Sheets of 0.8 m have a tone each."""
    p0, p1 = np.asarray(p0, float), np.asarray(p1, float)
    L = float(np.linalg.norm(p1 - p0))
    d = (p1 - p0) / L
    out = np.array([-d[1], d[0]])                                 # to the left of the way in (x, z) is to the right in the world seen from above with z down
    sheets = max(1, int(round(L / 0.8)))
    per = max(1, int(round(L / sheets / pitch)))
    for s in range(sheets):
        c = t.col()
        x = np.linspace(L * s / sheets, L * (s + 1) / sheets, per * seg + 1)
        ph = 2 * np.pi * (x - x[0]) / (L / sheets) * per
        dz = -deep * (0.5 - 0.5 * np.cos(ph))
        sl = -deep * 0.5 * np.sin(ph) * 2 * np.pi * per * sheets / L
        P = p0 + d * x[:, None] + out * dz[:, None]
        N = np.column_stack([out[0] - d[0] * sl, np.zeros(len(x)), out[1] - d[1] * sl])
        N /= np.linalg.norm(N, axis=1, keepdims=True)
        run = np.concatenate([[0], np.cumsum(np.hypot(np.diff(x), np.diff(dz)))]) + t.rng.uniform(0, 3)
        V = np.vstack([np.column_stack([P[:, 0], np.full(len(x), y), P[:, 1]]) for y in (y0, y1)])
        UV = np.vstack([np.column_stack([run, np.full(len(x), -y)]) for y in (y0, y1)])
        m = len(x)
        a = np.cross(V[1] - V[0], V[m] - V[0])
        T = []
        for i in range(m - 1):
            q = (i, i + 1, m + i + 1, m + i)
            if a @ np.array([out[0], 0, out[1]]) < 0:
                q = q[::-1]
            T += [(q[0], q[1], q[2]), (q[0], q[2], q[3])]
        t.M.add(V, np.vstack([N, N]), UV, T, slot, c)


def hut(t):
    """A site hut: bearers, corrugated walls between corner boards, door and windows, a low roof of the same sheet, a stove pipe."""
    x, z, H = t.x, t.z, t.h
    for s in (-1, 1):
        t.board((-x + 0.01, 0, s * (z - 0.30) - 0.06), (x - 0.01, 0.095, s * (z - 0.30) + 0.06), "board_dark", 0, 0.005)
    t.board((-x + 0.01, 0, -0.06), (x - 0.01, 0.095, 0.06), "board_dark", 0, 0.005)
    y0, y1 = 0.14, H - 0.26                                       # the walls
    wall = "sheet_red"
    # floor beams round the foot
    for s in (-1, 1):
        t.board((s * x - (0.05 if s > 0 else 0), 0.095, -z), (s * x + (0.05 if s < 0 else 0), y0 + 0.08, z), "board_dark", 2, 0.004)
        t.board((-x + 0.051, 0.095, s * z - (0.05 if s > 0 else 0)), (x - 0.051, y0 + 0.08, s * z + (0.05 if s < 0 else 0)), "board_dark", 0, 0.004)
    i = 0.012                                                     # the sheets' crests stand so far inside the box
    X0, Z0 = x - i, z - i
    door = (-0.95, -0.10)                                         # along z, on the side that looks along -x
    y2 = y0 + 0.08
    top = 2.06
    # -x: door and a window; way from +z to -z
    for a, b, lo, hi in ((door[1] + 0.07, z - 0.09, y2, y1), (-z + 0.09, door[0] - 0.07, y2, y1), (door[0] - 0.07, door[1] + 0.07, top + 0.06, y1)):
        corrugate(t, (-X0, a), (-X0, b), lo, hi, wall)
    corrugate(t, (X0, z - 0.09), (X0, -z + 0.09), y2, y1, wall)
    corrugate(t, (-x + 0.09, Z0), (x - 0.09, Z0), y2, y1, wall)
    corrugate(t, (x - 0.09, -Z0), (-x + 0.09, -Z0), y2, y1, wall)
    # corner boards
    for sx in (-1, 1):
        for sz in (-1, 1):
            a = (sx * x - (0.09 if sx > 0 else 0), y2, sz * z - (0.09 if sz > 0 else 0))
            t.board(a, (a[0] + 0.09, y1, a[2] + 0.09), "board_cream", 1, 0.004)
    # the door: boards between a frame
    d0, d1 = door
    for c in (d0 - 0.07, d1):
        t.board((-x, y2, c), (-x + 0.07, top + 0.06, c + 0.07), "board_cream", 1, 0.003)
    t.board((-x, top, d0), (-x + 0.07, top + 0.06, d1), "board_cream", 2, 0.003)
    n = 6
    for k in range(n):
        w = (d1 - d0 - 0.012) / n
        a = d0 + 0.006 + k * w
        t.board((-x + 0.022, y2 + 0.02, a + 0.0015), (-x + 0.05, top - 0.008, a + w - 0.0015), "board_green", 1, 0.0, ("+x", "+y", "-y"))
    for y in (y2 + 0.22, top - 0.26):
        t.box((-x + 0.016, y, d0 + 0.01), (-x + 0.0219, y + 0.045, d1 - 0.22), "steel_dark", 0.0, ("+x",))
    t.box((-x + 0.004, 1.06, d1 - 0.10), (-x + 0.0219, 1.22, d1 - 0.07), "steel_dark", 0.003, ("+x",))
    t.box((-x + 0.055, y2, d0), (-x + 0.06, top, d1), "dark_gap", skip=("+x", "+y", "-y", "+z", "-z"))
    # windows with a cream frame, standing on the sheet
    t.pane((-x + 0.004, 1.14, 0.45), (-x + 0.004, 1.80, 1.45), "-x", (3, 1), slot="board_cream", deep=0.0065)
    t.pane((-0.55, 1.14, z - 0.004), (0.55, 1.80, z - 0.004), "+z", (3, 1), slot="board_cream", deep=0.0065)
    t.board((-x, 1.09, 0.40), (-x + 0.05, 1.139, 1.50), "board_cream", 2, 0.003)
    t.board((-0.60, 1.09, z - 0.05), (0.60, 1.139, z), "board_cream", 0, 0.003)
    # roof: two slopes of sheet, ridge along z
    e, r = y1 + 0.10, H
    for s in (-1, 1):
        roof_sheet(t, s, x, z, e, r)
    for s in (-1, 1):                                             # gables
        c = t.col()
        P = [np.array([-x + 0.02, y1, s * (z - 0.02)]), np.array([x - 0.02, y1, s * (z - 0.02)]), np.array([x - 0.02, e - 0.005, s * (z - 0.02)]), np.array([0, r - 0.03, s * (z - 0.02)]),
             np.array([-x + 0.02, e - 0.005, s * (z - 0.02)])]
        if s < 0:
            P = P[::-1]
        P = np.array(P)
        t.M.add(P, Z * s, np.column_stack([P[:, 0] * s, -P[:, 1]]), [(0, k, k + 1) for k in range(1, 4)], "board_cream", c)
    t.K.text((-x + 0.020, 1.62, (d0 + d1) / 2), Z, UP, "7", 0.20, "cream", "board_green", 0.25, stencil=False, rng=t.rng)
    # stove pipe, out of reach
    p = np.array([x * 0.45, H - 0.14, -z * 0.45])
    t.lathe(p, UP, [(0.060, 0.0), (0.060, 0.62)], "steel_brown", 12)
    t.lathe(p + UP * 0.60, UP, [(0.060, 0.02), (0.060, 0.06)], "steel_brown", 12)
    t.lathe(p + UP * 0.70, UP, [(0.11, 0.0), (0.105, 0.012), (0.0, 0.06)], "steel_brown", 12, smooth=20)
    t.disc(p + UP * 0.70, -UP, Z, 0.11, "dark_gap", 12)
    for k in range(3):
        a = 2 * np.pi * k / 3
        o = np.array([np.cos(a), 0, np.sin(a)]) * 0.056
        t.M.bar(p + UP * 0.64 + o, p + UP * 0.71 + o, np.array([np.cos(a), 0, np.sin(a)]), np.array([-np.sin(a), 0, np.cos(a)]), 0.004, 0.012, "steel_brown", t.col())


def roof_sheet(t, s, x, z, e, r, pitch=0.10, deep=0.018, seg=4):
    """One slope of a roof, its waves running down it, from the ridge (x = 0) to the eave (x = s x)."""
    n = int(round(2 * z / pitch))
    c = np.linspace(-z, z, n * seg + 1)
    dy = -deep * (0.5 - 0.5 * np.cos(2 * np.pi * np.arange(len(c)) / seg))
    sl = np.gradient(dy, c)
    run = np.concatenate([[0], np.cumsum(np.hypot(np.diff(c), np.diff(dy)))])
    L = float(np.hypot(x, r - e))
    rise = (r - e) / x
    V = np.vstack([np.column_stack([np.full(len(c), 0.0), r + dy - 0.0, c]), np.column_stack([np.full(len(c), s * x), e + dy, c])])
    N = np.column_stack([np.full(len(c), s * rise), np.ones(len(c)), -sl])
    N /= np.linalg.norm(N, axis=1, keepdims=True)
    UV = np.vstack([np.column_stack([run, np.zeros(len(c))]), np.column_stack([run, np.full(len(c), L)])])
    m = len(c)
    T = []
    for i in range(m - 1):
        q = (i, i + 1, m + i + 1, m + i)
        if np.cross(V[q[1]] - V[q[0]], V[q[3]] - V[q[0]])[1] < 0:
            q = q[::-1]
        T += [(q[0], q[1], q[2]), (q[0], q[2], q[3])]
    t.M.add(V, np.vstack([N, N]), UV, T, "pylon", t.col())
    # the board under its eave
    lo, hi = sorted((s * x, s * (x - 0.025)))
    t.board((lo, e - 0.10, -z + 0.005), (hi, e - 0.019, z - 0.005), "board_cream", 2, 0.003)


def barrier(t):
    """A block of concrete, cast in a steel form: cut arrises, two notches for the forks, a lifting eye sunk in its top, faded bands."""
    L, B, at, ia, ic = lengthwise(t)
    l, b, H = L / 2, B / 2, t.h
    s = "precast"
    notch, nh, dn = 0.26, 0.10, 0.018                             # forks' notches: so wide, so high; drawn as sunk panels
    v = t.rng.uniform(0, 3)
    n0 = 0.42 * l
    t.box(*at(-l, l, nh + 0.0, H, -b, b), s, 0.012)
    for a0, a1 in ((-l, -n0 - notch), (-n0, n0), (n0 + notch, l)):
        t.box(*at(a0, a1, 0, nh + 0.02, -b + 0.0004, b - 0.0004), s, 0.0, ("+y", "-y"))
    for a0 in (-n0 - notch, n0):
        t.box(*at(a0 - 0.01, a0 + notch + 0.01, 0, nh + 0.019, -b + dn, b - dn), "dark_gap", 0.0, ("+y", "-y"))
    n = np.eye(3)
    for sg in (-1, 1):
        N = n[ic] * sg
        right = np.cross(UP, N)
        p = N * (b + 0.002) + UP * (H * 0.56)
        for k, w in ((-1, 0.30), (1, 0.30)):
            for q, paint in ((0, "red"), (1, "white")):
                t.K.stripe(p + right * k * (l - 0.20 - q * 0.24), UP, -right, H * 0.62, 0.22, paint, s, 0.42, t.rng)
        t.K.text(p, right, UP, ["B 14", "B 15", "B 16", "B 21"][number(t.name, 4)], 0.15, "black", s, 0.30, rng=t.rng)
    # the eye: an iron bar across a hole in the top
    t.disc((0, H + 0.0004, 0), UP, Z, 0.055, "dark_gap", 16)
    t.box(*at(-0.05, 0.05, H - 0.002, H + 0.0009, -0.009, 0.009), "iron", 0.0, ("-y",))


def pipes(t):
    """A concrete pipe, its ends boarded up."""
    L, R = t.w, t.h / 2
    c = np.array([0, R, 0])
    wall = 0.10 * R / 0.5
    t.lathe(c - X * L / 2, X, [(R - wall, 0.0), (R - 0.010, 0.0), (R, 0.010), (R, L - 0.010), (R - 0.010, L), (R - wall, L)], "precast", 40, smooth=12)
    for s in (-1, 1):
        ax = X * s
        up = UP if s < 0 else np.array([0, np.cos(0.5), np.sin(0.5)])
        f = c + ax * L / 2
        t.lathe(f, -ax, [(R - wall, 0.03), (R - wall, 0.0)], "precast", 32)
        t.boarded(f - ax * 0.014, ax, up, R - wall - 0.004, "board", 8.0, 0.165, 0.006, 40, 0.02)
        t.K.text(f - ax * 0.0115, np.cross(up, ax), up, "1000", 0.15, "black", "board", 0.35, rng=t.rng)


def stoplogs(t):
    """Beams that are let down into the slots of a sluice: iron on their ends, an eye to lift them by."""
    L, B, at, ia, ic = lengthwise(t)
    l, b, H = L / 2, B / 2, t.h
    nc, ny = max(1, int(round(B / 0.30))), max(1, int(round(H / 0.25)))
    w, h = B / nc, H / ny
    for j in range(ny):
        for k in range(nc):
            g = 0.003
            e0, e1 = t.rng.uniform(0.012, 0.018, 2)
            c0, c1 = -b + k * w + (g if k else 0), -b + (k + 1) * w - (g if k < nc - 1 else 0)
            y0, y1 = j * h + (0.001 if j else 0), (j + 1) * h - (0.0 if j == ny - 1 else 0.004)
            lo, hi = at(-l + e0, l - e1, y0, y1 - 0.0015 * (j == ny - 1), c0, c1)
            t.board(lo, hi, "board_dark", ia, 0.010, wax=0.6 if j == ny - 1 and (k in (0, nc - 1)) else 0.0)
            for s, e in ((-1, e0), (1, e1)):
                n = np.eye(3)[ia] * s
                # a strap of flat iron round the beam near its end: on its top and its outer side
                a = s * (l - 0.16)
                if j == ny - 1:
                    t.box(*at(a - 0.035, a + 0.035, y1 - 0.004, y1 - 0.0004, c0 + 0.012, c1 - 0.012), "steel_brown", 0.0, ("-y",))
                # the eye on its end: a bolt and a ring hanging from it
                p = n * (l - e) + np.eye(3)[ic] * ((c0 + c1) / 2) + UP * ((y0 + y1) / 2 + 0.02)
                side = np.eye(3)[ic]
                ang = np.linspace(0, 2 * np.pi, 11)
                ring = np.array([p - UP * 0.045 + n * 0.006 + UP * np.cos(v) * 0.042 + side * np.sin(v) * 0.042 for v in ang])
                t.M.tube(ring, 0.0055, "iron", 5, t.col(0.3), up=n)
                t.bolt(p, n, 0.013, 0.0105)
    for s in (-1, 1):
        N = np.eye(3)[ic] * s
        right = np.cross(UP, N)
        t.K.text(N * (b + 0.002) + UP * (H * (ny - 0.5) / ny), right, UP, "STOPLOG  1-%d" % (nc * ny), 0.11, "white", "board_dark", 0.45, rng=t.rng)


def bin_(t):
    """A galvanised bin: ribbed, a lid over its rim, two handles."""
    R, H = t.w / 2, t.h
    y0, y1 = 0.03, H - 0.056                                      # its rim no more than 5 cm under the top of what is solid
    n, seg = 18, 5
    a = np.linspace(0, 2 * np.pi, n * seg + 1)
    rib = 0.5 - 0.5 * np.cos(a * n)
    Y = [y0, y0 + 0.05, y0 + 0.10, (y0 + y1) / 2, y1 - 0.12, y1 - 0.06, y1]
    S = [0, 0.1, 1, 1, 1, 0.1, 0]
    r0 = np.linspace(R - 0.034, R - 0.016, len(Y))
    V, N, UV = [], [], []
    for k, (y, s) in enumerate(zip(Y, S)):
        r = r0[k] - 0.007 * s * rib
        dr = -0.007 * s * 0.5 * np.sin(a * n) * n
        e = np.column_stack([np.cos(a), np.zeros(len(a)), np.sin(a)])
        tn = np.column_stack([-np.sin(a), np.zeros(len(a)), np.cos(a)])
        nn = e * r[:, None] - tn * dr[:, None] if np.ndim(r) else e
        nn = nn / np.linalg.norm(nn, axis=1, keepdims=True)
        V.append(e * r[:, None] + UP * y)
        N.append(nn)
        UV.append(np.column_stack([a * R, np.full(len(a), -y)]))
    m = len(a)
    T = []
    for k in range(len(Y) - 1):
        for i in range(m - 1):
            q = (k * m + i, k * m + i + 1, (k + 1) * m + i + 1, (k + 1) * m + i)
            T += [(q[0], q[2], q[1]), (q[0], q[3], q[2])]
    t.M.add(np.vstack(V), np.vstack(N), np.vstack(UV), T, "pylon", t.col())
    t.lathe((0, 0, 0), UP, [(R - 0.045, 0.0), (R - 0.036, 0.004), (R - 0.033, y0)], "pylon", 32, smooth=30)
    t.lathe((0, 0, 0), UP, [(R - 0.014, y1 - 0.030), (R, y1 - 0.028), (R, y1 + 0.008), (R - 0.006, y1 + 0.014), (R - 0.05, y1 + 0.020), (R * 0.5, y1 + 0.028), (0.0, y1 + 0.031)], "pylon", 32, smooth=35)
    top = y1 + 0.030
    k = np.linspace(0, np.pi, 9)
    arch = np.array([[np.cos(v) * 0.075, top - 0.006 + np.sin(v) ** 0.6 * (H - 0.0065 - top + 0.006), 0] for v in k])
    t.M.tube(arch, 0.0065, "pylon", 6, t.col(0.4), up=(0, 0, 1))
    for s in (-1, 1):
        k = np.linspace(0, np.pi, 7)
        h = np.array([[s * (R - 0.022 + np.sin(v) * 0.014), H * 0.60, np.cos(v) * 0.06] for v in k])
        t.M.tube(h, 0.006, "pylon", 6, t.col(0.4))


def crates(t):
    """Packing cases: boards inside a frame of battens, a close-boarded top, stencilled."""
    n = max(1, int(round(t.w / t.h))) if t.w >= t.d else max(1, int(round(t.d / t.h)))
    L, B, at, ia, ic = lengthwise(t)
    w = L / n
    names = [("WICKET GATE", "SPINDLES 4"), ("GOVERNOR", "PARTS")]
    for k in range(n):
        a0, a1 = -L / 2 + k * w + (0.002 if k else 0), -L / 2 + (k + 1) * w - (0.002 if k < n - 1 else 0)
        b = B / 2
        H = t.h
        f, d = 0.085, 0.018                                       # battens: width, thickness
        # the boards behind
        nb = max(3, int(round(H / 0.15)))
        for j in range(nb):
            y0, y1 = 0.004 + (H - 0.026) * j / nb, 0.004 + (H - 0.026) * (j + 1) / nb - 0.003
            t.board(*at(a0 + d, a1 - d, y0, y1, -b + d, b - d), "board_new", ia, 0.0, ("+y", "-y"))
        # the lid: boards across, flush with the battens
        nl = max(4, int(round(B / 0.15)))
        for j in range(nl):
            c0, c1 = -b + B * j / nl + (0.001 if j else 0), -b + B * (j + 1) / nl - (0.001 if j < nl - 1 else 0)
            t.board(*at(a0, a1, H - 0.020, H, c0, c1), "board_new", ia, 0.0, ("-y",))
        # the frame: uprights at the corners, rails at foot and head, one diagonal
        for s in (-1, 1):
            c0, c1 = (b - d, b) if s > 0 else (-b, -b + d)
            for a in (a0, a1 - f):
                t.board(*at(a, a + f, 0.0, H - 0.0205, c0, c1), "board", 1)
            for y in (0.0, H - 0.0205 - f):
                t.board(*at(a0 + f, a1 - f, y, y + f, c0, c1), "board", ia)
            e0, e1 = (a1 - d, a1) if s > 0 else (a0, a0 + d)
            if (s > 0 and k == n - 1) or (s < 0 and k == 0):
                for c in (-b + d, b - d - f):
                    t.board(*at(e0, e1, 0.0, H - 0.0205, c, c + f), "board", 1)
                for y in (0.0, H - 0.0205 - f):
                    t.board(*at(e0, e1, y, y + f, -b + d + f, b - d - f), "board", ic)
        for s in (-1, 1):
            N = np.eye(3)[ic] * s
            right = np.cross(UP, N)
            p = N * (b - d + 0.0018) + np.eye(3)[ia] * ((a0 + a1) / 2)
            q = names[(k + number(t.name, 2)) % 2]
            t.K.text(p + UP * H * 0.60, right, UP, q[0], 0.085, "black", "board_new", 0.28, rng=t.rng, width=w - 2 * f - 0.10)
            t.K.text(p + UP * H * 0.46, right, UP, q[1], 0.085, "black", "board_new", 0.28, rng=t.rng, width=w - 2 * f - 0.10)
            t.K.glyph(p + UP * H * 0.27 - right * 0.14, right, UP, "arrow", 0.15, "black", "board_new", 0.28)
            t.K.glyph(p + UP * H * 0.27 + right * 0.14, right, UP, "drop", 0.15, "black", "board_new", 0.28)


def cabinet(t):
    """A switch cabinet: two doors, louvres, hinges, a handle, a plinth and a rain cap."""
    x, z, H = t.x, t.z, t.h
    s = "machine_green"
    t.box((-x + 0.02, 0, -z + 0.02), (x - 0.02, 0.10, z - 0.02), "precast", 0.004, ("-y",))
    t.box((-x + 0.012, 0.10, -z + 0.012), (x - 0.012, H - 0.06, z - 0.018), s, 0.006, ("-y",))
    t.box((-x, H - 0.06, -z), (x, H, z), s, 0.012)
    for k, (a, b) in enumerate(((-x + 0.03, -0.004), (0.004, x - 0.03))):
        t.box((a, 0.14, z - 0.019), (b, H - 0.10, z - 0.004), s, 0.003, ("-z",))
        for j in range(7):
            y = 0.24 + j * 0.032
            t.box((a + 0.10, y, z - 0.0045), (b - 0.10, y + 0.012, z - 0.001), s, 0.0015, ("-z",))
        for y in (0.26, H - 0.30):
            e = a - 0.004 if k == 0 else b + 0.004
            t.lathe((e, y, z - 0.012), UP, [(0.008, 0), (0.008, 0.10)], "steel_dark", 8)
    t.box((-0.030, H * 0.56, z - 0.0045), (-0.012, H * 0.56 + 0.15, z - 0.0005), "steel_dark", 0.002, ("-z",))
    t.box((x * 0.5 - 0.11, H * 0.62, z - 0.0042), (x * 0.5 + 0.11, H * 0.62 + 0.20, z - 0.0026), "steel_yellow", 0.0, ("-z",))
    p = np.array([x * 0.5, H * 0.62 + 0.10, z - 0.0012])
    t.K.glyph(p + UP * 0.012, X, UP, "tri", 0.14, "black", "steel_yellow", 0.20)
    t.K.text((-x * 0.5, H * 0.70, z - 0.0022), X, UP, "S 3", 0.12, "cream", s, 0.25, rng=t.rng)


def van(t, front=1, waist=1.10, bonnet=1.25, inset=0.05):
    """A slab-sided works van that will not drive again: its wheels are off and it stands on sleepers. front: which end (+x or -x) the bonnet is."""
    x, z, H = t.x, t.z, t.h
    f = lambda v: v * front                                       # along the van: f(x) is the nose

    def put(how, a0, a1, y0, y1, z0, z1, slot, r=0.0, skip=()):
        lo, hi = sorted((f(a0), f(a1)))
        za, zb = sorted((z0, z1))
        if front < 0:
            skip = tuple({"+x": "-x", "-x": "+x"}.get(k, k) for k in skip)
        how((lo, y0, za), (hi, y1, zb), *((r, slot) if how == t.rbox else (slot, r)), skip=skip)
    bx = lambda *a, **k: put(t.box, *a, **k)
    rb = lambda *a, **k: put(t.rbox, *a, **k)
    body, roof = "steel_works", "steel_cream"
    base = 0.26
    # what it stands on: sleepers along both sides and under its ends
    for s in (-1, 1):
        a, b = sorted((s * (z - 0.004), s * (z - 0.25)))
        for k, (p, q) in enumerate(((-x + 0.03, -0.02), (0.02, x - 0.03))):
            t.board((p, 0, a), (q, base - 0.002, b), "board_dark", 0, 0.010, ("-y",))
        e = s * (x - 0.008)
        lo, hi = sorted((e, e - s * 0.24))
        t.board((lo, 0, -z + 0.26), (hi, base - 0.004, z - 0.26), "board_dark", 2, 0.010, ("-y",))
    # the tub
    side = z - 0.008                                              # its sides: lips, handles and lines stand on them and stay inside the box
    rb(-x + 0.012, x - 0.035, base, waist - 0.026, -side, side, body, 0.030)
    # wheel arches: sunk, boarded up
    for s in (-1, 1):
        for a in (-1.32, 1.42):
            arch(t, f(a), base + 0.004, s * side, 0.43, 0.47, s)
    # capping along the waist
    for s in (-1, 1):
        bx(-x + 0.02, x - bonnet, waist - 0.030, waist, s * z, s * (z - inset - 0.006), "pylon", r=0.006)
    # bonnet: a lid with rolled edges on the tub, the wings beside it
    rb(x - bonnet + 0.03, x - 0.041, waist - 0.060, waist, -z + 0.17, z - 0.17, body, 0.018, ("-y",))
    for s in (-1, 1):
        rb(x - bonnet + 0.01, x - 0.037, waist - 0.060, waist - 0.004, s * (z - 0.008), s * (z - 0.158), body, 0.020, ("-y",))
        bx(x - 0.62, x - 0.50, waist - 0.0041, waist - 0.0005, s * (z - 0.06), s * (z - 0.11), "pylon", r=0.001, skip=("-y",))
    # nose: grille in a frame, lamps, bumper
    nx = x - 0.035
    bx(nx - 0.004, nx + 0.0025, 0.50, 0.98, -0.50, 0.50, "dark_gap", skip=("-x",))
    for k in range(13):
        c = -0.48 + 0.08 * k
        bx(nx, nx + 0.010, 0.52, 0.96, c - 0.012, c + 0.012, body, r=0.003, skip=("-x",))
    for y0, y1 in ((0.49, 0.53), (0.95, 0.99)):
        bx(nx, nx + 0.014, y0, y1, -0.53, 0.53, body, r=0.004, skip=("-x",))
    for s in (-1, 1):
        bx(nx, nx + 0.0135, 0.531, 0.949, s * 0.515 - 0.018, s * 0.515 + 0.018, body, r=0.004, skip=("-x",))
        p = np.array([f(nx - 0.002), 0.74, s * 0.69])
        t.lathe(p, X * front, [(0.118, 0.0), (0.118, 0.016), (0.108, 0.022), (0.102, 0.018)], "pylon", 20, smooth=30)
        t.disc(p + X * front * 0.0165, X * front, UP, 0.103, "glass_dark", 20)
        q = np.array([f(nx - 0.002), 0.54, s * 0.72])
        t.lathe(q, X * front, [(0.036, 0), (0.036, 0.014), (0.0, 0.022)], "steel_yellow", 12, smooth=30)
    rb(x - 0.034, x - 0.004, 0.335, 0.455, -z + 0.02, z - 0.02, "pylon", 0.012)
    bx(x - 0.010, x - 0.001, 0.35, 0.44, -0.26, 0.26, "steel_dark", skip=("-x",))
    nose_n = X * front
    t.K.text((f(x + 0.0006), 0.395, 0), np.cross(UP, nose_n), UP, "MW 1928", 0.060, "white", "steel_dark", 0.20, stencil=False, rng=t.rng)
    # the upper body, its sides and front a finger's breadth inside the level's box so that frames, ribs and gutter are in it
    u = z - inset
    U = u - 0.014
    x1 = x - bonnet                                               # its front
    xf = x1 - 0.014
    rb(-x + 0.012, xf, waist - 0.040, H - 0.07, -U, U, body, 0.030, ("-y", "+y"))
    rb(-x + 0.006, xf + 0.005, H - 0.10, H, -U - 0.004, U + 0.004, roof, 0.048)
    for s in (-1, 1):
        bx(-x + 0.03, xf - 0.02, H - 0.118, H - 0.103, s * (U - 0.004), s * u, "steel_dark", r=0.002)
    # windscreen: two panes in a frame, wipers
    t.pane(*sorted_box((f(x1 - 0.004), waist + 0.20, -u + 0.10), (f(x1 - 0.004), H - 0.17, u - 0.10)), "+x" if front > 0 else "-x", (2, 1), 0.05, 0.008, body, bar=0.05)
    for s in (-0.42, 0.42):
        t.M.bar((f(x1 - 0.002), waist + 0.21, s), (f(x1 - 0.002), waist + 0.48, s + 0.20), Z, X, 0.010, 0.004, "steel_dark", t.col())
    # side windows in the doors, ribs along the closed sides, lines round the doors
    for s in (-1, 1):
        ax = "+z" if s > 0 else "-z"
        a, b = sorted((f(x1 - 0.12), f(x1 - 0.82)))
        t.pane((a, waist + 0.20, s * (u - 0.004)), (b, H - 0.24, s * (u - 0.004)), ax, (2, 1), 0.04, 0.008, body, bar=0.03)
        for y in (waist + 0.34, waist + 0.40, waist + 0.46):
            bx(-x + 0.16, x1 - 1.02, y - 0.013, y + 0.013, s * (U - 0.002), s * (U + 0.008), body, r=0.006, skip=("-z" if s > 0 else "+z",))
        n = Z * s
        right = np.cross(UP, n)
        S = s * (side + 0.0016)
        for a in (x1 - 0.05, x1 - 0.92):
            t.K.stripe((f(a), (base + 0.10 + waist - 0.04) / 2, S), UP, -right, waist - base - 0.16, 0.010, "black", body, 0.0)
            t.K.stripe((f(a), (waist + 0.02 + H - 0.14) / 2, s * (U + 0.0016)), UP, -right, H - waist - 0.18, 0.010, "black", body, 0.0)
        t.K.stripe((f(x1 - 0.485), base + 0.10, S), right, UP, 0.87, 0.010, "black", body, 0.0)
        bx(x1 - 0.80, x1 - 0.68, waist - 0.16, waist - 0.135, s * (side - 0.001), s * (z - 0.0002), "pylon", r=0.002, skip=("-z" if s > 0 else "+z",))
        for y in (0.62, 0.90):
            bx(x1 - 0.075, x1 - 0.015, y, y + 0.05, s * (side - 0.001), s * (z - 0.003), "steel_dark", r=0.001, skip=("-z" if s > 0 else "+z",))
        t.K.text((f(x1 - 0.485), waist - 0.36, S + s * 0.0002), right, UP, "WORKS", 0.085, "cream", body, 0.28, stencil=False, rng=t.rng)
        t.K.text((f(x1 - 0.485), waist - 0.50, S + s * 0.0002), right, UP, "4", 0.10, "cream", body, 0.28, stencil=False, rng=t.rng)
        mid = f(-x + 0.16 + (x1 - 1.02 + x - 0.16) / 2)
        t.K.text((mid, waist + 0.755, s * (U + 0.0016)), right, UP, "MORROW WEIR", 0.140, "cream", body, 0.30, stencil=False, rng=t.rng)
        t.K.text((mid, waist + 0.590, s * (U + 0.0016)), right, UP, "LIGHT & WATER", 0.085, "cream", body, 0.30, stencil=False, rng=t.rng)
        # a filler cap low on one side, rust where the arch holds wet
        if s > 0:
            t.lathe((f(-0.55), waist - 0.30, s * (side - 0.001)), Z * s, [(0.052, 0), (0.052, 0.0065), (0.045, 0.0085)], "pylon", 14, smooth=20)
            t.disc((f(-0.55), waist - 0.30, s * (side + 0.0075)), Z * s, UP, 0.045, "pylon", 14)
    # tail: two doors, their windows, hinges and a handle
    tx = -x + 0.012
    n = -X * front
    right = np.cross(UP, n)
    for s in (-1, 1):
        a, b = sorted((s * 0.10, s * (u - 0.12)))
        t.pane(*sorted_box((f(tx - 0.006), waist + 0.22, a), (f(tx - 0.006), H - 0.24, b)), "-x" if front > 0 else "+x", (1, 1), 0.04, 0.0045, body)
        for y in (0.55, 0.95, 1.30, 1.75):
            bx(tx - 0.005, tx + 0.001, y, y + 0.045, s * (u - 0.04), s * (u - 0.20), "steel_dark", r=0.0015, skip=("+x",))
        q = np.array([f(tx + 0.001), 0.50, s * (z - 0.12)])
        t.lathe(q, -X * front, [(0.040, 0), (0.040, 0.008), (0.0, 0.0125)], "steel_red", 12, smooth=30)
    t.K.stripe((f(tx - 0.0016), (base + 0.08 + waist - 0.03) / 2, 0), UP, -right, waist - base - 0.16, 0.010, "black", body, 0.0)
    t.K.stripe((f(tx - 0.0016), (waist + 0.03 + H - 0.14) / 2, 0), UP, -right, H - waist - 0.20, 0.010, "black", body, 0.0)
    bx(tx - 0.0095, tx + 0.001, 1.00, 1.03, 0.03, 0.16, "pylon", r=0.002, skip=("+x",))
    t.K.text((f(tx - 0.0018), 0.74, -0.45 * front), right, UP, "W 4", 0.12, "cream", body, 0.28, stencil=False, rng=t.rng)
    bx(-x, -x + 0.0121, 0.33, 0.43, -z + 0.10, z - 0.10, "steel_dark", r=0.004, skip=("+x",))


def sorted_box(a, b):
    return tuple(min(p, q) for p, q in zip(a, b)), tuple(max(p, q) for p, q in zip(a, b))


def arch(t, cx, y0, z, r, h, s):
    """A wheel's arch in a side, boarded up: the boards a little sunk, an iron lip round it."""
    n = 10
    a = np.linspace(0, np.pi, n + 1)
    P = np.array([(cx + np.cos(v) * r, y0 + np.sin(v) * h) for v in a])
    for k in range(n):
        p, q = P[k], P[k + 1]
        out0, out1 = np.array([np.cos(a[k]), np.sin(a[k])]), np.array([np.cos(a[k + 1]), np.sin(a[k + 1])])
        w = 0.03
        ring = [np.r_[p - out0 * w, 0], np.r_[p, 0], np.r_[q, 0], np.r_[q - out1 * w, 0]]
        f = [np.array([v[0], v[1], z + s * 0.0072]) for v in ring]
        if np.cross(f[1] - f[0], f[3] - f[0])[2] * s < 0:
            f = f[::-1]
        t.M.quad(*f, "steel_works", (0.6, 0, 0, 0.3))
    inner = np.array([(cx + np.cos(v) * (r - 0.03), y0 + np.sin(v) * (h - 0.03)) for v in a])
    k = 0
    m = 4
    for i in range(m):
        y_0, y_1 = y0 + (h - 0.03) * i / m, y0 + (h - 0.03) * (i + 1) / m - 0.006
        poly = [tuple(v) for v in inner]
        poly = clip_convex(clip_convex(poly, 0, -1, -y_0), 0, 1, y_1)
        if len(poly) < 3:
            continue
        p = np.array(poly)
        V = np.column_stack([p, np.full(len(p), z + s * 0.0040)])
        if s < 0:
            V = V[::-1]
        u0, sc = t.plank(y_1 - y_0)
        uv = np.column_stack([u0 + (V[:, 1] - y_0) * sc, V[:, 0]])
        t.M.add(V, Z * s, uv, [(0, j, j + 1) for j in range(1, len(V) - 1)], "board", t.col())
    V = np.column_stack([inner, np.full(len(inner), z + s * 0.0016)])
    if s < 0:
        V = V[::-1]
    t.M.add(V, Z * s, V[:, :2], [(0, j, j + 1) for j in range(1, len(V) - 1)], "dark_gap", t.col())


KINDS = {"pallets": pallets, "drums": drum, "drum": drum, "cable_drum": cable_drum, "timber": timber, "hut": hut, "barrier": barrier, "pipes": pipes, "pipe": pipes, "stoplogs": stoplogs,
         "bin": bin_, "crates": crates, "cabinet": cabinet, "van": van}


def make(M, K, q, seed=0, **how):
    """Builds one thing and puts it where it stands."""
    w, h, d, yaw = bounds(q)
    rng = np.random.default_rng(zlib.crc32(q.get("name", q["kind"]).encode()) + seed)
    t = Thing((w, h, d), rng, q.get("name", ""))
    KINDS[q["kind"]](t, **how)
    c, s = np.cos(np.radians(yaw)), np.sin(np.radians(yaw))
    Rm = np.array([[c, 0, -s], [0, 1, 0], [s, 0, c]])             # rows: where x, y, z go
    p = np.asarray(q["pos"], float)
    a = t.M.arrays()
    for i in np.unique(a["slot"]):
        m = a["slot"] == i
        used, inv = np.unique(a["T"][m], return_inverse=True)
        M.add(a["V"][used] @ Rm + p, (0, 1, 0), a["UV"][used], inv.reshape(-1, 3), a["slots"][i], (0, 0, 0, 0))
        M.N[-1] = a["N"][used] @ Rm
        M.C[-1] = a["COL"][used]
    k = t.K.arrays()
    if len(k["V"]):
        K.V.append(k["V"] @ Rm + p); K.N.append(k["N"] @ Rm); K.UV.append(k["UV"]); K.UV2.append(k["UV2"]); K.C.append(k["COL"]); K.T.append(k["T"] + K.n)
        K.n += len(k["V"])
    return t


STRAP = 0.032


def strapped(props, touch=0.02):
    """Groups of standing drums that touch each other: the level makes such a group solid as if a band went round it."""
    q = [p for p in props if p["kind"] == "drums" and p.get("shape") == "cyl" and p.get("axis", "y") == "y"]
    left, out = list(range(len(q))), []
    while left:
        g, todo = [], [left.pop(0)]
        while todo:
            i = todo.pop()
            g.append(i)
            for j in list(left):
                a, b = q[i], q[j]
                d = np.hypot(a["pos"][0] - b["pos"][0], a["pos"][2] - b["pos"][2])
                if abs(a["pos"][1] - b["pos"][1]) < 0.05 and d < (a["size"][0] + b["size"][0]) / 2 + touch:
                    left.remove(j)
                    todo.append(j)
        if len(g) > 1:
            out.append([q[i] for i in g])
    return out


def strap(M, g, slot="iron"):
    """A steel strap round a group of drums, at half their height, with its seal on one of the straight runs."""
    from scipy.spatial import ConvexHull
    C = np.array([[q["pos"][0], q["pos"][2]] for q in g], float)
    R, H, y = g[0]["size"][0] / 2, g[0]["size"][1], g[0]["pos"][1]
    r = R - 0.0065
    if len(C) > 2:
        h = ConvexHull(C)
        order = h.vertices                                            # counter-clockwise
    else:
        order = np.array([0, 1])
    P, N = [], []
    for k in range(len(order)):
        c, b, a = C[order[k]], C[order[k - 1]], C[order[(k + 1) % len(order)]]
        out = lambda p, q: np.array([(q - p)[1], -(q - p)[0]]) / np.linalg.norm(q - p)
        n0, n1 = out(b, c), out(c, a)
        a0 = np.arctan2(n0[1], n0[0])
        turn = (np.arctan2(n1[1], n1[0]) - a0) % (2 * np.pi)
        for f in np.linspace(0, 1, max(3, int(np.degrees(turn) / 5) + 2)):
            n = np.array([np.cos(a0 + turn * f), np.sin(a0 + turn * f)])
            P.append(c + n * r); N.append(n)
    P, N = np.array(P), np.array(N)
    m = len(P)
    y0, y1 = y + H * 0.5 - STRAP / 2, y + H * 0.5 + STRAP / 2
    u = np.concatenate([[0], np.cumsum(np.linalg.norm(np.roll(P, -1, 0) - P, axis=1))])
    V, n3, UV, T = [], [], [], []
    for k in range(m + 1):
        p, n = P[k % m], N[k % m]
        V += [(p[0], y0, p[1]), (p[0], y1, p[1])]
        n3 += [(n[0], 0, n[1])] * 2
        UV += [(u[k], STRAP), (u[k], 0)]
    for k in range(m):
        i = 2 * k
        T += [(i, i + 1, i + 3), (i, i + 3, i + 2)]
    V, n3, T = np.array(V), np.array(n3, float), np.array(T)
    f = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    if (f * n3[T].mean(1)).sum() < 0:
        T = T[:, ::-1]
    M.add(V, (0, 1, 0), np.array(UV), T, slot, (0, 0, 0, 0))
    M.N[-1] = n3
    # the seal
    k = int(np.argmax(np.linalg.norm(np.roll(P, -1, 0) - P, axis=1)))
    p, q = P[k], P[(k + 1) % m]
    ax = (q - p) / np.linalg.norm(q - p)
    c = p + (q - p) * 0.62
    n = np.array([ax[1], -ax[0]])
    n = n * np.sign(n @ (c - C.mean(0)))
    X, Z3 = np.array([ax[0], 0, ax[1]]), np.array([n[0], 0, n[1]])
    if np.cross(X, UP) @ Z3 < 0:
        X = -X
    M.box(np.array([c[0], (y0 + y1) / 2, c[1]]) + Z3 * 0.0005, X, UP, Z3, (0.034, STRAP + 0.005, 0.005), slot)


def packers(M, g):
    """Boards stood on end in the hollows between a group's drums, under the strap: the level is solid there as far as the strap reaches."""
    from scipy.spatial import ConvexHull
    C = np.array([[q["pos"][0], q["pos"][2]] for q in g], float)
    R, H, y = g[0]["size"][0] / 2, g[0]["size"][1], g[0]["pos"][1]
    order = ConvexHull(C).vertices if len(C) > 2 else np.array([0, 1])
    rng = np.random.default_rng(zlib.crc32(g[0]["name"].encode()) + 1)
    for k in range(len(order)):
        a, b = C[order[k]], C[order[(k + 1) % len(order)]]
        ax = (b - a) / np.linalg.norm(b - a)
        n = np.array([ax[1], -ax[0]])
        if len(C) > 2:
            n = n * np.sign(n @ ((a + b) / 2 - C.mean(0)))
        t = Thing((0.2, H, 0.03), rng)
        half, top = 0.098, H - rng.uniform(0.008, 0.018)
        t.board((-half, 0.0, -0.0680), (half, top, -0.0090), "board", 1, 0.002, ("-y",))
        m = t.M.arrays()
        X3, Z3 = np.array([ax[0], 0, ax[1]]), np.array([n[0], 0, n[1]])
        if np.cross(X3, UP) @ Z3 < 0:
            X3 = -X3
        B = np.array([X3, UP, Z3])
        p = (a + b) / 2 + n * R
        M.add(m["V"] @ B + np.array([p[0], y, p[1]]), (0, 1, 0), m["UV"], m["T"], "board", (0, 0, 0, 0))
        M.N[-1], M.C[-1] = m["N"] @ B, m["COL"]
    if len(C) == 4:
        # and a post in the hole in their middle: the level is solid there too, and between three drums one does not see in
        t = Thing((0.14, H, 0.14), rng)
        t.board((-0.07, 0.0, -0.07), (0.07, H - 0.008, 0.07), "board", 1, 0.003, ("-y",))
        m = t.M.arrays()
        c = C.mean(0)
        M.add(m["V"] + np.array([c[0], y, c[1]]), (0, 1, 0), m["UV"], m["T"], "board", (0, 0, 0, 0))
        M.N[-1], M.C[-1] = m["N"], m["COL"]


def bounds(q):
    """(w, h, d, yaw) of the box a thing stands in, whichever way a lying cylinder's size was written."""
    w, h, d = (float(v) for v in q["size"])
    axis, yaw = q.get("axis", "y"), float(q.get("yaw", 0.0))
    if q.get("shape") == "cyl" and axis in ("x", "z"):
        if abs(w - d) < 1e-6 and abs(h - w) > 1e-6:
            w, h, d = h, w, w                                     # written as (diameter, length, diameter)
        elif axis == "z":
            w, h, d = d, h, w                                     # its length along z
        if axis == "z":
            yaw -= 90.0                                           # its own x lies along z
    return w, h, d, yaw


def inside(q, P, side=0.03, over=0.03, under=2.0):
    """Which of the points P are in a thing's box (and what the level has built of it down into the ground)."""
    w, h, d, yaw = bounds(q)
    c, s = np.cos(np.radians(yaw)), np.sin(np.radians(yaw))
    o = np.asarray(P, float) - np.asarray(q["pos"], float)
    x, y, z = o @ np.array([c, 0, -s]), o[..., 1], o @ np.array([s, 0, c])
    return (np.abs(x) <= w / 2 + side) & (np.abs(z) <= d / 2 + side) & (y >= -under) & (y <= h + over)


def replaced(V, T, prop, props):
    """The level's faces (of those in the slot `prop`) that a model stands in for."""
    out = np.zeros(len(T), bool)
    idx = np.flatnonzero(prop)
    if not len(idx):
        return out
    P = np.asarray(V, float)[np.asarray(T)[idx]]
    for q in props:
        if q["kind"] in KINDS:
            out[idx[inside(q, P).all(1)]] = True
    return out


def nose(q, V, T, slots, slot):
    """Which end of the van is the bonnet: the end over which the level's own box stops at the waist."""
    if "prop" not in list(slots):
        return 1
    tri = V[T[slot == list(slots).index("prop")]]
    n = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    up = n[:, 1] > 0.9 * np.linalg.norm(n, axis=1)
    c = tri[up].mean(1) - np.asarray(q["pos"], float)
    yaw = np.radians(float(q.get("yaw", 0)))
    L = np.column_stack([c @ np.array([np.cos(yaw), 0, -np.sin(yaw)]), c[:, 1], c @ np.array([np.sin(yaw), 0, np.cos(yaw)])])
    w, h, d = q["size"]
    on = (np.abs(L[:, 0]) < w / 2) & (np.abs(L[:, 2]) < d / 2)
    roof = on & (L[:, 1] > 0.9 * h)
    if roof.any() and abs(L[roof][:, 0].mean()) > 0.05 * w:                  # its roof is set back from the bonnet
        return 1 if L[roof][:, 0].mean() < 0 else -1
    m = on & (L[:, 1] > 0.3) & (L[:, 1] < 0.75 * h)
    return 1 if not m.any() or L[m][:, 0].mean() >= 0 else -1


def main():
    src = sys.argv[sys.argv.index("--list") + 1] if "--list" in sys.argv else None
    props = json.load(open(src)) if src else json.load(open(os.path.join(LEVEL, "meta.json"))).get("props", [])
    if isinstance(props, dict):
        props = props["props"]
    M, K = Mesh(), Marks()
    level = None
    for q in props:
        if q["kind"] not in KINDS:
            print("no model for", q["kind"], q["name"])
            continue
        how = {}
        if q["kind"] == "van":
            if level is None:
                from world import World
                w = World.load()
                level = (w.V, w.T, w.slots, w.slot)
            how = dict(front=int(q.get("front", nose(q, *level))))
        make(M, K, q, **how)
    for g in strapped(props):
        strap(M, g)
        packers(M, g)
    a, k = M.arrays(), K.arrays()
    d = os.path.join(WORK, "geo")
    for name, what in (("extra_things.npz", a), ("skin_things.npz", k)):
        f = os.path.join(d, name)
        if len(what["T"]):
            np.savez(f, **what)
        elif os.path.exists(f):
            os.remove(f)                                          # of an earlier level
    print(len(props), "things,", len(a["T"]), "triangles,", len(k["T"]), "of marks")


if __name__ == "__main__":
    main()
