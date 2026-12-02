"""Fallen leaves: an atlas cut from ambientCG leaf scans, and where the wind has left them.

leaves.py atlas     -> work/art/tex/leaf_atlas.png
leaves.py scatter   -> work/art/out/leaves.bin / leaves.json  (instances by 12 m cell, with the baked light where each one lies)
Density comes from the masks (foot of walls, corners), the trees, and wind noise; nothing is placed by hand.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cv2
import numpy as np
from scipy import ndimage as ndi
from scipy.spatial import cKDTree

from world import LEVEL, ROOT, WORK

SRC = os.path.join(ROOT, "assets_src", "textures")
CELL = 256
# set, how many of its leaves, metres long, colour factor
SETS = [("leaf_atlas_autumn__LeafSet008/LeafSet008", 6, 0.085, (0.95, 0.92, 0.9)), ("leaf_atlas_autumn__LeafSet021/LeafSet021", 5, 0.10, (0.95, 0.85, 0.7)),
        ("leaf_atlas_autumn__LeafSet030/LeafSet030", 3, 0.11, (0.85, 0.85, 0.85)), ("leaf_atlas_autumn__LeafSet027/LeafSet027", 2, 0.10, (0.9, 0.7, 0.55))]


def atlas():
    out = np.zeros((4 * CELL, 4 * CELL, 4), np.float32)
    k, meta, src = 0, [], []
    for stem, n, size, tint in SETS:
        a = cv2.imread(os.path.join(SRC, stem + "_albedo_2k.jpg")).astype(np.float32) / 255
        o = cv2.imread(os.path.join(SRC, stem + "_opacity_2k.jpg"), 0).astype(np.float32) / 255
        lab, m = ndi.label(ndi.binary_closing(o > 0.4, iterations=2))
        ar = ndi.sum(o > 0.4, lab, np.arange(1, m + 1))
        pick = np.argsort(-ar)
        pick = [p + 1 for p in pick if ar[p] > 0.25 * ar[pick[0]]][:n]
        mf = os.path.join(os.path.dirname(os.path.join(SRC, stem)), "manifest.json")
        src.append(dict(id=os.path.basename(stem), page="https://ambientcg.com/view?id=" + os.path.basename(stem), author="ambientCG", licence="CC0 1.0"))
        for p in pick:
            ys, xs = np.nonzero(lab == p)
            c = np.array([xs.mean(), ys.mean()])
            q = np.column_stack([xs, ys]) - c
            w, v = np.linalg.eigh(np.cov(q.T))
            ax = v[:, 1]
            ang = np.degrees(np.arctan2(ax[1], ax[0]))
            L = np.ptp(q @ ax) * 1.06
            W = np.ptp(q @ v[:, 0]) * 1.06
            s = (CELL - 12) / max(L, W)
            M = cv2.getRotationMatrix2D((float(c[0]), float(c[1])), ang - 90, s)
            M[:, 2] += np.array([CELL / 2, CELL / 2]) - c
            solid = (lab == p).astype(np.float32)
            # spread the leaf's colour past its outline before shrinking
            idx = ndi.distance_transform_edt(lab != p, return_distances=False, return_indices=True)
            y0, y1, x0, x1 = max(ys.min() - 60, 0), ys.max() + 60, max(xs.min() - 60, 0), xs.max() + 60
            col = a.copy()
            col[y0:y1, x0:x1] = a[idx[0][y0:y1, x0:x1], idx[1][y0:y1, x0:x1]]
            tile = cv2.warpAffine(col, M, (CELL, CELL), flags=cv2.INTER_AREA if s < 1 else cv2.INTER_CUBIC, borderMode=cv2.BORDER_REPLICATE)
            al = cv2.warpAffine(o * solid, M, (CELL, CELL), flags=cv2.INTER_AREA if s < 1 else cv2.INTER_LINEAR)
            y, x = divmod(k, 4)
            cell = np.dstack([np.clip(tile * np.array(tint)[::-1], 0, 1), al])
            out[y * CELL:(y + 1) * CELL, x * CELL:(x + 1) * CELL] = cell
            meta.append(dict(size=size, aspect=float(min(W / L, 1.0))))
            k += 1
    cv2.imwrite(os.path.join(WORK, "tex", "leaf_atlas.png"), (np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8))
    bg = np.full(out.shape[:2] + (3,), 0.45, np.float32)
    prev = bg * (1 - out[..., 3:]) + out[..., :3] * out[..., 3:]
    cv2.imwrite(os.path.join(WORK, "look", "leaf_atlas.jpg"), (prev * 255).astype(np.uint8))
    p = os.path.join(WORK, "tex", "tex.json")
    t = json.load(open(p))
    t["leaf_atlas"] = dict(tile=1.0, mean=[0.25, 0.14, 0.05], cutout=True, cut=0.45, leaves=meta, **{"from": src})
    json.dump(t, open(p, "w"), indent=1)
    print(k, "leaves")


def vnoise(p, f, seed):
    """Value noise in plan, frequency f per metre."""
    rng = np.random.default_rng(seed)
    g = rng.random((64, 64)).astype(np.float32)
    return ndi.map_coordinates(g, (p * f).T % 64, order=1, mode="wrap")


def buried(P, N, V, T, reach=0.40):
    """Which places have something close above them: the top of a slab under a floor, the ground under a step."""
    import rays
    R = rays.Rays(np.asarray(V, float), T)
    t = R.cast(P + N * 0.004, np.tile([0.0, 1.0, 0.0], (len(P), 1)), np.full(len(P), reach))[0]
    return np.isfinite(t) & (t < reach)


def scatter(seed=9):
    from light import geo, texels
    g, info = geo()
    res = json.load(open(os.path.join(WORK, "light", "light.json")))["res"]
    meta = json.load(open(os.path.join(WORK, "tex", "tex.json")))["leaf_atlas"]["leaves"]
    trees = [t for t in json.load(open(os.path.join(WORK, "geo", "trees.json"))) if t.get("kind", "lime") == "lime"]
    near = np.array([[t["p"][0], t["p"][1], t["p"][2]] for t in trees])
    rooms = [np.array(v["box"], float) for v in json.load(open(os.path.join(LEVEL, "meta.json"))).get("volumes", [])]
    slots = info["slots"]
    soft = {i for i, s in enumerate(slots) if s in ("leaves", "grass", "gravel", "bark", "ivy")}
    rng = np.random.default_rng(seed)
    P, N, E = [], [], []
    for p in range(info["pages"]):
        tx = texels(g, p, res)
        mk = cv2.cvtColor(cv2.imread(os.path.join(WORK, "light", "mask_%d.png" % p), cv2.IMREAD_UNCHANGED), cv2.COLOR_BGRA2RGBA).astype(np.float32) / 255
        if mk.shape[0] != res:
            mk = cv2.resize(mk, (res, res), interpolation=cv2.INTER_AREA)
        lm = np.fromfile(os.path.join(WORK, "light", "lm_%d.bin" % p), np.float16).reshape(res, res, 3).astype(np.float32)
        seen = np.load(os.path.join(WORK, "light", "ab_%d.npz" % p))["valid"]             # not what lies under something else
        ok = tx["ok"] & (tx["N"][..., 1] > 0.90) & seen
        sl = g["slot"][np.maximum(tx["tri"], 0)]
        q = tx["P"][ok]
        n = tx["N"][ok]
        m = mk[ok]
        plan = q[:, [0, 2]]
        wind = 0.55 * vnoise(plan, 0.09, 1) + 0.30 * vnoise(plan, 0.31, 2) + 0.15 * vnoise(plan, 1.1, 3)
        clump = vnoise(plan, 0.8, 4) * 0.5 + vnoise(plan, 2.7, 5) * 0.5
        shelter = np.clip(1 - m[:, 0], 0, 1)                       # within 0.45 m of something that stands up
        wide = np.clip(1 - m[:, 2], 0, 1)                          # within 2 m
        d = 2.2 * np.clip(wind * 2.4 - 0.6, 0, 1.8) * (0.25 + 1.6 * clump ** 2)
        d += 900 * np.clip(shelter - 0.10, 0, 1) ** 1.35 * np.clip(wind * 2.6 - 0.62, 0, 1.3) * (0.3 + clump)
        d += 34 * np.clip(wide - 0.16, 0, 1) ** 1.4 * np.clip(wind * 2.4 - 0.62, 0, 1) * (0.3 + clump)
        kd = cKDTree(plan) if len(plan) else None
        for t, w in zip(near, trees):
            R = 4.6 * min(w["s"], 1.0) / 0.64
            hit = np.array(kd.query_ball_point([t[0], t[2]], 2.4 * R), int) if kd else np.zeros(0, int)
            if not len(hit):
                continue
            r = np.hypot(plan[hit, 0] - t[0], plan[hit, 1] - t[2])
            clump_, wind_ = clump[hit], wind[hit]
            below = (q[hit, 1] < t[1] + 1.5) & (q[hit, 1] > t[1] - 4)
            d[hit] += below * (120.0 if w["near"] else 20.0) * np.exp(-(r / R) ** 2) * (0.10 + 6.5 * clump_ ** 2.2 * wind_)
        isl = np.isin(sl[ok], list(soft))
        d = np.where(isl, d * 2.2 + 9 * clump * wind, d)
        for lo, hi in rooms:
            ins = np.all(q > lo, axis=1) & np.all(q < hi, axis=1)
            d = np.where(ins, d * 0.10 * np.clip(wind * 4 - 1.9, 0, 1.5), d)
        # area of one texel in square metres
        dens = info.get("density", 21.5)
        A = (2048 / res / (dens if np.isscalar(dens) else 21.5)) ** 2
        k = rng.poisson(np.clip(d, 0, 380) * A)
        i = np.repeat(np.arange(len(q)), k)
        s = 1 / 21.5 * 2048 / res
        j = rng.uniform(-0.5, 0.5, (len(i), 2)) * s
        pos = q[i].copy()
        pos[:, 0] += j[:, 0]
        pos[:, 2] += j[:, 1]
        # keep to the plane of the texel
        nn = n[i]
        pos[:, 1] -= (nn[:, 0] * j[:, 0] + nn[:, 2] * j[:, 1]) / nn[:, 1]
        P.append(pos)
        N.append(nn)
        E.append(lm[ok][i])
    P, N, E = np.vstack(P), np.vstack(N), np.vstack(E)
    gone = buried(P, N, g["V"], g["T"]) | (E.max(1) < 0.012)
    print("%d of %d leaves would lie under something" % (gone.sum(), len(P)))
    P, N, E = P[~gone], N[~gone], E[~gone]
    n = len(P)
    kind = rng.choice(len(meta), n, p=np.array([3] * 6 + [2] * 5 + [1.2] * 3 + [0.5] * 2) / (18 + 10 + 3.6 + 1))
    size = np.array([m["size"] for m in meta])[kind] * rng.uniform(0.7, 1.25, n)
    # piles stand a little proud: how many others lie within 8 cm
    t = cKDTree(P)
    cnt = np.array(t.query_ball_point(P, 0.09, return_length=True)) - 1
    lift = np.minimum(cnt, 10) * rng.random(n) * 0.0035 + 0.002
    az = rng.uniform(0, 2 * np.pi, n)
    tilt = rng.normal(0, 0.10, (n, 2)) + (np.minimum(cnt, 8)[:, None] * 0.03) * rng.normal(0, 1, (n, 2))
    up = N + np.column_stack([tilt[:, 0], np.zeros(n), tilt[:, 1]])
    up /= np.linalg.norm(up, axis=1, keepdims=True)
    x = np.column_stack([np.cos(az), np.zeros(n), np.sin(az)])
    x -= up * (x * up).sum(1, keepdims=True)
    x /= np.linalg.norm(x, axis=1, keepdims=True)
    z = np.cross(x, up)
    flip = rng.random(n) < 0.45                                    # pale back up
    curl = rng.uniform(0.3, 1.6, n)
    pos = P + N * lift[:, None]
    B = np.stack([x * size[:, None], up * (size * curl)[:, None], z * size[:, None]], 2)            # columns
    rows = np.concatenate([B, pos[:, :, None]], 2).reshape(n, 12)
    tone = rng.uniform(0.75, 1.2, n) * (0.8 + 0.4 * vnoise(P[:, [0, 2]], 0.5, 8))
    custom = np.column_stack([E, kind + np.where(flip, 16, 0) + np.clip(tone, 0.1, 1.9) / 2.0 * 0.98])
    cell = np.floor(P[:, [0, 2]] / 12).astype(int)
    key = cell[:, 0] * 4096 + cell[:, 1]
    order = np.lexsort((rng.random(n), key))
    buf = np.column_stack([rows, custom])[order].astype(np.float32)
    u, start, count = np.unique(key[order], return_index=True, return_counts=True)
    os.makedirs(os.path.join(WORK, "out"), exist_ok=True)
    buf.tofile(os.path.join(WORK, "out", "leaves.bin"))
    json.dump(dict(cells=[dict(x=int(np.floor(k / 4096 + 0.5)), start=int(s), count=int(c)) for k, s, c in zip(u, start, count)], n=n), open(os.path.join(WORK, "out", "leaves.json"), "w"))
    print(n, "leaves in", len(u), "cells, largest", int(count.max()))


if __name__ == "__main__":
    for k in sys.argv[1:] or ["atlas", "scatter"]:
        globals()[k]()
