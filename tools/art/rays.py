"""Rays against triangles (numba bounding-volume tree), for placing things on what is really there."""
import numpy as np
from numba import njit, prange


@njit(cache=True)
def _build(lo, hi, cen, leaf):
    n = len(cen)
    order = np.arange(n)
    cap = 4 * (n // max(leaf, 1) + 2) + 64
    nlo = np.zeros((cap, 3)); nhi = np.zeros((cap, 3))
    a = np.zeros(cap, np.int64); b = np.zeros(cap, np.int64)          # inner: children a, b (b > 0); leaf: first, -count
    stack = np.zeros((256, 3), np.int64)
    stack[0] = (0, 0, n)
    top, used = 1, 1
    while top > 0:
        top -= 1
        node, s, e = stack[top]
        l = lo[order[s]].copy(); h = hi[order[s]].copy()
        cl = cen[order[s]].copy(); ch = cen[order[s]].copy()
        for i in range(s + 1, e):
            q = order[i]
            for k in range(3):
                if lo[q, k] < l[k]: l[k] = lo[q, k]
                if hi[q, k] > h[k]: h[k] = hi[q, k]
                if cen[q, k] < cl[k]: cl[k] = cen[q, k]
                if cen[q, k] > ch[k]: ch[k] = cen[q, k]
        nlo[node] = l; nhi[node] = h
        ax = 0
        if ch[1] - cl[1] > ch[ax] - cl[ax]: ax = 1
        if ch[2] - cl[2] > ch[ax] - cl[ax]: ax = 2
        if e - s <= leaf or ch[ax] - cl[ax] < 1e-9:
            a[node] = s; b[node] = -(e - s)
            continue
        sub = order[s:e].copy()
        o = np.argsort(cen[sub, ax])
        order[s:e] = sub[o]
        m = (s + e) // 2
        a[node] = used; b[node] = used + 1
        stack[top] = (used, s, m); stack[top + 1] = (used + 1, m, e)
        top += 2
        used += 2
    return order, nlo[:used], nhi[:used], a[:used], b[:used]


@njit(cache=True, parallel=True)
def _cast(O, D, tmax, A, E1, E2, order, nlo, nhi, na, nb):
    n = len(O)
    T = np.full(n, np.inf); I = np.full(n, -1, np.int64)
    for r in prange(n):
        ox, oy, oz = O[r]; dx, dy, dz = D[r]
        best = tmax[r]; bi = -1
        stack = np.empty(96, np.int64)
        stack[0] = 0; top = 1
        ix = 1.0 / dx if abs(dx) > 1e-12 else 1e12
        iy = 1.0 / dy if abs(dy) > 1e-12 else 1e12
        iz = 1.0 / dz if abs(dz) > 1e-12 else 1e12
        while top > 0:
            top -= 1
            k = stack[top]
            t1 = (nlo[k, 0] - ox) * ix; t2 = (nhi[k, 0] - ox) * ix
            t0 = min(t1, t2); t9 = max(t1, t2)
            t1 = (nlo[k, 1] - oy) * iy; t2 = (nhi[k, 1] - oy) * iy
            t0 = max(t0, min(t1, t2)); t9 = min(t9, max(t1, t2))
            t1 = (nlo[k, 2] - oz) * iz; t2 = (nhi[k, 2] - oz) * iz
            t0 = max(t0, min(t1, t2)); t9 = min(t9, max(t1, t2))
            if t9 < max(t0, 0.0) or t0 > best:
                continue
            if nb[k] > 0:
                stack[top] = na[k]; stack[top + 1] = nb[k]; top += 2
                continue
            for i in range(na[k], na[k] - nb[k]):
                q = order[i]
                e1x, e1y, e1z = E1[q, 0], E1[q, 1], E1[q, 2]
                e2x, e2y, e2z = E2[q, 0], E2[q, 1], E2[q, 2]
                hx = dy * e2z - dz * e2y; hy = dz * e2x - dx * e2z; hz = dx * e2y - dy * e2x
                det = e1x * hx + e1y * hy + e1z * hz
                if abs(det) < 1e-14:
                    continue
                f = 1.0 / det
                sx, sy, sz = ox - A[q, 0], oy - A[q, 1], oz - A[q, 2]
                u = f * (sx * hx + sy * hy + sz * hz)
                if u < -1e-7 or u > 1 + 1e-7:
                    continue
                qx = sy * e1z - sz * e1y; qy = sz * e1x - sx * e1z; qz = sx * e1y - sy * e1x
                v = f * (dx * qx + dy * qy + dz * qz)
                if v < -1e-7 or u + v > 1 + 1e-7:
                    continue
                t = f * (e2x * qx + e2y * qy + e2z * qz)
                if t > 1e-7 and t < best:
                    best = t; bi = q
        if bi >= 0:
            T[r] = best; I[r] = bi
    return T, I


@njit(cache=True)
def _one(ox, oy, oz, dx, dy, dz, best, A, E1, E2, order, nlo, nhi, na, nb, stack):
    """One ray: the distance and number of the first triangle it meets nearer than best (-1: none), and where in it (u, v)."""
    bi = -1; bu = 0.0; bv = 0.0
    stack[0] = 0; top = 1
    ix = 1.0 / dx if abs(dx) > 1e-12 else 1e12
    iy = 1.0 / dy if abs(dy) > 1e-12 else 1e12
    iz = 1.0 / dz if abs(dz) > 1e-12 else 1e12
    while top > 0:
        top -= 1
        k = stack[top]
        t1 = (nlo[k, 0] - ox) * ix; t2 = (nhi[k, 0] - ox) * ix
        t0 = min(t1, t2); t9 = max(t1, t2)
        t1 = (nlo[k, 1] - oy) * iy; t2 = (nhi[k, 1] - oy) * iy
        t0 = max(t0, min(t1, t2)); t9 = min(t9, max(t1, t2))
        t1 = (nlo[k, 2] - oz) * iz; t2 = (nhi[k, 2] - oz) * iz
        t0 = max(t0, min(t1, t2)); t9 = min(t9, max(t1, t2))
        if t9 < max(t0, 0.0) or t0 > best:
            continue
        if nb[k] > 0:
            stack[top] = na[k]; stack[top + 1] = nb[k]; top += 2
            continue
        for i in range(na[k], na[k] - nb[k]):
            q = order[i]
            e1x, e1y, e1z = E1[q, 0], E1[q, 1], E1[q, 2]
            e2x, e2y, e2z = E2[q, 0], E2[q, 1], E2[q, 2]
            hx = dy * e2z - dz * e2y; hy = dz * e2x - dx * e2z; hz = dx * e2y - dy * e2x
            det = e1x * hx + e1y * hy + e1z * hz
            if abs(det) < 1e-14:
                continue
            f = 1.0 / det
            sx, sy, sz = ox - A[q, 0], oy - A[q, 1], oz - A[q, 2]
            u = f * (sx * hx + sy * hy + sz * hz)
            if u < -1e-7 or u > 1 + 1e-7:
                continue
            qx = sy * e1z - sz * e1y; qy = sz * e1x - sx * e1z; qz = sx * e1y - sy * e1x
            v = f * (dx * qx + dy * qy + dz * qz)
            if v < -1e-7 or u + v > 1 + 1e-7:
                continue
            t = f * (e2x * qx + e2y * qy + e2z * qz)
            if t > 1e-7 and t < best:
                best = t; bi = q; bu = u; bv = v
    return best, bi, bu, bv


@njit(cache=True)
def _few(O, D, tmax, A, E1, E2, order, nlo, nhi, na, nb):
    """As _cast, on one thread: for a few rays, waking the others takes longer than the rays."""
    n = len(O)
    T = np.full(n, np.inf); I = np.full(n, -1, np.int64)
    stack = np.empty(96, np.int64)
    for r in range(n):
        t, i, u, v = _one(O[r, 0], O[r, 1], O[r, 2], D[r, 0], D[r, 1], D[r, 2], tmax[r], A, E1, E2, order, nlo, nhi, na, nb, stack)
        if i >= 0:
            T[r] = t; I[r] = i
    return T, I


@njit(cache=True, parallel=True)
def _sun_through(O, D, far, facing, casts, NA, NB, NC, need, turn, A, E1, E2, order, nlo, nhi, na, nb):
    """Parallel rays D from O with the sun at their back, followed through everything they meet. Whenever one comes to a face that is lit by
    its normals (NA, NB, NC at the corners, along the ray), the face towards the sun that it went through last is needed as a caster; if
    there was none but another face was in the way, that one is, turned round."""
    for r in prange(len(O)):
        stack = np.empty(96, np.int64)
        ox, oy, oz = O[r]
        last = -1; other = -1
        gone = 0.0
        for _ in range(64):
            t, i, u, v = _one(ox, oy, oz, D[0], D[1], D[2], far - gone, A, E1, E2, order, nlo, nhi, na, nb, stack)
            if i < 0:
                break
            lit = NA[i] * (1.0 - u - v) + NB[i] * u + NC[i] * v > 0.0
            if lit:
                if last >= 0:
                    need[last] = True
                elif other >= 0:
                    need[other] = True
                    turn[other] = True
            if casts[i]:
                if facing[i]:
                    last = i
                elif other < 0:
                    other = i
            step = t + 5e-4
            ox += D[0] * step; oy += D[1] * step; oz += D[2] * step
            gone += step


class Rays:
    def __init__(self, V, T):
        self.tri = np.asarray(V, float)[np.asarray(T)]
        p = self.tri
        self.A, self.E1, self.E2 = p[:, 0].copy(), p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]
        n = np.cross(self.E1, self.E2)
        self.N = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        self.tree = _build(p.min(1), p.max(1), p.mean(1), 6)

    def cast(self, O, D, tmax=1e9):
        O = np.atleast_2d(np.asarray(O, float)); D = np.atleast_2d(np.asarray(D, float))
        D = np.broadcast_to(D, O.shape).copy()
        tm = np.broadcast_to(np.asarray(tmax, float), (len(O),)).copy()
        return (_few if len(O) < 48 else _cast)(O.copy(), D, tm, self.A, self.E1, self.E2, *self.tree)

    def down(self, x, z, y=60.0, tmax=100.0):
        O = np.column_stack([np.broadcast_to(x, np.broadcast(x, z).shape).ravel(), np.full(np.broadcast(x, z).size, y, float), np.broadcast_to(z, np.broadcast(x, z).shape).ravel()])
        t, i = self.cast(O, (0, -1, 0), tmax)
        return y - t, i


