#!/usr/bin/env python3
"""Show frames with a pixel grid so points can be read off by eye.

  gridview.py NAME OUT.jpg FRAME[,FRAME...] [--crop x,y,w,h] [--scale 2] [--grid 50] [--cols 2]
"""
import argparse
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cv2
import numpy as np
import segio

ap = argparse.ArgumentParser()
ap.add_argument("name")
ap.add_argument("out")
ap.add_argument("frames")
ap.add_argument("--crop")
ap.add_argument("--scale", type=float, default=1)
ap.add_argument("--grid", type=int, default=50)
ap.add_argument("--cols", type=int, default=2)
ap.add_argument("--px", type=int, default=380)
ap.add_argument("--zoom", type=float, default=1.0)
a = ap.parse_args()
segio.cache_frames(a.name)
tiles = []
fr = []
for part in a.frames.split(","):
    if "-" in part:
        lo, hi = part.split("-")
        st = 1
        if ":" in hi:
            hi, st = hi.split(":")
        fr += list(range(int(lo), int(hi) + 1, int(st)))
    else:
        fr.append(int(part))
for n in fr:
    im = segio.load_frame(a.name, n)
    if im is None:
        continue
    x0, y0 = 0, 0
    if a.crop == "auto":
        tr = segio.jload(segio.d(a.name, "box.json")) or segio.jload(segio.d(a.name, "track.json"), {})
        b = tr.get(str(n))
        if b:
            h = max(b[3] - b[1], b[2] - b[0])
            x0, y0 = int(max(0, (b[0] + b[2]) / 2 - 0.65 * h)), int(max(0, b[1] - 0.12 * h))
            im = im[y0:int(b[3] + 0.25 * h), x0:int(x0 + 1.3 * h)]
    elif a.crop == "feet":                    # square round the feet and board, 0.8 of the person's height across
        b = (segio.jload(segio.d(a.name, "box.json")) or segio.jload(segio.d(a.name, "track.json"), {})).get(str(n))
        if b:
            h = max(b[3] - b[1], b[2] - b[0])
            r = 0.42 * h * a.zoom
            x0, y0 = int(max(0, (b[0] + b[2]) / 2 - r)), int(max(0, b[3] - 1.35 * r))
            im = im[y0:int(y0 + 2 * r), x0:int(x0 + 2 * r)]
            a.scale = a.px / (2 * r)
            im = np.pad(im, ((0, max(0, int(2 * r) - im.shape[0])), (0, max(0, int(2 * r) - im.shape[1])), (0, 0)))
    elif a.crop:
        x0, y0, w, h = [int(v) for v in a.crop.split(",")]
        im = im[y0:y0 + h, x0:x0 + w]
    if a.crop == "feet":
        im = cv2.resize(im, (a.px, a.px), interpolation=cv2.INTER_CUBIC)
    else:
      im = cv2.resize(im, None, fx=a.scale, fy=a.scale, interpolation=cv2.INTER_CUBIC if a.scale > 1 else cv2.INTER_AREA)
    g = a.grid
    for x in range((x0 // g + 1) * g, x0 + int(im.shape[1] / a.scale) + 1, g):
        X = int((x - x0) * a.scale)
        cv2.line(im, (X, 0), (X, im.shape[0]), (255, 255, 0), 1)
        cv2.putText(im, str(x), (X + 2, 10), 0, 0.35, (0, 255, 255), 1, cv2.LINE_AA)
    for y in range((y0 // g + 1) * g, y0 + int(im.shape[0] / a.scale) + 1, g):
        Y = int((y - y0) * a.scale)
        cv2.line(im, (0, Y), (im.shape[1], Y), (255, 255, 0), 1)
        cv2.putText(im, str(y), (2, Y - 2), 0, 0.35, (0, 255, 255), 1, cv2.LINE_AA)
    cv2.putText(im, f"f{n}", (30, 26), 0, 0.6, (0, 0, 255), 2, cv2.LINE_AA)
    tiles.append(im)
H = max(t.shape[0] for t in tiles)
W = max(t.shape[1] for t in tiles)
tiles = [cv2.copyMakeBorder(t, 0, H - t.shape[0], 0, W - t.shape[1], cv2.BORDER_CONSTANT) for t in tiles]
while len(tiles) % a.cols:
    tiles.append(np.zeros_like(tiles[0]))
sheet = np.vstack([np.hstack(tiles[i:i + a.cols]) for i in range(0, len(tiles), a.cols)])
cv2.imwrite(a.out, sheet, [cv2.IMWRITE_JPEG_QUALITY, 85])
print(a.out, sheet.shape)
