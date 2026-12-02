"""UV0 that cannot carry a picture: pieces of coursed masonry whose metres are folded flat. The round corners of banks are surfaces of
revolution, so they get courses that run round them, cut into bands a few courses high so that bricks keep their length; anything
else gets a plane. Used by geometry.py before charts are found."""
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.sparse.linalg import splu

import charts

COURSED = {"brick_bank": (0.1, 0.083, 3), "brick_paving": (0.1, 0.083, 3), "brick_sett": (0.1, 0.0, 3)}     # course, phase, courses to a band


def stretch(V, T, UV):
    """Largest and smallest world metres per UV metre for every triangle (99 and 0 where UV0 is folded flat)."""
    p, u = V[T], UV[T]
    e1, e2 = p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]
    d1, d2 = u[:, 1] - u[:, 0], u[:, 2] - u[:, 0]
    det = d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0]
    area = np.linalg.norm(np.cross(e1, e2), axis=1) / 2
    flat = np.abs(det) < 1e-4 * np.maximum(area, 1e-9)
    D = np.where(flat, 1.0, det)[:, None]
    Pu = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) / D
    Pv = (e2 * d1[:, 0:1] - e1 * d2[:, 0:1]) / D
    E, F, G = (Pu ** 2).sum(1), (Pu * Pv).sum(1), (Pv ** 2).sum(1)
    q = np.sqrt(np.maximum((E - G) ** 2 + 4 * F ** 2, 0))
    s1, s2 = np.sqrt((E + G + q) / 2), np.sqrt(np.maximum((E + G - q) / 2, 0))
    s1[flat], s2[flat] = 99.0, 0.0
    return s1, s2


def axis(p, n):
    """Plan position of the upright axis a set of faces turns about, and how far (m) their normals miss it."""
    h = n[:, [0, 2]]
    L = np.linalg.norm(h, axis=1)
    ok = L > 0.15
    h = h[ok] / L[ok][:, None]
    q = p[ok][:, [0, 2]]
    A = np.column_stack([h[:, 1], -h[:, 0]])
    b = (A * q).sum(1)
    c, *_ = np.linalg.lstsq(A, b, rcond=None)
    return c, float(np.sqrt(np.mean((A @ c - b) ** 2))), h


def cut(w, tri, f, levels):
    """Split the given triangles of w where the per-vertex value f crosses a level. Returns the new list of triangles and f with the new vertices."""
    V, N, UV = [list(map(np.asarray, w.V)), list(map(np.asarray, w.N)), list(map(np.asarray, w.UV))]
    f = list(f)
    todo = [tuple(w.T[t]) + (t,) for t in tri]
    done = []
    memo = {}

    def mid(a, b, L):
        k = (min(a, b), max(a, b), L)
        if k not in memo:
            t = (L - f[a]) / (f[b] - f[a])
            n = N[a] * (1 - t) + N[b] * t
            V.append(V[a] * (1 - t) + V[b] * t)
            N.append(n / max(np.linalg.norm(n), 1e-12))
            UV.append(UV[a] * (1 - t) + UV[b] * t)
            f.append(L)
            memo[k] = len(V) - 1
        return memo[k]
    for L in levels:
        nxt = []
        for a, b, c, t in todo:
            q = [a, b, c]
            lo = [x for x in q if f[x] < L - 1e-6]
            hi = [x for x in q if f[x] > L + 1e-6]
            if not lo or not hi:
                nxt.append((a, b, c, t))
                continue
            # walk round the triangle, cutting the sides that cross
            for side in (-1, 1):
                poly = []
                for i in range(3):
                    x, y = q[i], q[(i + 1) % 3]
                    sx, sy = (f[x] - L) * side, (f[y] - L) * side
                    if sx > -1e-6:
                        poly.append(x)
                    if (sx > 1e-6 and sy < -1e-6) or (sx < -1e-6 and sy > 1e-6):
                        poly.append(mid(x, y, L))
                for i in range(1, len(poly) - 1):
                    nxt.append((poly[0], poly[i], poly[i + 1], t))
        todo = nxt
    done = np.array(todo, np.int64)
    w.V, w.N, w.UV = np.array(V), np.array(N), np.array(UV)
    keep = np.ones(len(w.T), bool)
    keep[tri] = False
    src = np.concatenate([np.flatnonzero(keep), done[:, 3]])
    w.T = np.vstack([w.T[keep], done[:, :3]])
    for a in ("slot", "zone", "mesh", "band"):
        setattr(w, a, getattr(w, a)[src])
    return np.arange(keep.sum(), len(w.T)), np.array(f)


