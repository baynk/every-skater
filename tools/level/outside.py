"""The ground behind the boundary walls: the part of the art desk's land that somebody who comes over a wall falls on, solid where it is drawn.

    ART_WORK=/full/path/of/the/art .venv/bin/python -W ignore tools/level/outside.py

Reads the land's own heights and the lines of its grid (tools/art/land.py), writes tools/level/outside.json: vertices (the game's axes, y up) and triangles.
zones/bounds.py makes them solid, tools/art/outside.py draws what the land leaves out (the strip between the walls in the north and the land). Run it again only
when the land or the walls change.

The land's own triangles out to WIDE metres from the site (it is drawn as far as the mountains), none under the river (its bed is there already) and none in the
thickness of the walls. `strip`: what closes it towards the walls in the north, where the land begins at the gatehouse's back."""
import json
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "..", "art"))
WIDE = 70.0
BED = (-75.0, 90.0, 36.35, 97.0)                # x, x, z, z of the river's bed, which is solid
LOW = -4.0                                      # nothing lower than the lowest of the place
IN = 0.02
SIDE = (-52.1 + IN, 67.6 - IN)                  # the side walls' outer faces: what is solid ends there (the land is drawn into their thickness), so that nothing lies under a wall
# where the ground in the north ends against a wall's outer face (zones/bounds.py, foot): from x, to x, z
NORTH = [(SIDE[0], -51.5 + IN, -50.0), (-51.5 + IN, -36.0 + IN, -50.6 + IN), (-36.0 + IN, -IN, -58.0 + IN), (-IN, 47.44, -55.6 + IN), (47.44, SIDE[1], -52.7 + IN)]


def grid(land):
    """The land's own grid (land.ground() without its looks)."""
    V, N, T, C = land.ground()
    return V, T


def strip(xs, zs, z_out):
    """Rectangles between z_out, where the land begins, and the walls: [(x0, x1, z0, z1)], cut where the land's grid has its lines (xs, zs)."""
    out = []
    for x0, x1, z1 in NORTH:
        cuts = sorted({x0, x1} | {float(x) for x in xs if x0 + 1e-6 < x < x1 - 1e-6})
        zz = [z_out] + [float(z) for z in zs if z_out + 1e-6 < z < z1 - 1e-6] + [z1]
        for a, b in zip(cuts[:-1], cuts[1:]):
            for c, d in zip(zz[:-1], zz[1:]):
                out.append((a, b, c, d))
    return out


def main():
    from land import Land
    land = Land()
    V, T = grid(land)
    C = V[T].mean(1)
    lo, hi = land.lo, land.hi
    near = (C[:, 0] > lo[0] - WIDE) & (C[:, 0] < hi[0] + WIDE) & (C[:, 2] > lo[2] - WIDE) & (C[:, 2] < BED[3])
    p = V[T]
    wet = (p[:, :, 0].max(1) < BED[1] + 0.5) & (p[:, :, 0].min(1) > BED[0] - 0.5) & (p[:, :, 2].min(1) > BED[2])
    T1 = T[near & ~wet]
    n = np.cross(V[T1[:, 1]] - V[T1[:, 0]], V[T1[:, 2]] - V[T1[:, 0]])
    T1 = np.where((n[:, 1] > 0)[:, None], T1, T1[:, [0, 2, 1]])
    z_out = float(lo[2] + 0.35)
    V = V.copy()
    for edge, x in zip((lo[0] - 0.3, hi[0] + 0.3), SIDE):
        V[np.abs(V[:, 0] - edge) < 1e-6, 0] = x
    xs, zs = np.unique(V[:, 0]), np.unique(V[:, 2])
    quads = strip(xs, zs, z_out)
    P, S = [], []
    for a, b, c, d in quads:
        k = len(P)
        P += [(a, c), (b, c), (b, d), (a, d)]
        S += [(k, k + 2, k + 1), (k, k + 3, k + 2)]
    P = np.array(P)
    Vs = np.column_stack([P[:, 0], land.h(P[:, 0], P[:, 1]), P[:, 1]])
    edge = np.abs(P[:, 1] - z_out) < 1e-6                                           # on the land's own border: where the land is, also between its lines
    row = np.abs(V[:, 2] - z_out) < 1e-6
    o = np.argsort(V[row, 0])
    Vs[edge, 1] = np.interp(P[edge, 0], V[row, 0][o], V[row, 1][o])
    # one mesh
    A = np.vstack([V, Vs])
    F = np.vstack([T1, np.array(S) + len(V)])
    kind = np.r_[np.zeros(len(T1), int), np.ones(len(S), int)]
    A[:, 1] = np.maximum(A[:, 1], LOW)
    K, inv = np.unique(np.round(A * 1000).astype(np.int64), axis=0, return_inverse=True)
    F = inv.reshape(-1)[F]
    used, F = np.unique(F, return_inverse=True)
    F = F.reshape(-1, 3)
    K = K[used]
    up = np.cross((K[F[:, 1]] - K[F[:, 0]]).astype(float), (K[F[:, 2]] - K[F[:, 0]]).astype(float))[:, 1]
    assert (up > 0).all(), "ground that looks down"
    json.dump({"v": [[round(float(q), 3) for q in r / 1000.0] for r in K], "t": F.tolist(), "strip": int(kind.sum())}, open(os.path.join(HERE, "outside.json"), "w"), separators=(",", ":"))
    print("outside: %d triangles (%d of them the strip), %d points, x %.1f..%.1f z %.1f..%.1f y %.2f..%.2f, %d KB" % (
        len(F), kind.sum(), len(K), *(v / 1000.0 for v in (K[:, 0].min(), K[:, 0].max(), K[:, 2].min(), K[:, 2].max(), K[:, 1].min(), K[:, 1].max())), os.path.getsize(os.path.join(HERE, "outside.json")) // 1024))


if __name__ == "__main__":
    main()
