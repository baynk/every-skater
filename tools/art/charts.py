"""Lightmap charts from the meshes' own metre UVs: find, split where they overlap, classify, pack."""
import numba as nb
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

WELD = 2000.0          # 0.5 mm


def weld(w, uv=True):
    k = np.round(np.hstack([w.V, w.UV]) * WELD) if uv else np.round(w.V * WELD)
    _, inv = np.unique(k.astype(np.int64), axis=0, return_inverse=True)
    return inv.reshape(-1)


def components(T, n):
    r = np.concatenate([T[:, 0], T[:, 1]])
    c = np.concatenate([T[:, 1], T[:, 2]])
    _, lab = connected_components(coo_matrix((np.ones(len(r), np.int8), (r, c)), shape=(n, n)), directed=False)
    return lab[T[:, 0]]


def families(P, ch, ok, deg=25.0):
    """A number per chart (P triangles' corners, ch their charts): charts that run into one another smoothly along an edge, in triangles that are ok, get one number."""
    n = int(ch.max()) + 1
    f = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
    f /= np.maximum(np.linalg.norm(f, axis=1, keepdims=True), 1e-12)
    _, v = np.unique(np.round(P.reshape(-1, 3) * WELD).astype(np.int64), axis=0, return_inverse=True)
    T = v.reshape(-1, 3)
    e = np.sort(np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), 1)
    t = np.tile(np.arange(len(T)), 3)
    key = e[:, 0].astype(np.int64) * (int(T.max()) + 1) + e[:, 1]
    o = np.argsort(key, kind="stable")
    same = np.flatnonzero(key[o][1:] == key[o][:-1])
    a, b = t[o[same]], t[o[same + 1]]
    m = (ch[a] >= 0) & (ch[b] >= 0) & (ch[a] != ch[b]) & ok[a] & ok[b] & ((f[a] * f[b]).sum(1) > np.cos(np.radians(deg)))
    return connected_components(coo_matrix((np.ones(int(m.sum()), np.int8), (ch[a[m]], ch[b[m]])), shape=(n, n)), directed=False)[1]


def find(w, keep=None, res=12.0):
    """Chart number per triangle (-1 where keep is False). Charts never overlap themselves in UV0."""
    keep = np.ones(len(w.T), bool) if keep is None else keep
    T = weld(w)[w.T]
    lab = components(T, int(T.max()) + 1)
    lab = np.where(keep, lab, -1)
    order = np.argsort(lab, kind="stable")
    out = np.full(len(w.T), -1, np.int64)
    k = 0
    i = np.searchsorted(lab[order], 0)
    while i < len(order):
        j = i + np.searchsorted(lab[order[i:]], lab[order[i]], side="right")
        tri = order[i:j]
        parts = _split(w.UV[w.T[tri]], T[tri], res)
        for p in range(int(parts.max()) + 1):
            out[tri[parts == p]] = k + p
        k += int(parts.max()) + 1
        i = j
    return out


