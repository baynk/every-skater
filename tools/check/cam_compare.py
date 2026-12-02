#!/usr/bin/env python3
"""What cam_see.gd said of the same recorded plays with two filmers, side by side.

    tools/check/cam_compare.py BEFORE.txt AFTER.txt [BEFORE2.txt AFTER2.txt ...]        (outputs of cam_see.gd)
Every column: how often it was seen, in brackets the longest of them in pictures."""
import re
import sys


def read(path):
    d = {}
    for line in open(path):
        m = re.match(r"^  ([a-z, ]+?)\s+(\d+)\s+([\d.]+)\s+([\d.]+)\s+(\d+) pictures, ([\d.]+)$", line)
        if m:
            d[m.group(1)] = (int(m.group(2)), float(m.group(4)), int(m.group(5)))
    return d


pairs = [(read(a), read(b)) for a, b in zip(sys.argv[1::2], sys.argv[2::2])]
kinds = []
for a, b in pairs:
    for k in list(a) + list(b):
        if k not in kinds:
            kinds.append(k)
for k in kinds:
    print("%-16s" % k + "   ".join("%4d (%3d) -> %3d (%3d)" % (a.get(k, (0, 0, 0))[0], a.get(k, (0, 0, 0))[2], b.get(k, (0, 0, 0))[0], b.get(k, (0, 0, 0))[2]) for a, b in pairs))
