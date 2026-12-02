"""What is painted, stencilled or has run down on the place: words, figures, lines, weep holes, rust below iron. Flat on what is there (3 mm in front of it),
cut to the drawn triangles, found by the names of the obstacles (anchors.py) or by rule; a mark that does not fit is moved along, made smaller or left out.

Writes work/art/geo/skin_paint.npz (slot x_mark: game/art/shaders/mark.gdshader) and paint.json (what was put where).
  .venv/bin/python -W ignore tools/art/paintwork.py

A vertex: COLOR.rgb a quarter of the factor on what is below (paint over the mean albedo of the slot), COLOR.a how worn (0 fresh, 1 gone);
UV the cell of the letters' atlas (letters.py), 10 more for the stencil cut; UV.x from -2 to -1 a stripe (UV.x + 2 how far its edge wanders, 0.02 to 1; UV.y across
it, 1 at its edge); UV.x from -3 to -2 a run (-2 - how far across; UV.y from its top to its end); UV.x about -30 a blot (UV.x + 30 and UV.y from -1 to 1); UV.x -4.5 where water stood (UV.y 0 at its edge, 1 where it has gone out below). UV2 metres.
"""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import anchors
import cuts
import traces
from anchors import UP, area2, unit
from world import LEVEL, WORK

RAGGED = 1.3                        # a stripe's strip is so much wider than the stripe, so that its edge may wander
CONC = ["conc_smooth", "conc_worn", "conc_slab", "conc_board", "conc_pale", "conc_wall"]
STONE = ["granite", "granite_ashlar", "granite_nosing", "granite_rust", "stone_wall"]
BRICK = ["brick_wall", "brick_paving", "brick_bank", "brick_sett", "brick_infill"]
STEEL = ["steel_brown", "steel_dark", "machine_green"]
PLAIN = CONC + ["plaster", "plinth_white"]


def lin(h):
    return [(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4) for x in (int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))]


# the light is set so that bare concrete (0.17) is a middle grey: paints are old and a good deal darker than in the tin
PAINT = {"works": lin("49686b"), "white": lin("b5b1a5"), "yellow": lin("9c7427"), "red": lin("74302a"), "black": lin("1f1f20"), "blue": lin("2c4f66"), "cream": lin("a59a78"), "sand": lin("8c7b5f")}
RUN = {"silt": (0.50, 0.475, 0.425), "rust": (0.66, 0.44, 0.30), "dark": (0.50, 0.48, 0.45), "lime": (1.9, 1.88, 1.8), "algae": (0.46, 0.52, 0.33), "oil": (0.34, 0.33, 0.32), "moss": (0.34, 0.40, 0.15),
       "lichen": (1.75, 1.22, 0.36), "pale": (1.75, 1.75, 1.5), "rubber": (0.50, 0.49, 0.48), "rubber on brick": (0.30, 0.29, 0.29), "dust on brick": (1.85, 1.80, 1.72),
       "mortar": (1.42, 1.38, 1.29), "tar": (0.62, 0.62, 0.62), "cement": (0.78, 0.77, 0.75), "clay": (1.02, 0.93, 0.81), "new": (1.18, 1.16, 1.12), "damp": (0.56, 0.56, 0.51), "seal": (0.60, 0.59, 0.57), "dried": (1.66, 1.56, 1.35)}


def ragged(width):
    """How far the edge of a stripe wanders (share of half its width), and half the width of the strip that has room for it."""
    amp = float(np.clip(0.05 / (width / 2), 0.02, 0.98))
    return amp, width / 2 * (1 + 0.18 * amp + (RAGGED - 1.18) * amp)


def cut(piece, d):
    """A piece of decal() cut where d (a number per corner) changes its sign: the parts there are, below and above."""
    X, n, xy, t = piece
    if (d <= 1e-6).all() or (d >= -1e-6).all():
        return [piece]
    out = []
    for sg in (-1, 1):
        q = [[], [], []]
        for i in range(len(X)):
            j = (i + 1) % len(X)
            if d[i] * sg >= 0:
                for a, b in zip(q, (X, n, xy)):
                    a.append(b[i])
            if d[i] * d[j] < 0:
                k = d[i] / (d[i] - d[j])
                for a, b in zip(q, (X, n, xy)):
                    a.append(b[i] + (b[j] - b[i]) * k)
        if len(q[0]) >= 3:
            out.append((np.array(q[0]), np.array(q[1]), np.array(q[2]), t))
    return out


def split(piece, y):
    """A piece of decal() cut at a height: the parts there are, below and above."""
    return cut(piece, piece[0][:, 1] - y)


def part(piece, f, sg):
    """What of a piece has f(its corners) of one sign (or nothing); f is linear."""
    q = [p for p in cut(piece, f(piece[0])) if (f(p[0]).mean()) * sg > 0]
    return q[0] if q else None


