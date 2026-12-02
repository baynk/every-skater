#!/usr/bin/env python3
"""Which obstacles and gaps of the level have been landed on: by the runs (every tape with its tricks beside it), and in practice (practise.gd's text).

    touched.py LEVEL_DIR OUT.json [--runs DIR[,DIR...]] [--practice FILE[,FILE...]]

{"obstacles": [...], "gaps": [...], "obstacles_never": [...], "gaps_never": [...], "in_runs": {name: times}, "in_practice": [names]}
"""
import argparse, glob, json, os, re

ap = argparse.ArgumentParser()
ap.add_argument("level")
ap.add_argument("out")
ap.add_argument("--runs", default="")
ap.add_argument("--practice", default="")
a = ap.parse_args()
m = json.load(open(os.path.join(a.level, "meta.json")))
names = sorted({i["name"] for i in m["groups"].values() if i.get("name")})
gaps = sorted({g["name"] for g in m["gaps"]})
runs = {}
for d in filter(None, a.runs.split(",")):
    for p in glob.glob(os.path.join(d, "**", "*.json"), recursive=True):
        try:
            r = json.load(open(p))
        except Exception:
            continue
        if not isinstance(r, dict) or "tricks" not in r or "tape" not in r:
            continue
        for t in r["tricks"]:
            if t["what"]:
                runs[t["what"]] = runs.get(t["what"], 0) + 1
            for g in gaps:
                if t["name"].endswith(", " + g) or ", " + g + "," in t["name"]:
                    runs["gap " + g] = runs.get("gap " + g, 0) + 1
practice = set()
for f in filter(None, a.practice.split(",")):
    for l in open(f):
        q = re.match(r"^(\S.*?), (\w+): (\d+) of (\d+) landed", l)
        if q and int(q.group(3)) > 0:
            practice.add(q.group(1))
        q = re.search(r"\d: [^;]*?, ([A-Z][^,]*?) \d+ [\d.]+ s at", l)
        if q and q.group(1) in gaps:
            practice.add("gap " + q.group(1))
all_ = set(runs) | practice
out = {"obstacles": [n for n in names if n in all_], "gaps": [g for g in gaps if "gap " + g in all_],
       "obstacles_never": [n for n in names if n not in all_], "gaps_never": [g for g in gaps if "gap " + g not in all_],
       "in_runs": dict(sorted(runs.items())), "in_practice": sorted(practice)}
json.dump(out, open(a.out, "w"), indent=1)
print("%d of %d obstacles, %d of %d gaps; never: %s; gaps never: %s" % (len(out["obstacles"]), len(names), len(out["gaps"]), len(gaps), out["obstacles_never"], out["gaps_never"]))