def own_vertices(w, tri):
    """Give the triangles vertices of their own."""
    u, inv = np.unique(w.T[tri], return_inverse=True)
    base = len(w.V)
    w.V, w.N, w.UV = np.vstack([w.V, w.V[u]]), np.vstack([w.N, w.N[u]]), np.vstack([w.UV, w.UV[u]])
    w.T = w.T.copy()
    w.T[tri] = base + inv.reshape(-1, 3)
    return np.arange(base, len(w.V))


def fit(w, min_area=1.5, say=None):
    """Mends w in place. w.band: per triangle 0 or the number of its band; w.bands[n] = (u0, factor): texture u = u0 + (u - u0) * factor."""
    w.band = np.zeros(len(w.T), np.int64)
    w.bands = [(0.0, 1.0)]
    name = np.array(w.slots)
    mended = 0.0
    for sl, (course, phase, per) in COURSED.items():
        if sl not in w.slots:
            continue
        si = w.slots.index(sl)
        s1, s2 = stretch(w.V, w.T, w.UV)
        A = w.tri_area()
        k = np.flatnonzero((w.slot == si) & ((s2 < 0.2) | (s1 > 5.0)) & (A > 1e-8))
        if not len(k):
            continue
        Tw = charts.weld(w, uv=False)[w.T]
        lab = charts.components(Tw[k], int(Tw.max()) + 1)
        groups = [k[lab == l] for l in np.unique(lab)]
        # ids change when triangles are cut: remember each piece by its centre
        cen = [w.V[w.T[g]].mean(1) for g in groups if A[g].sum() > min_area]
        for c in cen:
            key = {tuple(np.round(x, 5)) for x in c}
            m = np.array([tuple(x) in key for x in np.round(w.V[w.T].mean(1), 5)]) & (w.slot == si)
            t = np.flatnonzero(m)
            mended += w.tri_area()[t].sum()
            _one(w, t, course, phase, per)
    if say:
        say("%.1f m2 of folded courses laid again in %d bands" % (mended, len(w.bands) - 1))
    return mended


def texture_u(w, band, u):
    """Where in the picture a place u of UV0 lies, for the band it belongs to: UV0 carries the light's map and stays in one piece, the bricks are laid band by band."""
    band, u = np.asarray(band), np.asarray(u, float)
    b = np.array(w.bands)
    out = b[band, 0] + (u - b[band, 0]) * b[band, 1]
    for n, (k, L) in getattr(w, "maps", {}).items():
        m = band == n
        if m.any():
            q = u[m]
            out[m] = np.interp(q, k, L) + np.minimum(q - k[0], 0) + np.maximum(q - k[-1], 0)
    return out


def measured(w, t):
    """Metres of wall to a metre of the picture along the courses and across them, degrees between the two, area: for the triangles t."""
    q = np.stack([np.stack([texture_u(w, w.band[t], w.UV[w.T[t, i], 0]), w.UV[w.T[t, i], 1]], 1) for i in range(3)], 1)
    from courses import measure
    return measure(w.V[w.T[t]].reshape(-1, 3), np.arange(3 * len(t)).reshape(-1, 3), q.reshape(-1, 2))