class Painter:
    def __init__(self, surface, albedo, traffic=None, seed=26):
        self.s, self.albedo, self.traffic = surface, albedo, traffic
        self.meta = json.load(open(os.path.join(WORK, "geo", "letters.json")))
        self.rng = np.random.default_rng(seed)
        self.V, self.N, self.UV, self.UV2, self.C, self.T = [], [], [], [], [], []
        self.lines = {}                                                      # of stripes that go on from one another: (middle, along, half its length) of every piece
        self.n = 0
        self.glyphs, self.words, self.discs = [], [], []
        self.keeps = {}
        self.notes = {}

    # ---- pieces
    def only(self, slots):
        k = tuple(slots)
        if k not in self.keeps:
            self.keeps[k] = self.s.only(slots)
        return self.keeps[k]

    def base(self, tri, y=None):
        """Mean albedo of what is painted on (at a height: a coat may change colour there)."""
        return np.array(self.albedo.get(self.s.slots[self.s.slot[tri]], [0.18, 0.18, 0.17])[:3])

    def change(self, tri):
        """The height at which what is painted on changes colour, if it does."""
        return None

    def factor(self, paint, tri, y=None):
        if paint in RUN:
            return np.array(RUN[paint])
        a = self.base(tri, y)
        return np.clip(np.array(PAINT[paint]) / np.maximum(a, 0.01), 0.04, 3.9)

    def worn(self, X, n, wear, rub=0.55):
        w = np.full(len(X), float(wear))
        if self.traffic is not None:
            w += rub * self.traffic(X[:, 0], X[:, 2]) * np.clip((n[:, 1] - 0.2) / 0.4, 0, 1)
        return np.clip(w, 0, 1)

    def add(self, pieces, paint, wear, uv, uv2, most=1.0):
        """pieces from decal(); uv and uv2: functions of (x, y) in the frame. most: no more worn than this anywhere."""
        parts = [q for p in pieces for q in (split(p, self.change(p[3])) if paint not in RUN and self.change(p[3]) is not None else [p])]
        for X, n, xy, t in parts:
            k = len(X)
            c = np.column_stack([np.repeat(self.factor(paint, t, X[:, 1].mean())[None] / 4, k, 0), np.minimum(self.worn(X, n, wear), most)])
            self.V.append(X); self.N.append(n); self.C.append(c)
            self.UV.append(uv(xy)); self.UV2.append(uv2(xy))
            self.T.append(np.array([(0, i, i + 1) for i in range(1, k - 1)]) + self.n)
            self.n += k

    def whole(self, f, rect, keep, slots, depth=0.30, least=0.985):
        """The pieces under a rectangle if all of it is there, in sight and on one even surface; None otherwise."""
        q = self.s.decal(f, rect, keep, depth=depth)
        x0, y0, x1, y1 = rect
        a = sum(area2(xy) for _, _, xy, _ in q)
        full = (x1 - x0) * (y1 - y0)
        if not least * full <= a <= (2 - least) * full + 1e-6:
            return None
        m = 0.02
        pts = [(x, y) for x in (x0 + m, (x0 + x1) / 2, x1 - m) for y in (y0 + m, (y0 + y1) / 2, y1 - m)]
        O = np.array([f.p + f.h * x + f.u * y + f.n * 0.30 for x, y in pts])
        t, i = self.s.R.cast(O, -f.n, 0.75)
        if (i < 0).any():
            return None
        if not all(self.s.slots[self.s.slot[k]] in slots for k in i):
            return None
        own = {t_ for _, _, _, t_ in q}
        if not all(int(k) in own for k in i):
            return None
        return q

    def free(self, p, r):
        return not cuts.covers(p, 0.6 * r)[0] and all(np.linalg.norm(p - c) > 0.9 * (r + s) for c, s in self.discs)

    def free_under(self, f, w, h, gap=0.12):
        """No word, and nothing else that keeps its place, lies on a rectangle (w along f.h, h along f.u)."""
        for c, s in self.discs:
            d = c - f.p
            if abs(d @ f.n) < 0.5 and abs(d @ f.h) < w / 2 + s + gap and abs(d @ f.u) < h / 2 + s + gap:
                return False
        return True

    # ---- words
    def layout(self, text, cap, track):
        x, out = 0.0, []
        for ch in text:
            if ch == " ":
                x += 0.36 * cap
                continue
            a = self.meta[ch]["adv"] * cap
            out.append((ch, x + a / 2))
            x += a + track * cap
        w = x - track * cap
        return [(ch, c - w / 2) for ch, c in out], w

    def text(self, f, text, cap, paint, slots=PLAIN, wear=0.35, track=0.07, stencil=False, shift=4.0, small=(1.0, 0.85, 0.72), zone="", vertical=False):
        """A word with its middle at a frame. Returns how many letters were drawn (all, or none)."""
        if f is None:
            return 0
        keep = self.only(slots)
        for k in small:
            items, w = self.layout(text, cap * k, track)
            for d in sorted(np.arange(-shift, shift + 1e-6, 0.25) if shift > 0 else [0.0], key=abs):
                g = self.s.walk(f, d) if d else f
                if g is None:
                    continue
                q = self.try_text(g, items, cap * k, keep, slots)
                if q is None:
                    continue
                o = self.rng.uniform(0, 7, 2)
                for (ch, c), (fr, rect, pieces) in zip(items, q):
                    m = self.meta[ch]
                    u0, v0, u1, v1 = m["uv"]
                    bw, bh = m["box"][0] * cap * k, m["box"][1] * cap * k
                    du, dv = (u1 - u0) / bw, (v1 - v0) / bh
                    add = 10.0 if stencil else 0.0
                    self.add(pieces, paint, wear + self.rng.normal(0, 0.03), lambda xy: np.column_stack([(u0 + u1) / 2 + xy[:, 0] * du + add, (v0 + v1) / 2 - xy[:, 1] * dv]),
                             lambda xy, c=c: xy + [c + o[0], o[1]], most=0.60)
                    self.glyphs.append(dict(ch=ch, x=fr.p.tolist(), cap=cap * k))
                    self.discs.append((fr.p, 0.38 * cap * k))
                self.words.append(dict(text=text, p=g.p.round(3).tolist(), r=w / 2, cap=round(cap * k, 3), paint=paint, zone=zone, drawn=len(items), moved=round(float(d), 2)))
                return len(items)
        self.notes.setdefault("no room", []).append(text)
        return 0

    def try_text(self, g, items, cap, keep, slots):
        out = []
        for ch, c in items:
            fr = self.s.walk(g, c) if abs(c) > 1e-6 else g
            if fr is None or fr.n @ g.n < 0.2:
                return None
            x0, x1, y0, y1 = (v * cap for v in self.meta[ch]["ink"])
            m = 0.05 * cap + 0.004
            rect = (x0 - m, y0 - m, x1 + m, y1 + m)
            if not self.free(fr.p, 0.38 * cap):
                return None
            q = self.whole(fr, rect, keep, slots)
            if q is None:
                return None
            out.append((fr, rect, q))
        return out

    def shape(self, f, name, size, paint, slots=PLAIN, wear=0.35, turn=0.0, zone="", squeeze=1.0, force=False):
        """One of the atlas's shapes, so high; turn: degrees anticlockwise; squeeze: width over what it would be."""
        if f is None:
            return 0
        c, s = np.cos(np.radians(turn)), np.sin(np.radians(turn))
        fr = anchors.Frame(f.p, f.n, f.h * c + f.u * s, f.u * c - f.h * s, f.slot, f.tri)
        m = self.meta[name]
        x0, x1, y0, y1 = (v * size for v in m["ink"])
        x0, x1 = x0 * squeeze, x1 * squeeze
        g = 0.03 * size + 0.003
        rect = (x0 - g, y0 - g, x1 + g, y1 + g)
        q = self.whole(fr, rect, self.only(slots), slots) if not force else self.s.decal(fr, rect, self.only(slots))
        if not q or not self.free(f.p, 0.3 * size):
            return 0
        u0, v0, u1, v1 = m["uv"]
        bw, bh = m["box"][0] * size * squeeze, m["box"][1] * size
        o = self.rng.uniform(0, 7, 2)
        self.add(q, paint, wear, lambda xy: np.column_stack([(u0 + u1) / 2 + xy[:, 0] * (u1 - u0) / bw, (v0 + v1) / 2 - xy[:, 1] * (v1 - v0) / bh]), lambda xy: xy + o, most=0.60)
        self.discs.append((f.p, 0.35 * size))
        self.notes[name] = self.notes.get(name, 0) + 1
        return 1

    # ---- stripes and runs
    def stripe(self, f, length, width, paint, slots=PLAIN, wear=0.40, step=0.5, dash=None, once=None):
        """A painted line along the surface at one height, its middle at f. dash: (on, off) metres. Returns the length drawn.
        once: a name; where another line of that name lies already nothing is painted a second time (twice is darker)."""
        if f is None:
            return 0.0
        keep = self.only(slots)
        there = self.lines.setdefault(once, []) if once else None
        mine = []
        n = max(1, int(round(length / step)))
        ds = length / n
        o = self.rng.uniform(0, 7, 2)
        amp, hw = ragged(width)
        done = 0.0
        for side in (1, -1):
            g, gone = f, 0.0
            for i in range(n // 2 + (n % 2 if side > 0 else 0)):
                c = (i + 0.5) * ds - (ds / 2 if n % 2 else 0.0) if side > 0 else (i + 0.5) * ds + (ds / 2 if n % 2 else 0.0)
                if n % 2 and side > 0 and i == 0:
                    c = 0.0
                h = self.s.walk(g, side * (c - gone)) if c - gone > 1e-9 else g
                if h is None or h.n @ g.n < 0.75:
                    break
                g, gone = h, c
                x = side * c
                if dash and ((x + 1000 * (dash[0] + dash[1])) % (dash[0] + dash[1])) > dash[0]:
                    continue
                free = [(-ds / 2, ds / 2)]
                if there is not None:
                    for c0, hh, half in there:
                        d = c0 - g.p
                        m = float(d @ g.h)
                        if abs(m) > half + ds or abs(float(d @ g.u)) > hw or abs(float(d @ g.n)) > 0.25 or hh @ g.h < 0.75:
                            continue
                        lo, hi = m - half, m + half
                        free = [(a, b) for p, r in free for a, b in ((p, min(r, lo)), (max(p, hi), r)) if b - a > 0.01]
                    mine.append((g.p.copy(), g.h.copy(), ds / 2))
                for x0, x1 in free:
                    q = self.s.decal(g, (x0, -hw, x1, hw), keep, depth=0.12)
                    a = sum(area2(xy) for _, _, xy, _ in q)
                    if a < 0.6 * (x1 - x0) * 2 * hw:
                        continue
                    self.add(q, paint, wear, lambda xy: np.column_stack([np.full(len(xy), amp - 2.0), xy[:, 1] / (width / 2)]), lambda xy, x=x: xy + [x + o[0], o[1]])
                    done += x1 - x0
        if there is not None:
            there += mine
        return done

    def ride(self, f, length, rise, slots=PLAIN, wear=0.45, gauge=0.17, width=0.066, step=0.12, lean=0.0, dusty=False):
        """A wall ride: what the wheels smeared, from f up by rise and down again along length to the right. lean: how much higher it ends. Returns the metres drawn.
        Ribbons, whole along each line (pieces would show their joints); soft at the edges, torn along the way, they come and go as the wheels pressed more or
        less. dusty: pale (urethane on dark brick), else dark."""
        if f is None:
            return 0.0
        ok = self.mask_of(slots)
        n = max(8, int(round(length * 1.1 / step)))
        t = np.linspace(0, 1, n + 1)
        c = np.column_stack([(t - 0.5) * length, rise * (1 - (2 * t - 1) ** 2) + lean * t])
        d = np.gradient(c, axis=0)
        d /= np.linalg.norm(d, axis=1, keepdims=True)
        e = np.column_stack([-d[:, 1], d[:, 0]])
        along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))])
        hw = width / 2
        done = 0.0
        for side in (1, -1):
            o = self.rng.uniform(0, 7, 2)
            on = self.rng.uniform(0.0, 0.22), self.rng.uniform(0.76, 1.0)          # where this pair of wheels touches and leaves
            press = np.interp(t, np.linspace(0, 1, 7), self.rng.uniform(-0.28, 0.28, 7))
            m = c + e * side * gauge / 2
            rows = []
            for k in range(n + 1):
                g = self.s.on(f.p + f.h * m[k, 0] + f.u * m[k, 1], f.n, 0.12, f.h) if on[0] <= t[k] <= on[1] else None
                good = g is not None and g.n @ f.n > 0.95 and abs((g.p - f.p) @ f.n) < 0.04 and ok[g.tri]
                rows.append(g if good else None)
            k = 0
            while k <= n:
                if rows[k] is None:
                    k += 1
                    continue
                q = k
                while q < n and rows[q + 1] is not None and abs((rows[q + 1].p - rows[q].p) @ f.n) < 0.004:
                    q += 1
                if q - k >= 3:
                    X, N, uv, uv2, w = [], [], [], [], []
                    for r in range(k, q + 1):
                        g, ev = rows[r], f.h * e[r, 0] + f.u * e[r, 1]
                        taper = min(1.0, (r - k) / 2 + 0.15, (q - r) / 2 + 0.15)
                        for sg in (-1, 1):
                            X.append(g.p + ev * sg * hw + g.n * anchors.OFF); N.append(g.n)
                            uv.append((-0.75, float(sg))); uv2.append((along[r] + o[0], sg * hw + o[1]))
                            w.append(np.clip(wear + press[r] + 0.5 * (1 - taper), 0.02, 1.0))
                    on_brick = self.s.slots[self.s.slot[rows[k].tri]] in BRICK                  # its own light and dark hides what is faint
                    what = ("dust on brick" if dusty else "rubber on brick") if on_brick else "rubber"
                    C = np.column_stack([np.repeat(self.factor(what, rows[k].tri)[None] / 4, len(X), 0), np.clip(np.array(w) - (0.2 if on_brick else 0.0), 0.02, 1.0)])
                    self.V.append(np.array(X)); self.N.append(np.array(N)); self.C.append(C); self.UV.append(np.array(uv)); self.UV2.append(np.array(uv2))
                    T = []
                    for r in range(q - k):
                        a = 2 * r
                        T += [(a, a + 2, a + 1), (a + 1, a + 2, a + 3)]
                    T = np.array(T)
                    P = np.array(X)
                    if np.cross(P[T[0][1]] - P[T[0][0]], P[T[0][2]] - P[T[0][0]]) @ f.n < 0:
                        T = T[:, [0, 2, 1]]
                    self.T.append(T + self.n)
                    self.n += len(X)
                    done += along[q] - along[k]
                k = q + 1
        return done

    def tide(self, tris, y, depth, kind, wear=0.4, centre=(0.0, 0.0, 0.0), over=0.14, axis=None, down=False, dried=False):
        """Where water stood to a height: on these triangles, from that height (its edge wavers within `over` of the depth) down by depth, going out. Returns the metres of its edge.
        On the triangles themselves, so it is level on whatever shape; the noise runs round `centre` (or along an axis), so it goes on from one to the next. down: it is dark all the way down; dried: its edge is dark and below it lies what has dried (kind), all the way down."""
        c = np.asarray(centre, float)
        done = 0.0
        for t in tris:
            P, N = self.s.V[self.s.T[t]], self.s.VN[self.s.T[t]]
            if P[:, 1].min() >= y + over * depth or P[:, 1].max() <= y - depth or self.s.A[t] < 1e-7:
                continue
            at = [P[i] + (P[j] - P[i]) * (y - P[i, 1]) / (P[j, 1] - P[i, 1]) for i, j in ((0, 1), (1, 2), (2, 0)) if (P[i, 1] - y) * (P[j, 1] - y) < 0]
            if len(at) == 2:
                done += float(np.linalg.norm(at[0] - at[1]))
            parts = [(P, N, P[:, [0, 2]], t)]
            for h, sg in ((y + over * depth, -1), (y - depth, 1)):
                parts = [r for p in parts for r in split(p, h) if (r[0][:, 1].mean() - h) * sg > 0]
            for X, n, _, _ in parts:
                n = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
                if axis is not None:
                    a = X @ np.asarray(axis, float) / 9.0
                else:
                    a = np.arctan2(X[:, 2] - c[2], X[:, 0] - c[0])
                    if np.ptp(a) > np.pi:
                        a = np.where(a < 0, a + 2 * np.pi, a)
                k = len(X)
                self.V.append(X + n * anchors.OFF); self.N.append(n)
                self.C.append(np.column_stack([np.repeat(self.factor(kind, t)[None] / 4, k, 0), self.worn(X, n, wear, 0.2 if down or dried else 0.55)]))
                self.UV.append(np.column_stack([np.full(k, -4.2 if dried else -4.9 if down else -4.5), (y - X[:, 1]) / depth])); self.UV2.append(np.column_stack([a * 9.0, X[:, 1] * 1.4]))
                self.T.append(np.array([(0, i, i + 1) for i in range(1, k - 1)]) + self.n)
                self.n += k
        return done

    def floor_below(self, p, n, high, reach=0.12):
        """How high the floor is before a wall at a place on it (None: none within 6 m)."""
        t, i = self.s.R.cast([[p[0] + n[0] * reach, high, p[2] + n[2] * reach]], (0, -1, 0), 6.0)
        return None if i[0] < 0 or self.s.FN[int(i[0])][1] < 0.7 else high - float(t[0])

    def tide_along(self, tris, h, depth, kind, wear=0.4, over=0.14, step=0.7, down=True):
        """Where water ran along walls: on these upright triangles, from h over the floor before them (which may fall or step) down by depth, going out. Returns the metres of its edge."""
        done = 0.0
        for t in tris:
            P, N = self.s.V[self.s.T[t]], self.s.VN[self.s.T[t]]
            n = unit(self.s.FN[t] * [1, 0, 1])
            u = np.array([n[2], 0, -n[0]])
            s = P @ u
            off = float((P @ n).mean())
            cuts = [s.min(), *[c for c in np.arange(np.ceil(s.min() / step), np.floor(s.max() / step) + 1) * step if s.min() + 0.02 < c < s.max() - 0.02], s.max()]
            for a, b in zip(cuts[:-1], cuts[1:]):
                if b - a < 0.005:
                    continue
                q = part((P, N, P[:, [0, 2]], t), lambda X, a=a: X @ u - a, 1)
                q = part(q, lambda X, b=b: X @ u - b, -1) if q is not None else None
                if q is None:
                    continue
                high = q[0][:, 1].max() + 0.3
                at = lambda c: self.floor_below(u * c + n * off, n, high)
                e = min(0.02, (b - a) / 4)
                fa, fb = at(a + e), at(b - e)
                if fa is None or fb is None:
                    continue
                spans = [(a, b, fa, fb)]
                if abs(fa - fb) > 0.3 * (b - a) + 0.12:                    # a step in it: level on either side
                    lo, hi = a + e, b - e
                    for _ in range(9):
                        m = (lo + hi) / 2
                        fm = at(m)
                        lo, hi = (m, hi) if fm is not None and abs(fm - fa) < abs(fm - fb) else (lo, m)
                    spans = [(a, lo, fa, fa), (lo, b, fb, fb)]
                for x0, x1, f0, f1 in spans:
                    if x1 - x0 < 0.005:
                        continue
                    r = part(q, lambda X: X @ u - x0, 1)
                    r = part(r, lambda X: X @ u - x1, -1) if r is not None else None
                    if r is None:
                        continue
                    level = lambda X: f0 + (f1 - f0) * (X @ u - x0) / (x1 - x0) + h
                    d = r[0][:, 1] - level(r[0])
                    if d.min() >= over * depth or d.max() <= -depth:
                        continue
                    k = len(d)
                    e2 = [r[0][i] + (r[0][(i + 1) % k] - r[0][i]) * d[i] / (d[i] - d[(i + 1) % k]) for i in range(k) if d[i] * d[(i + 1) % k] < 0]
                    if len(e2) == 2:
                        done += float(np.linalg.norm(e2[0] - e2[1]))
                    r = part(r, lambda X: X[:, 1] - level(X) - over * depth, -1)
                    r = part(r, lambda X: X[:, 1] - level(X) + depth, 1) if r is not None else None
                    if r is None:
                        continue
                    X, m = r[0], r[1] / np.maximum(np.linalg.norm(r[1], axis=1, keepdims=True), 1e-9)
                    k = len(X)
                    self.V.append(X + m * anchors.OFF); self.N.append(m)
                    self.C.append(np.column_stack([np.repeat(self.factor(kind, t)[None] / 4, k, 0), np.full(k, float(wear))]))
                    self.UV.append(np.column_stack([np.full(k, -4.9 if down else -4.5), (level(X) - X[:, 1]) / depth])); self.UV2.append(np.column_stack([X @ u, X[:, 1] * 1.4]))
                    self.T.append(np.array([(0, i, i + 1) for i in range(1, k - 1)]) + self.n)
                    self.n += k
        return done

    def mask_of(self, slots):
        k = ("mask", *slots)
        if k not in self.keeps:
            self.keeps[k] = self.s.mask(slots)
        return self.keeps[k]

    def line(self, p, q, width, paint, slots, wear=0.45, n=UP, dash=None):
        """A straight line on a level floor between two points."""
        p, q = np.asarray(p, float), np.asarray(q, float)
        L = np.linalg.norm(q - p)
        h = (q - p) / L
        o = self.rng.uniform(0, 7, 2)
        amp, hw = ragged(width)
        cuts = [(0.0, L)] if not dash else [(a, min(a + dash[0], L)) for a in np.arange(0, L, dash[0] + dash[1])]
        for a, b in cuts:
            f = anchors.Frame(p + h * (a + b) / 2, np.asarray(n, float), h, np.cross(n, h))
            d = (b - a) / 2
            pieces = self.s.decal(f, (-d, -hw, d, hw), self.only(slots), depth=0.04, cos=0.97)
            self.add(pieces, paint, wear, lambda xy: np.column_stack([np.full(len(xy), amp - 2.0), xy[:, 1] / (width / 2)]), lambda xy, a=a: xy + [a + o[0], o[1]])

    def up(self, f, lo, hi, x0, x1, paint, slots, wear, step=0.25, edge=0.02):
        """A painted field on a slope, from lo to hi metres up it from f, x0 to x1 metres to the right."""
        keep = self.only(slots)
        n = max(1, int(round((hi - lo) / step)))
        ds = (hi - lo) / n
        mid, w = (x0 + x1) / 2, x1 - x0
        o = self.rng.uniform(0, 7, 2)
        amp, hw = ragged(w)
        g, gone = f, 0.0
        for i in range(n):
            c = lo + (i + 0.5) * ds
            g2 = self.s.climb(g, c - gone) if abs(c - gone) > 1e-6 else g
            if g2 is None:
                return
            g, gone = g2, c
            q = self.s.decal(g, (mid - hw, -ds / 2, mid + hw, ds / 2), keep, depth=0.12)
            self.add(q, paint, wear, lambda xy: np.column_stack([np.full(len(xy), amp - 2.0), (xy[:, 0] - mid) / (w / 2)]), lambda xy, c=c: xy + [o[0], o[1] + c])

    def blot(self, f, size, kind, slots=PLAIN, wear=0.2, squeeze=1.0, least=0.6):
        """A patch with a ragged edge (lichen, moss, oil), so wide, on an even surface."""
        if f is None or not self.free(f.p, 0.25 * size):
            return 0
        w, h = size / 2, size / 2 * squeeze
        a = self.rng.uniform(0, 2 * np.pi)
        c, s = np.cos(a), np.sin(a)
        fr = anchors.Frame(f.p, f.n, f.h * c + f.u * s, f.u * c - f.h * s, f.slot, f.tri)
        q = self.s.decal(fr, (-w, -h, w, h), self.only(slots), depth=0.06, cos=0.9)
        if sum(area2(xy) for _, _, xy, _ in q) < least * 4 * w * h:
            return 0
        o = self.rng.uniform(0, 7, 2)
        self.add(q, kind, wear, lambda xy: np.column_stack([xy[:, 0] / w - 30.0, xy[:, 1] / h]), lambda xy: xy + o)
        self.notes[kind] = self.notes.get(kind, 0) + 1
        return 1

    def run(self, f, width, length, kind, slots=PLAIN, wear=0.2, step=0.22):
        """What has run down from f: width and length in metres. Stops where the surface turns or ends."""
        if f is None:
            return 0.0
        keep = self.only(slots)
        n = max(1, int(round(length / step)))
        ds = length / n
        o = self.rng.uniform(0, 7, 2)
        g, gone, done = f, 0.0, 0
        rows = []
        for i in range(n):
            c = (i + 0.5) * ds
            h = self.s.climb(g, -(c - gone))
            if h is None or h.n @ g.n < 0.85 or h.p[1] > g.p[1] + 1e-4:
                break
            g, gone = h, c
            q = self.s.decal(g, (-width / 2, -ds / 2, width / 2, ds / 2), keep, depth=0.10)
            if sum(area2(xy) for _, _, xy, _ in q) < 0.8 * ds * width:
                break
            rows.append((c, q))
        if not rows:
            return 0.0
        L = rows[-1][0] + ds / 2
        for c, q in rows:
            self.add(q, kind, wear, lambda xy, c=c: np.column_stack([-2.0 - np.clip(xy[:, 0] / width + 0.5, 0, 1), np.clip((c - xy[:, 1]) / L, 0, 1)]), lambda xy, c=c: np.column_stack([xy[:, 0] + o[0], c - xy[:, 1] + o[1]]))
        return L

    # ---- out
    def cull(self, gap=0.05):
        """Leave out what lies under something else that is drawn close in front of it (a nosing, a plate)."""
        if not self.T:
            return 0
        V, N, T = np.vstack(self.V), np.vstack(self.N), np.vstack(self.T)
        c, n = V[T].mean(1), N[T].mean(1)
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        t, i = self.s.R.cast(c + n * gap, -n, 4 * gap)
        bad = (t - gap < 0.001) | (i < 0)
        self.T = [T[~bad]]
        self.notes["under something"] = int(bad.sum())
        return int(bad.sum())

    def arrays(self):
        z = lambda l, k: np.vstack(l) if l else np.zeros((0, k))
        T = np.vstack(self.T) if self.T else np.zeros((0, 3), int)
        return dict(V=z(self.V, 3), N=z(self.N, 3), UV=z(self.UV, 2), UV2=z(self.UV2, 2), COL=np.clip(z(self.C, 4), 0, 1), T=T, slot=np.zeros(len(T), int), slots=np.array(["x_mark"]))


def weld(a):
    """The same marks, every corner that is the same one kept once (pieces that were cut from one surface share theirs; the card works out each corner it is given)."""
    key = np.column_stack([np.round(a["V"] * 1e5), np.round(a["N"] * 500), np.round(a["UV"] * 4096), np.round(a["UV2"] * 512), np.round(a["COL"] * 2047)]).astype(np.int64)
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    order = np.argsort(first)                                                # as they came: what is near in the picture stays near in memory
    new = np.empty(len(first), int)
    new[order] = np.arange(len(first))
    T = new[inv.reshape(-1)][a["T"]]
    ok = (T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 2] != T[:, 0])
    out = {k: np.asarray(a[k])[first[order]] for k in ("V", "N", "UV", "UV2", "COL")}
    return dict(out, T=T[ok], slot=np.asarray(a["slot"])[ok], slots=a["slots"])


def traffic_map():
    import cv2
    q = json.load(open(os.path.join(WORK, "out", "traffic.json")))
    im = cv2.imread(os.path.join(WORK, "out", "traffic.png"), 0).astype(float) / 255

    def at(x, z):
        i = np.clip(((z - q["z"]) / q["sz"] * im.shape[0]).astype(int), 0, im.shape[0] - 1)
        j = np.clip(((x - q["x"]) / q["sx"] * im.shape[1]).astype(int), 0, im.shape[1] - 1)
        return im[i, j]
    return at


# ---------------------------------------------------------------- what goes where
# (obstacle, how far along it, how far up it, words, cap height, paint, how worn); a tuple of more words: lines below one another
WORDS = [
    # the levee: the works' name and its warnings, in capitals a man high, as they stand on dam faces
    ("Levee Bank Five", 0.50, 0.52, "DEEP WATER", 1.00, "white", 0.30),
    ("Levee Bank Four", 0.50, 0.50, "TAILRACE", 1.25, "white", 0.28),
    ("Levee Bank Three", 0.50, 0.52, "LOWER CHANNEL", 0.95, "white", 0.30),
    ("Levee Bank Two", 0.52, 0.52, "NO MOORING", 0.85, "white", 0.32),
    ("Levee Bank One", 0.45, 0.56, "DANGER", 0.85, "white", 0.30),
    ("Levee Bank One", 0.45, 0.26, "SUDDEN WATER", 0.45, "white", 0.34),
    ("West Drain", 0.50, 0.70, "DRAIN 2", 0.36, "white", 0.35),
    ("East Drain", 0.50, 0.70, "DRAIN 1", 0.36, "white", 0.35),
    ("Landing Stage", 0.55, 0.60, "LANDING", 0.60, "white", 0.38),
    ("Outfall East Wall", 0.50, 0.58, "OUTFALL", 0.62, "white", 0.30),
    ("Outfall North Wall", 0.45, 0.60, "STAND CLEAR", 0.42, "white", 0.32),
    ("Outfall South Wall", 0.40, 0.60, "NO ENTRY", 0.60, "white", 0.36),
    # the forebay
    ("Overflow Sill", 0.50, 0.52, "OVERFLOW", 0.52, "white", 0.38),
    ("Screens Quarter", 0.50, 0.52, "SCREENS", 0.46, "white", 0.38),
    ("Guide Wall", 0.30, 0.52, "KEEP CLEAR OF THE TROLLEY", 0.17, "white", 0.42),
    ("Rake Kerb", 0.50, 0.52, "RAKE", 0.20, "white", 0.42),
    ("Intake Nose", 0.50, 0.66, "INTAKE", 0.50, "red", 0.28),
    ("Basin North Wall", 0.50, 0.50, "FOREBAY", 0.80, "white", 0.38),
    ("Basin East Wall", 0.50, 0.50, "1.8 M", 0.60, "white", 0.38),
    ("Basin South-east Corner", 0.62, 0.50, "2.2 M", 0.42, "white", 0.4),
    ("Basin Shoulder", 0.55, 0.50, "1.8 M", 0.42, "white", 0.4),
    # the bowls of the hall
    ("Pit One", 0.26, 0.62, "PIT 1", 0.42, "white", 0.30),
    ("Pit Two", 0.50, 0.62, "PIT 2", 0.48, "white", 0.30),
    # the banks below the terrace: one number each, for who skates towards them
    ("West Draft Bank", 0.50, 0.55, "1", 1.25, "white", 0.36),
    ("Middle Draft Bank", 0.50, 0.55, "2", 1.25, "white", 0.36),
    ("East Draft Bank", 0.50, 0.55, "3", 1.25, "white", 0.36),
    # the spillway
    ("Spillway Chute", 0.50, 0.50, "KEEP OFF", 0.95, "white", 0.50),
    ("Crest Sill", 0.50, 0.50, "CREST", 0.26, "white", 0.42),
    ("Flip Landing", 0.50, 0.50, "STOP", 0.80, "white", 0.50),
    # the bend
    ("The Elbow", 0.50, 0.52, "NO SWIMMING", 0.50, "white", 0.34),
    ("The Elbow", 0.14, 0.50, "90", 0.55, "white", 0.36),
    ("Gable Quarter", 0.50, 0.50, "YARD 2", 0.60, "black", 0.30),
    ("The Fan", 0.50, 0.50, "SILT", 0.80, "white", 0.42),
    ("Undercroft Bank West", 0.12, 0.55, "DRAFT TUBES", 0.40, "white", 0.34),
    ("Undercroft Bank East", 0.50, 0.55, "TUBE 3", 0.40, "white", 0.34),
]
# what is read by whoever comes down it
DOWN = ("Spillway Chute",)
for _k in range(1, 7):
    WORDS.append(("Baffle %d" % _k, 0.5, 0.5, "%d" % _k, 0.30, "white", 0.30))


