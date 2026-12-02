#!/usr/bin/env python3
"""Speed on rails and in manuals, in m/s.

  railspeed.py [--out work/measure_games/railspeed.json]

Scale comes from rolling frames in the same camera solve (feet 0.11 m above the plane fitted to solved
points near the feet; distance from the shin and neck-hip lengths, see heights.py). Where that solve has too few
points near the feet, the scale comes from another solve of the same shot that shares frames with it (column
'scale solve'): the ratio of the distances between camera positions in the shared frames converts one to the other. Feet position in every
frame = scale * camera centre + distance * ray. Speed = length of the slope of a straight-line fit of that
position against time over the window (and over its first and last third). A turning window would give a
low value, so windows are straight. Uncertainty +-8 % (scale) and +-0.5 m/s (distance noise).
"""
import argparse
import json
import os
import sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import heights as Hh  # noqa: E402

ROOT = Hh.ROOT
# id | clip | solve | scale solve (None = same) | rolling frames for the scale | window to measure | what
WINS = [
    ("GR5", "thps34-pc-b", "thps34-pc-b_5006_f", "thps34-pc-b_5004_f", [(5004, 5048)], (5060, 5128), "grind, kinked pole, Kona"),
    ("GR5roll", "thps34-pc-b", "thps34-pc-b_5006_f", "thps34-pc-b_5004_f", [(5004, 5048)], (5008, 5046), "rolling just before that grind"),
    ("GR7", "thps34-pc-b", "thps34-pc-b_2592_f", None, [(2656, 2680)], (2592, 2636), "grind, arcade rail (curved)"),
    ("GR7roll", "thps34-pc-b", "thps34-pc-b_2592_f", None, [(2656, 2680)], (2658, 2680), "rolling after it"),
    ("MA-B5180", "thps34-pc-b", "thps34-pc-b_5180_f", None, [(5180, 5216)], (5180, 5216), "manual, flat ground"),
    ("GH1", "thps12-pc-a", "thps12-pc-a_234_f", None, [(345, 384)], (240, 308), "grind, Warehouse rail"),
    ("GH3", "thps12-pc-b", "thps12-pc-b_440_f", None, [(478, 500)], (440, 470), "nosegrind on a helicopter blade, Hangar"),
    ("GH3roll", "thps12-pc-b", "thps12-pc-b_440_f", None, [(478, 500)], (480, 500), "rolling after it"),
]


def link(d, e):
    """scale factor that turns lengths of solve e into lengths of solve d, from the shared frames"""
    common = [k for k in d["fr"] if k in set(e["fr"].tolist())]
    i = [int(np.where(d["fr"] == k)[0][0]) for k in common]
    j = [int(np.where(e["fr"] == k)[0][0]) for k in common]
    A, B = d["C"][i], e["C"][j]
    n = len(common)
    if n < 5:
        return None
    r = []
    for a in range(n):
        for b in range(a + max(3, n // 3), n):
            r.append(np.linalg.norm(B[a] - B[b]) / np.linalg.norm(A[a] - A[b]))
    return float(np.median(r)), float(np.std(r) / np.median(r)), n


def speed(d, s, a, b):
    P = s * d["C"] + d["Z"][:, None] * d["qw"]
    m = (d["fr"] >= a) & (d["fr"] <= b)
    if m.sum() < 8:
        return None
    t = d["t"][m] - d["t"][m].mean()
    A = np.stack([np.ones(m.sum()), t], 1)
    x, *_ = np.linalg.lstsq(A, P[m], rcond=None)
    r = P[m] - A @ x
    return float(np.linalg.norm(x[1])), float(np.sqrt((r ** 2).sum(1).mean())), int(m.sum())


def camspeed(d, s, a, b):
    m = (d["fr"] >= a) & (d["fr"] <= b)
    t = d["t"][m] - d["t"][m].mean()
    A = np.stack([np.ones(m.sum()), t], 1)
    x, *_ = np.linalg.lstsq(A, s * d["C"][m], rcond=None)
    return float(np.linalg.norm(x[1]))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(ROOT, "work", "measure_games", "railspeed.json"))
    a = ap.parse_args()
    out = []
    for i, clip, solve, ssolve, ground, (fa, fb), what in WINS:
        d = Hh.prepare(clip, solve)
        e = Hh.prepare(clip, ssolve) if ssolve else d
        if d is None or e is None:
            print(i, "no solve or pose yet")
            continue
        ps = Hh.plane_scale(e, ground)
        if ps is None:
            print(i, "no plane")
            continue
        s, lk = ps[2], None
        if ssolve:
            lk = link(d, e)
            if lk is None:
                print(i, "no shared frames")
                continue
            s = ps[2] * lk[0]
        v = speed(d, s, fa, fb)
        if v is None:
            print(i, "too few frames")
            continue
        third = (fb - fa) / 3.0
        v0, v1 = speed(d, s, fa, fa + third), speed(d, s, fb - third, fb)
        r = dict(id=i, clip=clip, frames=f"{fa}-{fb}", what=what, speed=v[0], resid=v[1], n=v[2], first_third=v0 and v0[0], last_third=v1 and v1[0], camera_speed=camspeed(d, s, fa, fb),
                 plane=f"{ps[4]}/{ps[5]}", link=lk, scale_spread=[float(ps[3].min() / ps[2]), float(ps[3].max() / ps[2])])
        out.append(r)
        f = lambda x: "-" if x is None else f"{x:.1f}"
        print(f"{i:9s} {clip} {r['frames']} {what}: {v[0]:.1f} m/s (first third {f(r['first_third'])}, last {f(r['last_third'])}), camera {r['camera_speed']:.1f}, resid {v[1]:.2f} m, n={v[2]}, plane {r['plane']}, scale spread {r['scale_spread'][0]:.2f}-{r['scale_spread'][1]:.2f}, link {lk}")
    json.dump(out, open(a.out, "w"), indent=1)


if __name__ == "__main__":
    main()
