#!/usr/bin/env python3
"""What the search for a way on to a bough found (prove_crowns.gd).   crown_report.py FOLDER [--out FILE]
   crown_report.py --ways FILE.json FOLDER      every try that got on to one, as hands to be played again (prove_crowns.gd --mode tape)
   crown_report.py --grid FILE.json REACH_FOLDER [REACH_FOLDER ...]      the most height and speed together anybody had in every 2 m (C, D, the session; not the wild players' own starts), for --reach"""
import collections
import glob
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import unreached  # noqa: E402


def rows(folder, mode):
    got = []
    for f in sorted(glob.glob(os.path.join(folder, "climb_%s_*.jsonl" % mode))):
        for l in open(f):
            try:
                got.append(json.loads(l))
            except ValueError:
                continue
    return got


def read(folder):
    T = {}

    def tree(k):
        return T.setdefault(int(k), {"tries": 0, "ticks": 0, "rounds": 0, "nearest": 99.0, "high": None, "from": None, "touched": collections.Counter(), "through": 0, "on": 0, "above": 0, "hist": collections.Counter(), "on_kept": [], "wild": 0, "wild_nearest": 99.0, "wild_touched": 0,
                                     "wild_on": 0, "wild_crossed": 0, "wild_guard": 0, "tapes_nearest": 99.0, "tapes_at": None, "tapes_above": 0, "last_gain": 0})
    secs = 0.0
    for r in rows(folder, "search"):
        t = tree(r["tree"])
        t["tries"] += r["tries"]
        t["ticks"] += r["ticks"]
        t["rounds"] += 1
        t["above"] += r["above"]
        t["through"] += r["through"]
        t["on"] += len(r["on"])
        t["on_kept"] += r["on"]
        t["touched"].update(r["touched"])
        t["hist"].update(r["hist"])
        secs += r["secs"]
        if r["best"] < t["nearest"] - 1e-9:
            t["nearest"], t["high"], t["from"], t["last_gain"] = r["best"], r.get("high"), (r.get("nearest") or {}).get("g"), t["rounds"]
    for r in rows(folder, "wild"):
        t = tree(r["tree"])
        t["wild"] += 1
        t["wild_nearest"] = min(t["wild_nearest"], r["d"])
        t["wild_touched"] += bool(r["head"] or r["hips"])
        t["wild_on"] += bool(r["on"])
        t["wild_crossed"] += bool(r["crossed"])
        t["wild_guard"] += len(r["guard"])
    ticks = above = 0
    for r in rows(folder, "tapes"):
        ticks += r["ticks"]
        above += r["above"]
        for k, q in enumerate(r["trees"]):
            t = tree(k)
            t["tapes_above"] += q["above"]
            if q["d"] < t["tapes_nearest"]:
                t["tapes_nearest"], t["tapes_at"] = q["d"], q["at"]
    return {"trees": T, "secs": secs, "tape_hours": ticks / 432000.0, "tape_above": above}


def m(x):
    return "further than 4 m" if x > 50 else "%.2f m" % x


def text(r):
    t = ["A way on to a bough of a tree, looked for on purpose: %.1f hours of one processor, tries begun on the ground within 25 m of each tree as fast as anybody ever was there and no faster, bred from what came nearest; %.1f h of tapes that C and D kept, played again" % (r["secs"] / 3600.0, r["tape_hours"]), "",
         "| tree | tries | nearest the board came to a bough one could stand on | at height | on it | tries in which a board, hips, head touched a bough | in which a line between two middles of his (board, hips, head) crossed wood (crude: the tick he falls and the quarter turn on to a wall count; guard.gd judges) | best since round | wild runs: nearest, on it, head or hips touched, went into one | tapes of C and D: nearest, ticks over a bough |", "|---|---|---|---|---|---|---|---|---|---|"]
    for k in sorted(r["trees"]):
        q = r["trees"][k]
        t.append("| %d | %d in %d rounds | %s | %s | %d | %d, %d, %d | %d | %d of %d | %d: %s, %d, %d, %d (guard %d) | %s%s, %d |" % (
            k, q["tries"], q["rounds"], m(q["nearest"]), "-" if q["high"] is None else "%.2f" % q["high"], q["on"], q["touched"]["board"], q["touched"]["hips"], q["touched"]["head"], q["through"], q["last_gain"], q["rounds"],
            q["wild"], m(q["wild_nearest"]), q["wild_on"], q["wild_touched"], q["wild_crossed"], q["wild_guard"], m(q["tapes_nearest"]), " at %s" % q["tapes_at"] if q["tapes_at"] else "", q["tapes_above"]))
    on = sum(q["on"] + q["wild_on"] for q in r["trees"].values())
    t += ["", "A WAY WAS FOUND: %d tries and runs ended on a bough (the hands are in the rows)" % on if on else "Nobody got on to a bough in any of it: no way was found."]
    return t


