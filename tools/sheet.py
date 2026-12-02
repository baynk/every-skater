#!/usr/bin/env python3
"""Labelled contact sheets from a video, a folder of frames, or a list of images.

  sheet.py VIDEO OUT.jpg --start 12.0 --end 14.0 --every 1 --cols 6 --width 320
  sheet.py VIDEO OUT.jpg --n 30                (evenly spaced over the whole clip)
  sheet.py VIDEO OUT.jpg --times 1.2,1.5,1.8
  sheet.py --images a.png b.png ... --out OUT.jpg
  --crop x,y,w,h   crop in source pixels before scaling (or fractions if <= 1)

Each tile is labelled with the frame number and the time in seconds.
"""
import argparse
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


def tile(img, label, width, fsize):
    h, w = img.shape[:2]
    s = width / w
    im = Image.fromarray(cv2.cvtColor(cv2.resize(img, (width, int(round(h * s))), interpolation=cv2.INTER_AREA), cv2.COLOR_BGR2RGB))
    d = ImageDraw.Draw(im)
    f = font(fsize)
    b = d.textbbox((0, 0), label, font=f)
    d.rectangle((0, 0, b[2] + 8, b[3] + 6), fill=(0, 0, 0))
    d.text((4, 2), label, fill=(255, 255, 255), font=f)
    return im


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("video", nargs="?")
    ap.add_argument("out", nargs="?")
    ap.add_argument("--out", dest="out2")
    ap.add_argument("--images", nargs="*")
    ap.add_argument("--start", type=float, default=0)
    ap.add_argument("--end", type=float)
    ap.add_argument("--every", type=int, default=1, help="take every Nth frame between start and end")
    ap.add_argument("--n", type=int, help="evenly spaced frames")
    ap.add_argument("--times")
    ap.add_argument("--cols", type=int, default=6)
    ap.add_argument("--width", type=int, default=320)
    ap.add_argument("--crop")
    ap.add_argument("--quality", type=int, default=85)
    ap.add_argument("--fsize", type=int, default=16)
    a = ap.parse_args()
    out = a.out2 or a.out or (a.video if a.images else None)
    tiles = []

    def crop(img):
        if not a.crop:
            return img
        h, w = img.shape[:2]
        x, y, cw, ch = [float(v) for v in a.crop.split(",")]
        if max(x, y, cw, ch) <= 1.0:
            x, cw = x * w, cw * w
            y, ch = y * h, ch * h
        return img[int(y):int(y + ch), int(x):int(x + cw)]

    if a.images:
        for p in a.images:
            im = cv2.imread(p)
            if im is None:
                print("cannot read", p, file=sys.stderr)
                continue
            tiles.append(tile(crop(im), p.split("/")[-1], a.width, a.fsize))
    else:
        cap = cv2.VideoCapture(a.video)
        fps = cap.get(cv2.CAP_PROP_FPS) or 30.0
        total = int(cap.get(cv2.CAP_PROP_FRAME_COUNT))
        if a.times:
            frames = [int(round(float(t) * fps)) for t in a.times.split(",")]
        else:
            s = int(round(a.start * fps))
            e = int(round(a.end * fps)) if a.end else total - 1
            e = min(e, total - 1) if total > 0 else e
            if a.n:
                frames = [int(round(v)) for v in np.linspace(s, e, a.n)]
            else:
                frames = list(range(s, e + 1, a.every))
        want = sorted(set(frames))
        # seek near the first frame, then read forward: exact frame numbers even with long GOPs
        got = {}
        if want[-1] - want[0] < 2500:
            pre = max(0, want[0] - 120)
            cap.set(cv2.CAP_PROP_POS_FRAMES, pre)
            i = int(cap.get(cv2.CAP_PROP_POS_FRAMES))
            ws = set(want)
            while i <= want[-1]:
                ok = cap.grab()
                if not ok:
                    break
                if i in ws:
                    ok, im = cap.retrieve()
                    if ok:
                        got[i] = im
                i += 1
        else:
            for f in want:
                cap.set(cv2.CAP_PROP_POS_FRAMES, f)
                ok, im = cap.read()
                if ok:
                    got[f] = im
        for f in want:
            if f in got:
                tiles.append(tile(crop(got[f]), f"f{f} {f / fps:.2f}s", a.width, a.fsize))
    if not tiles:
        sys.exit("no frames")
    w = max(t.width for t in tiles)
    h = max(t.height for t in tiles)
    rows = (len(tiles) + a.cols - 1) // a.cols
    sheet = Image.new("RGB", (w * a.cols, h * rows), (20, 20, 20))
    for i, t in enumerate(tiles):
        sheet.paste(t, ((i % a.cols) * w, (i // a.cols) * h))
    sheet.save(out, quality=a.quality)
    print(out, sheet.size, len(tiles), "tiles")


if __name__ == "__main__":
    main()
