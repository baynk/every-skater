"""Steel windows and roof glazing in place of the level's flat panes: frames, bars, dirty, cracked and missing panes.
Reads the pane outlines from world.json (slot glass); knows nothing else about where they are."""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from meshkit import Mesh, clip_convex, outline
from rays import Rays
from world import LEVEL, WORK

SAFE = 3.2          # panes lower than this over the floor, or over anything to stand on outside, are whole (the level's rule)


def soup():
    return np.fromfile(os.path.join(LEVEL, "col.bin"), "<f4").reshape(-1, 3, 3).astype(float)


def under(R, p, n):
    """Height of the highest thing that can be stood on within SAFE under a place in front of a window or behind it."""
    O = np.array([p + n * d for d in (-1.3, -0.9, -0.55, 0.55, 0.9, 1.3)])
    t, i = R.cast(O, (0, -1, 0), SAFE)
    ok = (i >= 0) & (R.N[i, 1] > 0.5)
    return float((O[:, 1] - t)[ok].max()) if ok.any() else -99.0


def floors():
    """Floor height inside every closed room of meta.json, to know how high a pane is."""
    m = json.load(open(os.path.join(LEVEL, "meta.json")))
    out = []
    col = json.load(open(os.path.join(LEVEL, "col.json")))
    tri = np.fromfile(os.path.join(LEVEL, "col.bin"), "<f4").reshape(-1, 3, 3)
    n = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    A = np.linalg.norm(n, axis=1) / 2
    up = n[:, 1] > 0.95 * 2 * A
    for v in m.get("volumes", []):
        lo, hi = np.array(v["box"][0]), np.array(v["box"][1])
        c = tri.mean(1)
        k = up & np.all(c > lo - 0.2, axis=1) & np.all(c < hi + 0.2, axis=1)
        if k.any():
            y = c[k, 1]
            h = np.round(y, 2)
            u, inv = np.unique(h, return_inverse=True)
            out.append((lo, hi, float(u[np.argmax(np.bincount(inv, A[k]))])))
    return out


