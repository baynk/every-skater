#!/usr/bin/env python3
"""Which of the kept runs become another run in a new game folder: the ten runs of the final app (rounds/03/ten_runs/tapes), film11a, and the ten moments of the pairs.

    which_runs.py GAME [--out OUT.json] [--keep]      GAME: a game folder, or the copy of one (work/snap/NAME)
    through the gate: python3 tools/heavy.py run --short --what "which runs" -- timeout 140 python3 tools/director/which_runs.py GAME

Every tape is played under the provers' guard (guard_tape.gd in GAME) and beside what the same guard said of it on the frozen commit a43255d2 (BASE): points, falls, when the run is over, the way (one md5
of every tenth of a second, the first tenth in which it differs), where it ends (place, speed and state to seven places) and the tricks that are others. The same ride that pays differently (the score's rules)
is told as that. Ends with 1 when there is another ride.
The tapes are what the simulation got: the game's help is not in between, so what is told is the simulation's own.
"""
import argparse
import glob
import json
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
BASE = [os.path.join(ROOT, "rounds/03/ten_runs/guard_tapes.jsonl"), os.path.join(ROOT, "rounds/02/director/final_pairs/guard_moments.jsonl")]
CACHE = "./work/director/cache"


def tapes():
    """[(what it is, path)]"""
    out = [("ten runs", p) for p in sorted(glob.glob(os.path.join(ROOT, "rounds/03/ten_runs/tapes/*.json")))]
    out.append(("film", os.path.join(ROOT, "rounds/02/director/fz/film11a_s21_0.json")))
    for m in json.load(open(os.path.join(ROOT, "rounds/02/director/moments_m51.json"))):
        out.append(("moment", m["tape"]))
    return out


def base():
    b = {}
    for p in BASE:
        for l in open(p):
            d = json.loads(l)
            b[d["tape"]] = d
    return b


def sec(tick):
    return None if tick is None or tick < 0 else round(tick / 120.0, 2)


def compare(a, n):
    """None when it is the same run; otherwise what is another."""
    if a is None:
        return {"points": (None, n["total"]), "falls": (None, n["falls"]), "from": None, "over_s": (None, sec(n.get("over_at"))), "tricks": (None, len(n["tricks"]), None), "first_trick": "", "broke": n.get("broke", [])}
    end = lambda d: d.get("state", "").split(" | score ")[0]
    ride = a["way"] == n["way"] and end(a) == end(n) and a["falls"] == n["falls"] and a["stumbles"] == n["stumbles"] and not n.get("broke")
    if ride and a["total"] == n["total"]:
        return None
    first = None
    for p, q in zip(a["path"], n["path"]):
        if p[1:] != q[1:]:
            first = p[0]
            break
    key = lambda t: (t["name"], t["full"], t["on"])
    pairs = list(zip(a["tricks"], n["tricks"]))
    bad = [(x, y) for x, y in pairs if key(x) != key(y)]
    t = "%s -> %s at %.1f s" % (bad[0][0]["name"], bad[0][1]["name"], bad[0][1]["t0"]) if bad else ""
    return {"ride": "same" if ride and not bad else "other", "points": (a["total"], n["total"]), "falls": (a["falls"], n["falls"]), "from": first, "over_s": (sec(a["over_at"]), sec(n["over_at"])),
            "tricks": (len(a["tricks"]), len(n["tricks"]), len(bad)), "first_trick": t, "broke": n.get("broke", [])}


def table(rows):
    """What is said: rows of [name, what compare() said]."""
    bad = [(k, q) for k, q in rows if q is not None]
    pays = [k for k, q in bad if q.get("ride") == "same"]
    n = len(bad) - len(pays)
    out = [("%d of %d is another run" % (n, len(rows)) if n == 1 else "%d of %d are other runs" % (n, len(rows))) + ("; %d of %d %s the same ride and %s differently" % (len(pays), len(rows), "is" if len(pays) == 1 else "are", "pays" if len(pays) == 1 else "pay") if pays else ""), ""]
    for k, q in bad:
        if q.get("ride") == "same":
            out.append("%-26s the same ride: points %s -> %s (%+.2f %%)" % (k, q["points"][0], q["points"][1], 100.0 * (q["points"][1] - q["points"][0]) / max(q["points"][0], 1)))
            continue
        out.append("%-26s points %s -> %s, falls %s -> %s, over at %s -> %s s, from %s s; tricks %s -> %s (%s other) %s%s" % (
            k, q["points"][0], q["points"][1], q["falls"][0], q["falls"][1], q["over_s"][0], q["over_s"][1], q["from"], q["tricks"][0], q["tricks"][1], q["tricks"][2], q["first_trick"], "; BROKE %s" % q["broke"] if q["broke"] else ""))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("game")
    ap.add_argument("--out", default="")
    ap.add_argument("--only", default="", help="ten runs | film | moment")
    ap.add_argument("--cache", default=CACHE)
    a = ap.parse_args()
    game = os.path.abspath(a.game)
    ts = [(k, p) for k, p in tapes() if not a.only or k.startswith(a.only)]
    b = base()
    with tempfile.TemporaryDirectory() as d:
        o = os.path.join(d, "guard.jsonl")
        r = subprocess.run(["godot", "--headless", "--path", game, "-s", "res://tests/director/guard_tape.gd", "--", "--tapes", ",".join(p for _, p in ts), "--out", o, "--cache", a.cache], capture_output=True, text=True)
        if not os.path.exists(o):
            sys.exit("the guard said nothing (godot ended with %d):\n%s" % (r.returncode, (r.stdout + r.stderr)[-1500:]))
        got = {json.loads(l)["tape"]: json.loads(l) for l in open(o)}
    rows = []
    for k, p in ts:
        n = os.path.basename(p)
        rows.append((n, compare(b.get(n), got[n]) if n in got else {"points": (None, None), "falls": (None, None), "from": None, "over_s": (None, None), "tricks": (None, None, None), "first_trick": "NOT PLAYED", "broke": []}))
    for l in table(rows):
        print(l)
    if a.out:
        json.dump([{"tape": k, "other": q} for k, q in rows], open(a.out, "w"), indent=1)
    sys.exit(1 if any(q is not None and q.get("ride") != "same" for _, q in rows) else 0)


if __name__ == "__main__":
    main()
