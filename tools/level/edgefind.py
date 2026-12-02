"""Find every line a board could grind, from the collision mesh itself, and join it with the explicit ones.

A grind edge is a convex edge between a walkable-ish top (normal z > 0.7) and a steeper face, at least
9 cm above what is in front of it, less than 45 degrees steep, at least 0.5 m long, with room for the
board and for the body above it.
"""
import math

import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import export
import geo
from geo import unit
from kit import Edge

TOP_NZ = 0.70
DROP = 0.09
MIN_LEN = 0.5
MAX_SLOPE = math.sin(math.radians(45))
SAMPLE = 0.10
JOIN_DEG = 36.0             # a grind goes on round a corner of less than this (the simulation stops at 38)
BODY = 0.19             # body half width at the hips and shoulders while grinding
NOSE = 0.42             # half a board and a little: an edge stops this far from something upright in its way
CLEAR = 1.9             # and ends with this much room straight on (a metre and a half before the board's nose), unless another edge carries on from there
MIN_CUT = 1.0           # what is left of an edge that was cut back for that must be this long
JOIN_GAP, JOIN_TURN = 0.06, 38.0        # ends this near each other that turn less than this are one line to the simulation
FALL_V = 5.0            # speed at which a board is taken to leave an edge when asking what stands in its path
WIDE = 0.20             # half the width of that path: the shoulders
BRIDGE, OVER = 0.7, 0.03                # something that meets the edge from below does not end it when it is this short and this much lower
# what must have room, as (along, across, low, high) from the edge line: the board, and the body on it
ROOM = ((NOSE, 0.08, 0.03, 0.12), (0.18, 0.14, 0.12, 1.45))
REACH_UP = 2.3          # an edge higher than this above the ground in front of it can only be reached from behind
REACH_BACK = 1.15       # and then only from ridden ground this far below it or less


class Col:
    """Whole collision mesh with a ray tree and what each triangle belongs to."""

    def __init__(self, world, data=None):
        self.w = world
        self.v, self.t, self.part, self.surf = data if data is not None else export.collect(world)
        self.parts = world_parts(world)
        self.bvh = BVHTree.FromPolygons([tuple(p) for p in self.v.tolist()], [tuple(q) for q in self.t.tolist()], all_triangles=True)
        c = np.cross(self.v[self.t[:, 1]] - self.v[self.t[:, 0]], self.v[self.t[:, 2]] - self.v[self.t[:, 0]])
        l = np.linalg.norm(c, axis=1)
        l[l < 1e-14] = 1
        self.n = c / l[:, None]

    def ray(self, o, d, dist):
        return self.bvh.ray_cast(Vector(o), Vector(d), dist)

    def blocked(self, o, d, dist):
        return self.bvh.ray_cast(Vector(o), Vector(d), dist)[0] is not None


def world_parts(world):
    out = []
    for z in world.zones.values():
        for p in z.col:
            out.append((z, p))
    return out


def clear_at(col, p, o, drop=True):
    """Why a board cannot sit on the edge at p (open side o), or None if it can."""
    p = np.asarray(p, float)
    z = np.array([0, 0, 1.0])
    if drop and (col.blocked(p + o * 0.12 + z * 0.04, -z, 0.04 + DROP - 1e-4) or col.blocked(p + o * 0.03 + z * 0.04, -z, 0.05)):
        return "drop"
    base = p - o * 0.02
    if col.blocked(base + z * 0.05, o, 0.22) or col.blocked(p + o * 0.02 + z * 0.05, -o, 0.14):
        return "board"
    for h in (0.45, 0.85, 1.3):
        if col.blocked(base + z * h, o, BODY + 0.02) or col.blocked(p + o * 0.02 + z * h, -o, BODY + 0.02):
            return "body"
    if col.blocked(base + z * 0.03, z, 1.5) or col.blocked(p - o * 0.06 + z * 0.03, z, 1.5) or col.blocked(p + o * 0.06 + z * 0.03, z, 1.5):
        return "head"
    return None


def passes_over(col, p, o):
    """The wheels on the open side, which hang 22 mm under the edge, pass over what is there."""
    z = np.array([0, 0, 1.0])
    return not any(col.blocked(np.asarray(p, float) + o * d + z * 0.04, -z, 0.04 + OVER - 1e-4) for d in (0.03, 0.12))


