#!/usr/bin/env python3
"""How loud two renders of the same ten moments are, beside each other: the stems and what is heard, over the windows of the pairs.

   .venv/bin/python -I tools/audio/levels_beside.py A_DIR A_SPEC.json B_DIR B_SPEC.json       (ten_again.py's renders and rounds/NN/sound_final/spec.json)
 skate, place, music   LUFS of the stem in the window (a bus before its volume setting)
 heard                 LUFS of what the pair was cut from (the mix, or without music), before both sides are brought to one loudness
 over                  dB that the skating is over the place (stems)
 range                 95th less 10th percentile of the level of what is heard (0.1 s)
 peak                  the loudest 10 ms of the skate stem, dB, K-weighted, and how far it stands over the middle of it
The takes are thrown anew in every render, so one pair jumps by a dB or so and only the middle of ten says something."""
import json, sys
from pathlib import Path
import numpy as np, soundfile as sf
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib
import sound_pairs as SP
from mix_check import envelope
SR = 48000


def cut(path, start, secs):
    i = sf.info(path)
    x, sr = sf.read(path, start=int(start * i.samplerate), frames=int(secs * i.samplerate), always_2d=True)
    x = x.mean(axis=1)
    if sr != SR:
        from scipy import signal
        x = signal.resample_poly(x, SR, sr)
    return x


def lufs(x):
    return float(alib.lufs(x)) if np.sqrt(np.mean(x ** 2)) > 1e-6 else float("-inf")


def one(d, p):
    d, t, secs, i = Path(d), p["ours"]["start"], p["secs"], p["id"]
    st = {k: cut(d / ("%s_%s.wav" % (i, k)), t, secs) for k in ("skate", "place", "music")}
    h = cut(p["ours"]["wav"], t, secs)
    e = envelope(st["skate"])
    out = {k: lufs(v) for k, v in st.items()}
    out.update(heard=lufs(h), over=out["skate"] - out["place"], range=SP.numbers(h)["range"], peak=float(e.max()), stands=float(e.max() - np.median(e)))
    return out


KEYS = ("skate", "place", "music", "heard", "over", "range", "peak", "stands")


def main():
    A, SA, B, SB = sys.argv[1], json.load(open(sys.argv[2])), sys.argv[3], json.load(open(sys.argv[4]))
    by = {p["id"]: p for p in SB["pairs"]}
    rows = []
    for p in SA["pairs"]:
        a, b = one(A, p), one(B, by[p["id"]])
        rows.append((p["id"], a, b))
        print("%s  " % p["id"] + "  ".join("%s %6.1f -> %6.1f (%+.1f)" % (k, a[k], b[k], b[k] - a[k]) if np.isfinite(a[k]) and np.isfinite(b[k]) else "%s none" % k for k in KEYS), flush=True)
    print("MIDDLE of the changes: " + "  ".join("%s %+.1f (%+.1f to %+.1f, n %d)" % (k, np.median(v), np.min(v), np.max(v), len(v)) for k, v in
                                          ((k, [b[k] - a[k] for _, a, b in rows if np.isfinite(a[k]) and np.isfinite(b[k])]) for k in KEYS) if len(v)))


if __name__ == "__main__":
    main()
