#!/usr/bin/env python3
"""Where there are leaves, for the judge of the camera (game/tests/cam_judge.gd, "in leaves"): a lens in a crown or a shrub sees leaves and nothing else.

  .venv/bin/python -W ignore tools/check/crowns.py        reads work/art/geo (the art desk's trees and shrubs, where each stands), writes game/tests/crowns.json

Cells of 0.25 m of the place in which a leaf card is, up to 8 m over the lowest ground under it inside the walls. Run it again when the trees or shrubs change."""
import json
import os
import sys

import numpy as np

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
GEO = os.path.join(ROOT, "work", "art", "geo")
CELL = 0.25


def points(V, T, step=0.11):
    """Over every triangle, points no further apart than that."""
    out = []
    P = V[T]
    L = np.linalg.norm(np.stack([P[:, 1] - P[:, 0], P[:, 2] - P[:, 1], P[:, 0] - P[:, 2]]), axis=2).max(0)
    n = np.clip(np.ceil(L / step).astype(int), 1, 40)
    for k in np.unique(n):
        q = P[n == k]
        for i in range(k + 1):
            for j in range(k + 1 - i):
                a, b = i / k, j / k
                out.append(q[:, 0] * (1 - a - b) + q[:, 1] * a + q[:, 2] * b)
    return np.concatenate(out)


def cells(P):
    return np.unique(np.floor(P / CELL).astype(np.int32), axis=0)


def main():
    w = np.load(os.path.join(GEO, "world.npz"))
    V = w["V"]
    meta = json.load(open(os.path.join(ROOT, "game", "level", "meta.json")))
    sp = np.array([s["pos"] if isinstance(s, dict) else s for s in meta["spawns"]], float)
    lo, hi = np.percentile(V, 1, axis=0) - 2, np.percentile(V, 99, axis=0) + 2
    print("level", lo.round(1), hi.round(1), "spawns", len(sp))
    z, zs = np.load(os.path.join(GEO, "trees.npz")), np.load(os.path.join(GEO, "spruce.npz"))
    kinds = {}
    for v in range(3):
        kinds["lime", v] = points(z["%d_0_leaf_V" % v], z["%d_0_leaf_T" % v])
        kinds["spruce", v] = points(zs["%d_0_leaf_V" % v], zs["%d_0_leaf_T" % v])
    out = {}
    for t in json.load(open(os.path.join(GEO, "trees.json"))):
        P = kinds[t.get("kind", "lime"), t["v"]]
        c, s = np.cos(t["a"]) * t["s"], np.sin(t["a"]) * t["s"]
        Q = np.stack([P[:, 0] * c + P[:, 2] * s, P[:, 1] * t["s"], -P[:, 0] * s + P[:, 2] * c], 1) + t["p"]
        Q = Q[(Q > lo).all(1) & (Q < hi).all(1)]
        if len(Q):
            out.setdefault("lime" if t["near"] else "wood", []).append(cells(Q))
    pm, pj = np.load(os.path.join(GEO, "props_models.npz")), json.load(open(os.path.join(GEO, "props_models.json")))
    for g in pj["groups"]:
        if g["name"] not in ("shrub_02", "fern_02", "nettle_plant"):
            continue
        nm = g["lods"][0][0]
        P = np.concatenate([points(pm[k], pm[k[:-1] + "T"]) for k in pm.files if k.startswith(nm + "__") and k.endswith("__V")])
        for x in g["xforms"]:
            x = np.array(x, float)
            Q = P @ x[:9].reshape(3, 3).T + x[9:]
            Q = Q[(Q > lo).all(1) & (Q < hi).all(1)]
            if len(Q):
                out.setdefault(g["name"], []).append(cells(Q))
    res = {}
    for k in out:
        c = np.unique(np.concatenate(out[k]), axis=0)
        res[k] = c
        print(k, len(c), "cells, y from %.2f to %.2f" % (c[:, 1].min() * CELL, c[:, 1].max() * CELL))
    # no higher than 8 m over the ground inside the walls: a lens is never there
    top = 8.0 + float(np.median(sp[:, 1])) if sp.size else 13.0
    a = np.unique(np.concatenate([c[c[:, 1] * CELL < top] for c in res.values()]), axis=0)
    json.dump({"cell": CELL, "cells": a.reshape(-1).tolist()}, open(os.path.join(ROOT, "game", "tests", "crowns.json"), "w"), separators=(",", ":"))
    print("kept", len(a), "under %.1f m:" % top, os.path.getsize(os.path.join(ROOT, "game", "tests", "crowns.json")) // 1000, "kB")


if __name__ == "__main__":
    main()
