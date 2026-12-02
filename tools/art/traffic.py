"""Where everybody rides, seen from above: along the outside of ledges and past their ends, up to rails and off them, by copings,
where gaps are landed and between one spot and the next. Floors read it for polish, rubber and worn-out tiles.
Writes work/art/out/traffic.png (8 bits) and traffic.json (its box in metres). .venv/bin/python tools/art/traffic.py"""
import json
import os
import sys

import cv2
import numpy as np
import scipy.ndimage as ndi

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from world import LEVEL, WORK

STEP = 0.2


class Plan:
    def __init__(self, lo, hi, step=STEP):
        self.lo, self.step = np.array(lo, float), step
        self.n = np.ceil((np.array(hi, float) - lo) / step).astype(int) + 1            # x, z
        self.f = np.zeros((self.n[1], self.n[0]), np.float32)

    def line(self, p, width, v):
        """A soft band along points (x, z)."""
        p = np.asarray(p, float)
        if len(p) < 2:
            return
        one = np.zeros_like(self.f)
        q = np.round((p - self.lo) / self.step * 16).astype(np.int32)
        cv2.polylines(one, [q], False, 1.0, max(1, int(round(width / self.step))), cv2.LINE_AA, 4)
        self.f = np.maximum(self.f, one * v)

    def at(self, x, z):
        i = np.clip(np.round((np.array([x, z]) - self.lo) / self.step).astype(int), 0, self.n - 1)
        return float(self.f[i[1], i[0]])


def outward(e):
    p = np.array(e["pts"], float)
    o = np.array(e["outs"], float) if "outs" in e else np.repeat(np.array(e["out"], float)[None], len(p), 0)
    return p, o


def lay(plan, edges, meta, rng):
    for e in edges:
        p, o = outward(e)
        if len(p) < 2:
            continue
        a, b = p[:, [0, 2]], o[:, [0, 2]]
        d0, d1 = a[0] - a[1], a[-1] - a[-2]
        d0, d1 = d0 / max(np.linalg.norm(d0), 1e-6), d1 / max(np.linalg.norm(d1), 1e-6)
        busy = rng.uniform(0.6, 1.0)
        if e["kind"] == "rail":
            for c, d in ((a[0], d0), (a[-1], d1)):
                s = np.array([-d[1], d[0]]) * rng.normal(0, 0.25)
                plan.line([c + d * 0.1, c + d * 3.6 + s], 0.9, 0.9 * busy)
        elif e["kind"] == "ledge":
            q = a + b * 0.55
            if not e.get("closed"):
                q = np.vstack([q[0] + d0 * rng.uniform(2.0, 4.0) + b[0] * rng.uniform(0.2, 0.9), q, q[-1] + d1 * rng.uniform(2.0, 4.0) + b[-1] * rng.uniform(0.2, 0.9)])
            plan.line(q, 0.9, 0.95 * busy)
        elif e["kind"] == "coping":
            plan.line(a + b * 0.9, 1.6, 0.8 * busy)
            plan.line(a - b * 0.6, 0.9, 0.6 * busy)
        else:
            plan.line(a + b * 0.3, 1.1, 0.5 * busy)
    for s in meta.get("spawns", []):
        c, d = np.array(s["pos"])[[0, 2]], np.array(s["dir"])[[0, 2]]
        plan.line([c - d * 1.0, c + d * 7.0], 1.2, 0.6)
    for g in meta.get("gaps", []):
        if "from_box" not in g or "to_box" not in g:
            continue
        f, t = (np.mean(np.array(g[k]), axis=0)[[0, 2]] for k in ("from_box", "to_box"))
        d = (t - f) / max(np.linalg.norm(t - f), 1e-6)
        plan.line([f - d * 2.5, f], 1.3, 0.8)
        plan.line([t - d * 0.6, t + d * 2.8], 1.3, 0.9)
    sp = [(np.array(s["pos"])[[0, 2]], s["zone"], s["pos"][1]) for s in meta.get("spots", [])]
    for i, (c, z, y) in enumerate(sp):
        near = sorted((np.linalg.norm(c - c2), j) for j, (c2, z2, y2) in enumerate(sp) if j != i and abs(y2 - y) < 1.2)
        for L, j in near[:2]:
            if 2.0 < L < 24.0:
                m = (c + sp[j][0]) / 2 + rng.normal(0, 0.08, 2) * L
                t = np.linspace(0, 1, 12)[:, None]
                plan.line((1 - t) ** 2 * c + 2 * t * (1 - t) * m + t ** 2 * sp[j][0], 1.0, 0.45)


