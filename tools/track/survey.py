#!/usr/bin/env python3
"""Dense labelled survey sheets of a whole clip, frame-accurate by sequential decode.

  survey.py VIDEO OUTPREFIX --start 0 --end 60 --step 0.5 --cols 12 --rows 10 --width 150

Frame numbers are the count of frames decoded from the start of the file (the same
numbering every other script in tools/track uses). Non-square pixels are corrected.
"""
import argparse
import os
import sys
import cv2
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from video import Video  # noqa: E402


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("video")
    ap.add_argument("prefix")
    ap.add_argument("--start", type=float, default=0)
    ap.add_argument("--end", type=float)
    ap.add_argument("--step", type=float, default=0.5)
    ap.add_argument("--every", type=int)
    ap.add_argument("--cols", type=int, default=12)
    ap.add_argument("--rows", type=int, default=10)
    ap.add_argument("--width", type=int, default=150)
    ap.add_argument("--crop", help="x,y,w,h in corrected source pixels")
    ap.add_argument("--quality", type=int, default=80)
    a = ap.parse_args()
    v = Video(a.video)
    fps = v.fps
    end = a.end if a.end is not None else v.nframes / fps
    f0, f1 = int(round(a.start * fps)), min(int(round(end * fps)), v.nframes - 1)
    step = a.every or max(1, int(round(a.step * fps)))
    tiles = []
    page = 0

    def flush():
        nonlocal tiles, page
        if not tiles:
            return
        h, w = tiles[0].shape[:2]
        rows = (len(tiles) + a.cols - 1) // a.cols
        sheet = np.full((rows * h, a.cols * w, 3), 20, np.uint8)
        for i, t in enumerate(tiles):
            r, c = divmod(i, a.cols)
            sheet[r * h:(r + 1) * h, c * w:(c + 1) * w] = t
        out = f"{a.prefix}-{page:02d}.jpg"
        cv2.imwrite(out, sheet, [cv2.IMWRITE_JPEG_QUALITY, a.quality])
        print(out, sheet.shape)
        tiles = []
        page += 1

    for n, im in v.frames(f0, f1, step):
        if a.crop:
            x, y, w, h = [int(float(q)) for q in a.crop.split(",")]
            im = im[y:y + h, x:x + w]
        s = a.width / im.shape[1]
        im = cv2.resize(im, (a.width, int(round(im.shape[0] * s))), interpolation=cv2.INTER_AREA)
        lab = f"{n} {n / fps:.1f}s"
        fs = 0.32 if a.width < 200 else 0.42
        (tw, th), _ = cv2.getTextSize(lab, cv2.FONT_HERSHEY_SIMPLEX, fs, 1)
        cv2.rectangle(im, (0, 0), (tw + 3, th + 4), (0, 0, 0), -1)
        cv2.putText(im, lab, (1, th + 1), cv2.FONT_HERSHEY_SIMPLEX, fs, (255, 255, 255), 1, cv2.LINE_AA)
        tiles.append(im)
        if len(tiles) == a.cols * a.rows:
            flush()
    flush()


if __name__ == "__main__":
    main()
