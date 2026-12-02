#!/usr/bin/env python3
"""Ten-second windows of runs, as they were chosen (WINDOWS.json: [{"tape", "start", "what"}]), with what is in them from the tapes' own lists: windows.py WINDOWS.json DIR > windows.md"""
import json
import os
import sys

w = json.load(open(sys.argv[1]))
d = sys.argv[2]
runs = {}
print("# Ten-second windows of the skilled runs on the build of round 2\n")
print("The second is that of the run (of the tape); in the films of `rounds/02/film` the run begins at the second the film's line says. What is in a window is from the tape's own list (the game's score), not from memory.\n")
n = 0
for t in dict.fromkeys(x["tape"] for x in w):
    r = runs[t] = json.load(open(os.path.join(d, t)))
    print("## %s: %d points, %d tricks, starts at %s\n" % (t, r["total"], len([q for q in r["tricks"] if q["full"] >= 15]), r["at"].get("name", r["at"].get("id"))))
    print("| no. | from (s) | shows | tricks |")
    print("|---|---|---|---|")
    for x in (x for x in w if x["tape"] == t):
        n += 1
        s = x["start"]
        inside = [q for q in r["tricks"] if q["full"] >= 20 and q["t1"] > s + 0.2 and q["t0"] < s + 9.8]
        airs = [a for a in r["airs"] if s < a[0] - a[1] / 2 < s + 10 and a[1] >= 1.1]
        gr = [g for g in r["grinds"] if s < g[0] - g[1] / 2 < s + 10 and g[1] >= 1.2]
        more = "; ".join(["air %.2f s, %.1f m" % (a[1], a[2]) + (", %.1f m down" % a[3] if a[3] >= 1.8 else "") for a in airs] + ["on the edge %.1f s, %.0f m" % (g[1], g[2]) for g in gr])
        print("| %d | %.1f | %s%s | %s |" % (n, s, x["what"], " (" + more + ")" if more else "", "; ".join("%.1f %s%s" % (q["t0"] - s, q["name"], " [" + q["what"] + "]" if q["what"] and q["what"] not in q["name"] else "") for q in inside)))
    print()
