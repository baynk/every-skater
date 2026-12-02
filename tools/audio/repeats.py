#!/usr/bin/env python3
"""How often the same recording is heard again within ten seconds.

  .venv/bin/python -I tools/audio/repeats.py DIR_OR_PLAYED.json ... [--secs 10] [--json OUT]

Reads NAME_played.json of render_sound.py (what was started when: {t, cat, file, db, pitch}). Loops (roll_*) are not in it: they hand over by
themselves (t27). Prints for every kind: how often it was heard, how many recordings did it, how often one came again within --secs, and
how often it was the very one before.
"""
import argparse, json, sys
from collections import defaultdict
from pathlib import Path


def count(played, secs=10.0):
    """played: one run, [{t, cat, file}] in order. -> {cat: [heard, recordings, again within secs, twice running]}"""
    last, before, n, again, twice, files = {}, {}, defaultdict(int), defaultdict(int), defaultdict(int), defaultdict(set)
    for p in played:
        c, f, t = p["cat"], p["file"], p["t"]
        n[c] += 1
        files[c].add(f)
        if f in last and 0 <= t - last[f] < secs:
            again[c] += 1
        if before.get(c) == f:
            twice[c] += 1
        last[f] = t
        before[c] = f
    return {c: [n[c], len(files[c]), again[c], twice[c]] for c in n}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("what", nargs="+")
    ap.add_argument("--secs", type=float, default=10.0)
    ap.add_argument("--json", default="")
    a = ap.parse_args()
    fs = []
    for w in a.what:
        p = Path(w)
        fs += sorted(p.glob("*_played.json")) if p.is_dir() else [p]
    tot, files = defaultdict(lambda: [0, 0, 0, 0]), defaultdict(set)
    for f in fs:
        d = json.load(open(f))
        for c, v in count(d, a.secs).items():
            for i in (0, 2, 3):
                tot[c][i] += v[i]
        for p in d:
            files[p["cat"]].add(p["file"])
    print("%d runs; the same recording again within %g s" % (len(fs), a.secs))
    print("%-16s %6s %10s %6s %6s %6s" % ("kind", "heard", "recordings", "again", "share", "twice running"))
    for c in sorted(tot, key=lambda c: -tot[c][0]):
        tot[c][1] = len(files[c])
        print("%-16s %6d %10d %6d %5.1f%% %6d" % (c, tot[c][0], tot[c][1], tot[c][2], 100.0 * tot[c][2] / tot[c][0], tot[c][3]))
    n, g = sum(v[0] for v in tot.values()), sum(v[2] for v in tot.values())
    print("%-16s %6d %10d %6d %5.1f%%" % ("all", n, sum(v[1] for v in tot.values()), g, 100.0 * g / max(n, 1)))
    if a.json:
        Path(a.json).write_text(json.dumps({"runs": [f.name for f in fs], "secs": a.secs, "kinds": tot}, indent=1) + "\n")


if __name__ == "__main__":
    main()
