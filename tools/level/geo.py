"""Plane geometry for the level kit: paths with rounded corners, ride profiles, arrangements of polygons.

Everything is in metres. Plan x = east, y = north; heights are z. A path's offset vectors `m` point to
its LEFT, so for a counter-clockwise outline they point inwards.
"""
import math

import numpy as np
from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt

STEP = 2.2          # degrees between facets of anything that is ridden


def unit(v):
    v = np.asarray(v, float)
    n = np.linalg.norm(v)
    return v / n if n > 1e-12 else v


def left(d):
    return np.array([-d[1], d[0]])


def rot2(v, a):
    c, s = math.cos(a), math.sin(a)
    return np.array([v[0] * c - v[1] * s, v[0] * s + v[1] * c])


def area(p):
    p = np.asarray(p, float)
    x, y = p[:, 0], p[:, 1]
    return 0.5 * float((x * np.roll(y, -1) - np.roll(x, -1) * y).sum())


def ccw(p):
    p = np.asarray(p, float)
    return p if area(p) > 0 else p[::-1].copy()


def polylen(p):
    return float(np.linalg.norm(np.diff(np.asarray(p, float), axis=0), axis=1).sum())


def arc(cx, cy, r, a0, a1, step=STEP, n=None):
    """Points on a circle from a0 to a1 degrees, both ends included."""
    if n is None:
        n = max(1, math.ceil(abs(a1 - a0) / step - 1e-9))
    a = np.radians(np.linspace(a0, a1, n + 1))
    return np.stack([cx + r * np.cos(a), cy + r * np.sin(a)], 1)


def circle(cx, cy, r, n=None, start=0.0):
    """Counter-clockwise ring without the repeated last point."""
    if n is None:
        n = math.ceil(360 / STEP)
    a = math.radians(start) + np.arange(n) * 2 * math.pi / n
    return np.stack([cx + r * np.cos(a), cy + r * np.sin(a)], 1)


def rect(x0, y0, x1, y1):
    return np.array([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], float)


def obox(cx, cy, w, d, deg=0.0):
    """Rectangle w (along) by d (across) turned by deg about its centre."""
    a = math.radians(deg)
    q = [(-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2)]
    return np.array([np.array([cx, cy]) + rot2(p, a) for p in q])


# ---- paths -------------------------------------------------------------------------------

class Path:
    """A plan curve sampled finely enough to ride. `pts` (n,2), `m` (n,2) left offsets, `s` arc length."""

    def __init__(self, pts, m, closed=False):
        self.pts = np.asarray(pts, float)
        self.m = np.asarray(m, float)
        self.closed = closed
        d = np.linalg.norm(np.diff(self.pts, axis=0), axis=1)
        self.s = np.concatenate([[0.0], np.cumsum(d)])
        self.L = float(self.s[-1])
        if closed:
            self.L += float(np.linalg.norm(self.pts[0] - self.pts[-1]))

    def __len__(self):
        return len(self.pts)

    def offset(self, d):
        d = np.asarray(d, float)
        if d.ndim == 1:
            d = d[:, None]
        return self.pts + self.m * d

    def reversed(self):
        return Path(self.pts[::-1], -self.m[::-1], self.closed)

    def moved(self, d):
        return Path(self.offset(d), self.m, self.closed)


