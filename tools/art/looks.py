"""Two sets of pictures from the same cameras in numbers: how light, how far light and dark stand apart, how strong the colours are, how much is one tone.
  .venv/bin/python tools/art/looks.py BEFORE AFTER [NAME...]     (folders of jpg with the same names)
Per picture, before -> after, of the whole picture but what is sky-bright and colourless (L over 78 and chroma under 14):
  L       middle lightness (CIELAB 0..100)          spread  the 95th less the 5th hundredth of it
  colour  mean chroma                               strong  share (%) with a chroma over 20
  flat    share (%) of squares a tenth of the height across whose colour spreads by less than 2.2 (L, a, b together): one value"""
import os
import sys

import cv2
import numpy as np


def measure(path):
    a = cv2.imread(path)
    a = cv2.resize(a, (1280, 720), interpolation=cv2.INTER_AREA)
    q = cv2.cvtColor(a.astype(np.float32) / 255, cv2.COLOR_BGR2LAB)
    L, C = q[..., 0], np.hypot(q[..., 1], q[..., 2])
    m = ~((L > 78) & (C < 14))
    s = 72
    flat = n = 0
    for y in range(0, 720 - s + 1, s // 2):
        for x in range(0, 1280 - s + 1, s // 2):
            b, w = q[y:y + s, x:x + s], m[y:y + s, x:x + s]
            if w.mean() < 0.9:
                continue
            n += 1
            # blocks of 8 x 8, so that grain does not count
            c = b.reshape(s // 8, 8, s // 8, 8, 3).mean((1, 3)).reshape(-1, 3)
            flat += np.sqrt(c.var(0).sum()) < 2.2
    return np.array([np.median(L[m]), np.percentile(L[m], 95) - np.percentile(L[m], 5), C[m].mean(), 100 * (C[m] > 20).mean(), 100 * flat / max(n, 1)])


def main():
    A, B = sys.argv[1:3]
    names = sys.argv[3:] or sorted(f[:-4] for f in os.listdir(A) if f.endswith(".jpg") and os.path.exists(os.path.join(B, f)))
    rows = []
    print("%-12s %16s %16s %16s %16s %16s" % ("", "L", "spread", "colour", "strong %", "flat %"))
    for k in names:
        a, b = measure(os.path.join(A, k + ".jpg")), measure(os.path.join(B, k + ".jpg"))
        rows.append((a, b))
        print("%-12s " % k + " ".join("%7.1f ->%6.1f" % (x, y) for x, y in zip(a, b)))
    r = np.array(rows).mean(0)
    print("%-12s " % "mean" + " ".join("%7.1f ->%6.1f" % (x, y) for x, y in zip(*r)))


if __name__ == "__main__":
    main()