def _split(uv, T, res):
    """Part number per triangle so that no part covers a texel centre twice."""
    ext = np.ptp(uv.reshape(-1, 2), axis=0).max()
    r = min(res, 2000.0 / max(ext, 1e-6))
    q = (uv - uv.reshape(-1, 2).min(0)) * r + 1.0
    h, w = int(q[..., 1].max()) + 3, int(q[..., 0].max()) + 3
    from raster import cover
    c = cover(q, h, w)
    if (c > 1).sum() <= max(4, 0.004 * (c > 0).sum()):
        return np.zeros(len(uv), np.int64)
    # neighbours by welded edge
    e = np.sort(np.vstack([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), axis=1)
    f = np.tile(np.arange(len(T)), 3)
    _, inv = np.unique(e, axis=0, return_inverse=True)
    inv = inv.reshape(-1)
    o = np.argsort(inv, kind="stable")
    same = inv[o][1:] == inv[o][:-1]
    a, b = f[o][:-1][same], f[o][1:][same]
    adj = [[] for _ in range(len(T))]
    for x, y in zip(a, b):
        adj[x].append(y)
        adj[y].append(x)
    area = np.abs((q[:, 1, 0] - q[:, 0, 0]) * (q[:, 2, 1] - q[:, 0, 1]) - (q[:, 2, 0] - q[:, 0, 0]) * (q[:, 1, 1] - q[:, 0, 1]))
    part = np.full(len(T), -1, np.int64)
    k = 0
    while (part < 0).any():
        occ = np.zeros((h, w), np.uint8)
        seed = int(np.argmax(np.where(part < 0, area, -1)))
        _put(q[seed], occ)
        part[seed] = k
        stack = [seed]
        while stack:
            t = stack.pop(0)
            for n in adj[t]:
                if part[n] < 0 and not _hit(q[n], occ):
                    _put(q[n], occ)
                    part[n] = k
                    stack.append(n)
        k += 1
    return part


@nb.njit(cache=True)
def _hit(P, occ):
    return _scan(P, occ, False) > 0


@nb.njit(cache=True)
def _put(P, occ):
    _scan(P, occ, True)


@nb.njit(cache=True)
def _scan(P, occ, put):
    x0, y0, x1, y1, x2, y2 = P[0, 0], P[0, 1], P[1, 0], P[1, 1], P[2, 0], P[2, 1]
    d = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
    if abs(d) < 1e-9:
        return 0
    n = 0
    for j in range(max(0, int(min(y0, y1, y2)) - 1), min(occ.shape[0] - 1, int(max(y0, y1, y2)) + 1) + 1):
        for i in range(max(0, int(min(x0, x1, x2)) - 1), min(occ.shape[1] - 1, int(max(x0, x1, x2)) + 1) + 1):
            px, py = i + 0.5, j + 0.5
            a = ((x1 - px) * (y2 - py) - (x2 - px) * (y1 - py)) / d
            b = ((x2 - px) * (y0 - py) - (x0 - px) * (y2 - py)) / d
            c = 1.0 - a - b
            if a > 1e-6 and b > 1e-6 and c > 1e-6:
                if put:
                    occ[j, i] = 1
                elif occ[j, i]:
                    n += 1
    return n


def summary(w, chart):
    """Per chart: area, uv box (min, max), 3D box, mean normal length, uv area."""
    n = int(chart.max()) + 1
    v = w.V[w.T]
    f = np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0]) * 0.5
    A = np.linalg.norm(f, axis=1)
    uv = w.UV[w.T]
    ua = 0.5 * np.abs((uv[:, 1, 0] - uv[:, 0, 0]) * (uv[:, 2, 1] - uv[:, 0, 1]) - (uv[:, 2, 0] - uv[:, 0, 0]) * (uv[:, 1, 1] - uv[:, 0, 1]))
    ok = chart >= 0
    c = chart[ok]
    area = np.bincount(c, A[ok], n)
    uva = np.bincount(c, ua[ok], n)
    mn = np.stack([np.bincount(c, f[ok][:, k], n) for k in range(3)], 1)
    lo, hi = np.full((n, 2), np.inf), np.full((n, 2), -np.inf)
    vlo, vhi = np.full((n, 3), np.inf), np.full((n, 3), -np.inf)
    for k in range(3):
        np.minimum.at(lo, c, uv[ok][:, k]); np.maximum.at(hi, c, uv[ok][:, k])
        np.minimum.at(vlo, c, v[ok][:, k]); np.maximum.at(vhi, c, v[ok][:, k])
    return dict(area=area, uva=uva, lo=lo, hi=hi, vlo=vlo, vhi=vhi, flat=np.linalg.norm(mn, axis=1) / np.maximum(area, 1e-12))


