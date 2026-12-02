"""What of the level is made behind the walls (tools/level/zones/bounds.py, plaza.py, haulroad.py: solid only) as the game draws it: the strip of ground between the walls in the north
and the land, the walls' feet there, the Gatehouse's back, the pipe rails between the piers of the side walls, the mortar at the Upper Haul Gap. No coordinate is written down: the triangles are the collision's
(col.bin, by the objects' names), the pipes lie in the slab that is solid for them.
Writes work/art/geo/extra_outside.npz."""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from meshkit import Mesh
from world import LEVEL, WORK

GEO = os.path.join(WORK, "geo")
REAL = os.environ.get("OUTSIDE_LEVEL", os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "level"))
PIPE_R, IN = 0.045, 0.06
PIPES = (0.30, 0.64, 0.98, 1.32, 1.66, 2.0)         # so far over the lowest place of the wall: their middles
UP = np.array([0.0, 1.0, 0.0])


def solid(name, level=REAL):
    """Triangles of an object of the collision."""
    t = np.fromfile(os.path.join(level, "col.bin"), "<f4").reshape(-1, 3, 3).astype(float)
    c = json.load(open(os.path.join(level, "col.json")))
    return np.concatenate([t[a:a + n] for o in c["objects"] if o["name"] == name for a, n in o["ranges"]] or [np.zeros((0, 3, 3))])


def normals(t):
    n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
    return n / np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]


def flat(m, t, slot, col, u=None, v=None):
    """Triangles with their own normals; u, v: how the picture lies on them (as metres), else by the normal."""
    n = normals(t)
    for p, q in zip(t, n):
        if u is None:
            if abs(q[1]) > 0.7:
                uv = p[:, [0, 2]]
            else:
                ax = np.cross(UP, q)
                ax /= np.linalg.norm(ax)
                uv = np.column_stack([p @ ax, -p[:, 1]])
        else:
            uv = np.column_stack([p @ u, p @ v])
        m.add(p, q, uv, [(0, 1, 2)], slot, col)


def pipes(m):
    """The slab of the rails, side by side: which side walls there are, where each slab's faces are, and the lowest and highest of it."""
    t = solid("Boundary rails")
    made = []
    for side in (-1, 1):
        k = t[(np.sign(t[:, :, 0].mean(1)) == side)]
        if not len(k):
            continue
        x0, x1 = k[:, :, 0].min(), k[:, :, 0].max()
        lo = k[:, :, 1].min()
        zs = k[:, :, 2].max()                                  # the end by the levee
        face = k[np.abs(normals(k)[:, 0]) > 0.9].reshape(-1, 3)
        line = np.unique(np.round(face[face[:, 1] < face[:, 1].max() - 1e-3], 3), axis=0)      # the wall's top as it rises
        o = np.argsort(-line[:, 2])
        line = line[o]
        top = face[:, 1].max()
        end = face[:, 2].min()
        x = x1 - IN if side < 0 else x0 + IN               # flush with the inner face
        for h in PIPES:
            y = lo + h
            # as far as it comes out of the wall: the wall's top rises to the coping
            s = np.append(line[:, 2], end)
            q = np.append(line[:, 1], top)
            z1 = float(np.interp(y + 0.10, q[1:], s[1:])) if y + 0.10 > q[1] else float(s[1])
            a, b = np.array([x, y, zs - 0.45]), np.array([x, y, z1])
            m.tube([a, b], PIPE_R, "steel_works", 10, (0, 0, 0, 0.5), caps=False)
            made.append((side, y, float(a[2]), z1))
    return made


POST_R, STEP = 0.05, 3.0
SLOPE = (0.12, 0.48, 0.84)                          # where the pipes of a screen's sloping top lie: share of it from its inner edge
LEAN = 0.06                                         # so far under its top


