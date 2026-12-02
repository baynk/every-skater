"""Where things go on the drawn world, by the names of its obstacles and by rule, so that what is put there survives a change of the geometry.

  P = Place()
  f = P.spot("Levee Bank Five", 0.5, 1.6)           half way along it, 1.6 m up: a frame (p, n, h, u) on the drawn surface; h to the right for who looks at it, u up it
  g = P.walk(f, 0.8)                                 0.8 m to the right of it, along the surface, at the same height (round bowls and corners too)
  q = P.decal(f, (x0, y0, x1, y1), slots, ...)       what of the drawn triangles lies in that rectangle of the frame: exactly on them, a few mm in front

Nothing in here knows a coordinate. Collision (col.bin) says which obstacle is where, the drawn mesh says what the surface is.
"""
import json
import os
import sys
from dataclasses import dataclass, field

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rays import Rays
from survey import Survey
from world import LEVEL, WORK

UP = np.array([0, 1.0, 0])
OFF = 0.003                         # metres in front of what is below


def unit(v):
    v = np.asarray(v, float)
    return v / max(np.linalg.norm(v), 1e-12)


@dataclass
class Frame:
    p: np.ndarray                   # on the drawn surface
    n: np.ndarray                   # out of it (smooth)
    h: np.ndarray                   # to the right for who looks at it
    u: np.ndarray                   # up it
    slot: str = ""
    tri: int = -1


def frame(p, n, slot="", tri=-1, right=None):
    n = unit(n)
    if right is None:
        right = np.cross(UP, n)
        if np.linalg.norm(right) < 0.05:
            right = np.array([1.0, 0, 0])
    h = unit(right - n * (right @ n))
    return Frame(np.asarray(p, float), n, h, np.cross(n, h), slot, tri)


class Surface:
    """Triangles with smooth normals and slots, and what can be asked of them. Place is one; tests make small ones."""

    def __init__(self, V, N, T, slot, slots):
        self.V, self.VN, self.T = np.asarray(V, float), np.asarray(N, float), np.asarray(T)
        self.slot, self.slots = np.asarray(slot), list(slots)
        p = self.V[self.T]
        n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
        self.A = np.linalg.norm(n, axis=1) / 2
        self.FN = n / np.maximum(2 * self.A, 1e-12)[:, None]
        self.lo, self.hi = p.min(1), p.max(1)
        self.R = Rays(self.V, self.T)
        self.all3 = (np.arange(len(self.T)), self.lo, self.hi)

    def mask(self, slots):
        return np.isin(self.slot, [self.slots.index(s) for s in slots if s in self.slots])

    def only(self, slots):
        """The triangles of these slots, ready for decal(keep=)."""
        i = np.flatnonzero(self.mask(slots) & (self.A > 1e-9))
        return (i, self.lo[i], self.hi[i])

    def smooth(self, tri, q):
        a, b, c = self.V[self.T[tri]]
        w = self.bary(a, b, c, np.atleast_2d(q))[0]
        n = w @ self.VN[self.T[tri]]
        return unit(n) if np.linalg.norm(n) > 1e-6 else self.FN[tri]

    @staticmethod
    def bary(a, b, c, q):
        e1, e2 = b - a, c - a
        d11, d12, d22 = e1 @ e1, e1 @ e2, e2 @ e2
        den = max(d11 * d22 - d12 * d12, 1e-18)
        r = q - a
        s1, s2 = r @ e1, r @ e2
        v = (d22 * s1 - d12 * s2) / den
        w = (d11 * s2 - d12 * s1) / den
        return np.column_stack([1 - v - w, v, w])

    def on(self, p, n, reach=0.35, right=None):
        """The drawn surface at p, looked for along n from in front: a frame, or None."""
        n = unit(n)
        t, i = self.R.cast([p + n * reach], -n, 2 * reach)
        if i[0] < 0:
            return None
        q = p + n * (reach - t[0])
        k = int(i[0])
        if self.FN[k] @ n < 0.15:                                    # the back of something
            return None
        return frame(q, self.smooth(k, q), self.slots[self.slot[k]], k, right)

    def walk(self, f, d, step=0.12, level=True):
        """d metres to the right along the surface (left if negative), at the same height."""
        sg = 1.0 if d >= 0 else -1.0
        left = abs(d)
        y0 = f.p[1]
        while left > 1e-9:
            s = min(step, left)
            g = self.on(f.p + f.h * sg * s, f.n, 0.30, f.h)
            if g is None:
                return None
            if level and abs(g.n[1]) < 0.98 and abs(g.u[1]) > 0.1:
                g2 = self.on(g.p + g.u * (y0 - g.p[1]) / g.u[1], g.n, 0.30, f.h)
                if g2 is not None:
                    g = g2
            # a chord is shorter than what it spans: count what was really gone, level
            left -= max(np.linalg.norm(g.p - f.p), 1e-3)
            if level and abs(g.n[1]) < 0.98:
                g = frame(g.p, g.n, g.slot, g.tri)
                if g.h @ f.h < 0:
                    g = frame(g.p, g.n, g.slot, g.tri, -g.h)
            f = g
        return f

    def climb(self, f, d, step=0.12):
        """d metres up the surface (down if negative)."""
        sg = 1.0 if d >= 0 else -1.0
        left = abs(d)
        while left > 1e-9:
            s = min(step, left)
            g = self.on(f.p + f.u * sg * s, f.n, 0.30, f.h)
            if g is None:
                return None
            left -= max(np.linalg.norm(g.p - f.p), 1e-3)
            f = g
        return f

    def decal(self, f, rect, keep=None, off=OFF, depth=0.30, cos=0.55):
        """The triangles under a rectangle (x0, y0, x1, y1 in metres along f.h and f.u): list of polygons as (positions, normals, xy in the frame, triangle).
        keep: triangles it may lie on (from only()), depth: how far from the frame's plane, cos: how far a triangle may be turned from it."""
        x0, y0, x1, y1 = rect
        c = np.array([f.p + f.h * x + f.u * y + f.n * z for x in (x0, x1) for y in (y0, y1) for z in (-depth, depth)])
        lo, hi = c.min(0), c.max(0)
        idx, l, h = self.all3 if keep is None else keep
        out = []
        for t in idx[(l[:, 0] <= hi[0]) & (h[:, 0] >= lo[0]) & (l[:, 2] <= hi[2]) & (h[:, 2] >= lo[2]) & (l[:, 1] <= hi[1]) & (h[:, 1] >= lo[1])]:
            if self.FN[t] @ f.n < cos or self.A[t] < 1e-9:
                continue
            P = self.V[self.T[t]]
            q = P - f.p
            L = np.column_stack([q @ f.h, q @ f.u, q @ f.n])
            if L[:, 0].max() <= x0 or L[:, 0].min() >= x1 or L[:, 1].max() <= y0 or L[:, 1].min() >= y1 or L[:, 2].min() > depth or L[:, 2].max() < -depth:
                continue
            poly = clip_rect(L, x0, y0, x1, y1)
            if len(poly) < 3:
                continue
            poly = np.array(poly)
            if np.abs(poly[:, 2]).max() > depth:
                continue
            X = f.p + poly[:, :1] * f.h + poly[:, 1:2] * f.u + poly[:, 2:3] * f.n
            w = self.bary(P[0], P[1], P[2], X)
            n = w @ self.VN[self.T[t]]
            n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
            out.append((X + n * off, n, poly[:, :2], int(t)))
        return out


