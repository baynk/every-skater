#!/usr/bin/env python3
"""Look at a segment: every k-th frame cropped round the skater, optionally with key points, for reading off events.

  show.py NAME OUT.jpg [--step k] [--from a --to b] [--pts] [--feet] [--cols n] [--size px]
"""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cv2
import numpy as np
import segio


def arg(k, d=None):
    return sys.argv[sys.argv.index(k) + 1] if k in sys.argv else d


def main():
    name, out = sys.argv[1], sys.argv[2]
    step, sz, cols = int(arg("--step", 4)), int(arg("--size", 200)), int(arg("--cols", 8))
    z = np.load(segio.d(name, "fused.npz"))
    ns = z["ns"].tolist()
    a, b = int(arg("--from", ns[0])), int(arg("--to", ns[-1]))
    import fuse
    tiles = []
    for n in [q for q in ns if a <= q <= b][::step]:
        i = ns.index(n)
        im = segio.load_frame(name, n)
        if im is None:
            continue
        x0, y0, x1, y1 = z["box"][i]
        h, w = y1 - y0, x1 - x0
        if "--feet" in sys.argv:
            cx, cy, r = (x0 + x1) / 2, y1 - 0.1 * h, 0.34 * max(h, w)
        else:
            cx, cy, r = (x0 + x1) / 2, (y0 + y1) / 2 + 0.04 * h, 0.56 * max(h, w)
        k = sz / (2 * r)
        t = cv2.warpAffine(im, np.array([[k, 0, sz / 2 - cx * k], [0, k, sz / 2 - cy * k]]), (sz, sz), flags=cv2.INTER_AREA if k < 1 else cv2.INTER_CUBIC)
        if "--pts" in sys.argv:
            fuse.draw2d(t, z["xy"][i], z["conf"][i], z["tips"][i], z["tipc"][i], k, (cx - sz / 2 / k, cy - sz / 2 / k))
        cv2.putText(t, str(n), (3, 13), 0, 0.45, (0, 255, 255), 1, cv2.LINE_AA)
        tiles.append(t)
    while len(tiles) % cols:
        tiles.append(np.zeros_like(tiles[0]))
    cv2.imwrite(out, np.vstack([np.hstack(tiles[i:i + cols]) for i in range(0, len(tiles), cols)]), [cv2.IMWRITE_JPEG_QUALITY, 80])


main()
