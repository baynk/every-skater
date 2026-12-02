"""Sets of pictures of different games in numbers (not the same cameras: the spread over a set is what counts).
  .venv/bin/python tools/art/against.py NAME=DIR [NAME=DIR ...] [--files LIST.txt]
DIR: folder of pictures (or DIR/LIST where LIST is a text file with a picture's name in each line, for a chosen part of a folder).
Of every picture only its middle is measured (no score, clock or trick names), 1280 wide. Per measure the set's middle picture and, in brackets, its
quarters.
  L, p5, p95   lightness (CIELAB): middle, 5th and 95th hundredth;  white, black  share (%) over 92, under 6
  round        how far light and dark stand apart within a square a tenth of the height across (middle square): things are modelled
  fine         detail of a few pixels (mean of the Laplacian's size)
  colour       mean chroma;  strong  share (%) over 20;  hues  how many of twelve hues cover 2 % of the picture each (chroma over 12)
  shade C      mean chroma where L is 8..35;  split  how much warmer light (L over 60) is than shade (b*)
  flat         share (%) of squares of one value;  low flat  the same of the lower half: the ground"""
import os
import sys

import cv2
import numpy as np

KEYS = ("L", "p5", "p95", "white", "black", "round", "fine", "colour", "strong", "hues", "shade C", "split", "flat", "low flat")


def squares(q, s=72):
    h, w = q.shape[:2]
    out = []
    for y in range(0, h - s + 1, s // 2):
        for x in range(0, w - s + 1, s // 2):
            c = q[y:y + s, x:x + s].reshape(s // 8, 8, s // 8, 8, 3).mean((1, 3)).reshape(-1, 3)
            out.append((y + s / 2, np.sqrt(c.var(0).sum()), c[:, 0].std()))
    return np.array(out)


def measure_lab(q):
    L, a, b = q[..., 0], q[..., 1], q[..., 2]
    C = np.hypot(a, b)
    sq = squares(q)
    low = sq[:, 0] > q.shape[0] / 2
    hue = np.degrees(np.arctan2(b, a)) % 360
    n = [((C > 12) & (hue >= 30 * i) & (hue < 30 * i + 30)).mean() for i in range(12)]
    sh, li = (L > 8) & (L < 35), L > 60
    return {
        "L": float(np.median(L)), "p5": float(np.percentile(L, 5)), "p95": float(np.percentile(L, 95)),
        "white": 100 * float((L > 92).mean()), "black": 100 * float((L < 6).mean()),
        "round": float(np.median(sq[:, 2])), "fine": float(np.abs(cv2.Laplacian(L.astype(np.float32), cv2.CV_32F)).mean()),
        "colour": float(C.mean()), "strong": 100 * float((C > 20).mean()), "hues": int(sum(x > 0.02 for x in n)),
        "shade C": float(C[sh].mean()) if sh.mean() > 0.02 else np.nan,
        "split": float(b[li].mean() - b[sh].mean()) if min(sh.mean(), li.mean()) > 0.02 else np.nan,
        "flat": 100 * float((sq[:, 1] < 2.2).mean()), "low flat": 100 * float((sq[low, 1] < 2.2).mean())}


def measure(path):
    im = cv2.imread(path)
    w = 1280
    im = cv2.resize(im, (w, round(im.shape[0] * w / im.shape[1])), interpolation=cv2.INTER_AREA)
    h = im.shape[0]
    im = im[round(h * 0.14):round(h * 0.78), round(w * 0.05):round(w * 0.90)]
    return measure_lab(cv2.cvtColor(im.astype(np.float32) / 255, cv2.COLOR_BGR2LAB))


def files(d):
    if d.endswith(".txt"):
        base = os.path.dirname(d)
        return [os.path.join(base, x.split("#")[0].strip()) for x in open(d) if x.split("#")[0].strip()]
    return [os.path.join(d, f) for f in sorted(os.listdir(d)) if f.endswith((".jpg", ".png"))]


def main():
    sets = [x.split("=", 1) for x in sys.argv[1:] if "=" in x]
    print("%-26s %4s" % ("", "n") + "".join("%20s" % k for k in KEYS[:7]))
    rows = {}
    for name, d in sets:
        rows[name] = [measure(f) for f in files(d)]
    for part in (KEYS[:7], KEYS[7:]):
        if part is not KEYS[:7]:
            print("%-26s %4s" % ("", "") + "".join("%20s" % k for k in part))
        for name, _ in sets:
            t = ""
            for k in part:
                v = np.array([m[k] for m in rows[name]], float)
                v = v[np.isfinite(v)]
                q = np.percentile(v, [25, 50, 75]) if len(v) else [np.nan] * 3
                t += "%20s" % ("%.1f (%.1f %.1f)" % (q[1], q[0], q[2]))
            print("%-26s %4d" % (name[:26], len(rows[name])) + t)


if __name__ == "__main__":
    main()
