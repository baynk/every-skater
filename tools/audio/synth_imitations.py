#!/usr/bin/env python3
"""Fake skateboard sounds made from noise, clicks and decaying sines. FOR TESTING THE LISTENER ONLY.

Usage: .venv/bin/python -I tools/audio/synth_imitations.py OUTDIR
These are the negatives a listening model has to catch; nothing here may enter the game
(tests/test_library.py checks that no library file comes from here).
"""
import sys
from pathlib import Path
import numpy as np
from scipy import signal
import soundfile as sf

SR = 48000


def bp(x, lo, hi, o=2):
    return signal.sosfilt(signal.butter(o, [lo, hi], "bandpass", fs=SR, output="sos"), x)


def lp(x, f, o=2):
    return signal.sosfilt(signal.butter(o, f, "lowpass", fs=SR, output="sos"), x)


def noise(r, n, col=0.0):
    X = np.fft.rfft(r.standard_normal(n))
    f = np.maximum(np.fft.rfftfreq(n, 1 / SR), 20)
    y = np.fft.irfft(X * f ** (-col), n)
    return y / (np.abs(y).max() + 1e-9)


def modal(r, n, freqs, t60, amps=None):
    t = np.arange(n) / SR
    y = np.zeros(n)
    for i, f in enumerate(freqs):
        y += (amps[i] if amps is not None else 1) * np.sin(2 * np.pi * f * t + r.uniform(0, 6.28)) * np.exp(-6.91 * t / (t60 * r.uniform(0.5, 1.4)))
    return y


def roll(r, dur, kind):
    n = int(dur * SR)
    t = np.arange(n) / SR
    env = 0.6 + 0.4 * np.interp(t, np.linspace(0, dur, 8), r.uniform(0.2, 1, 8))
    if kind == 0:   # plain filtered noise
        y = bp(noise(r, n), 300, 3000) * env
    elif kind == 1:  # low rumble plus hiss
        y = lp(noise(r, n, 0.8), 400) + 0.2 * bp(noise(r, n), 1500, 7000) * env
    elif kind == 2:  # granular: thousands of tiny clicks through resonances
        imp = np.zeros(n)
        k = r.integers(0, n, int(900 * dur))
        imp[k] = r.standard_normal(len(k)) * r.pareto(2.5, len(k)).clip(0, 6)
        y = bp(imp, 250, 900) + 0.8 * bp(imp, 1400, 5200) + 0.05 * bp(noise(r, n), 400, 6000)
        y *= env
    else:            # noise with wheel-rate modulation
        f = r.uniform(18, 40)
        y = bp(noise(r, n, 0.4), 180, 5500) * (0.7 + 0.3 * np.sin(2 * np.pi * f * t + 2 * np.sin(2 * np.pi * 0.7 * t))) * env
    return y


def put(y, x, at, g=1.0):
    i = int(at * SR)
    m = min(len(x), len(y) - i)
    if m > 0:
        y[i:i + m] += g * x[:m]


def clack(r, n=None, hard=True):
    n = n or int(0.12 * SR)
    t = np.arange(n) / SR
    b = bp(noise(r, n), 500, 9000 if hard else 4000) * np.exp(-t / r.uniform(0.004, 0.012))
    m = modal(r, n, r.uniform(220, 2600, 6), 0.05) * 0.25
    return b + m


def pop(r):
    n = int(0.18 * SR)
    t = np.arange(n) / SR
    return bp(noise(r, n), 700, 11000) * np.exp(-t / 0.005) + 0.5 * modal(r, n, [r.uniform(350, 520), r.uniform(800, 1300), r.uniform(1700, 2600)], 0.06)


def land(r):
    n = int(0.3 * SR)
    y = np.zeros(n)
    g = r.uniform(0.006, 0.035)
    for i, at in enumerate([0, g * 0.4, g, g * 1.5]):
        put(y, clack(r), at, r.uniform(0.5, 1))
    t = np.arange(n) / SR
    return y + 0.7 * np.sin(2 * np.pi * r.uniform(70, 120) * t) * np.exp(-t / 0.04)


