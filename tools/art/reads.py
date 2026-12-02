"""Does the rider read against what lies behind him? From the pictures ingame_shots.py --pairs takes: NAME_him.png (him without his shadow) and
NAME_bare.png (the same picture without him). What differs is him; along his outline his colour is compared with the colour of the place just there
(CIE 1976 difference in L*a*b*, L* being lightness 0-100).

.venv/bin/python tools/art/reads.py DIR [--json OUT.json]
Columns: lightness of the place along his outline and of his body, median difference along the outline, share of the outline that differs by less than 8
(hard to tell apart), the same for the lower half (trousers, shoes, board), and the lightness of the ground within a metre of his feet."""
import glob
import json
import os
import sys

import cv2
import numpy as np


def lab(im):
    return cv2.cvtColor(im.astype(np.float32) / 255.0, cv2.COLOR_BGR2LAB)


def measure(him, bare, core=10.0, thresh=2.0):
    a, b = lab(him), lab(bare)
    d = cv2.GaussianBlur(np.linalg.norm(a - b, axis=2), (0, 0), 1.2)
    # him: the largest piece that clearly differs and what is near it; then, close by, also what hardly differs
    m = cv2.morphologyEx((d > core).astype(np.uint8), cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8))
    n, lb, st, _ = cv2.connectedComponentsWithStats(m)
    if n < 2:
        return None
    box = st[1 + int(np.argmax(st[1:, 4]))]
    x0, y0, x1, y1 = box[0] - 40, box[1] - 40, box[0] + box[2] + 40, box[1] + box[3] + 110
    m = cv2.morphologyEx((d > thresh).astype(np.uint8), cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
    m[:max(y0, 0)] = 0
    m[max(y1, 0):] = 0
    m[:, :max(x0, 0)] = 0
    m[:, max(x1, 0):] = 0
    m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8))
    n, lb, st, _ = cv2.connectedComponentsWithStats(m)
    if n < 2:
        return None
    keep = np.zeros(n, bool)
    keep[1:] = st[1:, 4] > 250
    f = keep[lb].astype(np.uint8)
    # holes are him too
    cs, _ = cv2.findContours(f, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
    f[:] = 0
    cv2.drawContours(f, cs, -1, 1, -1)
    f = cv2.erode(f, np.ones((5, 5), np.uint8))          # the threshold lies that far outside him
    if not f.any():
        return None
    ins = f - cv2.erode(f, np.ones((9, 9), np.uint8))
    yy, xx = np.nonzero(f)
    y0, y1 = yy.min(), yy.max()
    # a little smoothed, inside him only
    k = np.maximum(cv2.blur(f.astype(np.float32), (5, 5)), 1e-3)[..., None]
    A = cv2.blur(a * f[..., None], (5, 5)) / k
    B = cv2.blur(b * f[..., None], (5, 5)) / k
    e = np.linalg.norm(A - B, axis=2)
    ring = ins > 0
    low = ring & (np.arange(him.shape[0])[:, None] > y0 + 0.55 * (y1 - y0))
    # the ground about his feet: a band below and beside the lowest part of him
    h = y1 - y0
    xs = xx[yy > y1 - 0.12 * h]
    gx0, gx1 = max(int(xs.min() - 0.35 * h), 0), min(int(xs.max() + 0.35 * h), him.shape[1])
    g = b[max(int(y1 - 0.10 * h), 0):min(int(y1 + 0.10 * h), him.shape[0]), gx0:gx1, 0]
    return {"place_L": float(np.median(b[ring, 0])), "him_L": float(np.median(a[f > 0, 0])), "diff": float(np.median(e[ring])),
            "weak": float((e[ring] < 8).mean()), "low_diff": float(np.median(e[low])), "low_weak": float((e[low] < 8).mean()), "ground_L": float(np.median(g)),
            "size": int(f.sum())}


if __name__ == "__main__":
    d = sys.argv[1]
    out = {}
    for p in sorted(glob.glob(os.path.join(d, "*_him.png"))):
        n = os.path.basename(p)[:-8]
        r = measure(cv2.imread(p), cv2.imread(p.replace("_him.png", "_bare.png")))
        if r is None:
            print("%-28s not seen" % n)
            continue
        out[n] = r
        print("%-28s place %5.1f  him %5.1f  differ %5.1f  weak %4.0f%%   low: %5.1f %4.0f%%   ground %5.1f   %d px" % (n, r["place_L"], r["him_L"], r["diff"], 100 * r["weak"], r["low_diff"], 100 * r["low_weak"], r["ground_L"], r["size"]))
    if "--json" in sys.argv:
        json.dump(out, open(sys.argv[sys.argv.index("--json") + 1], "w"), indent=1)
