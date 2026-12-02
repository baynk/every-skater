#!/usr/bin/env python3
"""Two tables of t43_ledges.gd in short, per grind and per kind of edge: ledges_short.py BEFORE.json AFTER.json [OUT.txt]
deep: mm the worst part is inside, worst picture; >5: share of pictures with more than 5 mm; gap: mm nothing is within of the edge while he is on it; jump: mm
an end of the board goes in one picture besides its way."""
import json, sys
def load(p):
    d = json.load(open(p))
    return [r for r in (d["plays"] if "plays" in d else d["rows"]) if r["ok"]]
a, b = load(sys.argv[1]), load(sys.argv[2])
out = []
def part(name, key):
    out.append("%-10s |  plays |      deep       |     >5 %%       |       gap       |      jump" % name)
    for k in list(dict.fromkeys(r[key] for r in b)) + [None]:
        x, y = ([r for r in q if k is None or r[key] == k] for q in (a, b))
        f = lambda q: (max(r["deep"] for r in q), 100.0 * sum(r["n5"] for r in q) / max(1, sum(r["n"] for r in q)), max(r["gap"] for r in q), max(r["jump"] for r in q))
        p, q = f(x), f(y)
        out.append("%-10s | %3d %3d |" % (k or "all", len(x), len(y)) + "|".join(" %6.1f > %6.1f " % (p[i], q[i]) for i in range(4)))
    out.append("")
part("grind", "type")
part("edge", "edge")
t = "\n".join(out)
print(t)
if len(sys.argv) > 3:
    open(sys.argv[3], "w").write(t + "\n")
