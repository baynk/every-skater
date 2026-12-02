#!/usr/bin/env python3
"""Find short sustained scrapes (grinds, slides, powerslides, scrapes) in long recordings of skating, for a person to look at.

Usage: .venv/bin/python -I tools/audio/find_grinds.py [N]
A hit is 0.18 to 1.6 s of noise that stands at least 9 dB above the two seconds around it in 1.5-9 kHz, is steady inside
(not a click, not a string of clicks), starts and stops quickly and has no pitch (so not a voice). Prints the N best.
It only points; whether it is a grind is decided on the spectrogram.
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


def band(x, lo, hi):
    return signal.sosfilt(signal.butter(3, [lo, hi], "bandpass", fs=SR, output="sos"), x)


def env(x):
    k = len(x) // HOP
    return 10 * np.log10((x[:k * HOP].reshape(k, HOP) ** 2).mean(1) + 1e-12)


def pitchiness(x):
    """Highest normalised autocorrelation peak between 90 and 900 Hz of the 200-3500 Hz band: a voice is near 0.6 and up."""
    y = band(x, 200, 3500)
    y = y - y.mean()
    n = len(y)
    a = signal.fftconvolve(y, y[::-1])[n - 1:]
    if a[0] <= 0:
        return 0.0
    a = a / a[0]
    lo, hi = int(SR / 900), min(int(SR / 90), n - 1)
    return float(a[lo:hi].max()) if hi > lo else 0.0


def scan(args):
    key, path, dur = args
    out = []
    try:
        x = alib.load(path)
    except Exception:
        return out
    hi = band(x, 1500, 9000)
    e = env(hi)
    n = len(e)
    if n < 300:
        return out
    bg = signal.medfilt(e, 401)
    s = signal.medfilt(e, 5)
    on = s > bg + 9
    i = 0
    while i < n:
        if not on[i]:
            i += 1
            continue
        j = i
        while j < n and on[j:j + 4].any():
            j += 1
        L = (j - i) * .01
        if .18 <= L <= 1.6:
            seg = e[i:j]
            lev = np.median(seg)
            steady = np.mean(seg > lev - 6)            # share of frames near the level
            spiky = seg.max() - lev                    # a click sticks out of it
            edge_in = lev - e[max(0, i - 8):max(1, i - 2)].mean()
            edge_out = lev - e[min(n - 1, j + 2):min(n, j + 8)].mean() if j + 2 < n else 0
            a, b = i * HOP, j * HOP
            p = pitchiness(x[a:b])
            if steady > .78 and spiky < 13 and p < .45 and edge_in > 5 and edge_out > 5:
                snr = lev - np.median(bg[i:j])
                out.append((float(snr + min(edge_in, 15) * .3 + min(edge_out, 15) * .3 - spiky * .3 - 10 * p + 4 * min(L, .8)), key, round(i * .01, 2), round(L, 2), round(float(lev), 1), round(float(snr), 1), round(p, 2), round(float(spiky), 1)))
        i = j + 1
    return out


if __name__ == "__main__":
    from find_by_phrase import field
    N = int(sys.argv[1]) if len(sys.argv) > 1 else 80
    F = field()
    jobs = [(k, str(v["path"]), v["dur"]) for k, v in F.items()]
    hits = []
    with ProcessPoolExecutor(4) as ex:
        for i, h in enumerate(ex.map(scan, jobs)):
            hits += h
            if i % 20 == 0:
                print(i, len(jobs), len(hits), flush=True)
    hits.sort(reverse=True)
    json.dump(hits, open(alib.ROOT / "work/audio/find_grinds.json", "w"))
    per = {}
    for h in hits:
        if per.get(h[1], 0) >= 8:
            continue
        per[h[1]] = per.get(h[1], 0) + 1
        print("%.1f %s @%.2f len %.2f level %.0f snr %.0f pitch %.2f spiky %.0f" % h)
        N -= 1
        if N <= 0:
            break
