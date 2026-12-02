"""Stage 4: raw bakes -> the lightmap the game reads (work/art/light/lm_<page>.bin, RGB half floats)."""
import argparse
import json
import os
import sys
import time

import numpy as np
from scipy import ndimage as ndi

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import oidn
import raster
from world import WORK

HERE = os.path.dirname(os.path.abspath(__file__))


def geo():
    g = np.load(os.path.join(WORK, "geo", "world.npz"))
    info = json.load(open(os.path.join(WORK, "geo", "world.json")))
    return g, info


def texels(g, page, res, grow=1.0):
    """Per texel of a page: triangle (or -1), position, shading normal, chart."""
    m = np.flatnonzero(g["tpage"] == page)
    T = g["T"][m]
    uv = g["UV2"][T].astype(np.float64) * res
    idx, a, b, d = raster.paint(uv, res, res, grow * res / 2048.0)
    ok = idx >= 0
    t = T[np.maximum(idx, 0)]
    w = np.dstack([a, b, 1 - a - b]).astype(np.float32)[..., None]
    P = (g["V"][t] * w).sum(2)
    N = (g["N"][t] * w).sum(2)
    N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-6)
    ch = np.where(ok, g["chart"][m][np.maximum(idx, 0)], -1)
    P[~ok] = 0
    N[~ok] = 0
    return dict(ok=ok, P=P, N=N, chart=ch, tri=np.where(ok, m[np.maximum(idx, 0)], -1), dist=d)


def grow_fill(im, ok, rounds=3, chart=None):
    """Average outwards for a few texels, then the nearest of the same chart, then nearest of all for the rest."""
    out, ok2 = raster.fill(im.astype(np.float64), ok, rounds)
    if chart is not None:
        for c, s in enumerate(ndi.find_objects(chart + 1)):
            if s is None:
                continue
            own = chart[s] == c
            bad, src = own & ~ok2[s], own & ok[s]
            if bad.any() and src.any():
                iy, ix = ndi.distance_transform_edt(~src, return_distances=False, return_indices=True)
                o = out[s]
                o[bad] = o[iy[bad], ix[bad]]
                ok2[s] |= bad
    if not ok2.all():
        _, (iy, ix) = ndi.distance_transform_edt(~ok2, return_indices=True)
        out = np.where(ok2[..., None], out, out[iy, ix])
    return out.astype(np.float32)


def covered(open_, cov):
    """Texels that lie under something (a floor under a ramp that stands on it) and those half under it. Their darkness belongs to
    nobody who can be seen, and would bleed out along the foot of the thing."""
    deep = cov & (open_ < 0.10)
    return deep | (cov & (open_ < 0.34) & ndi.binary_dilation(deep, iterations=2, structure=np.ones((3, 3), bool)))


def load(bake, job, p):
    """One page of one bake job (kept in half floats to save disk), None when there is none."""
    f = os.path.join(bake, "%s_%d.npy" % (job, p))
    return np.load(f).astype(np.float32) if os.path.exists(f) else None


def inside(V, cov):
    """Texels inside a solid (nearly all they see are the backs of faces: the floor that runs on inside a hollow post, the part of a wall that
    is in the ground) and those half inside. A thin roof seen from below is a back too, but not all there is to see."""
    deep = cov & (V > 0.6)
    return deep | (cov & (V > 0.2) & ndi.binary_dilation(deep, iterations=2, structure=np.ones((3, 3), bool)))


def unlit(raw, chart, valid):
    """Texels that no light reaches at all while others of their chart beside them have plenty: something stands on them that the two tests above
    do not know (soil, leaves). Nobody should see them; if somebody does, through a join, they must not be black."""
    from zfight import black
    L = raw.reshape(*raw.shape[:2], 3, 3).sum(2) @ np.array([0.2, 0.7, 0.1], np.float32)
    # what is known to be hidden counts as dark, so that an island of black in the middle of it is reached too
    return black(np.where(valid, L, 0), chart, whole=True) & valid


