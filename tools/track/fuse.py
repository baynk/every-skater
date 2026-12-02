#!/usr/bin/env python3
"""Turn the many 2D votes into one key point track per joint, lift to relative depth, and find the board tips.

  fuse.py NAME [NAME ...]     writes work/track/seg/NAME/fused.npz and fuse.jpg (a sheet to check)

fused.npz: ns, xy (T, J2, 2), conf (T, J2) for pose2d.J; z (T, 17) MotionBERT relative depth in px (H36M order);
zh (T, J2) RTMW3D depth in px (head and hands); tips (T, 2, 2) board ends, tipc (T, 2) their confidence.
"""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cv2
import numpy as np
import segio
from segs import SEGS
from pose2d import J, JI, H26

SWAPS = [("lkne", "rkne"), ("lank", "rank"), ("lheel", "rheel"), ("lbt", "rbt"), ("lst", "rst")]
ARMS = [("lelb", "relb"), ("lwri", "rwri"), ("lhand", "rhand")]


def wmedian(x, w):
    o = np.argsort(x)
    c = np.cumsum(w[o])
    return x[o][np.searchsorted(c, 0.5 * c[-1])]


def fuse(V, h):
    """V (T, M, J, 3) votes; h (T,) body size in px. Robust weighted mean per joint."""
    T, M, K, _ = V.shape
    xy = np.full((T, K, 2), np.nan)
    cf = np.zeros((T, K))
    for t in range(T):
        for k in range(K):
            v = V[t, :, k]
            ok = v[:, 2] > 0.05
            if not ok.any():
                continue
            p, w = v[ok, :2].astype(float), np.maximum(v[ok, 2].astype(float), .05) ** 2
            m = np.array([wmedian(p[:, 0], w), wmedian(p[:, 1], w)])
            s = 0.012 * h[t]
            for _ in range(6):
                d = np.linalg.norm(p - m, axis=1)
                q = w / (1 + (d / s) ** 2)
                m = (p * q[:, None]).sum(0) / q.sum()
            d = np.linalg.norm(p - m, axis=1)
            xy[t, k] = m
            agree = (w / (1 + (d / (0.03 * h[t])) ** 2)).sum() / w.sum()
            cf[t, k] = np.average(v[ok, 2], weights=w) * agree
    return xy, np.clip(cf * 1.15, 0, 1)


MAX_SWAP = 8


def unswap(xy, cf, h, pairs, pen=0.35):
    """Undo short left/right swaps: choose per frame swapped or not so the limb moves least. Returns flags."""
    T = len(xy)
    L = [JI[a] for a, _ in pairs]
    R = [JI[b] for _, b in pairs]

    def get(t, s):
        return (xy[t, R + L], cf[t, R + L]) if s else (xy[t, L + R], cf[t, L + R])
    C = np.zeros((T, 2))
    B = np.zeros((T, 2), int)
    for t in range(1, T):
        for s in (0, 1):
            x1, c1 = get(t, s)
            best = []
            for q in (0, 1):
                x0, c0 = get(t - 1, q)
                w = np.minimum(c0, c1)
                d = np.linalg.norm(x1 - x0, axis=1) / h[t]
                d = np.where(np.isfinite(d), d, 0)
                best.append(C[t - 1, q] + (w * np.minimum(d, 0.25)).sum() + (0.02 if q != s else 0))
            B[t, s] = int(np.argmin(best))
            C[t, s] = min(best)
    s = int(np.argmin(C[-1]))
    S = np.zeros(T, int)
    for t in range(T - 1, -1, -1):
        S[t] = s
        s = B[t, s]
    if S.mean() > 0.5:
        S = 1 - S
    # only short runs: over a long one the detectors, which look at the whole body, know better than the motion of the legs
    t = 0
    while t < T:
        e = t
        while e < T and S[e] == S[t]:
            e += 1
        if S[t] == 1 and e - t > MAX_SWAP:
            S[t:e] = 0
        t = e
    for t in np.where(S == 1)[0]:
        xy[t, L + R] = xy[t, R + L]
        cf[t, L + R] = cf[t, R + L]
    return S


def h26_array(xy, cf):
    T = len(xy)
    a = np.zeros((T, 26, 3), np.float32)
    for i in range(17):
        a[:, i, :2], a[:, i, 2] = xy[:, i], cf[:, i]
    for n, i in H26.items():
        a[:, i, :2], a[:, i, 2] = xy[:, JI[n]], cf[:, JI[n]]
    # head top and neck come from one model only: fall back on ears and shoulders
    sh = (xy[:, JI["lsho"]] + xy[:, JI["rsho"]]) / 2
    hp = (xy[:, JI["lhip"]] + xy[:, JI["rhip"]]) / 2
    a[:, 19, :2] = hp
    a[:, 19, 2] = np.minimum(cf[:, JI["lhip"]], cf[:, JI["rhip"]])
    b = ~np.isfinite(a[:, 18, 0]) | (a[:, 18, 2] < .2)
    a[b, 18, :2], a[b, 18, 2] = sh[b], .4
    return np.nan_to_num(a)


