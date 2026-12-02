#!/usr/bin/env python3
"""How deep are the points of the shirt that are inside the trousers? Measures, no pass or fail.

  .venv/bin/python -I tools/char/tests/measure_depth.py DUMP.bin [STEP]     (what game/tests/cloth_audit.gd --dump keeps; every STEP-th frame)

Depth: to the nearest point of the trousers. The drawing hides what is less deep than `LIFT` in game/src/anim/hero.gd, from in front.
"""
import os, sys
import numpy as np
from scipy.spatial import cKDTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import test_cloth_motion as T

h, a = T.load(sys.argv[1]); step = int(sys.argv[2]) if len(sys.argv) > 2 else 7; deep, worst, frames = [], [], 0
for i in range(0, h["frames"], step):
    x = np.array(a[i])[:T.NT * 4].reshape(T.NT, 4)[:T.NC, :3].astype(float); xt, xs = x[:T.NTR], x[T.NTR:]; frames += 1
    d, _ = cKDTree(xt).query(xs); near = np.where(d < .10)[0]; inside = near[T.winding(xs[near], xt, T.TT) > .5]
    if len(inside):
        deep.append(d[inside] * 1000); worst.append(d[inside].max() * 1000)
deep = np.concatenate(deep); worst = np.array(worst)
print(f"{frames} frames, {len(worst)} with a point of the shirt inside the trousers, {len(deep)} such points")
print("depth mm: median %.1f, 75 %% %.1f, 90 %% %.1f, 95 %% %.1f, 99 %% %.1f" % tuple(np.percentile(deep, [50, 75, 90, 95, 99])))
for lim in (9, 12, 16, 22):
    print(f"deeper than {lim} mm: {(deep > lim).mean()*100:.1f} % of those points, in {(worst > lim).sum()/frames*100:.1f} % of all frames")
