#!/usr/bin/env python3
"""Contact sheets of the finished library: one PNG per category in research/sound_sheets/.

Usage: .venv/bin/python -I tools/audio/sheets.py [category ...]
One-shots: waveform and spectrogram. Loops and beds: the whole file, then the seam (last 2 s joined to the first 2 s, line at the join).
"""
import json, sys
from pathlib import Path
import numpy as np
import soundfile as sf
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib

man = json.load(open(alib.ROOT / "game/audio/sfx_manifest.json"))
OUT = alib.ROOT / "research/sound_sheets"
OUT.mkdir(parents=True, exist_ok=True)
cats = sys.argv[1:] or list(dict.fromkeys(f["category"] for f in man["files"]))
for c in cats:
    items = []
    fs = [f for f in man["files"] if f["category"] == c]
    for f in fs:
        x, sr = sf.read(alib.ROOT / "game" / f["file"].replace("res://", ""))
        m = x if x.ndim == 1 else x.mean(axis=1)
        l = f["listen"]
        items.append((f"{Path(f['file']).name} {f['source_id'][:22]}@{f['source_span'][0]:g} {f['duration']:.2f}s {f['lufs_match']:.0f}LU pk{f['peak_dbfs']:.1f} p{l['p_real_skate']:.2f}/{l['p_real_skate_in_context']:.2f}", m))
        if f["loop"]:
            n = int(min(2.0, len(m) / sr / 2) * sr)
            items.append((f"   seam of {Path(f['file']).name}", np.concatenate([m[-n:], m[:n]]), [n / sr]))
    alib.spectro_png(items, OUT / f"{c}.png", cols=2 if fs[0]["kind"] != "oneshot" else 4, width=4.4 if fs[0]["kind"] == "oneshot" else 7, height=2.0, dpi=75, title=f"{c}: {len(fs)} files")
    print(c, len(fs), flush=True)
