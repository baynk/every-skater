#!/usr/bin/env python3
"""A's rows of two runs on the same chunks, the counts of every kind of fault beside each other (the kinds that differ, and the drawn ones always).
  tools/prove/ab_of_two.py FOLDER_BEFORE FOLDER_NOW"""
import collections
import glob
import json
import os
import sys


def rows(folder):
    got = {}
    for f in sorted(glob.glob(os.path.join(folder, "surf_*.jsonl"))):
        for line in open(f):
            try:
                r = json.loads(line)
            except ValueError:
                continue
            got[r["chunk"]] = r
    return got


def counts(rs):
    hits, runs = collections.Counter(), collections.Counter()
    for r in rs.values():
        for q in r["faults"].values():
            hits[q["check"]] += q["n"]
        for k, q in r.get("failed", {}).items():
            runs[k] += sum(q.values())
    return hits, runs


def main(a):
    now = rows(a[1])
    was = {k: r for k, r in rows(a[0]).items() if k in now}
    print("%d chunks in both" % len(was))
    (bh, br), (nh, nr) = counts(was), counts({k: now[k] for k in was})
    for k in sorted(set(bh) | set(nh)):
        if bh[k] != nh[k] or "drawn" in k or k == "eye jump":
            print("%-30s hits %6d -> %6d   runs %6d -> %6d" % (k, bh[k], nh[k], br[k], nr[k]))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]) if len(sys.argv) > 2 else (print(__doc__) or 2))