def courses(w, say=None, out=0.12, skew=12.0, min_area=0.4):
    """Banks whose picture is not folded, only out of measure, as the level's sweeps leave it. Flat faces of pyramids (drawn out along their hips) get
    level courses. Round corners, where everything under the lip is shorter than the lip, are cut into bands of a few courses, and in every band the
    bricks are laid along it by the metre; straight parts beside them only move along. Returns the square metres mended."""
    mended = 0.0
    w.maps = getattr(w, "maps", {})
    for sl, (course, phase, per) in COURSED.items():
        if sl not in w.slots:
            continue
        si = w.slots.index(sl)
        k = np.flatnonzero((w.slot == si) & (w.band == 0) & (w.tri_area() > 1e-8))
        if not len(k):
            continue
        # faces whose level lines are straight
        lu, lv, ang, A = measured(w, k)
        lab, _, f = bent(w, k, 3.0, level=True)
        for c in np.flatnonzero(np.bincount(lab, A * (np.abs(ang - 90) > skew)) > min_area):
            m = np.flatnonzero(lab == c)
            n = (f[m] * A[m][:, None]).sum(0)
            n /= np.linalg.norm(n)
            tg = np.cross([0, 1.0, 0], n)
            if np.linalg.norm(tg) < 1e-3 or (A[m] * (np.abs(ang[m] - 90) > skew)).sum() < 0.5 * A[m].sum():
                continue
            tg /= np.linalg.norm(tg)
            if np.abs(f[m] @ tg).max() > 0.05:                      # bent the other way too
                continue
            t = k[m]
            u = w.UV[w.T[t]]
            turned = ((u[:, 1, 0] - u[:, 0, 0]) * (u[:, 2, 1] - u[:, 0, 1]) - (u[:, 1, 1] - u[:, 0, 1]) * (u[:, 2, 0] - u[:, 0, 0])).sum() < 0
            good_v = np.average(np.abs(lv[m] - 1), weights=A[m]) < 0.05
            own_vertices(w, t)
            vi = np.unique(w.T[t])
            U = w.V[vi] @ tg
            new = w.UV[vi].copy()
            new[:, 0] = U
            if not good_v:
                new[:, 1] = -(w.V[vi] @ np.cross(n, tg))
            w.UV[vi] = new
            u = w.UV[w.T[t]]
            now = ((u[:, 1, 0] - u[:, 0, 0]) * (u[:, 2, 1] - u[:, 0, 1]) - (u[:, 1, 1] - u[:, 0, 1]) * (u[:, 2, 0] - u[:, 0, 0])).sum() < 0
            if now != turned:
                w.UV[vi, 0] *= -1
            mended += A[m].sum()
        # bends
        lu, lv, ang, A = measured(w, k)
        uvT = charts.weld(w)[w.T[k]]
        piece = charts.components(uvT, int(uvT.max()) + 1)
        bad = np.bincount(piece, A * ((lu > 1e-3) & (np.abs(np.log(np.maximum(lu, 1e-3))) > np.log(1 + out))))
        # triangles get other numbers as they are cut: every piece is remembered by the middles of its triangles
        cen = [w.V[w.T[k[piece == c]]].mean(1) for c in np.flatnonzero(bad > min_area)]
        for c in cen:
            key = {tuple(q) for q in np.round(c, 5)}
            t = np.array([i for i in np.flatnonzero((w.slot == si) & (w.band == 0)) if tuple(np.round(w.V[w.T[i]].mean(0), 5)) in key])
            mended += _laid(w, t, course, phase, per, out)
    if callable(say) and mended:
        say("%.1f m2 of courses laid by the metre" % mended)
    return mended


def _laid(w, t, course, phase, per, out):
    """One piece of UV0 cut into bands of `per` courses, each with its own measure along it. Returns the square metres of the bands that needed one."""
    own_vertices(w, t)
    h = course * per
    f = np.zeros(len(w.V))
    vi = np.unique(w.T[t])
    f[vi] = w.UV[vi, 1]
    lo, hi = f[vi].min(), f[vi].max()
    levels = np.arange(np.ceil((lo - phase) / h) * h + phase, hi, h)
    levels = levels[(levels > lo + 0.02) & (levels < hi - 0.02)]
    new, f = cut(w, t, f, levels)
    b = np.searchsorted(levels, f[w.T[new]].mean(1))
    done = 0.0
    A = w.tri_area()
    for n in np.unique(b):
        q = new[b == n]
        a0 = levels[n - 1] if n > 0 else lo
        a1 = levels[n] if n < len(levels) else hi
        mid = 0.5 * (a0 + a1)
        # the line half way up the band: how far one gets along it
        seg = []
        for tri in w.T[q]:
            z = f[tri] - mid
            p = []
            for i in range(3):
                j = (i + 1) % 3
                if (z[i] < 0) != (z[j] < 0):
                    s = z[i] / (z[i] - z[j])
                    p.append((w.UV[tri[i], 0] * (1 - s) + w.UV[tri[j], 0] * s, w.V[tri[i]] * (1 - s) + w.V[tri[j]] * s))
            if len(p) == 2 and abs(p[0][0] - p[1][0]) > 1e-6:
                seg.append((min(p[0][0], p[1][0]), max(p[0][0], p[1][0]), float(np.linalg.norm(p[0][1] - p[1][1]))))
        if not seg:
            continue
        seg = np.array(seg)
        knots = np.unique(np.round(np.concatenate([seg[:, 0], seg[:, 1]]), 5))
        x = 0.5 * (knots[1:] + knots[:-1])
        slope = np.ones(len(x))
        for u0, u1, L in seg:
            slope[(x > u0) & (x < u1)] = L / (u1 - u0)
        if np.abs(slope - 1).max() < 0.5 * out:
            continue
        # where the longest straight part is, nothing moves
        w_ = np.diff(knots) * (np.abs(slope - 1) < 0.03)
        run = np.flatnonzero(np.diff(np.concatenate([[0], (w_ > 0).astype(int), [0]])))
        runs = [(knots[i], knots[j]) for i, j in zip(run[::2], run[1::2])]
        at = np.mean(max(runs, key=lambda r: r[1] - r[0])) if runs else np.mean(knots[[0, -1]])
        L = np.concatenate([[0], np.cumsum(np.diff(knots) * slope)])
        L += at - np.interp(at, knots, L)
        w.bands.append((0.0, 1.0))
        w.maps[len(w.bands) - 1] = (knots, L)
        w.band[q] = len(w.bands) - 1
        done += A[q].sum()
    return done


