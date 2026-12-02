#!/usr/bin/env python3
"""More pictures of a sound pair, for judges who may make no files themselves: both sides large, level curves, and every two seconds near enough to read what happens.

   .venv/bin/python -I tools/audio/pair_pictures.py DIR [DIR ...]        DIR/A.wav, B.wav: writes into DIR
     A_spec.jpg  B_spec.jpg     the whole, 2200 wide (one scale of colour for the two: what is louder is brighter)
     levels.jpg                 level curves of both, the whole and three bands, 2200 wide; thin lines: hits that stand out (as in table.md)
     A_s0.jpg ... B_s4.jpg      two seconds each: spectrogram (fine in time), level under it; the seconds are those of the whole
Nothing in a picture or beside it says which side is whose: the two are treated alike and the scale is taken from both together.
"""
import sys
from pathlib import Path
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import soundfile as sf
from scipy import signal
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib
import hit_levels as H
import sound_pairs as SP

SR = alib.SR
LOW, HIGH = 45.0, 16000.0                      # Hz shown
FLOOR = -52.0                                  # dB under the loudest of both that is black
TILT = 3.0                                     # dB an octave
ROWS = 420                                     # lines of the picture, evenly apart in pitch
WHOLE, SLICE = (2048, 256), (1024, 64)         # window and step, samples: for the whole picture and for two seconds
TICKS = (50, 100, 200, 500, 1000, 2000, 5000, 10000)


def sides(d):
    out = {}
    for s in "AB":
        x, sr = sf.read(Path(d) / (s + ".wav"), always_2d=True)
        assert sr == SR
        out[s] = x.mean(axis=1)
    return out


def stft(x, win):
    n, h = win
    f, t, Z = signal.stft(x, SR, nperseg=n, noverlap=n - h, boundary="zeros", padded=True)
    return f, t, np.abs(Z) + 1e-9


def lines(x, win):
    """(time, lines of the picture): power in ROWS lines evenly apart in pitch, lowest first, each the mean of what lies within its own width (or within a line of the transform, where that is wider),
    tilted by TILT dB an octave from 1 kHz, so that the bottom does not outshine all the rest (skating falls by about that much; it is the same tilt for both sides)."""
    f, t, Z = stft(x, win)
    at = np.geomspace(LOW, HIGH, ROWS)
    half = np.maximum(at * (2 ** (0.5 * np.log2(HIGH / LOW) / (ROWS - 1)) - 1) * 1.5, f[1])
    W = np.maximum(0.0, 1.0 - np.abs(f[None, :] - at[:, None]) / half[:, None])
    W /= W.sum(axis=1, keepdims=True)
    return t, (W @ (Z ** 2)) * (10 ** (TILT * np.log2(at / 1000.0) / 10.0))[:, None]


def scale(S, win=WHOLE):
    """What is white (power) and what is black (dB under it): from the two sides together, the same for both, and the same for all pictures with one window."""
    return max(float(np.percentile(lines(x, win)[1], 99.9)) for x in S.values()), FLOOR


def image(x, ref, floor, sr=SR, win=WHOLE):
    """The spectrogram as brightness 0 to 255, lowest line last."""
    t, y = lines(x, win)
    return 255.0 * np.clip((10 * np.log10(y / ref + 1e-12) - floor) / -floor, 0.0, 1.0)[::-1]


