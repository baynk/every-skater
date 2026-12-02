#!/usr/bin/env python3
"""How far the blow of a hit is from the picture in which it happens: tools/audio/sync.py DIR [DIR ...] [--kinds brush,knock]   (DIR of sound_only.sh, not LIVE: NAME_skate.wav, NAME.json)

The moment of a blow is where the level (1 ms steps) first comes within 8 dB of the loudest of the next 25 ms, between 50 ms before and 60 ms after its picture.
late: against the beginning of the picture (a picture stands for 1/60 s, so up to 0.0167 is in it).
"""
import json, sys
from pathlib import Path
import numpy as np
from scipy import signal
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib

SR = alib.SR
KINDS = ("pop", "land", "lock", "catch", "bump", "step")


def blow(x, t, before=0.05, after=0.06):
    a, b = max(0, int((t - before - 0.05) * SR)), min(len(x), int((t + after + 0.03) * SR))
    y = signal.sosfilt(signal.butter(2, [300, 12000], "band", fs=SR, output="sos"), x[a:b])
    h = SR // 1000
    e = 10 * np.log10((y[:len(y) // h * h].reshape(-1, h) ** 2).mean(axis=1) + 1e-12)
    lo = max(0, int((t - before) * 1000) - a // h)
    hi = min(len(e), int((t + after) * 1000) - a // h)
    if hi - lo < 10:
        return None
    k = lo + int(np.argmax(e[lo:hi]))
    if e[k] - np.median(e[:max(lo, 10)]) < 9.0:
        return None
    # the first of the milliseconds that belong to it: one truck may come down before the other, and the first is the moment (but not what was before the picture)
    i = k
    while i > lo and e[max(lo, i - 12):i].max() > e[k] - 8.0:
        i = max(lo, i - 12) + int(np.argmax(e[max(lo, i - 12):i] > e[k] - 8.0))
    j0 = max(lo, int((t - 0.004) * 1000) - a // h)
    if i > j0 and (e[j0:i] > e[k] - 8.0).any():
        i = j0 + int(np.argmax(e[j0:i] > e[k] - 8.0))
    f = np.abs(y[i * h:(i + 1) * h])
    j = int(np.argmax(f > 0.3 * f.max()))
    return (a + i * h + j) / SR


def rows(x, events, kinds=KINDS):
    out = []
    for e in events:
        if e.get("e") in kinds and "frame" in e:
            t = e["frame"] / 60.0
            b = blow(x, t)
            if b is not None:
                out.append(dict(e=e["e"], t=t, late=b - t, kind=e.get("kind", "")))
    return out


def main():
    by, n = {}, {}
    args, kinds = sys.argv[1:], KINDS
    if "--kinds" in args:
        i = args.index("--kinds")
        kinds = tuple(args[i + 1].split(","))
        args = args[:i] + args[i + 2:]
    for d in args:
        for w in sorted(Path(d).glob("*_skate.wav")):
            ev = json.load(open(w.with_name(w.name.replace("_skate.wav", ".json"))))
            ev = ev["events"] if isinstance(ev, dict) else ev
            for e in ev:
                if e.get("e") in kinds and "frame" in e:
                    n[e["e"]] = n.get(e["e"], 0) + 1
            for q in rows(alib.load(w), ev, kinds):
                by.setdefault(q["e"], []).append(q["late"])
    for k in n:
        v = np.array(by.get(k, [np.nan])) * 1000
        print("%-8s a blow at %3d of %3d  middle %5.1f ms  10..90 %%: %5.1f..%5.1f  within 10 ms of its picture: %3.0f %%" % (k, len(by.get(k, [])), n[k], np.median(v), *np.percentile(v, [10, 90]), 100 * np.mean((v > -10) & (v < 16.7 + 10))))


if __name__ == "__main__":
    main()
