#!/usr/bin/env python3
"""Every run of A in which something was "passed through" (body, board, legs, inside, sunk, below), one row each: where, how the program began it, how much height and speed together that takes and the most
anybody had within 7 m of there in C and D, and beside it our words of what happens and what would mend it.
  through.py FOLDER_OF_SURF_ROWS --reach FOLDER [--reach FOLDER ...] [--more FOLDER] [--words FILE.json] [--margin 0.5] [--out FILE.md]
--more: chunks run again with every example kept. --words: {"CHECK|CHUNK|SEED": {"what": "...", "mend": "..."}}."""
import argparse
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import could  # noqa: E402
import unreached  # noqa: E402

CHECKS = ("through body", "through board", "through legs", "inside", "sunk", "below")


def rows(folder, more, reach, margin):
    """([row], {check: runs that have no example}) in the order of the chunks."""
    grid, _ = unreached.grid_of(reach)
    whole = {r["chunk"]: r for r in unreached.rows_in(more)} if more else {}
    out, missing = [], {}
    for r in sorted(unreached.rows_in(folder), key=lambda r: r["chunk"]):
        n = {c: sum(r.get("failed", {}).get(c, {}).values()) for c in CHECKS}
        by = {}
        for key, q in r["faults"].items():
            if q["check"] not in CHECKS:
                continue
            w = whole.get(r["chunk"], {}).get("faults", {}).get(key)
            if w is not None and int(w["n"]) == int(q["n"]):
                q = w
            for e in q["examples"]:
                k = (q["check"], int(e["run"]["seed"]))
                if k in by:
                    if q["object"] not in by[k]["things"]:
                        by[k]["things"].append(q["object"])
                    continue
                needs, most, _ = could.judge(e, grid)
                v = could.vec(e["run"]["vel"])
                by[k] = {"check": q["check"], "chunk": r["chunk"], "seed": k[1], "patch": int(e["run"].get("patch", -1)), "things": [q["object"]], "run": e["run"].get("run", e["run"]["kind"]), "start": could.vec(e["run"]["pos"]),
                         "speed": sum(a * a for a in v) ** 0.5, "at": could.vec(e["fault"].get("at", e["fault"].get("pos", e["run"]["pos"]))), "tick": e["fault"].get("tick"), "needs": needs, "most": most,
                         "short": None if most is None else needs - most, "could": most is not None and most + margin >= needs}
        for c in CHECKS:
            got = [x for k, x in by.items() if k[0] == c]
            out += got
            if n[c] > len(got):
                missing[c] = missing.get(c, 0) + n[c] - len(got)
    out.sort(key=lambda x: (CHECKS.index(x["check"]), x["things"][0], x["chunk"]))
    return out, missing


def p3(p):
    return "(%s)" % ", ".join("%.1f" % x for x in p)


def table(rs, words, hours, margin, least=0.0):
    asked = hours > 0.0 and hours >= least
    t = ["Needs: height over the level's zero and speed, together as metres (y + v2/2g) at the place where the program begins the run. Most: the most anybody had within 7 m of there in %.1f hours of skating in C and D "
         "(searches from spawns and run-ups, bots; the wild players' own starts are the program's and do not count). Nobody could: more than %.1f m short." % (hours, margin), "",
         "| | what | which run | where it went through | how the program began it | needs, m | most, m | could anybody | what happens | what would mend it |", "|---|---|---|---|---|---|---|---|---|---|"]
    for i, r in enumerate(rs):
        w = words.get("%s|%d|%d" % (r["check"], r["chunk"], r["seed"]), {})
        t.append("| %d | %s | chunk %d, place %d, seed %d | %s at %s | %s at %s, %.1f m/s | %.2f | %s | %s | %s | %s |" % (
            i + 1, r["check"], r["chunk"], r["patch"], r["seed"], " and ".join(r["things"]), p3(r["at"]), r["run"], p3(r["start"]), r["speed"], r["needs"], "nobody there" if r["most"] is None else "%.2f" % r["most"],
            "somebody could" if r["could"] else "not judged (%.1f hours of skating, %.0f asked)" % (hours, least) if not asked else
            ("nobody (nobody was ever there)" if r["short"] is None else "nobody: %.2f m short" % r["short"]), w.get("what", "(not said)"), w.get("mend", "(not said)")))
    return t


def main(argv=None):
    a = argparse.ArgumentParser()
    a.add_argument("folder")
    a.add_argument("--reach", action="append", default=[])
    a.add_argument("--more", default="")
    a.add_argument("--words", default="")
    a.add_argument("--margin", type=float, default=0.5)
    a.add_argument("--least", type=float, default=unreached.LEAST, help="hours of skating in C and D, under which it is not judged (nobody could, when hardly anybody has skated, says nothing)")
    a.add_argument("--out", default="")
    a = a.parse_args(argv)
    reach = a.reach or [a.folder]
    rs, missing = rows(a.folder, a.more, reach, a.margin)
    words = json.load(open(a.words)) if a.words else {}
    _, secs = unreached.grid_of(reach)
    t = table(rs, words, secs / 3600.0, a.margin, a.least)
    n = sum(1 for r in rs if not r["could"])
    asked = secs > 0.0 and secs >= a.least * 3600.0
    could_ = "; ".join("%s, chunk %d" % (r["check"], r["chunk"]) for r in rs if r["could"])
    if asked:
        said = "%d rows: nobody could have begun %d of them; somebody could have begun %d (%s)." % (len(rs), n, len(rs) - n, could_)
    else:
        said = "%d rows: whether anybody could have begun them is not judged (%.1f hours of skating in C and D, %.0f are asked)%s." % (len(rs), secs / 3600.0, a.least, ("; somebody could so far: %s" % could_) if could_ else "")
    t += ["", said + ("" if not missing else " WITHOUT an example: %s" % ", ".join("%s %d" % kv for kv in missing.items()))]
    print("\n".join(t))
    if a.out:
        with open(a.out, "w") as f:
            f.write("\n".join(t) + "\n")


if __name__ == "__main__":
    main()