def lift(a, flip_avg=True):
    import motionbert as mb
    T = len(a)
    outs = []
    pad = 30
    A = np.concatenate([np.repeat(a[:1], pad, 0), a, np.repeat(a[-1:], pad, 0)]) if T < 400 else a
    for nm in ("ft_h36m", "global_lite"):
        outs.append(mb.lift(A, nm))
    o = np.mean(outs, 0)
    return o[pad:pad + T] if T < 400 else o


def board_tips(name, ns):
    """Nose/tail tips in px from the board mask: the far ends along its main axis."""
    import sam
    m = sam.load_masks(name)
    ix = {n: i for i, n in enumerate(m["ns"])}
    x0, y0, w, h = m["region"]
    T = len(ns)
    tips = np.full((T, 2, 2), np.nan)
    c = np.zeros((T, 2))
    el = np.zeros(T)
    area = np.zeros(T)
    for t, n in enumerate(ns):
        if n not in ix:
            continue
        b = m["board"][ix[n]]
        s = m["skater"][ix[n]]
        ys, xs = np.where(b)
        if len(xs) < 12:
            continue
        P = np.stack([xs, ys], 1).astype(float)
        mu = P.mean(0)
        U, S, Vt = np.linalg.svd(P - mu, full_matrices=False)
        ax = Vt[0] if len(xs) < 4000 else Vt[0]
        q = (P - mu) @ ax
        lo, hi = q.min(), q.max()
        L = hi - lo
        el[t] = S[0] / max(S[1], 1e-6)
        area[t] = len(xs)
        sd = cv2.dilate(s.astype(np.uint8), np.ones((5, 5), np.uint8)) > 0
        for k, (e, sel) in enumerate(((lo, q <= lo + max(1.5, 0.03 * L)), (hi, q >= hi - max(1.5, 0.03 * L)))):
            p = P[sel].mean(0)
            tips[t, k] = p + (x0, y0) + (ax * ((e - q[sel].mean())))
            edge = p[0] < 3 or p[1] < 3 or p[0] > w - 4 or p[1] > h - 4
            touch = sd[ys[sel], xs[sel]].mean()
            c[t, k] = 0.05 if edge else 0.85 if touch < 0.15 else 0.35
        if el[t] < 1.6:
            c[t] *= 0.4
    # keep the two ends in the same order through time
    prev = None
    for t in range(T):
        if not np.isfinite(tips[t]).all():
            continue
        if prev is not None:
            d0 = np.linalg.norm(tips[t] - tips[t].mean(0) - (prev - prev.mean(0)), axis=1).sum()
            d1 = np.linalg.norm(tips[t][::-1] - tips[t].mean(0) - (prev - prev.mean(0)), axis=1).sum()
            if d1 < d0:
                tips[t] = tips[t][::-1].copy()
                c[t] = c[t][::-1].copy()
        prev = tips[t]
    return tips, c, el, area


def box_tips(name, ns):
    """Without masks: a board seen side on and level has its ends at the sides of the detector's board box, about a third down
    (the box also holds the wheels). Low confidence; only for boxes much wider than tall."""
    T = len(ns)
    tips, c = np.full((T, 2, 2), np.nan), np.zeros((T, 2))
    bj = segio.d(name, "board.json")
    B = segio.jload(bj) if os.path.exists(bj) else {}
    for t, n in enumerate(ns):
        b = B.get(str(n))
        if not b:
            continue
        x0, y0, x1, y1 = b[:4]
        w, h = x1 - x0, y1 - y0
        if w > 2.3 * h and b[4] > 0.5:
            y = y0 + 0.33 * h
            tips[t] = [[x0 + 0.02 * w, y], [x1 - 0.02 * w, y]]
            c[t] = min(0.4, 0.12 * w / h)
    return tips, c, np.zeros(T), np.zeros(T)


