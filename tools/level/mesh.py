"""Triangle mesh helpers: welding, normals by crease angle, T-junction removal."""
import math

import numpy as np

WELD = 1e-4


def weld(v, tol=WELD):
    """Unique positions. Returns (unique vertices, index of each input vertex)."""
    key = np.round(np.asarray(v, float) / tol).astype(np.int64)
    _, idx, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    return np.asarray(v, float)[idx], inv.reshape(-1)


def tri_cross(v, t):
    a = v[t[:, 0]]
    return np.cross(v[t[:, 1]] - a, v[t[:, 2]] - a)


def tri_area(v, t):
    return 0.5 * np.linalg.norm(tri_cross(v, t), axis=1)


def tri_normals(v, t):
    c = tri_cross(v, t)
    n = np.linalg.norm(c, axis=1)
    n[n < 1e-14] = 1.0
    return c / n[:, None]


def corner_normals(v, t, crease=35.0):
    """Per-corner normals (m,3,3): area-weighted over the faces round the vertex within the crease angle."""
    m = len(t)
    cr = tri_cross(v, t)
    ar = np.linalg.norm(cr, axis=1)
    ok = ar > 1e-14
    fn = np.zeros_like(cr)
    fn[ok] = cr[ok] / ar[ok][:, None]
    if crease <= 0.0:
        return np.repeat(fn[:, None, :], 3, axis=1)
    _, inv = weld(v)
    w = inv[t].reshape(-1)                      # welded id per corner
    face = np.repeat(np.arange(m), 3)
    # weight by the angle at the corner too, so thin fans do not dominate
    ang = np.empty(3 * m)
    for k in range(3):
        a = v[t[:, k]]
        e1 = v[t[:, (k + 1) % 3]] - a
        e2 = v[t[:, (k + 2) % 3]] - a
        l = np.linalg.norm(e1, axis=1) * np.linalg.norm(e2, axis=1)
        l[l < 1e-14] = 1.0
        ang[k::3] = np.arccos(np.clip((e1 * e2).sum(1) / l, -1, 1))
    order = np.argsort(w, kind="stable")
    ws = w[order]
    start = np.flatnonzero(np.r_[True, ws[1:] != ws[:-1]])
    count = np.diff(np.r_[start, len(ws)])
    grp_of = np.repeat(np.arange(len(start)), count)
    cnt = count[grp_of]                        # partners of each sorted corner
    total = int(cnt.sum())
    out = np.zeros((3 * m, 3))
    cosc = math.cos(math.radians(crease))
    # in blocks, to keep memory flat
    block = 2_000_000
    csum = np.cumsum(cnt)
    i0 = 0
    while i0 < len(order):
        base = csum[i0 - 1] if i0 else 0
        i1 = int(np.searchsorted(csum, base + block, side="right"))
        i1 = max(i1, i0 + 1)
        c = cnt[i0:i1]
        a_rep = np.repeat(np.arange(i0, i1), c)
        off = np.arange(int(c.sum())) - np.repeat(np.cumsum(c) - c, c)
        b_rep = start[grp_of[a_rep]] + off
        ca, cb = order[a_rep], order[b_rep]
        fa, fb = face[ca], face[cb]
        near = (fn[fa] * fn[fb]).sum(1) >= cosc
        wgt = (ar[fb] * ang[cb])[:, None] * fn[fb]
        wgt[~near] = 0.0
        for k in range(3):
            out[:, k] += np.bincount(ca, weights=wgt[:, k], minlength=3 * m)
        i0 = i1
    l = np.linalg.norm(out, axis=1)
    bad = l < 1e-12
    out[bad] = fn[face[bad]]
    l[bad] = 1.0
    return (out / l[:, None]).reshape(m, 3, 3)


def split_t_junctions(v, t, tol=3e-4, boundary_only=True):
    """Split triangles wherever another vertex lies on one of their open edges.

    Returns (source triangle of each new triangle, vertices, new triangles). The vertices are the
    welded ones, so triangle indices refer to the returned array.
    """
    wv, inv = weld(v)
    tt = inv[t]
    good = (tt[:, 0] != tt[:, 1]) & (tt[:, 1] != tt[:, 2]) & (tt[:, 2] != tt[:, 0])
    src0 = np.flatnonzero(good)
    tt = tt[good]
    e = np.concatenate([tt[:, [0, 1]], tt[:, [1, 2]], tt[:, [2, 0]]])
    es = np.sort(e, axis=1)
    uniq, idx, cnt = np.unique(es, axis=0, return_inverse=True, return_counts=True)
    open_e = np.flatnonzero(cnt == 1) if boundary_only else np.arange(len(uniq))
    cand = np.unique(uniq[open_e].reshape(-1))
    cell = 1.0
    grid = {}
    for i in cand:
        p = wv[i]
        grid.setdefault((math.floor(p[0] / cell), math.floor(p[1] / cell), math.floor(p[2] / cell)), []).append(i)
    cuts = {}
    for k in open_e:
        a, b = uniq[k]
        pa, pb = wv[a], wv[b]
        d = pb - pa
        L = float(np.linalg.norm(d))
        if L < 2e-3:
            continue
        u = d / L
        n = max(1, int(math.ceil(L / (cell * 0.5))))
        cells = set()
        for j in range(n + 1):
            q = pa + d * (j / n)
            for dx in (-tol, tol):
                for dy in (-tol, tol):
                    for dz in (-tol, tol):
                        cells.add((math.floor((q[0] + dx) / cell), math.floor((q[1] + dy) / cell), math.floor((q[2] + dz) / cell)))
        # cells between samples on diagonals
        more = set()
        for c in cells:
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    for dz in (-1, 0, 1):
                        more.add((c[0] + dx, c[1] + dy, c[2] + dz))
        near = [i for c in more if c in grid for i in grid[c]]
        if not near:
            continue
        near = np.array(near)
        r = wv[near] - pa
        s = r @ u
        dist = np.linalg.norm(r - s[:, None] * u, axis=1)
        hit = (s > 1e-3) & (s < L - 1e-3) & (dist < tol)
        if hit.any():
            o = np.argsort(s[hit])
            cuts[(int(a), int(b))] = [int(x) for x in near[hit][o]]
    if not cuts:
        return src0, wv, tt
    new, src = [], []

    def emit(a, b, c, la, lb, lc):
        # la: points on a->b, lb: on b->c, lc: on c->a
        if la:
            k = len(la) // 2
            p = la[k]
            emit(a, p, c, la[:k], [], lc)
            emit(p, b, c, la[k + 1:], lb, [])
        elif lb:
            k = len(lb) // 2
            p = lb[k]
            emit(a, b, p, [], lb[:k], [])
            emit(a, p, c, [], lb[k + 1:], lc)
        elif lc:
            k = len(lc) // 2
            p = lc[k]
            emit(a, b, p, [], [], lc[k + 1:])
            emit(p, b, c, [], [], lc[:k])
        else:
            new.append((a, b, c))

    def on(a, b):
        if (a, b) in cuts:
            return cuts[(a, b)]
        if (b, a) in cuts:
            return cuts[(b, a)][::-1]
        return []

    for i, (a, b, c) in enumerate(tt.tolist()):
        la, lb, lc = on(a, b), on(b, c), on(c, a)
        n0 = len(new)
        emit(a, b, c, la, lb, lc)
        src += [src0[i]] * (len(new) - n0)
    return np.array(src), wv, np.array(new, int)
