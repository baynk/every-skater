"""A small garment maker: flat patterns, sewing and an XPBD cloth solver (numba).

Panels are drawn in metres in 2D, triangulated, placed around the body, sewn, welded and
draped. The pattern coordinates double as UVs, so grain, hems and stitching line up and
the same coordinates map a fine simulated mesh onto a coarse game mesh.
"""
import numpy as np
import numba as nb
from scipy.spatial import Delaunay, cKDTree


# ---------------------------------------------------------------- patterns
def resample(poly, n):
    poly = np.asarray(poly, float)
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(poly, axis=0), axis=1))]
    t = np.linspace(0, d[-1], n + 1)
    return np.c_[np.interp(t, d, poly[:, 0]), np.interp(t, d, poly[:, 1])]


def length(poly):
    return float(np.linalg.norm(np.diff(np.asarray(poly, float), axis=0), axis=1).sum())


def bezier(p0, p1, p2, p3=None, n=24):
    t = np.linspace(0, 1, n)[:, None]
    p0, p1, p2 = np.array(p0, float), np.array(p1, float), np.array(p2, float)
    if p3 is None:
        return (1 - t) ** 2 * p0 + 2 * t * (1 - t) * p1 + t * t * p2
    p3 = np.array(p3, float)
    return (1 - t) ** 3 * p0 + 3 * t * (1 - t) ** 2 * p1 + 3 * t * t * (1 - t) * p2 + t ** 3 * p3


def inside(poly, pts):
    x, y = pts[:, 0], pts[:, 1]
    r = np.zeros(len(pts), bool)
    px, py = poly[:, 0], poly[:, 1]
    j = len(poly) - 1
    for i in range(len(poly)):
        c = (py[i] > y) != (py[j] > y)
        with np.errstate(divide="ignore", invalid="ignore"):
            c &= x < (px[j] - px[i]) * (y - py[i]) / (py[j] - py[i]) + px[i]
        r ^= c; j = i
    return r


class Panel:
    """edges: list of (name, polyline) going round the outline; the end of one is the start of the next."""

    def __init__(self, name, edges):
        self.name = name; self.edges = [(n, np.asarray(p, float)) for n, p in edges]

    def mesh(self, h, counts):
        b, self.edge_idx = [], {}
        k = 0
        for n, p in self.edges:
            c = counts.get((self.name, n), max(1, int(round(length(p) / h))))
            q = resample(p, c)
            self.edge_idx[n] = list(range(k, k + c + 1))
            b.append(q[:-1]); k += c
        b = np.concatenate(b); N = len(b)
        for n in self.edge_idx:
            self.edge_idx[n] = np.array([i % N for i in self.edge_idx[n]])
        mn, mx = b.min(0), b.max(0)
        xs = np.arange(mn[0] - h, mx[0] + h, h); ys = np.arange(mn[1] - h, mx[1] + h, h * np.sqrt(3) / 2)
        gx, gy = np.meshgrid(xs, ys); gx = gx + (np.arange(len(ys)) % 2)[:, None] * h / 2
        g = np.c_[gx.ravel(), gy.ravel()]
        g = g[inside(b, g)]
        dense = resample(np.r_[b, b[:1]], 8 * N)
        g = g[cKDTree(dense).query(g)[0] > .62 * h]
        p = np.r_[b, g]
        t = Delaunay(p).simplices
        t = t[inside(b, p[t].mean(1))]
        a2 = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
        t[a2 < 0] = t[a2 < 0][:, ::-1]
        t = t[np.abs(a2) > 1e-9]
        es = {tuple(sorted(e)) for q in t for e in ((q[0], q[1]), (q[1], q[2]), (q[2], q[0]))}
        miss = [(i, (i + 1) % N) for i in range(N) if tuple(sorted((i, (i + 1) % N))) not in es]
        if miss:
            print("  note:", self.name, len(miss), "outline edges missing from triangulation")
        return p, t


