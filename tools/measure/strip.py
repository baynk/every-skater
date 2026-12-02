#!/usr/bin/env python3
"""Labelled strips from frames dumped by extract_frames.py.

  strip.py CLIPDIR OUT.jpg --from 1200 --to 1260 --step 2 --cols 8 --width 220 \
           [--crop x,y,w,h]   (fractions of the frame, or pixels if any value > 1)
  strip.py CLIPDIR OUT.jpg --frames 10,20,30
  --grid N draws N equal horizontal/vertical guide lines (for reading pixel positions)
  --px N draws lines every N pixels of the dumped frame, labelled with frame pixel coordinates

Each tile carries its frame number and time, so any reading can be checked.
"""
import argparse
import os
import sys
import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont


def font(size):
    for p in ("/System/Library/Fonts/Menlo.ttc", "/System/Library/Fonts/Helvetica.ttc"):
        try:
            return ImageFont.truetype(p, size)
        except OSError:
            pass
    return ImageFont.load_default()


def load_pts(d):
    t = {}
    p = os.path.join(d, "pts.csv")
    if os.path.exists(p):
        for line in open(p):
            a, b = line.strip().split(",")
            t[int(a)] = float(b)
    return t


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("dir")
    ap.add_argument("out")
    ap.add_argument("--from", dest="a", type=int)
    ap.add_argument("--to", dest="b", type=int)
    ap.add_argument("--step", type=int, default=1)
    ap.add_argument("--frames")
    ap.add_argument("--cols", type=int, default=8)
    ap.add_argument("--width", type=int, default=220)
    ap.add_argument("--crop")
    ap.add_argument("--grid", type=int, default=0)
    ap.add_argument("--px", type=int, default=0)
    ap.add_argument("--fsize", type=int, default=14)
    ap.add_argument("--quality", type=int, default=88)
    ap.add_argument("--gamma", type=float, default=1.0, help=">1 brightens dark footage")
    a = ap.parse_args()
    frames = [int(x) for x in a.frames.split(",")] if a.frames else list(range(a.a, a.b + 1, a.step))
    pts = load_pts(a.dir)
    f = font(a.fsize)
    tiles = []
    for n in frames:
        im = cv2.imread(os.path.join(a.dir, f"{n:06d}.jpg"))
        if im is None:
            print("missing", n, file=sys.stderr)
            continue
        h, w = im.shape[:2]
        ox, oy = 0, 0
        if a.crop:
            x, y, cw, ch = [float(v) for v in a.crop.split(",")]
            if max(x, y, cw, ch) <= 1.0:
                x, cw, y, ch = x * w, cw * w, y * h, ch * h
            ox, oy = int(x), int(y)
            im = im[int(y):int(y + ch), int(x):int(x + cw)]
        if a.gamma != 1.0:
            lut = (255 * (np.arange(256) / 255.0) ** (1.0 / a.gamma)).astype(np.uint8)
            im = cv2.LUT(im, lut)
        h, w = im.shape[:2]
        s = a.width / w
        interp = cv2.INTER_AREA if s < 1 else cv2.INTER_CUBIC
        im = cv2.resize(im, (a.width, int(round(h * s))), interpolation=interp)
        pi = Image.fromarray(cv2.cvtColor(im, cv2.COLOR_BGR2RGB))
        d = ImageDraw.Draw(pi)
        if a.grid:
            for k in range(1, a.grid):
                y = int(pi.height * k / a.grid)
                x = int(pi.width * k / a.grid)
                d.line((0, y, pi.width, y), fill=(255, 255, 0), width=1)
                d.line((x, 0, x, pi.height), fill=(0, 255, 255), width=1)
        if a.px:
            for X in range((ox // a.px + 1) * a.px, ox + w, a.px):
                x = (X - ox) * s
                d.line((x, 0, x, pi.height), fill=(0, 255, 255), width=1)
                d.text((x + 1, pi.height - 12), str(X), fill=(0, 255, 255), font=font(10))
            for Y in range((oy // a.px + 1) * a.px, oy + h, a.px):
                y = (Y - oy) * s
                d.line((0, y, pi.width, y), fill=(255, 255, 0), width=1)
                d.text((1, y + 1), str(Y), fill=(255, 255, 0), font=font(10))
        lab = f"{n}" + (f" {pts[n]:.2f}" if n in pts else "")
        bb = d.textbbox((0, 0), lab, font=f)
        d.rectangle((0, 0, bb[2] + 6, bb[3] + 4), fill=(0, 0, 0))
        d.text((3, 1), lab, fill=(255, 255, 255), font=f)
        tiles.append(pi)
    if not tiles:
        sys.exit("no frames")
    w = max(t.width for t in tiles)
    h = max(t.height for t in tiles)
    rows = (len(tiles) + a.cols - 1) // a.cols
    sheet = Image.new("RGB", (w * a.cols, h * rows), (20, 20, 20))
    for i, t in enumerate(tiles):
        sheet.paste(t, ((i % a.cols) * w, (i // a.cols) * h))
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    sheet.save(a.out, quality=a.quality)
    print(a.out, sheet.size, len(tiles), "tiles")


if __name__ == "__main__":
    main()
