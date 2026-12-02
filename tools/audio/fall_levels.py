#!/usr/bin/env python3
"""The sound of falls (tools/audio/falls_only.sh): how the slam stands over the wheels before it, how late it is after his body's first hard knock, how much is
heard after it.

  .venv/bin/python -I tools/audio/fall_levels.py DIR [DIR ...]

slam, body: the loudest 10 ms and the 100 ms from there, dB over the wheels (1.2 to 0.1 s before he fell); at: s after he fell; late: s after the first knock of
his hips, chest, a shoulder or a knee of 1.5 m/s (the game's SLAM); heard: how much of the 3 s after the fall is within 12 dB of the wheels.
"""
import json, sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib
from mix_check import HOP, envelope



def one(j):
    d = json.load(open(j))
    if d["bail"] < 0:
        return None
    x = alib.load(str(Path(j).with_suffix(".wav")))
    e = envelope(x) + 12.0
    t = np.arange(len(e)) * HOP
    b = d["bail"] - d["t0"]
    w = e[(t > b - 1.2) & (t < b - 0.1)]
    roll = float(np.median(w)) if len(w) else -99.0
    k = (t > b - 0.05) & (t < b + 4.0)
    ee, tt = e[k], t[k]
    i = int(ee.argmax())
    body = 10 * np.log10(np.mean(10 ** (ee[i:i + 20] / 10)))
    hard = [q[0] for q in d["knocks"] if q[1] != 99 and q[1] >= 0 and q[2] >= 1.5]
    cats = {}
    for p in d["played"]:
        if p["t"] >= d["bail"] - 0.02:
            cats[p["cat"]] = cats.get(p["cat"], 0) + 1
    return dict(name=d["name"], wheels=roll, slam=float(ee.max() - roll), body=float(body - roll), at=float(tt[i] - b), late=float(tt[i] - hard[0]) if hard else None,
                heard=float(np.mean(ee[(tt > b) & (tt < b + 3.0)] > roll - 12)), cats=cats)


def main():
    for a in sys.argv[1:]:
        rows = [q for q in (one(j) for j in sorted(Path(a).glob("*.json"))) if q]
        print(a)
        for q in rows:
            print("  %-16s wheels %6.1f  slam +%4.1f  body +%4.1f  %.2f s after, %s after the knock  heard %2.0f %%  %s" % (
                q["name"], q["wheels"], q["slam"], q["body"], q["at"], "%+.3f s" % q["late"] if q["late"] is not None else "-", 100 * q["heard"], q["cats"]))
        if rows:
            print("  middle: slam +%.1f  body +%.1f  heard %.0f %%" % tuple(np.median([q[k] for q in rows]) * (100 if k == "heard" else 1) for k in ("slam", "body", "heard")))


if __name__ == "__main__":
    main()
