#!/usr/bin/env python3
"""Where somebody has to be sent on purpose: the places that A's energy says somebody could get out at (C and D had what it takes near them) and nobody was sent to yet.
    tools/prove/ways_had.py WORK [--most 8] [--tries 36000]      one "x,y,z" a line, nothing if there is none (or if A, C or D are missing)"""
import argparse, glob, os, re, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import merge


def main():
    p = argparse.ArgumentParser()
    p.add_argument("work")
    p.add_argument("--most", type=int, default=8)
    p.add_argument("--tries", type=int, default=1)
    a = p.parse_args()
    keys = {m.groups() for m in (re.match(r"surf_([0-9a-f]+)_([0-9a-f]+)_v", os.path.basename(f)) for f in glob.glob(os.path.join(a.work, "surf_*.jsonl"))) if m}
    if len(keys) != 1:
        sys.exit("no A, or A of more than one level or simulation: %s" % sorted(keys) if keys else 0)
    got = merge.ways(a.work, *keys.pop(), tempfile.mkdtemp())
    for q in merge.to_search(got[0], a.tries)[:a.most] if got else []:
        print("%.2f,%.2f,%.2f" % tuple(q))


if __name__ == "__main__":
    main()
