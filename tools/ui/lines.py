"""Lines to find: of the lines a program has skated with hands that are off (the prover's planned lines), some that are long and unlike one another,
for the page "Goals and places".

  .venv/bin/python tools/ui/lines.py work/prove/.../lines_*.json.gz      writes game/plan/lines.json

To be run again with the planned lines of the last simulation and level: a line that is in the game has to be one that can be done.
{"lines": [{"id": "l_03_17_...", "zone": where it begins, "places": [numbers of obstacles, in order], "secs": what it took}, ...]}
"""
import gzip
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "game", "plan", "lines.json")
LEAST = 4            # obstacles
EACH = 4             # lines that begin in one district
MOST = 24
ALIKE = 0.5          # as many of their obstacles the same, and it is the same line


def places(l, meta):
    out = []
    for s in l["seq"]:
        g = meta["groups"].get(str(s))
        if g and g.get("name") and s not in out:
            out.append(s)
    return out


def alike(a, b):
    return len(set(a) & set(b)) / min(len(a), len(b))


def choose(all_, meta, each=EACH, most=MOST):
    can = [(places(l, meta), l) for l in all_]
    can = sorted([c for c in can if len(c[0]) >= LEAST], key=lambda c: (-len(c[0]), -c[1]["value"], c[0]))
    got = []
    for p, l in can:
        zone = meta["groups"][str(p[0])].get("zone", "")
        if len(got) >= most or len([g for g in got if g["zone"] == zone]) >= each or any(alike(p, g["places"]) > ALIKE for g in got):
            continue
        got.append({"id": "l_" + "_".join(str(x) for x in p), "zone": zone, "places": p, "secs": round(l["secs"], 1)})
    return got


def main():
    meta = json.load(open(os.path.join(ROOT, "game", "level", "meta.json")))
    all_ = []
    for f in sys.argv[1:]:
        all_ += json.load(gzip.open(f))["lines"]
    got = choose(all_, meta)
    order = [z["name"] for z in meta["zones"]]
    got.sort(key=lambda g: (order.index(g["zone"]) if g["zone"] in order else 99, len(g["places"])))
    with open(OUT, "w") as f:
        f.write('{"lines": [\n' + ",\n".join(json.dumps(g) for g in got) + "\n]}\n")
    print("%d of %d lines: %s" % (len(got), len(all_), OUT))
    for g in got:
        print("  %-10s %2d  %4.1f s  %s" % (g["zone"], len(g["places"]), g["secs"], ", ".join(meta["groups"][str(p)]["name"] for p in g["places"])))


if __name__ == "__main__":
    main()
