#!/usr/bin/env python3
"""The same moments of the same runs, in two renders of them (before and after a change), each 0.9 s alone and without music, heard by the listening model.

  .venv/bin/python -I tools/audio/paired_kinds.py BEFORE NOW [NAME ...] [--cap 10] [--json OUT]

BEFORE, NOW: folders of exact renders by tools/audio/render_sound.py or render_set.sh (films, not --live: their moments must be the same to the
hundredth). NAME: runs, run_12 run_26 run_24 run_03 run_21 when none is given. Kinds are those of listening_round2.py; at most --cap of a kind are
heard, at random but always the same ones. (Read a difference between two groups of other moments with care: the windows vary more than the sound.)
"""
import argparse, json, sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import listening_round2 as lr

RUNS = ["run_12", "run_26", "run_24", "run_03", "run_21"]


def both(a, b, length):
    """[(kind, time)] of the single moments that both runs have at the same time, to within a hundredth of a second."""
    ta = {(k, round(t, 2)) for k, t in lr.kinds_of(a, length)}
    return [(k, t) for k, t in lr.kinds_of(b, length) if (k, round(t, 2)) in ta]


def some(v, cap, seed=3):
    """At most cap of them, always the same ones."""
    return [v[i] for i in np.random.default_rng(seed).permutation(len(v))[:cap]]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("before")
    ap.add_argument("now")
    ap.add_argument("names", nargs="*")
    ap.add_argument("--cap", type=int, default=10)
    ap.add_argument("--json", default="")
    a = ap.parse_args()
    by = {}
    for n in a.names or RUNS:
        ea, eb = (json.load(open(Path(d) / (n + ".json")))["events"] for d in (a.before, a.now))
        xa, xb = (lr.mix(d, n, {k: lr.SET[k] for k in ("skate", "place")}) for d in (a.before, a.now))
        for k, t in both(ea, eb, min(len(xa), len(xb)) / lr.SR):
            by.setdefault(k, []).append((n, t, xa, xb))
    clips = []
    for k in by:
        by[k] = some(by[k], a.cap)
        for n, t, xa, xb in by[k]:
            clips += [{"k": k, "n": n, "t": t, "v": v, "x": lr.piece(x, t, 0.9), "without": []} for v, x in (("before", xa), ("now", xb))]
    got = [p for p, _ in lr.Judge().ask(clips)]
    print("| kind | moments | before, middle | now, middle | difference, mean | difference, middle |\n|---|---|---|---|---|---|")
    for k in by:
        r = {}
        for c, p in zip(clips, got):
            if c["k"] == k:
                r.setdefault((c["n"], c["t"]), {})[c["v"]] = p
        d = [q["now"][0] - q["before"][0] for q in r.values()]
        print("| %s | %d | %.2f | %.2f | %+.2f | %+.2f |" % (k, len(r), np.median([q["before"][0] for q in r.values()]), np.median([q["now"][0] for q in r.values()]), np.mean(d), np.median(d)))
    if a.json:
        Path(a.json).write_text(json.dumps([{k: c[k] for k in ("k", "n", "t", "v")} | {"p": p} for c, p in zip(clips, got)], indent=1) + "\n")


if __name__ == "__main__":
    main()
