#!/usr/bin/env python3
"""Do skin, shirt and paint keep their colours when the light is changed? The same spots of the same pictures (forty.py: same tape, same second) before and after.

    chart.py BEFORE_DIR AFTER_DIR [SHEET.jpg] [--spots SPOTS.json]

SPOTS.json: [[what, picture, x0, y0, x1, y1], ...] in a picture of 1920 x 1080. The sheet shows every spot with a little of what is round it, before | after:
look at it, a spot that is not where it should be says nothing. Columns: lightness, chroma and hue (CIELAB), and the difference (CIE 1976)."""
import json
import os
import sys

import cv2
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))


def lab(im):
    return cv2.cvtColor(im.astype(np.float32) / 255, cv2.COLOR_BGR2LAB)


def spot(im, q, what=""):
    k = im.shape[1] / 1920.0
    x0, y0, x1, y1 = [int(round(v * k)) for v in q]
    c = lab(im[y0:y1, x0:x1]).reshape(-1, 3)
    if what.startswith("turquoise"):                        # the paint, not where it has come off
        on = c[:, 1] < np.percentile(c[:, 1], 40)
        c = c[on]
    return np.median(c, axis=0)


def polar(m):
    return float(m[0]), float(np.hypot(m[1], m[2])), float(np.degrees(np.arctan2(m[2], m[1])) % 360)


def main():
    a, b = sys.argv[1:3]
    f = sys.argv[sys.argv.index("--spots") + 1] if "--spots" in sys.argv else os.path.join(HERE, "chart_spots.json")
    sheet = sys.argv[3] if len(sys.argv) > 3 and sys.argv[3].endswith(".jpg") else None
    tiles = []
    by = {}
    print("%-22s %-20s %22s %22s %8s" % ("", "", "before  L    C    h", "after   L    C    h", "differ"))
    for what, pic, *q in json.load(open(f)):
        A, B = (cv2.imread(os.path.join(d, pic + ".jpg")) for d in (a, b))
        ma, mb = spot(A, q, what), spot(B, q, what)
        pa, pb = polar(ma), polar(mb)
        e = float(np.linalg.norm(ma - mb))
        by.setdefault(what.split(",")[0], []).append((pa, pb, e))
        print("%-22s %-20s %10.1f %5.1f %5.0f %10.1f %5.1f %5.0f %8.1f" % (what, pic, *pa, *pb, e))
        if sheet:
            k = A.shape[1] / 1920.0
            cx, cy = (q[0] + q[2]) / 2 * k, (q[1] + q[3]) / 2 * k
            r = 60 * k
            row = []
            for im in (A, B):
                c = im[max(int(cy - r), 0):int(cy + r), max(int(cx - r), 0):int(cx + r)].copy()
                x0, y0 = max(int(cx - r), 0), max(int(cy - r), 0)
                cv2.rectangle(c, (int(q[0] * k) - x0, int(q[1] * k) - y0), (int(q[2] * k) - x0, int(q[3] * k) - y0), (255, 255, 255), 1)
                row.append(cv2.resize(c, (240, 240), interpolation=cv2.INTER_CUBIC))
            for m in (ma, mb):
                s = np.zeros((240, 120, 3), np.float32)
                s[:] = m
                row.append(np.clip(cv2.cvtColor(s, cv2.COLOR_LAB2BGR) * 255, 0, 255).astype(np.uint8))
            t = np.hstack(row)
            cv2.putText(t, what, (6, 18), cv2.FONT_HERSHEY_SIMPLEX, 0.5, (255, 255, 255), 1, cv2.LINE_AA)
            tiles.append(t)
    for k, r in by.items():
        print("%-22s %-20s %10.1f %5.1f %16.1f %5.1f %14.1f" % (k, "(mean of %d)" % len(r), np.mean([x[0][0] for x in r]), np.mean([x[0][1] for x in r]), np.mean([x[1][0] for x in r]), np.mean([x[1][1] for x in r]), np.mean([x[2] for x in r])))
    if sheet:
        if len(tiles) % 2:
            tiles.append(np.zeros_like(tiles[0]))
        cv2.imwrite(sheet, np.vstack([np.hstack(tiles[i:i + 2]) for i in range(0, len(tiles), 2)]), [cv2.IMWRITE_JPEG_QUALITY, 92])


if __name__ == "__main__":
    main()