def clean(raw, valid, tx, rng_seed=3):
    """Fill, denoise with normal and chart guides, fill again. The chart guide is grey: a coloured one prints itself on charts of a few texels."""
    own = np.where(tx["ok"], tx["chart"], -1)
    im = grow_fill(raw, valid, chart=own)
    rng = np.random.default_rng(rng_seed)
    col = np.repeat(rng.uniform(0.15, 0.85, (int(tx["chart"].max()) + 2, 1)), 3, 1).astype(np.float32)
    guide = col[tx["chart"]]
    n = tx["N"].astype(np.float32)
    out = oidn.denoise(im, "RT", albedo=guide, normal=n)
    out = np.maximum(out, 0)
    return grow_fill(out, valid, chart=own)


def own_hue(out, raw, chart, valid, width=4, reach=3):
    """The denoiser looks over a chart's border and mixes up the colours of what lies beside it there: near a border light keeps the hue of the samples round it in its own chart
    (its brightness stays the denoiser's)."""
    Y = np.array([0.2, 0.7, 0.1], np.float32)
    near = valid & (rims(chart, valid, width) < width)
    c = np.where(valid, chart, -1)
    tot = np.zeros_like(raw)
    for dy in range(-reach, reach + 1):
        for dx in range(-reach, reach + 1):
            q = np.roll(c, (dy, dx), (0, 1))
            tot += np.roll(raw, (dy, dx), (0, 1)) * ((q == c) & (c >= 0))[..., None]
    y = tot @ Y
    k = near & (y > 1e-5)
    res = out.copy()
    res[k] = tot[k] / y[k][:, None] * (out[k] @ Y)[:, None]
    return res


SMALL = 160                                  # charts with fewer good texels than this are averaged in space, not denoised in the image
NEAR = 6                                     # texels from a border that can lie beside a texel at another (RIM and three and a half steps)
RIM = 2                                      # texels from a chart's border that are evened out with the charts they touch


def rims(chart, ok, width=RIM):
    """Distance in texels (0, 1, .. width) from a texel to the border of its chart; width where it is further in."""
    out = np.full(chart.shape, width, np.int32)
    c = np.where(ok, chart, -1)
    for k in range(width - 1, -1, -1):
        n = 2 * k + 3
        edge = ndi.maximum_filter(c, n, mode="constant", cval=-1) != ndi.minimum_filter(c, n, mode="constant", cval=-1)
        out[edge] = k
    return out


def stitch(pages, step):
    """Seams and small charts: light at a texel near a chart's border is averaged, in space, with whatever lies beside it on the same
    surface, in its own chart or in another; a small chart (too small to denoise) takes all its light so, from the raw samples.
    pages: list of dict(P, N, chart, valid, raw, out) with raw/out (h, w, c). step: metres per texel. Changes out in place."""
    from scipy.spatial import cKDTree
    P, N, VAL = [], [], []
    for i, q in enumerate(pages):
        v = q["valid"]
        n = int(q["chart"].max()) + 1
        size = np.bincount(q["chart"][v], minlength=n)
        q["small"] = v & (size[np.maximum(q["chart"], 0)] < SMALL)
        # only what lies near a border can be beside one (all texels at once were four gigabytes)
        q["rim"] = rims(q["chart"], v, NEAR).astype(np.int8)
        u = v & (q["small"] | (q["rim"] < NEAR))
        P.append(np.asarray(q["P"][u], np.float32)); N.append(np.asarray(q["N"][u], np.float32))
        VAL.append(np.where(q["small"][u][:, None], q["raw"][u], q["out"][u]).astype(np.float32))
    P, N, VAL = np.vstack(P), np.vstack(N), np.vstack(VAL)
    tree = cKDTree(P)
    for i, q in enumerate(pages):
        v = q["valid"]
        rim = np.minimum(q["rim"], RIM).astype(np.int32)
        sel = v & (q["small"] | (rim < RIM))
        j, k = np.nonzero(sel)
        small = q["small"][sel]
        for lo in range(0, len(j), 120000):
            jj, kk, sm = j[lo:lo + 120000], k[lo:lo + 120000], small[lo:lo + 120000]
            p, n = q["P"][jj, kk], q["N"][jj, kk]
            d, t = tree.query(p, k=40, distance_upper_bound=3.2 * step, workers=-1)
            hit = t < len(P)
            t = np.where(hit, t, 0)
            sg = np.where(sm, 1.3, 0.8)[:, None] * step
            w = np.exp(-0.5 * (d / sg) ** 2, where=hit, out=np.zeros_like(d))
            cos = np.clip((N[t] * n[:, None]).sum(2), 0, 1)
            w *= np.where(hit, cos ** 24, 0)
            off = np.abs(((P[t] - p[:, None]) * n[:, None]).sum(2))
            w *= np.exp(-0.5 * (off / (0.25 * step)) ** 2)
            tot = w.sum(1)
            good = tot > 1e-6
            new = (VAL[t] * w[..., None]).sum(1) / np.maximum(tot, 1e-6)[:, None]
            f = np.where(sm, 1.0, 1.0 - rim[jj, kk] / RIM)[:, None] * good[:, None]
            q["out"][jj, kk] = q["out"][jj, kk] * (1 - f) + new * f
    return len(P)


