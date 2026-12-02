#!/usr/bin/env python3
"""The best ten seconds of tapes, by what the judges of the pairs looked at (rounds/02/pairs_try): window_rank.py [--most 5] [--whole] TAPE.json ...
--whole: a line for each run instead: all its ten seconds, the weakest tenth of them, waits, poses, big airs.

How much is done (tricks, big airs, far drops), of how many of five kinds (big air, flip, edge, manual, wall), how long nothing was done, how long one grind is.
It says where to look; what it looks like is for eyes."""
import argparse
import json
import os
import sys

SECS = 10.0
BIG = 1.25


def air_of(d, t):
    for a in d["airs"]:
        if abs(a[0] - t["t1"]) < 0.08:
            return a
    return None


def kind(d, t):
    if t["kind"] == "air":
        a = air_of(d, t)
        return "air" if a and a[1] >= BIG else "flip"
    return {"grind": "edge"}.get(t["kind"], t["kind"])


def measure(d, s):
    ts = [t for t in d["tricks"] if t["full"] >= 40 and t["t1"] > s + 0.2 and t["t0"] < s + SECS - 0.2]
    kinds = {kind(d, t) for t in ts if t["kind"] != "revert"}
    last, wait, waits = s, 0.0, 0.0
    for t in ts:
        g = t["t0"] - last
        wait = max(wait, g)
        waits += max(0.0, g - 1.6) + 2.0 * max(0.0, g - 2.2)
        last = max(last, t["t1"])
    g = s + SECS - last
    wait = max(wait, g)
    waits += max(0.0, g - 1.6) + 2.0 * max(0.0, g - 2.2)
    pose = max([g[6] if len(g) > 6 else g[1] for g in d["grinds"] if s < g[0] - g[1] / 2 < s + SECS] or [0.0])
    v = 0.0
    for t in ts:
        a = air_of(d, t) if t["kind"] == "air" else None
        v += {"air": 0.4, "grind": 1.0, "wall": 1.4, "manual": 0.3}.get(t["kind"], 0.1) + min(t["full"], 700) / 350.0
        if a:
            v += 3.0 * max(0.0, a[1] - 1.0) + 0.8 * max(0.0, a[3] - 1.0)
    v *= 0.6 + 0.1 * len(kinds)
    v -= 2.0 * waits + 1.6 * max(0.0, pose - 3.0)
    return {"start": s, "value": v, "n": len(ts), "kinds": len(kinds), "wait": wait, "pose": pose}


def best(d, most):
    end = max([t["t1"] for t in d["tricks"]] + [0.0]) + 1.0
    got = sorted((measure(d, k / 4.0) for k in range(0, int(max(0.0, min(end, d["seconds"]) - SECS) * 4) + 1)), key=lambda m: -m["value"])
    out = []
    for m in got:
        if all(abs(m["start"] - q["start"]) >= 6.0 for q in out):
            out.append(m)
        if len(out) >= most:
            break
    return out


def whole(d):
    """All the ten seconds of a run, one from each second of it."""
    m = [measure(d, float(k)) for k in range(0, int(d["seconds"] - SECS) + 1)]
    v = sorted(q["value"] for q in m)
    ts = [t for t in d["tricks"] if t["full"] >= 40]
    last, waits = 0.0, []
    for t in ts:
        waits.append(t["t0"] - last)
        last = max(last, t["t1"])
    poses = [g[6] if len(g) > 6 else g[1] for g in d["grinds"]]
    return {"mean": sum(v) / len(v), "low": sum(v[:max(1, len(v) // 10)]) / max(1, len(v) // 10), "kinds": sum(q["kinds"] for q in m) / len(m), "tricks": len(ts), "waits2": sum(w > 2.0 for w in waits), "waits25": sum(w > 2.5 for w in waits), "longest": max(waits + [0.0]),
            "pose": max(poses + [0.0]), "big": sum(a[1] >= BIG for a in d["airs"]), "huge": sum(a[1] >= 1.4 for a in d["airs"])}


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--most", type=int, default=5)
    ap.add_argument("tapes", nargs="+")
    ap.add_argument("--whole", action="store_true")
    a = ap.parse_args()
    if a.whole:
        print("%-34s %7s %6s %6s %5s %6s %6s %6s %8s %6s %5s %6s" % ("run", "points", "mean", "low", "kinds", "tricks", ">2 s", ">2.5", "longest", "pose", "1.25s", "1.4 s"))
        for p in a.tapes:
            d = json.load(open(p))
            m = whole(d)
            print("%-34s %7d %6.1f %6.1f %5.1f %6d %6d %6d %8.1f %6.1f %5d %6d" % ("/".join(p.split("/")[-2:])[-34:], d["total"], m["mean"], m["low"], m["kinds"], m["tricks"], m["waits2"], m["waits25"], m["longest"], m["pose"], m["big"], m["huge"]))
        sys.exit(0)
    all_ = []
    for p in a.tapes:
        d = json.load(open(p))
        if "tricks" not in d:
            continue
        for m in best(d, a.most):
            all_.append((m["value"], os.path.basename(p), m, d))
    all_.sort(key=lambda q: -q[0])
    for v, p, m, d in all_:
        s = m["start"]
        print("%5.1f  %-22s from %5.1f: %2d tricks of %d kinds, longest wait %.1f, longest grind %.1f   %s" % (v, p, s, m["n"], m["kinds"], m["wait"], m["pose"], "; ".join("%.1f %s" % (t["t0"] - s, t["name"]) for t in d["tricks"] if t["full"] >= 40 and t["t1"] > s + 0.2 and t["t0"] < s + SECS - 0.2)[:230]))