class Garment:
    def __init__(self, panels, seams):
        self.panels = {p.name: p for p in panels}; self.order = [p.name for p in panels]; self.seams = seams

    def build(self, h):
        edge = {(p.name, n): q for p in self.panels.values() for n, q in p.edges}
        counts = {}
        for (pa, ea), (pb, eb), rev in self.seams:
            n = max(2, int(round((length(edge[pa, ea]) + length(edge[pb, eb])) / 2 / h)))
            counts[pa, ea] = counts[pb, eb] = n
        uv, tri, pid, off = [], [], [], {}
        k = 0
        for i, n in enumerate(self.order):
            p, t = self.panels[n].mesh(h, counts)
            off[n] = k; uv.append(p); tri.append(t + k); pid += [i] * len(p); k += len(p)
        self.uv = np.concatenate(uv); self.tri = np.concatenate(tri); self.pid = np.array(pid); self.off = off; self.h = h
        sew = []
        self.seam_runs = []
        for (pa, ea), (pb, eb), rev in self.seams:
            a = self.panels[pa].edge_idx[ea] + off[pa]; b = self.panels[pb].edge_idx[eb] + off[pb]
            if rev:
                b = b[::-1]
            assert len(a) == len(b), (pa, ea, pb, eb)
            sew.append(np.c_[a, b]); self.seam_runs.append((a, b))
        self.sew = np.concatenate(sew) if sew else np.zeros((0, 2), int)
        # weld map (union-find)
        par = np.arange(k)

        def find(i):
            while par[i] != i:
                par[i] = par[par[i]]; i = par[i]
            return i
        for a, b in self.sew:
            ra, rb = find(a), find(b)
            if ra != rb:
                par[max(ra, rb)] = min(ra, rb)
        root = np.array([find(i) for i in range(k)])
        u, self.weld = np.unique(root, return_inverse=True)
        self.nw = len(u)
        return self

    def edge_verts(self, panel, e):
        return self.panels[panel].edge_idx[e] + self.off[panel]

    def edge_dist(self, which):
        """Distance in the pattern from each vertex to the named edges of its own panel (inf elsewhere)."""
        d = np.full(len(self.uv), 9.0)
        for pn, en in which:
            poly = [q for n, q in self.panels[pn].edges if n == en][0]
            dense = resample(poly, max(40, int(length(poly) / .002)))
            m = self.pid == self.order.index(pn)
            d[m] = np.minimum(d[m], cKDTree(dense).query(self.uv[m])[0])
        return d


def topo(tri):
    e = np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]]); o = np.concatenate([tri[:, 2], tri[:, 0], tri[:, 1]])
    s = np.sort(e, 1); key = s[:, 0].astype(np.int64) * (1 << 32) + s[:, 1]
    ordr = np.argsort(key, kind="stable"); key, s, o = key[ordr], s[ordr], o[ordr]
    first = np.r_[True, key[1:] != key[:-1]]
    edges = s[first]
    i = np.where(~first)[0]
    hinges = np.c_[s[i], o[i - 1], o[i]]
    return edges, hinges


def hinge_k(a, b, c, d):
    """Isometric bending weights for flat hinge with edge a-b and opposite points c, d (2D or 3D)."""
    def cot(p, q, r):
        u, v = q - p, r - p
        cr = np.abs(u[:, 0] * v[:, 1] - u[:, 1] * v[:, 0]) if u.shape[1] == 2 else np.linalg.norm(np.cross(u, v), axis=1)
        return (u * v).sum(1) / np.maximum(cr, 1e-12)
    c01, c02 = cot(a, b, c), cot(a, b, d); c03, c04 = cot(b, a, c), cot(b, a, d)
    K = np.c_[c03 + c04, c01 + c02, -c01 - c03, -c02 - c04]

    def area(p, q, r):
        u, v = q - p, r - p
        return .5 * (np.abs(u[:, 0] * v[:, 1] - u[:, 1] * v[:, 0]) if u.shape[1] == 2 else np.linalg.norm(np.cross(u, v), axis=1))
    return K, area(a, b, c) + area(a, b, d)


