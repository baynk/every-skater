#!/usr/bin/env python3
"""What fails, where, and with which press: of every kind of fault in the rows of A, B and E (surf_, edges_, walls_, falls_ *.jsonl) how often, the first place, what the run
was started with and what the hands held when it came, and how to see it.   tools/prove/fails.py FOLDER [--all] [--each N]
See one again: repro.gd -- --file FOLDER/surf_....jsonl --match "CHECK|OBJECT" --around 16.
Without --all what is only told (snaps, jumps, grazes, hard landings, off the map and out of the place, trees' tops) is left out."""
import collections
import glob
import json
import os
import re
import sys

BITS = ["POP", "FLIP", "GRAB", "LOCK", "LEFT", "RIGHT", "PUSH"]
TOLD = re.compile(r"^(snap|jump|graze|hard landing|off the map|got out|tree's top|drawn apart|lost the ground)")


def vec(x):
    if isinstance(x, (list, tuple)):
        return [float(a) for a in x]
    return [float(a) for a in re.findall(r"-?[0-9.]+(?:e-?[0-9]+)?", str(x))]


def stick(x):
    return "0" if abs(x) < 0.05 else "%+.1f" % x


def hands(tape, tick):
    """What the hands hold at that tick, and since when."""
    now = None
    for t in tape:
        if t[0] <= tick:
            now = t
    if now is None or (abs(now[1]) < 0.05 and abs(now[2]) < 0.05 and not int(now[3])):
        return "hands still"
    b = " ".join(n for i, n in enumerate(BITS) if int(now[3]) >> i & 1)
    said = []
    if abs(now[1]) >= 0.05 or abs(now[2]) >= 0.05:
        said.append("stick %s, %s" % (stick(now[1]), stick(now[2])))
    if b:
        said.append(b)
    return "from tick %d (%d before it): %s" % (now[0], tick - now[0], ", ".join(said))


def presses(tape, tick, most=4):
    """What the hands did one after the other up to that tick (a stick that only keeps the balance is none)."""
    out, was = [], None
    for t in tape:
        if t[0] > tick:
            break
        x, y = (t[1] if abs(t[1]) > 0.5 else 0.0), (t[2] if abs(t[2]) > 0.5 else 0.0)
        now = (x, y, int(t[3]))
        if now == was or (was is None and now == (0.0, 0.0, 0)):
            was = now
            continue
        was = now
        b = " ".join(n for i, n in enumerate(BITS) if now[2] >> i & 1)
        st = "stick %s, %s" % (stick(x), stick(y)) if x or y else ""
        out.append("tick %d %s" % (t[0], " ".join(q for q in (st, b) if q) or "nothing"))
    if len(out) > most:
        out = out[:most] + ["and %d more" % (len(out) - most)]
    return ", ".join(out) or "nothing"


def rows(folder):
    for f in sorted(glob.glob(os.path.join(folder, "*.jsonl"))):
        head = os.path.basename(f).split("_")[0]
        if head not in ("surf", "edges", "walls", "falls"):
            continue
        for l in open(f):
            try:
                r = json.loads(l)
            except ValueError:
                continue
            if isinstance(r, dict) and "faults" in r:
                yield head, r


def main(a):
    folder = [x for x in a[1:] if not x.startswith("--") and not x.isdigit()][0]
    each = int(a[a.index("--each") + 1]) if "--each" in a else 1
    n, eg, runs, of = collections.Counter(), collections.defaultdict(list), 0, collections.Counter()
    for head, r in rows(folder):
        x = r.get("runs", 0)
        runs += sum(v for v in x.values() if isinstance(v, int)) if isinstance(x, dict) else int(x)
        of[head] += 1
        for k, v in r["faults"].items():
            q = k.split("|")
            who = q[1] if len(q) > 1 and q[1] else ("%s/%s" % (r.get("zone", ""), r.get("name", "")) if "name" in r else "")
            key = (head, q[0], who)
            n[key] += v["n"]
            eg[key] += v.get("examples", [])
    print("%d runs; pieces: %s" % (runs, ", ".join("%s %d" % x for x in sorted(of.items()))))
    shown = [k for k in n if "--all" in a or not TOLD.match(k[1])]
    by = collections.Counter()
    for k in shown:
        by[(k[0], k[1])] += n[k]
    for head, check in sorted(by, key=lambda q: (q[0], -by[q])):
        print("%s  %s: %d" % (head, check, by[(head, check)]))
        for k in sorted((k for k in shown if k[:2] == (head, check)), key=lambda k: -n[k]):
            print("   %d x  %s   [%s]" % (n[k], k[2], check))
            for e in eg[k][:each]:
                f, r = e.get("fault", e), e.get("run", {})
                at = vec(f.get("pos", f.get("at", r.get("pos", [0, 0, 0]))))
                more = ", ".join("%s %s" % (x, f[x]) for x in f if x in ("by", "off", "s", "length", "t", "object", "pressed", "from", "why", "v", "dist", "deg", "rise", "allowed", "events", "stick") and f[x] != "")
                print("        at (%.2f, %.2f, %.2f) %s%s" % (at[0], at[1], at[2], f.get("state", ""), ("   " + more) if more else ""))
                if r:
                    v = vec(r.get("vel", [0, 0, 0]))
                    print("        start %s at %s, %.1f m/s, seed %s, %s fps; %s" % (r.get("kind", ""), r.get("pos", ""), sum(c * c for c in v) ** 0.5, int(r.get("seed", 0)), r.get("fps", "120"), ("hands: " + presses(r.get("tape", []), int(f.get("tick", 0)))) if head == "edges" else hands(r.get("tape", []), int(f.get("tick", 0)))))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
