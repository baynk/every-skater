#!/usr/bin/env python3
"""Counts blind judges' answers with the key of tools/critic/pairs.py.   count_blind.py RESULT.json KEY.json [--why]"""
import json, sys
t = open(sys.argv[1]).read()
d = json.JSONDecoder().raw_decode(t[t.find("{") if t.lstrip()[0] == "{" else t.find("["):])[0]
J = d.get("result", d) if isinstance(d, dict) else d
K = json.load(open(sys.argv[2]))["pairs"]
def ours(pid):
    k = K[pid]
    return k["ours"] if isinstance(k, dict) and "ours" in k else next(s for s in "AB" if (k.get(s) if isinstance(k, dict) else k) == "ours")
tot = {"movement": [0, 0, 0], "looks": [0, 0, 0]}
for j in J:
    line = []
    for p in j["pairs"]:
        o = ours(p["id"])
        for what in tot:
            w = p[what]
            k = 2 if w == "equal" else (0 if w == o else 1)
            tot[what][k] += 1
            line.append((p["id"], what[0], "ours" if k == 0 else "theirs" if k == 1 else "equal", p[what + "_much"]))
    print(j.get("judge", J.index(j) + 1), " ".join("%s%s:%s%s" % (a, b, c, "!" if m == "clearly" else "") for a, b, c, m in line))
print({k: "ours %d, theirs %d, equal %d" % tuple(v) for k, v in tot.items()})
for pid in sorted({p["id"] for p in J[0]["pairs"]}):
    o = ours(pid)
    for what in tot:
        v = [next(p for p in j["pairs"] if p["id"] == pid)[what] for j in J]
        n = [sum(x == o for x in v), sum(x not in (o, "equal") for x in v), v.count("equal")]
        print(pid, what, "ours %d theirs %d equal %d" % tuple(n))
if "--why" in sys.argv:
    for j in J:
        for p in j["pairs"]:
            o = ours(p["id"])
            for what in tot:
                if p[what] != o:
                    print("\n[%s %s %s: NOT OURS (%s is ours)] %s\n   TURN: %s" % (j["judge"], p["id"], what, o, p[what + "_why"], p[what + "_turn"]))
        print("\n[%s overall] %s" % (j["judge"], j["overall"]))