# ---------------------------------------------------------------- solver
@nb.njit(cache=True, fastmath=True)
def _step(x, v, w, nsub, dt, g, drag, E, L0, aE, H, K, aH, S, SL, aS, P, PT, aP, near, b0, b1, bn, bpm, thick, mu, pairs, st, sfr, maxcorr, gz, cd):
    n = x.shape[0]; h = dt / nsub; p = np.empty_like(x); ih2 = 1.0 / (h * h)
    keep = max(0.0, 1.0 - drag * h)
    for s in range(nsub):
        t = (s + 1.0) / nsub
        for i in range(n):
            if w[i] > 0:
                v[i, 2] += g * h
            for k in range(3):
                p[i, k] = x[i, k]; x[i, k] += v[i, k] * h
        for e in range(E.shape[0]):
            i = E[e, 0]; j = E[e, 1]
            dx = x[i, 0] - x[j, 0]; dy = x[i, 1] - x[j, 1]; dz = x[i, 2] - x[j, 2]
            l = np.sqrt(dx * dx + dy * dy + dz * dz)
            if l < 1e-9:
                continue
            c = -(l - L0[e]) / ((w[i] + w[j] + aE[e] * ih2) * l)
            wi = w[i] * c; wj = w[j] * c
            x[i, 0] += dx * wi; x[i, 1] += dy * wi; x[i, 2] += dz * wi
            x[j, 0] -= dx * wj; x[j, 1] -= dy * wj; x[j, 2] -= dz * wj
        for e in range(H.shape[0]):
            den = aH[e] * ih2
            lx = 0.0; ly = 0.0; lz = 0.0
            for q in range(4):
                i = H[e, q]; kq = K[e, q]
                lx += kq * x[i, 0]; ly += kq * x[i, 1]; lz += kq * x[i, 2]
                den += w[i] * kq * kq
            for q in range(4):
                i = H[e, q]; c = -w[i] * K[e, q] / den
                x[i, 0] += c * lx; x[i, 1] += c * ly; x[i, 2] += c * lz
        for e in range(S.shape[0]):
            i = S[e, 0]; j = S[e, 1]
            dx = x[i, 0] - x[j, 0]; dy = x[i, 1] - x[j, 1]; dz = x[i, 2] - x[j, 2]
            l = np.sqrt(dx * dx + dy * dy + dz * dz)
            if l <= SL[e] or l < 1e-9:
                continue
            c = -(l - SL[e]) / ((w[i] + w[j] + aS * ih2) * l)
            x[i, 0] += dx * w[i] * c; x[i, 1] += dy * w[i] * c; x[i, 2] += dz * w[i] * c
            x[j, 0] -= dx * w[j] * c; x[j, 1] -= dy * w[j] * c; x[j, 2] -= dz * w[j] * c
        for e in range(P.shape[0]):
            i = P[e]; c = w[i] / (w[i] + aP[e] * ih2)
            for k in range(3):
                x[i, k] += (PT[e, k] - x[i, k]) * c
        for e in range(pairs.shape[0]):
            i = pairs[e, 0]; j = pairs[e, 1]
            dx = x[i, 0] - x[j, 0]; dy = x[i, 1] - x[j, 1]; dz = x[i, 2] - x[j, 2]
            d2 = dx * dx + dy * dy + dz * dz
            if d2 >= st * st or d2 < 1e-12:
                continue
            l = np.sqrt(d2); ws = w[i] + w[j]
            if ws <= 0:
                continue
            c = (st - l) / (l * ws) * .6
            x[i, 0] += dx * w[i] * c; x[i, 1] += dy * w[i] * c; x[i, 2] += dz * w[i] * c
            x[j, 0] -= dx * w[j] * c; x[j, 1] -= dy * w[j] * c; x[j, 2] -= dz * w[j] * c
            for k in range(3):
                rv = ((x[i, k] - p[i, k]) - (x[j, k] - p[j, k])) * sfr / ws
                x[i, k] -= rv * w[i]; x[j, k] += rv * w[j]
        for i in range(n):
            b = near[i]
            if b < 0 or w[i] == 0:
                continue
            nx = bn[b, 0]; ny = bn[b, 1]; nz = bn[b, 2]
            cx = b0[b, 0] + (b1[b, 0] - b0[b, 0]) * t; cy = b0[b, 1] + (b1[b, 1] - b0[b, 1]) * t; cz = b0[b, 2] + (b1[b, 2] - b0[b, 2]) * t
            d = (x[i, 0] - cx) * nx + (x[i, 1] - cy) * ny + (x[i, 2] - cz) * nz
            pen = thick[i] - d
            if pen <= 0 or pen > bpm[b]:
                continue
            c = min(pen, maxcorr)
            # overlap that was already there is undone without turning it into speed
            ap = -((x[i, 0] - p[i, 0] - (b1[b, 0] - b0[b, 0]) / nsub) * nx + (x[i, 1] - p[i, 1] - (b1[b, 1] - b0[b, 1]) / nsub) * ny + (x[i, 2] - p[i, 2] - (b1[b, 2] - b0[b, 2]) / nsub) * nz)
            ex = c - max(ap, 0.0) - .25 * h
            x[i, 0] += nx * c; x[i, 1] += ny * c; x[i, 2] += nz * c
            if ex > 0:
                p[i, 0] += nx * ex; p[i, 1] += ny * ex; p[i, 2] += nz * ex
            rx = x[i, 0] - p[i, 0] - (b1[b, 0] - b0[b, 0]) / nsub; ry = x[i, 1] - p[i, 1] - (b1[b, 1] - b0[b, 1]) / nsub; rz = x[i, 2] - p[i, 2] - (b1[b, 2] - b0[b, 2]) / nsub
            rn = rx * nx + ry * ny + rz * nz
            rx -= rn * nx; ry -= rn * ny; rz -= rn * nz
            rl = np.sqrt(rx * rx + ry * ry + rz * rz)
            if rl > 1e-12:
                f = min(1.0, mu * c / rl)
                x[i, 0] -= rx * f; x[i, 1] -= ry * f; x[i, 2] -= rz * f
        for i in range(n):
            if x[i, 2] < gz and w[i] > 0:
                x[i, 2] = gz
                c = gz - p[i, 2] - .25 * h
                if c > 0:
                    p[i, 2] += c
                x[i, 0] -= (x[i, 0] - p[i, 0]) * .6; x[i, 1] -= (x[i, 1] - p[i, 1]) * .6
        for i in range(n):
            sp = 0.0
            for k in range(3):
                v[i, k] = (x[i, k] - p[i, k]) / h * keep
                sp += v[i, k] * v[i, k]
            if sp > 36.0:
                c = 6.0 / np.sqrt(sp)
                for k in range(3):
                    v[i, k] *= c
        if cd > 0:
            for e in range(E.shape[0]):
                i = E[e, 0]; j = E[e, 1]
                dx = x[i, 0] - x[j, 0]; dy = x[i, 1] - x[j, 1]; dz = x[i, 2] - x[j, 2]
                l2 = dx * dx + dy * dy + dz * dz; ws = w[i] + w[j]
                if l2 < 1e-14 or ws <= 0:
                    continue
                c = ((v[i, 0] - v[j, 0]) * dx + (v[i, 1] - v[j, 1]) * dy + (v[i, 2] - v[j, 2]) * dz) / l2 * cd / ws
                v[i, 0] -= dx * c * w[i]; v[i, 1] -= dy * c * w[i]; v[i, 2] -= dz * c * w[i]
                v[j, 0] += dx * c * w[j]; v[j, 1] += dy * c * w[j]; v[j, 2] += dz * c * w[j]


