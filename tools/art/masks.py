"""Stage 4b: wear masks in lightmap space (work/art/light/mask_<page>.png).

R  openness within 0.45 m (1 = open; grime gathers where it is low)
G  convex edges within 7 cm
B  walls: nearness to the top of the face above (runs of water and soot); floors: openness within 2 m (traffic)
A  walls: nearness to the foot of the face (splash, kicks); floors: nearness to something that stands up (dust, leaves)
"""
import argparse
import os
import sys
import time

import cv2
import numba as nb
import numpy as np
from scipy import ndimage as ndi

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from light import covered, geo, grow_fill, inside, load, texels
from world import WORK


@nb.njit(cache=True)
def runs(y, ok, soft, top, bot):
    """Down every column: height of the start and the end of the run of texels it belongs to.
    Where the run goes on into a curve (soft) it has no end there: no foot in the middle of a transition."""
    h, w = y.shape
    for i in range(w):
        j = 0
        while j < h:
            if not ok[j, i]:
                j += 1
                continue
            k = j
            while k + 1 < h and ok[k + 1, i] and abs(y[k + 1, i] - y[k, i]) < 0.6:
                k += 1
            a, b = y[j, i], y[k, i]
            sa = j > 0 and soft[j - 1, i] and abs(y[j - 1, i] - a) < 0.6
            sb = k + 1 < h and soft[k + 1, i] and abs(y[k + 1, i] - b) < 0.6
            hi, lo = (a, b) if a > b else (b, a)
            if (sa if a > b else sb):
                hi = hi + 99.0
            if (sb if a > b else sa):
                lo = lo - 99.0
            for q in range(j, k + 1):
                top[q, i] = hi
                bot[q, i] = lo
            j = k + 1


def flush(tree, N, C, p, n, c, step):
    """True where a texel of another chart lies against this one and faces the same way: a join in one surface, not an arris."""
    d, t = tree.query(p, k=12, distance_upper_bound=1.7 * step, workers=-1)
    hit = t < len(N)
    t = np.where(hit, t, 0)
    return (hit & (C[t] != c[:, None]) & ((N[t] * n[:, None]).sum(2) > 0.85)).any(1)


def build(bake, pages=None):
    from scipy.spatial import cKDTree
    g, info = geo()
    tex, res = {}, np.load(os.path.join(bake, "M_0.npy")).shape[0]
    P, N, C = [], [], []
    for p in range(info["pages"]):
        tex[p] = texels(g, p, res)
        k = tex[p]["ok"]
        P.append(tex[p]["P"][k]); N.append(tex[p]["N"][k]); C.append(tex[p]["chart"][k])
    P, N, C = np.vstack(P), np.vstack(N), np.concatenate(C)
    tree = cKDTree(P)
    for p in range(info["pages"]):
        if pages and p not in pages:
            continue
        t = time.time()
        M, V = load(bake, "M", p), load(bake, "V", p)[..., 0]
        cov = np.load(os.path.join(bake, "cov_%d.npy" % p))
        res = M.shape[0]
        if V.shape[0] != res:
            V = cv2.resize(V, (res, res), interpolation=cv2.INTER_LINEAR)
            cov = cv2.resize(cov.astype(np.uint8), (res, res), interpolation=cv2.INTER_NEAREST) > 0
        tx = tex[p]
        ok = tx["ok"] & cov & ~inside(V, cov) & ~covered(M[..., 0], cov)
        m = grow_fill(M[..., :3], ok)
        # a light blur inside charts only: the AO node is sampled thinly
        m = np.dstack([cv2.medianBlur((np.clip(m[..., k], 0, 1) * 255).astype(np.uint8), 3) for k in range(3)]).astype(np.float32) / 255.0
        wall = ok & (np.abs(tx["N"][..., 1]) < 0.6)
        y = tx["P"][..., 1]
        gx = np.abs(np.gradient(y, axis=1))
        gy = np.abs(np.gradient(y, axis=0))
        top = np.zeros((res, res), np.float32)
        bot = np.zeros((res, res), np.float32)
        soft = ok & (np.abs(tx["N"][..., 1]) >= 0.6) & (np.abs(tx["N"][..., 1]) < 0.985)
        runs(y, wall & (gy >= gx), soft, top, bot)
        t2, b2 = np.zeros((res, res), np.float32), np.zeros((res, res), np.float32)
        runs(np.ascontiguousarray(y.T), np.ascontiguousarray((wall & (gx > gy)).T), np.ascontiguousarray(soft.T), t2, b2)
        sel = wall & (gx > gy)
        top = np.where(sel, t2.T, top)
        bot = np.where(sel, b2.T, bot)
        tall = np.clip((top - bot - 0.7) / 1.6, 0, 1)
        B = np.where(wall, np.exp(-np.maximum(top - y, 0) / 1.1) * tall, m[..., 2])
        A = np.where(wall, np.exp(-np.maximum(y - bot, 0) / 0.30), np.clip(1.0 - m[..., 2], 0, 1))
        edge = np.clip((m[..., 1] - 0.06) * 1.6, 0, 1)
        j, k = np.nonzero(ok & (edge > 0.05))
        fl = flush(tree, N, C, tx["P"][j, k], tx["N"][j, k], tx["chart"][j, k], 2048 / res / 21.5)
        edge[j[fl], k[fl]] = 0
        out = np.dstack([m[..., 0], edge, B, A]).astype(np.float32)
        out = grow_fill(out, ok)
        cv2.imwrite(os.path.join(WORK, "light", "mask_%d.png" % p), (np.clip(out, 0, 1)[..., [2, 1, 0, 3]] * 255 + 0.5).astype(np.uint8))
        print("mask page %d %.1fs open %.2f edge %.3f" % (p, time.time() - t, out[..., 0][ok].mean(), out[..., 1][ok].mean()), flush=True)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--bake", default=os.path.join(WORK, "bake", "lo"))
    ap.add_argument("--pages", type=int, nargs="*")
    a = ap.parse_args()
    build(a.bake, a.pages)
