#!/usr/bin/env python3
"""Zoom on part of the body with observed (green) and fitted (red) points.

  zoomview.py NAME FRAMES feet|head|arms|board|all OUT.jpg      FRAMES like 60,62,70-80:2
"""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cv2
import numpy as np
import segio
import skeleton as sk

name, spec, what, out = sys.argv[1:5]
frames = []
for part in spec.split(","):
    if "-" in part:
        lo, hi = part.split("-")
        st = 1
        if ":" in hi:
            hi, st = hi.split(":")
        frames += list(range(int(lo), int(hi) + 1, int(st)))
    else:
        frames.append(int(part))
z = np.load(segio.d(name, "fit.npz"))
ns = z["ns"].tolist()
J = sk.J
SEL = {"feet": ["lank", "rank", "lheel", "rheel", "ltoe", "rtoe"], "head": ["head", "nose", "lear", "rear", "headtop", "neck"],
       "arms": ["lsho", "rsho", "lelb", "relb", "lwri", "rwri", "lhand", "rhand"], "board": ["nose_b", "tail_b", "lank", "rank"], "all": sk.NAMES}[what]
tiles = []
for n in frames:
    if n not in ns:
        continue
    i = ns.index(n)
    im = segio.load_frame(name, n)
    X, f, c = z["X"][i], z["f"][i], z["cxy"]
    uv = np.stack([f * X[:, 0] / X[:, 2] + c[0], f * X[:, 1] / X[:, 2] + c[1]], -1)
    q = uv[[J[s] for s in SEL]]
    lo, hi = q.min(0), q.max(0)
    r = max(hi - lo) * .7 + 6
    cx, cy = (lo + hi) / 2
    sz = 400
    k = sz / (2 * r)
    t = cv2.warpAffine(im, np.array([[k, 0, sz / 2 - cx * k], [0, k, sz / 2 - cy * k]]), (sz, sz), flags=cv2.INTER_CUBIC)
    for nme in sk.NAMES:
        j = J[nme]
        p = tuple(int(v) for v in ((z["obs"][i, j] - (cx, cy)) * k + sz / 2).round())
        u = tuple(int(v) for v in ((uv[j] - (cx, cy)) * k + sz / 2).round())
        if z["conf"][i, j] > .1:
            cv2.circle(t, p, 4, (0, 255, 0) if z["conf"][i, j] > .4 else (0, 140, 0), -1, cv2.LINE_AA)
            cv2.line(t, p, u, (0, 255, 255), 1, cv2.LINE_AA)
        cv2.circle(t, u, 4, (0, 0, 255), 1, cv2.LINE_AA)
        if nme in SEL and what != "all":
            cv2.putText(t, nme, (u[0] + 5, u[1] + 5), 0, .4, (0, 0, 255), 1, cv2.LINE_AA)
    cv2.line(t, tuple(int(v) for v in ((uv[J["nose_b"]] - (cx, cy)) * k + sz / 2)), tuple(int(v) for v in ((uv[J["tail_b"]] - (cx, cy)) * k + sz / 2)), (80, 80, 255), 1, cv2.LINE_AA)
    cv2.putText(t, f"{n} L{int(z['contact'][i, 0])} R{int(z['contact'][i, 1])} roll{int(z['rolling'][i])}", (3, 15), 0, .5, (0, 255, 255), 1, cv2.LINE_AA)
    tiles.append(t)
cols = 4
while len(tiles) % cols:
    tiles.append(np.zeros_like(tiles[0]))
cv2.imwrite(out, np.vstack([np.hstack(tiles[i:i + cols]) for i in range(0, len(tiles), cols)]), [cv2.IMWRITE_JPEG_QUALITY, 85])