def bent(w, k, deg, level=False):
    """Pieces of the triangles k that hang together through edges where the face turns by less than deg (level: where the level line on it does)."""
    P = w.V[w.T[k]]
    f = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
    f /= np.maximum(np.linalg.norm(f, axis=1, keepdims=True), 1e-12)
    g = f
    if level:
        g = np.cross([0, 1.0, 0], f)
        g /= np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-6)
    _, v = np.unique(np.round(P.reshape(-1, 3) * charts.WELD).astype(np.int64), axis=0, return_inverse=True)
    T = v.reshape(-1, 3)
    e = np.sort(np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), 1)
    t = np.tile(np.arange(len(T)), 3)
    key = e[:, 0].astype(np.int64) * (int(T.max()) + 1) + e[:, 1]
    o = np.argsort(key, kind="stable")
    same = np.flatnonzero(key[o][1:] == key[o][:-1])
    a, b = t[o[same]], t[o[same + 1]]
    m = (g[a] * g[b]).sum(1) > np.cos(np.radians(deg))
    return connected_components(coo_matrix((np.ones(int(m.sum()), np.int8), (a[m], b[m])), shape=(len(k), len(k))), directed=False)[1], T, f


def turn(a, b):
    """The rotation (2 x 2, for rows) that brings the points a nearest to b once both have the same middle."""
    u, _, vt = np.linalg.svd((a - a.mean(0)).T @ (b - b.mean(0)))
    return u @ np.diag([1.0, np.sign(np.linalg.det(u @ vt)) or 1.0]) @ vt


def lay(P, T, f, rounds=40, pin=(), at=None, mirror=False):
    """Metres for the vertices P of a bent sheet (triangles T with normals f) that stretch it as little as can be: as rigid as possible, from its plane.
    The vertices `pin` come to lie `at` these places; with `mirror` the picture is laid back to front, as UV0 has it on one side of most sweeps."""
    e1, e2 = P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]
    A = np.linalg.norm(np.cross(e1, e2), axis=1) / 2
    x = e1 / np.maximum(np.linalg.norm(e1, axis=1, keepdims=True), 1e-12)
    y = np.cross(f, x)
    q = np.zeros((len(T), 3, 2))                                   # every triangle flat by itself
    q[:, 1, 0] = (e1 * x).sum(1)
    q[:, 2, 0], q[:, 2, 1] = (e2 * x).sum(1), (e2 * y).sum(1)
    n = (f * A[:, None]).sum(0)
    n /= np.linalg.norm(n)
    up = np.array([0, 1.0, 0]) if abs(n[1]) < 0.95 else np.array([0, 0, 1.0])
    ax = np.cross(up, n)
    ax /= np.linalg.norm(ax)
    U = U0 = np.column_stack([P @ ax, P @ np.cross(n, ax)])
    if mirror:
        q[..., 0] *= -1
        U = U0 = U0 * [-1, 1]
    pin = np.asarray(pin, int)
    if len(pin):
        R = turn(U0[pin], at)
        U = U0 = (U0 - U0[pin].mean(0)) @ R + at.mean(0)
    i, j, wt = [], [], []
    for a in range(3):                                             # cotangent weights, the side opposite corner c
        b, c = (a + 1) % 3, (a + 2) % 3
        u, v = q[:, a] - q[:, c], q[:, b] - q[:, c]
        cr = np.abs(u[:, 0] * v[:, 1] - u[:, 1] * v[:, 0])
        i.append(T[:, a]); j.append(T[:, b]); wt.append(np.clip((u * v).sum(1) / np.maximum(cr, 1e-12) / 2, 0.02, 20.0))
    I, J, W = np.concatenate(i), np.concatenate(j), np.concatenate(wt)
    N = len(P)
    L = coo_matrix((np.concatenate([W, W, -W, -W]), (np.concatenate([I, J, I, J]), np.concatenate([I, J, J, I]))), shape=(N, N)).tocsc()
    hold = pin if len(pin) else np.array([int(T[0, 0])])
    grip = 1e5 * float(np.median(L.diagonal())) if len(pin) else 1.0
    L = L + coo_matrix((np.full(len(hold), grip), (hold, hold)), shape=(N, N)).tocsc()
    solve = splu(L).solve
    k0 = np.asarray(at, float) * grip if len(pin) else U[hold].copy()
    for _ in range(rounds):
        M = np.zeros((len(T), 2, 2))
        for a in range(3):
            b = (a + 1) % 3
            M += wt[a][:, None, None] * np.einsum("ni,nj->nij", U[T[:, b]] - U[T[:, a]], q[:, b] - q[:, a])
        u_, _, vt = np.linalg.svd(M)
        R = u_ @ vt
        flip = np.linalg.det(R) < 0
        u_[flip, :, 1] *= -1
        R = u_ @ vt
        B = np.zeros((N, 2))
        for a in range(3):
            b = (a + 1) % 3
            d = wt[a][:, None] * np.einsum("nij,nj->ni", R, q[:, b] - q[:, a])
            np.add.at(B, T[:, b], d)
            np.add.at(B, T[:, a], -d)
        B[hold] += k0
        U = solve(B)
    if len(pin):
        return U
    u_, _, vt = np.linalg.svd((U - U.mean(0)).T @ (U0 - U0.mean(0)))          # upright again
    return (U - U.mean(0)) @ (u_ @ vt) + U0.mean(0)


