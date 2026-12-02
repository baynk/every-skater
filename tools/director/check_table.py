#!/usr/bin/env python3
"""What film_check.gd said of tapes at 30, 60 and 120 pictures a second, a line for each: check_table.py CHECK.jsonl [GUARD.jsonl]
With GUARD.jsonl (guard_tape.gd): is he where he is there, to the last bit, ten times a second?"""
import json
import sys

rows = {}
for l in open(sys.argv[1]):
    d = json.loads(l)
    rows.setdefault(d["tape"], {})[int(d["fps"])] = d
guard = {d["tape"]: d for d in map(json.loads, open(sys.argv[2]))} if len(sys.argv) > 2 else {}
bad = 0
for t, q in rows.items():
    ways = {d.get("way") for d in q.values()}
    w = "-" if None in ways else ("the same way to the last bit" if len(ways) == 1 else "NOT THE SAME WAY")
    if t in guard and len(ways) == 1 and None not in ways:
        w += ", and in the rig" if guard[t]["way"] in ways else ", NOT IN THE RIG"
        w += "; nothing broke" if not guard[t]["broke"] else "; BROKE %s" % guard[t]["broke"]
    ok = all(d["same"] and d["end_same"] and not d["falls"] and not d["stumbles"] and d["over"] for d in q.values()) and {30, 60, 120} <= set(q) and "NOT" not in w and "BROKE" not in w
    bad += not ok
    c = q.get(60, {})
    print("%-24s %s points at %s; %s falls; %s; camera (60): cuts %d, hidden %d, quick %d, out %d, close %d, crop %d: %s" % (t, sorted({d["total"] for d in q.values()}), "/".join(str(f) for f in sorted(q)), sum(d["falls"] for d in q.values()), w,
          len(c.get("cuts", [])), len(c.get("hidden", [])), len(c.get("quick", [])), len(c.get("out", [])), len(c.get("close", [])), len(c.get("crop", [])), "good" if ok else "NOT GOOD"))
sys.exit(1 if bad else 0)
