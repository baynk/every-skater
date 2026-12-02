#!/usr/bin/env python3
"""Find transient events that stand clear of the background in long field recordings.

Usage: .venv/bin/python -I tools/audio/find_events.py [source_id ...]   (default: every source over 20 s)
Writes work/audio/events/<source_id>.json: list of events (t, dur, peak_db, snr_db, centroid, clipped, n onsets).
"""
import json, sys
from pathlib import Path
import numpy as np
from scipy import signal
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib
from sources import all_sources

OUT = alib.ROOT / "work/audio/events"


def events(x, t0=0.0, gap=0.15):
    xh = alib.highpass(x, 120)
    on = alib.onsets(xh, k=8, min_gap=0.02)
    if not on:
        return []
    hop = int(0.005 * alib.SR)
    n = len(xh) // hop
    e = np.sqrt(np.mean(xh[: n * hop].reshape(n, hop) ** 2, axis=1) + 1e-14)
    db = 20 * np.log10(e)
    w = min(n // 2 * 2 - 1, 601)
    bg = signal.medfilt(db, w) if w > 5 else np.full(n, np.median(db))
    cl = []
    for o in on:
        if cl and o - cl[-1][-1] < gap:
            cl[-1].append(o)
        else:
            cl.append([o])
    out = []
    for c in cl:
        a = int(c[0] * alib.SR / hop)
        b = min(n, int((c[-1] + 0.08) * alib.SR / hop))
        if b <= a + 1:
            continue
        pk = db[a:b].max()
        base = np.median(db[max(0, a - 60):max(1, a - 4)]) if a > 10 else bg[a]
        k = b
        while k < n and db[k] > base + 6 and (k - a) * 0.005 < 4:
            k += 1
        seg = x[a * hop:k * hop]
        if len(seg) < 64:
            continue
        out.append(dict(t=round(t0 + c[0], 3), dur=round((k - a) * 0.005, 3), peak_db=round(float(alib.dbfs_peak(seg)), 1),
                        snr=round(float(pk - base), 1), cen=round(alib.centroid(seg)), n=len(c), clip=int(alib.clip_runs(seg))))
    return out


if __name__ == "__main__":
    S = all_sources()
    ids = sys.argv[1:] or [k for k, v in S.items() if v["dur"] > 20]
    for k in ids:
        if (OUT / f"{k}.json").exists():
            continue
        v = S[k]
        ev, s = [], 0.0
        while s < v["dur"]:
            try:
                x = alib.load(v["path"], start=s or None, dur=60)
            except RuntimeError:
                break
            if len(x) < 4800:
                break
            ev += events(x, s)
            s += 60
        json.dump(ev, open(OUT / f"{k}.json", "w"))
        top = sorted(ev, key=lambda q: -q["snr"])[:5]
        print(k, f"{v['dur']:.0f}s", len(ev), "events; top", [(q["t"], q["snr"], q["peak_db"]) for q in top], flush=True)