def thin(w, chart, width=0.36):
    """True per chart for tubes, bars and posts: closed round and slender. They are lit by the probe volume."""
    n = int(chart.max()) + 1
    s = summary(w, chart)
    out = np.zeros(n, bool)
    cand = np.flatnonzero(s["flat"] < 0.45)
    order = np.argsort(chart, kind="stable")
    cs = chart[order]
    for k in cand:
        t = order[np.searchsorted(cs, k):np.searchsorted(cs, k, side="right")]
        p = w.V[w.T[t]].reshape(-1, 3)
        # perimeter of the cross-section: area over length of the long axis
        q = p - p.mean(0)
        _, _, vt = np.linalg.svd(q if len(q) < 4000 else q[:: len(q) // 4000 + 1], full_matrices=False)
        e = np.ptp(q @ vt.T, axis=0)
        L = max(e[0], 1e-6)
        if s["area"][k] / L < 4 * width and np.sort(e)[1] < max(width, 0.0) or (s["area"][k] / L < 2.2 * width and e[0] > 1.0):
            out[k] = True
    return out


@nb.njit(cache=True)
def _fits(pre, spans, rows, y, x):
    for r in range(rows.shape[0] - 1):
        for s in range(rows[r], rows[r + 1]):
            if pre[y + r, x + spans[s, 1]] - pre[y + r, x + spans[s, 0]] > 0:
                return False
    return True


@nb.njit(cache=True)
def _search(pre, spans, rows, h, w, page, step, y0):
    for y in range(y0, page - h + 1, step):
        x = 0
        while x <= page - w:
            if _fits(pre, spans, rows, y, x):
                return y, x
            x += step
    return -1, -1


def _spans(m):
    sp, rows = [], [0]
    for r in m:
        d = np.diff(np.concatenate([[0], r.astype(np.int8), [0]]))
        a, b = np.flatnonzero(d == 1), np.flatnonzero(d == -1)
        sp += list(zip(a, b))
        rows.append(len(sp))
    return np.array(sp, np.int64).reshape(-1, 2), np.array(rows, np.int64)


def _dilate(m, k):
    out = np.pad(m, k)
    for _ in range(k):
        n = out.copy()
        n[1:] |= out[:-1]; n[:-1] |= out[1:]
        n[:, 1:] |= out[:, :-1]; n[:, :-1] |= out[:, 1:]
        out = n
    return out


def pack(masks, page, pad, max_pages=64, group=None):
    """Place boolean masks on square pages, at least `pad` texels apart. Returns [(page, y, x)]."""
    n = len(masks)
    area = np.array([m.shape[0] * m.shape[1] for m in masks])
    side = np.array([max(m.shape) for m in masks])
    order = sorted(range(n), key=lambda i: ((group[i] if group is not None else 0), -side[i], -area[i]))
    pages, hints = [], []
    pos = [None] * n
    for i in order:
        m = masks[i]
        h, w = m.shape
        if h > page or w > page:
            raise ValueError("chart %d is %dx%d on pages of %d" % (i, h, w, page))
        sp, rows = _spans(m)
        step = 4 if max(h, w) > 256 else 2 if max(h, w) > 40 else 1
        key = (h // 8, w // 8)
        done = False
        for p in range(len(pages) + 1):
            if p == len(pages):
                if p >= max_pages:
                    raise ValueError("too many pages")
                pages.append((np.zeros((page, page), np.uint8), np.zeros((page, page + 1), np.int32)))
                hints.append({})
            occ, pre = pages[p]
            y0 = hints[p].get(key, 0)
            if y0 is None:
                continue
            y, x = _search(pre, sp, rows, h, w, page, step, y0)
            if y < 0:
                hints[p][key] = None
                continue
            hints[p][key] = max(0, y - 8)
            d = _dilate(m, pad)
            ya, xa = max(0, y - pad), max(0, x - pad)
            yb, xb = min(page, y + h + pad), min(page, x + w + pad)
            occ[ya:yb, xa:xb] |= d[ya - y + pad:yb - y + pad, xa - x + pad:xb - x + pad].astype(np.uint8)
            pre[ya:yb, 1:] = np.cumsum(occ[ya:yb], axis=1)
            pos[i] = (p, y, x)
            done = True
            break
        assert done
    return pos


def tangents(w):
    """Per vertex (x, y, z, sign) for OpenGL normal maps: +x along u, +y towards smaller v."""
    v, uv = w.V[w.T], w.UV[w.T]
    e1, e2 = v[:, 1] - v[:, 0], v[:, 2] - v[:, 0]
    d1, d2 = uv[:, 1] - uv[:, 0], uv[:, 2] - uv[:, 0]
    det = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]
    ok = np.abs(det) > 1e-10
    r = np.where(ok, 1.0 / np.where(ok, det, 1.0), 0.0)[:, None]
    du = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) * r
    dv = (e2 * d1[:, 0:1] - e1 * d2[:, 0:1]) * r
    A = np.linalg.norm(np.cross(e1, e2), axis=1, keepdims=True)
    ln = lambda a: a / np.maximum(np.linalg.norm(a, axis=1, keepdims=True), 1e-12)
    T = np.zeros_like(w.V)
    B = np.zeros_like(w.V)
    for k in range(3):
        np.add.at(T, w.T[:, k], ln(du) * A * ok[:, None])
        np.add.at(B, w.T[:, k], ln(dv) * A * ok[:, None])
    N = w.N
    T -= N * (T * N).sum(1, keepdims=True)
    bad = np.linalg.norm(T, axis=1) < 1e-9
    ax = np.where(np.abs(N[:, :1]) < 0.9, np.array([[1.0, 0, 0]]), np.array([[0, 0, 1.0]]))
    alt = ax - N * (ax * N).sum(1, keepdims=True)
    T[bad] = alt[bad]
    T = ln(T)
    s = np.sign((np.cross(N, T) * -B).sum(1))
    s[s == 0] = 1.0
    return np.hstack([T, s[:, None]])
