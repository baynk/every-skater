#!/usr/bin/env python3
"""Print per-source tag summary from work/audio/scan. Usage: scan_report.py [prefix] [--min-dur S]"""
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import json
from sources import all_sources, ROOT
lab = json.load(open(ROOT / "work/models/ast-audioset/config.json"))["id2label"]
ix = {v: int(k) for k, v in lab.items()}
S = all_sources()
pre = sys.argv[1] if len(sys.argv) > 1 else ""
rows = []
for f in sorted((ROOT / "work/audio/scan").glob(f"{pre}*.npz")):
    k = f.stem
    if k not in S:
        continue
    d = np.load(f)
    p = d["ast"].astype(float)
    g = lambda l: p[:, ix[l]]
    rows.append((g("Skateboard").mean(), g("Skateboard").max(), g("Music").mean(), g("Speech").mean(), g("Wind noise (microphone)").mean(),
                 g("Vehicle").mean(), max(g("Cheering").max(), g("Crowd").max()), S[k]["dur"], k, str(S[k]["title"])[:70]))
print("skate_mean max | music speech wind vehicle | cheer/crowd max | dur id title")
for r in sorted(rows, key=lambda r: -r[0]):
    print(f"{r[0]:.2f} {r[1]:.2f} | {r[2]:.2f} {r[3]:.2f} {r[4]:.2f} {r[5]:.2f} | {r[6]:.2f} | {r[7]:.0f}s {r[8]} {r[9]}")
