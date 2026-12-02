#!/usr/bin/env python3
"""Getting up, over the throws (work/falls2/lab/NAMEt0_0.json ... t6): getup_table.py NAME [NAME ...]
   One line a version: how many get up, a squat (pictures), feet side by side, later than 0.9 s from the hand to upright, a knee off its foot, the trunk off the foot,
   a pose held, like a plank, what is told that cannot be (falls), medians."""
import glob, json, os, sys
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
med = lambda v: sorted(v)[len(v) // 2] if v else float("nan")
for n in sys.argv[1:]:
    R = [x for f in sorted(glob.glob(os.path.join(ROOT, "work", "falls2", "lab", n + "t[0-9]_0.json"))) for x in json.load(open(f))]
    U = [(x["name"], x["got_up"]) for x in R if x.get("got_up") and x.get("rise_t", -1) >= 0]
    late = [(a, round(g["upright"] - g["hand"], 2)) for a, g in U if g["upright"] >= 0 and g["hand"] >= 0 and g["upright"] - g["hand"] > 0.901]
    print("%s: %d thrown, %d get up: squat %d (most pictures %d, knees at most %.2f m), side by side %d, late %d, knee %d, trunk %d, held %d; plank > 0.5 s %d of %d, > 1.25 s %d; told wrong in %d falls (%d as counted until vh22); medians: hand to upright %.2f s, one foot before the other %.2f m" % (
        n, len(R), len(U), sum(g["squat"] > 0 for _, g in U), max(g["squat"] for _, g in U), max(g["knees"] for _, g in U), sum(0 <= g["fore"] < .26 for _, g in U), len(late),
        sum(g["knee_off"] > 25 for _, g in U), sum(g["lean"] > .4 for _, g in U), sum(g["held"] > .25 for _, g in U), sum(x.get("plank", 0) > .5 for x in R), sum("plank" in x for x in R), sum(x.get("plank", 0) > 1.25 for x in R),
        sum(1 for x in R if x.get("told_wrong")), sum(1 for x in R if x.get("told_rough")), med([g["upright"] - g["hand"] for _, g in U if g["upright"] >= 0 and g["hand"] >= 0]), med([g["fore"] for _, g in U if g["fore"] >= 0])))
    if late: print("   late:", sorted(set(a for a, _ in late)), "at most %.2f s" % max(b for _, b in late))
    w = [(x["name"], x["told_wrong"]) for x in R if x.get("told_wrong")]
    for a, b in w[:8]: print("   told:", a, b[0])
