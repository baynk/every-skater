#!/usr/bin/env python3
"""Which of A's faults could happen in play: of every example (reproductions.jsonl of a merged report) the speed and height it was started with, together as a height (m),
beside the most that anybody in C and D (rows reach_*.jsonl) ever had within 7 m of there.
  tools/prove/could.py REPRODUCTIONS.jsonl REACH_FOLDER [REACH_FOLDER ...] [--list]
"could": somebody has had as much there (10 cm more are forgiven).  "nobody there": nobody was ever within 7 m."""
import collections, glob, json, math, os, re, sys


def vec(x):
    return [float(a) for a in (re.findall(r"-?[0-9.]+(?:e-?[0-9]+)?", x) if isinstance(x, str) else x)]


def grid_of(folders):
    grid, secs = {}, 0.0
    for d in folders:
        for f in glob.glob(os.path.join(d, "reach_*.jsonl")):
            for l in open(f):
                try:
                    r = json.loads(l)
                except ValueError:
                    continue
                secs += r.get("secs", 0.0)
                for x, z, e in r["cells"]:
                    k = (int(x), int(z))
                    grid[k] = max(e, grid.get(k, -1e9))
    return grid, secs


def most_near(grid, p, far=7.0):
    n = int(far / 2) + 2
    cx, cz = int(math.floor(p[0] / 2)), int(math.floor(p[2] / 2))
    got = [grid[(x, z)] for x in range(cx - n, cx + n + 1) for z in range(cz - n, cz + n + 1) if (x, z) in grid and math.hypot(2 * x + 1 - p[0], 2 * z + 1 - p[2]) < far]
    return max(got) if got else None


def judge(e, grid):
    p, v = vec(e["run"]["pos"]), vec(e["run"]["vel"])
    needs = p[1] + sum(a * a for a in v) / (2 * 9.81)
    most = most_near(grid, p)
    return needs, most, "nobody there" if most is None else ("could" if most >= needs - 0.1 else "more than anybody had")


def main(a):
    folders = [x for x in a[1:] if not x.startswith("--")]
    grid, secs = grid_of(folders)
    print("%.1f hours of skating, %d cells of 2 m" % (secs / 3600.0, len(grid)))
    by = collections.defaultdict(collections.Counter)
    eg = {}
    for l in open(a[0]):
        e = json.loads(l)
        needs, most, word = judge(e, grid)
        k = (e["check"], e["object"])
        by[k][word] += 1
        if word == "could" and k not in eg:
            eg[k] = (needs, most, e)
    for k in sorted(by, key=lambda k: (k[0], -by[k]["could"], k[1])):
        print("%-20s %-32s could %3d   more than anybody had %3d   nobody there %3d" % (k[0], k[1], by[k]["could"], by[k]["more than anybody had"], by[k]["nobody there"]))
        if k in eg and "--list" in a:
            needs, most, e = eg[k]
            r, f = e["run"], e["fault"]
            print("      needs %.2f m, the most anybody had %.2f m; start %s pos %s vel %s up %s fwd %s seed %d %s fps %s, inputs %s; fault at tick %s, %s at %s" % (needs, most, r["kind"], r["pos"], r["vel"], r["up"], r["fwd"], int(r["seed"]), r.get("mode", ""), r.get("fps", ""), json.dumps(r["tape"])[:200], f.get("tick"), f.get("state"), f.get("pos")))


if __name__ == "__main__":
    main(sys.argv[1:])