def axes(ax, x0, x1, step, fine):
    ax.set_xlim(x0, x1)
    at = [ROWS - 1 - np.log(f / LOW) / np.log(HIGH / LOW) * (ROWS - 1) for f in TICKS]
    ax.set_yticks(at, ["%d" % f if f < 1000 else "%dk" % (f // 1000) for f in TICKS], fontsize=16)
    ax.set_ylabel("Hz", fontsize=16)
    ax.set_xticks(np.arange(np.ceil(x0 / step) * step, x1 + 1e-6, step))
    ax.tick_params(axis="x", labelsize=15)
    ax.grid(True, axis="y", color="w", lw=0.4, alpha=0.35)
    if fine:
        ax.set_xticks(np.arange(np.ceil(x0 / fine) * fine, x1 + 1e-6, fine), minor=True)
        ax.grid(True, axis="x", which="minor", color="w", lw=0.3, alpha=0.18)
        ax.grid(True, axis="x", color="w", lw=0.4, alpha=0.35)


def level(x):
    """dB (K-weighted, 10 ms every 5 ms), the curve of sheet.jpg."""
    return H.Sound(x).e


def spec(x, ref, floor, letter, hits, out):
    y = image(x, ref, floor)
    secs = len(x) / SR
    fig, ax = plt.subplots(figsize=(22, 9), dpi=100)
    ax.imshow(y, aspect="auto", cmap="magma", vmin=0, vmax=255, interpolation="nearest", extent=(0, secs, ROWS - 1, 0))
    axes(ax, 0, secs, 0.5, 0.1)
    for h in hits:
        ax.axvline(h["t"], ymin=0.985, color="c" if h["bright"] else "w", lw=1.4)
    ax.set_title("side %s, the whole: seconds across, pitch up (45 Hz to 16 kHz); short lines at the top: hits that stand out (blue: bright). One colour scale for both sides, tilted 3 dB an octave" % letter, fontsize=15)
    plt.tight_layout()
    fig.savefig(out, dpi=100, pil_kwargs=dict(quality=88))
    plt.close(fig)


def two_seconds(x, ref, floor, letter, k, e, hits, out):
    a, b = 2.0 * k, min(2.0 * (k + 1), len(x) / SR)
    lead = 0.1                                # (the window is begun before it, so that its edge is not a hit)
    i0 = max(0, int((a - lead) * SR))
    y = image(x[i0:int(b * SR)], ref, floor, win=SLICE)
    fig, ax = plt.subplots(2, 1, figsize=(15, 9.5), dpi=100, gridspec_kw=dict(height_ratios=[4, 1.2]))
    t0 = i0 / SR
    ax[0].imshow(y, aspect="auto", cmap="magma", vmin=0, vmax=255, interpolation="nearest", extent=(t0, b, ROWS - 1, 0))
    axes(ax[0], a, a + 2.0, 0.2, 0.05)
    ax[0].set_title("side %s, %.1f to %.1f s: fine in time" % (letter, a, b), fontsize=15)
    tt = np.arange(len(e)) * H.HOP
    m = (tt >= a) & (tt <= b)
    ax[1].plot(tt[m], e[m], lw=1.6)
    ax[1].set_xlim(a, a + 2.0)
    ax[1].set_ylim(-65, 0)
    ax[1].set_ylabel("dB", fontsize=14)
    ax[1].set_xticks(np.arange(a, a + 2.01, 0.2))
    ax[1].tick_params(labelsize=14)
    ax[1].grid(True)
    for h in hits:
        if a <= h["t"] <= b:
            ax[1].axvline(h["t"], color="r", lw=1.2)
            ax[0].axvline(h["t"], ymin=0.97, color="c" if h["bright"] else "w", lw=2)
    plt.tight_layout()
    fig.savefig(out, dpi=100, pil_kwargs=dict(quality=88))
    plt.close(fig)


BANDS = (("all", None, "k", 2.0), ("60 to 200 Hz", (60, 200), "tab:red", 1.2), ("200 Hz to 2 kHz", (200, 2000), "tab:blue", 1.2), ("2 to 12 kHz", (2000, 12000), "tab:green", 1.2))


def curves(x, band):
    if band is None:
        return level(x)
    y = signal.sosfiltfilt(signal.butter(4, band, "band", fs=SR, output="sos"), x)
    n, h = int(0.02 * SR), int(H.HOP * SR)
    c = np.cumsum(np.concatenate([[0.0], y ** 2]))
    i = np.arange(0, len(y) - n, h)
    return 10 * np.log10((c[i + n] - c[i]) / n + 1e-9)


def levels(S, hits, out):
    fig, ax = plt.subplots(2, 1, figsize=(22, 10), dpi=100, sharex=True)
    for k, s in enumerate("AB"):
        for name, band, colour, lw in BANDS:
            e = curves(S[s], band)
            ax[k].plot(np.arange(len(e)) * H.HOP, e, color=colour, lw=lw, label=name)
        for h in hits[s]:
            ax[k].axvline(h["t"], color="tab:orange", lw=0.9, alpha=0.8)
        ax[k].set_ylim(-70, -2)
        ax[k].set_xlim(0, len(S[s]) / SR)
        ax[k].set_xticks(np.arange(0, len(S[s]) / SR + 0.01, 0.5))
        ax[k].tick_params(labelsize=14)
        ax[k].set_ylabel("side %s, dB" % s, fontsize=16)
        ax[k].grid(True)
        ax[k].legend(loc="lower right", fontsize=12, ncol=4)
    ax[1].set_xlabel("s; thin lines: hits that stand out", fontsize=14)
    plt.tight_layout()
    fig.savefig(out, dpi=100, pil_kwargs=dict(quality=88))
    plt.close(fig)


def pictures(d):
    d = Path(d)
    S = sides(d)
    ref, floor = scale(S)
    near = scale(S, SLICE)
    hits = {s: SP.hits_of(S[s]) for s in "AB"}
    levels(S, hits, d / "levels.jpg")
    for s in "AB":
        spec(S[s], ref, floor, s, hits[s], d / (s + "_spec.jpg"))
        e = level(S[s])
        for k in range(int(np.ceil(len(S[s]) / SR / 2.0 - 1e-6))):
            two_seconds(S[s], *near, s, k, e, hits[s], d / ("%s_s%d.jpg" % (s, k)))


if __name__ == "__main__":
    for q in sys.argv[1:]:
        pictures(q)
        print(q, "pictures made", flush=True)
