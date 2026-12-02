#!/usr/bin/env python3
"""Measures of the airs of saved runs (game/tests/tape_airs.gd): how he comes up to the lip (knees, how far the hips are over the board, how far the line of him is from the board's normal), how the
air is turned (shoulders and hips ahead of the board, how far the line of him is from the sky), how long he is the same picture, how he meets the wall.

    tape_measure.py DIR[,DIR2] [--tape NAME] [--least 0.9] [--vert 1]
"""
import argparse
import glob
import json
import math
import os
import numpy as np

JN = ["HIPS", "CHEST", "NECK", "HEAD", "LUA", "LLA", "LH", "RUA", "RLA", "RH", "LUL", "LLL", "LF", "RUL", "RLL", "RF"]


def ang(a, b):
    a, b = np.array(a, float), np.array(b, float)
    return math.degrees(math.acos(max(-1.0, min(1.0, a @ b / (np.linalg.norm(a) * np.linalg.norm(b) + 1e-9)))))


def knee(r, s):
    a, b, c = [np.array(r[s + k]) for k in ("UL", "LL", "F")]
    return ang(a - b, c - b)


def knees(r):
    return (knee(r, "L") + knee(r, "R")) / 2


def feet(r):
    return (np.array(r["LF"]) + np.array(r["RF"])) / 2


def b_up(r):
    f = np.array(r["B1"]) - np.array(r["B0"])
    x = np.array(r["BX"])
    u = np.cross(f, x)
    u /= np.linalg.norm(u)
    return u if u @ np.array(r["up"]) >= 0 or r["st"] == 1 else u


def hip_h(r):
    return float(np.linalg.norm(np.array(r["HIPS"]) - (np.array(r["B0"]) + np.array(r["B1"])) / 2))


def body(r):
    return np.array(r["HEAD"]) - feet(r)


def trunk(r):
    return np.array(r["NECK"]) - np.array(r["HIPS"])


def fold(r):
    th = ((np.array(r["LLL"]) - np.array(r["LUL"])) + (np.array(r["RLL"]) - np.array(r["RUL"]))) / 2
    return ang(trunk(r), th)


def yaw(a, b):
    d = np.array(b) - np.array(a)
    return math.degrees(math.atan2(d[0], d[2]))


def wrap(a):
    return (a + 180) % 360 - 180


def shape(r):
    """the joints about the hips, as they stand in the world"""
    h = np.array(r["HIPS"])
    return np.array([np.array(r[j]) - h for j in JN])


def own(r):
    """... and in the frame of the board: a turn that takes all of him along is not motion"""
    f = np.array(r["B1"]) - np.array(r["B0"])
    f /= np.linalg.norm(f)
    x = np.array(r["BX"])
    u = np.cross(f, x)
    u /= np.linalg.norm(u)
    x = np.cross(u, f)
    return shape(r) @ np.array([x, u, f]).T


def still(fr, how, near):
    """the longest time nothing of him is further than `near` m (mean over the joints) from how he was"""
    S = [how(r) for r in fr]
    best = (0.0, 0.0)
    for i in range(len(S)):
        j = i
        while j + 1 < len(S) and np.mean(np.linalg.norm(S[j + 1] - S[i], axis=1)) < near:
            j += 1
        if fr[j]["t"] - fr[i]["t"] > best[0]:
            best = (fr[j]["t"] - fr[i]["t"], fr[i]["t"])
    return best


def rows(d, tape, least, vert):
    out = []
    for f in sorted(glob.glob(os.path.join(d, (tape or "*") + ".json"))):
        for a in json.load(open(f))["airs"]:
            if a["T"] < least or a["va"] < vert:
                continue
            out.append((os.path.basename(f)[:-5], a))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("dirs")
    ap.add_argument("--tape")
    ap.add_argument("--least", type=float, default=0.9)
    ap.add_argument("--vert", type=int, default=1)
    ap.add_argument("--what", default="lip,turn,still,land")
    a = ap.parse_args()
    for d in a.dirs.split(","):
        R = rows(d, a.tape, a.least, a.vert)
        print("==", d, len(R))
        acc = {}
        for nm, x in R:
            fr = x["frames"]
            n0 = x["n0"]
            t0 = x["t0"]
            at = lambda t: fr[max(0, min(len(fr) - 1, n0 + int(round(t * 60))))]
            s = "%-16s %6.2f T %.2f %5.0f %-8s %-7s |" % (nm[:16], t0, x["T"], x["spin"], x["flip"], x["grab"])
            if "lip" in a.what:
                ks = [knees(at(t)) for t in (-0.5, -0.4, -0.3, -0.2, -0.1, 0.0, 0.1, 0.2)]
                hs = [hip_h(at(t)) for t in (-0.4, -0.3, -0.2, -0.1, 0.0, 0.1)]
                ln = [ang(body(at(t)), at(t)["up"]) for t in (-0.3, -0.2, -0.1, 0.0)]
                s += " knees -.5.. " + " ".join("%3.0f" % k for k in ks) + " hips -.4.. " + " ".join("%.2f" % k for k in hs) + " off -.3.. " + " ".join("%2.0f" % k for k in ln)
                acc.setdefault("knees", []).append(ks)
                acc.setdefault("hips", []).append(hs)
                acc.setdefault("off", []).append(ln)
            air = [r for r in fr if t0 + 0.05 <= r["t"] <= t0 + x["T"] - 0.05]
            if "still" in a.what:
                w1 = still(air, shape, 0.06)
                w2 = still(air, own, 0.06)
                s += " still world %.2f at %.2f own %.2f at %.2f" % (w1[0], w1[1] - t0, w2[0], w2[1] - t0)
                acc.setdefault("still", []).append([w1[0], w2[0]])
            if "land" in a.what:
                T = x["T"]
                kl = [knees(at(T + t)) for t in (-0.4, -0.3, -0.2, -0.1, 0.0, 0.1, 0.2, 0.3)]
                fl = [fold(at(T + t)) for t in (-0.3, -0.1, 0.0)]
                s += " land -.4.. " + " ".join("%3.0f" % k for k in kl) + " fold " + " ".join("%3.0f" % k for k in fl)
                acc.setdefault("land", []).append(kl)
            print(s)
        for k, v in acc.items():
            print("  mean", k, np.round(np.mean(np.array(v), axis=0), 2))


if __name__ == "__main__":
    main()
