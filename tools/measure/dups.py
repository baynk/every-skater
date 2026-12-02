#!/usr/bin/env python3
"""Repeated pictures in a clip (dropped or doubled frames of the recording).

  dups.py CLIPDIR [CLIPDIR ...]

A frame counts as a repeat when its mean absolute difference from the previous one (grey, 1/8 size,
centre 80 %) is below 12 % of the median difference of the 24 frames around it, while those
neighbours are moving (median above 1.5 grey levels).
"""
import os
import sys
import cv2
import numpy as np

for d in sys.argv[1:]:
    fs = sorted(f for f in os.listdir(d) if f.endswith('.jpg'))
    prev, D = None, []
    for f in fs:
        g = cv2.imread(os.path.join(d, f), cv2.IMREAD_REDUCED_GRAYSCALE_8).astype(np.float32)
        h, w = g.shape
        g = g[h // 10:h - h // 10, w // 10:w - w // 10]
        D.append(np.nan if prev is None else float(np.abs(g - prev).mean()))
        prev = g
    D = np.array(D)
    rep, moving = [], 0
    for i in range(12, len(D) - 12):
        m = np.nanmedian(D[i - 12:i + 13])
        if m > 1.5:
            moving += 1
            if D[i] < 0.12 * m:
                rep.append(int(fs[i][:6]))
    print(os.path.basename(d.rstrip('/')), 'moving frames', moving, 'repeats', len(rep), f'{100 * len(rep) / max(moving, 1):.2f} %', rep[:40])
