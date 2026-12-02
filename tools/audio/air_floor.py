#!/usr/bin/env python3
"""How quiet the air is, ours beside the films and games: the level between leaving and landing against the rolling before (dB), by how long he is up.

  .venv/bin/python -I tools/audio/air_floor.py RUNS_DIR [--stem skate|bare] [--md OUT]         (runs of render_sound.py --bare or sound_only.sh: NAME_skate.wav / NAME_bare.wav, NAME.json)
"""
import argparse, json, sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib
import hit_levels as H

SR = alib.SR
LEAST = 0.6                                      # s: shorter than that is no air


def air(x, a, z, roll):
    if z - a < LEAST:
        return None
    e = H.Sound(x).e
    n = lambda t: int(t / H.HOP)
    up = e[n(a + 0.15):n(z - 0.12)]
    r = e[n(roll[0]):n(roll[1])]
    if not len(up) or not len(r):
        return None
    return dict(air=round(float(np.median(up) - np.median(r)), 1), secs=round(z - a, 2), least=round(float(up.min() - np.median(r)), 1))


def airs(ev):
    """[(leaves, lands)] in seconds of the file; a pop or an `air` is the leaving."""
    out, off = [], None
    for e in ev:
        t = e.get("frame", 0) / 60.0
        if e["e"] in ("pop", "air"):
            off = t
        elif e["e"] == "land" and off is not None:
            if t - off >= LEAST:
                out.append((off, t))
            off = None
        elif e["e"] in ("bail", "respawn"):
            off = None
    return out


def ours(d, stem):
    R = []
    for j in sorted(Path(d).glob("*.json")):
        n = j.stem
        w = Path(d) / ("%s_%s.wav" % (n, stem))
        if n.endswith("_played") or not w.exists():
            continue
        x = alib.load(w)
        for a, z in airs(json.load(open(j))["events"]):
            q = air(x, a, z, (max(0.0, a - 0.6), a - 0.06))
            if q:
                R.append(dict(q, run=n, at=round(a, 2)))
    return R


def films():
    """The level just before a landing against the rolling before, of the labelled landings (hit_levels.py), and what is heard of them."""
    R = []
    for r in H.film_rows():
        if r.get("kind") == "land" and r.get("peak") is not None and r.get("peak_air") is not None:
            R.append(dict(air=round(r["peak"] - r["peak_air"], 1), cls=r.get("cls"), film=r.get("film")))
    return R


def show(O, F):
    L = ["| what | n | middle | 20 to 80 % |", "|---|---|---|---|"]
    fm = lambda v: "%.1f | %.1f to %.1f" % (np.median(v), np.percentile(v, 20), np.percentile(v, 80))
    for lo, hi, name in ((0.6, 0.9, "0.6 to 0.9 s up"), (0.9, 1.3, "0.9 to 1.3 s up"), (1.3, 9.0, "1.3 s and more")):
        v = [q["air"] for q in O if lo <= q["secs"] < hi]
        if v:
            L.append("| ours, air against the rolling before, %s | %d | %s |" % (name, len(v), fm(v)))
    for c in sorted({q["cls"] for q in F if q["cls"]}):
        v = [q["air"] for q in F if q["cls"] == c]
        L.append("| films, the level just before a landing (%s) against the rolling | %d | %s |" % (c, len(v), fm(v)))
    v = [q["air"] for q in F]
    L.append("| films, all landings | %d | %s |" % (len(v), fm(v)))
    return "\n".join(L)


if __name__ == "__main__":
    a = argparse.ArgumentParser()
    a.add_argument("dir")
    a.add_argument("--stem", default="bare")
    a.add_argument("--md")
    a = a.parse_args()
    o = show(ours(a.dir, a.stem), films())
    print(o)
    if a.md:
        Path(a.md).write_text(o + "\n")
