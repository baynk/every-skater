"""Which goals the line searches have met, by the obstacles of the lines they found (an obstacle linked is an obstacle linked; what
was done on it is not looked at here). For a goal that is a gap it says in how many lines the gap was jumped, with or without what
the goal asks for on the way ("jumped", not "met").

  .venv/bin/python tools/ui/goal_lines.py LEVEL_KEY OUT.json FILES...      FILES: lines_*.json.gz of find_lines.gd, jitter_set*.json.gz

The goals are read from game/src/game/goals.gd, the places from game/level/meta.json.
"""
import gzip
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.environ.get("GOALS", os.path.join(ROOT, "game", "src", "game", "goals.gd"))


def goals():
    s = open(SRC).read()
    a = s.index("const LIST := [") + len("const LIST := ")
    b = s.index("\n]\n", a) + 2
    t = re.sub(r",(\s*[\]}])", r"\1", s[a:b])
    return json.loads(t)


def main():
    key, out, files = sys.argv[1], sys.argv[2], sys.argv[3:]
    meta = json.load(open(os.path.join(ROOT, "game", "level", "meta.json")))
    names = {}
    zone = {}
    kind = {}
    for g, d in meta["groups"].items():
        names.setdefault(d["name"], set()).add(int(g))
        zone[int(g)] = d["zone"]
        kind[int(g)] = d["kind"]
    zbox = {z["name"]: z["area"] for z in meta["zones"] if z.get("area")}

    def inside(p, poly):
        c = False
        for i in range(len(poly)):
            a, b = poly[i], poly[i - 1]
            if (a[1] > p[1]) != (b[1] > p[1]) and p[0] < (b[0] - a[0]) * (p[1] - a[1]) / (b[1] - a[1]) + a[0]:
                c = not c
        return c
    for i, g in enumerate(meta["gaps"]):
        if g.get("group"):
            names.setdefault(g["name"], set()).add(int(g["group"]))
            continue
        names.setdefault(g["name"], set()).add(10000 + i)
        if g.get("from_group"):
            zone[10000 + i] = zone[int(g["from_group"])]
        else:
            b = g["from_box"]
            m = ((b[0][0] + b[1][0]) / 2, (b[0][2] + b[1][2]) / 2)
            zone[10000 + i] = next((z for z, a in zbox.items() if inside(m, a)), "")
    G = [g for g in goals() if g["need"]["k"] in ("all", "some", "zones", "places", "value", "total", "differ", "gap")]
    best = {}
    jumped = {g["id"]: 0 for g in G if g["need"]["k"] == "gap"}
    n = 0
    for f in files:
        d = json.load(gzip.open(f))
        for l in d["lines"]:
            n += 1
            seq = [int(x) for x in l["seq"]]
            S = set(seq)
            for g in G:
                q = g["need"]
                k = q["k"]
                if k == "gap":
                    jumped[g["id"]] += bool(names.get(q["name"], set()) & S)
                    continue
                if k == "all":
                    ok = all(names[x] & S for x in q["on"])
                elif k == "some":
                    of = set().union(*[names[x] for x in q.get("on", [])]) if q.get("on") else {i for i, z in zone.items() if z == q["zone"] and (not q.get("kinds") or kind.get(i) in q["kinds"])}
                    ok = len(S & of) >= q["n"]
                elif k == "places":
                    ok = len(S) >= q["n"]
                elif k == "zones":
                    z = {zone.get(i, "") for i in S} - {""}
                    ok = len(z) >= q.get("n", 0) and all(x in z for x in q.get("all", []))
                elif k == "differ":
                    t = [x["name"] if isinstance(x, dict) else x for x in l.get("tricks", [])]
                    ok = len(t) >= q["n"] and len(set(t)) == len(t)
                else:
                    ok = int(l.get("value", 0)) >= q["n"]
                if ok:
                    r = best.setdefault(g["id"], {"lines": 0, "first": None})
                    r["lines"] += 1
                    if r["first"] is None or len(seq) < len(r["first"]["seq"]):
                        r["first"] = {"seq": seq, "value": l.get("value"), "secs": l.get("secs"), "file": os.path.basename(f)}
    json.dump({"level": key, "lines": n, "met": best, "not": [g["id"] for g in G if g["need"]["k"] != "gap" and g["id"] not in best], "jumped": jumped}, open(out, "w"), indent=1)
    for g in G:
        if g["need"]["k"] == "gap":
            print("%-14s %6d lines jump %s" % (g["id"], jumped[g["id"]], g["need"]["name"]))
            continue
        r = best.get(g["id"])
        print("%-14s %s" % (g["id"], "%6d lines, shortest %s worth %s in %s s" % (r["lines"], r["first"]["seq"], r["first"]["value"], r["first"]["secs"]) if r else "none"))
    print(n, "lines")


if __name__ == "__main__":
    main()
