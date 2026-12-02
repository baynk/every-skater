#!/usr/bin/env python3
"""How long a man hangs in one pose in an air, and how much two airs after each other are alike (folders written by game/tests/tape_airs.gd).

    airs_hang.py DIR [DIR2 ...] [--list] [--least 1.0] [--flat]      (--flat: the airs that are not over a wall)

The pose is how far fifteen joints and the two ends of the board are from each other (what turns or tips all of him is no movement in him). hang: the longest time in which no two of his
poses are further apart than NEAR (mean of the distances, metres), between 0.12 s off the lip and 0.06 s before the wheels. alike: the mean distance of the poses of two airs after each other
at the same eighths of their time. legs: how far the hips come and go over the board between 0.3 s off the lip and 0.35 s before the wheels (metres); hands: how far the hands from each other.
"""
import glob
import json
import os
import sys
import numpy as np

JS = ("HIPS", "CHEST", "HEAD", "LUA", "RUA", "LLA", "RLA", "LH", "RH", "LUL", "RUL", "LLL", "RLL", "LF", "RF", "B0", "B1")
IU = np.triu_indices(len(JS), 1)
NEAR = 0.10


def pose(r):
    p = np.array([r[j] for j in JS])
    return np.linalg.norm(p[:, None] - p[None], axis=2)[IU]


def hang(P, ts):
    best = 0.0
    n = len(P)
    D = np.array([np.abs(P - a).mean(axis=1) for a in P])
    i = 0
    for j in range(n):
        while D[i:j + 1, i:j + 1].max() > NEAR:
            i += 1
        best = max(best, ts[j] - ts[i])
    return best


def one(a):
    t0, T = a["t0"], a["T"]
    fr = [r for r in a["frames"] if t0 + 0.12 < r["t"] < t0 + T - 0.06]
    if len(fr) < 20:
        return None
    P = np.array([pose(r) for r in fr])
    ts = [r["t"] for r in fr]
    hb = [np.linalg.norm(np.array(r["HIPS"]) - (np.array(r["B0"]) + np.array(r["B1"])) / 2) for r in fr]
    k = [j for j, t in enumerate(ts) if t0 + 0.30 < t < t0 + T - 0.35] or [0]
    at = lambda u: P[int(np.argmin([abs(t - (t0 + u * T)) for t in ts]))]
    h1 = [np.linalg.norm(np.array(fr[i]["LH"]) - np.array(fr[i]["RH"])) for i in k]
    return {"t0": t0, "T": T, "grab": a["grab"], "flip": a["flip"], "turn": max(abs(a["spin"]), a["auto"]), "hang": hang(P, ts), "legs": float(np.ptp([hb[i] for i in k])), "hands": float(np.ptp(h1)),
            "at": [at(u) for u in (0.25, 0.375, 0.5, 0.625, 0.75)]}


def apart(a, b):
    return float(np.mean([np.abs(x - y).mean() for x, y in zip(a["at"], b["at"])]))


def folder(d, least):
    out = []
    for f in sorted(glob.glob(os.path.join(d, "*.json"))):
        last = None
        for a in json.load(open(f))["airs"]:
            if a["T"] < least or ("--flat" in sys.argv) == bool(a["va"]):
                continue
            o = one(a)
            if o is None:
                continue
            o["tape"] = os.path.basename(f)[:-5]
            o["apart"] = apart(last, o) if last is not None else None
            last = o
            out.append(o)
    return out


def main():
    av = [x for x in sys.argv[1:] if not x.startswith("--")]
    least = float(sys.argv[sys.argv.index("--least") + 1]) if "--least" in sys.argv else 1.0
    av = [x for x in av if os.path.isdir(x)]
    for d in av:
        os_ = folder(d, least)
        if "--list" in sys.argv:
            for o in os_:
                print("%-26s %6.2f T %.2f %-7s %-9s turn %3.0f  hang %.2f  legs %.2f  hands %.2f  apart %s" % (o["tape"], o["t0"], o["T"], o["grab"], o["flip"], o["turn"], o["hang"], o["legs"], o["hands"], "%.2f" % o["apart"] if o["apart"] is not None else "-"))
        kinds = {"spin+grab": lambda o: o["grab"] and o["turn"] > 250, "round+grab": lambda o: o["grab"] and 100 < o["turn"] <= 250, "fakie+grab": lambda o: o["grab"] and o["turn"] <= 100, "flip": lambda o: not o["grab"] and o["flip"], "bare": lambda o: not o["grab"] and not o["flip"], "all": lambda o: True}
        print(d, len(os_), "airs of", least, "s and more")
        for k, f in kinds.items():
            s = [o for o in os_ if f(o)]
            if s:
                ap = [o["apart"] for o in s if o["apart"] is not None]
                print("  %-11s %3d  hang median %.2f worst %.2f  over 0.5 s %3d   legs %.2f  hands %.2f  apart mean %.3f, under 0.15: %d of %d" % (k, len(s), np.median([o["hang"] for o in s]), max(o["hang"] for o in s), sum(o["hang"] > 0.5 for o in s), np.mean([o["legs"] for o in s]), np.mean([o["hands"] for o in s]), np.mean(ap) if ap else 0, sum(x < 0.15 for x in ap), len(ap)))


if __name__ == "__main__":
    main()
