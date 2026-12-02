"""Tiny mesh builder for art geometry (Godot space: y up)."""
import numpy as np


class Mesh:
    def __init__(self):
        self.V, self.N, self.UV, self.T, self.S, self.C = [], [], [], [], [], []
        self.slots = []
        self.n = 0

    def slot(self, s):
        if s not in self.slots:
            self.slots.append(s)
        return self.slots.index(s)

    def add(self, v, n, uv, t, slot, col=(0, 0, 0, 0)):
        v = np.asarray(v, float).reshape(-1, 3)
        k = len(v)
        self.V.append(v)
        self.N.append(np.broadcast_to(np.asarray(n, float), (k, 3)).copy())
        self.UV.append(np.asarray(uv, float).reshape(-1, 2))
        self.T.append(np.asarray(t, int).reshape(-1, 3) + self.n)
        self.S.append(np.full(len(self.T[-1]), self.slot(slot)))
        c = np.asarray(col, float)
        self.C.append(np.broadcast_to(c, (k, 4)).copy())
        self.n += k

    def quad(self, a, b, c, d, slot, col=(0, 0, 0, 0), uv=None, n=None):
        """Counter-clockwise seen from the front."""
        a, b, c, d = (np.asarray(p, float) for p in (a, b, c, d))
        if n is None:
            n = np.cross(b - a, d - a)
            if np.linalg.norm(n) < 1e-12:
                n = np.cross(c - b, d - b)
            n = n / max(np.linalg.norm(n), 1e-12)
        if uv is None:
            w, h = np.linalg.norm(b - a), np.linalg.norm(d - a)
            uv = [(0, h), (w, h), (w, 0), (0, 0)]
        self.add([a, b, c, d], n, uv, [(0, 1, 2), (0, 2, 3)], slot, col)

    def bar(self, p, q, side, depth, w, d, slot, col=(0, 0, 0, 0), ends=False):
        """A square bar from p to q; side and depth are unit vectors across it, w and d its sizes along them."""
        p, q, s, n = (np.asarray(x, float) for x in (p, q, side, depth))
        s, n = s * w / 2, n * d / 2
        L = np.linalg.norm(q - p)
        ring = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
        c0 = [p + s * i + n * j for i, j in ring]
        c1 = [q + s * i + n * j for i, j in ring]
        ax = (q - p) / max(L, 1e-9)
        flip = np.dot(np.cross(side, depth), ax) < 0
        for k in range(4):
            j = (k + 1) % 4
            e = np.linalg.norm(c0[j] - c0[k])
            uv = [(0, 0), (0, e), (L, e), (L, 0)]
            if flip:
                self.quad(c0[k], c1[k], c1[j], c0[j], slot, col, [(0, 0), (L, 0), (L, e), (0, e)])
            else:
                self.quad(c0[k], c0[j], c1[j], c1[k], slot, col, uv)
        if ends:
            a = c0 if not flip else c0[::-1]
            self.quad(a[3], a[2], a[1], a[0], slot, col)
            b = c1 if not flip else c1[::-1]
            self.quad(b[0], b[1], b[2], b[3], slot, col)

    def tube(self, pts, r, slot, sides=8, col=(0, 0, 0, 0), up=(0, 1, 0), caps=False, v0=0.0):
        pts = np.asarray(pts, float)
        r = np.broadcast_to(np.asarray(r, float), (len(pts),))
        t = np.gradient(pts, axis=0)
        t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
        u = np.asarray(up, float)
        if abs(np.dot(u, t[0])) > 0.95:
            u = np.array([1.0, 0, 0])
        rings, nor = [], []
        for k in range(len(pts)):
            a = u - t[k] * np.dot(u, t[k])
            a /= max(np.linalg.norm(a), 1e-9)
            b = np.cross(t[k], a)
            u = a
            ang = np.linspace(0, 2 * np.pi, sides + 1)
            d = np.cos(ang)[:, None] * a + np.sin(ang)[:, None] * b
            rings.append(pts[k] + d * r[k])
            nor.append(d)
        V = np.vstack(rings)
        N = np.vstack(nor)
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]) + v0
        UV = np.vstack([np.column_stack([np.linspace(0, 2 * np.pi * r[k], sides + 1), np.full(sides + 1, L[k])]) for k in range(len(pts))])
        T = []
        m = sides + 1
        for k in range(len(pts) - 1):
            for s in range(sides):
                a, b, c, d = k * m + s, k * m + s + 1, (k + 1) * m + s + 1, (k + 1) * m + s
                T += [(a, b, c), (a, c, d)]
        self.add(V, N, UV, T, slot, col)
        if caps:
            for k, sg in ((0, -1), (len(pts) - 1, 1)):
                cen = pts[k]
                v = np.vstack([cen, rings[k][:-1]])
                tri = [(0, 1 + s, 1 + (s + 1) % sides) if sg > 0 else (0, 1 + (s + 1) % sides, 1 + s) for s in range(sides)]
                self.add(v, t[k] * sg, v[:, [0, 2]], tri, slot, col)

    def box(self, c, ax, ay, az, size, slot, col=(0, 0, 0, 0), skip=(), bevel=0.0):
        """A box with centre c, unit axes ax, ay, az and full sizes. skip: names of faces left out (+x -x +y -y +z -z). bevel cuts the edges."""
        c, ax, ay, az = (np.asarray(x, float) for x in (c, ax, ay, az))
        h = np.asarray(size, float) / 2
        A = [ax, ay, az]
        if np.dot(np.cross(ax, ay), az) < 0:
            raise ValueError("left-handed axes")
        b = min(bevel, h.min() * 0.9)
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
                self.quad(*q, slot, col)
        if b > 0:                                                     # twelve cut edges (corners left open by less than a pixel)
            for i in range(3):
                j, k = (i + 1) % 3, (i + 2) % 3
                for sj in (1, -1):
                    for sk in (1, -1):
                        p0 = c + A[j] * h[j] * sj + A[k] * (h[k] - b) * sk
                        p1 = c + A[j] * (h[j] - b) * sj + A[k] * h[k] * sk
                        e = A[i] * (h[i] - b)
                        q = [p0 - e, p0 + e, p1 + e, p1 - e]
                        n = A[j] * sj + A[k] * sk
                        if np.dot(np.cross(q[1] - q[0], q[3] - q[0]), n) < 0:
                            q = q[::-1]
                        cc = (1.0, *col[1:])
                        self.quad(*q, slot, cc)

    def lathe(self, base, axis, prof, slot, sides=16, col=(0, 0, 0, 0), up=(1, 0, 0), smooth=40.0):
        """Turned shape: prof is a list of (radius, distance along the axis)."""
        base, axis = np.asarray(base, float), np.asarray(axis, float)
        axis = axis / np.linalg.norm(axis)
        u = np.asarray(up, float)
        if abs(u @ axis) > 0.9:
            u = np.array([0, 0, 1.0])
        u = u - axis * (u @ axis)
        u /= np.linalg.norm(u)
        w = np.cross(axis, u)
        ang = np.linspace(0, 2 * np.pi, sides + 1)
        ring = np.cos(ang)[:, None] * u + np.sin(ang)[:, None] * w
        prof = np.asarray(prof, float)
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(prof, axis=0), axis=1))])
        # normals: split where the profile turns by more than the smoothing angle
        seg = np.diff(prof, axis=0)
        sn = np.column_stack([seg[:, 1], -seg[:, 0]])
        sn /= np.maximum(np.linalg.norm(sn, axis=1, keepdims=True), 1e-9)
        for k in range(len(seg)):
            n0, n1 = sn[k], sn[k]
            if k > 0 and np.degrees(np.arccos(np.clip(sn[k] @ sn[k - 1], -1, 1))) < smooth:
                n0 = sn[k] + sn[k - 1]
            if k + 1 < len(seg) and np.degrees(np.arccos(np.clip(sn[k] @ sn[k + 1], -1, 1))) < smooth:
                n1 = sn[k] + sn[k + 1]
            V = np.vstack([base + axis * prof[k + i][1] + ring * prof[k + i][0] for i in (0, 1)])
            N = np.vstack([ring * n[0] + axis * n[1] for n in (n0, n1)])
            N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
            r = max(prof[k][0], prof[k + 1][0])
            UV = np.vstack([np.column_stack([ang * r, np.full(sides + 1, L[k + i])]) for i in (0, 1)])
            m = sides + 1
            T = []
            for s in range(sides):
                a, b, c2, d = s, s + 1, m + s + 1, m + s
                if prof[k][0] > 1e-9:
                    T.append((a, b, c2))
                if prof[k + 1][0] > 1e-9:
                    T.append((a, c2, d))
            self.add(V, N, UV, T, slot, col)

    def sweep(self, path, profile, slot, up=(0, 1, 0), col=(0, 0, 0, 0), closed=False):
        """A flat-sided profile (list of (side, up) points, anticlockwise seen along the path) carried along a polyline."""
        path = np.asarray(path, float)
        prof = np.asarray(profile, float)
        up = np.asarray(up, float)
        t = np.gradient(path, axis=0) if len(path) > 2 else np.repeat((path[-1:] - path[:1]), 2, 0)
        t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
        side = np.cross(t, up)
        side /= np.maximum(np.linalg.norm(side, axis=1, keepdims=True), 1e-9)
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
        n = len(prof)
        vv = np.concatenate([[0], np.cumsum(np.linalg.norm(np.roll(prof, -1, 0) - prof, axis=1))])
        for i in range(len(path) - 1):
            for k in range(n if closed else n - 1):
                j = (k + 1) % n
                a = path[i] + side[i] * prof[k][0] + up * prof[k][1]
                b = path[i] + side[i] * prof[j][0] + up * prof[j][1]
                c = path[i + 1] + side[i + 1] * prof[j][0] + up * prof[j][1]
                d = path[i + 1] + side[i + 1] * prof[k][0] + up * prof[k][1]
                self.quad(b, a, d, c, slot, col, uv=[(L[i], vv[k + 1]), (L[i], vv[k]), (L[i + 1], vv[k]), (L[i + 1], vv[k + 1])])

    def arrays(self):
        z = lambda l, k: np.vstack(l) if l else np.zeros((0, k))
        return dict(V=z(self.V, 3), N=z(self.N, 3), UV=z(self.UV, 2), T=np.vstack(self.T) if self.T else np.zeros((0, 3), int), slot=np.concatenate(self.S) if self.S else np.zeros(0, int),
                    COL=z(self.C, 4), slots=np.array(self.slots))

    def save(self, path, **extra):
        a = self.arrays()
        a.update(extra)
        np.savez(path, **a)