def ways(V, T, ends, lo, hi, cell=0.4, climb=0.28, near=3, far=48.0, seed=5):
    """The lines people take from one place (x, y, z) to the next: over what can be walked (no more than `climb` up or down to the next cell, 1.9 m of headroom),
    round what stands there and not too close to it. From every place to the `near` nearest ones within `far` metres. Returns [(points (n, 2), metres)]."""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import dijkstra
    from rays import Rays
    R = Rays(V, T)
    p = np.asarray(V, float)[T]
    n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    ny = n[:, 1] / np.maximum(np.linalg.norm(n, axis=1), 1e-12)
    nx, nz = (int(np.ceil((hi[k] - lo[k]) / cell)) for k in (0, 1))
    X, Z = np.meshgrid(lo[0] + (np.arange(nx) + 0.5) * cell, lo[1] + (np.arange(nz) + 0.5) * cell)
    X, Z = X.ravel(), Z.ravel()
    top = np.full(len(X), 60.0)                # from where the next ray down starts
    roof = np.full(len(X), 60.0)               # what is over it
    layers = []                                # (cell, height)
    alive = np.arange(len(X))
    for _ in range(7):
        t, i = R.cast(np.column_stack([X[alive], top[alive], Z[alive]]), (0, -1, 0), 90.0)
        ok = i >= 0
        alive, t, i = alive[ok], t[ok], i[ok]
        if not len(alive):
            break
        y = top[alive] - t
        good = (ny[i] > 0.6) & (roof[alive] - y > 1.9)
        layers.append((alive[good], y[good]))
        roof[alive] = y
        top[alive] = y - 0.05
    cells = np.concatenate([a for a, _ in layers])
    y = np.concatenate([b for _, b in layers])
    # neighbours
    order = np.lexsort((y, cells))
    cells, y = cells[order], y[order]
    first = np.searchsorted(cells, np.arange(nx * nz))
    last = np.searchsorted(cells, np.arange(nx * nz), side="right")
    rng = np.random.default_rng(seed)
    noise = ndi.gaussian_filter(rng.normal(0, 1, (nz, nx)), 6.0)
    noise = 1.0 + 0.35 * np.clip(noise / max(noise.std(), 1e-9), -1.5, 1.5) / 1.5
    I, J, D = [], [], []
    deg = np.zeros(len(cells), int)
    most = int((last - first).max())
    for dx, dz in ((1, 0), (0, 1), (1, 1), (1, -1), (-1, 0), (0, -1), (-1, -1), (-1, 1)):
        cx, cz = cells % nx, cells // nx
        k = (cx + dx >= 0) & (cx + dx < nx) & (cz + dz >= 0) & (cz + dz < nz)
        a = np.flatnonzero(k)
        to = (cz[a] + dz) * nx + cx[a] + dx
        for j in range(most):
            q = first[to] + j
            m = (q < last[to])
            u, v = a[m], q[m]
            s = np.abs(y[u] - y[v]) <= climb * (1.0 if dx == 0 or dz == 0 else 1.25)
            u, v = u[s], v[s]
            I.append(u); J.append(v); D.append(np.hypot(dx, dz) * cell * np.ones(len(u)))
            np.add.at(deg, u, 1)
    I, J, D = np.concatenate(I), np.concatenate(J), np.concatenate(D)
    tight = (deg < 8).astype(float)                                         # beside something, or on a step
    cost = 1.0 + 1.6 * tight
    # and a cell away from it
    g = np.zeros((nz, nx))
    np.maximum.at(g.reshape(-1), cells, tight)
    soft = ndi.maximum_filter(g, 3).reshape(-1)[cells]
    cost = (cost + 0.5 * soft) * noise.reshape(-1)[cells]
    G = coo_matrix((D * (cost[I] + cost[J]) / 2, (I, J)), shape=(len(cells), len(cells))).tocsr()
    starts = []
    for e in ends:
        d = np.hypot(X[cells] - e[0], Z[cells] - e[2])
        k = np.flatnonzero((d < 2.0) & (np.abs(y - e[1]) < 1.3) & (deg >= 6))
        starts.append(int(k[np.argmin(d[k] + np.abs(y[k] - e[1]))]) if len(k) else -1)
    out, done = [], set()
    good = [k for k in range(len(ends)) if starts[k] >= 0]
    for k in good:
        dist, pred = dijkstra(G, indices=starts[k], return_predecessors=True, limit=far * 2.2)
        o = sorted((dist[starts[j]], j) for j in good if j != k and np.isfinite(dist[starts[j]]))
        got = 0
        for d, j in o:
            if got >= near:
                break
            path = [starts[j]]
            while path[-1] != starts[k]:
                path.append(int(pred[path[-1]]))
            q = np.column_stack([X[cells[path]], Z[cells[path]]])[::-1]
            L = float(np.linalg.norm(np.diff(q, axis=0), axis=1).sum())
            if L < 4.0:
                continue
            if L > far:
                break
            got += 1
            if (min(k, j), max(k, j)) in done:
                continue
            done.add((min(k, j), max(k, j)))
            r = np.column_stack([ndi.gaussian_filter1d(q[:, c], 2.2, mode="nearest") for c in (0, 1)])
            out.append((r, L))
    return out


