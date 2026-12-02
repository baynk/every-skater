#!/usr/bin/env python3
"""Find dull thuds next to board clatter in recordings of skating (a rider falling), for a person to look at.

Usage: .venv/bin/python -I tools/audio/find_slams.py [N]
A hit is a low thud (60-250 Hz) that rises at least 12 dB in the recording, is duller than 90% of the other thuds of the same
recording (low band against 2-9 kHz), and has at least four board-like clicks within 1.2 s. The listening model then says what
the 3 s around it and the thud alone sound like. It only points; the spectrogram decides.
"""
import json, sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib
from scipy import signal

SR = alib.SR
HOP = int(.010 * SR)


def band_env(x, lo, hi):
    y = signal.sosfilt(signal.butter(3, [lo, hi], "bandpass", fs=SR, output="sos"), x)
    k = len(y) // HOP
    return 10 * np.log10((y[:k * HOP].reshape(k, HOP) ** 2).mean(1) + 1e-12)


def scan(args):
    key, path = args
    try:
        x = alib.load(path)
    except Exception:
        return []
    lo, hi = band_env(x, 60, 250), band_env(x, 2000, 9000)
    n = len(lo)
    if n < 600:
        return []
    bl, bh = signal.medfilt(lo, 301), signal.medfilt(hi, 301)
    L = np.convolve(10 ** (lo / 10), np.ones(5) / 5, "same")
    L = 10 * np.log10(L + 1e-12)
    peaks = [i for i in range(20, n - 40) if L[i] == L[i - 12:i + 13].max() and L[i] - bl[i] > 12]
    if len(peaks) < 5:
        return []
    H = np.array([hi[max(0, i - 4):i + 8].max() for i in peaks])
    R = L[peaks] - H
    thr = np.percentile(R, 90)
    clicks = [i for i in range(5, n - 5) if hi[i] == hi[i - 4:i + 5].max() and hi[i] - bh[i] > 10]
    clicks = np.array(clicks)
    out = []
    for i, r in zip(peaks, R):
        c = int(((clicks > i - 120) & (clicks < i + 120)).sum()) if len(clicks) else 0
        if r >= thr and c >= 4 and L[i] > -50:
            out.append((float(L[i] - bl[i]), key, round(i * .01, 2), round(float(L[i]), 1), round(float(r), 1), c))
    return out


if __name__ == "__main__":
    from find_by_phrase import field
    from listen import Ears, PROBE, probe_x, probe_predict
    N = int(sys.argv[1]) if len(sys.argv) > 1 else 40
    F = field()
    hits = []
    with ProcessPoolExecutor(4) as ex:
        for h in ex.map(scan, [(k, str(v["path"])) for k, v in F.items()]):
            hits += sorted(h, reverse=True)[:14]
    hits = [h for h in hits if h[1] not in ("fs_746602",)]
    hits.sort(reverse=True)
    print(len(hits), "thuds", flush=True)
    P = {k: v for k, v in np.load(PROBE, allow_pickle=False).items()}
    ears = Ears()
    rows = []
    for a in range(0, len(hits), 12):
        part = hits[a:a + 12]
        f3 = ears.embed([alib.condition(alib.load(F[h[1]]["path"], start=max(0, h[2] - 1.5) or None, dur=3.0)) for h in part])
        f1 = ears.embed([alib.condition(alib.load(F[h[1]]["path"], start=max(0, h[2] - .25) or None, dur=.9)) for h in part])
        Z = probe_predict(probe_x(f3, None), P)
        c1 = ears.captions(f1)
        for j, h in enumerate(part):
            fall = sum(b for q, b in c1[j] if "falling to the floor" in q or "body" in q)
            thud = float(f1["tags"][j, ears.tag.ix["Thump, thud"]])
            grunt = float(max(f3["tags"][j, ears.tag.ix[q]] for q in ("Grunt", "Groan", "Gasp", "Laughter", "Sigh")))
            rows.append((float(Z[j, 0]), fall, thud, grunt, *h, [(q[:30], round(b, 2)) for q, b in c1[j][:2]]))
    json.dump(rows, open(alib.ROOT / "work/audio/find_slams.json", "w"))
    rows = [r for r in rows if r[0] > .6]
    rows.sort(key=lambda r: -(r[1] * 2 + r[2] * 2 + r[3]))
    for r in rows[:N]:
        print("real %.2f fall %.2f thud %.2f voice %.2f | rise %.0f %s @%.2f low %.0f dull %.0f clicks %d" % r[:10], r[10])