def outline(tris):
    """Boundary loop of a flat patch of triangles (n,3,3): ordered points."""
    p = np.asarray(tris, float).reshape(-1, 3)
    u, inv = np.unique(np.round(p * 2000).astype(np.int64), axis=0, return_inverse=True)
    T = inv.reshape(-1, 3)
    pts = np.array([p[np.argmax(inv.reshape(-1) == k)] for k in range(len(u))])
    cnt = {}
    for t in T:
        for k in range(3):
            e = (t[k], t[(k + 1) % 3])
            cnt[e] = cnt.get(e, 0) + 1
    nxt = {a: b for (a, b) in cnt if (b, a) not in cnt}
    k = next(iter(nxt))
    loop = [k]
    while nxt[loop[-1]] != k and len(loop) < 10000:
        loop.append(nxt[loop[-1]])
    return pts[loop]


def clip_convex(poly, a, b, c):
    """Part of a 2D polygon with a x + b y <= c."""
    out = []
    for i in range(len(poly)):
        p, q = poly[i], poly[(i + 1) % len(poly)]
        dp, dq = a * p[0] + b * p[1] - c, a * q[0] + b * q[1] - c
        if dp <= 0:
            out.append(p)
        if (dp < 0 < dq) or (dq < 0 < dp):
            t = dp / (dp - dq)
            out.append((p[0] + t * (q[0] - p[0]), p[1] + t * (q[1] - p[1])))
    return out
