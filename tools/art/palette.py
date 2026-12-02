"""What a still of each district looks like, in numbers: how much of it is bare concrete, how strong its colours are, how far shade and sun stand apart, and
whether one district can be told from the next.

  .venv/bin/python tools/art/palette.py PICTURES [--views tools/art/views_dress.json] [--out FILE.json]

PICTURES is what shots.gd rendered from those views. What lies where in a picture comes from rays into the world the art is built on, not from the picture.
  bare        share of the picture that is concrete with nothing on it: chroma under 9 and a spread of lightness inside an 10 x 10 patch under 2.5 (CIELAB)
  one tone    share of the picture where a square a fifth of its height across shows stone or concrete of one kind, all in the sun or all in the shade, and the spread of
              colour (L, a and b together) from place to place in it is under 2.2: a wall or a floor that is one value
  colour      mean chroma of what lies within 45 m (concrete, steel, brick, whatever it is)
  strong      share of it with a chroma over 20
  sun, shade  mean lightness, a, b of what the sun reaches and what it does not (rays to the sun; trees are not in the way)
  apart       for every pair of districts: half the sum of differences of their (a, b) histograms, 0 the same, 1 nothing in common
"""
import json
import os
import sys

import cv2
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from world import ROOT, WORK

NX, NY = 128, 72
BARE_C, BARE_SD = 9.0, 2.5


def lab(rgb8):
    return cv2.cvtColor(rgb8.astype(np.float32) / 255, cv2.COLOR_RGB2LAB)


def rays_of(v, nx=NX, ny=NY, aspect=16 / 9):
    p, l = np.array(v["pos"], float), np.array(v["look"], float)
    f = l - p
    f /= np.linalg.norm(f)
    r = np.cross(f, [0, 1.0, 0])
    r /= np.linalg.norm(r)
    u = np.cross(r, f)
    t = np.tan(np.radians(v["fov"]) / 2)
    x = ((np.arange(nx) + 0.5) / nx * 2 - 1) * t * aspect
    y = (1 - (np.arange(ny) + 0.5) / ny * 2) * t
    X, Y = np.meshgrid(x, y)
    d = f + X[..., None] * r + Y[..., None] * u
    return np.repeat(p[None], nx * ny, 0), (d / np.linalg.norm(d, axis=-1, keepdims=True)).reshape(-1, 3)


def cells(img, nx=NX, ny=NY):
    """Mean Lab of every cell, and the spread of lightness inside it."""
    im = cv2.resize(img, (nx * 10, ny * 10), interpolation=cv2.INTER_AREA)
    L = lab(im)
    q = L.reshape(ny, 10, nx, 10, 3)
    return q.mean((1, 3)), q[..., 0].std((1, 3))


def one_tone(C, kind, ok, w=15, least=0.85, sd=2.2):
    """Which cells lie in a w x w square of one kind (numbers) whose colour hardly changes from cell to cell. C (ny, nx, 3) Lab; the others (ny, nx)."""
    out = np.zeros(kind.shape, bool)
    for k in np.unique(kind[ok]):
        m = (ok & (kind == k)).astype(float)
        b = lambda a: cv2.boxFilter(a, -1, (w, w), normalize=False, borderType=cv2.BORDER_CONSTANT)
        n = b(m)
        var = sum(b(C[..., j] ** 2 * m) / np.maximum(n, 1) - (b(C[..., j] * m) / np.maximum(n, 1)) ** 2 for j in range(3))
        flat = (n >= least * w * w) & (var < sd * sd)
        # a square that is of one tone counts whole, not only its middle
        out |= (cv2.dilate(flat.astype(np.uint8), np.ones((w, w), np.uint8)) > 0) & (m > 0)
    return out


