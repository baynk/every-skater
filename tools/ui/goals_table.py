#!/usr/bin/env python3
"""The sixty goals on one simulation: who meets them, how often, how soon. One table out of what the programs wrote.

  goals_table.py DIR [--out FILE.txt] [--json FILE.json]

DIR holds (what is not there is left out):
  bots*.jsonl, tapes*.jsonl, lines*.jsonl   of game/tests/goals_bots.gd: a row a run, with the second every goal was met at
  counts.json    of goals_try.gd --count 1: so many goes at a goal by one move, drawn at random, whatever comes of them
  tries*.jsonl   of goals_try.gd: a goal that was gone for, the first ways it was met
  again.json     of goals_try.gd --again: the tapes of earlier simulations that still meet their goal
  shaken*.json   of goals_try.gd --shake: the shortest tapes by hands up to 0.1 s early or late with every press
The columns:
  goes     of the goes at it by one move, how many met it
  shaken   of the plays by shaken hands, how many met it (the steering corrected by sight; by the clock)
  goers    of the bots' runs of two minutes that go from thing to thing (varied, linker, seeker), how many met it
  presses  of the bots' runs that press anything, or hold Pop or Lock all the time, and steer at nothing, how many met it in the first minute
  aims     of the bots' runs that steer at things without a fault (they know where everything is, and keep every balance), but hold or time the buttons badly, how many
           met it in the first minute
  two      of both, how many met it in two minutes
  lines    of the lines the prover's search has found (planned, with presses that may be 0.1 s off), how many meet it
  tapes    of the director's taped runs, how many meet it
  seen     on this simulation by anything at all
"""
import glob
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import goal_lines

GOERS = ("varied", "linker", "seeker")


def rows(d, name):
    out = []
    for f in sorted(glob.glob(os.path.join(d, name))):
        out += [json.loads(l) for l in open(f) if l.strip()]
    return out


def one(d, name):
    out = {}
    for f in sorted(glob.glob(os.path.join(d, name))):
        out.update(json.load(open(f)))
    return out


def aims(r):
    return r["aims"] if "aims" in r else "at things" in r["bot"] or r["bot"].startswith("poor")


def main():
    a = sys.argv[1:]
    out = a[a.index("--out") + 1] if "--out" in a else ""
    js = a[a.index("--json") + 1] if "--json" in a else ""
    d = a[0]
    # (a run that has been looked at again, because a goal was changed after it, counts as it was looked at last)
    bots = list({r["key"]: r for r in rows(d, "bots*.jsonl") + rows(d, "again_bots*.jsonl")}.values())
    goers = [r for r in bots if r["bot"].split("@")[0] in GOERS]
    fresh = [r for r in bots if r["bot"].split("@")[0] not in GOERS]
    lines, tapes, tries = rows(d, "lines*.jsonl"), rows(d, "tapes*.jsonl"), rows(d, "tries*.jsonl")
    counts, shaken = one(d, "counts*.json"), one(d, "shaken*.json")
    again = one(d, "again*.json").get("goals", {})
    # (a short tape is followed by standing still until the run is over: that is no run of two minutes)
    for x in tapes + lines:
        if x["secs"] < 100:
            x["met"].pop("clean", None)
    table = []
    for g in goal_lines.goals():
        i = g["id"]
        r = {"id": i, "zone": g["zone"], "text": g["text"]}
        c, s = counts.get(i), shaken.get(i)
        r["goes"] = [c["met"], c["goes"]] if c else None
        r["shaken"] = [s["sight"], s["plain"], s["n"]] if s else None
        r["goers"] = [sum(i in x["met"] for x in goers), len(goers)]
        r["presses"] = [sum(x["met"].get(i, 1e9) <= 60 for x in fresh if not aims(x)), sum(not aims(x) for x in fresh)]
        r["aims"] = [sum(x["met"].get(i, 1e9) <= 60 for x in fresh if aims(x)), sum(aims(x) for x in fresh)]
        r["two"] = [sum(i in x["met"] for x in fresh), len(fresh)]
        r["who"] = sorted({x["bot"] for x in fresh if x["met"].get(i, 1e9) <= 60})
        r["lines"] = [sum(i in x["met"] for x in lines), len(lines)]
        r["tapes"] = [sum(i in x["met"] for x in tapes), len(tapes)]
        r["tries"] = sum(x["goal"] == i for x in tries)
        r["again"] = bool(again.get(i, {}).get("by"))
        r["seen"] = bool(r["again"] or r["tries"] or (c and c["met"]) or (s and s["sight"] + s["plain"]) or r["goers"][0] or r["two"][0] or r["lines"][0] or r["tapes"][0])
        table.append(r)

    def of(p):
        return "-" if not p or not p[-1] else "/".join(str(int(x)) for x in p[:-1]) + " of %d" % p[-1]

    L = ["runs: %d by bots that go from thing to thing, %d by bots that press, hold or time it badly (two minutes each), %d lines of the search, %d taped runs" % (len(goers), len(fresh), len(lines), len(tapes)), ""]
    L.append("%-15s %-47s %-9s %-11s %-10s %-10s %-10s %-10s %-9s %-8s %s" % ("goal", "text", "goes", "shaken", "goers", "presses", "aims", "two", "lines", "tapes", "seen"))
    for r in table:
        L.append("%-15s %-47s %-9s %-11s %-10s %-10s %-10s %-10s %-9s %-8s %s" % (r["id"], r["text"], of(r["goes"]), of(r["shaken"]), of(r["goers"]), of(r["presses"]), of(r["aims"]), of(r["two"]), of(r["lines"]), of(r["tapes"]), "yes" if r["seen"] else "NO"))
    L.append("")
    L.append("seen on this simulation: %d of %d; not: %s" % (sum(r["seen"] for r in table), len(table), ", ".join(r["id"] for r in table if not r["seen"]) or "none"))
    for k, what in (("presses", "by somebody who presses anything and steers at nothing"), ("aims", "by somebody who steers at things and times nothing")):
        L.append("in the first minute %s: " % what + (", ".join("%s (%s)" % (r["id"], of(r[k])) for r in table if r[k][0]) or "none"))
    t = "\n".join(L) + "\n"
    print(t)
    if out:
        open(out, "w").write(t)
    if js:
        json.dump(table, open(js, "w"), indent=1)


main()