def build():
    info = json.load(open(os.path.join(WORK, "geo", "world.json")))["info"]
    fl = floors()
    tri = soup()
    R = Rays(tri.reshape(-1, 3), np.arange(tri.size // 3).reshape(-1, 3))
    rng = np.random.default_rng(77)
    seen = {}
    for p in info["panes"]:
        loop = outline(p["tris"])
        n = np.array(p["n"])
        c = loop.mean(0)
        key = tuple(np.round(c, 1))
        if key in seen:
            continue
        seen[key] = (loop, n)
    M, G = Mesh(), Mesh()
    meta = []
    for loop, n in seen.values():
        roof = abs(n[1]) > 0.5
        up = np.array([0, 1.0, 0])
        if roof:
            h = np.array([n[0], 0, n[2]])
            h /= max(np.linalg.norm(h), 1e-9)
            vax = up - n * n[1]
            vax /= np.linalg.norm(vax)
            uax = np.cross(vax, n)
        else:
            uax = np.cross(up, n)
            uax /= np.linalg.norm(uax)
            vax = up
        c = loop.mean(0)
        P = np.column_stack([(loop - c) @ uax, (loop - c) @ vax])
        if np.sum(P[:, 0] * np.roll(P[:, 1], -1) - np.roll(P[:, 0], -1) * P[:, 1]) < 0:
            P = P[::-1]
        W = lambda q, d=0.0: c + uax * q[0] + vax * q[1] + n * d
        floor = next((f for lo, hi, f in fl if np.all(c > lo - 1.0) and np.all(c < hi + 1.0)), c[1] - 4.0)
        lo, hi = P.min(0), P.max(0)
        w, h = hi - lo
        if roof:
            nx, ny = max(1, int(round(w / 0.62))), max(1, int(round(h / 1.5)))
            bar, main, fr = 0.035, 0.05, 0.08
        else:
            nx, ny = max(1, int(round(w / 0.46))), max(1, int(round(h / 0.52)))
            bar, main, fr = 0.026, 0.06, 0.07
        xs = np.linspace(lo[0], hi[0], nx + 1)
        ys = np.linspace(lo[1], hi[1], ny + 1)
        # spring line of an arch: the highest point of the straight sides
        side = [q[1] for q in P if abs(q[0] - lo[0]) < 1e-3]
        spring = max(side) if side else hi[1]

        def span(axis, t):
            q = [tuple(x) for x in P]
            vals = []
            for i in range(len(q)):
                a, b = q[i], q[(i + 1) % len(q)]
                if (a[axis] - t) * (b[axis] - t) <= 0 and abs(a[axis] - b[axis]) > 1e-9:
                    s = (t - a[axis]) / (b[axis] - a[axis])
                    vals.append(a[1 - axis] + s * (b[1 - axis] - a[1 - axis]))
            return (min(vals), max(vals)) if len(vals) >= 2 else None
        col = (0, 0, 0, rng.random())
        for i in range(len(P)):                                     # outer frame
            a, b = P[i], P[(i + 1) % len(P)]
            t = (b - a) / max(np.linalg.norm(b - a), 1e-9)
            s = np.array([-t[1], t[0]])
            M.bar(W(a + s * fr / 2 - t * 0.01), W(b + s * fr / 2 + t * 0.01), uax * s[0] + vax * s[1], n, fr, 0.10 if not roof else 0.14, "steel_dark", col)
        third = {max(1, round(nx / 3)), min(nx - 1, round(2 * nx / 3))} if nx >= 5 and not roof else set()
        for i in range(1, nx):
            s = span(0, xs[i])
            if s:
                big = i in third or (roof and i % 8 == 0)
                M.bar(W((xs[i], s[0])), W((xs[i], s[1])), uax, n, main if big else bar, 0.08 if big else 0.05, "steel_dark", col)
        jt = int(np.argmin(np.abs(ys[1:-1] - spring))) + 1 if ny > 2 else -1
        for j in range(1, ny):
            s = span(1, ys[j])
            if s:
                big = j == jt and not roof
                M.bar(W((s[0], ys[j])), W((s[1], ys[j])), vax, n, main if big else bar, 0.08 if big else 0.045, "steel_dark", col)
        kinds = {"whole": 0, "broken": 0, "gone": 0}
        for i in range(nx):
            for j in range(ny):
                q = [tuple(x) for x in P]
                for a, b, k in ((1, 0, xs[i + 1]), (-1, 0, -xs[i]), (0, 1, ys[j + 1]), (0, -1, -ys[j])):
                    q = clip_convex(q, a, b, k)
                    if len(q) < 3:
                        break
                if len(q) < 3:
                    continue
                q = np.array(q)
                low = min(W(p)[1] for p in q) - floor
                if not roof and low > SAFE:
                    low = min(low, low + floor - max(under(R, W(p), n) for p in q))
                r = rng.random()
                cell = rng.random()
                if low > SAFE and r < (0.10 if roof else 0.13):
                    kinds["gone"] += 1
                    if rng.random() < 0.55:                          # a few teeth stay in the putty
                        m = q.mean(0)
                        for e in range(len(q)):
                            if rng.random() < 0.6:
                                a, b = q[e], q[(e + 1) % len(q)]
                                t = rng.uniform(0.1, 0.7)
                                tip = (a * (1 - t) + b * t) * 0.72 + m * 0.28
                                pa, pb = a * (1 - t * 0.5) + b * t * 0.5, a * (0.5 - t * 0.3) + b * (0.5 + t * 0.3)
                                _pane(G, [pa, pb, tip], W, n, (0.15, cell, 1.0, 0.0))
                    continue
                if low > SAFE and r < (0.17 if roof else 0.24):
                    kinds["broken"] += 1
                    m = q.mean(0) + rng.normal(0, 0.05, 2)
                    ang = np.sort(rng.uniform(0, 2 * np.pi, 11))
                    hole = np.array([m + np.array([np.cos(x), np.sin(x)]) * rng.uniform(0.07, 0.17) for x in ang])
                    _ring(G, q, hole, W, n, (0.3, cell, 1.0, 0.0))
                    continue
                kinds["whole"] += 1
                _pane(G, q, W, n, (0.12 + 0.7 * rng.random() ** 1.6, cell, 0.0, 1.0))
        meta.append(dict(center=c.round(3).tolist(), n=n.round(4).tolist(), u=uax.round(4).tolist(), v=vax.round(4).tolist(), lo=lo.round(3).tolist(), hi=hi.round(3).tolist(), roof=bool(roof),
                         nx=nx, ny=ny, spring=float(spring), **kinds))
    M.save(os.path.join(WORK, "geo", "extra_windowframes.npz"))
    G.save(os.path.join(WORK, "geo", "extra_windowpanes.npz"))
    json.dump(meta, open(os.path.join(WORK, "geo", "windows.json"), "w"))
    print(len(seen), "windows,", M.n, "frame vertices,", G.n, "pane vertices", {k: sum(m[k] for m in meta) for k in ("whole", "broken", "gone")})


def _pane(G, q, W, n, col):
    q = np.asarray(q)
    v = np.array([W(p) for p in q])
    uv = q * [1, -1]
    t = [(0, i, i + 1) for i in range(1, len(q) - 1)]
    nn = np.cross(v[1] - v[0], v[2] - v[0])
    if np.dot(nn, n) < 0:
        t = [(a, c, b) for a, b, c in t]
    G.add(v, n, uv, t, "pane", col)


def _ring(G, q, hole, W, n, col):
    m = hole.mean(0)
    ang = lambda p: np.arctan2(p[1] - m[1], p[0] - m[0])
    # walk round: every hole segment is joined to the pane's edge in its direction
    def edge_point(a):
        d = np.array([np.cos(a), np.sin(a)])
        best = None
        for i in range(len(q)):
            p, r = q[i], q[(i + 1) % len(q)]
            e = r - p
            den = d[0] * e[1] - d[1] * e[0]
            if abs(den) < 1e-9:
                continue
            t = ((p[0] - m[0]) * e[1] - (p[1] - m[1]) * e[0]) / den
            s = ((p[0] - m[0]) * d[1] - (p[1] - m[1]) * d[0]) / den
            if t > 0 and -1e-6 <= s <= 1 + 1e-6 and (best is None or t < best):
                best = t
        return m + d * (best or 0.1)
    angs = sorted([(ang(p), "h", p) for p in hole] + [(ang(p), "q", p) for p in q], key=lambda x: x[0])
    hs = sorted([(ang(p), p) for p in hole], key=lambda x: x[0])

    def hole_point(a):
        for i in range(len(hs)):
            a0, p0 = hs[i]
            a1, p1 = hs[(i + 1) % len(hs)]
            if i == len(hs) - 1:
                a1 += 2 * np.pi
            for k in (0, 2 * np.pi):
                if a0 <= a + k <= a1:
                    t = (a + k - a0) / max(a1 - a0, 1e-9)
                    return p0 * (1 - t) + p1 * t
        return hs[0][1]
    ring = []
    for a, k, p in angs:
        o = p if k == "q" else edge_point(a)
        i = p if k == "h" else hole_point(a)
        lim = np.linalg.norm(o - m) * 0.92
        d = np.linalg.norm(i - m)
        if d > lim:
            i = m + (i - m) / d * lim
        ring.append((o, i))
    for x in range(len(ring)):
        a, b = ring[x], ring[(x + 1) % len(ring)]
        _pane(G, [a[1], a[0], b[0], b[1]], W, n, col)


if __name__ == "__main__":
    build()