def screens(m):
    """The screens over the walls at the Outfall's ends: pipes one over the other like the rails' below them, posts from the wall's top, and pipes and struts along the top, which leans back. All of it lies in the
    slab that is solid for it."""
    t = solid("Boundary screen")
    made = []
    for side in (-1, 1):
        k = t[(np.sign(t[:, :, 0].mean(1)) == side)]
        if not len(k):
            continue
        q = k.reshape(-1, 3)
        inner = q[:, 0].max() if side < 0 else q[:, 0].min()
        t0 = float(np.abs(q[:, 0] - inner).max())
        lo, hi = float(q[np.abs(q[:, 0] - inner) < 0.01][:, 1].max()), float(q[:, 1].max())
        z0, z1 = float(q[:, 2].min()) + 0.05, float(q[:, 2].max()) - 0.05
        base = float(q[:, 1].min())
        x = lambda d: inner + side * d                      # d: so deep in the wall, from its inner face outwards
        # the pipes one over the other: the rails' spacing goes on
        y = base + 0.14
        while y < lo - PIPE_R:
            m.tube([np.array([x(IN), y, z0]), np.array([x(IN), y, z1])], PIPE_R, "steel_works", 10, (0, 0, 0, 0.5), caps=False)
            made.append((side, y, z0, z1))
            y += 0.34
        m.tube([np.array([x(IN), lo - PIPE_R - 0.005, z0]), np.array([x(IN), lo - PIPE_R - 0.005, z1])], PIPE_R, "steel_works", 10, (0, 0, 0, 0.5), caps=False)
        n = np.array([hi - lo, t0]) / np.hypot(hi - lo, t0)          # the top's normal: to the inside, up
        at = lambda f: (f * t0 + LEAN * n[0], lo + f * (hi - lo) - LEAN * n[1])
        for f in SLOPE:
            d, y = at(f)
            m.tube([np.array([x(d), y, z0]), np.array([x(d), y, z1])], PIPE_R, "steel_works", 10, (0, 0, 0, 0.5), caps=False)
        for zz in np.linspace(z0 + 0.1, z1 - 0.1, int(round((z1 - z0) / STEP)) + 1):
            d0, y0 = at(0.02)
            d1, y1 = at(0.86)
            m.tube([np.array([x(IN), base + 0.02, zz]), np.array([x(IN), lo - 0.02, zz])], POST_R, "steel_works", 10, (0, 0, 0, 0.5), caps=False)
            m.tube([np.array([x(d0), y0, zz]), np.array([x(d1), y1, zz])], PIPE_R, "steel_works", 10, (0, 0, 0, 0.5), caps=False)
    return made


def strip(m, level=REAL):
    """The ground that the land leaves out, as the land is drawn."""
    d = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "level", "outside.json")))
    V, T = np.array(d["v"], float), np.array(d["t"], int)[-d["strip"]:]
    used, inv = np.unique(T, return_inverse=True)
    P, F = V[used], inv.reshape(-1, 3)
    return P, F


def main():
    from land import Land
    L = Land()
    m = Mesh()
    # the Gatehouse's back (its outer side: the other is in a closed room) and the hand's breadth under its eaves; the mortar beside the ramp over the Upper Haul Gap
    back = solid("Gatehouse back")
    n = normals(back)
    back = np.concatenate([back[(n[:, 2] < -0.99) | (n[:, 1] < -0.99)], solid("Gatehouse eaves")])          # (and what looks down of the block behind its front)
    flat(m, back, "granite_rust", (0, 0, 0, 0.5))
    flat(m, solid("Gatehouse floor"), "conc_board", (0, 0, 0, 0.5))                  # (nobody sees it; but what is solid is drawn)
    foot = solid("Boundary foot")
    flat(m, foot, "stone_wall", (0, 0, 0, 0.5))
    mortar = solid("Upper Haul mortar")
    flat(m, mortar, "granite", (0, 0, 0, 0.5))
    coping = solid("Boundary coping")                                                # (what leans back on top of a wall, of the wall's stone)
    if len(coping):
        flat(m, coping, "stone_wall", (0, 0, 0, 0.5))
    made = pipes(m) + screens(m)
    a = m.arrays()
    V, N, UV, T, S, C, slots = a["V"], a["N"], a["UV"], a["T"], a["slot"], a["COL"], list(m.slots)
    P, F = strip(m)
    e = 0.5
    NX = -(L.h(P[:, 0] + e, P[:, 2]) - L.h(P[:, 0] - e, P[:, 2])) / (2 * e)
    NZ = -(L.h(P[:, 0], P[:, 2] + e) - L.h(P[:, 0], P[:, 2] - e)) / (2 * e)
    NN = np.column_stack([NX, np.ones(len(P)), NZ])
    NN /= np.linalg.norm(NN, axis=1)[:, None]
    wood = L.wood(P[:, 0], P[:, 2])
    CC = np.column_stack([np.zeros(len(P)), 1 - wood, wood, np.ones(len(P))])
    slots.append("land")
    np.savez(os.path.join(GEO, "extra_outside.npz"), V=np.vstack([V, P]), N=np.vstack([N, NN]), UV=np.vstack([UV, P[:, [0, 2]]]), T=np.vstack([T, F + len(V)]),
             slot=np.concatenate([S, np.full(len(F), len(slots) - 1)]), COL=np.vstack([C, CC]), slots=np.array(slots))
    print("outside: %d triangles drawn (%d back and eaves, %d feet of walls, %d mortar, %d pipes, %d ground)" % (len(T) + len(F), len(back), len(foot), len(mortar), len(made), len(F)))


if __name__ == "__main__":
    main()