def bridge(col, why, ss, pts, at, O):
    """Takes "drop" away from short stretches at which something only a little lower meets the edge."""
    i, n = 0, len(ss)
    while i < n:
        if why[i] != "drop":
            i += 1
            continue
        j = i
        while j + 1 < n and why[j + 1] == "drop":
            j += 1
        if 0 < i and j + 1 < n and why[i - 1] is None and why[j + 1] is None and ss[j + 1] - ss[i - 1] <= BRIDGE and all(passes_over(col, pts[k], O[at[k]]) for k in range(i, j + 1)):
            why[i:j + 1] = [None] * (j + 1 - i)
        i = j + 1


_BOX_T = np.array([(0, 2, 1), (0, 3, 2), (4, 5, 6), (4, 6, 7), (0, 1, 5), (0, 5, 4), (1, 2, 6), (1, 6, 5), (2, 3, 7), (2, 7, 6), (3, 0, 4), (3, 4, 7)])


def _touching(col, P, D, more):
    """Mask of samples (point, direction) whose board or body box touches something upright that faces along the edge."""
    P, D = np.asarray(P, float), np.asarray(D, float)
    n = len(P)
    if n == 0:
        return np.zeros(0, bool)
    side = np.column_stack([D[:, 1], -D[:, 0], np.zeros(n)])
    side /= np.maximum(np.linalg.norm(side, axis=1), 1e-9)[:, None]
    up = np.cross(side, D)
    V = []
    for along, across, lo, hi in ROOM:
        for q in (lo, hi):
            for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                V.append(P + D * (a * (along + more)) + side * (b * across) + up * q)
    V = np.stack(V, 1).reshape(-1, 3)                                  # 16 corners a sample
    T = (np.arange(n)[:, None, None] * 16 + np.vstack([_BOX_T, _BOX_T + 8])[None]).reshape(-1, 3)
    tree = BVHTree.FromPolygons([tuple(p) for p in V.tolist()], [tuple(q) for q in T.tolist()], all_triangles=True)
    hit = np.zeros(n, bool)
    for a, b in tree.overlap(col.bvh):
        s = a // 24
        if not hit[s] and abs(col.n[b][2]) < 0.5 and abs(float(col.n[b] @ D[s])) > 0.3:
            hit[s] = True
    return hit


def in_the_way(col, P, D):
    """The same, quickly: first every fourth sample with longer boxes, then only those near a touch. Samples lie at most SAMPLE apart."""
    P, D = np.asarray(P, float), np.asarray(D, float)
    k = np.arange(0, len(P), 4)
    near = np.repeat(_touching(col, P[k], D[k], 4.5 * SAMPLE), 4)[:len(P)]
    near[1:] |= near[:-1].copy()
    out = np.zeros(len(P), bool)
    i = np.flatnonzero(near)
    out[i] = _touching(col, P[i], D[i], 0.0)
    return out


def depth(col, p, o, side, reach=40.0):
    """Height of the edge above the ground on one side. side +1 = open side."""
    q = np.asarray(p, float) + o * 0.15 * side + np.array([0, 0, 0.04])
    h = col.ray(q, (0, 0, -1), reach)
    if h[0] is None:
        return reach, None
    return float(q[2] - 0.04 - h[0][2]), h[2]


def near_ride(col, p, o):
    """Is there ridden ground just behind the edge, not more than an ollie below it?"""
    for d in (0.15, 0.35, 0.6, 0.9, 1.2, 1.6):
        q = np.asarray(p, float) - o * d + np.array([0, 0, 0.25])
        h = col.ray(q, (0, 0, -1), 0.25 + REACH_BACK)
        if h[0] is not None and col.parts[col.part[h[2]]][1]["ride"] and col.n[h[2]][2] > 0.6:
            return True
    return False


