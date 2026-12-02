"""Where does what the art desk adds stand more than 5 cm off the level's collision, within reach of people who ride?
.venv/bin/python tools/art/proud.py [cell size]: a list by slot and place. test_art.py keeps it empty."""
import os
import sys

import numpy as np
from scipy.spatial import cKDTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import geometry
import rays
from world import WORK

REACH, TOP, OFF = 3.5, 7.2, 0.056
NOBODY = ("Wall", "Gable", "Window",                                 # tops of walls, sills in their openings
          "Works Van", "Works Hut", "Switch Cabinet", "Cable Drum", "Pipe Stack")      # a man's chest high and more, with nothing to ride up beside them
SCENERY = ("Generator",)                                            # exact names
SOFT = ("extra_ivy", "extra_windowpanes")


def distance(p, tri):
    """Exact distance from each point to the nearest of the triangles."""
    out = np.empty(len(p))
    lo, hi = tri.min(1), tri.max(1)
    for i, x in enumerate(p):
        k = np.all((lo < x + 0.7) & (hi > x - 0.7), axis=1)
        if not k.any():
            out[i] = np.inf
            continue
        a, b, c = tri[k, 0], tri[k, 1], tri[k, 2]
        e0, e1, v = b - a, c - a, x - a
        d00, d01, d11, d20, d21 = (e0 * e0).sum(1), (e0 * e1).sum(1), (e1 * e1).sum(1), (v * e0).sum(1), (v * e1).sum(1)
        den = np.maximum(d00 * d11 - d01 * d01, 1e-12)
        s, t = (d11 * d20 - d01 * d21) / den, (d00 * d21 - d01 * d20) / den
        inside = (s >= 0) & (t >= 0) & (s + t <= 1)
        best = np.where(inside, np.linalg.norm(v - e0 * s[:, None] - e1 * t[:, None], axis=1), np.inf)
        for p0, d in ((a, e0), (a, e1), (b, c - b)):
            h = np.clip(((x - p0) * d).sum(1) / np.maximum((d * d).sum(1), 1e-12), 0, 1)
            best = np.minimum(best, np.linalg.norm(x - p0 - d * h[:, None], axis=1))
        out[i] = best.min()
    return out


def find(folder=os.path.join(WORK, "geo")):
    """[(file, slots, points, how far off)] for every mesh of solids."""
    col, tri = geometry.collision()
    scene = np.zeros(len(tri), bool)
    for o in col["objects"]:
        if o["name"] in SCENERY:
            o["name"] += " Wall"
            for a, n in o["ranges"]:
                scene[a:a + n] = True
    ground = geometry.walkable(col, tri, NOBODY)
    walls = []
    for o in col["objects"]:
        if any(k in o["name"] for k in ("Wall", "Gable")) and o["name"] not in SCENERY:
            q = tri[np.concatenate([np.arange(a, a + n) for a, n in o["ranges"]])].reshape(-1, 3)
            e = np.sort(np.ptp(q, axis=0))
            if 0.2 < e[0] < 1.5 and e[1] > 2.5:
                walls.append((q.min(0), q.max(0)))
    walk = cKDTree(ground[ground[:, 1] < TOP])                      # roofs, the tops of the outer walls and the viaduct are out of reach
    R = rays.Rays(tri.reshape(-1, 3), np.arange(len(tri) * 3).reshape(-1, 3))
    dirs = np.array([[a, b, c] for a in (-1, 0, 1) for b in (-1, 0, 1) for c in (-1, 0, 1) if a or b or c], float)
    dirs /= np.linalg.norm(dirs, axis=1, keepdims=True)
    out = []
    for f in sorted(os.listdir(folder)):
        if not (f.startswith("extra_") and f.endswith(".npz")) or f.startswith(SOFT):
            continue
        q = np.load(os.path.join(folder, f), allow_pickle=True)
        T, S = q["T"], q["slot"]
        sv = np.zeros(len(q["V"]), int)
        sv[T.ravel()] = np.repeat(S, 3)
        key = np.column_stack([np.round(q["V"] * 1000), sv])
        _, i = np.unique(key, axis=0, return_index=True)
        p, sl = q["V"][i].astype(float), sv[i]
        d, k = walk.query(p)
        ok = d < REACH
        if f == "extra_trees.npz":                                   # crowns and their leaves are above reach, the trunk is not
            ok &= p[:, 1] < walk.data[k, 1] + 2.0
        p, sl, d = p[ok], sl[ok], d[ok]
        if not len(p):
            continue
        best = np.full(len(p), np.inf)
        for v in dirs:
            t, _ = R.cast(p - v * 0.003, v, 0.6)                     # a touch behind: what lies on the surface counts as touching it
            best = np.minimum(best, np.maximum(t - 0.003, 0))
        t, j = R.cast(p, (0, 1, 0), 6.0)                             # inside a solid or under the floor: not seen, or not reached
        inside = np.isfinite(t) & (R.N[np.maximum(j, 0), 1] > 0.2)
        t2, j2 = R.cast(p + (0, 0.02, 0), (0, -1, 0), 3.0)            # what stands on top of scenery is out of reach, like the scenery's top
        inside |= np.isfinite(t2) & scene[np.maximum(j2, 0)]
        bad = (best > OFF) & ~inside
        k = np.flatnonzero(bad & (best < 0.12))                       # near an edge the rays miss the nearest point
        best[k] = np.minimum(best[k], distance(p[k], tri))
        bad &= best > OFF
        for lo, hi in walls:                                         # in the thickness of a wall: the reveal of an opening
            bad &= ~(np.all(p > lo - 0.002, axis=1) & np.all(p < hi + 0.002, axis=1))
        i = np.flatnonzero(bad)
        if len(i):                                                   # something must be able to see it from where it rides
            seen = np.zeros(len(i), bool)
            dd, kk = walk.query(p[i], k=32, distance_upper_bound=REACH)
            for c in range(kk.shape[1]):
                ok = np.isfinite(dd[:, c]) & ~seen
                if not ok.any():
                    continue
                q_ = walk.data[kk[ok, c]] + (0, 0.25, 0)
                v = q_ - p[i[ok]]
                L = np.linalg.norm(v, axis=1)
                t, _ = R.cast(p[i[ok]] + v / L[:, None] * 0.01, v / L[:, None], L)
                seen[np.flatnonzero(ok)[t > L - 0.02]] = True
            bad[i[~seen]] = False
        out.append((f, [str(q["slots"][s]) for s in sl[bad]], p[bad], best[bad], d[bad], len(p)))
    return out


if __name__ == "__main__":
    cell = float(sys.argv[1]) if len(sys.argv) > 1 else 3.0
    for f, sl, p, off, d, n in find():
        print(f, len(p), "of", n)
        k = {}
        for s, x, o, e in zip(sl, p, off, d):
            k.setdefault((s, *np.floor(x / cell).astype(int)), []).append((*x, o, e))
        for c, v in sorted(k.items(), key=lambda kv: -len(kv[1]))[:70]:
            v = np.array(v)
            o = v[:, 3][np.isfinite(v[:, 3])]
            print("  %-14s %5d  x %6.2f..%6.2f y %5.2f..%5.2f z %6.2f..%6.2f  off %s  from ground %.1f" % (c[0], len(v), v[:, 0].min(), v[:, 0].max(), v[:, 1].min(), v[:, 1].max(), v[:, 2].min(), v[:, 2].max(),
                  "%.2f..%.2f%s" % (o.min(), o.max(), "+" if len(o) < len(v) else "") if len(o) else ">0.6", v[:, 4].min()))
