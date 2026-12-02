#!/usr/bin/env python3
"""How loud the skating and the place are over the whole of the ten renders (the window of a pair is ten seconds of it, and its takes and the place's gusts are thrown anew in every render: a window jumps by 2 dB, a whole run much less).
   .venv/bin/python -I tools/audio/levels_whole.py A_DIR B_DIR [NAME ...]      skate and place stems, LUFS over all that is there; the energy of all runs together at the end"""
import sys
from pathlib import Path
import numpy as np, soundfile as sf
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib


def lv(p):
    x, sr = sf.read(p, always_2d=True)
    return float(alib.lufs(x.mean(axis=1))), len(x) / sr


A, B = Path(sys.argv[1]), Path(sys.argv[2])
names = sys.argv[3:] or sorted(p.name[:3] for p in B.glob("s??_skate.wav") if (A / p.name).exists())
tot = {}
D = []
for n in names:
    r = {}
    for k in ("skate", "place"):
        for d, t in ((A, "a"), (B, "b")):
            r[k + t], s = lv(d / ("%s_%s.wav" % (n, k)))
            tot[k + t] = tot.get(k + t, 0.0) + s * 10 ** (r[k + t] / 10)
            tot[k + t + "s"] = tot.get(k + t + "s", 0.0) + s
    D.append((r["skateb"] - r["skatea"], r["placeb"] - r["placea"], (r["skateb"] - r["placeb"]) - (r["skatea"] - r["placea"])))
    print("%s  skate %.1f -> %.1f (%+.1f)  place %.1f -> %.1f (%+.1f)  over the place %.1f -> %.1f (%+.1f)" % (n, r["skatea"], r["skateb"], D[-1][0], r["placea"], r["placeb"], D[-1][1], r["skatea"] - r["placea"], r["skateb"] - r["placeb"], D[-1][2]))
g = lambda k: 10 * np.log10(tot[k] / tot[k + "s"])
print("MIDDLE  skate %+.2f  place %+.2f  over the place %+.2f   (n %d)" % (*np.median(D, axis=0), len(D)))
print("ALL TOGETHER  skate %.2f -> %.2f (%+.2f)  place %.2f -> %.2f (%+.2f)  over %+.2f" % (g("skatea"), g("skateb"), g("skateb") - g("skatea"), g("placea"), g("placeb"), g("placeb") - g("placea"), (g("skateb") - g("placeb")) - (g("skatea") - g("placea"))))