@nb.njit(cache=True)
def _pairs(x, r, off, nbr, cap):
    n = x.shape[0]; inv = 1.0 / r
    mn0 = x[:, 0].min() - r; mn1 = x[:, 1].min() - r; mn2 = x[:, 2].min() - r
    T = 2 * n + 1
    cell = np.empty(n, np.int64); count = np.zeros(T + 1, np.int64)
    ix = np.empty((n, 3), np.int64)
    for i in range(n):
        a = int((x[i, 0] - mn0) * inv); b = int((x[i, 1] - mn1) * inv); c = int((x[i, 2] - mn2) * inv)
        ix[i, 0] = a; ix[i, 1] = b; ix[i, 2] = c
        q = ((a * 73856093) ^ (b * 19349663) ^ (c * 83492791)) % T
        cell[i] = q; count[q] += 1
    s = 0
    for q in range(T + 1):
        s += count[q]; count[q] = s
    items = np.empty(n, np.int64)
    for i in range(n):
        count[cell[i]] -= 1; items[count[cell[i]]] = i
    out = np.empty((cap, 2), np.int64); m = 0
    for i in range(n):
        for da in range(-1, 2):
            for db in range(-1, 2):
                for dc in range(-1, 2):
                    a = ix[i, 0] + da; b = ix[i, 1] + db; c = ix[i, 2] + dc
                    q = ((a * 73856093) ^ (b * 19349663) ^ (c * 83492791)) % T
                    for k in range(count[q], count[q + 1]):
                        j = items[k]
                        if j <= i or ix[j, 0] != a or ix[j, 1] != b or ix[j, 2] != c:
                            continue
                        d = (x[i, 0] - x[j, 0]) ** 2 + (x[i, 1] - x[j, 1]) ** 2 + (x[i, 2] - x[j, 2]) ** 2
                        if d > r * r:
                            continue
                        nb_ = False
                        for z in range(off[i], off[i + 1]):
                            if nbr[z] == j:
                                nb_ = True; break
                        if nb_:
                            continue
                        if m < cap:
                            out[m, 0] = i; out[m, 1] = j; m += 1
    return out[:m]