def test():
    V = np.array([[0, 0, 0], [4, 0, 0], [4, 0, 4], [0, 0, 4], [0, 1, 0], [4, 1, 0], [4, 1, 4], [0, 1, 4]], float)
    T = np.array([[0, 2, 1], [0, 3, 2], [4, 5, 6], [4, 6, 7]])
    R = Rays(V, T)
    t, i = R.cast([[1, 5, 1], [1, 0.5, 1], [9, 5, 9], [1, 0.5, 1]], [[0, -1, 0], [0, -1, 0], [0, -1, 0], [0, 1, 0]])
    assert np.allclose(t[[0, 1, 3]], [4, 0.5, 0.5]) and np.isinf(t[2]) and i[2] == -1
    rng = np.random.default_rng(0)
    A = rng.uniform(-5, 5, (4000, 3)); tri = A[:, None] + rng.normal(0, 0.3, (4000, 3, 3))
    R = Rays(tri.reshape(-1, 3), np.arange(12000).reshape(-1, 3))
    O = rng.uniform(-6, 6, (200, 3)); D = rng.normal(0, 1, (200, 3)); D /= np.linalg.norm(D, axis=1, keepdims=True)
    t, i = R.cast(O, D)
    for k in range(200):                                             # against every triangle
        h = np.cross(D[k], R.E2); det = (R.E1 * h).sum(1); f = 1 / det
        s = O[k] - R.A; u = f * (s * h).sum(1); q = np.cross(s, R.E1); v = f * (q * D[k]).sum(1); tt = f * (R.E2 * q).sum(1)
        ok = (u >= 0) & (v >= 0) & (u + v <= 1) & (tt > 1e-7)
        want = tt[ok].min() if ok.any() else np.inf
        assert np.isclose(want, t[k]) or (np.isinf(want) and np.isinf(t[k]))
    print("rays ok")


if __name__ == "__main__":
    test()