def floor_frame(P, x, z, y, look):
    """A frame on the ground below (x, y, z) for who comes along look: what is written reads upwards that way."""
    t, i = P.R.cast([[x, y, z]], (0, -1, 0), 12)
    if i[0] < 0:
        return None
    k = int(i[0])
    p = np.array([x, y - t[0], z])
    n = P.smooth(k, p)
    if n[1] < 0.8:
        return None
    h = np.cross(unit(look), UP)
    return anchors.frame(p, n, P.slots[P.slot[k]], k, h)


def fixed_to_walls():
    """(V, T) of what dress.py, wear.py, things.py and props.py have put on the drawn world: paint must not lie behind it."""
    V, T, n = [], [], 0
    for f in ("dress", "wear", "things", "props"):
        p = os.path.join(WORK, "geo", "extra_%s.npz" % f)
        if os.path.exists(p):
            a = np.load(p)
            V.append(a["V"].astype(float)); T.append(a["T"] + n)
            n += len(a["V"])
    return np.vstack(V), np.vstack(T)


class Work(Painter):
    def __init__(self, place, albedo, traffic=None):
        super().__init__(place, albedo, traffic)
        self.P = place
        import coats
        g = np.load(os.path.join(WORK, "geo", "world.npz"))
        info = json.load(open(os.path.join(WORK, "geo", "world.json")))
        self.coat, self.coat_names = coats.apply(g, info)
        self.colors = {k: (y, np.array(lin(a)) * 0.9, np.array(lin(b)) * 0.9) for k, (y, a, b) in coats.COLORS.items()}

    def base(self, tri, y=None):
        n = self.coat_names[self.coat[tri]]
        if n in self.colors:
            at, a, b = self.colors[n]
            return a if (self.P.V[self.P.T[tri]][:, 1].mean() if y is None else y) < at else b
        return super().base(tri)

    def change(self, tri):
        q = self.colors.get(self.coat_names[self.coat[tri]])
        return q[0] if q and q[0] < 1e8 else None

    def zone(self, name):
        return self.P.zone_of.get(name, "")

    def words_on(self):
        P = self.P
        for name, at, rise, text, cap, paint, wear in WORDS:
            if name not in P.names:
                self.notes.setdefault("no such obstacle", []).append(name)
                continue
            what = "slope" if P.kinds[name] in ("bank", "quarter", "hip", "bowl", "kicker", "bump") else "wall"
            sides = [None] if what == "slope" else [(-1, 0, 0), (1, 0, 0)]
            for sd in sides:
                f = P.spot(name, at, rise=rise, side=sd, what=what)
                if f is not None and name in DOWN:
                    f = anchors.Frame(f.p, f.n, -f.h, -f.u, f.slot, f.tri)
                self.text(f, text, cap, paint, CONC + STONE, wear=wear, zone=self.zone(name), shift=3.0 if what == "slope" else 0.3)

    def levee(self):
        """The high water's red line, figures along the top, weep holes."""
        P = self.P
        banks = [n for n in P.names if P.kinds[n] in ("bank", "hip") and P.zone_of[n] == "outfall" and not n.startswith("Outfall") and P.heights(n)[1] - P.heights(n)[0] > 2.0]
        years = ["1928", "1953"]
        for k, n in enumerate(banks):
            L = P.length(n)
            f = P.spot(n, 0.5, rise=0.84)
            self.stripe(f, L - 0.02, 0.40, "red", CONC, wear=0.30)
            for d in (-0.265, 0.265):
                self.stripe(P.climb(f, d) if f is not None else None, L - 0.02, 0.05, "white", CONC, wear=0.34)
            f = P.spot(n, 0.10, rise=0.84)
            self.text(P.climb(f, -0.50) if f is not None else None, years[k % 2], 0.30, "white", CONC, wear=0.25, zone=self.zone(n), shift=0.8, small=(1.0,))
            f = P.spot(n, 0.92, rise=0.10)
            self.text(f, "%d" % (20 * (k + 1)), 0.24, "white", CONC, wear=0.36, zone=self.zone(n), shift=0.6, small=(1.0,))
            for at in ((0.26, 0.80) if L > 16 else (0.22,) if L > 6 else ()):
                self.staff(n, at)

    def staff(self, n, at, w=0.34):
        """A water gauge painted up a bank: white, with black fields a quarter of a metre high, and a figure at every metre."""
        P = self.P
        f = P.spot(n, at, rise=0.20)
        if f is None or not all(np.linalg.norm(f.p + f.u * 0.8 - c) > 0.9 + s for c, s in self.discs):
            return
        y1 = P.heights(n)[0] + 0.76 * (P.heights(n)[1] - P.heights(n)[0])
        top = (y1 - f.p[1]) / max(f.u[1], 0.2)
        if top < 0.8:
            return
        self.up(f, 0.0, top, -w / 2, w / 2, "white", CONC, 0.26)
        for k in range(int(top / 0.25)):
            side = (0.012, w / 2 - 0.02) if k % 2 else (-w / 2 + 0.02, -0.012)
            self.up(f, k * 0.25 + 0.01, k * 0.25 + 0.24, side[0], side[1], "black", CONC, 0.22)
        for k in range(int(top)):
            g = P.climb(f, k + 0.5)
            g = P.walk(g, w / 2 + 0.22) if g is not None else None
            self.text(g, "%d" % (k + 1), 0.26, "white", CONC, wear=0.28, zone=self.zone(n), shift=0.0, small=(1.0,))
        for k in range(int(top / 0.5) + 1):
            g = P.climb(f, k * 0.5) if k else f
            if g is not None:
                self.discs.append((g.p, 0.35))

    def weeps(self):
        """Holes that let a wall drain, and what has come out of them: along every concrete slope over 2 m high."""
        P = self.P
        for n in P.names:
            if P.kinds[n] not in ("bank", "quarter") or P.zone_of[n] not in ("outfall", "channel", "elbow", "basin"):
                continue
            q = P.face(n)
            if q is None:
                continue
            y0, y1 = P.heights(n)
            if y1 - y0 < 2.0 or self.P.s.slots[0] is None:
                continue
            L = P.length(n)
            m = int(L / 2.6)
            for k in range(m):
                f = P.spot(n, (k + 0.5) / max(m, 1), rise=0.34 + self.rng.normal(0, 0.004))
                if f is None or f.slot not in CONC:
                    continue
                if not all(np.linalg.norm(f.p - c) > 0.55 + s for c, s in self.discs):
                    continue
                if self.shape(f, "disc", 0.085, "black", CONC, wear=0.0):
                    kind = "lime" if self.rng.random() < 0.55 else "rust"
                    self.run(P.climb(f, -0.03), self.rng.uniform(0.10, 0.20), self.rng.uniform(0.4, 1.0), kind, CONC, wear=self.rng.uniform(0.1, 0.4))

    def below_iron(self):
        """Rust below every iron coping, dark water below every lip."""
        P = self.P
        edges = json.load(open(os.path.join(anchors.LEVEL, "edges.json")))
        n = 0
        for e in edges:
            if e["kind"] not in ("coping",):
                continue
            p = np.array(e["pts"], float)
            out = unit(np.array(e["out"], float)) if np.linalg.norm(e["out"]) > 0.1 else None
            seg = np.linalg.norm(np.diff(p, axis=0), axis=1)
            s = np.concatenate([[0], np.cumsum(seg)])
            x = self.rng.uniform(0.1, 0.8)
            while x < s[-1]:
                k = min(int(np.searchsorted(s, x, side="right")) - 1, len(seg) - 1)
                q = p[k] + (p[k + 1] - p[k]) * (x - s[k]) / max(seg[k], 1e-9)
                d = unit(p[k + 1] - p[k])
                best = None
                for sd in (1, -1):
                    o = unit(np.cross(UP, d)) * sd
                    f = P.on(q - UP * 0.14 + o * 0.02, o, 0.25)
                    if f is not None and f.slot in CONC and 0.02 < f.n[1] < 0.8 and f.n @ o > 0.3:
                        best = f if best is None or np.linalg.norm(f.p - q) < np.linalg.norm(best.p - q) else best
                if best is not None:
                    w = self.rng.choice([0.05, 0.08, 0.12, 0.2], p=[0.3, 0.3, 0.25, 0.15])
                    kind = "rust" if self.rng.random() < 0.6 else "dark"
                    self.run(best, w * (1.0 if kind == "rust" else 1.8), self.rng.gamma(3.0, 0.22) + 0.15, kind, CONC, wear=self.rng.uniform(0.0, 0.5))
                    n += 1
                x += self.rng.gamma(2.0, 0.30)
        self.notes["runs below copings"] = n

    def lips(self):
        """Dark water from the top of banks that have no iron on them."""
        P = self.P
        n = 0
        for name in P.names:
            if P.kinds[name] not in ("bank", "hip") or P.zone_of[name] not in ("outfall", "spillway", "elbow", "terrace", "channel"):
                continue
            if P.face(name) is None:
                continue
            L = P.length(name)
            x = self.rng.uniform(0.1, 0.8)
            while x < L:
                f = P.spot(name, x / L, rise=0.975)
                if f is not None and f.slot in CONC and f.n[1] < 0.93:
                    kind = "dark" if self.rng.random() < 0.75 else "lime"
                    self.run(f, self.rng.uniform(0.12, 0.55), self.rng.gamma(3.0, 0.35) + 0.2, kind, CONC, wear=self.rng.uniform(0.15, 0.6))
                    n += 1
                x += self.rng.gamma(2.0, 0.55)
        self.notes["runs below lips"] = n

    def outfall(self):
        """A signal band below the coping of the outfall's walls."""
        P = self.P
        for n in P.names:
            if P.zone_of[n] == "outfall" and P.kinds[n] in ("quarter", "hip") and n.startswith("Outfall"):
                f = P.spot(n, 0.5, rise=0.86)
                self.stripe(f, P.length(n) * 1.35, 0.24, "red", CONC, wear=0.32, once="outfall")

    def bands(self):
        """The works' colour along the lip of what is ridden in the channel and at the bend, yellow in the yard."""
        P = self.P
        for n in P.names:
            if P.kinds[n] not in ("quarter", "bank", "hip"):
                continue
            paint = {"elbow": "works", "channel": "works"}.get(P.zone_of[n])
            if n.startswith("Forecourt Bank"):
                paint = "yellow"
            if paint is None or P.face(n) is None:
                continue
            y0, y1 = P.heights(n)
            f = P.spot(n, 0.5, rise=0.86, side=None)
            L = P.length(n)
            round_ = n.startswith("Viaduct Pier")
            if f is None and round_:
                f = P.spot(n, 0.5, rise=0.86, side=(0, 0, 1))
            self.stripe(f, L * np.pi if round_ else L * (1.35 if n == "The Elbow" else 0.99), 0.24 if not round_ else 0.16, paint, CONC, wear=0.30, once="band " + paint)

    def green(self):
        """Algae and moss from the tops of walls where water comes over them or stands behind them."""
        P = self.P
        n = 0
        for zone, dens in (("fishladder", 1.5), ("spillway", 1.0), ("penstocks", 0.8)):
            if zone not in P.zones:
                continue
            for w in P.s.walls(slots=CONC + STONE, zones=[zone], min_len=1.0, min_h=0.3, min_area=0.5):
                m = self.rng.poisson((w["u1"] - w["u0"]) * dens * (1.35 if w["n"][2] < -0.3 or w["n"][0] > 0.3 else 0.8))
                for u in self.rng.uniform(w["u0"] + 0.1, w["u1"] - 0.1, m):
                    # the top of it there: from above, down
                    y = self.top_of(w, u)
                    if y is None:
                        continue
                    f = P.on(P.s.on(w, u, y - 0.03), w["n"], 0.12)
                    if f is None or f.slot not in CONC + STONE or f.n @ w["n"] < 0.9:
                        continue
                    L = self.rng.gamma(3.0, 0.22) + 0.15
                    self.run(f, float(self.rng.choice([0.14, 0.26, 0.45, 0.7], p=[0.25, 0.3, 0.3, 0.15])), L, "moss" if self.rng.random() < 0.45 else "algae", CONC + STONE, wear=self.rng.uniform(0.0, 0.35))
                    n += 1
        self.notes["green runs"] = n

    def top_of(self, w, u):
        """How high a wall is drawn at u."""
        s = self.P.s
        for y in np.arange(w["y1"] - 0.02, w["y0"], -0.12):
            if s.flat(w, u, y, 0.10, 0.02).all():
                lo, hi = y, min(y + 0.12, w["y1"])
                for _ in range(4):
                    m = (lo + hi) / 2
                    if s.flat(w, u, m, 0.10, 0.02).all():
                        lo = m
                    else:
                        hi = m
                return float(lo)
        return None

    def lichen(self):
        """Golden and pale lichen on the walls of the fish ladder and along the river, where nobody rides."""
        P = self.P
        zs = [P.zones.index(z) for z in ("fishladder",) if z in P.zones]
        k = P.mask(CONC + STONE) & np.isin(P.zone, zs) & (P.A > 1e-4)
        c = P.V[P.T].mean(1)
        k &= (P.FN[:, 1] > -0.2)
        if self.traffic is not None:
            k &= ~((P.FN[:, 1] > 0.5) & (self.traffic(c[:, 0], c[:, 2]) > 0.12))
        idx = np.flatnonzero(k)
        if not len(idx):
            return
        # where the sun and the rain come: more on tops and on what looks south and west
        w = P.A[idx] * np.clip(0.35 + 0.35 * P.FN[idx, 1] + 0.35 * P.FN[idx, 2] - 0.15 * P.FN[idx, 0], 0.15, 1)
        n = int(min(420, w.sum() * 1.4))
        for t in self.rng.choice(idx, n, p=w / w.sum()):
            b = self.rng.dirichlet([1, 1, 1])
            p = b @ P.V[P.T[t]]
            f = anchors.frame(p, P.FN[t], P.slots[P.slot[t]], int(t))
            kind = "lichen" if self.rng.random() < 0.72 else "pale"
            for j in range(self.rng.integers(1, 5)):
                g = f if j == 0 else P.on(p + f.h * self.rng.normal(0, 0.22) + f.u * self.rng.normal(0, 0.22), f.n, 0.05)
                if g is not None and g.n @ f.n > 0.98:
                    self.blot(g, float(np.clip(self.rng.gamma(2.4, 0.11), 0.07, 0.8)), kind, CONC + STONE, wear=self.rng.uniform(0.0, 0.35))

    def pits(self):
        for n in ("Pit One", "Pit Two"):
            if n in self.P.names:
                f = self.P.spot(n, 0.5, rise=0.80)
                r = self.P.length(n) / 2
                self.stripe(f, 2 * np.pi * r * 0.97, 0.06, "red", CONC, wear=0.34)

    # ---- floors
    def words_floor(self, x, z, y, look, text, cap, paint, slots, wear=0.45, zone="", shift=1.0):
        return self.text(floor_frame(self.P, x, z, y, look), text, cap, paint, slots, wear=wear, zone=zone, shift=shift)

    def hatch(self, x0, z0, x1, z1, y, paint, slots, width=0.10, gap=0.62, wear=0.5):
        """A box with diagonals in it, on a level floor."""
        for a, b in (((x0, z0), (x1, z0)), ((x1, z0), (x1, z1)), ((x1, z1), (x0, z1)), ((x0, z1), (x0, z0))):
            self.line((a[0], y, a[1]), (b[0], y, b[1]), width, paint, slots, wear)
        W, H = x1 - x0, z1 - z0
        for c in np.arange(gap, W + H, gap * np.sqrt(2)):
            p = (x0 + min(c, W), z0 + max(0.0, c - W))
            q = (x0 + max(0.0, c - H), z0 + min(c, H))
            if np.hypot(p[0] - q[0], p[1] - q[1]) > 0.25:
                self.line((p[0], y, p[1]), (q[0], y, q[1]), width, paint, slots, wear)

    def forecourt(self):
        """The yard: bays at the foot of the steps, boxes to be kept clear, lines round what stands on it, a line before the drop."""
        P, F = self.P, ["conc_slab", "conc_smooth", "conc_worn"]
        z = "forecourt"
        if "Lower Eight" in P.names:
            lo, hi = P.box("Lower Eight")
            cx, z0 = (lo[0] + hi[0]) / 2, hi[2] + 1.9
            y = self.ground(cx, z0 + 1, 4.0)
            w, d, n = 3.6, 5.6, 3
            x0 = cx - n * w / 2
            for k in range(n + 1):
                self.line((x0 + k * w, y, z0), (x0 + k * w, y, z0 + d), 0.10, "yellow", F, 0.42)
            self.line((x0, y, z0), (x0 + n * w, y, z0), 0.10, "yellow", F, 0.42)
            for k in range(n):
                self.words_floor(x0 + (k + 0.5) * w, z0 + 1.6, y + 0.5, (0, 0, 1), "%d" % (k + 1), 1.15, "white", F, 0.40, z)
            self.words_floor(cx, z0 + d + 0.75, y + 0.5, (0, 0, 1), "NO PARKING", 0.62, "yellow", F, 0.42, z)
            for k in range(n):
                for j in range(3):
                    g = floor_frame(P, x0 + (k + 0.5) * w + self.rng.normal(0, 0.35), z0 + 3.6 + self.rng.normal(0, 0.8), y + 0.5, (0, 0, 1))
                    self.blot(g, self.rng.uniform(0.35, 1.0), "oil", F, wear=self.rng.uniform(0.1, 0.35))
        if "Transformer Pads" in P.names:
            lo, hi = P.box("Transformer Pads")
            m = 0.42
            y = self.ground(lo[0] - m, lo[2] - m, 4.0)
            q = [(lo[0] - m, lo[2] - m), (hi[0] + m, lo[2] - m), (hi[0] + m, hi[2] + m), (lo[0] - m, hi[2] + m)]
            for k in range(4):
                a, b = q[k], q[(k + 1) % 4]
                self.line((a[0], y, a[1]), (b[0], y, b[1]), 0.11, "yellow", F, 0.40)
            self.words_floor((lo[0] + hi[0]) / 2, hi[2] + m + 0.55, y + 0.5, (0, 0, -1), "TRANSFORMERS", 0.34, "yellow", F, 0.36, z)
        if "The Mosaic" in P.names:
            lo, hi = P.box("The Mosaic")
            way = traces.rail_way()
            self.ribbon(way, 1.25, "cement", 0.30, F)                         # let into the floor when it was there already
            for sd in (-1, 1):
                d = np.gradient(way, axis=0)
                d /= np.linalg.norm(d, axis=1, keepdims=True)
                self.ribbon(way + np.column_stack([-d[:, 1], d[:, 0]]) * sd * traces.RAILS["gauge"] / 2, 0.22, "rust", 0.30, F)
            self.court(hi[0] + 0.9, (lo[2] + hi[2]) / 2 - 2.0, hi[0] + 8.3, (lo[2] + hi[2]) / 2 + 6.7, self.ground(hi[0] + 4.0, (lo[2] + hi[2]) / 2, 4.0), F)
            self.roundel((lo[0] + hi[0]) / 2 + 4.4, (lo[2] + hi[2]) / 2 - 0.5, 4.0, (0, 0, 1), "5", F, z)
        # before the hall's western door
        for w in P.s.walls(slots=["brick_wall"], min_len=8, min_h=4, min_area=40):
            if w["n"][0] > -0.9 or not len(P.s.arcs(w)):
                continue
            a = max(P.s.arcs(w), key=lambda q: q["r"])
            c = P.s.on(w, a["c"][0], 0.0)
            hw = min(a["r"] * 0.78, 2.5)
            y = self.ground(c[0] - 2.0, c[2], 4.0)
            self.hatch(c[0] - 4.6, c[2] - hw, c[0] - 0.75, c[2] + hw, y, "yellow", F)
            # (on either side of the rails)
            zr = traces.RAILS["start"][1]
            self.words_floor(c[0] - 5.2, zr - 1.30, y + 0.5, (1, 0, 0), "KEEP", 0.50, "yellow", F, 0.40, z)
            self.words_floor(c[0] - 5.2, zr + 1.55, y + 0.5, (1, 0, 0), "CLEAR", 0.50, "yellow", F, 0.40, z)
            break
        for n in ("Forecourt Bank West", "Forecourt Bank East", "The Elbow"):
            if n in P.names:
                self.lip_line(n, 0.55, 0.12, "yellow", F, 0.44)

    def court(self, x0, z0, x1, z1, y, slots, end=1):
        """Half a court for a ball, that those who work here painted on their yard, years ago: the ground in red, the key in the works' green, its lines white.
        end: which of the two short sides (1: z1) the key lies at."""
        P = self.P
        W, H = x1 - x0, z1 - z0
        cx = (x0 + x1) / 2
        ze = z1 if end > 0 else z0
        zo = z0 if end > 0 else z1
        s = -1.0 if end > 0 else 1.0
        kw, kl, r = 1.8, 0.48 * H, 1.5
        # rolled on in lanes, each worn its own way; the key by itself, on the bare floor
        lanes = [(x0, cx - kw, 2), (cx + kw, x1, 2)]
        for a, b, n in lanes:
            for k in range(n):
                x = a + (k + 0.5) * (b - a) / n
                self.line((x, y, z0), (x, y, z1), (b - a) / n, "red", slots, 0.46 + 0.05 * (k % 2))
        for sd in (-0.5, 0.5):
            self.line((cx + sd * kw, y, zo), (cx + sd * kw, y, ze + s * kl), kw, "red", slots, 0.48 + 0.04 * sd)
        self.line((cx, y, ze + s * 0.06), (cx, y, ze + s * kl), 2 * kw, "works", slots, 0.40)
        L = 0.065

        def white(a, b):
            self.line((a[0], y, a[1]), (b[0], y, b[1]), L, "white", slots, 0.36)
        for a, b in (((x0, z0), (x1, z0)), ((x1, z0), (x1, z1)), ((x1, z1), (x0, z1)), ((x0, z1), (x0, z0))):
            white(a, b)
        for sd in (-1, 1):
            white((cx + sd * kw, ze), (cx + sd * kw, ze + s * kl))
        white((cx - kw, ze + s * kl), (cx + kw, ze + s * kl))

        def arc(c, rad, a0, a1, m):
            q = [(c[0] + rad * np.cos(a), c[1] + rad * np.sin(a)) for a in np.linspace(a0, a1, m + 1)]
            for a, b in zip(q[:-1], q[1:]):
                if x0 <= min(a[0], b[0]) and max(a[0], b[0]) <= x1:
                    white(a, b)
        base = np.pi / 2 * s
        arc((cx, ze + s * kl), r, base - np.pi / 2, base + np.pi / 2, 14)
        rad = min(0.5 * W - 0.35, 0.8 * H)
        arc((cx, ze + s * 1.2), rad, base - np.pi / 2, base + np.pi / 2, 30)
        for sd in (-1, 1):
            white((cx + sd * rad, ze), (cx + sd * rad, ze + s * 1.2))
        self.notes["court"] = 1

    def lip_line(self, name, back, width, paint, slots, wear):
        """A line on the level ground behind the top of a bank."""
        P = self.P
        L = P.length(name)
        m = max(2, int(L / 0.6))
        pts = []
        for k in range(m + 1):
            f = P.spot(name, min(max(k / m, 0.004), 0.996), rise=0.97)
            if f is None:
                pts.append(None)
                continue
            o = unit(f.n * [1, 0, 1])
            top = P.heights(name)[1]
            p = f.p - o * (back + 0.1)
            g = floor_frame(P, p[0], p[2], top + 0.4, (0, 0, 1))
            pts.append(None if g is None or g.n[1] < 0.995 or abs(g.p[1] - top) > 0.05 or g.slot not in slots else g.p)
        for a, b in zip(pts[:-1], pts[1:]):
            if a is not None and b is not None and 0.2 < np.linalg.norm(b - a) < 1.4:
                self.line(a, b, width, paint, slots, wear)

    def roundel(self, x, z, y, look, text, slots, zone):
        f = floor_frame(self.P, x, z, y, look)
        if f is None:
            return
        keep = list(self.discs)
        self.shape(f, "ring", 1.9, "white", slots, wear=0.42)
        self.discs = keep
        self.text(f, text, 0.95, "white", slots, wear=0.42, zone=zone, shift=0.0, small=(1.0,))

    def ground(self, x, z, y):
        t, i = self.P.R.cast([[x, y, z]], (0, -1, 0), 20)
        return float(y - t[0]) if i[0] >= 0 else 0.0

    def channel(self):
        """Arrows the way the water goes, and figures along the edge of the bed."""
        P = self.P
        if "The Weir" not in P.names:
            return
        lo, hi = P.box("The Weir")
        zc, y = (lo[2] + hi[2]) / 2, hi[1] + 0.3
        for dx in (-34.0, -16.5, 6.0, 20.5, 36.5):
            f = floor_frame(P, lo[0] + dx, zc + 3.1, y, (1, 0, 0))
            if f is not None:
                self.shape(f, "arrow", 2.2, "white", CONC, wear=0.50, squeeze=0.8)
        # the works' mark where the bed is widest, and two old lines that kept whoever raked the bed off the banks
        for dx, dz in ((-29.6, 2.3), (4.4, -0.3)):
            self.runner(lo[0] + dx, zc + dz, y, 2.5, CONC)
        g = self.ground(lo[0] + 6.0, zc + 4.6, y)
        for dz in (-5.6, 4.6):
            self.line((lo[0] - 44.0, g, zc + dz), (lo[0] + 42.0, g, zc + dz), 0.11, "yellow", CONC, 0.50, dash=(5.5, 0.8))
        # beside the thread of water that still runs down the bed (puddles.py: streams): wet ground, green along its edges, silt where it slows
        import puddles
        for x0, x1, z0, half in puddles.STREAMS:
            X = np.arange(x0, x1, 1.6)
            Z, w = puddles.stream_way(X, z0, half)
            for a in range(0, len(X) - 1, 3):
                q, k = np.column_stack([X[a:a + 4], Z[a:a + 4]]), float(w[a:a + 4].mean())
                if len(q) < 2:
                    break
                if self.rng.random() < 0.75:
                    self.ribbon(q + [0, self.rng.uniform(-0.2, 0.2)], k * 4.6, "clay", float(self.rng.uniform(0.40, 0.65)))
                self.ribbon(q, k * 3.0, "damp", float(self.rng.uniform(0.15, 0.35)))
                for sd in (-1, 1):
                    self.ribbon(q + [0, sd * k * 1.12], 0.30, "algae", float(self.rng.uniform(0.20, 0.55)))
        x = np.ceil((lo[0] - 55) / 10) * 10
        while x < lo[0] + 46:
            self.words_floor(x, zc + 5.9, y, (0, 0, 1), "%d" % (x - np.floor((lo[0] - 55) / 10) * 10), 0.42, "white", CONC, 0.46, "channel", shift=0.5)
            x += 10

    def runner(self, x, z, y, R, slots):
        """The works' mark as they paint it on a floor: a turbine's runner from above, two rings and ten bent blades, the year nobody remembers. Very worn."""
        f = floor_frame(self.P, x, z, y, (0, 0, 1))
        if f is None:
            return 0
        c, lvl = np.array([x, z]), f.p[1]

        def seg(a, b, w, paint, wear):
            self.line((a[0], lvl, a[1]), (b[0], lvl, b[1]), w, paint, slots, wear)
        for rad, w, n in ((R, 0.26, 44), (R * 0.36, 0.20, 22)):
            q = [c + rad * np.array([np.cos(a), np.sin(a)]) for a in np.linspace(0, 2 * np.pi, n + 1)]
            for a, b in zip(q[:-1], q[1:]):
                seg(a, b, w, "white", 0.44)
        for k in range(10):
            t0 = 2 * np.pi * k / 10
            p = [c + r * np.array([np.cos(t0 + 0.52 * u ** 1.3), np.sin(t0 + 0.52 * u ** 1.3)]) for u, r in ((v, R * (0.40 + 0.53 * v)) for v in (0.0, 0.34, 0.67, 1.0))]
            for (a, b), w in zip(zip(p[:-1], p[1:]), (0.16, 0.26, 0.36)):
                seg(a, b, w * R / 2.6, "works", 0.42)
        self.discs.append((f.p, 0.9 * R))
        self.notes["runners"] = self.notes.get("runners", 0) + 1
        return 1

    def landing(self):
        """The bed at the foot of the towpath, where the works' boats were tied up: a berth painted on the floor, its numbers, what may not stand there, a line along the landing's foot; and what a corner where
        water stands for half the year has: green along the foot, silt and rotted leaves, rust under the rings."""
        P, rng = self.P, self.rng
        if "Landing Stage" not in P.names:
            return 0
        lo, hi = P.box("Landing Stage")
        x0, x1, z1 = lo[0] + 1.4, hi[0] - 2.6, lo[2] - 1.3
        z0 = z1 - 3.4
        y = self.ground((x0 + x1) / 2, (z0 + z1) / 2, 4.0)
        F = CONC
        n = 3
        w = (x1 - x0) / n
        for k in range(n):
            a, b = x0 + k * w + 0.10, x0 + (k + 1) * w - 0.10
            for j in range(3):                                        # rolled on in lanes, each worn its own way
                z = z0 + (j + 0.5) * (z1 - z0) / 3
                self.line((a, y, z), (b, y, z), (z1 - z0) / 3, ("works", "red", "works")[k], F, 0.44 + 0.06 * ((j + k) % 2))
            for p, q in (((a, z0), (b, z0)), ((b, z0), (b, z1)), ((b, z1), (a, z1)), ((a, z1), (a, z0))):
                self.line((p[0], y, p[1]), (q[0], y, q[1]), 0.11, "white", F, 0.38)
            self.words_floor((a + b) / 2, (z0 + z1) / 2, y + 0.5, (1, 0, 0), "%d" % (k + 1), 1.5, "white", F, 0.36, "channel", shift=0.0)
        for dx, dz, cap in ((0.0, 0.75, 0.72), (3.2, 0.75, 0.72), (-3.2, 0.75, 0.72), (0.0, 1.5, 0.72), (3.2, 1.5, 0.6), (-3.2, 1.5, 0.6), (0.0, 2.2, 0.6)):          # where there is room
            if self.words_floor((x0 + x1) / 2 + dx, z0 - dz, y + 0.5, (0, 0, 1), "BOATS ONLY", cap, "yellow", F, 0.40, "channel", shift=1.0):
                break
        self.line((x0, y, z1 + 0.55), (x1, y, z1 + 0.55), 0.14, "yellow", F, 0.42, dash=(1.1, 0.5))
        got = 0
        for _ in range(150):
            p = np.array([rng.uniform(lo[0] - 0.3, hi[0] + 4.0), y + 0.5, lo[2] - abs(rng.normal(0, 2.6)) - 0.2])
            f = floor_frame(P, p[0], p[2], p[1], (0, 0, 1))
            foot = np.exp(-(lo[2] - p[2]) / 1.4)
            kind = str(rng.choice(["algae", "moss", "damp", "clay", "oil", "rust", "dried"], p=[0.24, 0.14 + 0.1 * foot, 0.20, 0.16, 0.10 - 0.1 * foot, 0.08, 0.08]))
            if got < 42 and rng.random() < 0.35 + 0.65 * foot:
                got += self.blot(f, float(np.clip(rng.gamma(2.2, 0.28), 0.15, 1.9)), kind, F, wear=float(rng.uniform(0.05, 0.45)), squeeze=float(rng.uniform(0.35, 0.8)), least=0.4)
        for x in np.arange(lo[0] + 0.8, hi[0] - 0.6, 2.3):
            f = P.on(np.array([x + rng.uniform(-0.5, 0.5), y + 1.4, lo[2] - 0.5]), np.array([0, 0, -1.0]), 1.5)
            self.run(f, rng.uniform(0.12, 0.35), rng.uniform(0.5, 1.2), str(rng.choice(["rust", "dark", "lime", "algae"])), F + STONE, wear=float(rng.uniform(0.0, 0.3)))
        self.notes["at the landing"] = got
        return got

    def worn_ground(self, x0, x1, z0, z1, y, slots, foot, kinds, n, most=1.6):
        """What lies about on a level floor between two lines, more of it towards the one at z = foot."""
        rng, got = self.rng, 0
        for _ in range(n * 5):
            if got >= n:
                break
            near = rng.random() < 0.65
            z = foot + (abs(rng.normal(0, 0.45)) + 0.08) * (1 if z1 > foot + 0.5 else -1) if near else rng.uniform(z0, z1)
            f = floor_frame(self.P, rng.uniform(x0, x1), float(np.clip(z, z0, z1)), y + 0.5, (0, 0, 1))
            kind = str(rng.choice(kinds[0 if near else 1]))
            got += self.blot(f, float(np.clip(rng.gamma(2.2, 0.26), 0.12, most)), kind, slots, wear=float(rng.uniform(0.05, 0.45)), squeeze=float(rng.uniform(0.35, 0.85)), least=0.4)
        return got

    def terrace_start(self):
        """Between the two ledges over the middle bank: the brink marked, what it says before it, moss and damp along the ledges' feet, the works' barrows' lane."""
        P = self.P
        if not all(n in P.names for n in ("Middle Draft Bank", "Terrace Ledge Two", "Terrace Ledge Three")):
            return 0
        (a, _), (_, d) = P.box("Terrace Ledge Two"), P.box("Terrace Ledge Three")
        lo, hi = P.box("Middle Draft Bank")
        F, z = CONC, lo[2]
        y = self.ground((lo[0] + hi[0]) / 2, z - 1.2, 4.2)
        self.line((lo[0] + 0.15, y, z - 0.28), (hi[0] - 0.15, y, z - 0.28), 0.22, "yellow", F, 0.34)
        self.line((lo[0] + 0.15, y, z - 0.28), (hi[0] - 0.15, y, z - 0.28), 0.22, "black", F, 0.28, dash=(0.26, 0.26))
        for dx in (0.0, 1.2, -1.2, 0.6, -0.6):
            if self.words_floor((lo[0] + hi[0]) / 2 + dx, z - 1.25, y + 0.5, (0, 0, 1), "BARROWS LOWER BY ROPE", 0.40, "yellow", F, 0.36, "terrace", shift=0.6):
                break
        for x in (lo[0] + 0.9, hi[0] - 0.9):                              # the lane they were wheeled along
            self.line((x, y, z - 3.1), (x, y, z - 0.6), 0.10, "white", F, 0.44)
            f = floor_frame(P, x + (0.9 if x < (lo[0] + hi[0]) / 2 else -0.9), z - 2.3, y + 0.5, (0, 0, 1))
            if f is not None:
                self.shape(f, "arrow", 1.5, "white", F, wear=0.46, squeeze=0.8)
        kinds = (["algae", "moss", "damp", "damp", "dark"], ["oil", "damp", "dried", "rust"])
        got = self.worn_ground(a[0] + 0.2, lo[0] - 0.2, z - 3.6, z - 0.45, y, F, z - 0.45, kinds, 16) + self.worn_ground(hi[0] + 0.2, d[0] - 0.2, z - 3.6, z - 0.45, y, F, z - 0.45, kinds, 16)
        self.notes["on the terrace"] = got
        return got

    def levee_start(self):
        """The path on the levee: its name, arrows, an edge to the river's parapet, the brink over the outfall's wall, moss in the corner by the kerb."""
        P = self.P
        if "Outfall South Wall" not in P.names or "River Parapet 1" not in P.names:
            return 0
        (lo, hi), par = P.box("Outfall South Wall"), P.box("River Parapet 1")[0]
        F = CONC
        z0, z1 = hi[2], par[2] - 0.75
        y = self.ground((lo[0] + hi[0]) / 2, (z0 + z1) / 2 + 0.4, 5.0)
        x0, x1 = lo[0] + 0.2, min(hi[0] + 3.5, 58.0)
        self.line((x0, y, z0 + 0.62), (x1, y, z0 + 0.62), 0.13, "yellow", F, 0.38)
        self.line((x0, y, z1 - 0.35), (x1, y, z1 - 0.35), 0.10, "white", F, 0.42, dash=(1.6, 0.9))
        for dx in (-2.6, -2.0, -3.2, 0.0, 2.6):
            if self.words_floor(50.0 + dx, (z0 + z1) / 2 + 0.25, y + 0.5, (0, 0, -1), "LEVEE PATH", 0.62, "white", F, 0.36, "outfall", shift=1.0):
                break
        for x, look in ((53.6, (1, 0, 0)), (44.6, (-1, 0, 0)), (55.6, (1, 0, 0))):
            f = floor_frame(P, x, (z0 + z1) / 2 + 0.25, y + 0.5, look)
            if f is not None:
                self.shape(f, "arrow", 1.5, "white", F, wear=0.42, squeeze=0.8)
        kinds = (["moss", "algae", "algae", "damp", "dark"], ["damp", "dried", "oil", "rust"])
        got = self.worn_ground(x0, x1, z0 + 0.3, z1, y, F, z1, kinds, 34)
        self.notes["on the levee"] = got
        return got

    def crest(self):
        """The deck behind the spillway's gates: the track their hoist ran on, a line nobody stood behind, what drips under the gates, the year the boards were last counted."""
        P, rng = self.P, self.rng
        if "Sluice Gates" not in P.names:
            return 0
        lo, hi = P.box("Sluice Gates")
        F = CONC
        zg = hi[2]
        y = self.ground((lo[0] + hi[0]) / 2, zg + 1.6, 8.0)
        xs = np.arange(lo[0] + 0.5, hi[0] - 0.3, 1.2)
        way = lambda z: np.column_stack([xs, np.full(len(xs), z)])
        self.ribbon(way(zg + 1.15), 1.7, "cement", 0.30, F)                         # let into the floor when it was there already
        for dz in (0.55, 1.75):
            self.ribbon(way(zg + dz), 0.30, "rust", 0.22, F)
            self.ribbon(way(zg + dz), 0.085, "dark", 0.05, F)
        self.line((xs[0], y, zg + 2.45), (xs[-1], y, zg + 2.45), 0.13, "yellow", F, 0.40)
        self.line((xs[0], y, zg + 2.68), (xs[-1], y, zg + 2.68), 0.13, "yellow", F, 0.46, dash=(0.9, 0.6))
        for x in np.arange(lo[0] + 4.2, hi[0] - 2.0, 7.4):
            self.words_floor(x, zg + 3.35, y + 0.5, (0, 0, -1), "STAND BACK", 0.52, "yellow", F, 0.40, "spillway", shift=1.0)
        if "Hoist Plinth" in P.names:
            a, b = P.box("Hoist Plinth")
            m = 0.30
            q = [(a[0] - m, a[2] - m), (b[0] + m, a[2] - m), (b[0] + m, b[2] + m), (a[0] - m, b[2] + m)]
            for k in range(4):
                self.line((q[k][0], y, q[k][1]), (q[(k + 1) % 4][0], y, q[(k + 1) % 4][1]), 0.12, "yellow", F, 0.40)
            self.words_floor((a[0] + b[0]) / 2, b[2] + m + 0.50, y + 0.5, (0, 0, -1), "HOIST  5 T", 0.36, "yellow", F, 0.36, "spillway", shift=0.6)
        got = 0
        for _ in range(140):
            near = rng.random() < 0.6
            p = np.array([rng.uniform(lo[0] + 0.3, hi[0] - 0.3), y + 0.5, zg + (abs(rng.normal(0, 0.5)) + 0.1 if near else rng.uniform(1.0, 5.0))])
            f = floor_frame(P, p[0], p[2], p[1], (0, 0, 1))
            kind = str(rng.choice(["damp", "algae", "rust", "dark", "dried"], p=[0.34, 0.22, 0.22, 0.12, 0.10])) if near else str(rng.choice(["oil", "damp", "dried", "rust"], p=[0.45, 0.2, 0.2, 0.15]))
            if got < 40:
                got += self.blot(f, float(np.clip(rng.gamma(2.2, 0.24), 0.12, 1.6)), kind, F, wear=float(rng.uniform(0.05, 0.45)), squeeze=float(rng.uniform(0.4, 0.9)), least=0.4)
        self.notes["on the crest"] = got
        # the stone at the head of the haul road: black and yellow on both long sides, as whoever backs a lorry wants it
        c = np.array([60.5, y + 0.36, -46.25])
        for n, half, L in (((-1, 0, 0), 0.5, 1.30), ((1, 0, 0), 0.5, 1.30)):                     # (its ends meet other stones)
            n = np.array(n, float)
            f = P.on(c + n * (half + 0.15), n, 0.4)
            if f is None or f.slot not in STONE + CONC:
                continue
            self.stripe(f, L, 0.26, "yellow", STONE + CONC, wear=0.26)
            self.stripe(f, L, 0.26, "black", STONE + CONC, wear=0.22, step=0.2, dash=(0.2, 0.2))
        return got

    def undercroft(self):
        """Numbers on the columns, on the limewash."""
        P = self.P
        k = np.array([o["name"] == "Undercroft column" for o in P.objects])
        tri = np.flatnonzero(np.isin(P.CO, np.flatnonzero(k)))
        if not len(tri):
            return
        c = P.CC[tri]
        left, num = np.ones(len(tri), bool), 0
        for x in sorted(c[:, 0]):
            m = left & (np.abs(c[:, 0] - x) < 1.2)
            if not m.any():
                continue
            left &= ~m
            v = P.CV[tri[m]].reshape(-1, 3)
            lo, hi = v.min(0), v.max(0)
            mid = (lo + hi) / 2
            num += 1
            for d in ((1, 0, 0), (-1, 0, 0), (0, 0, 1), (0, 0, -1)):
                d = np.array(d, float)
                half = (hi - lo)[0 if d[0] else 2] / 2
                p = np.array([mid[0], 1.36, mid[2]]) + d * half
                f = P.on(p, d, 0.3)
                self.text(f, "%d" % num, 0.46, "red", ["conc_board"], wear=0.22, stencil=True, zone="terrace", shift=0.0, small=(1.0, 0.8, 0.6))

    def cellar(self):
        """The Undercroft's own: what the works wrote on its long wall, lime that water brought through the deck and left on the ceiling and down the walls."""
        P, rng = self.P, self.rng
        v = [q for q in P.meta.get("volumes", []) if q["name"] == "Undercroft"]
        if not v:
            return
        lo, hi = np.array(v[0]["box"], float)
        words = ["TUBE 1", "KEEP GATES CLEAR", "TUBE 2", "HEADROOM 2.2", "TUBE 3", "MIND THE SUMP"]
        n = 0
        for w in P.s.walls(slots=["conc_board"], min_len=4.0, min_h=0.9, min_area=4.0):
            m = P.s.on(w, (w["u0"] + w["u1"]) / 2, (w["y0"] + w["y1"]) / 2, 0.2)
            if not ((m > lo - 0.6).all() and (m < hi + 0.6).all()):
                continue
            L = w["u1"] - w["u0"]
            for u in np.arange(w["u0"] + 1.6, w["u1"] - 1.2, 7.4):
                f = P.on(P.s.on(w, u + rng.uniform(-0.8, 0.8), min(w["y1"] - 0.5, 1.50)), w["n"], 0.2)
                if f is None or n >= len(words) or abs(w["n"][2]) < 0.8:
                    continue
                if self.text(f, words[n], 0.34, "blue", ["conc_board"], wear=0.26, stencil=True, zone="terrace", shift=1.0, small=(1.0, 0.8)):
                    n += 1
            # lime and damp from the joint between wall and deck
            for u in np.arange(w["u0"] + 0.4, w["u1"] - 0.4, 0.9):
                if rng.random() < 0.42:
                    f = P.on(P.s.on(w, u + rng.uniform(-0.3, 0.3), w["y1"] - 0.10), w["n"], 0.2)
                    self.run(f, rng.uniform(0.10, 0.42), rng.uniform(0.4, 1.5), str(rng.choice(["lime", "dark", "algae", "rust"], p=[0.42, 0.34, 0.14, 0.10])), ["conc_board"], wear=rng.uniform(0.0, 0.3))
        k = 420
        O = np.column_stack([rng.uniform(lo[0], hi[0], k), np.full(k, (lo[1] + hi[1]) / 2 + 0.3), rng.uniform(lo[2], hi[2], k)])
        t, i = P.R.cast(O, np.tile([0, 1.0, 0], (k, 1)), 5)
        got = 0
        for j in np.flatnonzero((i >= 0) & (P.FN[np.maximum(i, 0), 1] < -0.95)):
            if got >= 46:
                break
            f = anchors.frame(O[j] + UP * t[j], np.array([0, -1.0, 0]), P.slots[P.slot[i[j]]], int(i[j]), np.array([1.0, 0, 0]))
            got += self.blot(f, rng.uniform(0.25, 1.1), str(rng.choice(["lime", "dark", "pale"], p=[0.4, 0.4, 0.2])), ["conc_board", "conc_smooth", "conc_pale"], wear=rng.uniform(0.1, 0.5), squeeze=rng.uniform(0.4, 1.0), least=0.5)
        self.notes["on the cellar's ceiling"] = got
        self.dark_place(lo, hi)

    def dark_place(self, lo, hi):
        """Between the draft trench and the rectifier: what the works wrote on the trench's sides, the water's marks on them, oil and damp on the floor, soot over the cell."""
        P, rng = self.P, np.random.default_rng(615)
        n = runs = 0
        for side in (1.0, -1.0):
            for z in np.arange(-3.6, 0.4, 0.2):
                t, i = P.R.cast([(29.0, 1.15, z)], (-side, 0, 0), 8)
                if i[0] < 0 or abs(P.FN[i[0], 1]) > 0.1:
                    continue
                f = P.on(np.array([29.0 - side * t[0], 1.15, z]), np.array([side, 0, 0]), 0.2)
                if f is None:
                    continue
                # (where the side stands upright all along the word; dark: what is lighter than a worn coat comes out in two colours)
                if n < 2 and z > -1.5 and self.text(f, "TUBE 2" if side > 0 else "SUMP", 0.40, "black", list(CONC), wear=0.20, stencil=True, zone="", shift=0.25, small=(1.0, 0.85)):
                    n += 1
                    break
            for z in np.arange(-3.6, 0.4, 0.28):
                y = rng.uniform(1.7, 2.15)
                t, i = P.R.cast([(29.0, y, z)], (-side, 0, 0), 8)
                if i[0] < 0:
                    continue
                f = P.on(np.array([29.0 - side * t[0], y, z]), np.array([side, 0, 0]), 0.2)
                runs += self.run(f, float(rng.uniform(0.06, 0.34)), float(rng.uniform(0.4, 1.5)), str(rng.choice(["lime", "rust", "dark", "algae"])), list(CONC), wear=float(rng.uniform(0.0, 0.3))) > 0
        # over the cell: soot
        for _ in range(14):
            f = P.on(np.array([rng.uniform(27.6, 30.6), rng.uniform(2.06, 2.2), 9.5]), np.array([0, 0, -1.0]), 0.2)
            runs += self.blot(f, float(rng.uniform(0.15, 0.6)), "dark", ["conc_board"], wear=float(rng.uniform(0.0, 0.4)), squeeze=float(rng.uniform(0.3, 0.6)), least=0.3)
        floor = self.worn_ground(23.5, 37.0, lo[2] + 0.3, 8.9, -0.6, CONC, 0.5, (["damp", "oil", "dark", "damp"], ["damp", "oil", "damp", "oil", "dark"]), 70, most=1.6)
        # out by the arches and on the apron before them: what drips from boards and boots, where water stood, what was spilt
        floor += self.worn_ground(37.0, 46.6, lo[2] + 0.4, 9.2, -0.6, CONC, 9.2, (["damp", "damp", "oil", "dark"], ["damp", "oil", "damp", "oil"]), 55, most=1.5)
        floor += self.worn_ground(38.5, 46.4, 9.7, 15.0, 0.7, CONC, 9.7, (["damp", "algae", "dried", "dark"], ["dried", "oil", "clay", "dark", "rust"]), 60, most=1.7)
        floor += self.worn_ground(48.0, 60.0, 9.0, 19.0, 0.4, CONC, 9.0, (["damp", "dried", "oil"], ["dried", "oil", "clay", "dark", "rust"]), 60, most=1.9)
        self.notes["in the dark place"] = (int(n), int(runs), int(floor))


    def spillway(self):
        """Figures on the sluice gates, black and yellow along the lip of the bucket."""
        P = self.P
        panels = []
        for w in P.s.walls(slots=["steel_brown"], zones=["spillway"], min_len=1.5, min_h=2, min_area=5):
            if w["n"][2] < 0.9:
                continue
            y = (w["y0"] + w["y1"]) / 2 + 0.2
            us = np.arange(w["u0"] + 0.1, w["u1"], 0.1)
            at = w["u"][None] * us[:, None] + w["n"][None] * (w["o"] + 0.4) + UP[None] * y
            t, i = P.R.cast(at, -w["n"], 0.9)
            ok = (i >= 0) & (np.abs(t - 0.4) < 0.02) & (P.slot[np.maximum(i, 0)] == P.slots.index("steel_brown"))          # the piers between them are flush
            st = None
            for i, q in enumerate(list(ok) + [False]):
                if q and st is None:
                    st = us[i]
                if not q and st is not None:
                    if us[i - 1] - st > 1.0:
                        panels.append(P.s.on(w, (st + us[i - 1]) / 2, y))
                    st = None
        for k, p in enumerate(sorted(panels, key=lambda q: q[0])):
            self.text(P.on(p, np.array([0, 0, 1.0]), 0.4), "%d" % (k + 1), 1.45, "white", ["steel_brown"], wear=0.26, zone="spillway", shift=0.6)
        for n in ("Flip Bucket", "Flip Landing"):
            if n in P.names and P.face(n) is not None:
                f = P.spot(n, 0.5, rise=0.90)
                L = P.length(n)
                self.stripe(f, L * 0.98, 0.22, "yellow", CONC, wear=0.36)
                self.stripe(f, L * 0.98, 0.22, "black", CONC, wear=0.30, step=0.28, dash=(0.28, 0.28))

    def gates(self):
        """The sluice gates and the piers between them: rust out of their joints and bolts, lime and soot from the top, what the water left at their feet, coats of red that were
        put over with another red; and the ground before them, where all of it lands."""
        P, rng = self.P, self.rng
        runs = feet = 0
        ON = ["steel_brown", "steel_gate"] + STONE + CONC
        spans = []
        for w in P.s.walls(slots=["steel_brown"], zones=["spillway"], min_len=1.5, min_h=2, min_area=5):
            if abs(w["n"][1]) > 0.1 or w["n"][2] < 0.7:
                continue
            spans.append(w)
            L, H = w["u1"] - w["u0"], w["y1"] - w["y0"]
            at = lambda u, y: P.on(P.s.on(w, u, y), w["n"], 0.3)
            # from the top: soot and lime, in companies
            for c in np.arange(w["u0"] + 0.6, w["u1"] - 0.4, 1.35):
                for _ in range(int(rng.integers(1, 5))):
                    u = float(np.clip(c + rng.normal(0, 0.38), w["u0"] + 0.1, w["u1"] - 0.1))
                    kind = str(rng.choice(["dark", "rust", "lime", "dark"]))
                    runs += self.run(at(u, w["y1"] - 0.06 - abs(rng.normal(0, 0.10))), float(rng.choice([0.10, 0.2, 0.36, 0.6])), float(rng.gamma(3.0, 0.32) + 0.25), kind, ON, wear=float(rng.uniform(0.0, 0.4))) > 0
            # and broad ones that go far down
            for c in np.arange(w["u0"] + 0.5, w["u1"] - 0.4, 0.95):
                if rng.random() < 0.7:
                    runs += self.run(at(float(c + rng.normal(0, 0.25)), w["y1"] - 0.04), float(rng.uniform(0.22, 0.75)), float(rng.uniform(1.1, 3.3)), str(rng.choice(["dark", "rust", "dark", "lime"])), ON, wear=float(rng.uniform(0.0, 0.14))) > 0
            # from the joints and the bolts in them: rust
            for y in (w["y0"] + 0.36 * H, w["y0"] + 0.62 * H, w["y0"] + 0.84 * H):
                for u in np.arange(w["u0"] + 0.35, w["u1"] - 0.2, 1.1):
                    if rng.random() < 0.42:
                        runs += self.run(at(float(u + rng.normal(0, 0.25)), float(y + rng.normal(0, 0.05))), float(rng.uniform(0.04, 0.14)), float(rng.gamma(2.6, 0.17) + 0.12), "rust", ON, wear=float(rng.uniform(0.0, 0.35))) > 0
            # patched with another red, and old patches gone to brown
            for _ in range(int(L * 0.9)):
                g = at(rng.uniform(w["u0"] + 0.4, w["u1"] - 0.4), rng.uniform(w["y0"] + 0.4, w["y1"] - 0.4))
                self.blot(g, float(rng.uniform(0.25, 0.95)), str(rng.choice(["rust", "dark", "dried"])), ON, wear=float(rng.uniform(0.25, 0.6)), squeeze=float(rng.uniform(0.4, 1.2)), least=0.5)
            # the foot of it
            for _ in range(int(L * 3.2)):
                g = at(rng.uniform(w["u0"] + 0.1, w["u1"] - 0.1), w["y0"] + abs(rng.normal(0, 0.16)) + 0.05)
                feet += self.blot(g, float(np.clip(rng.gamma(2.2, 0.16), 0.08, 0.9)), str(rng.choice(["damp", "algae", "dark", "clay", "rust"])), ON, wear=float(rng.uniform(0.0, 0.4)), squeeze=float(rng.uniform(0.35, 0.8)), least=0.4)
        before = 0
        if spans:
            lo = np.min([P.s.on(w, u, w["y0"]) for w in spans for u in (w["u0"], w["u1"])], axis=0)
            hi = np.max([P.s.on(w, u, w["y0"]) for w in spans for u in (w["u0"], w["u1"])], axis=0)
            z = hi[2]
            y = self.ground((lo[0] + hi[0]) / 2, z + 1.5, hi[1] + 3.0)
            kinds = (["rust", "damp", "clay", "algae", "dark", "dried"], ["oil", "damp", "dried", "rust", "dark"])
            before = self.worn_ground(lo[0], hi[0], z + 0.05, z + 7.5, y, CONC, z + 0.05, kinds, 90, most=1.9)
            # nothing is to stand where they come up
            self.hatch(lo[0] + 0.9, z + 0.12, min(hi[0], lo[0] + 17.0), z + 1.30, y, "yellow", CONC, width=0.11, gap=0.80, wear=0.50)
            for x in (lo[0] + 5.2, lo[0] + 11.6):
                self.words_floor(x, z + 2.05, y, (0, 0, -1), "KEEP CLEAR", 0.42, "yellow", CONC, wear=0.50, zone="spillway")
        self.notes["runs on the gates"], self.notes["at the gates' feet"], self.notes["before the gates"] = int(runs), int(feet), int(before)
        return runs

    def brick_banks(self):
        """Banks and walls of brick that are large and even: soot, damp and moss from the top and the foot, white salts, oil and rubber where boards come up, a course mended."""
        P, rng = self.P, self.rng
        got = 0
        ON = ("brick_bank", "brick_wall", "brick_paving")

        def there(i):
            v = P.CV[i]
            a, b = np.sort(rng.random(2))
            x = v[0] * a + v[1] * (b - a) + v[2] * (1 - b)
            return x, P.on(x, P.CN[i], 0.2)

        for name in list(P.names):
            idx = np.flatnonzero(P.group(name) & (P.CA > 0.02) & (np.abs(P.CN[:, 1]) < 0.97))            # (not what is level: that is trodden)
            area = float(P.CA[idx].sum())
            if len(idx) == 0 or area < 5.0:
                continue
            p = P.CA[idx] / area
            some = [there(i)[1] for i in rng.choice(idx, size=10, p=p)]
            if sum(f is not None and f.slot in ON for f in some) < 5:
                continue
            lo, hi = float(P.CV[idx][..., 1].min()), float(P.CV[idx][..., 1].max())
            for i in rng.choice(idx, size=int(min(110, area * 2.4)), p=p):
                x, g = there(i)
                foot, top = np.exp(-(x[1] - lo) / 0.5), np.exp(-(hi - x[1]) / 0.6)
                if g is None or g.slot not in ON or rng.random() > 0.25 + 0.6 * max(foot, top):
                    continue
                w = np.array([0.30, 0.10 + 0.15 * foot, 0.30, 0.20 - 0.15 * foot, 0.10])
                kind = str(rng.choice(["damp", "moss", "dark", "lime", "clay"], p=w / w.sum()))
                got += self.blot(g, float(np.clip(rng.gamma(2.0, 0.30), 0.12, 1.7)), kind, list(ON), wear=float(rng.uniform(0.10, 0.5)), squeeze=float(rng.uniform(0.35, 1.0)), least=0.4)
        self.notes["on the brick banks"] = int(got)
        return got

    def viaduct(self):
        """The works' name on the girder, a letter to a panel between its stiffeners; a number on every leg."""
        P = self.P
        for w in P.s.walls(slots=["steel_brown"], zones=["bounds"], min_len=60, min_h=1.2, min_area=150):
            y = (w["y0"] + w["y1"]) / 2
            lo, hi = np.percentile(P.s.V[P.s.T[P.s.zone != P.s.zones.index("bounds")]].reshape(-1, 3), [1, 99], axis=0)
            # only the face that looks out
            t, i = P.R.cast([P.s.on(w, (w["u0"] + w["u1"]) / 2, y, 0.3)], w["n"], 6.0)
            if i[0] >= 0:
                continue
            us = np.arange(w["u0"] + 0.5, w["u1"] - 0.5, 0.05)
            ok = P.s.flat(w, us, np.full(len(us), y), 0.8, 0.02)
            panels, st = [], None
            for i, q in enumerate(list(ok) + [False]):
                if q and st is None:
                    st = us[i]
                if not q and st is not None:
                    if us[i - 1] - st > 1.2:
                        panels.append((st + us[i - 1]) / 2)
                    st = None
            X = [float(P.s.on(w, u, y)[0]) for u in panels]
            for at, text in (((-31.0, "MORROW WEIR"), (21.0, "LIGHT & WATER")) if w["n"][2] < 0 else ((-5.0, "MORROW WEIR"), (40.0, "LIGHT & WATER"))):
                if not X:
                    continue
                k0 = int(np.argmin(np.abs(np.array(X) - at))) - len(text) // 2
                if k0 < 0 or k0 + len(text) > len(X):
                    continue
                for j, ch in enumerate(text):
                    if ch == " ":
                        continue
                    f = P.on(P.s.on(w, panels[k0 + j], y), w["n"], 0.3)
                    self.text(f, ch, 1.15, "white", ["steel_brown"], wear=0.24, zone="channel", shift=0.0)
        for k, n in enumerate(sorted(x for x in P.names if x.startswith("Viaduct Pier"))):
            for d in ((1, 0, 0), (-1, 0, 0)):
                f = P.spot(n, 0.5, y=5.3, side=d, what="wall")
                self.text(f, "%d" % ({"One": 1, "Two": 2, "Three": 3, "Four": 4}.get(n.split()[-1], k + 1)), 0.62, "white", ["steel_brown"], wear=0.20, stencil=True, zone="channel", shift=0.0, small=(1.0, 0.8))

    def terrace(self):
        """A red walk along the hall, as in a works, between white lines."""
        P = self.P
        for w in P.s.walls(slots=["brick_wall"], zones=["hall"], min_len=20, min_h=5, min_area=100):
            if w["n"][2] < 0.9:
                continue
            c0, c1 = P.s.on(w, w["u0"], 0), P.s.on(w, w["u1"], 0)
            z = float(c0[2]) + 1.55
            x0, x1 = sorted((float(c0[0]), float(c1[0])))
            y = self.ground((x0 + x1) / 2, z, float(w["y0"]) + 1.0)
            for a in np.arange(x0 + 0.6, x1 - 1.0, 4.0):
                self.line((a, y, z), (min(a + 4.0, x1 - 0.6), y, z), 1.30, "red", ["conc_slab", "conc_worn", "conc_smooth"], 0.46)
            for d in (-0.74, 0.74):
                self.line((x0 + 0.6, y, z + d), (x1 - 0.6, y, z + d), 0.08, "white", ["conc_slab", "conc_worn", "conc_smooth"], 0.44)
            break

    def penstocks(self):
        """Figures over the mouths of the penstocks, red lead round them."""
        P = self.P
        for w in P.s.walls(zones=["penstocks"], min_len=2, min_h=1.2, min_area=4):
            arcs = [a for a in P.s.arcs(w) if a["r"] > 1.0]
            for k, a in enumerate(sorted(arcs, key=lambda a: P.s.on(w, a["c"][0], a["c"][1])[0])):
                f = P.on(P.s.on(w, a["c"][0], a["c"][1] + a["r"] + 0.28), w["n"], 0.3)
                self.text(f, "PENSTOCK %d" % (k + 1), 0.26, "white", CONC + STONE, wear=0.24, zone="penstocks", shift=0.0, small=(1.0, 0.8, 0.65))

    def haulroad(self):
        P = self.P
        if "Haul Kerb" not in P.names:
            return
        lo, hi = P.box("Haul Kerb")
        x = lo[0] - 2.75
        L = hi[2] - lo[2]
        S = ["brick_sett"]
        self.words_floor(x, lo[2] + 0.30 * L, hi[1] + 0.5, (0, 0, 1), "SLOW", 1.5, "white", S, 0.12, "haulroad")
        self.words_floor(x, lo[2] + 0.12 * L, hi[1] + 0.5, (0, 0, 1), "10 T", 1.1, "white", S, 0.12, "haulroad")
        self.words_floor(x, lo[2] + 0.90 * L, hi[1] + 0.5, (0, 0, -1), "SLOW", 1.3, "white", S, 0.12, "haulroad")

    def fishladder(self):
        P = self.P
        if "Retaining Wall Ledge" in P.names:
            f = P.spot("Retaining Wall Ledge", 0.5, rise=0.55, side=(-1, 0, 0), what="wall")
            self.text(f, "FISH PASS", 0.75, "white", STONE + CONC, wear=0.34, zone="fishladder")
        if "Plaza Parapet" in P.names:
            f = P.spot("Plaza Parapet", 0.45, rise=0.42, side=(-1, 0, 0), what="wall")
            self.text(f, "NO FISHING", 0.58, "white", STONE + CONC, wear=0.36, zone="fishladder")
        if "Fish Pool Weirs" in P.names and "Pool Wall East" in P.names:
            q = P.CV[P.group("Fish Pool Weirs")]
            zs = np.unique(np.round(q[..., 2].max(1), 1))
            got = []
            for z in zs:
                if all(abs(z - g) > 2.0 for g in got):
                    got.append(z)
            x = P.box("Pool Wall East")[0][0]
            for k, z in enumerate(got):
                y = self.ground(x - 1.0, z + 1.2, 6.0)
                f = P.on(np.array([x, y + 0.55, z + 1.2]), np.array([-1.0, 0, 0]), 0.3)
                self.text(f, "%d" % (k + 1), 0.44, "white", CONC + STONE, wear=0.30, zone="fishladder", shift=0.8)

    def ghosts(self):
        """The works' mottoes along the tops of the long walls (plates.py has found the bays and kept them clear)."""
        p = os.path.join(WORK, "geo", "dress.json")
        for b in json.load(open(p)).get("ghosts", []) if os.path.exists(p) else []:
            f = self.P.on(np.array(b["p"]), np.array(b["n"]), 0.3)
            self.text(f, b["text"], b["cap"], b["paint"], STONE, wear=0.30, track=0.10, zone=b["zone"], shift=0.5, small=(1.0, 0.92, 0.85))

    def low_arches(self):
        """Black and yellow over the crown of every arch that is too low for a tall man on a board, and the words."""
        P = self.P
        self.low = []
        ON = CONC + STONE + BRICK + ["plaster", "plinth_white"]
        for w in P.s.walls(min_len=2, min_h=1.2, min_area=3):
            for a in P.s.arcs(w):
                crown = P.s.on(w, a["c"][0], a["c"][1] + a["r"], 0.3)
                t, i = P.R.cast([crown + UP * 0.5], (0, -1, 0), 20)                   # (from over the words: an arch under a floor is not seen)
                if i[0] < 0 or not 1.5 < t[0] - 0.5 < 2.3 or P.R.cast([P.s.on(w, a["c"][0], a["c"][1] + a["r"] - 0.3, 0.5)], -w["n"], 1.5)[1][0] >= 0:
                    continue
                f = P.on(P.s.on(w, a["c"][0], a["c"][1] + a["r"] + 0.15), w["n"], 0.3)
                if f is None or f.slot not in ON:
                    continue
                L = self.stripe(f, 2.4, 0.17, "yellow", ON, wear=0.34)
                self.stripe(f, 2.4, 0.17, "black", ON, wear=0.30, step=0.15, dash=(0.15, 0.15))
                self.text(P.on(P.s.on(w, a["c"][0], a["c"][1] + a["r"] + 0.40), w["n"], 0.3), "MIND YOUR HEAD", 0.15, "black", ON, wear=0.28, zone=w["zone"], shift=0.8, small=(1.0, 0.8))
                self.low.append(dict(p=crown.round(2).tolist(), marked=round(float(L), 2)))
        self.notes["low arches"] = len(self.low)

    def slip(self):
        """Where the forebay's water stood before it was let out: an edge all round it, plainest on the granite of its slip; green below it, out of the lane that is ridden."""
        P = self.P
        if "The Slip" not in P.names or P.face("The Slip") is None:
            return
        ON = STONE + CONC
        y0, y1 = P.heights("The Slip")
        zone = P.zone_of["The Slip"]
        mid = (P.box("The Slip")[0] + P.box("The Slip")[1]) / 2
        basin = (P.zone == P.zones.index(zone)) & P.mask(ON) & (P.FN[:, 1] < 0.985) & (P.FN[:, 1] > -0.05)
        v = P.V[P.T[basin]].reshape(-1, 3)
        low = v[v[:, 1] < y0 + 1.0]
        centre = (low.min(0) + low.max(0)) / 2
        stone = np.array([self.coat_names[k] == "granite_slip" for k in self.coat]) if "granite_slip" in self.coat_names else basin & False
        slip, rest = np.flatnonzero(basin & stone), np.flatnonzero(basin & ~stone)
        got = 0.0
        for dy, depth, kind, a, b in ((0.66, 0.62, "silt", 0.10, 0.36), (0.93, 0.16, "silt", 0.42, 0.55), (0.30, 0.30, "algae", 0.42, 0.80)):
            got += self.tide(slip, y0 + dy, depth, kind, a, centre)
            got += self.tide(rest, y0 + dy, depth, kind, b, centre) if b < 0.79 else 0.0
        n = 0
        for _ in range(70):
            at, up = self.rng.random(), self.rng.gamma(1.6, 0.10)
            f = P.spot("The Slip", at, y=y0 + 0.02 + up)
            if f is None or f.slot not in ON:
                continue
            busy = float(self.traffic(f.p[0], f.p[2])) if self.traffic is not None else 0.0
            if busy > 0.35:
                continue
            self.blot(f, float(np.clip(self.rng.gamma(2.2, 0.10), 0.06, 0.5)), "algae" if self.rng.random() < 0.6 else "dark", ON, wear=self.rng.uniform(0.1, 0.5))
            n += 1
        self.notes["metres of water line"] = round(float(got), 1)
        self.notes["green on the slip"] = n

    def trough(self):
        """What lies in the trough behind an overflow's lip: silt and moss along its foot, dark where it is last to dry."""
        P = self.P
        if "Overflow Sill" not in P.names:
            return
        lo, hi = P.box("Overflow Sill")
        n = 0
        for _ in range(260):
            p = np.array([self.rng.uniform(lo[0], hi[0]), hi[1] + 1.0, self.rng.uniform(lo[2], hi[2])])
            t, i = P.R.cast([p], (0, -1, 0), 4.0)
            if i[0] < 0:
                continue
            q = p - UP * t[0]
            if q[1] > lo[1] + 0.05 or P.FN[int(i[0])][1] < 0.99 or P.slots[P.slot[int(i[0])]] not in CONC + STONE:
                continue
            f = P.on(q, UP, 0.2)
            side = 0.0                                                       # how near the foot of what rises
            for d in ((1, 0, 0), (-1, 0, 0), (0, 0, 1), (0, 0, -1)):
                t2, _ = P.R.cast([q + UP * 0.03], np.array(d, float), 0.7)
                side = max(side, 1.0 - min(float(t2[0]), 0.7) / 0.7)
            if f is None or self.rng.random() > 0.25 + side:
                continue
            kind = "moss" if side > 0.75 and self.rng.random() < 0.5 else "algae" if self.rng.random() < 0.55 else "dark"
            n += bool(self.blot(f, float(np.clip(self.rng.gamma(2.0, 0.10), 0.05, 0.45)), kind, CONC + STONE, wear=self.rng.uniform(0.05, 0.5)))
            if n > 70:
                break
        self.notes["in the trough"] = n

    def waterlines(self):
        """Along the walls of what carried water: where it stood over the floor. And up the banks of the river's bed."""
        P = self.P
        up = (np.abs(P.FN[:, 1]) < 0.12) & (P.A > 0.02)
        got = 0.0
        pour = np.isin([self.coat_names[k] for k in self.coat], ["conc_pour", "pour_teal"])
        for zones, mask, lines in ((("spillway", "haulroad", "terrace"), pour, ((0.95, 0.95, "damp", 0.08), (0.40, 0.40, "algae", 0.35))),
                                   (("fishladder",), pour | P.mask(["conc_pale"]), ((0.46, 0.46, "damp", 0.05), (0.24, 0.24, "algae", 0.30)))):
            k = np.flatnonzero(up & mask & np.isin(P.zone, [P.zones.index(z) for z in zones if z in P.zones]))
            for h, depth, kind, wear in lines:
                got += self.tide_along(k, h, depth, kind, wear)
        self.notes["metres of water line along walls"] = round(got, 1)
        # what seeps into the pits stands there for half the year
        n = 0.0
        for name in P.of_kind("bowl"):
            lo, hi = P.box(name)
            if hi[1] - lo[1] < 1.2:
                continue
            k = np.flatnonzero(P.mask(CONC) & (P.FN[:, 1] > -0.02) & (P.FN[:, 1] < 0.985) & (P.lo[:, 0] < hi[0] + 0.05) & (P.hi[:, 0] > lo[0] - 0.05) & (P.lo[:, 2] < hi[2] + 0.05) & (P.hi[:, 2] > lo[2] - 0.05) & (P.lo[:, 1] < hi[1]))
            c = (lo + hi) / 2
            y = lo[1] + 0.30 * (hi[1] - lo[1])
            n += self.tide(k, y, y - lo[1], "damp", 0.35, c, down=True)
            self.tide(k, y + 0.16, 0.12, "lime", 0.55, c)
        self.notes["metres of water line in pits"] = round(n, 1)
        # the banks and walls of the river's bed, at one level all along
        kinds = ("bank", "hip", "quarter")
        near = [n for n in P.names if P.kinds[n] in kinds and P.zone_of[n] in ("outfall", "channel") and P.face(n) is not None]
        if not near:
            return
        bed = float(np.median([P.heights(n)[0] for n in near]))
        m = np.zeros(len(P.T), bool)
        for n in P.names:
            if P.kinds[n] not in kinds or P.zone_of[n] not in ("outfall", "channel", "elbow", "terrace", "spillway", "forecourt") or P.face(n) is None:
                continue
            y0, y1 = P.heights(n)
            if abs(y0 - bed) < 0.06 and y1 - y0 > 1.2:
                lo, hi = P.box(n)
                m |= (P.lo[:, 0] < hi[0] + 0.05) & (P.hi[:, 0] > lo[0] - 0.05) & (P.lo[:, 2] < hi[2] + 0.05) & (P.hi[:, 2] > lo[2] - 0.05)
        k = np.flatnonzero(m & P.mask(CONC) & (P.FN[:, 1] > -0.02) & (P.FN[:, 1] < 0.985))
        ax = (0.9, 0.0, 0.44)
        # what the last high water left has dried: pale, and warmer than the concrete, under a dark edge (dark all the way down it made the levee black, whose bank has no sun)
        n = self.tide(k, bed + 0.95, 0.95, "dried", 0.22, axis=ax, dried=True)
        self.tide(k, bed + 1.34, 0.20, "silt", 0.55, axis=ax)
        self.notes["metres of water line on banks"] = round(n, 1)

    SLAB = {"conc_slab": (3.0, 3.0), "conc_worn": (3.6, 3.6), "conc_smooth": (5.2, 0.0), "conc_pale": (2.4, 0.0)}      # panel_size in materials.gd

    def cells(self, f, a, b):
        """In how many slabs a rectangle of the ground lies (its corners and middle, by the texture coordinates of what is drawn there)."""
        if not hasattr(self, "uv"):
            self.uv = np.load(os.path.join(WORK, "geo", "world.npz"))["UV"].astype(float)
        out = set()
        for x, y in ((0, 0), (-1, -1), (1, -1), (1, 1), (-1, 1), (0, -1), (0, 1), (-1, 0), (1, 0)):
            p = f.p + f.h * x * (a / 2 + 0.02) + f.u * y * (b / 2 + 0.02)
            t, i = self.P.R.cast([p + UP * 0.1], (0, -1, 0), 0.3)
            if i[0] < 0:
                return 99
            k = int(i[0])
            slot = self.P.slots[self.P.slot[k]]
            w = self.SLAB.get(slot)
            if w is None:
                return 99
            v = self.P.V[self.P.T[k]]
            e1, e2, q = v[1] - v[0], v[2] - v[0], p - v[0]
            d = e1[0] * e2[2] - e2[0] * e1[2]
            s, r = (q[0] * e2[2] - e2[0] * q[2]) / d, (e1[0] * q[2] - q[0] * e1[2]) / d
            uv = self.uv[self.P.T[k][0]] * (1 - s - r) + self.uv[self.P.T[k][1]] * s + self.uv[self.P.T[k][2]] * r
            out.add((slot, int(np.floor(uv[0] / w[0])), int(np.floor(uv[1] / w[1])) if w[1] > 0 else 0))
        return len(out)

    def mended(self):
        """Nothing so big has stayed as it was cast: patches of mortar and render on walls, saw-cut squares and refilled trenches in floors, each of its own age."""
        P = self.P
        self.patches = []
        pour = np.isin([self.coat_names[k] for k in self.coat], ["conc_pour", "pour_teal"])
        ON = CONC + ["granite"]
        for w in P.s.walls(slots=ON, min_len=2.5, min_h=1.1, min_area=6.0):
            if w["slot"] == "granite" and not pour[w["tris"]].any():
                continue
            for _ in range(self.rng.poisson(w["area"] / 9.0)):
                a, b = float(np.clip(self.rng.gamma(2.6, 0.38), 0.35, 2.6)), float(np.clip(self.rng.gamma(2.6, 0.24), 0.25, min(1.3, 0.6 * (w["y1"] - w["y0"]))))
                if w["u1"] - w["u0"] < a + 0.3 or w["y1"] - w["y0"] < b + 0.2:
                    continue
                u, y = self.rng.uniform(w["u0"] + a / 2, w["u1"] - a / 2), self.rng.uniform(w["y0"] + b / 2, w["y1"] - b / 2)
                f = P.on(P.s.on(w, u, y), w["n"], 0.12)
                r = 0.5 * np.hypot(a, b)
                if f is None or f.slot != w["slot"] or not self.free(f.p, r) or not self.free_under(f, a, b) or self.whole(f, (-a / 2 - 0.05, -b / 2 * RAGGED, a / 2 + 0.05, b / 2 * RAGGED), self.only([w["slot"]]), [w["slot"]]) is None:
                    continue
                kind = str(self.rng.choice(["mortar", "cement", "clay", "new"], p=[0.40, 0.26, 0.22, 0.12]))
                if self.stripe(f, a, b, kind, [w["slot"]], wear=float(self.rng.uniform(0.05, 0.45)), step=0.8) > 0:
                    self.patches.append(dict(on="wall", zone=w["zone"], p=f.p.round(3).tolist(), n=np.round(f.n, 4).tolist(), u=np.round(f.h, 4).tolist(), w=round(a, 2), h=round(b, 2), kind=kind))
                    self.discs.append((f.p, 0.7 * r))
        FLOOR = ["conc_smooth", "conc_worn", "conc_slab", "conc_pale"]
        k = np.flatnonzero(P.mask(FLOOR) & (P.FN[:, 1] > 0.997) & (P.A > 1e-4))
        painted = np.array([self.coat_names[c] in ("conc_pool", "conc_bowl", "conc_deck", "conc_chute") for c in self.coat])
        k = k[~painted[k]]
        for z in sorted(set(P.zone[k])):
            i = k[P.zone[k] == z]
            area = P.A[i].sum()
            zone = P.zones[z]
            if zone in ("basin", "hall"):
                continue
            made, want = 0, int(area / 44.0)
            for _ in range(want * 14):
                if made >= want:
                    break
                t = int(self.rng.choice(i, p=P.A[i] / area))
                p = self.rng.dirichlet([1, 1, 1]) @ P.V[P.T[t]]
                trench = self.rng.random() < 0.22
                a, b = (float(self.rng.uniform(4.0, 11.0)), float(self.rng.uniform(0.35, 0.6))) if trench else (float(np.clip(self.rng.gamma(3.0, 0.45), 0.6, 3.6)), float(np.clip(self.rng.gamma(3.0, 0.30), 0.5, 2.4)))
                h = np.array([1.0, 0, 0]) if self.rng.random() < 0.5 else np.array([0, 0, 1.0])
                # on a whole half metre, as they are cut along joints
                f = anchors.Frame(np.array([round(p[0] * 2) / 2, p[1], round(p[2] * 2) / 2]), UP, h, np.cross(UP, h), P.slots[P.slot[t]], t)
                r = 0.5 * np.hypot(a, b)
                if not self.free_under(f, a, b):
                    continue
                q = self.s.decal(f, (-a / 2 - 0.06, -b / 2 * RAGGED, a / 2 + 0.06, b / 2 * RAGGED), self.only(FLOOR), depth=0.012, cos=0.999)
                if sum(area2(xy) for _, _, xy, _ in q) < 0.995 * (a + 0.12) * b * RAGGED:
                    continue
                cells = self.cells(f, a, b)
                if cells != 1:
                    continue
                busy = float(self.traffic(f.p[0], f.p[2])) if self.traffic is not None else 0.0
                kind = str(self.rng.choice(["new", "cement", "tar", "mortar", "clay"], p=[0.26, 0.36, 0.16, 0.10, 0.12]))
                wear = float(self.rng.uniform(0.15, 0.50))
                e = f.h * a / 2
                self.line(f.p - e, f.p + e, b, kind, FLOOR, wear)
                for sd in (-1, 1):                                         # what it is sealed with
                    self.line(f.p - e + f.u * sd * b / 2, f.p + e + f.u * sd * b / 2, 0.015, "seal", FLOOR, 0.3)
                    self.line(f.p + sd * e - f.u * b / 2, f.p + sd * e + f.u * b / 2, 0.015, "seal", FLOOR, 0.3)
                self.patches.append(dict(on="floor", zone=zone, p=f.p.round(3).tolist(), n=[0.0, 1.0, 0.0], u=np.round(f.h, 4).tolist(), w=round(a, 2), h=round(b, 2), kind=kind, busy=round(busy, 2), cells=cells))
                for d in np.arange(-(a - min(a, b)) / 2, (a - min(a, b)) / 2 + 1e-6, max(0.4, 0.8 * min(a, b))):      # what comes after keeps off it, all along
                    self.discs.append((f.p + f.h * d, 0.62 * min(a, b)))
                made += 1
        self.notes["patches"] = len(self.patches)

    def ribbon(self, pts, width, kind, wear, slots=CONC, step=0.3):
        """A smear along the ground through places in plan (x, z), as wide as a tyre; it stops where the ground is not level, not of these slots, or not there. Returns metres."""
        pts = np.asarray(pts, float)
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
        n = max(4, int(L[-1] / step))
        s_ = np.linspace(0, L[-1], n + 1)
        c = np.column_stack([np.interp(s_, L, pts[:, k]) for k in (0, 1)])
        d = np.gradient(c, axis=0)
        d /= np.linalg.norm(d, axis=1, keepdims=True)
        e = np.column_stack([-d[:, 1], d[:, 0]])
        ok = self.mask_of(slots)
        O = np.column_stack([c[:, 0], np.full(n + 1, 7.4), c[:, 1]])
        t, i = self.P.R.cast(O, np.tile([0, -1.0, 0], (n + 1, 1)), 14)
        y = O[:, 1] - t
        good = (i >= 0) & (self.P.FN[np.maximum(i, 0), 1] > 0.998) & ok[np.maximum(i, 0)]
        o = self.rng.uniform(0, 7, 2)
        press = np.interp(np.linspace(0, 1, n + 1), np.linspace(0, 1, max(3, int(L[-1] / 4))), self.rng.uniform(-0.30, 0.25, max(3, int(L[-1] / 4))))
        done, k = 0.0, 0
        while k <= n:
            if not good[k]:
                k += 1
                continue
            q = k
            while q < n and good[q + 1] and abs(y[q + 1] - y[q]) < 0.006:
                q += 1
            if q - k >= 4:
                X, uv, uv2, w = [], [], [], []
                for r in range(k, q + 1):
                    taper = min(1.0, (r - k) / 4 + 0.1, (q - r) / 4 + 0.1)
                    for sg in (-1, 1):
                        x, z = c[r] + e[r] * sg * width / 2
                        X.append((x, y[r] + anchors.OFF, z))
                        uv.append((-0.75, float(sg))); uv2.append((s_[r] + o[0], sg * width / 2 + o[1]))
                        w.append(np.clip(wear + press[r] + 0.5 * (1 - taper), 0.02, 1.0))
                C = np.column_stack([np.repeat(self.factor(kind, i[k])[None] / 4, len(X), 0), np.array(w)])
                T = np.array([t_ for r in range(q - k) for t_ in ((2 * r, 2 * r + 2, 2 * r + 1), (2 * r + 1, 2 * r + 2, 2 * r + 3))])
                P_ = np.array(X)
                if np.cross(P_[T[0][1]] - P_[T[0][0]], P_[T[0][2]] - P_[T[0][0]])[1] < 0:
                    T = T[:, [0, 2, 1]]
                self.V.append(P_); self.N.append(np.tile(UP, (len(X), 1))); self.C.append(C); self.UV.append(np.array(uv)); self.UV2.append(np.array(uv2))
                self.T.append(T + self.n)
                self.n += len(X)
                done += s_[q] - s_[k]
            k = q + 1
        return done

    def tyres(self, pts, gauge=1.52, width=0.19, wear=0.42):
        """Where a lorry went: two tracks side by side along a smooth way through these places (x, z)."""
        p = np.asarray(pts, float)
        # a curve through them (Catmull-Rom)
        q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
        way = []
        for a, b, c, d in zip(q[:-3], q[1:-2], q[2:-1], q[3:]):
            for t in np.linspace(0, 1, 12, endpoint=False):
                way.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
        way = np.array(way + [p[-1]])
        d = np.gradient(way, axis=0)
        d /= np.linalg.norm(d, axis=1, keepdims=True)
        e = np.column_stack([-d[:, 1], d[:, 0]])
        m = sum(self.ribbon(way + e * sg * gauge / 2, width, "rubber", wear) for sg in (-1, 1))
        self.notes["metres of tyre tracks"] = round(self.notes.get("metres of tyre tracks", 0.0) + m, 1)

    def floors(self):
        """What lies on the big floors: where lorries turned, what dripped from them, silt that the water left in the quiet corners with a damp ring round it."""
        P, F = self.P, CONC
        for way in ([(-35.5, -8.0), (-28.0, -6.2), (-18.0, -7.4), (-8.0, -9.0)], [(-9.0, -7.6), (-15.0, -3.0), (-22.0, 0.5), (-34.0, 1.4)], [(-21.0, -8.6), (-19.5, -2.0), (-23.5, 4.2), (-31.0, 6.6)],
                    [(-33.0, 24.6), (-18.0, 25.4), (0.0, 24.2), (18.0, 25.6), (36.0, 24.0), (58.0, 24.8)], [(58.5, 27.2), (40.0, 26.6), (24.0, 27.8), (9.0, 26.2)], [(-6.0, 12.6), (8.0, 13.4), (22.0, 12.6), (42.0, 13.4)],
                    [(60.5, 33.5), (44.0, 34.4), (20.0, 34.8), (-6.0, 34.2), (-34.0, 34.6)]):
            self.tyres(way, wear=float(self.rng.uniform(0.34, 0.5)))
        zones = ("forecourt", "channel", "outfall", "terrace", "spillway", "haulroad")
        zi = np.array([P.zones.index(z) if z in P.zones else -1 for z in zones])
        k = 5200
        rng = self.rng
        O = np.column_stack([rng.uniform(-51, 67, k), np.full(k, 7.4), rng.uniform(-57, 37, k)])
        t, i = P.R.cast(O, np.tile([0, -1.0, 0], (k, 1)), 14)
        ii = np.maximum(i, 0)
        good = (i >= 0) & (P.FN[ii, 1] > 0.999) & np.isin(P.zone[ii], zi) & self.mask_of(F)[ii]
        p = O - UP * t[:, None]
        tr = self.traffic(p[:, 0], p[:, 2]) if self.traffic is not None else np.zeros(k)
        # how near the nearest wall is
        near = np.full(k, 3.0)
        for a in np.arange(0, 2 * np.pi, np.pi / 4):
            w, _ = P.R.cast(p + UP * 0.12, np.tile([np.cos(a), 0, np.sin(a)], (k, 1)), 3.0)
            near = np.minimum(near, w)
        n = dict(silt=0, oil=0)
        for j in np.flatnonzero(good):
            if n["silt"] < 70 and 0.35 < near[j] < 1.3 and tr[j] < 0.14 and rng.random() < 0.5:
                f = floor_frame(P, p[j][0], p[j][2], p[j][1] + 0.4, (0, 0, 1))
                size = rng.uniform(0.8, 2.2)
                if self.blot(f, size * 1.35, "damp", F, wear=rng.uniform(0.25, 0.5), squeeze=rng.uniform(0.5, 0.9), least=0.5):
                    self.blot(f, size, "clay", F, wear=rng.uniform(0.05, 0.3), squeeze=rng.uniform(0.5, 0.9), least=0.5)
                    n["silt"] += 1
            elif n["oil"] < 46 and near[j] > 1.6 and 0.04 < tr[j] < 0.35 and rng.random() < 0.4:
                f = floor_frame(P, p[j][0], p[j][2], p[j][1] + 0.4, (0, 0, 1))
                n["oil"] += self.blot(f, rng.uniform(0.18, 0.75), "oil", F, wear=rng.uniform(0.1, 0.5), squeeze=rng.uniform(0.6, 1.0), least=0.5)
        self.notes["silt"] = n["silt"]
        # the bed of the basin: sand and rotted leaves where the water last stood, over the paint, in fans from the foot of the walls
        low = [q for q in ("basin",) if q in P.zones]
        m = 0
        for z in low:
            k2 = 2600
            O = np.column_stack([rng.uniform(5, 48, k2), np.full(k2, 7.4), rng.uniform(-56, -20, k2)])
            t, i = P.R.cast(O, np.tile([0, -1.0, 0], (k2, 1)), 14)
            ii = np.maximum(i, 0)
            p = O - UP * t[:, None]
            bed = (i >= 0) & (P.zone[ii] == P.zones.index(z)) & (P.FN[ii, 1] > 0.997)
            if not bed.any():
                continue
            y = np.percentile(p[bed][:, 1], 3)
            bed &= p[:, 1] < y + 0.25
            foot = np.full(k2, 4.0)
            for a in np.arange(0, 2 * np.pi, np.pi / 6):
                w, _ = P.R.cast(p + UP * 0.10, np.tile([np.cos(a), 0, np.sin(a)], (k2, 1)), 4.0)
                foot = np.minimum(foot, w)
            for j in np.flatnonzero(bed):
                want = np.exp(-((foot[j] - 0.9) / 1.1) ** 2) * (0.35 + 0.65 * (p[j][2] > -38))
                if m >= 46 or rng.random() > 0.16 * want:
                    continue
                f = floor_frame(P, p[j][0], p[j][2], p[j][1] + 0.4, (0, 0, 1))
                size = rng.uniform(1.0, 3.4)
                got = self.blot(f, size, "clay", ["conc_smooth"], wear=rng.uniform(0.15, 0.5), squeeze=rng.uniform(0.45, 0.85), least=0.25)
                if got and rng.random() < 0.6:
                    self.blot(f, size * rng.uniform(0.35, 0.7), "silt", ["conc_smooth"], wear=rng.uniform(0.2, 0.5), squeeze=rng.uniform(0.5, 0.9), least=0.2)
                m += got
        self.notes["sand in the basin"] = m

    def wallrides(self):
        """On every wall that is an obstacle: what wheels have left there, the more the longer the stretch of level ground before it."""
        P = self.P
        ON = BRICK + STONE + CONC + STEEL
        self.rides = []
        total = 0.0
        for name in P.of_kind("wall"):
            k = P.group(name) & (np.abs(P.CN[:, 1]) < 0.05) & (P.CA > 0.02)
            idx = np.flatnonzero(k)
            faces = {}
            for i in idx:
                nn = P.CN[i]
                key = (round(float(np.arctan2(nn[0], nn[2])) / 0.05), round(float(P.CC[i] @ nn) / 0.1))
                faces.setdefault(key, []).append(i)
            for ii in faces.values():
                nn = P.CN[ii[0]]
                h = np.cross(UP, nn)
                s = P.CV[ii] @ h
                s0, s1 = float(s.min()), float(s.max())
                top = float(P.CV[ii][..., 1].max())
                if s1 - s0 < 2.5:
                    continue
                at = np.arange(s0 + 0.5, s1 - 0.5, 0.5)
                base = h[None] * at[:, None] + nn[None] * (P.CC[ii[0]] @ nn)
                # level ground all along and out to 2.6 m (seen from the sky, beyond the eaves), and the wall whole from 0.2 to 1.6 m over it
                G = []
                for d in (1.2, 1.9, 2.6):
                    t, i = P.R.cast(np.column_stack([base[:, 0] + nn[0] * d, np.full(len(at), 40.0), base[:, 2] + nn[2] * d]), (0, -1, 0), 60)
                    G.append(np.where((i >= 0) & (P.FN[np.maximum(i, 0), 1] > 0.985), 40.0 - t, np.nan))
                G = np.array(G)
                good = np.isfinite(G).all(0) & (np.nan_to_num(G, nan=1e3).max(0) - np.nan_to_num(G, nan=-1e3).min(0) < 0.16)
                for c in (0.2, 0.9, 1.6):
                    y = np.where(good, G[0], 0.0) + c
                    t, i = P.R.cast(np.column_stack([base[:, 0] + nn[0] * 0.5, y, base[:, 2] + nn[2] * 0.5]), -nn, 1.0)
                    good &= (i >= 0) & (np.abs(t - 0.5) < 0.06)
                st = None
                for j, q in enumerate(list(good) + [False]):
                    if q and st is None:
                        st = j
                    if not q and st is not None:
                        a, b = at[st], at[j - 1]
                        if b - a > 2.4:
                            n = int(min(14, max(3, (b - a) * (1.1 if b - a < 12 else 0.7))))
                            # where one goes up, others do: in bundles of four or five
                            knots = [(self.rng.uniform(a + 0.9, b - 0.9), self.rng.uniform(0.18, 0.42), self.rng.uniform(0.25, 0.65)) for _ in range(max(1, round(n / 4.5)))]
                            for i in range(n):
                                c, lo, rise = knots[i % len(knots)]
                                L = float(self.rng.uniform(1.2, min(2.7, b - a)))
                                c = float(np.clip(c + self.rng.normal(0, 0.30), a + L / 2, b - L / 2)) if b - a > L else (a + b) / 2
                                jj = int(np.argmin(np.abs(at - c)))
                                lo, rise = float(np.clip(lo + self.rng.normal(0, 0.08), 0.12, 0.55)), float(rise * self.rng.uniform(0.6, 1.25))
                                p = h * c + nn * (P.CC[ii[0]] @ nn) + UP * (G[0][jj] + lo)
                                f = P.on(p, nn, 0.3)
                                got = self.ride(f, L, rise, ON, wear=float(self.rng.uniform(0.38, 0.80)), lean=float(self.rng.uniform(-0.2, 0.2)) * rise, dusty=self.rng.random() < 0.65) if f is not None else 0.0
                                if got > 0.8:
                                    total += got
                                    for sd in (-1, 1):                                # where the wheels hit, and where a tail came off
                                        for _ in range(int(self.rng.integers(0, 3))):
                                            g = P.on(p + h * sd * L * self.rng.uniform(0.30, 0.52) + UP * self.rng.uniform(-0.05, 0.22), nn, 0.3)
                                            self.blot(g, float(self.rng.uniform(0.05, 0.13)), "rubber on brick", ON, wear=self.rng.uniform(0.1, 0.5), squeeze=0.6, least=0.4)
                                    self.rides.append(dict(name=name, p=f.p.round(3).tolist(), n=[float(x) for x in f.n]))
                        st = None
        self.notes["wall rides"] = len(self.rides)
        self.notes["metres of wheel lines"] = round(total, 1)

    def below_fixed(self):
        """What has run down from the iron that is fixed to the walls: tie plates, the bolts of plates, lamps."""
        p = os.path.join(WORK, "geo", "dress.json")
        n = 0
        ON = STONE + BRICK + CONC
        for q in json.load(open(p)).get("fixed", []) if os.path.exists(p) else []:
            c, nn = np.array(q["p"]), np.array(q["n"])
            u = np.array([nn[2], 0, -nn[0]])
            if q["kind"] == "plate":
                if q.get("round") or q["name"] == "staff" or self.rng.random() < 0.35:
                    continue
                for sd in (-1, 1):
                    if self.rng.random() < 0.7:
                        f = self.P.on(c + u * sd * (q["w"] / 2 - 0.03) - UP * (q["h"] / 2 + 0.005), nn, 0.1)
                        n += self.run(f, self.rng.uniform(0.04, 0.09), self.rng.gamma(2.5, 0.12) + 0.12, "rust", ON, wear=self.rng.uniform(0.1, 0.5)) > 0
            else:
                k = 2 if q["kind"] == "tie" else 1
                for _ in range(k):
                    f = self.P.on(c + u * self.rng.normal(0, 0.045) - UP * (q["h"] / 2 * (0.72 if q["kind"] == "tie" else 0.35)), nn, 0.1)
                    n += self.run(f, self.rng.uniform(0.08, 0.20), self.rng.gamma(3.0, 0.20) + 0.25, "rust" if self.rng.random() < 0.75 else "dark", ON, wear=self.rng.uniform(0.0, 0.4)) > 0
        self.notes["runs below plates and ties"] = int(n)

    # ---- whoever skates here
    def tag(self, f, w, h, paint, wear, slots, turn=0.0, off=None):
        """A small rectangle with ragged ends (a sticker, a stroke of chalk), its middle at f, turned so far (degrees). 1 if it is there."""
        if f is None:
            return 0
        c, s = np.cos(np.radians(turn)), np.sin(np.radians(turn))
        g = anchors.Frame(f.p, f.n, f.h * c + f.u * s, f.u * c - f.h * s, f.slot, f.tri)
        q = self.s.decal(g, (-w / 2, -h / 2, w / 2, h / 2), self.only(slots), depth=0.05, cos=0.9, **({} if off is None else dict(off=off)))
        if sum(area2(xy) for _, _, xy, _ in q) < 0.9 * w * h:
            return 0
        o = self.rng.uniform(0, 7, 2)
        self.add(q, paint, wear, lambda xy: np.column_stack([np.full(len(xy), -1.96), xy[:, 1] / (h / 2)]), lambda xy: xy * 3.0 + o)
        return 1

    def stickers(self):
        """On posts, plates and doors of steel, where a hand reaches and somebody has stood: what is left of stickers, in small companies, half of them torn off."""
        P, rng = self.P, np.random.default_rng(77)
        SL = [q for q in ("steel_brown", "steel_dark", "steel_rivet", "steel_red", "iron") if q in P.slots]
        k = np.flatnonzero(np.isin(P.slot, [P.slots.index(q) for q in SL]) & (np.abs(P.FN[:, 1]) < 0.12))
        v = P.V[P.T[k]]
        A = np.linalg.norm(np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0]), axis=1) / 2
        ok = (v[..., 1].min(1) < 8.0) & (A > 0.004)
        k, v, A = k[ok], v[ok], A[ok]
        pick = rng.choice(len(k), 9000, p=A / A.sum())
        r = np.sqrt(rng.random(9000))[:, None]
        e = rng.random(9000)[:, None]
        p = v[pick, 0] * (1 - r) + v[pick, 1] * r * (1 - e) + v[pick, 2] * r * e
        n = P.FN[k[pick]]
        t, i = P.R.cast(p + n * 0.5, np.tile([0, -1.0, 0], (len(p), 1)), 4.0)
        good = (i >= 0) & (P.FN[np.maximum(i, 0), 1] > 0.97) & (t > 0.85) & (t < 1.85)
        # in sight of somebody who stands a metre off
        t2, j2 = P.R.cast(p + n * 0.02, n, 1.2)
        good &= (j2 < 0)
        self.stuck, n_all = [], 0
        for m in np.flatnonzero(good):
            if len(self.stuck) >= 44:
                break
            if any(np.linalg.norm(p[m] - q) < 1.5 for q in self.stuck):
                continue
            f = P.on(p[m], n[m], 0.1)
            if f is None or not self.free(f.p, 0.3):
                continue
            if f.slot == "steel_brown" and P.zones[P.zone[f.tri]] == "spillway":          # (not on the sluice gates: on so large a red they looked like marks for a test)
                continue
            got = 0
            for q in range(int(rng.integers(2, 9))):
                a = P.on(f.p + f.h * rng.normal(0, 0.13) + f.u * rng.normal(0, 0.15), f.n, 0.05)
                if a is None or a.n @ f.n < 0.98:
                    continue
                w = rng.uniform(0.045, 0.105)
                h = w * rng.uniform(0.45, 1.05)
                turn = rng.normal(0, 13)
                c = str(rng.choice(["cream", "white", "red", "blue", "black", "yellow", "works"], p=[0.24, 0.16, 0.16, 0.14, 0.16, 0.08, 0.06]))
                one = self.tag(a, w, h, c, rng.uniform(0.10, 0.62), SL, turn, off=anchors.OFF + 0.0005 * (q + 1))
                if one and rng.random() < 0.6:
                    self.tag(a, w * rng.uniform(0.45, 0.8), h * rng.uniform(0.22, 0.5), "black" if c not in ("black", "blue") else "cream", rng.uniform(0.15, 0.6), SL, turn, off=anchors.OFF + 0.0005 * (q + 1) + 0.0003)
                got += one
            if got:
                self.stuck.append(f.p.copy())
                n_all += got
        self.notes["stickers"] = n_all

    def chalk(self):
        """Tries counted on walls in fives, a cross where somebody takes off or has landed, an arrow."""
        P, rng = self.P, np.random.default_rng(91)
        ON = CONC + BRICK + STONE + STEEL
        n = 0
        W = P.s.walls(slots=ON, min_len=2.0, min_h=1.7, min_area=3.5)
        rng.shuffle(W)
        at = []
        for w in W:
            if n >= 16:
                break
            u = rng.uniform(w["u0"] + 0.6, w["u1"] - 0.6)
            q = P.s.on(w, u, w["y1"] - 0.05, 0.6)
            g, _ = P.s.ground(q[0], q[2], q[1])
            if g is None or self.traffic is not None and self.traffic(q[None, 0], q[None, 2])[0] < 0.04:
                continue
            y = g + rng.uniform(1.0, 1.4)
            if y > w["y1"] - 0.3 or any(np.hypot(*(q - o)[[0, 2]]) < 5.0 for o in at):
                continue
            f = P.on(P.s.on(w, u, y, 0.0), w["n"], 0.15)
            if f is None or not self.free(f.p, 0.4):
                continue
            x, got = 0.0, 0
            for g in range(int(rng.integers(1, 4))):
                last = 5 if g < 2 else int(rng.integers(2, 6))
                for j in range(min(last, 4)):
                    a = P.on(f.p + f.h * (x + 0.042 * j + rng.normal(0, 0.004)) + f.u * rng.normal(0, 0.008), f.n, 0.05)
                    got += self.tag(a, 0.012, rng.uniform(0.11, 0.15), "white", 0.42, ON, rng.normal(0, 5))
                if last == 5:
                    a = P.on(f.p + f.h * (x + 0.063), f.n, 0.05)
                    got += self.tag(a, 0.012, 0.21, "white", 0.42, ON, -58 + rng.normal(0, 4), off=anchors.OFF + 0.0004)
                x += 0.24
            n += got > 0
            if got:
                at.append(q)
        self.notes["tries counted"] = n
        # crosses and arrows on the ground before ledges
        m = 0
        E = [e for e in json.load(open(os.path.join(LEVEL, "edges.json"))) if e["kind"] == "ledge" and not e["closed"]]
        rng.shuffle(E)
        for e in E:
            if m >= 18:
                break
            a, b = np.array(e["pts"][0]), np.array(e["pts"][1])
            d = (a - b) * [1, 0, 1]
            if np.linalg.norm(d) < 0.3:
                continue
            d /= np.linalg.norm(d)
            q = a + d * rng.uniform(0.5, 1.3) + np.array(e["out"]) * rng.uniform(0.30, 0.7)
            f = floor_frame(P, q[0], q[2], q[1] + 0.2, (0, 0, 1))
            if f is None or abs(f.p[1] - a[1]) > 1.0 or not self.free(f.p, 0.3):
                continue
            t0 = rng.uniform(0, 90)
            got = sum(self.tag(f, 0.19, 0.020, "white", 0.45, ON, t0 + t, off=anchors.OFF + 0.0004 * k) for k, t in enumerate((0, 88)))
            if got == 2 and rng.random() < 0.35:
                g = P.on(f.p + np.array(e["out"]) * 0.25, f.n, 0.1)
                self.tag(g, 0.34, 0.018, "white", 0.45, ON, t0)
            m += got == 2
        self.notes["crosses in chalk"] = m

    def build(self):
        self.ghosts()
        self.words_on()
        self.levee()
        self.outfall()
        self.bands()
        self.penstocks()
        self.pits()
        self.forecourt()
        self.channel()
        self.undercroft()
        self.cellar()
        self.spillway()
        self.viaduct()
        self.terrace()
        self.haulroad()
        self.fishladder()
        self.weeps()
        self.below_iron()
        self.below_fixed()
        self.slip()
        self.trough()
        self.waterlines()
        self.mended()
        self.low_arches()
        self.wallrides()
        self.floors()
        self.lips()
        self.green()
        self.lichen()
        self.stickers()
        self.chalk()
        # (last, so that what chance has put elsewhere stays where it is)
        self.landing()
        self.crest()
        self.terrace_start()
        self.levee_start()
        self.gates()
        self.brick_banks()
        self.cull()
        return self


def main():
    P = anchors.Place()
    albedo = json.load(open(os.path.join(WORK, "geo", "albedo.json")))
    w = Work(P, albedo, traffic_map()).build()
    a = weld(w.arrays())
    np.savez(os.path.join(WORK, "geo", "skin_paint.npz"), **a)
    json.dump(dict(words=w.words, notes=w.notes, rides=w.rides, low=w.low, patches=w.patches), open(os.path.join(WORK, "geo", "paint.json"), "w"), indent=1)
    print(len(a["T"]), "triangles,", len(w.words), "words,", {k: v for k, v in w.notes.items()})


if __name__ == "__main__":
    main()
