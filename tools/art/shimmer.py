"""Shimmer of a moving camera's frames (game/src/art/sweep.gd): .venv/bin/python tools/art/shimmer.py DIR [DIR ...] [--sheet OUT.jpg x,y,w,h]
For each frame: the one before and the one after are brought onto it by dense optical flow; what is left where they agree with each
other but not with the frame between is flicker (it comes and goes within one frame). Printed in thousandths of full scale."""
import os
import sys

import cv2
import numpy as np


def load(d):
    return [cv2.imread(os.path.join(d, f)) for f in sorted(os.listdir(d)) if f.startswith("f") and f.endswith(".jpg")]


def warp(a, to, dis):
    g = lambda x: cv2.cvtColor(x, cv2.COLOR_BGR2GRAY)
    f = dis.calc(g(to), g(a), None)
    h, w = f.shape[:2]
    x, y = np.meshgrid(np.arange(w, dtype=np.float32), np.arange(h, dtype=np.float32))
    return cv2.remap(a, x + f[..., 0], y + f[..., 1], cv2.INTER_CUBIC, borderMode=cv2.BORDER_REPLICATE)


def flicker(fr):
    dis = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
    out = []
    for k in range(4, len(fr) - 1, 3):
        a, b, c = (x.astype(np.float32) / 255 for x in (warp(fr[k - 1], fr[k], dis), fr[k], warp(fr[k + 1], fr[k], dis)))
        agree = np.abs(a - c).mean(2)
        mid = np.abs(b - (a + c) / 2).mean(2)
        m = agree < 0.02
        out.append((float((mid * m).sum() / max(m.sum(), 1)) * 1000, float((mid[m] > 0.03).mean()) * 1000))
    return np.mean(out, 0)


if __name__ == "__main__":
    a = sys.argv[1:]
    sheet = None
    if "--sheet" in a:
        k = a.index("--sheet")
        sheet = (a[k + 1], [int(v) for v in a[k + 2].split(",")])
        a = a[:k] + a[k + 3:]
    rows = []
    for d in a:
        fr = load(d)
        f = flicker(fr)
        print("%-40s frames %d flicker %.2f, share of pixels that blink %.2f per mille" % (os.path.basename(d.rstrip("/")), len(fr), f[0], f[1]))
        if sheet:
            x, y, w, h = sheet[1]
            rows.append(np.hstack([cv2.resize(fr[k][y:y + h, x:x + w], (w * 2, h * 2), interpolation=cv2.INTER_NEAREST) for k in (20, 21, 22)]))
            rows.append(cv2.resize(np.vstack([fr[k][y + h // 2:y + h // 2 + 2, x:x + w] for k in range(len(fr))]), (w * 6, len(fr) * 4), interpolation=cv2.INTER_NEAREST))
    if sheet:
        w = max(r.shape[1] for r in rows)
        cv2.imwrite(sheet[0], np.vstack([np.pad(r, ((0, 6), (0, w - r.shape[1]), (0, 0))) for r in rows]))
