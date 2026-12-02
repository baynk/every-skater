"""What would flicker or stand black on the screen, looked for in what is drawn and not in what draws it.

.venv/bin/python tools/art/zfight.py            lists (1) faces that look the same way and lie within 2 mm of one another over more than 4 cm2, in the
                                                level as drawn (world.npz) and between it and everything added (extra_*.npz, skin_*.npz),
                                                (2) lightmap texels of drawn surfaces that are darker than 1 % of what lies round them in their chart
.venv/bin/python tools/art/zfight.py --raw      (1) on the level's own meshes, before anything is mended

Independent of doubled.py: that one sorts planes into groups and mends, this one asks every point of every face what lies beside it."""
import argparse
import glob
import json
import os
import sys

import numba as nb
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from world import WORK

STEP = 0.06                                     # metres between the points asked
CELL = 0.5


AT_ONCE = 1500000                              # so many points are asked at one time (all of them at once were four gigabytes)


def pieces(p, A):
    """(point, triangle, area it stands for): about STEP apart, inside every triangle; in pieces of AT_ONCE points."""
    e = np.maximum(np.maximum(np.linalg.norm(p[:, 1] - p[:, 0], axis=1), np.linalg.norm(p[:, 2] - p[:, 0], axis=1)), np.linalg.norm(p[:, 2] - p[:, 1], axis=1))
    k = np.clip(np.ceil(e / STEP), 2, 400).astype(int)
    P, I, W, n_ = [], [], [], 0
    for n in np.unique(k):
        t = np.flatnonzero(k == n)
        i, j = np.meshgrid(np.arange(n), np.arange(n), indexing="ij")
        m = i + j < n
        a, b = (i[m] + 1 / 3) / n, (j[m] + 1 / 3) / n
        for s in np.array_split(t, max(1, int(np.ceil(len(t) * len(a) / AT_ONCE)))):
            if n_ and n_ + len(s) * len(a) > AT_ONCE:
                yield np.vstack(P), np.concatenate(I), np.concatenate(W)
                P, I, W, n_ = [], [], [], 0
            P.append((p[s, 0][:, None] + a[None, :, None] * (p[s, 1] - p[s, 0])[:, None] + b[None, :, None] * (p[s, 2] - p[s, 0])[:, None]).reshape(-1, 3))
            I.append(np.repeat(s, len(a)))
            W.append(np.repeat(A[s] / len(a), len(a)))
            n_ += len(s) * len(a)
    if n_:
        yield np.vstack(P), np.concatenate(I), np.concatenate(W)


def points(p, A):
    """All of them."""
    q = list(pieces(p, A))
    return tuple(np.concatenate([x[k] for x in q]) for k in range(3))


@nb.njit(cache=True)
def _ask(P, I, W, V0, E1, E2, N, start, items, dims, lo, cell, tol, cos, edge, out_t, out_u, out_w, out_g):
    n = 0
    for q in range(P.shape[0]):
        cx, cy, cz = int((P[q, 0] - lo[0]) / cell), int((P[q, 1] - lo[1]) / cell), int((P[q, 2] - lo[2]) / cell)
        c = (cx * dims[1] + cy) * dims[2] + cz
        t = I[q]
        for s in range(start[c], start[c + 1]):
            u = items[s]
            if u <= t:
                continue                                                        # each pair once
            if N[t, 0] * N[u, 0] + N[t, 1] * N[u, 1] + N[t, 2] * N[u, 2] < cos:
                continue
            d0, d1, d2 = P[q, 0] - V0[u, 0], P[q, 1] - V0[u, 1], P[q, 2] - V0[u, 2]
            g = d0 * N[u, 0] + d1 * N[u, 1] + d2 * N[u, 2]
            if abs(g) > tol:
                continue
            a, b, e = 0.0, 0.0, 0.0
            f, h = 0.0, 0.0
            for k in range(3):
                a += E1[u, k] * E1[u, k]
                b += E1[u, k] * E2[u, k]
                e += E2[u, k] * E2[u, k]
            f = d0 * E1[u, 0] + d1 * E1[u, 1] + d2 * E1[u, 2]
            h = d0 * E2[u, 0] + d1 * E2[u, 1] + d2 * E2[u, 2]
            D = a * e - b * b
            if D <= 1e-18:
                continue
            x, y = (f * e - h * b) / D, (h * a - f * b) / D
            # inside, and not just along a shared border
            mx, my, mz = x * np.sqrt(D / e), y * np.sqrt(D / a), (1 - x - y) * np.sqrt(D / max(a + e - 2 * b, 1e-18))
            if mx > edge and my > edge and mz > edge:
                if n < out_t.shape[0]:
                    out_t[n], out_u[n], out_w[n], out_g[n] = t, u, W[q], abs(g)
                n += 1
    return n