def lanes(plan):
    """Down the middle of a slipway, between its bars, where boats went and boards go: from a run-up above it to well past its foot. (By the bars: the iron on "The Slip".)"""
    import coats
    q = coats.boxes().get("The Slip")
    f = os.path.join(WORK, "geo", "world.npz")
    if q is None or not os.path.exists(f):
        return 0
    g = np.load(f)
    slots = json.load(open(os.path.join(WORK, "geo", "world.json")))["slots"]
    v = g["V"][g["T"][g["slot"] == slots.index("iron")]].reshape(-1, 3) if "iron" in slots else np.zeros((0, 3))
    v = v[np.all((v > q[0] - 1.2) & (v < q[1] + 1.2), axis=1)][:, [0, 2]].astype(float)
    if len(v) < 6:
        return 0
    m = v.mean(0)
    ax = np.linalg.svd(v - m, full_matrices=False)[2][0]
    s = (v - m) @ ax
    plan.line([m + ax * (s.min() - 3.5), m + ax * (s.max() + 4.5)], 1.15, 1.0)
    return 1


def walked(plan, meta):
    """The ways between the places one starts from, stairs, rails, pads and gaps: the plainer, the more of them run together."""
    g = np.load(os.path.join(WORK, "geo", "world.npz"))
    ends = [s["pos"] for s in meta.get("spawns", [])] + [s["pos"] for s in meta.get("spots", []) if s["kind"] in ("stairs", "rail", "pad", "gap", "wall", "hubba")]
    lo = np.array(plan.lo)
    hi = lo + plan.n * plan.step
    V = g["V"].astype(float)
    w = ways(V, g["T"], ends, lo, hi)
    u = np.zeros_like(plan.f)
    for p, L in w:
        one = np.zeros_like(plan.f)
        cv2.polylines(one, [np.round((p - plan.lo) / plan.step * 16).astype(np.int32)], False, 1.0, max(1, int(round(1.2 / plan.step))), cv2.LINE_AA, 4)
        u += one
    plan.f = np.maximum(plan.f, np.minimum(u, 1.0) * np.clip(0.30 + 0.16 * u, 0, 0.78))
    print("ways", len(w), "of", len(ends), "places, %.0f m" % sum(L for _, L in w))


def main():
    grids = json.load(open(os.path.join(WORK, "geo", "probes.json")))
    g = next(x for x in grids if x["name"] == "open")
    lo, hi = np.array(g["lo"])[[0, 2]] - 2, np.array(g["hi"])[[0, 2]] + 2
    plan = Plan(lo, hi)
    rng = np.random.default_rng(17)
    meta = json.load(open(os.path.join(LEVEL, "meta.json")))
    lay(plan, json.load(open(os.path.join(LEVEL, "edges.json"))), meta, rng)
    lanes(plan)
    walked(plan, meta)
    f = ndi.gaussian_filter(plan.f, 0.55 / STEP) * 0.6 + ndi.gaussian_filter(plan.f, 0.25 / STEP) * 0.5
    h, w = f.shape
    n = sum(cv2.resize(rng.random((int(h / s) + 2, int(w / s) + 2)).astype(np.float32), (w, h), interpolation=cv2.INTER_CUBIC) * k for s, k in ((4, 0.2), (10, 0.35), (26, 0.45)))
    f = np.clip(f * (0.35 + 1.15 * n), 0, 1)
    os.makedirs(os.path.join(WORK, "out"), exist_ok=True)
    cv2.imwrite(os.path.join(WORK, "out", "traffic.png"), (f * 255 + 0.5).astype(np.uint8))
    json.dump(dict(x=float(lo[0]), z=float(lo[1]), sx=w * STEP, sz=h * STEP), open(os.path.join(WORK, "out", "traffic.json"), "w"))
    print("traffic", f.shape, "mean %.3f, over half %.3f" % (f.mean(), (f > 0.5).mean()))


if __name__ == "__main__":
    main()
