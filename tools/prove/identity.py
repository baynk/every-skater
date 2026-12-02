#!/usr/bin/env python3
"""Which rows of two runs of these programs give the same numbers to the last one (what took time, what was kept as an example and which version it was are not asked).
   identity.py BEFORE_FOLDER_OF_ROWS NOW_FOLDER_OF_ROWS
On the same simulation and level all of them do (the programs are deterministic; what stops by the clock has another number of runs). On another simulation those that do are the ones its change did not reach."""
import glob
import json
import os
import re
import sys

KINDS = (("surf", "chunk", "chunks of A"), ("edges", "id", "edges of B"), ("walls", "chunk", "chunks of the walls"), ("stand", "i", "places of standing"), ("wild", "run", "runs of the wild players"), ("falls", "chunk", "chunks of the falls"),
         ("session", "run", "runs of the game's own session"), ("bots", "key", "whole runs of D"))
NOT_ASKED = {"secs", "ms", "errors", "error_texts", "examples", "level", "sim", "skips", "cells", "n_shares"}


def strip(x):
    if isinstance(x, dict):
        return {k: strip(v) for k, v in x.items() if k not in NOT_ASKED}
    if isinstance(x, list):
        return [strip(v) for v in x]
    return x


def rows(folder, kind, key):
    by = {}
    for f in glob.glob(os.path.join(folder, "%s_*_v*_*of*.jsonl" % kind)):
        if os.path.getsize(f):
            by.setdefault(re.sub(r"_\d+of\d+\.jsonl$", "", f), []).append(f)
    if not by:
        return {}
    newest = max(by, key=lambda v: max(os.path.getmtime(f) for f in by[v]))
    out = {}
    for f in by[newest]:
        for l in open(f):
            try:
                r = json.loads(l)
            except ValueError:
                continue
            if key in r:
                out[r[key]] = strip(r)
    return out


def compare(before, now):
    got = {}
    for kind, key, _ in KINDS:
        a, b = rows(before, kind, key), rows(now, kind, key)
        both = sorted(set(a) & set(b), key=str)
        if not both:
            continue
        other = [k for k in both if a[k] != b[k]]
        got[kind] = {"both": len(both), "same": len(both) - len(other), "other": other[:40]}
    return got


def text(r, name):
    out = []
    for kind, _, what in KINDS:
        if kind in r:
            q = r[kind]
            out.append("%d of %d %s give the same numbers to the last one as %s%s" % (q["same"], q["both"], what, name, "" if not q["other"] else " (others: %s%s)" % (", ".join(str(x) for x in q["other"][:12]), " ..." if len(q["other"]) > 12 else "")))
    return out


if __name__ == "__main__":
    if len(sys.argv) != 3:
        print(__doc__)
        sys.exit(2)
    print("\n".join(text(compare(sys.argv[1], sys.argv[2]), sys.argv[1])))