def path(corners, closed=False, step=STEP, max_seg=None):
    """Polyline with corners (x, y[, r]) rounded to radius r (0 = sharp mitre)."""
    c = [(float(p[0]), float(p[1]), float(p[2]) if len(p) > 2 else 0.0) for p in corners]
    n = len(c)
    P = [np.array(q[:2]) for q in c]
    out, mm = [], []

    def put(p, m):
        if out and np.linalg.norm(out[-1] - p) < 1e-7:
            return
        out.append(np.array(p))
        mm.append(np.array(m))

    rng = range(n)
    for i in rng:
        if not closed and i == 0:
            put(P[0], left(unit(P[1] - P[0])))
            continue
        if not closed and i == n - 1:
            put(P[-1], left(unit(P[-1] - P[-2])))
            continue
        d1 = unit(P[i] - P[i - 1])
        d2 = unit(P[(i + 1) % n] - P[i])
        phi = math.atan2(d1[0] * d2[1] - d1[1] * d2[0], float(d1 @ d2))
        r = c[i][2]
        if abs(phi) < 1e-7:
            put(P[i], left(d1))
        elif r <= 1e-9:
            n1, n2 = left(d1), left(d2)
            put(P[i], (n1 + n2) / (1.0 + float(n1 @ n2)))
        else:
            t = r * math.tan(abs(phi) / 2)
            a = P[i] - d1 * t
            sg = 1.0 if phi > 0 else -1.0
            cen = a + left(d1) * sg * r
            k = max(1, math.ceil(math.degrees(abs(phi)) / step - 1e-9))
            for j in range(k + 1):
                d = rot2(d1, phi * j / k)
                put(cen - left(d) * sg * r, left(d))
    if closed and np.linalg.norm(out[0] - out[-1]) < 1e-7:
        out.pop()
        mm.pop()
    if max_seg:
        o2, m2 = [], []
        cnt = len(out)
        for i in range(cnt if closed else cnt - 1):
            a, b = out[i], out[(i + 1) % cnt]
            o2.append(a)
            m2.append(mm[i])
            L = np.linalg.norm(b - a)
            k = math.ceil(L / max_seg - 1e-9)
            if k > 1:
                nn = left(unit(b - a))
                for j in range(1, k):
                    o2.append(a + (b - a) * j / k)
                    m2.append(nn)
        if not closed:
            o2.append(out[-1])
            m2.append(mm[-1])
        out, mm = o2, m2
    return Path(out, mm, closed)


def poly_path(pts, closed=False):
    """Path through given points with mitred offsets (for curves already sampled finely)."""
    return path([(p[0], p[1]) for p in pts], closed)


def round_poly(poly, r, step=22.5):
    """Counter-clockwise polygon with every corner rounded by r."""
    poly = ccw(poly)
    return path([(p[0], p[1], r) for p in poly], closed=True, step=step).pts


def inset(poly, d):
    """Mitre inset of a counter-clockwise polygon, vertex for vertex."""
    p = path([(q[0], q[1]) for q in poly], closed=True)
    if len(p.pts) != len(poly):
        raise ValueError("inset: polygon has duplicate points")
    return p.offset(d)


# ---- profiles: (d, h) with d horizontal towards the rising side --------------------------------

def prof_quarter(R, deg, vert=0.0, step=STEP):
    n = max(1, math.ceil(deg / step - 1e-9))
    a = np.radians(np.linspace(0, deg, n + 1))
    p = np.stack([R * np.sin(a), R * (1 - np.cos(a))], 1)
    if vert > 1e-9:
        t = math.radians(deg)
        p = np.vstack([p, p[-1] + vert * np.array([math.cos(t), math.sin(t)])])
    return p


def short(P, most):
    """A polyline whose pieces are at most that long."""
    P = np.asarray(P, float)
    out = [P[:1]]
    for a, b in zip(P[:-1], P[1:]):
        k = max(1, math.ceil(float(np.linalg.norm(b - a)) / most - 1e-9))
        out.append(a + (b - a) * (np.arange(1, k + 1) / k)[:, None])
    return np.vstack(out)


def quarter_for(h, deg, step=STEP):
    """Quarter pipe of exactly height h whose lip stands at `deg`."""
    return prof_quarter(h / (1 - math.cos(math.radians(deg))), deg, 0.0, step)


def prof_bank(h, deg, rf=1.5, rc=0.0, step=STEP):
    """Bank of height h at `deg`, foot radius rf, crest radius rc (0 = sharp crest)."""
    t = math.radians(deg)
    n = max(1, math.ceil(deg / step - 1e-9))
    pts = []
    if rf > 0:
        a = np.linspace(0, t, n + 1)
        pts += list(np.stack([rf * np.sin(a), rf * (1 - np.cos(a))], 1))
    else:
        pts.append(np.array([0.0, 0.0]))
    rest = h - (rf + rc) * (1 - math.cos(t))
    if rest < -1e-9:
        raise ValueError("bank of %.2f m is too low for its radii at %.0f degrees" % (h, deg))
    L = rest / math.sin(t)
    if L > 1e-9:
        pts.append(pts[-1] + L * np.array([math.cos(t), math.sin(t)]))
    if rc > 0:
        cen = pts[-1] + rc * np.array([math.sin(t), -math.cos(t)])
        a = np.linspace(t, 0, n + 1)[1:]
        pts += list(np.stack([cen[0] - rc * np.sin(a), cen[1] + rc * np.cos(a)], 1))
    return np.array(pts)


