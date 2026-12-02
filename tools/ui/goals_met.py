"""Which goals programs have met, and how: one table from the tapes, the tries and the line searches.

  .venv/bin/python tools/ui/goals_met.py OUT.json LINES.json MET.jsonl... [--again AGAIN.json]

LINES.json is from goal_lines.py; MET.jsonl are from game/tests/goals_try.gd (each line: a goal, what met it, and the tape of it);
AGAIN.json is from its --again: which of those tapes still meet their goals.
A goal with nothing beside it has not been seen done by any program. "Seen done" is on the simulation of that hour; "as it is" only what
has been done on the files there are now (by their md5s): a tape played again on them, or a try that says it was made on them.
"""
import hashlib
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import goal_lines


ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FILES = {"sim/skater_sim.gd": "src/sim/skater_sim.gd", "score/line_score.gd": "src/score/line_score.gd", "game/goals.gd": "src/game/goals.gd",
         "level/meta.json": "level/meta.json"}


def as_it_is():
    return {k: hashlib.md5(open(os.path.join(ROOT, "game", f), "rb").read()).hexdigest() for k, f in FILES.items()}


def main():
    args = sys.argv[1:]
    again = {}
    sums = as_it_is()
    if "--again" in args:
        i = args.index("--again")
        a = json.load(open(args[i + 1]))
        del args[i:i + 2]
        if a["of"] == sums:
            again = a["goals"]
        else:
            print("(--again is of other files than there are now: not counted)")
    out, lines, met = args[0], json.load(open(args[1])), args[2:]
    by = {}
    here = {k for k, r in again.items() if r["by"]}
    for f in met:
        for l in open(f):
            r = json.loads(l)
            kind = "try" if str(r["by"]).startswith("try") else "line" if str(r["by"]).startswith("line") else "tape"
            d = by.setdefault(r["goal"], {})
            d.setdefault(kind, [])
            d[kind].append(r["by"])
            if r.get("on") == sums:
                here.add(r["goal"])
    rows = []
    for g in goal_lines.goals():
        d = by.get(g["id"], {})
        r = {"id": g["id"], "zone": g["zone"], "text": g["text"], "tapes": len(d.get("tape", [])), "try": (d.get("try") or [""])[0], "again": (d.get("line") or [""])[0],
             "lines": lines["met"].get(g["id"], {}).get("lines", 0), "jumped": lines.get("jumped", {}).get(g["id"])}
        r["now"] = g["id"] in here
        # (a gap that nothing else is asked of is met by jumping it)
        r["seen"] = bool(r["tapes"] or r["try"] or r["again"] or r["lines"] or (r["jumped"] and set(g["need"]) == {"k", "name"}))
        rows.append(r)
    json.dump({"now": sums, "level": lines["level"], "lines_searched": lines["lines"], "goals": rows, "not_seen": [r["id"] for r in rows if not r["seen"]],
               "only_before": [r["id"] for r in rows if r["seen"] and not r["now"]]}, open(out, "w"), indent=1)
    for r in rows:
        how = []
        if r["tapes"]:
            how.append("%d tapes" % r["tapes"])
        if r["try"]:
            how.append(r["try"])
        if r["again"]:
            how.append(r["again"])
        if r["lines"]:
            how.append("%d searched lines" % r["lines"])
        if r["jumped"] is not None:
            how.append("gap jumped in %d searched lines" % r["jumped"])
        print("%-15s %-52s %s" % (r["id"], r["text"], "; ".join(how) or "-"))
    print("%d of %d seen done by a program, %d of them on the files as they are; not seen: %s; only on earlier ones: %s" % (
        sum(r["seen"] for r in rows), len(rows), sum(r["now"] for r in rows), ", ".join(r["id"] for r in rows if not r["seen"]) or "none",
        ", ".join(r["id"] for r in rows if r["seen"] and not r["now"]) or "none"))


if __name__ == "__main__":
    main()
