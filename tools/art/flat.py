"""Fewer triangles where nobody can see it: points inside a level face (and, where it is allowed, on a straight edge) are taken out, if what is drawn stays the same without them.

simplify(V, A, tol, T, border=False): A what else a point has (texture places, colours, normals), tol how far each may be off in between; returns triangles of the same points."""
import numpy as np
from numba import njit


@njit(cache=True)
def _csr(T, n):
    start = np.zeros(n + 1, np.int64)
    for f in range(len(T)):
        for k in range(3):
            start[T[f, k] + 1] += 1
    for i in range(n):
        start[i + 1] += start[i]
    fill = start[:-1].copy()
    out = np.empty(start[n], np.int64)
    for f in range(len(T)):
        for k in range(3):
            v = T[f, k]
            out[fill[v]] = f
            fill[v] += 1
    return start, out


@njit(cache=True)
def _cross(a, b):
    return np.array([a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]])


@njit(cache=True)
def _round(V, A, tol, T, order, eps, border):
    """One go over all points; each changes its surroundings at most once."""
    n = len(V)
    start, faces = _csr(T, n)
    locked = np.zeros(n, np.bool_)
    dead = np.zeros(len(T), np.bool_)
    gone = 0
    p, q = np.empty(64, np.int64), np.empty(64, np.int64)
    for v in order:
        m = start[v + 1] - start[v]
        if locked[v] or m < 2 or m > 60:
            continue
        bad = False
        N = np.zeros(3)
        for j in range(m):
            f = faces[start[v] + j]
            if T[f, 0] == v:
                p[j], q[j] = T[f, 1], T[f, 2]
            elif T[f, 1] == v:
                p[j], q[j] = T[f, 2], T[f, 0]
            else:
                p[j], q[j] = T[f, 0], T[f, 1]
            if locked[p[j]] or locked[q[j]] or p[j] == q[j]:
                bad = True
                break
            N += _cross(V[p[j]] - V[v], V[q[j]] - V[v])
        if bad:
            continue
        l = np.sqrt((N * N).sum())
        if l < 1e-12:
            continue
        N /= l
        # level, all round
        for j in range(m):
            if abs(((V[p[j]] - V[v]) * N).sum()) > eps or abs(((V[q[j]] - V[v]) * N).sum()) > eps or (_cross(V[p[j]] - V[v], V[q[j]] - V[v]) * N).sum() <= 0:
                bad = True
                break
        if bad:
            continue
        # is it inside, or on an edge?
        a, b, ends = -1, -1, 0
        for j in range(m):
            as_q = as_p = 0
            for k in range(m):
                as_q += q[k] == p[j]
                as_p += p[k] == q[j]
            if as_q > 1 or as_p > 1:
                bad = True
            if as_q == 0:
                a = p[j]
                ends += 1
            if as_p == 0:
                b = q[j]
                ends += 1
        if bad or (ends != 0 and (ends != 2 or not border)):
            continue
        if ends == 2:
            d = V[b] - V[a]
            L = np.sqrt((d * d).sum())
            if L < 1e-9 or a == b:
                continue
            d /= L
            t = ((V[v] - V[a]) * d).sum()
            o = V[v] - V[a] - d * t
            if np.sqrt((o * o).sum()) > eps or t <= 0 or t >= L:
                continue
        best, score = -1, -1.0
        for c in range(m if ends == 0 else 2):
            w = p[c] if ends == 0 else (a if c == 0 else b)
            ok, worst, err, found = True, 1e9, 0.0, False
            for j in range(m):
                if p[j] == w or q[j] == w:
                    continue
                e1, e2 = V[p[j]] - V[w], V[q[j]] - V[w]
                e3 = V[q[j]] - V[p[j]]
                ar = (_cross(e1, e2) * N).sum()
                long_ = max((e1 * e1).sum(), (e2 * e2).sum(), (e3 * e3).sum())
                if ar <= 1e-10 or ar < 0.012 * long_:
                    ok = False
                    break
                worst = min(worst, ar / long_)
                # is it here that the point lay?
                r = V[v] - V[w]
                u2 = (_cross(r, e2) * N).sum() / ar
                u3 = (_cross(e1, r) * N).sum() / ar
                u1 = 1.0 - u2 - u3
                if u1 > -1e-6 and u2 > -1e-6 and u3 > -1e-6:
                    found = True
                    for k in range(A.shape[1]):
                        err = max(err, abs(A[w, k] * u1 + A[p[j], k] * u2 + A[q[j], k] * u3 - A[v, k]) / tol[k])
            if ends == 2 and ok:
                # on the edge itself
                s = t / L
                for k in range(A.shape[1]):
                    err = max(err, abs(A[a, k] * (1 - s) + A[b, k] * s - A[v, k]) / tol[k])
                found = True
            if ok and found and err <= 1.0 and worst > score:
                best, score = w, worst
        if best < 0:
            continue
        for j in range(m):
            f = faces[start[v] + j]
            if p[j] == best or q[j] == best:
                dead[f] = True
            else:
                T[f, 0], T[f, 1], T[f, 2] = best, p[j], q[j]
            locked[p[j]] = True
            locked[q[j]] = True
        locked[v] = True
        gone += 1
    return dead, gone


def simplify(V, A, tol, T, border=False, eps=3e-4, rounds=24, seed=1):
    V = np.asarray(V, np.float64)
    A = np.zeros((len(V), 0)) if A is None else np.asarray(A, np.float64)
    tol = np.asarray(tol, np.float64)
    T = np.array(T, np.int64)
    rng = np.random.default_rng(seed)
    for _ in range(rounds):
        dead, gone = _round(V, A, tol, T, rng.permutation(len(V)), eps, border)
        T = T[~dead]
        if gone < max(1, len(T) // 2000):
            break
    return T