def measure(s, v, img, sun):
    P, D = rays_of(v)
    t, i = s.R.cast(P, D, 90.0)
    hit = i >= 0
    near = hit & (t < 45)
    slot = np.array([s.slots[k] if k >= 0 else "" for k in s.slot[np.maximum(i, 0)]])
    slot[~hit] = ""
    n = s.N[np.maximum(i, 0)]
    n = np.where((n * D).sum(1, keepdims=True) > 0, -n, n)
    q = P + D * np.where(hit, t, 0)[:, None] + n * 0.02
    facing = (n @ sun) > 0.12
    tb, ib = s.R.cast(q, np.repeat(sun[None], len(q), 0), 160.0)
    lit = near & facing & (ib < 0)
    shade = near & ~(facing & (ib < 0))
    C, sd = cells(img)
    C, sd = C.reshape(-1, 3), sd.reshape(-1)
    ch = np.hypot(C[:, 1], C[:, 2])
    conc = np.array([a.startswith("conc") for a in slot]) & near
    bare = conc & (ch < BARE_C) & (sd < BARE_SD)
    stone = np.array([a.startswith(("conc", "granite", "stone")) for a in slot]) & near
    kind = np.unique(slot, return_inverse=True)[1].reshape(-1) * 2 + lit
    one = one_tone(C.reshape(NY, NX, 3).astype(np.float64), kind.reshape(NY, NX), stone.reshape(NY, NX))
    m = lambda k: [round(float(x), 2) for x in C[k].mean(0)] if k.sum() > 40 else None
    h = np.histogram2d(C[near][:, 1], C[near][:, 2], bins=[np.arange(-40, 61, 5), np.arange(-50, 71, 5)])[0]
    return dict(concrete=float(conc.mean()), bare=float(bare.mean()), one_tone=float(one.mean()), one_tone_shade=float((one.reshape(-1) & shade).mean()), colour=float(ch[near].mean()) if near.any() else 0.0, strong=float((ch[near] > 20).mean()) if near.any() else 0.0,
                sun=m(lit), shade=m(shade), sun_share=float(lit.sum() / max(near.sum(), 1)), dark=float((C[near][:, 0] < 12).mean()) if near.any() else 0.0), h / max(h.sum(), 1)


def main(a):
    from survey import Survey
    views = json.load(open(a[a.index("--views") + 1] if "--views" in a else os.path.join(ROOT, "tools", "art", "views_dress.json")))
    sun = np.array(json.load(open(os.path.join(WORK, "sky", "sky.json")))["dir"])
    s = Survey()
    rows, hist = [], {}
    for v in views:
        f = os.path.join(a[0], v["name"] + ".jpg")
        if not os.path.exists(f):
            continue
        r, h = measure(s, v, cv2.cvtColor(cv2.imread(f), cv2.COLOR_BGR2RGB), sun)
        rows.append(dict(name=v["name"], district=v["district"], **r))
        hist.setdefault(v["district"], []).append(h)
        k = lambda q: "%5.1f %5.1f %5.1f" % tuple(q) if q else "    -     -     -"
        print("%-18s %-10s concrete %4.1f%%  bare %4.1f%%  one tone %4.1f%% (shade %4.1f%%)  colour %4.1f  strong %4.1f%%  dark %4.1f%%  sun %4.1f%% [%s]  shade [%s]" % (v["name"], v["district"], 100 * r["concrete"], 100 * r["bare"], 100 * r["one_tone"], 100 * r["one_tone_shade"], r["colour"], 100 * r["strong"], 100 * r["dark"], 100 * r["sun_share"], k(r["sun"]), k(r["shade"])))
    ds = sorted(hist)
    H = [np.mean(hist[d], 0) for d in ds]
    apart = np.array([[0.5 * np.abs(x - y).sum() for y in H] for x in H])
    print("\napart   " + " ".join("%6s" % d[:6] for d in ds))
    for d, row in zip(ds, apart):
        print("%-8s" % d[:8] + " ".join("%6.2f" % x for x in row))
    off = apart[~np.eye(len(ds), dtype=bool)]
    tot = dict(bare=float(np.mean([r["bare"] for r in rows])), one_tone=float(np.mean([r["one_tone"] for r in rows])), colour=float(np.mean([r["colour"] for r in rows])), strong=float(np.mean([r["strong"] for r in rows])), apart_mean=float(off.mean()), apart_min=float(off.min()),
               sun_L=float(np.mean([r["sun"][0] for r in rows if r["sun"]])), shade_L=float(np.mean([r["shade"][0] for r in rows if r["shade"]])),
               sun_b=float(np.mean([r["sun"][2] for r in rows if r["sun"]])), shade_b=float(np.mean([r["shade"][2] for r in rows if r["shade"]])))
    print("\nall  bare %.1f%%  one tone %.1f%%  colour %.1f  strong %.1f%%  apart mean %.2f least %.2f  sun L %.1f b %.1f  shade L %.1f b %.1f" % (100 * tot["bare"], 100 * tot["one_tone"], tot["colour"], 100 * tot["strong"], tot["apart_mean"], tot["apart_min"], tot["sun_L"], tot["sun_b"], tot["shade_L"], tot["shade_b"]))
    if "--out" in a:
        json.dump(dict(views=rows, districts=ds, apart=apart.tolist(), all=tot), open(a[a.index("--out") + 1], "w"), indent=1)


if __name__ == "__main__":
    main(sys.argv[1:])
