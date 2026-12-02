#!/usr/bin/env python3
"""Check sheets: source frames next to the exported 3D skeleton redrawn from three sides.

  sheets.py NAME [NAME ...]     research/track/check/NAME.jpg for openly licensed clips, work/track/check/NAME.jpg otherwise
"""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cv2
import numpy as np
import export
import segio
import skeleton as sk
from annot import ANN
from segs import SEGS

J = sk.J


def draw(P, right, up, depth, sz, k, ctr, board=True):
    v = np.full((sz, sz, 3), 32, np.uint8)
    g = ctr @ up
    y = int(sz / 2 + (g) * k)
    if abs(up[1]) > .5:
        cv2.line(v, (0, y), (sz, y), (70, 70, 70), 1)
    segs = []
    for a, b in sk.LIMBS:
        if a == "nose_b" and not board:
            continue
        i, j = J[a], J[b]
        segs.append((((P[i] + P[j]) / 2) @ depth, a, b))
    for _, a, b in sorted(segs):
        p, q = [(int(round(sz / 2 + ((P[J[m]] - ctr) @ right) * k)), int(round(sz / 2 - ((P[J[m]] - ctr) @ up) * k))) for m in (a, b)]
        cv2.line(v, p, q, (0, 0, 0), 4, cv2.LINE_AA)
        cv2.line(v, p, q, sk.limb_colour(a, b), 2, cv2.LINE_AA)
    return v


def crop(name, n, xy, conf, sz, flip=False):
    im = segio.load_frame(name, n)
    ok = conf > .3
    q = xy[ok] if ok.sum() > 3 else xy
    lo, hi = q.min(0), q.max(0)
    r = max(hi - lo) * 0.58 + 8
    cx, cy = (lo + hi) / 2
    k = sz / (2 * r)
    t = cv2.warpAffine(im, np.array([[k, 0, sz / 2 - cx * k], [0, k, sz / 2 - cy * k]]), (sz, sz), flags=cv2.INTER_AREA if k < 1 else cv2.INTER_CUBIC)
    return t


def sheet(name, n=12, sz=150, frames=None):
    L = export.load(name)
    z = np.load(segio.d(name, "fit.npz"))
    ns = L["ns"]
    if frames is None:
        ev = [int(round(v)) for v in L["ann"].get("ev", {}).values()]
        base = [ns[i] for i in np.linspace(0, len(ns) - 1, n).astype(int)]
        frames = sorted(set(base) | {e for e in ev if e in ns})
    frames = frames[:22]
    tiles = []
    for fr in frames:
        i = ns.index(fr)
        src = crop(name, fr, z["obs"][i], z["conf"][i], sz)
        P = L["X"][i]
        ctr = np.array([0, 0.62, 0])
        k = sz / 2.15
        a = draw(P, np.array([1., 0, 0]), np.array([0, 1., 0]), np.array([0, 0, 1.]), sz, k, ctr, not L["noboard"])
        b = draw(P, np.array([0, 0, -1.]), np.array([0, 1., 0]), np.array([1., 0, 0]), sz, k, ctr, not L["noboard"])
        c = draw(P, np.array([1., 0, 0]), np.array([0, 0, -1.]), np.array([0, 1., 0]), sz, k, np.array([0, 0, 0.]), not L["noboard"])
        row = np.hstack([src, a, b, c])
        lab = [e for e, v in L["ann"].get("ev", {}).items() if int(round(v)) == fr]
        cv2.putText(row, f"{fr} " + " ".join(lab), (3, 12), 0, 0.4, (0, 255, 255), 1, cv2.LINE_AA)
        tiles.append(row)
    cols = 2 if len(tiles) > 6 else 1
    while len(tiles) % cols:
        tiles.append(np.zeros_like(tiles[0]))
    m = len(tiles) // cols
    S = np.hstack([np.vstack(tiles[c * m:(c + 1) * m]) for c in range(cols)])
    bar = np.zeros((20, S.shape[1], 3), np.uint8)
    cv2.putText(bar, f"{name}: source | from toe side (travel to the right) | from ahead | from above{'   [mirrored from goofy]' if L['mirrored'] else ''}", (4, 14), 0, 0.45, (255, 255, 255), 1, cv2.LINE_AA)
    S = np.vstack([bar, S])
    out = os.path.join(segio.OUT if SEGS[name]["open"] else os.path.join(segio.ROOT, "work", "track"), "check", name + ".jpg")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    for q in (82, 72, 62, 50, 40):
        cv2.imwrite(out, S, [cv2.IMWRITE_JPEG_QUALITY, q])
        if os.path.getsize(out) < 400_000:
            break
    print(out, S.shape, os.path.getsize(out) // 1000, "KB")


if __name__ == "__main__":
    for nm in sys.argv[1:] or list(ANN):
        if os.path.exists(segio.d(nm, "fit.npz")) and ANN[nm].get("grade") != "reject":
            sheet(nm)
