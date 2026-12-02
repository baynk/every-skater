#!/usr/bin/env python3
"""Ten seconds of tapes, told second by second from the tapes' own lists: moments_list.py CHOICE.json OUT.json
CHOICE.json: [{"kind", "tape", "start", "shows"}] (tape: path from the worktree)."""
import json
import math
import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))


def air_of(d, t):
    return next((a for a in d["airs"] if abs(a[0] - t["t1"]) < 0.08), None)


def told(d, t):
    s = t["name"] + (" (%s)" % t["what"] if t["what"] and t["what"] not in t["name"] else "")
    a = air_of(d, t) if t["kind"] == "air" else None
    if a and a[1] >= 1.0:
        s += ": %.2f s in the air, %.1f m over where he left" % (a[1], a[2]) + (", %.1f m down" % a[3] if a[3] >= 1.8 else "") + (", %.1f m far" % a[7] if a[7] >= 6.0 else "") + (", a hand on the board for %.2f s" % a[8] if len(a) > 8 and a[8] > 0.3 else "")
    if t["kind"] == "grind":
        g = next((g for g in d["grinds"] if abs(g[0] - t["t1"]) < 0.12), None)
        if g:
            s += ": %.2f s, %.1f m on it" % (g[1], g[2])
    if t["kind"] == "wall":
        s += ": %.2f s on the wall" % (t["t1"] - t["t0"])
    if t["kind"] == "manual":
        s += ": %.1f s" % (t["t1"] - t["t0"])
    return s


def district(d, t):
    z = ""
    for n, at in d["districts"]:
        if at <= t:
            z = n
    return z


def speed(d, a, b):
    p = [q for q in d["path"] if a - 1e-6 <= q[0] <= b + 1e-6]
    if len(p) < 2:
        return 0.0
    return sum(math.dist(p[i][1:4], p[i + 1][1:4]) for i in range(len(p) - 1)) / (p[-1][0] - p[0][0])


def seconds(d, start, n=10):
    out, z = [], None
    for k in range(n):
        a, b = start + k, start + k + 1
        words = []
        here = district(d, b)
        if here != z:
            words.append("[%s]" % here)
            z = here
        for t in d["tricks"]:
            if t["full"] < 10:
                continue
            if a <= t["t0"] < b:
                words.append("%.1f %s" % (t["t0"] - start, told(d, t)))
            elif t["t0"] < a < t["t1"] - 0.05:
                words.append("%s (goes on)" % t["name"])
        if not [w for w in words if not w.startswith("[")]:
            words.append("rolls, %.1f m/s" % speed(d, a, b))
        out.append("%d-%d s: " % (k, k + 1) + "; ".join(words))
    return out


def nothing(d, start, n=10.0):
    """The whole seconds of it in which nothing is done."""
    out = []
    for k in range(int(n)):
        a, b = start + k, start + k + 1
        if not [t for t in d["tricks"] if t["full"] >= 10 and t["t1"] > a and t["t0"] < b]:
            out.append(float(a))
    return out


if __name__ == "__main__":
    choice = json.load(open(sys.argv[1]))
    out = []
    for c in choice:
        d = json.load(open(os.path.join(ROOT, c["tape"])))
        e = dict(c)
        e["tape"] = os.path.abspath(os.path.join(ROOT, c["tape"]))
        e["tape_seconds"], e["total"], e["falls"] = d["seconds"], d["total"], d["falls"]
        e["whole_seconds_with_nothing"] = [round(x - c["start"], 1) for x in nothing(d, c["start"])]
        e["second_by_second"] = seconds(d, c["start"])
        out.append(e)
    json.dump(out, open(sys.argv[2], "w"), indent=1)
    for e in out:
        print("%-28s %s from %.1f s, nothing in %s" % (e["kind"], os.path.basename(e["tape"]), e["start"], e["whole_seconds_with_nothing"]))