def vertex_normals(v, t):
    fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    n = np.zeros_like(v)
    for k in range(3):
        np.add.at(n, t[:, k], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def rings(tri, n, k=2):
    import scipy.sparse as sp
    e = np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]])
    A = sp.coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)).tocsr(); A = ((A + A.T + sp.eye(n)) > 0).astype(np.int32)
    B = A.copy()
    for _ in range(k - 1):
        B = ((B @ A) > 0).astype(np.int32)
    B = B.tocsr()
    return B.indptr.astype(np.int64), B.indices.astype(np.int64)


class Sim:
    """Cloth state. Build with Sim(garment, x3d, fabric, welded=bool)."""

    def __init__(self, g, x, fabric, welded, stiff=None, shrink=None, seam_bend=True, grow=None):
        """fabric: dict(rho kg/m2, k N/m stretch, b N*m bending, thick m). stiff: per pattern vertex bending multiplier.
        shrink: per pattern vertex multiplier on rest lengths (elastic waist, ribbing)."""
        self.g = g; self.welded = welded; self.fabric = fabric
        m = g.weld if welded else np.arange(len(g.uv))
        self.map = m
        n = m.max() + 1
        if welded:
            X = np.zeros((n, 3)); c = np.zeros(n)
            np.add.at(X, m, x); np.add.at(c, m, 1); x = X / c[:, None]
        self.x = np.array(x, float); self.v = np.zeros_like(self.x)
        edges, hinges = topo(g.tri)
        stiff = np.ones(len(g.uv)) if stiff is None else stiff
        shrink = np.ones(len(g.uv)) if shrink is None else shrink
        uv = g.uv
        L0 = np.linalg.norm(uv[edges[:, 0]] - uv[edges[:, 1]], axis=1) * (shrink[edges].mean(1))
        K, A = hinge_k(uv[hinges[:, 0]], uv[hinges[:, 1]], uv[hinges[:, 2]], uv[hinges[:, 3]])
        Hs = [hinges]; Ks = [K]; As = [A]; St = [stiff[hinges].mean(1)]
        if welded and seam_bend:
            nxt = {}
            for t in g.tri:
                for a, b, c in ((t[0], t[1], t[2]), (t[1], t[2], t[0]), (t[2], t[0], t[1])):
                    nxt[a, b] = c; nxt[b, a] = c
            rows, kk, aa, ss = [], [], [], []
            for ra, rb in g.seam_runs:
                for i in range(len(ra) - 1):
                    c, d = nxt.get((ra[i], ra[i + 1])), nxt.get((rb[i], rb[i + 1]))
                    if c is None or d is None:
                        continue
                    le = np.linalg.norm(uv[ra[i + 1]] - uv[ra[i]])

                    def flat(p0, p1, q, sgn):
                        u = (p1 - p0) / np.linalg.norm(p1 - p0); w_ = q - p0
                        return np.array([w_ @ u, sgn * abs(u[0] * w_[1] - u[1] * w_[0])])
                    f = np.array([[0, 0], [le, 0], flat(uv[ra[i]], uv[ra[i + 1]], uv[c], 1), flat(uv[rb[i]], uv[rb[i + 1]], uv[d], -1)])
                    k1, a1 = hinge_k(f[None, 0], f[None, 1], f[None, 2], f[None, 3])
                    rows.append([ra[i], ra[i + 1], c, d]); kk.append(k1[0]); aa.append(a1[0]); ss.append(fabric.get("seam", 1.5))
            if rows:
                Hs.append(np.array(rows)); Ks.append(np.array(kk)); As.append(np.array(aa)); St.append(np.array(ss))
        H = m[np.concatenate(Hs)]; K = np.concatenate(Ks); A = np.concatenate(As); St = np.concatenate(St)
        ok = np.array([len(set(r)) == 4 for r in H.tolist()])
        H, K, A, St = H[ok], K[ok], A[ok], St[ok]
        E = m[edges]; ok = E[:, 0] != E[:, 1]; E, L0 = E[ok], L0[ok]
        self._ea, self._eb, self._es = uv[edges[ok, 0]], uv[edges[ok, 1]], shrink[edges[ok]].mean(1)
        if grow is not None:                                # spare cloth in one direction, which gravity and the body turn into folds
            f = grow(g, self._ea, self._eb, g.pid[edges[ok, 0]]); self._es = self._es * f; self.L0 = L0 = L0 * f
        # masses
        a = .5 * np.abs(np.cross(uv[g.tri[:, 1]] - uv[g.tri[:, 0]], uv[g.tri[:, 2]] - uv[g.tri[:, 0]]))
        mass = np.zeros(n)
        for k in range(3):
            np.add.at(mass, m[g.tri[:, k]], a / 3 * fabric["rho"])
        self.w = 1 / np.maximum(mass, 1e-9)
        self.E = E.astype(np.int64); self.L0 = L0; self.aE = np.full(len(E), 1 / fabric["k"])
        self.H = H.astype(np.int64); self.K = K; self.aH = A / (3 * fabric["b"] * St)
        self.S = np.zeros((0, 2), np.int64) if welded else g.sew.astype(np.int64)
        self.tri = m[g.tri]
        self.tri = self.tri[(self.tri[:, 0] != self.tri[:, 1]) & (self.tri[:, 1] != self.tri[:, 2]) & (self.tri[:, 0] != self.tri[:, 2])]
        self.off, self.nbr = rings(self.tri, n, 2)
        self.thick = np.full(n, fabric["thick"])
        self.P = np.zeros(0, np.int64); self.PT = np.zeros((0, 3)); self.aP = np.zeros(0)

    def rest(self, f):
        """Rest lengths from pattern coordinates remapped by f (used to let a leg grow down on to the shoe)."""
        self.L0 = np.linalg.norm(f(self._ea) - f(self._eb), axis=1) * self._es

    def panel_x(self):
        return self.x[self.map]

    def frame(self, body0, body1, normals, nsub=20, dt=1 / 60, gravity=-9.81, drag=1.0, sew_rest=None, aS=1e-6, mu=.5, selfcol=True, selfk=.7, maxcorr=.004, reach=.25, sfr=.15, gz=-99.0, cd=.12, depth=None):
        tree = cKDTree(body1)
        d, near = tree.query(self.x, distance_upper_bound=reach)
        near = np.where(np.isfinite(d), near, -1).astype(np.int64)
        if selfcol:
            st = self.g.h * selfk
            pairs = _pairs(self.x, st * 1.45, self.off, self.nbr, 4000000)
        else:
            st = 0.0; pairs = np.zeros((0, 2), np.int64)
        SL = np.zeros(len(self.S)) if sew_rest is None else sew_rest
        bpm = np.full(len(body1), .12) if depth is None else depth
        _step(self.x, self.v, self.w, nsub, dt, gravity, drag, self.E, self.L0, self.aE, self.H, self.K, self.aH, self.S, SL, aS,
              self.P, self.PT, self.aP, near, body0, body1, normals, bpm, self.thick, mu, pairs, st, sfr, maxcorr, gz, cd)
        return len(pairs)

    def strain(self):
        l = np.linalg.norm(self.x[self.E[:, 0]] - self.x[self.E[:, 1]], axis=1) / self.L0 - 1
        return np.percentile(l, [1, 50, 99]).round(4)


