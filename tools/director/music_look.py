#!/usr/bin/env python3
"""How loud the songs are that may be in a film, every five seconds, where their beats are, and how they end (for the plan of the film).
   .venv/bin/python tools/director/music_look.py FILE.ogg [...]"""
import subprocess
import sys

import numpy as np

SR = 11025
for f in sys.argv[1:]:
    x = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", f, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True).stdout, dtype=np.float32)
    n = len(x) / SR
    h = 256
    fr = np.lib.stride_tricks.sliding_window_view(x, 1024)[::h] * np.hanning(1024)
    sp = np.log1p(50 * np.abs(np.fft.rfft(fr, axis=1)))
    on = np.maximum(np.diff(sp, axis=0), 0).sum(1)
    on = on - np.convolve(on, np.ones(43) / 43, "same")
    rate = SR / h
    best = []
    for bpm in np.arange(70, 180, 0.25):
        lag = 60 * rate / bpm
        s = 0.0
        for m in (1, 2, 4):
            k = int(round(lag * m))
            s += float((on[:-k] * on[k:]).mean())
        best.append((s * np.exp(-0.5 * (np.log2(bpm / 115) / 0.6) ** 2), bpm))
    bpm = max(best)[1]
    rms = lambda a: 20 * np.log10(np.sqrt(np.mean(a ** 2)) + 1e-6)
    print("%s: %.1f s, about %.1f beats a minute" % (f.split("/")[-1], n, bpm))
    print("   every 5 s (dB):", " ".join("%d:%.0f" % (t, rms(x[t * SR:(t + 5) * SR])) for t in range(0, int(n) - 1, 5)))
    print("   the last 8 s, every half:", " ".join("%.0f" % rms(x[int((n - 8 + k * 0.5) * SR):int((n - 7.5 + k * 0.5) * SR)]) for k in range(16)))
