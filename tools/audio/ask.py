#!/usr/bin/env python3
"""Ask the validated listening model (listen.py) about ten-second stretches of long recordings.

  .venv/bin/python -I tools/audio/ask.py FILE [FILE ...] [--secs 10] [--every 10] [--from 1] [--mix NAME=skate:-1.8,place:-1.8,music:-6.2 ...] [--json OUT]

Without --mix every FILE is heard as it is. With --mix (may be given more than once) FILE is NAME.wav/.flac of render_sound.py and its stems
NAME_skate, NAME_place, NAME_music are mixed anew with those gains (dB; left out = not there), to see what a level does before it is built.
Every stretch is heard blind: only its samples reach the model, conditioned as in its validation (low-pass, one AAC round trip, same peak).
Prints p(real skateboarding, other real sound, synthetic, video game) and the median and the lowest p(real) of every mix.
"""
import argparse, json, sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib

SR = alib.SR


def stem(path, what):
    p = Path(path)
    for ext in (".flac", ".wav"):
        f = p.with_name(f"{p.stem}_{what}{ext}")
        if f.exists():
            return alib.load(f)
    raise SystemExit(f"no {what} stem beside {p}")


def mixed(path, gains, limit=-1.0):
    """Stems with gains in dB, and the same ceiling as the game's limiter (sample peak, nothing finer)."""
    out = None
    for what, db in gains.items():
        x = stem(path, what) * 10 ** (db / 20)
        if out is None:
            out = x
        else:
            n = min(len(out), len(x))
            out = out[:n] + x[:n]
    c = 10 ** (limit / 20)
    return np.clip(out, -c, c)


def stretches(x, secs, every, start):
    n = int(secs * SR)
    t = start
    while int(t * SR) + n <= len(x):
        yield t, x[int(t * SR):int(t * SR) + n]
        t += every


def ask(ears, P, xs, batch=8):
    """[[real, other, synth, game], ...] for a list of sounds (48 kHz)."""
    from listen import probe_x, probe_predict
    out = []
    for i in range(0, len(xs), batch):
        part = [alib.condition(x if x.ndim == 1 else x.mean(axis=1)) for x in xs[i:i + batch]]
        f = ears.embed(part)
        out += [[float(v) for v in r] for r in probe_predict(probe_x(f, ears.tag.ix), P)]
    return out


def main():
    from listen import Ears, PROBE
    ap = argparse.ArgumentParser()
    ap.add_argument("files", nargs="+")
    ap.add_argument("--secs", type=float, default=10.0)
    ap.add_argument("--every", type=float, default=10.0)
    ap.add_argument("--from", dest="start", type=float, default=1.0)
    ap.add_argument("--mix", action="append", default=[])
    ap.add_argument("--json", default="")
    a = ap.parse_args()
    mixes = {}
    for m in a.mix or ["as it is="]:
        n, _, g = m.partition("=")
        mixes[n] = {k: float(v) for k, v in (q.split(":") for q in g.split(",") if q)}
    ears = Ears()
    P = {k: v for k, v in np.load(PROBE, allow_pickle=False).items()}
    rows = []
    for name, gains in mixes.items():
        for f in a.files:
            x = mixed(f, gains) if gains else alib.load(f)
            got = list(stretches(x, a.secs, a.every, a.start))
            for (t, y), p in zip(got, ask(ears, P, [y for _, y in got])):
                rows.append({"mix": name, "file": str(f), "t": t, "p": [round(v, 3) for v in p], "lufs": round(float(alib.lufs(y)), 1)})
                print("%-14s %-34s @%5.1f  real %.2f other %.2f synth %.2f game %.2f  %.1f LUFS" % (name, Path(f).name, t, *p, rows[-1]["lufs"]), flush=True)
    for name in mixes:
        r = [q["p"][0] for q in rows if q["mix"] == name]
        print("%-14s median %.2f  lowest %.2f  under 0.5: %d of %d" % (name, float(np.median(r)), min(r), sum(v < 0.5 for v in r), len(r)))
    if a.json:
        Path(a.json).write_text(json.dumps(rows, indent=1) + "\n")


if __name__ == "__main__":
    main()
