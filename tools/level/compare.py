"""What changed in edges and obstacles between two exports of the level (folders with edges.json and meta.json).

  .venv/bin/python tools/level/compare.py work/prove/level3 game/level
"""
import json
import sys

import numpy as np


def load(d):
    E = json.load(open(d + "/edges.json"))
    M = json.load(open(d + "/meta.json"))
    for e in E:
        p = np.array(e["pts"], float)
        e["P"] = np.column_stack([p[:, 0], -p[:, 2], p[:, 1]])
        e["L"] = float(np.linalg.norm(np.diff(e["P"], axis=0), axis=1).sum())
    return E, M


def near(P, Q, tol):
    """Share of points of the polyline P (every 10 cm) within tol of the polyline Q."""
    pts = []
    for a, b in zip(P[:-1], P[1:]):
        k = max(1, int(np.ceil(np.linalg.norm(b - a) / 0.1)))
        pts += [a + (b - a) * i / k for i in range(k)]
    pts.append(P[-1])
    pts = np.array(pts)
    best = np.full(len(pts), 9.0)
    for a, b in zip(Q[:-1], Q[1:]):
        d = b - a
        L2 = float(d @ d)
        if L2 < 1e-12:
            continue
        f = np.clip(((pts - a) @ d) / L2, 0, 1)
        best = np.minimum(best, np.linalg.norm(pts - a - f[:, None] * d, axis=1))
    return pts, best


def by_name(E):
    out = {}
    for e in E:
        q = out.setdefault((e["zone"], e["name"]), [0, 0.0])
        q[0] += 1
        q[1] += e["L"]
    return out


def main(a, b):
    (E0, M0), (E1, M1) = load(a), load(b)
    print("%s -> %s" % (a, b))
    print("edges %d -> %d, %.0f -> %.0f m" % (len(E0), len(E1), sum(e["L"] for e in E0), sum(e["L"] for e in E1)))
    g0 = {(g["zone"], g["name"]): (int(k), g["kind"]) for k, g in M0["groups"].items()}
    g1 = {(g["zone"], g["name"]): (int(k), g["kind"]) for k, g in M1["groups"].items()}
    print("obstacles %d -> %d; same number %d, other number %d" % (len(g0), len(g1), sum(g0[k][0] == g1[k][0] for k in g0 if k in g1), sum(g0[k][0] != g1[k][0] for k in g0 if k in g1)))
    print("  gone:  " + ", ".join("%s/%s" % k for k in sorted(g0) if k not in g1))
    print("  new:   " + ", ".join("%s/%s" % k for k in sorted(g1) if k not in g0))
    print("  kind:  " + ", ".join("%s/%s %s -> %s" % (k + (g0[k][1], g1[k][1])) for k in sorted(g0) if k in g1 and g0[k][1] != g1[k][1]))
    n0, n1 = by_name(E0), by_name(E1)
    rows = []
    for k in sorted(set(n0) | set(n1)):
        p, q = n0.get(k, [0, 0.0]), n1.get(k, [0, 0.0])
        if p[0] != q[0] or abs(p[1] - q[1]) > 0.02:
            rows.append((k, p, q))
    print("edges that differ, by obstacle:")
    for k, p, q in sorted(rows, key=lambda r: r[2][1] - r[1][1]):
        print("  %-11s %-26s %3d edges %7.1f m -> %3d edges %7.1f m" % (k + tuple(p) + tuple(q)))
    # lines of the old that are nowhere in the new, and the other way round
    for nm, A, B in (("old lines that are gone (no new edge within 5 cm)", E0, E1), ("new lines (no old edge within 5 cm)", E1, E0)):
        tot, who = 0.0, {}
        for e in A:
            best = None
            lo, hi = e["P"].min(0) - 0.1, e["P"].max(0) + 0.1
            for f in B:
                if (f["P"].min(0) > hi).any() or (f["P"].max(0) < lo).any():
                    continue
                d = near(e["P"], f["P"], 0.05)[1]
                best = d if best is None else np.minimum(best, d)
            share = 1.0 if best is None else float((best > 0.05).mean())
            L = e["L"] * share
            if L > 0.02:
                tot += L
                who[e["name"]] = who.get(e["name"], 0.0) + L
        print("%s: %.0f m  %s" % (nm, tot, "; ".join("%s %.1f" % (k, v) for k, v in sorted(who.items(), key=lambda q: -q[1]))))


if __name__ == "__main__":
    main(*sys.argv[1:3])
