#!/usr/bin/env python3
"""Counts the judges of rounds/02/arms_judges against the key.   arms_count.py ANSWERS.json KEY.json OUT.md"""
import json
import sys

ans, key = json.load(open(sys.argv[1])), json.load(open(sys.argv[2]))
n, rows, out = {"main1": 0, "ours4": 0, "equal": 0}, [], ["# Three judges on unnamed sheets: main1 (arms as on main, cb7e5a3) beside ours4 (arms down, wt/body 0666c87)", ""]
for k, j in enumerate(ans):
    for s in j["scenes"]:
        sc = s["scene"].strip()[:2]
        v = s["more_like_a_person"]
        w = key[sc][v] if v in "XY" else "equal"
        n[w] += 1
        rows.append("| %d | %s | %s | %s | %s |" % (k + 1, sc, w, s["how_sure"], s["why"].replace("|", "/").replace("\n", " ")))
out += ["Counts: " + json.dumps(n), "", "| judge | scene | more like a person | how sure | why (X and Y as the judge saw them; key: %s) |" % json.dumps(key), "|---|---|---|---|---|"] + rows
for k, j in enumerate(ans):
    out += ["", "## Judge %d" % (k + 1), "", "Stiff? " + j["stiff"], "", "X: " + j["awkward_arms_X"], "", "Y: " + j["awkward_arms_Y"], "", "Still wrong in the better one:"] + ["- " + x for x in j["still_wrong"]]
open(sys.argv[3], "w").write("\n".join(out) + "\n")
print(json.dumps(n))
