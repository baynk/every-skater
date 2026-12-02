#!/usr/bin/env python3
"""Tables of what run_all.sh made: the runs, whether the game plays them, how sturdy their lines are, who scores what.

    report.py OUT
"""
import glob
import json
import os
import sys

out = sys.argv[1]


def lines(path):
    if not os.path.exists(path):
        return []
    return [json.loads(l) for l in open(path) if l.strip()]


check = {}
for d in lines(os.path.join(out, "check.jsonl")):
    check.setdefault(d["tape"], {})[d["fps"]] = d
shake = {d["tape"]: d for d in lines(os.path.join(out, "shake.jsonl"))}

print("RUNS")
print("%-28s %7s %3s %-22s %4s %4s %4s %5s %5s %5s  %-16s %s" % ("tape", "points", "ln", "best lines", "trk", "obst", "fall", "wait", "slow", "poor", "same 30/60/120", "camera: cuts, hidden runs, out, close"))
tot = []
for p in sorted(glob.glob(os.path.join(out, "runs", "*.json"))):
    d = json.load(open(p))
    if "tricks" not in d:
        continue
    n = os.path.basename(p)
    c = check.get(n, {})
    best = sorted(d["lines_at"], key=lambda l: -l["value"])[:2]
    same = "/".join(("yes" if c[f]["same"] and c[f]["end_same"] and c[f]["falls"] == 0 else "NO") if f in c else "-" for f in (30, 60, 120))
    cam = ""
    if 60 in c:
        q = c[60]
        cam = "%d, %d (%d), %d, %d" % (len(q["cuts"]), len(q["hidden"]), sum(x[1] for x in q["hidden"]), len(q["out"]), len(q["close"]))
    print("%-28s %7d %3d %-22s %4d %4d %4d %5.1f %4.0f%% %5d  %-16s %s" % (n, d["total"], len(d["lines_at"]), ", ".join("%d x%d" % (l["value"], l["mult"]) for l in best), len(d["tricks"]), d["obstacles"], d["falls"], d["idle_most"], 100 * d["slow"], d["poor"], same, cam))
    tot.append(d["total"])
if tot:
    tot.sort()
    print("\n%d runs: %d to %d points, middle %d" % (len(tot), tot[0], tot[-1], tot[len(tot) // 2]))

if shake:
    print("\nSTURDY? every press up to 33 ms off; lines that landed, of as many tries as are told: by sight (the same plan, eyes open), steered, by the clock")
    for n in sorted(shake):
        s = shake[n]
        print("%s%s" % (n, "" if s["same"] else "  THE PLAN IS NOT THE TAPE AGAIN"))
        for l in s["lines"]:
            print("   %6.1f-%6.1f %6d x%-2d %2d tricks   sight %2d (%.0f %% of the way)  steered %s  clock %s" % (l["t0"], l["t1"], l["value"], l["mult"], l["tricks"], l["sight"], 100 * l["sight_part"], l.get("steered", "-"), l.get("clock", "-")))
        e = s.get("each", [])
        if e:
            k = s["n"]
            weak = sorted(e, key=lambda x: x[2])[:4]
            print("   every step by itself: %d steps, %.1f %% of the tries land; %d land %d of %d; weakest: %s" % (len(e), 100.0 * sum(x[2] for x in e) / (k * len(e)), len([x for x in e if x[2] == k]), k, k, "; ".join("%.1f %s %d of %d" % (x[0], x[1], x[2], k) for x in weak)))

people = []
for p in glob.glob(os.path.join(out, "people.jsonl.*")):
    people += lines(p)
if people:
    print("\nWHO SCORES WHAT (two minutes)")
    by = {}
    for d in people:
        by.setdefault(d["who"], []).append(d)
    rows = []
    for who, ds in by.items():
        t = sorted(d["total"] for d in ds)
        rows.append((t[len(t) // 2], who, t, ds))
    for mid, who, t, ds in sorted(rows, reverse=True):
        print("%-28s %3d runs  middle %7d   from %6d to %6d   best line %6d   falls %.1f" % (who, len(t), mid, t[0], t[-1], max(d["best_line"] for d in ds), sum(d["falls"] for d in ds) / len(ds)))