def aside(name, p, a):
    """A page's array as a file that is read where it is wanted (four pages of them in memory were two gigabytes)."""
    f = os.path.join(WORK, "light", "aside_%s_%d.npy" % (name, p))
    np.save(f, a.astype(np.float32))
    return np.load(f, mmap_mode="r+")


def build(bake, pages=None):
    g, info = geo()
    look = json.load(open(os.path.join(HERE, "look.json")))
    os.makedirs(os.path.join(WORK, "light"), exist_ok=True)
    meta = {"pages": info["pages"]}
    todo, share = [], []
    for p in range(info["pages"]):
        if pages and p not in pages:
            continue
        t = time.time()
        A, B, V, M, L = (load(bake, q, p) for q in "ABVML")
        V = V[..., 0]
        cov = np.load(os.path.join(bake, "cov_%d.npy" % p))
        res = A.shape[0]
        tx = texels(g, p, res)
        ins = inside(V, cov)
        share.append((int(ins.sum()), int(cov.sum())))
        valid = cov & ~ins
        if M is not None:
            valid &= ~covered(M[..., 0], cov)
        L = np.zeros_like(A) if L is None else L
        valid &= ~unlit(np.dstack([q[..., :3] for q in (A, B, L)]), np.where(tx["ok"], tx["chart"], -1), valid & tx["ok"])
        own = np.where(tx["ok"], tx["chart"], -1)
        out = np.dstack([clean(q[..., :3], valid, tx) for q in (A, B, L)])
        out[..., 6:9] = own_hue(out[..., 6:9], L[..., :3].astype(np.float32), own, valid & tx["ok"])          # (lamps of two colours in one room)
        raw = np.dstack([q[..., :3] for q in (A, B, L)]).astype(np.float32)
        todo.append(dict(p=p, P=aside("P", p, tx["P"]), N=aside("N", p, tx["N"]), chart=np.where(tx["ok"], tx["chart"], -1).astype(np.int32), valid=valid & tx["ok"], raw=aside("raw", p, raw), out=aside("out", p, out), all=valid))
        del A, B, V, M, L, raw, out, tx
        meta["res"] = res
        print("page %d res %d valid %.0f%% of covered, %.1fs" % (p, res, 100 * valid.sum() / max(cov.sum(), 1), time.time() - t), flush=True)
    meta["inside"] = sum(q[0] for q in share) / max(sum(q[1] for q in share), 1)
    t = time.time()
    n = stitch(todo, 2048 / meta["res"] / 21.5)
    print("stitched %d texels, %.1fs" % (n, time.time() - t), flush=True)
    for q in todo:
        p = q["p"]
        out = grow_fill(q["out"], q["all"], chart=q["chart"])
        a, b, l = out[..., :3], out[..., 3:6], out[..., 6:9]
        np.savez_compressed(os.path.join(WORK, "light", "ab_%d.npz" % p), a=a.astype(np.float16), b=b.astype(np.float16), l=l.astype(np.float16), valid=q["all"])
        lm = combine(a, b, l, look, rooms_of(q["P"], q["N"], q["chart"] >= 0, look))
        lm.astype(np.float16).tofile(os.path.join(WORK, "light", "lm_%d.bin" % p))
    todo.clear()
    for f in os.listdir(os.path.join(WORK, "light")):
        if f.startswith("aside_"):
            os.remove(os.path.join(WORK, "light", f))
    json.dump(meta, open(os.path.join(WORK, "light", "light.json"), "w"))