def clip_rect(L, x0, y0, x1, y1):
    """A triangle in (x, y, z), cut to a rectangle in x and y."""
    poly = [tuple(q) for q in L]
    for ax, v, sg in ((0, x0, 1), (0, x1, -1), (1, y0, 1), (1, y1, -1)):
        out = []
        for i in range(len(poly)):
            p, q = poly[i], poly[(i + 1) % len(poly)]
            dp, dq = sg * (p[ax] - v), sg * (q[ax] - v)
            if dp >= 0:
                out.append(p)
            if (dp > 0 > dq) or (dp < 0 < dq):
                t = dp / (dp - dq)
                out.append(tuple(p[k] + t * (q[k] - p[k]) for k in range(3)))
        poly = out
        if len(poly) < 3:
            return []
    return poly


def area2(poly):
    x, y = poly[:, 0], poly[:, 1]
    return 0.5 * abs(np.dot(x, np.roll(y, -1)) - np.dot(y, np.roll(x, -1)))


class Place(Surface):
    def __init__(self, survey=None, level=LEVEL):
        s = survey or Survey()
        g = np.load(os.path.join(WORK, "geo", "world.npz"))
        super().__init__(s.V, g["N"], s.T, s.slot, s.slots)
        self.R = s.R
        self.s, self.zone, self.zones = s, s.zone, s.zones
        self.meta = json.load(open(os.path.join(level, "meta.json")))
        c = json.load(open(os.path.join(level, "col.json")))
        self.CV = np.fromfile(os.path.join(level, "col.bin"), "<f4").reshape(-1, 3, 3).astype(float)
        self.CG = np.zeros(len(self.CV), int)
        self.CO = np.full(len(self.CV), -1)
        self.objects = c["objects"]
        for k, o in enumerate(c["objects"]):
            for a, m in o["ranges"]:
                self.CG[a:a + m] = o["group"]
                self.CO[a:a + m] = k
        n = np.cross(self.CV[:, 1] - self.CV[:, 0], self.CV[:, 2] - self.CV[:, 0])
        self.CA = np.linalg.norm(n, axis=1) / 2
        self.CN = n / np.maximum(2 * self.CA, 1e-12)[:, None]
        self.CC = self.CV.mean(1)
        self.names = {q["name"]: int(k) for k, q in self.meta["groups"].items()}
        self.kinds = {q["name"]: q["kind"] for q in self.meta["groups"].values()}
        self.zone_of = {q["name"]: q["zone"] for q in self.meta["groups"].values()}
        self.faces = {}

    # ---- obstacles
    def group(self, name):
        return self.CG == self.names[name]

    def box(self, name):
        v = self.CV[self.group(name)].reshape(-1, 3)
        return v.min(0), v.max(0)

    def of_kind(self, kind, zone=None):
        return [n for n in sorted(self.names, key=lambda x: self.names[x]) if self.kinds[n] == kind and (zone is None or self.zone_of[n] == zone)]

    def face(self, name, side=None, what="slope"):
        """The part of an obstacle that looks one way: triangle numbers (collision), facing (level), along (to the right for who looks at it)."""
        key = (name, None if side is None else tuple(side), what)
        if key not in self.faces:
            self.faces[key] = self._face(name, side, what)
        return self.faces[key]

    def _face(self, name, side, what):
        k = self.group(name) & (self.CA > 1e-6)
        ny = self.CN[:, 1]
        k &= (ny > 0.06) & (ny < 0.985) if what == "slope" else (np.abs(ny) <= 0.06) if what == "wall" else (ny >= 0.985)
        if side is not None:
            sd = unit(np.array([side[0], 0, side[-1]]))
            hn = self.CN * [1, 0, 1]
            ln = np.linalg.norm(hn, axis=1)
            k &= (hn @ sd) > 0.75 * np.maximum(ln, 1e-9)
        idx = np.flatnonzero(k)
        if not len(idx):
            return None
        f = (self.CN[idx] * self.CA[idx][:, None]).sum(0)
        f[1] = 0
        if np.linalg.norm(f) < 0.2 * self.CA[idx].sum():
            f = np.asarray(side if side is not None else (0, 0, 1), float) if side is not None else f
        f = unit(f) if np.linalg.norm(f) > 1e-9 else np.array([0, 0, 1.0])
        return dict(idx=idx, f=f, a=np.cross(UP, f))

    def spot(self, name, at=0.5, y=None, side=None, what="slope", rise=None):
        """A frame on the drawn surface: at (0 to 1) along an obstacle from left to right for who looks at it, y metres up (world) or rise (0 to 1) of its height."""
        q = self.face(name, side, what)
        if q is None:
            return None
        i = q["idx"]
        v = self.CV[i]
        s = v @ q["a"]
        s0, s1 = s.min(), s.max()
        y0, y1 = v[..., 1].min(), v[..., 1].max()
        ty = y if y is not None else y0 + (0.5 if rise is None else rise) * (y1 - y0)
        ts = s0 + at * (s1 - s0)
        # the triangle that holds (ts, ty), seen from the front, or the nearest
        best, bq, bd = -1, None, 1e9
        near = (s.min(1) <= ts + 1.5) & (s.max(1) >= ts - 1.5) & (v[..., 1].min(1) <= ty + 1.0) & (v[..., 1].max(1) >= ty - 1.0)
        hold = near & (s.min(1) <= ts) & (s.max(1) >= ts) & (v[..., 1].min(1) <= ty) & (v[..., 1].max(1) >= ty)
        for k in [*np.flatnonzero(hold), *np.flatnonzero(near & ~hold)]:
            if bd == 0.0:
                break
            tri = np.column_stack([s[k], v[k, :, 1]])
            w, d = nearest_in(tri, np.array([ts, ty]))
            if d < bd - 1e-9:
                best, bd, bq = k, d, w
        if best < 0 or bd > 0.6:
            return None
        p = bq @ v[best]
        return self.on(p, self.CN[i[best]], 0.30)

    def length(self, name, side=None, what="slope"):
        q = self.face(name, side, what)
        s = self.CV[q["idx"]] @ q["a"]
        return float(np.ptp(s))

    def heights(self, name, side=None, what="slope"):
        q = self.face(name, side, what)
        y = self.CV[q["idx"]][..., 1]
        return float(y.min()), float(y.max())


