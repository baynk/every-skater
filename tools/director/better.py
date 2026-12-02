#!/usr/bin/env python3
"""One piece of making the best run of a route better (what make_runs.py does in its second part), for a ticket of ticket.py:

    better.py OUT ROUTE SECONDS --snap SNAPr [--routes FILE] [--book FILE] [--look 300000] [--most 40] [--judge new] [--from 0]

OUT/ROUTE/p<k> is written, OUT/ROUTE/best/ROUTE.json and OUT/best/ROUTE_s1_0.json are the best of all there is. The piece ends itself after SECONDS - 36
(a window that is begun may take half a minute). Ends with 3 as long as there is more to do (--most pieces; four running that gain nothing), else with 0.
"""
import argparse
import os
import subprocess
import sys

import make_runs as m

ap = argparse.ArgumentParser()
ap.add_argument("out")
ap.add_argument("route")
ap.add_argument("seconds", type=float)
ap.add_argument("--snap", required=True)
ap.add_argument("--routes", default=os.path.join(m.ROOT, "tools/director/routes_ten.json"))
ap.add_argument("--book", default="")
ap.add_argument("--cache", default=os.path.join(m.ROOT, "work/director/cache"))
ap.add_argument("--look", type=int, default=300000)
ap.add_argument("--width", type=int, default=6)
ap.add_argument("--most", type=int, default=40)
ap.add_argument("--judge", default="new")
ap.add_argument("--from", dest="first", type=float, default=0.0)
a = ap.parse_args()
for k in ("out", "snap", "routes", "cache"):
    setattr(a, k, os.path.abspath(getattr(a, k)))
a.book = os.path.abspath(a.book) if a.book else ""
a.editor, a.short, a.ticks, a.chunk, a.longest = False, False, 0, 100000000, int(a.seconds)
a.piece = max(20, int(a.seconds) - 36) + 16            # (command() takes 16 off)
s = m.state(a.out, [a.route])
m.keep_best(a, s)
p = m.polished(s[a.route])
if s[a.route]["best"] is None or len(p) >= a.most or (len(p) >= 4 and all(g < 0.3 for _, g in p[-4:])):
    print("nothing more: %s" % p)
    sys.exit(0)
part = "p%03d" % (len(p) + 1)
out, cmd = m.command(a, a.route, part, os.path.join(a.out, "best"), "")
if a.first:
    cmd += ["--from", str(a.first)]
os.makedirs(out, exist_ok=True)
with open(os.path.join(out, "log.txt"), "a") as f:
    c = subprocess.run(cmd, stdout=f, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL).returncode
s = m.state(a.out, [a.route])
m.keep_best(a, s)
b = s[a.route]["best"]
print("%s %s: ended with %d; best %.1f, %d points (%s)" % (a.route, part, c, b["value"], b["total"], b["part"]))
sys.exit(3)
