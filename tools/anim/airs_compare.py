#!/usr/bin/env python3
"""Two states of the body over the same airs of saved runs (folders written by game/tests/tape_airs.gd), in numbers: is an air another one (time, spin), joints that jump, a hand over the head, the
trunk flat, folded over long legs, the knees as the wheels come down, how much a hold moves.

    airs_compare.py OLD_DIR NEW_DIR
"""
import glob
import json
import os
import sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from tape_measure import ang, fold, knees, own, shape, trunk

LIM = (("HIPS", .030), ("CHEST", .034), ("HEAD", .040), ("LH", .075), ("RH", .075), ("LLL", .070), ("RLL", .070))     # m/picture/picture: the motion audit's


def cam_shape(r):
    c = np.array(r["cam"][0])
    z = c - np.array(r["HIPS"])
    z /= np.linalg.norm(z)
    x = np.cross((0, 1, 0), z)
    x /= np.linalg.norm(x)
    return shape(r) @ np.array([x, np.cross(z, x)]).T


def one(a):
    fr, n0, t0, T = a["frames"], a["n0"], a["t0"], a["T"]
    air = [r for r in fr if t0 < r["t"] < t0 + T]
    w = [r for r in fr if t0 - 0.5 < r["t"] < t0 + T + 0.3]
    o = {"T": T, "spin": a["spin"], "grab": a["grab"]}
    for j, lim in LIM:
        p = np.array([r[j] for r in w])
        o["jump " + j] = int((np.linalg.norm(p[2:] - 2 * p[1:-1] + p[:-2], axis=1) > lim).sum())
    o["jumps"] = sum(o["jump " + j] for j, _ in LIM)
    tr = np.array([ang(trunk(r), (0, 1, 0)) for r in air])
    o["trunk flat, s"] = float((tr > 80).sum() / 60)
    o["hand over head, s"] = float((np.array([max(r["LH"][1], r["RH"][1]) - r["HEAD"][1] for r in air]) > 0.15).sum() / 60)
    o["knees at touch"] = knees(fr[min(n0 + int(round(T * 60)), len(fr) - 1)])
    o["folded over long legs"] = sum(1 for r in fr if 0.15 < r["t"] - t0 < T - 0.05 and r["st"] == 1 and ang(trunk(r), (0, 1, 0)) > 60 and knees(r) > 80 and fold(r) < 115)
    hold = [r for r in fr if r["gw"] > 0.9 and t0 < r["t"] < t0 + T]
    if a["va"] and T >= 0.9 and len(hold) >= 18:
        S = [cam_shape(r) for r in hold]
        D = np.array([[np.mean(np.linalg.norm(p - q, axis=1)) for q in S] for p in S])
        W = min(18, len(S) - 1)
        kind = "spin" if abs(a["spin"]) >= 220 else ("round" if a["auto"] > 90 else "fakie")
        o["hold"] = (kind, float(D.max()), float(min(max(D[i, i:i + W + 1]) for i in range(len(S) - W))))
    return o


def load(d):
    out = {}
    for f in sorted(glob.glob(os.path.join(d, "*.json"))):
        if "pipe" in os.path.basename(f):
            continue
        for a in json.load(open(f))["airs"]:
            out[(os.path.basename(f)[:-5], a["t0"])] = (a["va"], a["T"], one(a))
    return out


def main():
    A, B = load(sys.argv[1]), load(sys.argv[2])
    print("airs old %d new %d, in both %d" % (len(A), len(B), len(set(A) & set(B))))
    print("other time or spin:", sum(1 for k in set(A) & set(B) if (A[k][2]["T"], A[k][2]["spin"], A[k][2]["grab"]) != (B[k][2]["T"], B[k][2]["spin"], B[k][2]["grab"])))
    both = [k for k in sorted(A) if k in B and A[k][0] and A[k][1] > 0.5]
    print("off a wall and over 0.5 s: %d" % len(both))
    for m in ["trunk flat, s", "hand over head, s", "jumps"] + ["jump " + j for j, _ in LIM]:
        print("  %-24s %8.2f -> %8.2f" % (m, sum(A[k][2][m] for k in both), sum(B[k][2][m] for k in both)))
    print("  %-24s %8.1f -> %8.1f" % ("knees at touch (mean)", np.mean([A[k][2]["knees at touch"] for k in both]), np.mean([B[k][2]["knees at touch"] for k in both])))
    every = [k for k in A if k in B]
    print("pictures folded over long legs, all airs: %d -> %d" % (sum(A[k][2]["folded over long legs"] for k in every), sum(B[k][2]["folded over long legs"] for k in every)))
    for kind in ("fakie", "round", "spin"):
        r = [(A[k][2]["hold"], B[k][2]["hold"]) for k in both if "hold" in A[k][2] and "hold" in B[k][2] and A[k][2]["hold"][0] == kind]
        if r:
            print("holds %-6s %3d   range %.3f -> %.3f   least change in 0.3 s %.3f -> %.3f" % (kind, len(r), np.mean([x[0][1] for x in r]), np.mean([x[1][1] for x in r]), np.mean([x[0][2] for x in r]), np.mean([x[1][2] for x in r])))


if __name__ == "__main__":
    main()