LOOSE = ("leaves", "bark", "water", "river_bed", "glass", "lamp_glass")


def unroll(w, say=None, worst=0.3, mild=(0.75, 0.55, 0.4), min_area=0.5):
    """Bent sheets of anything but masonry whose UV0 squeezes the picture to less than `worst`, or draws it out by as much: laid again in their
    own metres, as far as they are out by more than the first of `mild` with which they can be laid from one plane; in whole columns of their
    piece of UV0 if that can be done, so that the seam is a straight line, and going on without a step from one side."""
    not_mine = np.isin(w.slot, [w.slots.index(s) for s in list(COURSED) + list(LOOSE) if s in w.slots])
    A = w.tri_area()
    sound = (A > 1e-8) & ~not_mine
    mended = 0.0
    for m_ in mild:
        s1, s2 = stretch(w.V, w.T, w.UV)
        out = (s2 < m_) | (s1 > 1 / m_)
        k = np.flatnonzero(out & sound)
        if not len(k):
            break
        uvT = charts.weld(w)[w.T]
        piece = charts.components(uvT, int(uvT.max()) + 1)
        lab = bent(w, k, 25.0)[0]
        bad = np.bincount(lab, A[k] * ((s2[k] < worst) | (s1[k] > 1 / worst)))
        for c in np.flatnonzero(bad > min_area):
            t = k[lab == c]
            for pick in (columns, squares):
                q, across = pick(w, t, piece, sound)
                if _relay(w, q, across, piece, uvT, A):
                    mended += A[q].sum()
                    if say == "each":
                        print("%.2f m2 %s at %s (%.2f %s)" % (A[q].sum(), w.slots[w.slot[q[0]]], w.V[w.T[q]].mean((0, 1)).round(1), m_, pick.__name__))
                    break
    if callable(say):
        say("%.1f m2 of squeezed or drawn-out sheets laid again" % mended)
    return mended


def _across(w, t):
    """Along which of u and v the picture on the triangles t is out of measure: 0 or 1."""
    p, u = w.V[w.T[t]], w.UV[w.T[t]]
    e1, e2 = p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]
    d1, d2 = u[:, 1] - u[:, 0], u[:, 2] - u[:, 0]
    det = d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0]
    D = np.where(np.abs(det) < 1e-9, 1e-9, det)[:, None]
    L = [np.linalg.norm((e1 * d2[:, 1 - k:2 - k] - e2 * d1[:, 1 - k:2 - k]) / D, axis=1) for k in (0, 1)]
    g = [np.average(np.abs(np.log(np.clip(q, 1e-3, 1e3))), weights=np.linalg.norm(np.cross(e1, e2), axis=1)) for q in L]
    return int(g[1] > g[0])


def columns(w, t, piece, sound):
    """The triangles t and all that lie in the same columns (rows, if v is out of measure) of their piece of UV0, as far as they hang together."""
    x = _across(w, t)
    sel = np.isin(piece, np.unique(piece[t])) & sound & (w.slot == w.slot[t[0]])
    sel[t] = True
    k = np.flatnonzero(sel)
    q = np.round(w.UV[w.T[k]][..., x] * 1000).astype(np.int64)
    cuts = np.unique(q)
    lo, hi = np.searchsorted(cuts, q.min(1)), np.searchsorted(cuts, q.max(1))
    has = np.zeros(len(cuts) + 1, np.int64)
    mine = np.isin(k, t)
    np.add.at(has, lo[mine], 1)
    np.add.at(has, hi[mine], -1)
    filled = np.concatenate([[0], np.cumsum(np.cumsum(has) > 0)])              # how many of the columns before this cut are wanted
    k = k[mine | ((hi > lo) & (filled[hi] - filled[lo] == hi - lo))]
    lab = bent(w, k, 25.0)[0]
    return k[np.isin(lab, np.unique(lab[np.isin(k, t)]))], x


