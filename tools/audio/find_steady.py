#!/usr/bin/env python3
"""Find sustained noisy stretches (grinds, slides, powerslides) in long recordings.

A stretch is 0.2-2.5 s where the 2-9 kHz level sits well above the recording's running background, starts abruptly
(within 40 ms) and ends abruptly. Usage: find_steady.py sid [sid ...] -> work/audio/steady/<sid>.json
"""
import json, sys
from pathlib import Path
import numpy as np
from scipy import signal
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib
from sources import all_sources

OUT = alib.ROOT / "work/audio/steady"


def run(sid, S):
    x = alib.load(S[sid]["path"])
    sos = signal.butter(4, [2000, 9000], "bandpass", fs=48000, output="sos")
    y = signal.sosfiltfilt(sos, x)
    h = 480
    n = len(y) // h
    e = 10 * np.log10((y[: n * h].reshape(n, h) ** 2).mean(1) + 1e-13)
    bg = signal.medfilt(e, 301) if n > 301 else np.full(n, np.median(e))
    base = np.minimum(bg, np.percentile(e, 60))
    up = signal.medfilt(e, 5) > base + 9
    k = np.diff(np.concatenate([[0], up.astype(int), [0]]))
    out = []
    for a, b in zip(np.where(k == 1)[0], np.where(k == -1)[0]):
        d = (b - a) * 0.01
        if not 0.2 <= d <= 2.6 or a < 8 or b > n - 8:
            continue
        seg = e[a:b]
        lev = np.median(seg)
        rise = lev - np.median(e[a - 7:a - 2])
        fall = lev - np.median(e[b + 2:b + 7])
        flat = np.std(seg[2:-2])
        # gap pieces that are only a decaying hit: energy must hold in the second half
        hold = np.median(seg[len(seg) // 2:]) - np.median(seg[: max(3, len(seg) // 4)])
        out.append(dict(t=round(a * 0.01, 2), d=round(d, 2), snr=round(float(lev - base[a]), 1), rise=round(float(rise), 1), fall=round(float(fall), 1), flat=round(float(flat), 1), hold=round(float(hold), 1)))
    out.sort(key=lambda r: -(r["snr"] + min(r["rise"], 12) + min(r["fall"], 12) - 2 * r["flat"] + min(0, r["hold"]) * 1.2))
    OUT.mkdir(parents=True, exist_ok=True)
    json.dump(out, open(OUT / f"{sid}.json", "w"))
    print(sid, len(out), [(r["t"], r["d"], r["snr"]) for r in out[:6]], flush=True)


if __name__ == "__main__":
    S = all_sources()
    for s in sys.argv[1:]:
        try:
            run(s, S)
        except Exception as ex:
            print(s, "FAILED", ex)