def noise2(p, scale, seed):
    """Smooth value noise in about [-1, 1]; p in metres, scale = feature size."""
    r = np.random.default_rng(seed); T = r.uniform(-1, 1, (64, 64))
    q = np.asarray(p) / scale + r.uniform(0, 64, 2)
    i = np.floor(q).astype(int); f = q - i; f = f * f * f * (f * (f * 6 - 15) + 10)
    a, b = i[:, 0] % 64, i[:, 1] % 64; a1, b1 = (a + 1) % 64, (b + 1) % 64
    return (T[a, b] * (1 - f[:, 0]) + T[a1, b] * f[:, 0]) * (1 - f[:, 1]) + (T[a, b1] * (1 - f[:, 0]) + T[a1, b1] * f[:, 0]) * f[:, 1]


def rumple(g, amp, scale, seed, fade=()):
    """Rest-length multipliers that leave the cloth slightly uneven, so it never hangs like sheet rubber."""
    out = np.ones(len(g.uv))
    for i in range(len(g.order)):
        m = g.pid == i
        n = noise2(g.uv[m] * [1.0, 1.35], scale, seed + 17 * i) + .6 * noise2(g.uv[m] * [1.2, 1.0], scale * .55, seed + 17 * i + 5)
        out[m] += amp * (n + .35)
    if len(fade):
        d = g.edge_dist(list(fade)); out = 1 + (out - 1) * np.clip(d / .04, 0, 1)
    return out