def candidates(col):
    """(a, b, out, part) for every convex edge between a top and something steeper."""
    t, v, n = col.t, col.v, col.n
    em = {}
    for i, (a, b, c) in enumerate(t.tolist()):
        for x, y, z in ((a, b, c), (b, c, a), (c, a, b)):
            em.setdefault((x, y) if x < y else (y, x), []).append((i, z))
    out = []
    noedge = np.array([p["noedge"] or p["hidden"] for _, p in col.parts])
    for (a, b), fs in em.items():
        if len(fs) < 2:
            continue
        pa, pb = v[a], v[b]
        d = pb - pa
        L = np.linalg.norm(d)
        if L < 1e-4 or abs(d[2]) / L > MAX_SLOPE:
            continue
        done = set()
        for i, ci in fs:
            if n[i][2] < TOP_NZ or noedge[col.part[i]]:
                continue
            h = unit(np.array([d[0], d[1], 0.0]))
            o = np.array([h[1], -h[0], 0.0])
            if float(o @ (v[ci] - pa)) > 0:
                o = -o
            for j, cj in fs:
                if j == i:
                    continue
                r = v[cj] - pa
                if float(n[i] @ r) > -1e-4 * 1.0:
                    continue
                cosang = float(np.clip(n[i] @ n[j], -1, 1))
                if cosang > math.cos(math.radians(20)):
                    continue
                # the other face must go down on the open side
                q = r - d * (float(r @ d) / (L * L))
                if float(q @ o) < -0.35 * np.linalg.norm(q):
                    continue
                key = (round(o[0], 2), round(o[1], 2))
                if key in done:
                    continue
                done.add(key)
                # plain ground over an obstacle's wall (a deck behind a lip) belongs to the obstacle
                g = col.parts[col.part[i]][1]["group"] or col.parts[col.part[j]][1]["group"]
                out.append((a, b, o, int(col.part[i]), i, g))
    return out


def chain(col, cand):
    """Join candidate segments end to end while the direction and the open side carry on."""
    by_v = {}
    for k, q in enumerate(cand):
        a, b = q[0], q[1]
        by_v.setdefault(a, []).append(k)
        by_v.setdefault(b, []).append(k)
    used = [False] * len(cand)
    key = lambda k: cand[k][5]
    cosj = math.cos(math.radians(JOIN_DEG))
    v = col.v
    out = []

    def grow(line, segs, k):
        while True:
            end = line[-1]
            d = unit(v[end] - v[line[-2]])
            best, bc = None, cosj
            for j in by_v.get(end, ()):
                if used[j] or key(j) != key(k):
                    continue
                a, b, o = cand[j][:3]
                nx = b if a == end else a
                dd = unit(v[nx] - v[end])
                c = float(d @ dd)
                if c > bc and float(o @ cand[segs[-1]][2]) > 0.6:
                    best, bc = (j, nx), c
            if best is None:
                return
            used[best[0]] = True
            segs.append(best[0])
            line.append(best[1])

    for k in range(len(cand)):
        if used[k]:
            continue
        used[k] = True
        a, b = cand[k][0], cand[k][1]
        line, segs = [a, b], [k]
        grow(line, segs, k)
        line.reverse()
        segs.reverse()
        grow(line, segs, k)
        out.append((line, segs))
    return out


def _near_explicit(pts, explicit, tol=0.06):
    """Mask of points already covered by an explicit line."""
    m = np.zeros(len(pts), bool)
    P = np.asarray(pts)
    lo, hi = P.min(0) - 0.2, P.max(0) + 0.2
    for e in explicit:
        Q = e.pts
        if (Q.min(0) > hi).any() or (Q.max(0) < lo).any():
            continue
        for a, b in zip(Q[:-1], Q[1:]):
            d = b - a
            L2 = float(d @ d)
            if L2 < 1e-12:
                continue
            raw = ((P - a) @ d) / L2
            f = np.clip(raw, 0, 1)
            q = a + f[:, None] * d
            near = np.linalg.norm(P - q, axis=1) < tol
            if not e.closed:                                 # what lies past its end is not covered
                past = 1e-3 / math.sqrt(L2)
                if (a == Q[0]).all():
                    near &= raw > -past
                if (b == Q[-1]).all():
                    near &= raw < 1 + past
            m |= near
    return m


def _uncovered(P, cum, free, covered, explicit):
    """Where between a free and a covered length along a line the covered part begins."""
    for _ in range(12):
        m = 0.5 * (free + covered)
        if _near_explicit([_at(P, cum, m)], explicit)[0]:
            covered = m
        else:
            free = m
    return free