def rooms(P, N, look):
    """How much of the sky's light, of the sun's bounced light and of the lamps' a place takes: what the glass lets in and how strong the bulbs are is each
    room's own ("rooms" in look.json, the first named wins); 1 out of doors. P places, N normals (a wall's two faces are not in the same room); (..., 3)."""
    k = np.ones(P.shape[:-1] + (3,), np.float32)
    left = np.ones(P.shape[:-1], np.float32)
    q = P + N * 0.6
    for r in look.get("rooms", []):
        lo, hi = np.array(r["lo"], np.float32), np.array(r["hi"], np.float32)
        # over a threshold it goes softly ("soft": over how many metres, along x, y and z)
        t = np.clip((np.minimum(q - lo, hi - q) + 0.6) / np.array(r.get("soft", (1.1, 1.1, 1.1)), np.float32), 0, 1).min(-1)
        t = t * t * (3 - 2 * t) * left
        k += t[..., None] * (np.array([r.get("sky", 1.0), r.get("sun", 1.0), r.get("lamp", 1.0)], np.float32) - 1)
        left = left - t
    return k


def rooms_of(P, N, ok, look):
    """The same for a page of texels; those between the charts take after the nearest."""
    if not look.get("rooms"):
        return None
    k = rooms(P, N, look)
    if not ok.all():
        iy, ix = ndi.distance_transform_edt(~ok, return_distances=False, return_indices=True)
        k = k[iy, ix]
    return k


def combine(a, b, l, look, k=None):
    sky = np.array(look["sky_tint"], np.float32) * look["sky_gain"] * look.get("ambient_gain", 1.0)
    sun = np.array(look["sun_color"], np.float32) * look["sun_energy"] * look["bounce_gain"]
    lamp = np.array(look["lamp_color"], np.float32) * look["lamp_gain"]
    l = bulbs(l, look)
    if k is not None:
        a, b, l = a * k[..., 0:1], b * k[..., 1:2], l * k[..., 2:3]
    return lift(np.clip(a * sky + b * sun + l * lamp, 0, 60), look)


def bulbs(l, look):
    """The lamps' light with less of the colour the bulbs were baked with ("lamp_sat" in look.json: 1 all of it, 0 none), as bright as before."""
    f = look.get("lamp_sat", 1.0)
    if f >= 1.0:
        return l
    y = (l @ np.array([0.2, 0.7, 0.1], l.dtype))[..., None]
    return y + (l - y) * np.asarray(f, l.dtype)


def lift(e, look):
    """A photographer's hand in the shade: light below shade_ref is raised, the more the deeper, as a print is dodged. Colour kept."""
    y = e @ np.array([0.2, 0.7, 0.1], e.dtype)
    k = np.clip((np.maximum(y, 1e-5) / look["shade_ref"]) ** -look["shade_lift"], 1.0, look["shade_max"])
    return e * k[..., None].astype(e.dtype)


def preview(path):
    info = json.load(open(os.path.join(WORK, "light", "light.json")))
    import cv2
    r = info["res"]
    out = []
    for p in range(info["pages"]):
        f = np.fromfile(os.path.join(WORK, "light", "lm_%d.bin" % p), np.float16).reshape(r, r, 3).astype(np.float32)
        v = np.clip(f * 2.2, 0, None)
        v = (v / (1 + v)) ** (1 / 2.2)
        out.append((v[..., ::-1] * 255).astype(np.uint8))
    n = len(out)
    im = np.vstack([np.hstack(out[i:i + 2]) for i in range(0, n, 2)])
    cv2.imwrite(path, im)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--bake", default=os.path.join(WORK, "bake", "lo"))
    ap.add_argument("--pages", type=int, nargs="*")
    a = ap.parse_args()
    build(a.bake, a.pages)
    preview(os.path.join(WORK, "look", "lm.jpg"))
