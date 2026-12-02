#!/usr/bin/env python3
"""Two lists of airs from game/tests/air_times.gd side by side: how long, how high, against a thrown stone.

  .venv/bin/python tools/measure/airs.py rounds/01/air/critic_airs_before.json rounds/01/air/critic_airs_after.json
"""
import json
import sys
import numpy as np


def kind(r):
    drop = r["y0"] - r["y1"]
    if r["vert"]:
        return "vert"
    if r["kind"] == "pop":
        return "pop, level" if abs(drop) < 0.25 else ("pop, down" if drop > 0 else "pop, up")
    return "rolled off / lip"


for p in sys.argv[1:]:
    rows = json.load(open(p))
    print(f"{p}: {len(rows)} airs of 0.2 s and more")
    for k in ["pop, level", "pop, up", "pop, down", "rolled off / lip", "vert"]:
        x = [r for r in rows if kind(r) == k]
        if not x:
            continue
        t = np.array([r["t"] for r in x])
        h = np.array([r["top"] - r["y0"] for r in x])
        share = np.array([r["t"] / r["ball"] for r in x if r["ball"] > 0.05])
        q = lambda a, f: float(np.percentile(a, f))
        print(f"  {k:18s} {len(x):4d}   seconds middle {q(t,50):.2f} p90 {q(t,90):.2f} most {t.max():.2f}   board up middle {q(h,50):.2f} p90 {q(h,90):.2f} m   "
              f"share of a stone's time middle {q(share,50):.2f} (p10 {q(share,10):.2f}, p90 {q(share,90):.2f})")
