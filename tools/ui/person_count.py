"""Counts what somebody who saw only the screen did, from the log of the game it played (log.json and lines.jsonl as the play wrappers keep them, not its own memory).

  python3 tools/ui/person_count.py DIR [--all]         DIR: work/critic03, work/screens2/person6 ...; --all: every press at an edge too

Prints: five tricks over three obstacles in one line: the frame it was paid by; the best line; named grinds with "now"; falls; lessons. `now`: the sign said it 0.35 s ago or less as he left the ground with LOCK."""
import collections
import json
import os
import sys

D = sys.argv[1].rstrip("/")
ALL = "--all" in sys.argv
NOW = 0.36
d = json.load(open(os.path.join(D, "log.json")))
ev = d["events"]
if not ev:
    sys.exit("no events in the log yet")
start = ev[0]["frame"]


def at(f):
    return "frame %d, %d:%02d after it began" % (f, (f - start) // 3600, (f - start) // 60 % 60)


# lines
rows = [json.loads(l) for l in open(os.path.join(D, "lines.jsonl"))] if os.path.exists(os.path.join(D, "lines.jsonl")) else []
paid, runs, last, best = [], [], [], (0, 0, 0, 0)
prev_frame = start
for r in rows:
    ls = [tuple(x) for x in r["lines"]]
    if len(ls) < len(last) or ls[:len(last)] != last:
        runs.append(sum(x[0] for x in last))
        last = []
    for x in ls[len(last):]:
        if x[0] > best[0]:
            best = (x[0], x[1], x[2], r["frame"])
        if x[1] >= 3 and x[2] >= 5:
            paid.append((x, prev_frame, r["frame"]))
    last = ls
    prev_frame = r["frame"]
if last:
    runs.append(sum(x[0] for x in last))
print("played: %d frames in the log (%.1f minutes of game time), %d commands looked at, %d runs or practices with something banked: %s" % (ev[-1]["frame"] - start, (ev[-1]["frame"] - start) / 3600.0, len(rows), len([q for q in runs if q]), [q for q in runs if q]))
if paid:
    x, f0, f1 = paid[0]
    print("FIVE TRICKS OVER THREE OBSTACLES IN ONE LINE: first paid between frame %d and %s (%d points, %d obstacles, %d tricks); %d such lines in all: %s" % (f0, at(f1), x[0], x[1], x[2], len(paid), [p[0] for p in paid]))
else:
    print("FIVE TRICKS OVER THREE OBSTACLES IN ONE LINE: none paid")
print("best line: %d points, %d obstacles, %d tricks, by %s" % (best[0], best[1], best[2], at(best[3])) if best[0] else "best line: none")
# falls
bails = [e for e in ev if e["e"] == "bail"]
print("falls: %d; %s" % (len(bails), collections.Counter(str(e.get("why", "")) for e in bails).most_common(6)))
# lessons
known, steps = 0, []
for e in ev:
    k = e["said"]["known"]
    if k > known:
        steps.append("%d at %d" % (k, e["frame"]))
        known = k
print("lessons and the like done: %d (%s)" % (known, ", ".join(steps)))
# at an edge
c, came_of = collections.Counter(), []
for i, e in enumerate(ev):
    s = e["said"]
    if not (e["e"] == "air" and e.get("kind") == "pop" and s["prompt"] and s["prompt"] not in ("off", "loose")):
        continue
    nxt = [x for x in ev[i + 1:i + 14] if x["e"] in ("lock", "land", "bail", "wall", "missed")]
    first = next((x for x in nxt if x["e"] in ("lock", "land", "bail")), {})
    came = first.get("type") if first.get("e") == "lock" else first.get("e")
    if s["lock"] and s["now"] < NOW:
        ok = came == s["prompt"] or (s["prompt"] == "grind" and first.get("e") == "lock")
        c["came" if ok else "other"] += 1
        came_of.append("%s->%s" % (s["prompt"], came))
    if ALL:
        print("   %d asked %s, now %.2f s ago, LOCK %s -> %s" % (e["frame"], s["prompt"], s["now"], s["lock"], came))
print("NAMED GRINDS WITH now: %d of %d came as named: %s" % (c["came"], c["came"] + c["other"], came_of))