def growth(fields):
    """Directional spare length. fields: (panels, fold-line angle in degrees or f(q), amplitude, (size along, size across), seed, mask f(q)).
    Edges that cross the fold lines get longer by up to the amplitude where a stretched noise is positive."""
    def f(g, a, b, pid):
        mid = (a + b) / 2; e = b - a; e = e / np.maximum(np.linalg.norm(e, axis=1, keepdims=True), 1e-9); out = np.ones(len(a))
        for names, ang, amp, (sl, sc), seed, mask in fields:
            for n in names:
                m = pid == g.order.index(n); q = mid[m]
                th = np.radians(ang(q, n) if callable(ang) else np.full(len(q), float(ang)))
                li = np.c_[np.cos(th), np.sin(th)]; pe = np.c_[-np.sin(th), np.cos(th)]
                k = noise2(np.c_[(q * li).sum(1) / sl, (q * pe).sum(1) / sc], 1.0, seed + 31 * g.order.index(n))
                out[m] += amp * mask(q, n) * np.clip(k + .45, 0, 1.3) * (e[m] * pe).sum(1) ** 2
        return out
    return f


def transfer(src, x_panel, dst):
    """Positions for garment dst (finer or coarser build of the same patterns) from src panel vertices."""
    out = np.zeros((len(dst.uv), 3))
    for i, n in enumerate(src.order):
        ms = np.where(src.pid == i)[0]; md = np.where(dst.pid == i)[0]
        t = src.tri[np.isin(src.tri[:, 0], ms)]
        cen = src.uv[t].mean(1)
        tree = cKDTree(cen)
        q = dst.uv[md]
        _, cand = tree.query(q, k=min(16, len(t)))
        best = np.full(len(q), -9.0); bi = np.zeros(len(q), int); bb = np.zeros((len(q), 3))
        for c in range(cand.shape[1]):
            tt = t[cand[:, c]]
            a, b, cc = src.uv[tt[:, 0]], src.uv[tt[:, 1]], src.uv[tt[:, 2]]
            den = (b[:, 1] - cc[:, 1]) * (a[:, 0] - cc[:, 0]) + (cc[:, 0] - b[:, 0]) * (a[:, 1] - cc[:, 1])
            l0 = ((b[:, 1] - cc[:, 1]) * (q[:, 0] - cc[:, 0]) + (cc[:, 0] - b[:, 0]) * (q[:, 1] - cc[:, 1])) / den
            l1 = ((cc[:, 1] - a[:, 1]) * (q[:, 0] - cc[:, 0]) + (a[:, 0] - cc[:, 0]) * (q[:, 1] - cc[:, 1])) / den
            l = np.c_[l0, l1, 1 - l0 - l1]
            m = l.min(1); upd = m > best
            best[upd] = m[upd]; bi[upd] = cand[upd, c]; bb[upd] = l[upd]
        bb = np.clip(bb, -.6, 1.6)
        out[md] = (x_panel[t[bi]] * bb[:, :, None]).sum(1)
    return out