def squares(w, t, piece, sound):
    """The triangles t and those that make up a square with one of them (the longest side of both lies between them): no seam along diagonals."""
    sel = np.zeros(len(w.T), bool)
    sel[t] = True
    near = np.isin(piece, np.unique(piece[t])) & sound & (w.slot == w.slot[t[0]]) | sel
    k = np.flatnonzero(near)
    P = w.V[w.T[k]]
    L = np.stack([np.linalg.norm(P[:, (i + 1) % 3] - P[:, i], axis=1) for i in range(3)], 1)
    i = L.argmax(1)
    T = charts.weld(w)[w.T[k]]
    r = np.arange(len(k))
    e = np.sort(np.stack([T[r, i], T[r, (i + 1) % 3]], 1), 1)
    _, inv = np.unique(e, axis=0, return_inverse=True)
    inv = inv.reshape(-1)
    want = np.bincount(inv, sel[k]) > 0
    return k[want[inv]], _across(w, t)


def _relay(w, t, across, piece, uvT, A):
    """Lays the triangles t of w again if they can be laid from one plane; True if so."""
    v = w.V[w.T[t]]
    f = np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0])
    f /= np.maximum(np.linalg.norm(f, axis=1, keepdims=True), 1e-12)
    n = (f * A[t][:, None]).sum(0)
    n /= np.linalg.norm(n)
    if (f @ n).min() < 0.05:                                   # turns too far
        return False
    _, inv = np.unique(np.round(v.reshape(-1, 3) * charts.WELD).astype(np.int64), axis=0, return_inverse=True)
    tri = inv.reshape(-1, 3)
    P = np.zeros((int(tri.max()) + 1, 3))
    P[tri.reshape(-1)] = v.reshape(-1, 3)
    u = w.UV[w.T[t]]
    area = (u[:, 1, 0] - u[:, 0, 0]) * (u[:, 2, 1] - u[:, 0, 1]) - (u[:, 1, 1] - u[:, 0, 1]) * (u[:, 2, 0] - u[:, 0, 0])
    # sides along which UV0 goes on beyond t: the longest straight one stays where it is
    inside = np.zeros(len(w.T), bool)
    inside[t] = True
    rest = np.flatnonzero(np.isin(piece, np.unique(piece[t])) & ~inside & (A > 1e-9))
    key = lambda q: np.sort(q, 1)[:, 0].astype(np.int64) * (int(uvT.max()) + 1) + np.sort(q, 1)[:, 1]
    around = np.unique(np.concatenate([key(uvT[rest][:, [a, (a + 1) % 3]]) for a in range(3)])) if len(rest) else np.zeros(0, np.int64)
    best, pin, at = {}, [], None
    for a in range(3):
        b = (a + 1) % 3
        for i in np.flatnonzero(np.isin(key(uvT[t][:, [a, b]]), around)):
            x0, x1 = u[i, a, across], u[i, b, across]
            if abs(x0 - x1) < 1e-3:
                best.setdefault(int(round(x0 * 500)), []).append((i, a, b, np.linalg.norm(v[i, a] - v[i, b])))
    if best:
        side = max(best.values(), key=lambda q: sum(x[3] for x in q))
        where = {}
        for i, a, b, _ in side:
            where[int(tri[i, a])] = u[i, a]
            where[int(tri[i, b])] = u[i, b]
        if len(where) > 1 and np.ptp(np.array(list(where.values())), axis=0).max() > 0.2:
            pin, at = np.array(list(where)), np.array(list(where.values()))
    U = lay(P, tri, f, pin=pin, at=at, mirror=area.sum() < 0)
    q = U[tri].reshape(-1, 2)
    a1, a2 = stretch(v.reshape(-1, 3), np.arange(len(q)).reshape(-1, 3), q)
    if np.average((a2 > 0.6) & (a1 < 1.6), weights=A[t]) < 0.9:
        return False
    own_vertices(w, t)
    if len(pin):
        U = U + np.where(np.arange(2) == across, 0.002, 0.0)      # a chart by itself
    w.UV[w.T[t]] = U[tri]
    return True


