"""Masonry whose courses or bricks are out of measure: where a metre of the picture is not a metre of the wall (picture 135 of the first critic, the
brick that shrinks into a whirl on a round corner).

For every triangle with a coursed slot: how long a metre of the texture is on the surface, along the courses (u) and across them (v), and how far the
two are from square to each other. 1 and 1 and 90 degrees is right. Prints square metres by how far they are out, and where the worst lie.
.venv/bin/python tools/art/courses.py [--slot brick_bank,brick_paving] [--npz work/art/geo/world.npz] [--out FILE.json] [--top 12]"""
import argparse
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from world import WORK

SLOTS = ("brick_bank", "brick_paving", "brick_sett", "brick_wall", "stone_wall", "granite_ashlar", "tile_cream", "tile_green")


def measure(V, T, UV):
    """Per triangle: metres of surface per metre of u (along v = const), per metre of v, degrees between them, area."""
    p, u = V[T].astype(float), UV[T].astype(float)
    e1, e2 = p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]
    d1, d2 = u[:, 1] - u[:, 0], u[:, 2] - u[:, 0]
    det = d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0]
    A = np.linalg.norm(np.cross(e1, e2), axis=1) / 2
    ok = np.abs(det) > 1e-4 * np.maximum(A, 1e-12)
    D = np.where(ok, det, 1.0)[:, None]
    Pu = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) / D
    Pv = (e2 * d1[:, 0:1] - e1 * d2[:, 0:1]) / D
    lu, lv = np.linalg.norm(Pu, axis=1), np.linalg.norm(Pv, axis=1)
    c = (Pu * Pv).sum(1) / np.maximum(lu * lv, 1e-12)
    ang = np.degrees(np.arccos(np.clip(c, -1, 1)))
    # what is measured of a brick is its length along the course and the thickness of the course (at right angles to it)
    thick = lv * np.sin(np.radians(ang))
    lu, thick = np.where(ok, lu, 0.0), np.where(ok, thick, 0.0)
    return lu, thick, np.where(ok, ang, 0.0), A


def out_of(lu, lv, ang, by=1.25, skew=12.0):
    return (lu > by) | (lu < 1 / by) | (lv > by) | (lv < 1 / by) | (np.abs(ang - 90) > skew)


def table(V, T, UV, slot, slots, zone=None, zones=None, pick=SLOTS, top=12, cell=3.0):
    r = {}
    for s in pick:
        if s not in slots:
            continue
        k = np.flatnonzero(slot == slots.index(s))
        lu, lv, ang, A = measure(V, T[k], UV)
        real = A > 1e-7
        d = dict(m2=float(A.sum()))
        for nm, by, sk in (("out_1.1", 1.1, 6.0), ("out_1.25", 1.25, 12.0), ("out_1.6", 1.6, 25.0)):
            d[nm] = float(A[real & out_of(lu, lv, ang, by, sk)].sum())
        d["brick_short"] = float(A[real & (lu < 0.75)].sum())
        d["brick_long"] = float(A[real & (lu > 1.33)].sum())
        d["course_thin"] = float(A[real & (lv < 0.75)].sum())
        d["course_thick"] = float(A[real & (lv > 1.33)].sum())
        d["skew_12"] = float(A[real & (np.abs(ang - 90) > 12)].sum())
        c = V[T[k]].mean(1)
        bad = real & out_of(lu, lv, ang)
        key = np.floor(c[bad] / cell).astype(int)
        where = []
        if len(key):
            u, inv = np.unique(key, axis=0, return_inverse=True)
            inv = inv.reshape(-1)
            a = np.bincount(inv, A[bad])
            for j in np.argsort(-a)[:top]:
                m = np.flatnonzero(bad)[inv == j]
                where.append(dict(m2=round(float(a[j]), 2), at=[round(float(x), 1) for x in c[m].mean(0)], zone=zones[int(np.bincount(zone[k[m]]).argmax())] if zones else "",
                                  lu=[round(float(q), 2) for q in np.percentile(lu[m], [5, 50, 95])], lv=[round(float(q), 2) for q in np.percentile(lv[m], [5, 50, 95])], ang=round(float(np.median(np.abs(ang[m] - 90))), 1)))
        d["where"] = where
        r[s] = d
    return r


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--npz", default=os.path.join(WORK, "geo", "world.npz"))
    ap.add_argument("--slot")
    ap.add_argument("--out")
    ap.add_argument("--top", type=int, default=8)
    a = ap.parse_args()
    g = np.load(a.npz)
    info = json.load(open(a.npz.replace(".npz", ".json")))
    r = table(g["V"], g["T"], g["UV"], g["slot"], info["slots"], g["zone"], info["zones"], a.slot.split(",") if a.slot else SLOTS, a.top)
    for s, d in r.items():
        print("%-15s %8.1f m2   out of measure by 10 %%: %6.1f   25 %%: %6.1f   60 %%: %6.1f   | bricks short %6.1f long %6.1f  courses thin %6.1f thick %6.1f  skew %6.1f"
              % (s, d["m2"], d["out_1.1"], d["out_1.25"], d["out_1.6"], d["brick_short"], d["brick_long"], d["course_thin"], d["course_thick"], d["skew_12"]))
        for w in d["where"]:
            print("      %6.2f m2 at %s %s  brick %s  course %s  skew %s" % (w["m2"], w["at"], w["zone"], w["lu"], w["lv"], w["ang"]))
    if a.out:
        json.dump(r, open(a.out, "w"), indent=1)