def find(world, col=None, log=None):
    col = col or Col(world)
    explicit = [e for z in world.zones.values() for e in z.edges]
    cand = candidates(col)
    chains = chain(col, cand)
    found, dropped, todo = [], {}, []
    for line, segs in chains:
        P = col.v[line]
        O = np.array([cand[k][2] for k in segs])
        L = geo.polylen(P)
        if L < MIN_LEN - 1e-6:
            continue
        # samples along the chain, the corners included
        cum, ss, pts, at, d = along(P)
        why = [clear_at(col, p, O[i]) for p, i in zip(pts, at)]
        bridge(col, why, ss, pts, at, O)
        todo.append((P, O, segs, cum, ss, pts, d, why))
    way = np.zeros(0, bool)
    if todo:
        way = in_the_way(col, np.vstack([q[5] for q in todo]), np.vstack([q[6] for q in todo]))
    first = 0
    for P, O, segs, cum, ss, pts, d, why in todo:
        why = [w or ("way" if b else None) for w, b in zip(why, way[first:first + len(ss)])]
        first += len(ss)
        cov = _near_explicit(pts, explicit) if explicit else np.zeros(len(pts), bool)
        ok = np.array([w is None for w in why]) & ~cov
        for w in why:
            if w:
                dropped[w] = dropped.get(w, 0) + 1
        i = 0
        while i < len(ss):
            if not ok[i]:
                i += 1
                continue
            j = i
            while j + 1 < len(ss) and ok[j + 1]:
                j += 1
            s0, s1 = ss[i], ss[j]
            if i:
                s0 = reach(col, P, cum, s0, ss[i - 1]) if why[i - 1] == "way" else _uncovered(P, cum, s0, ss[i - 1], explicit) if why[i - 1] is None else s0
            if j + 1 < len(ss):
                s1 = reach(col, P, cum, s1, ss[j + 1]) if why[j + 1] == "way" else _uncovered(P, cum, s1, ss[j + 1], explicit) if why[j + 1] is None else s1
            i = j + 1
            if s1 - s0 < MIN_LEN - 1e-6:
                continue
            line_pts = [_at(P, cum, s0)] + [P[k] for k in range(len(P)) if s0 + 1e-4 < cum[k] < s1 - 1e-4] + [_at(P, cum, s1)]
            line_pts = simplify(np.array(line_pts))
            mid = 0.5 * (s0 + s1)
            k = int(np.clip(np.searchsorted(cum, mid) - 1, 0, len(segs) - 1))
            pm = _at(P, cum, mid)
            z, part = col.parts[cand[segs[k]][3]]
            dlow, hit = depth(col, pm, O[k], +1)
            if dlow > REACH_UP and not part["ride"] and not near_ride(col, pm, O[k]):
                dropped["unreachable"] = dropped.get("unreachable", 0) + 1
                continue
            mine = [kk for kk in range(len(segs)) if cum[kk + 1] > s0 and cum[kk] < s1]
            o = O[mine]
            share = {}                                 # the surface most of it is made of
            for kk in mine:
                sf = str(col.surf[cand[segs[kk]][4]])
                share[sf] = share.get(sf, 0.0) + float(cum[kk + 1] - cum[kk])
            mean = o.mean(0)
            outs = None
            turn = float(min((o @ o[0]).min(), 1.0))
            if turn < math.cos(math.radians(12)):
                outs = _outs_for(line_pts, mean, o)
            mean = unit(mean) if np.linalg.norm(mean) > 0.35 else np.zeros(3)
            g = cand[segs[k]][5] or world.group(z.display + " ledge", z.name, "ledge")
            kind = "kerb" if dlow < 0.22 else "ledge"
            closed = len(line_pts) > 3 and np.linalg.norm(line_pts[0] - line_pts[-1]) < 1e-3
            found.append(Edge(line_pts, kind, max(share, key=share.get), mean, (0, 0, 1), 0.0, closed, g, _gname(world, g), outs, z.name))
    if log is not None:
        log.update({"candidates": len(cand), "chains": len(chains), "dropped": dropped})
    n = len(explicit) + len(found)
    out = settle(col, [trim(col, e) for e in explicit] + found)
    if log is not None:
        dropped["too short between two things"] = n - len(out)
    return out


