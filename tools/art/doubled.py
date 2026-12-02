"""Surfaces that lie exactly in one another and face the same way would flicker, and one of them would be baked black. What is wholly
covered goes; what is partly covered is sunk by two millimetres. Used by geometry.py."""
import numba as nb
import numpy as np

STEP = 0.12
SAME = 0.0015                                   # metres between planes that count as one


def samples(p):
    """Points inside a triangle about STEP apart, never on its border."""
    e = max(np.linalg.norm(p[1] - p[0]), np.linalg.norm(p[2] - p[0]), np.linalg.norm(p[2] - p[1]))
    n = int(np.clip(np.ceil(e / STEP), 3, 60))
    i, j = np.meshgrid(np.arange(n), np.arange(n), indexing="ij")
    m = i + j < n
    a, b = (i[m] + 1 / 3) / n, (j[m] + 1 / 3) / n
    return p[0] + a[:, None] * (p[1] - p[0]) + b[:, None] * (p[2] - p[0])


@nb.njit(cache=True)
def _covered(q, T2, lo, hi):
    n = 0
    for k in range(q.shape[0]):
        x, y = q[k, 0], q[k, 1]
        ok = False
        for t in range(T2.shape[0]):
            if x < lo[t, 0] or x > hi[t, 0] or y < lo[t, 1] or y > hi[t, 1]:
                continue
            ax, ay, bx, by, cx, cy = T2[t, 0, 0], T2[t, 0, 1], T2[t, 1, 0], T2[t, 1, 1], T2[t, 2, 0], T2[t, 2, 1]
            d = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay)
            if abs(d) < 1e-12:
                continue
            u = ((x - ax) * (cy - ay) - (cx - ax) * (y - ay)) / d
            v = ((bx - ax) * (y - ay) - (x - ax) * (by - ay)) / d
            if u >= -1e-5 and v >= -1e-5 and u + v <= 1 + 1e-5:
                ok = True
                break
        n += ok
    return n / q.shape[0]


def find(V, T, ok=None, min_area=2e-4, part=0.04):
    """Two booleans per triangle: wholly covered by others in its own plane; partly covered, and the one of the two to sink."""
    p = V[T]
    n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    A = np.linalg.norm(n, axis=1) / 2
    n = n / np.maximum(2 * A, 1e-12)[:, None]
    use = A > min_area
    if ok is not None:
        use &= ok
    out, low = np.zeros(len(T), bool), np.zeros(len(T), bool)
    idx = np.flatnonzero(use)
    key = np.round(n[idx] * 250).astype(np.int64)
    _, g = np.unique(key, axis=0, return_inverse=True)
    g = g.reshape(-1)
    d = (p[idx].mean(1) * n[idx]).sum(1)
    order = np.lexsort((d, g))
    brk = np.flatnonzero((np.diff(g[order]) != 0) | (np.diff(d[order]) > SAME)) + 1
    for s in np.split(order, brk):
        if len(s) < 2:
            continue
        t = idx[s]
        m = n[t[0]]
        ax = np.cross(m, [0, 1.0, 0]) if abs(m[1]) < 0.9 else np.array([1.0, 0, 0])
        ax = ax - m * (ax @ m)
        ax /= np.linalg.norm(ax)
        ay = np.cross(m, ax)
        T2 = np.stack([p[t] @ ax, p[t] @ ay], 2)
        lo, hi = T2.min(1), T2.max(1)
        live = np.ones(len(t), bool)

        def share(k):
            # only where boxes of different triangles overlap by more than a seam
            over = live & (np.minimum(hi, hi[k]) - np.maximum(lo, lo[k]) > 1e-3).all(1)
            over[k] = False
            c = np.flatnonzero(over)
            if not len(c):
                return 0.0
            q = samples(p[t[k]])
            return _covered(np.stack([q @ ax, q @ ay], 1), T2[c], lo[c], hi[c])
        some = []
        for k in np.argsort(A[t], kind="stable"):
            f = share(k)
            if f == 1.0:
                live[k] = False
                out[t[k]] = True
            elif f > part:
                some.append((f, k))
        for f, k in sorted(some, reverse=True):
            if live[k] and share(k) > part:
                live[k] = False
                low[t[k]] = True
    return out, low


def sink(w, tri, by=0.002):
    """Move triangles of w back along their own normal, on vertices of their own."""
    if not len(tri):
        return
    p = w.V[w.T[tri]]
    n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    n /= np.linalg.norm(n, axis=1)[:, None]
    base = len(w.V)
    f = w.T[tri].ravel()
    w.V = np.vstack([w.V, w.V[f] - np.repeat(n, 3, axis=0) * by])
    w.N, w.UV = np.vstack([w.N, w.N[f]]), np.vstack([w.UV, w.UV[f]])
    w.T = w.T.copy()
    w.T[tri] = base + np.arange(len(f)).reshape(-1, 3)
