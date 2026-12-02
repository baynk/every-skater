#!/usr/bin/env python3
"""The final search, as tickets: writes the tasks of two lines (of ticket.py), so that two slots work at it for as long as there is something to do.

    final.py OUT --snap SNAPr [--routes tools/director/routes_starts.json] [--only "a|b"] [--seeds 1] [--lines 2] [--pieces 2] [--ticks 12000000] [--width 24] [--book FILE]
    then, for each line:  LINE_LOCK=OUT/line0.lock python3 tools/director/ticket.py loop OUT/line0 long

Every route is searched with every seed (about fifteen minutes of a slot each), the first seed of all of them before the second of any: after an hour there is a run of each.
Then the best of each is made better, so many turns of ten minutes for each (--pieces). OUT/best has the best of each route all the time. Afterwards: pick_ten.py.
"""
import argparse
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))


def tasks(out, snap, routes, names, seeds, lines, pieces, ticks, book, cache, width=12, aids=False):
    """[[(name, seconds it wants at least, command)] of each line]"""
    t = [[] for _ in range(lines)]
    more = " --snap %s --routes %s --cache %s%s" % (snap, routes, cache, " --book " + book if book else "")
    env = "env FIND_AIDS=on " if aids else ""
    for i, r in enumerate(names):
        line = t[i % lines]
        for k in range(1, seeds + 1):
            line.append(("%d_%s_s%d" % (k, r, k), 60.0, env + "python3 %s/one_search.py %s %s %d {left} --ticks %d --width %d%s" % (HERE, out, r, k, ticks, width, more)))
        line.append(("5_%s" % r, 400.0, env + "python3 %s/better.py %s %s {left} --most %d%s" % (HERE, out, r, pieces, more)))
    return t


def write(out, t):
    for i, line in enumerate(t):
        d = os.path.join(out, "line%d" % i)
        os.makedirs(d, exist_ok=True)
        for n, est, c in line:
            json.dump({"est": est, "cmd": c}, open(os.path.join(d, n + ".json"), "w"))


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--snap", required=True)
    ap.add_argument("--routes", default=os.path.join(HERE, "routes_starts.json"))
    ap.add_argument("--only", default="")
    ap.add_argument("--seeds", type=int, default=1, help="(Nov 27, from Headworks, 14 goals: three seeds of 3 M ticks and 6 states a second were worth 207, 234 and 259; one of 6 M and 12 states 314; with the judge of Nov 27 22:10 6 M and 12 states 345, 12 M and 24 states 340, but ten airs of 1.4 s and more instead of three and no wait over 2.5 s)")
    ap.add_argument("--width", type=int, default=24)
    ap.add_argument("--lines", type=int, default=2)
    ap.add_argument("--pieces", type=int, default=2)
    ap.add_argument("--ticks", type=int, default=12000000)
    ap.add_argument("--book", default="")
    ap.add_argument("--aids", action="store_true", help="the game's own help between hands and simulation is in the search (a player as the game comes): find_runs --aids on")
    ap.add_argument("--cache", default=os.path.join(ROOT, "work/director/cache"))
    a = ap.parse_args()
    names = [r["name"] for r in json.load(open(a.routes)) if not a.only or r["name"] in a.only.split("|")]
    p = os.path.abspath
    t = tasks(p(a.out), p(a.snap), p(a.routes), names, a.seeds, a.lines, a.pieces, a.ticks, p(a.book) if a.book else "", p(a.cache), a.width, a.aids)
    write(p(a.out), t)
    print("%d routes, %d tasks in %s; about %.0f minutes of a slot for the searches, %.0f for making better" % (len(names), sum(len(q) for q in t), ", ".join("%s/line%d" % (a.out, i) for i in range(len(t))), len(names) * a.seeds * 7.0 * a.ticks / 6e6, len(names) * a.pieces * 9))
    sys.exit(0)