def prof_ramp(h, run, r, step=STEP):
    """From one level to another h higher over `run` metres: arc, straight, arc, both of radius r; as gentle as that allows."""
    lo, hi = math.radians(0.5), math.radians(80.0)
    length = lambda t: 2 * r * math.sin(t) + (h - 2 * r * (1 - math.cos(t))) / math.tan(t)
    for _ in range(80):
        t = 0.5 * (lo + hi)
        lo, hi = (t, hi) if length(t) > run else (lo, t)
    if h < 2 * r * (1 - math.cos(t)) - 1e-9 or abs(length(t) - run) > 1e-6:
        raise ValueError("no ramp %.2f m high and %.2f m long with radii of %.2f m" % (h, run, r))
    p = prof_bank(h, math.degrees(t), r, r, step)
    p[-1] = (run, h)
    return p


def prof_pieces(pieces, step=STEP):
    """Profile made of [(length, tangent degrees at its start, at its end)]: arcs and straights joined tangentially."""
    p = [np.array([0.0, 0.0])]
    for L, a, b in pieces:
        n = max(1, math.ceil(abs(b - a) / step - 1e-9))
        t = np.radians(np.linspace(a, b, n + 1))
        for t0, t1 in zip(t[:-1], t[1:]):
            d = t1 - t0
            s = L / n
            if abs(d) < 1e-9:
                p.append(p[-1] + s * np.array([math.cos(t0), math.sin(t0)]))
            else:
                p.append(p[-1] + s / d * np.array([math.sin(t1) - math.sin(t0), math.cos(t0) - math.cos(t1)]))
    return np.array(p)


def prof_apron(h, ramp_h, ramp_deg, deg, rf, rc, r0=8.0, step=STEP):
    """A bank with a gentle ramp before its foot, so that a push can be kept up nearly to the bank."""
    a, b = math.radians(ramp_deg), math.radians(deg)
    L1 = (ramp_h - r0 * (1 - math.cos(a))) / math.sin(a)
    L2 = (h - ramp_h - rf * (math.cos(a) - math.cos(b)) - rc * (1 - math.cos(b))) / math.sin(b)
    if L1 < 0 or L2 < 0:
        raise ValueError("no room for a ramp of %.2f m and a bank of %.2f m" % (ramp_h, h - ramp_h))
    p = prof_pieces([(r0 * a, 0.0, ramp_deg), (L1, ramp_deg, ramp_deg), (rf * (b - a), ramp_deg, deg), (L2, deg, deg), (rc * b, deg, 0.0)], step)
    p[-1, 1] = h
    return p


def quarter_pieces(R, deg, h=None):
    """A quarter pipe for Blend: [(length, tangent degrees at its start, at its end)]. h: carried on straight up to that height."""
    out = [(R * math.radians(deg), 0.0, deg)]
    if h is not None:
        rest = h - R * (1 - math.cos(math.radians(deg)))
        if rest > 1e-9:
            out.append((rest / math.sin(math.radians(deg)), deg, deg))
    return out


def bank_pieces(h, deg, rf=1.5, rc=0.0):
    """A bank for Blend."""
    t = math.radians(deg)
    L = (h - (rf + rc) * (1 - math.cos(t))) / math.sin(t)
    if L < 0:
        raise ValueError("bank of %.2f m is too low for its radii at %.0f degrees" % (h, deg))
    return ([(rf * t, 0.0, deg)] if rf > 0 else []) + [(L, deg, deg)] + ([(rc * t, deg, 0.0)] if rc > 0 else [])


