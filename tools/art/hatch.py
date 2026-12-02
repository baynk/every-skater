#!/usr/bin/env python3
"""A pattern in soft shadows: how far each quality of the shadows' filter is from the best one (tools/art/gd/hatch.gd's pictures), where the best one has a soft edge.

    hatch.py DIR        a table, and DIR/crops.png: the same places, four times as large, the differences eight times as strong under them"""
import json
import os
import sys

import cv2
import numpy as np


def grey(p):
    return cv2.cvtColor(cv2.imread(p), cv2.COLOR_BGR2GRAY).astype(np.float32)


def fine(a):
    """What is finer than two or three dots."""
    return a - cv2.GaussianBlur(a, (0, 0), 2.0)


def main(d):
    rows = json.load(open(os.path.join(d, "rows.json")))
    rides, sets = list(dict.fromkeys(q["ride"] for q in rows)), list(dict.fromkeys(q["set"] for q in rows))
    name = lambda r, s, n: os.path.join(d, "%s_%s_%d.png" % (r, s.replace(":", "_"), n))
    best = "ultra" if "ultra" in sets else sets[-1]
    pics = []
    print("%-10s %-12s %8s %10s %10s   finer than 2-3 dots, beside %s (levels of 255): all, where the most differs; the same in all four pictures (stands still on the screen)" % ("ride", "filter", "gpu ms", "rms", "p99", best))
    for r in rides:
        B = np.stack([grey(name(r, best, n)) for n in (60, 61, 62, 63)])
        line, diff = [], []
        for s in sets:
            A = np.stack([grey(name(r, s, n)) for n in (60, 61, 62, 63)])
            D = np.stack([fine(a - b) for a, b in zip(A, B)])
            # where the best one is smooth, and soft: there a pattern is seen
            G = np.stack([cv2.GaussianBlur(b, (0, 0), 3.0) for b in B])
            slope = np.stack([np.hypot(cv2.Sobel(g, cv2.CV_32F, 1, 0), cv2.Sobel(g, cv2.CV_32F, 0, 1)) for g in G])
            soft = (slope > 6.0) & (slope < 60.0) & (np.stack([cv2.GaussianBlur(np.abs(fine(b)), (0, 0), 3.0) for b in B]) < 2.5)
            D = np.where(soft, D, 0.0)
            still = D.mean(0)[soft.all(0)] if soft.all(0).sum() > 100 else np.zeros(1)
            ms = [q["gpu_ms"] for q in rows if q["ride"] == r and q["set"] == s][0]
            print("%-10s %-12s %8.2f %10.2f %10.2f   still %.2f" % (r, s, ms, np.sqrt((D[soft] ** 2).mean()), np.quantile(np.abs(D[soft]), 0.99), np.sqrt((still ** 2).mean())) + "   (%.1f %% of the picture)" % (100 * soft.mean()))
            if s == sets[0]:
                e = cv2.GaussianBlur(D[0] ** 2, (0, 0), 12)
                h, w = e.shape
                e[:80] = e[-80:] = 0
                e[:, :120] = e[:, -120:] = 0
                y, x = np.unravel_index(np.argmax(e), e.shape)
            line.append(cv2.resize(cv2.imread(name(r, s, 60))[y - 50:y + 50, x - 80:x + 80], None, fx=4, fy=4, interpolation=cv2.INTER_NEAREST))
            diff.append(cv2.cvtColor(cv2.resize(np.clip(128 + 8 * D[0][y - 50:y + 50, x - 80:x + 80], 0, 255).astype(np.uint8), None, fx=4, fy=4, interpolation=cv2.INTER_NEAREST), cv2.COLOR_GRAY2BGR))
        pics += [np.hstack(line), np.hstack(diff)]
    cv2.imwrite(os.path.join(d, "crops.jpg"), np.vstack(pics), [1, 88])


if __name__ == "__main__":
    main(sys.argv[1])
