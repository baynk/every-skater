#!/usr/bin/env python3
"""How long the landed-score text stays on screen (THPS HUD).

  hud_text.py CLIPDIR [--rect x0,y0,x1,y1 fractions] [--min 20] [--verbose]

After a landing the score under the skater turns saturated blue, stays, counts down and
goes away. This counts pixels of that blue (hue 195-215 deg, bright, saturated) in the score
box for every frame and lists the runs in which the count stays above a third of the run's peak.
Only runs that start from (near) zero are listed. Duplicate use: gold text (score while the
combo is alive) with --gold.
"""
import argparse
import os
import cv2
import numpy as np


def count(im, rect, gold):
    h, w = im.shape[:2]
    c = im[int(rect[1] * h):int(rect[3] * h), int(rect[0] * w):int(rect[2] * w)]
    hsv = cv2.cvtColor(c, cv2.COLOR_BGR2HSV)
    H, S, V = hsv[..., 0].astype(int) * 2, hsv[..., 1], hsv[..., 2]
    m = (H > 40) & (H < 56) & (S > 170) & (V > 200) if gold else (H > 195) & (H < 214) & (S > 170) & (V > 190)
    return int(m.sum())


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("dir")
    ap.add_argument("--rect", default="0.42,0.775,0.58,0.83")
    ap.add_argument("--min", type=int, default=20)
    ap.add_argument("--thr", type=int, default=60)
    ap.add_argument("--gold", action="store_true")
    ap.add_argument("--from", dest="a", type=int, default=0)
    ap.add_argument("--to", dest="b", type=int, default=10 ** 9)
    ap.add_argument("--dump", action="store_true")
    a = ap.parse_args()
    rect = [float(v) for v in a.rect.split(",")]
    files = sorted(f for f in os.listdir(a.dir) if f.endswith(".jpg"))
    N, C = [], []
    for f in files:
        n = int(f[:6])
        if n < a.a or n > a.b:
            continue
        im = cv2.imread(os.path.join(a.dir, f), cv2.IMREAD_REDUCED_COLOR_2 if False else cv2.IMREAD_COLOR)
        N.append(n)
        C.append(count(im, rect, a.gold))
    N, C = np.array(N), np.array(C)
    if a.dump:
        for n, c in zip(N, C):
            print(n, c)
    on = C > a.thr
    runs, i = [], 0
    while i < len(on):
        if on[i]:
            j = i
            gap = 0
            k = i
            while k < len(on) and gap < 6:
                if on[k]:
                    j, gap = k, 0
                else:
                    gap += 1
                k += 1
            runs.append((N[i], N[j], int(C[i:j + 1].max())))
            i = k
        else:
            i += 1
    for r in runs:
        if r[1] - r[0] >= a.min:
            print(f"{os.path.basename(a.dir)} {r[0]}-{r[1]}  {r[1] - r[0] + 1} frames {(r[1] - r[0] + 1) / 59.94:.2f} s  peak {r[2]} px")


if __name__ == "__main__":
    main()