def run(name):
    z = np.load(segio.d(name, "pose_raw.npz"))
    ns = z["ns"].tolist()
    V = z["V"].astype(float)
    box = z["box"]
    h = np.maximum(box[:, 3] - box[:, 1], (box[:, 2] - box[:, 0]))
    from scipy.ndimage import median_filter, gaussian_filter1d
    hs = gaussian_filter1d(median_filter(h, 9, mode="nearest"), 3, mode="nearest") if len(h) > 9 else h
    xy, cf = fuse(V, hs)
    S = [0]
    if SEGS[name]["cam"] != "still" and not SEGS[name].get("noswap"):
        S = unswap(xy, cf, hs, SWAPS)
        Sa = unswap(xy, cf, hs, ARMS) if SEGS[name].get("armswap") else np.zeros(1)   # arms that cross fool this, so only on request
        S = [int(S.sum()), int(Sa.sum())]
    L = lift(h26_array(xy, cf))
    zh = np.nanmedian(z["Z"], axis=1) if z["Z"].shape[1] else np.full(xy.shape[:2], np.nan)
    try:
        tips, tipc, el, area = board_tips(name, ns)
    except FileNotFoundError:
        tips, tipc, el, area = box_tips(name, ns)
    np.savez_compressed(segio.d(name, "fused.npz"), ns=ns, xy=xy, conf=cf, z=L[..., 2], lift=L, zh=zh, tips=tips, tipc=tipc, el=el, area=area, h=hs, box=box)
    sheet(name)
    print(name, len(ns), "swaps undone", S, "mean conf", round(float(cf[:, 5:17].mean()), 2), "tips", int((tipc.min(1) > .3).sum()), flush=True)


EDGES = [("lsho", "rsho"), ("lsho", "lelb"), ("lelb", "lwri"), ("lwri", "lhand"), ("rsho", "relb"), ("relb", "rwri"), ("rwri", "rhand"),
         ("lsho", "lhip"), ("rsho", "rhip"), ("lhip", "rhip"), ("lhip", "lkne"), ("lkne", "lank"), ("lank", "lheel"), ("lank", "lbt"), ("lheel", "lbt"),
         ("rhip", "rkne"), ("rkne", "rank"), ("rank", "rheel"), ("rank", "rbt"), ("rheel", "rbt"), ("nose", "lear"), ("nose", "rear"), ("neck", "headtop")]


def draw2d(im, xy, cf, tips=None, tipc=None, k=1.0, off=(0, 0), thr=.2):
    for a, b in EDGES:
        i, j = JI[a], JI[b]
        if cf[i] > thr and cf[j] > thr:
            c = (40, 150, 255) if a[0] == "l" and b[0] == "l" else (255, 130, 40) if a[0] == "r" and b[0] == "r" else (230, 230, 230)
            if "neck" in (a, b):
                c = (230, 230, 230)
            p, q = [tuple(int(round(v)) for v in (xy[m] - off) * k) for m in (i, j)]
            cv2.line(im, p, q, c, 1, cv2.LINE_AA)
    if tips is not None and np.isfinite(tips).all():
        for e, (p, col) in enumerate(zip(tips, ((0, 0, 255), (255, 0, 255)))):
            q = tuple(int(round(v)) for v in (p - off) * k)
            cv2.circle(im, q, 3 if tipc[e] > .5 else 1, col, -1, cv2.LINE_AA)


def sheet(name, n=36, cols=9, sz=210):
    z = np.load(segio.d(name, "fused.npz"))
    ns = z["ns"].tolist()
    tiles = []
    for i in np.unique(np.linspace(0, len(ns) - 1, n).astype(int)):
        im = segio.load_frame(name, ns[i])
        b = z["box"][i]
        r = max(b[2] - b[0], b[3] - b[1]) * 0.60 + 6
        cx, cy = (b[0] + b[2]) / 2, (b[1] + b[3]) / 2 + 0.06 * r
        k = sz / (2 * r)
        t = cv2.warpAffine(im, np.array([[k, 0, sz / 2 - cx * k], [0, k, sz / 2 - cy * k]]), (sz, sz), flags=cv2.INTER_AREA if k < 1 else cv2.INTER_CUBIC)
        draw2d(t, z["xy"][i], z["conf"][i], z["tips"][i], z["tipc"][i], k, (cx - sz / 2 / k, cy - sz / 2 / k))
        cv2.putText(t, str(ns[i]), (2, 12), 0, 0.4, (0, 255, 255), 1, cv2.LINE_AA)
        tiles.append(t)
    while len(tiles) % cols:
        tiles.append(np.zeros_like(tiles[0]))
    cv2.imwrite(segio.d(name, "fuse.jpg"), np.vstack([np.hstack(tiles[i:i + cols]) for i in range(0, len(tiles), cols)]), [cv2.IMWRITE_JPEG_QUALITY, 82])


if __name__ == "__main__":
    for nm in sys.argv[1:] or list(SEGS):
        if os.path.exists(segio.d(nm, "pose_raw.npz")):
            run(nm)
