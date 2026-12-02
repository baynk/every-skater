#!/usr/bin/env python3
"""What same_build.gd said of tapes (files with its output), beside what their own files say: the total, and where it ended, to the last digit.
    same_table.py TAPE.json=OUTPUT.txt [...]"""
import json
import re
import sys

bad = 0
for a in sys.argv[1:]:
    t, o = a.split("=", 1)
    d = json.load(open(t))
    for l in open(o):
        m = re.match(r"debug (\w+): total (\d+) .*? falls (\d+), ([\d.]+) s: .*?pos ([-\d.]+) ([-\d.]+) ([-\d.]+)", l)
        if not m:
            continue
        pos = [float(x) for x in m.groups()[4:7]]
        off = max(abs(x - y) for x, y in zip(pos, d["end"]))
        ok = int(m.group(2)) == d["total"] and m.group(3) == "0" and off < 1e-6
        bad += not ok
        print("%-22s %-8s total %s (said %d), end %s off by %.1e m: %s" % (t.split("/")[-1], "editor" if m.group(1) == "true" else "release", m.group(2), d["total"], " ".join(m.groups()[4:7]), off, "the same" if ok else "NOT THE SAME"))
sys.exit(1 if bad else 0)