class Blend:
    """Ride profiles of one height that turn into one another without losing their smoothness.

    What is blended is the direction of the surface at each share of its length, not the position of
    its points: every mixture is then made of arcs joined tangentially, with facets no bigger than those of
    the profiles it is made of.
    """

    def __init__(self, h, *pieces, step=2.0, top_step=1.3, dmax=0.35):
        self.h = h
        nodes, self.len = [], []
        for p in pieces:
            s = np.concatenate([[0.0], np.cumsum([q[0] for q in p])])
            a = [p[0][1]] + [q[2] for q in p]
            for i in range(len(p) - 1):
                if abs(p[i][2] - p[i + 1][1]) > 1e-9:
                    raise ValueError("a profile to blend must not have corners")
            nodes.append((s / s[-1], np.array(a, float)))
            self.len.append(float(s[-1]))
        us = sorted({round(float(u), 12) for n in nodes for u in n[0]})
        u = [0.0]
        for a, b in zip(us[:-1], us[1:]):
            turn = max(abs(np.interp(b, *n) - np.interp(a, *n)) for n in nodes)
            st = top_step if top_step and b > 1 - 1e-9 and len(us) > 2 else step
            k = max(1, math.ceil(max(turn / st, max(self.len) * (b - a) / dmax) - 1e-9))
            u += [a + (b - a) * (i + 1) / k for i in range(k)]
        self.u = np.array(u)
        self.n = len(u)
        self.th = np.array([np.interp(self.u, *n) for n in nodes])

    def prof(self, w):
        """Points (d, h) of the mixture with weights w (they should add up to 1)."""
        th = np.radians(np.asarray(w, float) @ self.th)
        a, b = th[:-1], th[1:]
        du = np.diff(self.u)
        t = b - a
        flat = np.abs(t) < 1e-9
        t = np.where(flat, 1.0, t)
        dx = np.where(flat, np.cos(a), (np.sin(b) - np.sin(a)) / t) * du
        dz = np.where(flat, np.sin(a), (np.cos(a) - np.cos(b)) / t) * du
        k = self.h / dz.sum()
        p = np.column_stack([np.concatenate([[0], np.cumsum(dx)]), np.concatenate([[0], np.cumsum(dz)])]) * k
        p[-1, 1] = self.h
        return p

    def lip_angle(self, w):
        return float(np.asarray(w, float) @ self.th[:, -1])

    def at_width(self, t):
        """Weight of the second of two profiles at which the mixture's width is a share t of the way between theirs (the width runs away
        where the angles get small: mixed by weight alone, a wall's foot and its crest get most of their way in the last tenth)."""
        if not hasattr(self, "_w"):
            k = np.linspace(0.0, 1.0, 1001)
            self._w = k, np.array([self.prof((1 - q, q))[-1, 0] for q in k])
        k, w = self._w
        return np.interp(w[0] + (w[-1] - w[0]) * np.asarray(t, float), w, k)


def stations(a, b, turn, width=0.0, step=1.2, plan_step=2.0, dmax=0.13, weight=None):
    """Places from a to b at which to cut a wall whose profile turns by `turn` degrees (as `weight` of smooth01 goes, or smooth01 itself), and gets
    `width` wider, as smooth01 goes from a to b."""
    n = 4000
    x = np.linspace(0.0, 1.0, n + 1)
    L = abs(b - a)
    w = np.maximum(np.abs(np.diff(weight(smooth01(x)) if weight else smooth01(x))) * turn / step, np.diff(x) * L / dmax)
    phi = np.degrees(np.arctan(width / L * 6.0 * x * (1.0 - x)))
    w = np.maximum(w, np.abs(np.diff(phi)) / plan_step)
    c = np.concatenate([[0.0], np.cumsum(w)])
    k = max(1, math.ceil(c[-1] - 1e-9))
    q = np.interp(np.linspace(0.0, c[-1], k + 1), c, x)
    q[0], q[-1] = 0.0, 1.0
    return a + (b - a) * q


def runs(names):
    """[(end, name...)] for a list of names or tuples, one per piece between two points."""
    out = []
    for j, nm in enumerate(names):
        t = nm if isinstance(nm, tuple) else (nm,)
        if out and out[-1][1:] == t:
            out[-1] = (j + 1,) + t
        else:
            out.append((j + 1,) + t)
    return out


def lip_angles(prof):
    """Slope in degrees of the last facet of each profile (n, k, 2)."""
    d = prof[:, -1] - prof[:, -2]
    return np.degrees(np.arctan2(d[:, 1], d[:, 0]))


def resample(prof, n):
    """n points evenly spaced by length."""
    prof = np.asarray(prof, float)
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(prof, axis=0), axis=1))])
    s = np.linspace(0, d[-1], n)
    out = np.stack([np.interp(s, d, prof[:, k]) for k in range(prof.shape[1])], 1)
    out[0], out[-1] = prof[0], prof[-1]
    return out