def along(P):
    """Samples of a polyline, its corners included: lengths at its points, at the samples, the samples, their segments, their directions."""
    cum = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
    L = float(cum[-1])
    ss = np.unique(np.r_[np.linspace(0, L, max(2, int(math.ceil(L / SAMPLE))) + 1), cum])
    q = np.clip(ss, min(0.02, L / 10), L - min(0.02, L / 10))
    i = np.clip(np.searchsorted(cum, q) - 1, 0, len(P) - 2)
    f = ((q - cum[i]) / np.maximum(cum[i + 1] - cum[i], 1e-9))[:, None]
    d = np.diff(P, axis=0) / np.maximum(np.diff(cum), 1e-9)[:, None]
    return cum, ss, P[i] * (1 - f) + P[i + 1] * f, i, d[i]


def reach(col, P, cum, ok, blocked):
    """The last place with room between a sample that has it and the next one, which has not."""
    s = np.linspace(ok, blocked, 6)[1:-1]
    i = np.clip(np.searchsorted(cum, s) - 1, 0, len(P) - 2)
    d = (P[i + 1] - P[i]) / np.maximum(cum[i + 1] - cum[i], 1e-9)[:, None]
    free = ~_touching(col, np.array([_at(P, cum, q) for q in s]), d, 0.0)
    n = int(np.argmin(np.r_[free, False]))
    return float(s[n - 1]) if n else float(ok)


def piece(e, s0, s1):
    """The part of an open edge from length s0 to length s1 along it."""
    P = e.pts
    cum = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
    s0, s1 = max(0.0, s0), min(float(cum[-1]), s1)
    keep = [k for k in range(len(cum)) if s0 + 1e-4 < cum[k] < s1 - 1e-4]
    at = lambda a, s: np.array([np.interp(s, cum, a[:, c]) for c in range(a.shape[1])])
    line = lambda a: np.vstack([at(a, s0)] + [a[k] for k in keep] + [at(a, s1)])
    outs = line(np.asarray(e.outs, float)) if e.outs is not None else None
    return Edge(line(P), e.kind, e.surf, e.out, e.up, e.width, False, e.group, e.name, outs, e.zone)


def trim(col, e):
    """An explicit edge without the ends at which something upright stands in the way."""
    if e.closed:
        return e
    cum, ss, pts, _, d = along(e.pts)
    ok = np.flatnonzero(~in_the_way(col, pts, d))
    if len(ok) < 2 or (ok[0] == 0 and ok[-1] == len(ss) - 1):
        return e
    a, b = int(ok[0]), int(ok[-1])
    s0 = reach(col, e.pts, cum, ss[a], ss[a - 1]) if a else ss[0]
    s1 = reach(col, e.pts, cum, ss[b], ss[b + 1]) if b + 1 < len(ss) else ss[-1]
    return piece(e, s0, s1)