def pairs(V, T, tol=0.002, min_area=4e-4, cos=0.9998, edge=0.001, other=None):
    """[{a, b, area, gap, at}] of triangles that look the same way and lie in one another. `other`: group per triangle, only pairs of two groups."""
    p = V[T].astype(np.float64)
    n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    A = np.linalg.norm(n, axis=1) / 2
    use = np.flatnonzero(A > 1e-6)
    p, A = p[use], A[use]
    n = n[use] / (2 * A)[:, None]
    lo, hi = p.min((0, 1)) - 0.01, p.max((0, 1)) + 0.01
    dims = (np.ceil((hi - lo) / CELL).astype(np.int64) + 1)
    # every triangle into the cells its box touches, roomy by the tolerance
    b0, b1 = ((p.min(1) - tol - lo) / CELL).astype(np.int64), ((p.max(1) + tol - lo) / CELL).astype(np.int64)
    b0, b1 = np.clip(b0, 0, dims - 1), np.clip(b1, 0, dims - 1)
    cells, tris = [], []
    span = (b1 - b0 + 1)
    num = span.prod(1)
    one = np.flatnonzero(num == 1)
    cells.append((b0[one, 0] * dims[1] + b0[one, 1]) * dims[2] + b0[one, 2])
    tris.append(one)
    for t in np.flatnonzero(num > 1):
        x, y, z = (np.arange(b0[t, k], b1[t, k] + 1) for k in range(3))
        g = np.stack(np.meshgrid(x, y, z, indexing="ij"), -1).reshape(-1, 3)
        if len(g) > 8:                                                          # only cells the plane runs through
            c = lo + (g + 0.5) * CELL
            g = g[np.abs((c - p[t, 0]) @ n[t]) <= CELL * 0.87 + tol]
        cells.append((g[:, 0] * dims[1] + g[:, 1]) * dims[2] + g[:, 2])
        tris.append(np.full(len(g), t))
    cells, tris = np.concatenate(cells), np.concatenate(tris)
    order = np.argsort(cells, kind="stable")
    cells, tris = cells[order], tris[order]
    start = np.searchsorted(cells, np.arange(dims.prod() + 1))
    cap = 4000000
    ot, ou, ow, og = np.zeros(cap, np.int64), np.zeros(cap, np.int64), np.zeros(cap), np.zeros(cap)
    m, V0, E1, E2, start, tris = 0, p[:, 0].copy(), p[:, 1] - p[:, 0], p[:, 2] - p[:, 0], start.astype(np.int64), tris.astype(np.int64)
    for P, I, W in pieces(p, A):
        m += _ask(P, I.astype(np.int64), W, V0, E1, E2, n, start, tris, dims, lo, CELL, tol, cos, edge, ot[m:], ou[m:], ow[m:], og[m:])
        if m >= cap:
            m = cap
            break
    if not m:
        return []
    key = ot[:m] * len(p) + ou[:m]
    k, inv = np.unique(key, return_inverse=True)
    inv = inv.reshape(-1)
    area = np.bincount(inv, ow[:m])
    gap = np.full(len(k), 1.0)
    np.minimum.at(gap, inv, og[:m])
    out = []
    for i in np.flatnonzero(area > min_area):
        a, b = int(use[k[i] // len(p)]), int(use[k[i] % len(p)])
        if other is not None and other[a] == other[b]:
            continue
        small = a if A[k[i] // len(p)] < A[k[i] % len(p)] else b
        out.append(dict(a=a, b=b, area=float(area[i]), gap=float(gap[i]), at=V[T[small]].mean(0).round(3).tolist()))
    # a pair is asked from its first triangle only: what that one cannot have more of than its own area
    return sorted(out, key=lambda q: -q["area"])


def leftover(V, T, use=None, tol=0.0018):
    """Triangles to sink so that nothing of more than 4 cm2 lies in the plane of something else: the smaller of every two."""
    t = np.arange(len(T)) if use is None else np.flatnonzero(use)
    p = V[T]
    A = np.linalg.norm(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]), axis=1) / 2
    low = set()
    for q in pairs(V, T[t], tol):
        a, b = int(t[q["a"]]), int(t[q["b"]])
        if a not in low and b not in low:
            low.add(a if A[a] < A[b] else b)
    return np.array(sorted(low), int)


def beside(p, q, h=0.25):
    """Which of the triangles p (n, 3, 3) have a box that comes near the box of one of the triangles q: a grid of cells h and its running sums."""
    lo, hi = q.min((0, 1)) - 2 * h, q.max((0, 1)) + 2 * h
    n = np.ceil((hi - lo) / h).astype(int) + 1
    g = np.zeros(n + 1, np.int32)
    a, b = ((q.min(1) - 0.01 - lo) / h).astype(int), ((q.max(1) + 0.01 - lo) / h).astype(int) + 1
    for (x0, y0, z0), (x1, y1, z1) in zip(a, b):
        g[x0 + 1:x1 + 1, y0 + 1:y1 + 1, z0 + 1:z1 + 1] = 1
    for k in range(3):
        g = np.cumsum(g, axis=k, dtype=np.int32)
    a = np.clip(np.floor((p.min(1) - lo) / h).astype(int), 0, n)
    b = np.clip(np.floor((p.max(1) - lo) / h).astype(int) + 1, 0, n)
    s = 0
    for i in range(8):
        k = [(b if i >> j & 1 else a)[:, j] for j in range(3)]
        s = s + (1 if bin(i).count("1") % 2 else -1) * g[k[0], k[1], k[2]]
    return (s > 0) & (b > a).all(1)


def settle(e, level, by, tol=0.0004):
    """Added triangles that lie in the plane of the level move by `by` along their normal (a solid's face goes back behind the wall it is flush with,
    a film of wear comes off what it lies on), on vertices of their own. Returns how many."""
    V = np.vstack([level["V"], e["V"]])
    T = np.vstack([level["T"], e["T"] + len(level["V"])])
    G = np.repeat([0, 1], [len(level["T"]), len(e["T"])])
    # only the level's triangles near it have to be asked
    near = np.concatenate([beside(level["V"][level["T"]], e["V"][e["T"]]), np.ones(len(e["T"]), bool)])
    k = np.flatnonzero(near)
    hit = set()
    for q in pairs(V, T[k], tol, min_area=1e-4, other=G[k]):
        for s in (k[q["a"]], k[q["b"]]):
            if s >= len(level["T"]):
                hit.add(int(s) - len(level["T"]))
    low = np.array(sorted(hit), int)
    if not len(low):
        return 0
    p = e["V"][e["T"][low]]
    n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    n /= np.linalg.norm(n, axis=1)[:, None]
    f, base, nv = e["T"][low].ravel(), len(e["V"]), len(e["V"])
    for key in list(e):
        if key != "T" and getattr(e[key], "shape", None) and e[key].shape[0] == nv and key not in ("slot", "slots"):
            e[key] = np.concatenate([e[key], e[key][f]])
    e["V"] = e["V"].copy()
    e["V"][base:] += np.repeat(n, 3, axis=0) * by
    e["T"] = e["T"].copy()
    e["T"][low] = base + np.arange(len(f)).reshape(-1, 3)
    return len(low)


def settle_all(names=None):
    """What dress.py and wear.py wrote, settled (run after both, once; names: only these, after one of them has been written again)."""
    geo = os.path.join(WORK, "geo")
    z = np.load(os.path.join(geo, "world.npz"))
    level = dict(V=z["V"].astype(np.float64), T=z["T"])
    for name, by in (("extra_dress", -0.002), ("skin_dress", 0.0015), ("skin_wear", 0.0015)):
        if names and name not in names:
            continue
        f = os.path.join(geo, name + ".npz")
        q = np.load(f)
        e = {k: q[k] for k in q.files}
        was = e["V"].dtype
        e["V"] = e["V"].astype(np.float64)
        n = settle(e, level, by)
        e["V"] = e["V"].astype(was)
        if n:
            np.savez(f, **e)
        print("%s: %d triangles moved %.1f mm off the level's planes" % (name, n, by * 1000), flush=True)


def black(L, chart, share=0.01, win=15, whole=False):
    """Texels darker than `share` of the mean of the lit texels of their own chart round them; with `whole` also what hangs together with them and
    is as dark, however far it is from the light."""
    from scipy import ndimage as ndi
    out = np.zeros(L.shape, bool)
    used = chart >= 0
    dark = used & (L < np.percentile(L[used], 90) * share * 4 if used.any() else False)
    lab, n = ndi.label(dark)
    if not n:
        return out
    r = win // 2
    for s in ndi.find_objects(lab):
        y0, y1, x0, x1 = max(s[0].start - r, 0), s[0].stop + r, max(s[1].start - r, 0), s[1].stop + r
        l, c, d = L[y0:y1, x0:x1], chart[y0:y1, x0:x1], dark[y0:y1, x0:x1]
        for k in np.unique(c[d]):
            m = (c == k) & ~d
            q = (c == k) & d
            if m.sum() < 12:
                continue                                                        # nothing lit in this chart near here
            near = ndi.uniform_filter(np.where(m, l, 0).astype(np.float32), win) / np.maximum(ndi.uniform_filter(m.astype(np.float32), win), 1e-4)
            f = q & (l < share * near) & (ndi.uniform_filter(m.astype(np.float32), win) > 0.02)
            if whole and f.any():
                parts, _ = ndi.label(q)
                f = np.isin(parts, np.unique(parts[f])) & (l < share * near[f].mean())
            out[y0:y1, x0:x1] |= f
    return out


def report(rows, name, V=None, n=25):
    tot = sum(q["area"] for q in rows)
    print("%s: %d pairs, %.3f m2" % (name, len(rows), tot), flush=True)
    for q in rows[:n]:
        print("   %.4f m2  gap %.2f mm  at %s  %s" % (q["area"], q["gap"] * 1000, q["at"], q.get("what", "")), flush=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--raw", action="store_true")
    ap.add_argument("--settle", action="store_true", help="part of the pipeline: after dress and wear")
    ap.add_argument("--names", help="with --settle: only these, e.g. skin_wear")
    ap.add_argument("--tol", type=float, default=0.0018)
    ap.add_argument("--only", default="level,added,black")
    ap.add_argument("--json")
    a = ap.parse_args()
    res = {}
    if a.settle:
        settle_all(a.names.split(",") if a.names else None)
        return
    if a.raw:
        from world import World
        w = World.load()
        rows = pairs(w.V, w.T, a.tol)
        for q in rows:
            q["what"] = "%s/%s over %s/%s" % (w.slots[w.slot[q["a"]]], w.zones[w.zone[q["a"]]], w.slots[w.slot[q["b"]]], w.zones[w.zone[q["b"]]])
        report(rows, "level as it comes")
        return
    geo = os.path.join(WORK, "geo")
    z = np.load(os.path.join(geo, "world.npz"))
    info = json.load(open(os.path.join(geo, "world.json")))
    if "level" in a.only:
        rows = pairs(z["V"], z["T"], a.tol)
        for q in rows:
            q["what"] = "%s/%s over %s/%s" % (info["slots"][z["slot"][q["a"]]], info["zones"][z["zone"][q["a"]]], info["slots"][z["slot"][q["b"]]], info["zones"][z["zone"][q["b"]]])
        report(rows, "level as drawn")
        res["level"] = rows
    if "added" in a.only:
        res["added"] = added(z, geo, a.tol)
    if "black" in a.only:
        res["black"] = dark()
    if a.json:
        json.dump(res, open(a.json, "w"), indent=1)


def added(z, geo, tol):
    """Everything put on the level (leaves of trees and ivy left out: they may well lie in one another; so is the land outside)."""
    lo, hi = np.array([-56.0, -4.0, -66.0]), np.array([86.0, 20.0, 40.0])      # roughly where people are: said once, here, for a check and nothing else
    p = z["V"][z["T"]]
    inside = ((p.max(1) > lo) & (p.min(1) < hi)).all(1) & (np.ptp(p, axis=1).max(1) < 120)
    Vs, Ts, G, names, off = [z["V"]], [z["T"][inside]], [np.zeros(int(inside.sum()), int)], ["level"], len(z["V"])
    for f in sorted(glob.glob(os.path.join(geo, "extra_*.npz")) + glob.glob(os.path.join(geo, "skin_*.npz"))):
        if os.path.basename(f)[:-4] in ("extra_trees", "skin_ivynear", "skin_ivyfar", "skin_ivystem", "skin_river", "skin_land", "skin_far"):
            continue
        e = np.load(f)
        if "V" not in e.files or not len(e["T"]):
            continue
        # only what lies in the place itself: land and far hills reach for miles
        p = e["V"][e["T"]]
        t = e["T"][((p.max(1) > lo) & (p.min(1) < hi)).all(1) & (np.ptp(p, axis=1).max(1) < 40)]
        Vs.append(e["V"]); Ts.append(t + off); G.append(np.full(len(t), len(names))); names.append(os.path.basename(f)[:-4])
        off += len(e["V"])
    V, T, G = np.vstack(Vs), np.vstack(Ts), np.concatenate(G)
    rows = pairs(V, T, tol, other=G)
    for q in rows:
        q["what"] = "%s over %s" % (names[G[q["a"]]], names[G[q["b"]]])
    report(rows, "added things against the level and each other")
    return rows


def dark():
    import light
    from scipy import ndimage as ndi
    g, gi = light.geo()
    meta = json.load(open(os.path.join(WORK, "light", "light.json")))
    out = []
    for p in range(meta["pages"]):
        r = meta["res"]
        lm = np.fromfile(os.path.join(WORK, "light", "lm_%d.bin" % p), np.float16).reshape(r, r, 3).astype(np.float32)
        L = lm @ np.array([0.2, 0.7, 0.1], np.float32)
        tx = light.texels(g, p, r)
        ok = tx["ok"]
        b = black(L, np.where(ok, tx["chart"], -1))
        lab, n = ndi.label(b)
        for k, s in enumerate(ndi.find_objects(lab)):
            m = lab[s] == k + 1
            j, i = np.argwhere(m)[0] + [s[0].start, s[1].start]
            out.append(dict(page=p, texels=int(m.sum()), at=tx["P"][j, i].round(3).tolist()))
        print("page %d: %d of %d texels below 1 %% of their neighbours, darkest drawn texel %.5f" % (p, int(b.sum()), int(ok.sum()), float(L[ok].min())), flush=True)
    for q in sorted(out, key=lambda q: -q["texels"])[:20]:
        print("   ", q)
    return out


if __name__ == "__main__":
    main()
