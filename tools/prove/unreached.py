#!/usr/bin/env python3
"""Which of A's faults only a start by the program can have had: of every example of a fault that is judged, whether anybody in C, D and E (rows reach_*.jsonl) had the speed and height for where it began, with a
margin.   unreached.py FOLDER_OF_SURF_ROWS REACH_FOLDER [REACH_FOLDER ...] [--margin 0.5] [--least 100] [--more FOLDER] [--out FILE.json]
--least: with fewer hours of skating than this (100) nothing is excused: that nobody had the height says nothing while hardly anybody has skated (before C and D have run).
(rows reach_wild_* and reach_session_* are left out: prove_wild.gd and prove_session.gd begin their players up to five metres over an edge and at up to 14 m/s, which is the program's height and speed as much as A's is.)
--more: chunks run again with every example kept; they stand for those of the folder where they count the same.
A group (check, thing) is "unreached" only if every one of its hits has an example and none of them could have been had; what is not kept counts as a fault."""
import collections
import glob
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import could  # noqa: E402

LEAST = 100.0               # hours of skating in C and D, under which nothing is excused

# (players whose start, up to five metres over an edge and at up to 14 m/s, is the program's: prove_wild.gd, and the players of the game's own session, who are begun by the same code)
PROGRAMS_OWN = ("reach_wild_", "reach_session_")
JUDGED = ("through body", "through board", "through legs", "inside", "sunk", "below")


def grid_of(folders):
    grid, secs = {}, 0.0
    for d in folders:
        for f in glob.glob(os.path.join(d, "reach_*.jsonl")):
            if os.path.basename(f).startswith(PROGRAMS_OWN):
                continue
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


def rows_in(folder):
    for f in sorted(glob.glob(os.path.join(folder, "surf_*.jsonl"))):
        for line in open(f):
            try:
                yield json.loads(line)
            except ValueError:
                continue


def look(folder, reach, margin, more="", least=0.0):
    grid, secs = grid_of(reach)
    asked = secs > 0.0 and secs >= least * 3600.0
    whole = {}
    for r in rows_in(more) if more else ():
        for k, q in r["faults"].items():
            whole[(r["chunk"], k)] = q
    by = collections.OrderedDict()
    for r in rows_in(folder):
        for key, q in r["faults"].items():
            if q["check"] not in JUDGED:
                continue
            w = whole.get((r["chunk"], key))
            if w is not None and int(w["n"]) == int(q["n"]):
                q = w
            k = (q["check"], q["object"])
            o = by.setdefault(k, {"check": q["check"], "object": q["object"], "n": 0, "examples": 0, "could": 0, "needs": None, "most": None, "unreached": False, "runs": [], "hours": round(secs / 3600.0, 1)})
            o["n"] += int(q["n"])
            for e in q["examples"]:
                o["examples"] += 1
                run = [r["chunk"], int(e["run"].get("seed", -1))]
                if run not in o["runs"]:
                    o["runs"].append(run)
                needs, most, _ = could.judge(e, grid)
                if o["needs"] is None or needs < o["needs"]:
                    o["needs"] = round(needs, 2)
                if most is not None and (o["most"] is None or most > o["most"]):
                    o["most"] = most
                if most is not None and most + margin >= needs:
                    o["could"] += 1
    out = sorted(by.values(), key=lambda o: (o["check"], o["object"]))
    for o in out:
        o["unreached"] = asked and o["examples"] >= o["n"] and o["could"] == 0
    return out


def main(a):
    margin, outfile, more, rest, least = 0.5, "", "", [], LEAST
    it = iter(a)
    for x in it:
        if x == "--margin":
            margin = float(next(it))
        elif x == "--out":
            outfile = next(it)
        elif x == "--least":
            least = float(next(it))
        elif x == "--more":
            more = next(it)
        else:
            rest.append(x)
    out = look(rest[0], rest[1:], margin, more, least)
    if outfile:
        json.dump({"margin": margin, "reach": rest[1:], "groups": out}, open(outfile, "w"), indent=1)
    for o in out:
        print("%-14s %-28s %4d hits, %3d with an example; %s" % (o["check"], o["object"], o["n"], o["examples"],
              "nobody had the height (%s m needed at least, the most anybody had near: %s m)" % (o["needs"], o["most"]) if o["unreached"] else
              "could: %d" % o["could"] if o["hours"] > 0 and o["hours"] >= least else "not judged: %.1f hours of skating, %.0f asked" % (o["hours"], least)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]) if len(sys.argv) > 2 else (print(__doc__) or 2))