def beyond(col, P, D, far=CLEAR, step=0.1):
    """How far a board and the body on it get straight on from the ends P of edges (leaving in directions D) before something upright stands there; inf if further than `far`.

    The way goes level or along the slope of the edge, falls like a board at FALL_V and follows the ground it meets.
    """
    P, D = np.asarray(P, float).reshape(-1, 3), np.asarray(D, float).reshape(-1, 3)
    n, m = len(P), int(math.ceil(far / step - 1e-9))
    if n == 0:
        return np.zeros(0)
    h = np.hypot(D[:, 0], D[:, 1])
    H = np.column_stack([D[:, 0], D[:, 1], np.zeros(n)]) / np.maximum(h, 1e-9)[:, None]
    S = np.column_stack([H[:, 1], -H[:, 0], np.zeros(n)])
    k = D[:, 2] / np.maximum(h, 1e-6)
    V = np.empty((n * m * 8, 3))
    at = 0
    for i in range(n):
        z = P[i, 2]
        for j in range(m):
            s = j * step
            lo = 0.04 if z > P[i, 2] - 0.10 else 0.20
            for zz in (z + lo, z + 1.45):
                for a, b in ((-1, 0), (1, 0), (1, 1), (-1, 1)):
                    V[at] = P[i] + H[i] * (s + b * step) + S[i] * (WIDE * a)
                    V[at, 2] = zz
                    at += 1
            s += step
            q = P[i] + H[i] * s
            z1 = P[i, 2] + k[i] * s - 0.5 * 9.81 * (s / FALL_V) ** 2
            for side in (-0.06, 0.0, 0.06):
                g = col.ray((q[0] + S[i, 0] * side, q[1] + S[i, 1] * side, z + 0.3), (0, 0, -1), 6.0)
                if g[0] is not None and col.n[g[2]][2] > 0.5:
                    z1 = max(z1, g[0][2])
            z = z1
    T = (np.arange(n * m)[:, None, None] * 8 + _BOX_T[None]).reshape(-1, 3)
    tree = BVHTree.FromPolygons([tuple(p) for p in V.tolist()], [tuple(q) for q in T.tolist()], all_triangles=True)
    out = np.full(n, np.inf)
    for a, b in tree.overlap(col.bvh):
        i, j = divmod(a // 12, m)
        s = j * step
        if s < out[i] and abs(col.n[b][2]) < 0.5 and float(col.n[b] @ H[i]) < -0.3:
            out[i] = s
    return out


def settle(col, es):
    """Every end with room for CLEAR straight on, or at another edge that carries on; what is too short for that goes."""
    es = list(es)
    known = {}
    for _ in range(60):
        jn = export.joins(es, JOIN_GAP, JOIN_TURN)
        ends = []
        for i, e in enumerate(es):
            for k in (0, 1):
                if not e.closed and jn[i][k] is None:
                    p, q = (e.pts[0], e.pts[1]) if k == 0 else (e.pts[-1], e.pts[-2])
                    d = unit(p - q)
                    ends.append((i, k, p, d, tuple(np.round(np.r_[p, d], 4))))
        new = [q for q in ends if q[4] not in known]
        for q, r in zip(new, beyond(col, [q[2] for q in new], [q[3] for q in new])):
            known[q[4]] = r
        short = {}
        for i, k, _, _, key in ends:
            if known[key] < CLEAR - 1e-6:                    # on a curve little by little: it points somewhere else there
                q = es[i].pts[:2] if k == 0 else es[i].pts[-2:]
                short.setdefault(i, [0.0, 0.0])[k] = min(CLEAR - known[key], max(0.08, float(np.linalg.norm(q[1] - q[0]))))
        if not short:
            return es
        out = []
        for i, e in enumerate(es):
            if i in short:
                a, b = short[i]
                if e.length() - a - b < (MIN_LEN if jn[i] != [None, None] else MIN_CUT):
                    continue
                e = piece(e, a, e.length() - b)
            out.append(e)
        es = out
    raise RuntimeError("edge ends do not come to rest")


def _outs_for(pts, mean, o):
    n = len(pts)
    t = np.array([unit(pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]) for i in range(n)])
    r = np.stack([t[:, 1], -t[:, 0], np.zeros(n)], 1)
    side = 1.0 if float((r @ o[len(o) // 2]).mean()) > 0 else -1.0
    r *= side
    return r / np.maximum(np.linalg.norm(r, axis=1), 1e-9)[:, None]


def _gname(world, g):
    for q in world.groups:
        if q["id"] == g:
            return q["name"]
    return ""


def _at(P, cum, s):
    i = int(np.clip(np.searchsorted(cum, s) - 1, 0, len(P) - 2))
    f = (s - cum[i]) / max(cum[i + 1] - cum[i], 1e-9)
    return P[i] * (1 - f) + P[i + 1] * f


def simplify(p, tol=4e-4):
    """Drop points that lie on the straight line between their neighbours."""
    keep = [0]
    for i in range(1, len(p) - 1):
        a, b = p[keep[-1]], p[i + 1]
        d = b - a
        L = np.linalg.norm(d)
        if L < 1e-9:
            continue
        q = p[i] - a
        if np.linalg.norm(q - d * float(q @ d) / (L * L)) > tol:
            keep.append(i)
    keep.append(len(p) - 1)
    return p[keep]