def grind(r, dur, metal):
    n = int(dur * SR)
    t = np.arange(n) / SR
    e = noise(r, n)
    y = bp(e, 1800, 9500) * (0.75 + 0.25 * lp(noise(r, n), 30))
    if metal:
        fr = r.uniform(500, 6000, 9)
        for f in fr:
            q = r.uniform(60, 250)
            b, a = signal.iirpeak(f, q, fs=SR)
            y += 1.2 * signal.lfilter(b, a, e) * r.uniform(0.3, 1)
    else:
        y = 0.6 * y + bp(noise(r, n, 0.5), 200, 1500)
    return y * np.minimum(1, t / 0.02) * np.minimum(1, (dur - t) / 0.05)


def screech(r, dur):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f0 = np.interp(t, np.linspace(0, dur, 5), r.uniform(700, 1500, 5))
    ph = 2 * np.pi * np.cumsum(f0) / SR
    y = sum(np.sin(k * ph + r.uniform(0, 6)) / k for k in (1, 2, 3, 4)) * 0.3 + bp(noise(r, n), 600, 5000)
    return y * np.hanning(n) ** 0.5


def verb(r, x, t60=0.5, mix=0.12):
    n = int(t60 * SR)
    ir = noise(r, n) * np.exp(-6.91 * np.arange(n) / n)
    return x + mix * signal.fftconvolve(x, ir)[: len(x)] / 8


def make(seed):
    r = np.random.default_rng(seed)
    k = seed % 12
    v = (seed // 12) % 4
    if k == 0:
        y, nm = roll(r, 5, v), f"roll{v}"
    elif k == 1:
        y, nm = roll(r, 3.5, v), f"roll{v}"
        for at in np.arange(0.2, 3.3, r.uniform(0.16, 0.4)):
            put(y, clack(r), at + r.normal(0, 0.004), 1.5)
            put(y, clack(r), at + 0.07, 1.0)
        nm += "_joints"
    elif k == 2:
        y, nm = pop(r), "pop"
    elif k == 3:
        y, nm = land(r), "land"
    elif k == 4:
        y, nm = grind(r, r.uniform(0.8, 2.5), True), "grind_metal"
    elif k == 5:
        y, nm = grind(r, r.uniform(0.8, 2.5), False), "grind_stone"
    elif k == 6:
        y, nm = screech(r, r.uniform(0.4, 1.1)), "screech"
    elif k in (7, 8, 9):  # a whole trick
        y = 0.35 * roll(r, 5, v)
        a = r.uniform(1.0, 1.8)
        air = r.uniform(0.35, 0.6)
        y[int(a * SR): int((a + air) * SR)] *= 0.05
        put(y, pop(r), a, 2.0)
        if k == 8:
            put(y, clack(r, hard=False), a + 0.12, 0.6)
            put(y, clack(r, hard=False), a + air - 0.08, 0.8)
        put(y, land(r), a + air, 2.0)
        if k == 9:
            put(y, grind(r, 1.0, v % 2 == 0), a + air, 0.8)
            put(y, land(r), a + air + 1.0, 2.0)
        nm = ["trick_ollie", "trick_flip", "trick_grind"][k - 7]
    elif k == 10:
        y = np.zeros(int(2.2 * SR))
        at = 0.02
        g = 1.0
        while at < 1.9:
            put(y, clack(r), at, g)
            at += r.uniform(0.05, 0.28)
            g *= r.uniform(0.75, 1.0)
        nm = "tumble"
    else:
        y = bp(noise(r, int(0.5 * SR)), 400, 4500) * np.hanning(int(0.5 * SR)) ** 2
        nm = "push"
    if v >= 2:
        y = verb(r, y)
    y = y + 10 ** (-60 / 20) * r.standard_normal(len(y))
    return y / np.abs(y).max() * 0.6, nm


if __name__ == "__main__":
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    for s in range(48):
        y, nm = make(s)
        sf.write(out / f"syn_{s:02d}_{nm}.wav", y, SR, subtype="PCM_16")
    print("48 imitations in", out)
