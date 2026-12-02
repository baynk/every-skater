#!/usr/bin/env python3
"""One search of a route with one seed (make_runs.py's first part), for a ticket of ticket.py:

    one_search.py OUT ROUTE SEED SECONDS --snap SNAPr [--routes FILE] [--book FILE] [--ticks 12000000] [--width 24] [--judge new]

Writes OUT/ROUTE/s<SEED>; what the other routes have so far (OUT/best) is worth less in it. Ends with 3 as long as it is put aside, then OUT/best has the best of
each route and it ends with 0.
"""
import argparse
import os
import subprocess
import sys

import make_runs as m


def options(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("route")
    ap.add_argument("seed", type=int)
    ap.add_argument("seconds", type=float)
    ap.add_argument("--snap", required=True)
    ap.add_argument("--routes", default=os.path.join(m.ROOT, "tools/director/routes_starts.json"))
    ap.add_argument("--book", default="")
    ap.add_argument("--cache", default=os.path.join(m.ROOT, "work/director/cache"))
    ap.add_argument("--look", type=int, default=300000)
    ap.add_argument("--ticks", type=int, default=12000000)
    ap.add_argument("--width", type=int, default=24)
    ap.add_argument("--judge", default="new")
    a = ap.parse_args(argv)
    for k in ("out", "snap", "routes", "cache"):
        setattr(a, k, os.path.abspath(getattr(a, k)))
    a.book = os.path.abspath(a.book) if a.book else ""
    a.editor, a.short, a.chunk, a.longest, a.piece = False, False, 0, int(a.seconds) + 10, max(20, int(a.seconds))
    return a


def main():
    a = options()
    out, cmd = m.command(a, a.route, "s%d" % a.seed, os.path.join(a.out, "best"), "")
    os.makedirs(out, exist_ok=True)
    os.makedirs(os.path.join(a.out, "best"), exist_ok=True)
    with open(os.path.join(out, "log.txt"), "a") as f:
        c = subprocess.run(cmd, stdout=f, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL).returncode
    if c == 0:
        s = m.state(a.out, [a.route])
        m.keep_best(a, s)
        b = s[a.route]["best"]
        print("%s s%d: best %.1f, %d points (%s)" % (a.route, a.seed, b["value"], b["total"], b["part"]) if b else "%s s%d: no run" % (a.route, a.seed))
    return c


if __name__ == "__main__":
    sys.exit(main())