def nearest_in(tri, q):
    """Barycentric weights of the point of a 2D triangle nearest to q, and how far it is."""
    a, b, c = tri
    M = np.column_stack([b - a, c - a])
    det = M[0, 0] * M[1, 1] - M[0, 1] * M[1, 0]
    if abs(det) > 1e-12:
        v, w = np.linalg.solve(M, q - a)
        if v >= -1e-9 and w >= -1e-9 and v + w <= 1 + 1e-9:
            return np.array([1 - v - w, v, w]), 0.0
    best, bd = None, 1e9
    for i, j in ((0, 1), (1, 2), (2, 0)):
        d = tri[j] - tri[i]
        t = np.clip((q - tri[i]) @ d / max(d @ d, 1e-12), 0, 1)
        r = np.linalg.norm(tri[i] + d * t - q)
        if r < bd:
            w = np.zeros(3)
            w[i], w[j] = 1 - t, t
            best, bd = w, r
    return best, bd


if __name__ == "__main__":
    P = Place()
    for n in ("Levee Bank Five", "The Elbow", "Pit Two", "Undercroft Bank West", "Outfall Corner"):
        f = P.spot(n, 0.5, rise=0.5)
        print(n, f and (f.p.round(2), f.n.round(2), f.h.round(2), f.slot))
        if f:
            g = P.walk(f, 2.0)
            print("   2 m right:", g and (g.p.round(2), g.n.round(2)))