def heal(w, say=None, width=0.06, deg=25.0):
    """Pieces of UV0 too narrow for a texel of the lightmap that only a small step in UV0 parts from the surface they run into: moved up to it."""
    coursed = np.isin(w.slot, [w.slots.index(s) for s in list(COURSED) + list(LOOSE) if s in w.slots])
    A = w.tri_area()
    uvT = charts.weld(w)[w.T]
    piece = charts.components(uvT, int(uvT.max()) + 1)
    n = int(piece.max()) + 1
    lo, hi = np.full((n, 2), np.inf), np.full((n, 2), -np.inf)
    for c in range(3):
        np.minimum.at(lo, piece, w.UV[w.T[:, c]])
        np.maximum.at(hi, piece, w.UV[w.T[:, c]])
    narrow = (hi - lo).min(1) < width
    if not narrow.any():
        return 0
    P = w.V[w.T]
    f = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
    f /= np.maximum(np.linalg.norm(f, axis=1, keepdims=True), 1e-12)
    pT = charts.weld(w, uv=False)[w.T]
    e = np.concatenate([pT[:, [0, 1]], pT[:, [1, 2]], pT[:, [2, 0]]])
    t = np.tile(np.arange(len(w.T)), 3)
    k = np.repeat(np.arange(3), len(w.T))                           # the edge's first corner; the third corner lies across
    swap = e[:, 0] > e[:, 1]
    key = np.where(swap, e[:, 1], e[:, 0]).astype(np.int64) * (int(pT.max()) + 1) + np.where(swap, e[:, 0], e[:, 1])
    o = np.argsort(key, kind="stable")
    key, t, k = key[o], t[o], k[o]
    ok = ~coursed & (A > 1e-9)
    near = {}
    i = 0
    while i < len(key):
        j = i + 1
        while j < len(key) and key[j] == key[i]:
            j += 1
        if j - i > 1:
            for x in range(i, j):
                for y in range(i, j):
                    a, b = t[x], t[y]
                    if piece[a] != piece[b] and narrow[piece[a]] and ok[a] and ok[b] and w.slot[a] == w.slot[b] and f[a] @ f[b] > np.cos(np.radians(deg)):
                        near.setdefault(int(piece[b]), []).append((int(a), int(k[x]), int(b), int(k[y])))
        i = j
    area2 = lambda q: (q[1, 0] - q[0, 0]) * (q[2, 1] - q[0, 1]) - (q[1, 1] - q[0, 1]) * (q[2, 0] - q[0, 0])
    placed = ~narrow
    todo = [int(p) for p in np.flatnonzero(placed) if int(p) in near]
    moved = 0
    while todo:
        home = todo.pop(0)
        for a, ka, b, kb in near.get(home, []):
            p = int(piece[a])
            if placed[p]:
                continue
            ca, cb = w.T[a], w.T[b]
            a0, a1, b0, b1 = ca[ka], ca[(ka + 1) % 3], cb[kb], cb[(kb + 1) % 3]
            if pT[a, ka] != pT[b, kb]:
                b0, b1 = b1, b0
            d0, d1 = w.UV[b0] - w.UV[a0], w.UV[b1] - w.UV[a1]
            if np.abs(d0 - d1).max() > 0.004 or area2(w.UV[ca]) * area2(w.UV[cb]) <= 0:
                continue
            # it must come to lie across the edge, not back over what is there
            E = w.UV[b1] - w.UV[b0]
            side = lambda q: E[0] * q[1] - E[1] * q[0]
            sa, sb = side(w.UV[ca[(ka + 2) % 3]] + d0 - w.UV[b0]), side(w.UV[cb[(kb + 2) % 3]] - w.UV[b0])
            if sa * sb >= 0:
                continue
            mine = np.flatnonzero(piece == p)
            at0, at1 = w.UV[b0].copy(), w.UV[b1].copy()
            own_vertices(w, mine)
            vs = np.unique(w.T[mine])
            w.UV[vs] += (d0 + d1) / 2
            ca = w.T[a]
            w.UV[ca[ka]], w.UV[ca[(ka + 1) % 3]] = at0, at1           # exactly, so that the two are one piece
            placed[p] = True
            moved += 1
            if p in near:
                todo.append(p)
    if callable(say):
        say("%d slivers joined to what they run into" % moved)
    return moved


TUBES = ("steel_rivet",)


