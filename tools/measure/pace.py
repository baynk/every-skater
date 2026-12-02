#!/usr/bin/env python3
"""Pace of play from tools/measure/pace.csv (trick strings) and segments.csv (play time).

  pace.py            prints per clip and per game: tricks per 10 s, obstacles per 10 s, seconds between
                     obstacles, bails per minute, tricks per combo, densest 10 s.
An obstacle is anything that needs a piece of the level: a grind, slide, lip trick, wallride, wallie,
wallplant, spine transfer, vert air (a grab or spin named with a degree number, or a special air), boneless
off a lip is not counted. Flip tricks, manuals and reverts need only ground.
"""
import json
import os
import re
import sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OBST = re.compile(r"50-50|grind|slide|lip|wallride|wallie|wallplant|spine|kissed|indy|melon|japan|stiffy|cannonball|the 900|mctwist|tailgrab|acid|double heelflip|triple heelflip|360 shove|grind\?", re.I)
FLIP_ONLY = re.compile(r"^(pop shove-it|impossible|double impossible|kickflip|heelflip|hardflip|laserflip|180 heelflip|180 kickflip|180 varial kickflip|inward heelflip|360 inward heelflip|360 double kickflip|manual|nose manual|fs revert|bs revert|boneless|no comply|180 ollie|trick\?|manual\?|impossible\?)$", re.I)
# spins/flips that were vert airs in this footage although the name alone does not say so
AIR_NAMES = {"720 Double Heelflip", "540 Double Heelflip", "360 Double Heelflip", "540 Triple Heelflip", "360 Triple Kickflip", "360 Shove-It", "360 Double Impossible"}


def load():
    seg, rows = {}, []
    for l in open(os.path.join(HERE, "segments.csv")):
        if l.startswith(("#", "clip")):
            continue
        c, a, b = l.strip().split(",")[:3]
        seg.setdefault(c, []).append((int(a), int(b)))
    for l in open(os.path.join(HERE, "pace.csv")):
        if l.startswith("#") or not l.strip():
            continue
        c, a, b, it, out = l.strip().split("|")
        rows.append((c, int(a), int(b), it.split(","), out))
    return seg, rows


def is_obstacle(n):
    if n in AIR_NAMES:
        return True
    if FLIP_ONLY.match(n):
        return False
    return bool(OBST.search(n))


def main():
    seg, rows = load()
    fps = 59.94
    res = {}
    for game, clips in (("thps34", ["thps34-pc-a", "thps34-pc-b", "thps34-pc-c"]), ("thps12", ["thps12-pc-a", "thps12-pc-b"])):
        tot = dict(t=0, tricks=0, gaps=0, obst=0, bails=0, combos=0)
        for c in clips:
            t = sum(b - a for a, b in seg[c]) / fps
            R = [r for r in rows if r[0] == c]
            tr = sum(1 for r in R for n in r[3] if not n.endswith("(g)"))
            gp = sum(1 for r in R for n in r[3] if n.endswith("(g)"))
            ob = sum(1 for r in R for n in r[3] if not n.endswith("(g)") and is_obstacle(n))
            bl = sum(1 for r in R if r[4].startswith("bailed"))
            res[c] = dict(play_s=round(t, 1), tricks=tr, gaps=gp, obstacles=ob, bails_in_tricks=bl, combos=len(R), tricks_per_10s=round(10 * tr / t, 2), s_per_obstacle=round(t / ob, 2))
            print(c, res[c])
            for k, v in zip(("t", "tricks", "gaps", "obst", "bails", "combos"), (t, tr, gp, ob, bl, len(R))):
                tot[k] += v
        res[game] = dict(play_s=round(tot["t"], 1), tricks=tot["tricks"], gaps=tot["gaps"], obstacles=tot["obst"], bails=tot["bails"], combos=tot["combos"],
                         tricks_per_10s=round(10 * tot["tricks"] / tot["t"], 2), items_per_10s=round(10 * (tot["tricks"] + tot["gaps"]) / tot["t"], 2),
                         s_per_obstacle=round(tot["t"] / tot["obst"], 2), tricks_per_combo=round(tot["tricks"] / tot["combos"], 2))
        print(game, res[game])
    dense = []
    for c, a, b, it, out in rows:
        n = sum(1 for x in it if not x.endswith("(g)"))
        o = sum(1 for x in it if not x.endswith("(g)") and is_obstacle(x))
        if n >= 5 and (b - a) > 200:
            d = (b - a) / fps
            dense.append((c, a, b, n, round(10 * n / d, 1), o, round(d / max(o, 1), 2), out))
    print("combos of five or more tricks: clip from to tricks tricks/10s obstacles s/obstacle")
    for d in dense:
        print("  ", *d)
    x = np.array([d[4] for d in dense])
    y = np.array([d[6] for d in dense])
    res["dense"] = dict(tricks_per_10s=dict(mean=round(float(x.mean()), 1), min=float(x.min()), max=float(x.max()), n=len(x)), s_per_obstacle=dict(mean=round(float(y.mean()), 2), min=float(y.min()), max=float(y.max()), n=len(y)), list=dense)
    print(res["dense"]["tricks_per_10s"], res["dense"]["s_per_obstacle"])
    if len(sys.argv) > 1:
        json.dump(res, open(sys.argv[1], "w"), indent=1)


if __name__ == "__main__":
    main()
