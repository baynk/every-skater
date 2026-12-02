#!/usr/bin/env python3
"""Draw a contact sheet of raw cuts for review. Usage: cutsheet.py OUT.png [--cols 6] cat [cat ...]"""
import json, sys
from pathlib import Path
import soundfile as sf
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib
idx = json.load(open(alib.ROOT / "work/audio/cuts/index.json"))
args = [a for a in sys.argv[1:] if not a.startswith("--")]
cols = int(sys.argv[sys.argv.index("--cols") + 1]) if "--cols" in sys.argv else 6
if "--cols" in sys.argv:
    args.remove(str(cols))
out, cats = args[0], args[1:]
items = []
n = 0
for c in cats:
    for k, v in idx.items():
        if v["cat"] != c:
            continue
        x, sr = sf.read(alib.ROOT / f"work/audio/cuts/{k}.wav")
        m = x if x.ndim == 1 else x.mean(axis=1)
        on = alib.onsets(alib.highpass(m, 150), k=5, min_gap=0.012) if v["kind"] == "oneshot" else []
        items.append((f"{n} {c} {v['src'][-10:]} {v['t0']:g} d{v['dur']:.2f} pk{v['peak']:.0f} cr{v['crest']:.0f} cen{v['cen']:.0f} cl{v['clip']}", alib.peak_norm(m), on[:20]))
        n += 1
alib.spectro_png(items, out, cols=cols, width=3.2, height=1.75, dpi=72, fmax=16000)
print(out, len(items))