def tubes(w, say=None, min_area=20.0):
    """Pipes people ride in: the girth measured anew on the wall itself, from the middle of the floor up both sides. As the level gives it the picture
    starts in the floor and jumps where the section changes; now the cut runs along the crown. UV0.x (along the pipe) stays."""
    mine = np.isin(w.slot, [w.slots.index(q) for q in TUBES if q in w.slots])
    k = np.flatnonzero(mine)
    if not len(k):
        return 0.0
    A = w.tri_area()
    T = charts.weld(w)[w.T]
    lab = charts.components(T[k], int(T.max()) + 1)
    done = 0.0
    for c in np.unique(lab):
        t = k[lab == c]
        if A[t].sum() < min_area:
            continue
        vi = np.unique(w.T[t])
        P, U = w.V[vi], w.UV[vi]
        ring = np.round(U[:, 0] * 1000).astype(np.int64)
        col = np.round(U[:, 1] * 1000).astype(np.int64)
        cols = np.unique(col)
        # the column of points that lies highest is where the new cut goes
        mean_y = np.array([P[col == q, 1].mean() for q in cols])
        cut_at = cols[np.argmax(mean_y)]
        s = np.zeros(len(vi))
        S = np.zeros(len(vi))
        ok = True
        for r in np.unique(ring):
            m = np.flatnonzero(ring == r)
            o = m[np.argsort(col[m], kind="stable")]
            d = np.linalg.norm(np.diff(P[o], axis=0), axis=1)
            q = np.concatenate([[0.0], np.cumsum(d)])
            s[o] = q
            S[m] = q[-1]
            e = np.flatnonzero(np.abs(col[o] - cut_at) <= 1)
            ok &= len(e) > 0 and np.linalg.norm(P[o[0]] - P[o[-1]]) < 0.02      # closed, and cut where the others are
        if not ok:
            continue
        own = own_vertices(w, t)
        # triangles before the crown (seen from the old start) count up from the floor, those beyond count down to it
        tri = w.T[t]
        j = tri - own[0]                                        # own vertices come in the order of vi
        before = col[j].mean(1) < cut_at
        own_vertices(w, t[~before])
        w.UV[w.T[t[before]], 1] = s[j[before]]
        w.UV[w.T[t[~before]], 1] = (s - S)[j[~before]]
        done += A[t].sum()
    if callable(say) and done:
        say("%.1f m2 of pipes laid from the middle of their floors" % done)
    return done


def _one(w, t, course, phase, per):
    own_vertices(w, t)
    v = w.V[w.T[t]]
    fn = np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0])
    A = np.linalg.norm(fn, axis=1)
    fn /= np.maximum(A, 1e-12)[:, None]
    big = A > np.percentile(A, 20)
    c, miss, h = axis(v.mean(1)[big], fn[big])
    vi = np.unique(w.T[t])
    if miss > 0.06:
        s = (fn * A[:, None]).sum(0)
        s /= np.linalg.norm(s)
        tg = np.cross([0, 1.0, 0], s)
        tg = tg / np.linalg.norm(tg) if np.linalg.norm(tg) > 1e-3 else np.array([1.0, 0, 0])
        up = np.cross(s, tg)
        w.UV[vi] = np.column_stack([w.V[vi] @ tg, -(w.V[vi] @ up)])
        return
    d = w.V[vi][:, [0, 2]] - c
    r = np.hypot(d[:, 0], d[:, 1])
    y = w.V[vi][:, 1]
    # the meridian, from the top down: metres along it against height
    yy = np.unique(np.round(y, 3))[::-1]
    rr = np.array([np.median(r[np.abs(y - q) < 0.002]) for q in yy])
    ss = np.concatenate([[0], np.cumsum(np.hypot(np.diff(rr), np.diff(yy)))])
    s = np.interp(-y, -yy, ss)
    Rm = float(np.average(r, weights=np.maximum(r, 0.05)))
    f = np.zeros(len(w.V))
    f[vi] = s
    h = course * per
    levels = np.arange(np.ceil((ss[0] - phase) / h) * h + phase, ss[-1], h)
    levels = levels[(levels > ss[0] + 0.02) & (levels < ss[-1] - 0.02)]
    new, f = cut(w, t, f, levels)
    vi = np.unique(w.T[new])
    d = w.V[vi][:, [0, 2]] - c
    r = np.hypot(d[:, 0], d[:, 1])
    th = np.arctan2(d[:, 1], d[:, 0])
    mid = np.arctan2(np.sin(th[r > 0.3]).mean(), np.cos(th[r > 0.3]).mean())
    th = (th - mid + np.pi) % (2 * np.pi) - np.pi
    w.UV[vi] = np.column_stack([th * Rm, f[vi]])
    tips = set(vi[r < 1e-3].tolist())                     # the tip has no angle of its own: each face takes the middle of its other corners
    for q in new if tips else ():
        for i in range(3):
            if int(w.T[q, i]) in tips:
                others = [w.UV[w.T[q, j], 0] for j in range(3) if int(w.T[q, j]) not in tips]
                w.V, w.N = np.vstack([w.V, w.V[w.T[q, i]]]), np.vstack([w.N, w.N[w.T[q, i]]])
                w.UV = np.vstack([w.UV, [[np.mean(others), w.UV[w.T[q, i], 1]]]])
                f = np.append(f, f[w.T[q, i]])
                w.T[q, i] = len(w.V) - 1
    # triangles got new numbers, all at the end
    fm = f[w.T[new]].mean(1)
    b = np.searchsorted(levels, fm)
    for k in np.unique(b):
        lo = levels[k - 1] if k > 0 else ss[0]
        hi = levels[k] if k < len(levels) else ss[-1]
        Rb = float(np.interp((lo + hi) / 2, ss, rr))
        w.bands.append((0.0, max(Rb, 0.08) / Rm))
        w.band[new[b == k]] = len(w.bands) - 1