JUMP = 1.5          # m between two pictures of a fall (a sixtieth of a second): a body that moves so far was not there in the picture before


def falls(folder):
    """The falls out of the crowns (prove_crown_falls.gd)."""
    r = {"falls": 0, "near": 0, "parts_a_tick": 0, "longer": collections.Counter(), "through": 0, "jumped": 0, "what": [], "trees": collections.Counter(), "ticks": 0, "errors": 0, "no_room": 0}
    # (the newest version of the programs only)
    files = sorted(glob.glob(os.path.join(folder, "crownfalls_*.jsonl")), key=os.path.getmtime)
    for f in files[-1:]:
        for l in open(f):
            try:
                q = json.loads(l)
            except ValueError:
                continue
            if q.get("no_room"):
                r["no_room"] += 1
                continue
            r["falls"] += 1
            r["near"] += bool(q["close"])
            r["ticks"] += q["looked"]
            r["errors"] += q["errors"]
            r["trees"][q["tree"]] += 1
            r["parts_a_tick"] += bool(q["in_thick_wood"])
            for p, w in q["longer_than_a_tick"].items():
                r["longer"][p.rstrip("0123456789")] += 1
                r["what"].append("fall %d (tree %d): %s in thick wood for %d ticks at %s" % (q["fall"], q["tree"], p, w[0], w[1]))
            real = jumped = False
            for e in q["went_through"]:
                m = re.search(r"moved ([0-9.]+)", e)
                if m and float(m.group(1)) > JUMP:
                    jumped = True
                else:
                    real = True
                    r["what"].append("fall %d (tree %d): %s" % (q["fall"], q["tree"], e))
            r["through"] += real
            r["jumped"] += jumped
    r["longer"] = dict(r["longer"])
    return r


def falls_text(r):
    return ["Falls out of the crowns with the game's own body: %d falls (%s), %d of them near the wood, %d ticks; a part's middle in wood thicker than 5 cm: in %d falls for a tick or longer, longer than one tick: %s; through anything: %d falls; pictures more than %.1f m from the one before (not him): %d%s%s" % (
        r["falls"], ", ".join("tree %d: %d" % kv for kv in sorted(r["trees"].items())), r["near"], r["ticks"], r["parts_a_tick"], ", ".join("%s %d" % kv for kv in r["longer"].items()) or "none", r["through"], JUMP, r["jumped"], "; %d not begun: no room for a body there" % r["no_room"] if r["no_room"] else "", "" if not r["errors"] else "; SCRIPT ERRORS")] + ["  " + x for x in r["what"][:30]]


def ways(folder):
    """Every try that is kept because it got on to a tree."""
    return [q for r in rows(folder, "search") for q in r["on"]]


def main(a):
    if a and a[0] == "--ways":
        w = ways(a[2])
        json.dump(w, open(a[1], "w"), indent=0)
        print("%d ways" % len(w))
        return 0
    if a and a[0] == "--grid":
        grid, secs = unreached.grid_of(a[2:])
        json.dump([[x, z, round(e, 2)] for (x, z), e in sorted(grid.items())], open(a[1], "w"))
        print("%d cells of 2 m, %.1f hours" % (len(grid), secs / 3600.0))
        return 0
    out = a[a.index("--out") + 1] if "--out" in a else ""
    t = text(read(a[0]))
    if glob.glob(os.path.join(a[0], "crownfalls_*.jsonl")):
        t += [""] + falls_text(falls(a[0]))
    print("\n".join(t))
    if out:
        open(out, "w").write("\n".join(t) + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]) if len(sys.argv) > 1 else (print(__doc__) or 2))
