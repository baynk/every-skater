#!/usr/bin/env python3
"""Ten runs of those there are that are on different lines (the limits of ten_runs.py), one of a route at most, and worth most together.

    pick_ten.py OUT.json [--n 10] RUN.json ...        (OUT.json: the files chosen, in order of their worth; ends with 1 when there are not so many)
"""
import argparse
import json
import sys

import ten_runs as t


def alike(a, b):
    return [k for k, v in t.differ(a["d"], b["d"]).items() if v > t.LIMITS[k]]


def pick(runs, n, most=200000):
    """(the chosen, in words why not more)"""
    runs = sorted(runs, key=lambda r: -r["value"])
    bad = [[bool(a is b or a["route"] == b["route"] or alike(a, b)) for b in runs] for a in runs]
    best, best_v, tried = [], (0, -1e9), 0
    # (branch and bound: as many as can be, then worth most)
    def go(i, chosen, v):
        nonlocal best, best_v, tried
        tried += 1
        if (len(chosen), v) > best_v:
            best, best_v = list(chosen), (len(chosen), v)
        if len(chosen) == n or i == len(runs) or tried > most:
            return
        if len(chosen) + len(runs) - i < best_v[0]:
            return
        rest = v + sum(max(0.0, runs[k]["value"]) for k in range(i, min(len(runs), i + n - len(chosen))))
        if best_v[0] == n and rest <= best_v[1]:
            return
        if not any(bad[i][k] for k in chosen):
            go(i + 1, chosen + [i], v + runs[i]["value"])
        go(i + 1, chosen, v)
    go(0, [], 0.0)
    got = [runs[k] for k in best]
    left = [k for k in range(len(runs)) if k not in best]
    why = "; ".join("%s: like %s" % (runs[k]["file"], ", ".join("%s (%s)" % (runs[c]["file"], "same route" if runs[c]["route"] == runs[k]["route"] else ", ".join(alike(runs[c], runs[k]))) for c in best if bad[k][c]) or "nothing") for k in left)
    return got, why


def load(path):
    d = json.load(open(path))
    return {"file": path, "value": float(d["value"]), "route": d["route"]["name"], "d": d}


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--n", type=int, default=10)
    ap.add_argument("runs", nargs="+")
    a = ap.parse_args()
    got, why = pick([load(f) for f in a.runs], a.n)
    json.dump([g["file"] for g in got], open(a.out, "w"), indent=1)
    for g in got:
        print("%6.1f %7d  %s" % (g["value"], g["d"]["total"], g["file"]))
    print("left: " + why)
    sys.exit(0 if len(got) == a.n else 1)