def fair(prof, n, step=STEP, dmax=0.35):
    """n points along a profile, dense where it turns and sparse where it is straight.

    The profile is taken as a polyline of short facets; equal shares of (turning / step + length / dmax).
    """
    prof = np.asarray(prof, float)
    d = np.diff(prof, axis=0)
    L = np.linalg.norm(d, axis=1)
    keep = L > 1e-9
    prof = np.vstack([prof[:1], prof[1:][keep]])
    d, L = d[keep], L[keep]
    a = np.degrees(np.unwrap(np.arctan2(d[:, 1], d[:, 0])))
    turn = np.abs(np.diff(a))
    # the turn at a vertex is spread over the facets either side of it, in proportion to their length
    w = L / dmax
    for i, t in enumerate(turn):
        l0, l1 = L[i], L[i + 1]
        if min(l0, l1) < 0.25 * max(l0, l1):          # a fillet facet beside a straight: all of it to the fillet
            w[i if l0 < l1 else i + 1] += t / step
        else:
            w[i] += 0.5 * t / step
            w[i + 1] += 0.5 * t / step
    c = np.concatenate([[0], np.cumsum(w)])
    s = np.linspace(0, c[-1], n)
    out = np.stack([np.interp(s, c, prof[:, k]) for k in range(2)], 1)
    out[0], out[-1] = prof[0], prof[-1]
    return out


def smooth01(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3 - 2 * x)


def smoother01(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * x * (x * (6 * x - 15) + 10)


# ---- openings in walls (s along the wall, z up) ---------------------------------------------

def arch_opening(sc, w, sill, spring, rise=None, n=None):
    """Counter-clockwise outline of an opening centred at sc. rise None = full half circle."""
    h = w / 2.0
    if rise is None or abs(rise - h) < 1e-9:
        r, cz, a0 = h, spring, 0.0
        half = 180.0
    else:
        r = (h * h + rise * rise) / (2 * rise)
        cz = spring + rise - r
        a0 = math.degrees(math.asin(min(1.0, (spring - cz) / r)))
        half = 180.0 - 2 * a0
    if n is None:
        n = max(8, int(math.ceil(half / 9)))
    top = arc(sc, cz, r, a0, a0 + half, n=n)
    return np.vstack([[(sc - h, sill), (sc + h, sill)], top])


def rect_opening(sc, w, z0, z1):
    return np.array([(sc - w / 2, z0), (sc + w / 2, z0), (sc + w / 2, z1), (sc - w / 2, z1)], float)


# ---- arrangements ---------------------------------------------------------------------------

def cdt(polys, lines=(), eps=1e-5):
    """Constrained triangulation of overlapping polygons.

    Returns vertices (n,2), counter-clockwise triangles (m,3), and for each triangle the list of
    the polygons it lies in. Given points keep their exact coordinates.
    """
    vs, faces, edges = [], [], []
    for p in polys:
        b = len(vs)
        p = ccw(np.asarray(p, float)[:, :2])
        vs += [(float(q[0]), float(q[1])) for q in p]
        faces.append(list(range(b, b + len(p))))
    for l in lines:
        b = len(vs)
        vs += [(float(q[0]), float(q[1])) for q in l]
        edges += [(b + i, b + i + 1) for i in range(len(l) - 1)]
    r = delaunay_2d_cdt([Vector(v) for v in vs], edges, faces, 0, eps, True)
    V = np.array([(v[0], v[1]) for v in r[0]], float).reshape(-1, 2)
    for i, o in enumerate(r[3]):
        if o:
            V[i] = vs[o[0]]
    T = np.array(r[2], int).reshape(-1, 3)
    member = [list(m) for m in r[5]]
    if len(T):
        a, b, c = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]
        ar = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (c[:, 0] - a[:, 0])
        neg = ar < 0
        T[neg] = T[neg][:, ::-1]
        keep = np.abs(ar) > 1e-10
        T = T[keep]
        member = [m for m, k in zip(member, keep) if k]
    return V, T, member


def tri_poly(outer, holes=()):
    """Triangulate a polygon with holes. Returns (V, T)."""
    V, T, mem = cdt([outer] + list(holes))
    keep = [0 in m and not any(k > 0 for k in m) for m in mem]
    return V, T[np.array(keep, bool)] if len(T) else T


def inside(poly, p):
    """Even-odd test for one point."""
    x, y = p
    c = False
    n = len(poly)
    j = n - 1
    for i in range(n):
        xi, yi = poly[i][0], poly[i][1]
        xj, yj = poly[j][0], poly[j][1]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
            c = not c
        j = i
    return c
