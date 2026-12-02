"""Edges of the world: stone walls, the river, the viaduct overhead, trees beyond. Nothing here is invisible."""
import json
import math
import os
import random

import numpy as np

import geo
import scenery
from layout import *
from zones.channel import PIERS, VIADUCT_Y


def build(w):
    z = w.zone("bounds", "Boundaries")
    walls(w, z)
    river(w, z)
    viaduct(z)
    woods(z)
    with z.after_all():
        outside(z)


def walls(w, z):
    t = 0.6
    with z.named("Boundary wall"):
        kw = dict(top_mat="granite_ashlar", noedge=True)
        z.wall((-0.2, 55.0), (SP_X0 + 0.1, 55.0), ZP - DEEP, 9.6, t, "stone_wall", **kw)                # north of the basin rim
        z.wall((SP_X0, 55.6), (SP_X0, 53.4), ZP - DEEP, 9.6, t, "stone_wall", **kw)                    # rim, east end of it
        z.wall((X_W, 50.0), (-36.0, 50.0), ZP - DEEP, 9.6, t, "stone_wall", **kw)                        # head of the fish ladder
        west_wall(z, t)
        east_wall(z, t)
    with z.after_all():
        rails(z, X_W, 1, LOW_W, t)
        rails(z, X_E, -1, LOW_E, t)
        foot(z)
        for name, a, b, n, base, lo, hi, kind, depth in ON_WALLS:
            if name in CLOSED:
                on_wall(z, a, b, n, base, lo, hi, kind, depth, t)


def west_wall(z, t):
    # front face looks east, so the wall runs from south to north with its thickness to the west
    L = 50.0 - LEVEE_S
    top = [(0.0, 7.4), (28.0, 7.4), (62.0, 9.6), (L, 9.6)]
    z.wall((X_W, LEVEE_S), (X_W, 50.0), -0.4, 9.6, t, "stone_wall", top_fn=top, top_mat="granite_ashlar", noedge=True)


def east_wall(z, t):
    L = 53.4 - LEVEE_S
    z.wall((X_E, 53.4), (X_E, LEVEE_S), -0.6, 9.6, t, "stone_wall", top_fn=[(0.0, 9.6), (36.0, 9.6), (60.0, 7.4), (L, 7.4)], top_mat="granite_ashlar", noedge=True)


LOW_W = [(0.0, 7.4), (28.0, 7.4), (62.0, 9.6)]          # where the side walls are drawn lower than their coping: metres from the levee, height
LOW_E = [(0.0, 7.4), (30.4, 7.4), (54.4, 9.6)]
WALL_TOP = 9.6


def rails(z, x, inward, low, t):
    """Pipe rails between the piers where the side walls are lower than their coping: as high as the coping all along. Solid as the wall is (nobody gets between two pipes, and a thin
    slab would be one more thing to go through at 14 m/s); the pipes lie flush with its inner face, drawn by tools/art/outside.py (piers and coping have been up there from the
    beginning). At 7.4 m somebody with a run up the levee's bank came over the wall (the prover, Nov 29)."""
    L = low[-1][0]
    face = [(s, q) for s, q in low] + [(0.0, WALL_TOP)]
    y0, y1 = LEVEE_S, LEVEE_S + L
    with z.named("Boundary rails"):
        for at, sg in ((x, inward), (x - inward * t, -inward)):                 # sg: which way it looks (east +1)
            if sg > 0:
                z.panel((at, y0, 0.0), (0, 1, 0), (0, 0, 1), face, "iron", vis=False)
            else:
                z.panel((at, y1, 0.0), (0, -1, 0), (0, 0, 1), [(L - s, q) for s, q in face], "iron", vis=False)
        a = min(x, x - inward * t)
        z.panel((a, y0, WALL_TOP), (1, 0, 0), (0, 1, 0), [(0, 0), (t, 0), (t, L), (0, L)], "iron", vis=False)
        z.panel((a, y0, 0.0), (1, 0, 0), (0, 0, 1), [(0, low[0][1]), (t, low[0][1]), (t, WALL_TOP), (0, WALL_TOP)], "iron", vis=False)


# What can stand on a boundary wall where somebody could come over it: (name, the wall's inner face from a to b in the plan, which way it looks, the wall's top, how high it is upright at the inner face,
# how high at the outer, of what, and how far back the outer face is)
#   "screen": pipes and posts, drawn by tools/art/outside.py; "coping": the wall's own top goes on, of stone, leaning back from its inner edge
# Its top leans back over the wall and falls to the inside, steeper than 45 degrees: nobody stands on it, and whoever comes down on it slides back.
ON_WALLS = [("outfall west", (X_W, LEVEE_S), (X_W, -22.0), (1, 0), WALL_TOP, 11.8, 12.6, "screen", 0.6),      # a wall ride down there came 10.32 m up and stood on the wall's top (the prover, Nov 30)
            ("outfall north-east", (X_E, -26.0), (X_E, -9.0), (-1, 0), WALL_TOP, 11.8, 12.6, "screen", 0.6),
            # (the prover's searches on the simulation with one wall ride and one pop off a wall, Nov 30: 342 of 14,400 came over the north-west corner at (-52.2, -48.5), 34 of 20,400 over the west end; wheels
            # 10.14 m at the most on that side. 11.8 in the corner and at the end, 11.0 on the rest of the west wall; nothing on the basin's north wall: nobody within 2.1 m of its top)
            ("west wall", (X_W, -22.0), (X_W, 40.0), (1, 0), WALL_TOP, WALL_TOP, 11.0, "coping", 0.6),
            ("north-west corner, west", (X_W, 40.0), (X_W, 51.4), (1, 0), WALL_TOP, WALL_TOP, 11.8, "coping", 1.4),
            ("north-west corner, north", (X_W - 1.4, 50.0), (-44.0, 50.0), (0, -1), WALL_TOP, WALL_TOP, 11.8, "coping", 1.4),
            ("north-west corner, to the Gatehouse", (-44.0, 50.0), (-36.2, 50.0), (0, -1), WALL_TOP, WALL_TOP, 11.0, "coping", 0.6)]
CLOSED = tuple(w[0] for w in ON_WALLS)                        # which of them are built (a list to cut down)


def on_wall(z, a, b, n, base, lo, hi, kind, depth, t):
    """Something on top of a wall that is t thick (its top is base high): an upright part up to lo, and a top that leans back to hi, depth behind the inner face (further than the wall is thick: it hangs over its
    outer side, where nobody is). One piece with what it stands on."""
    a, b, n = np.array(a, float), np.array(b, float), np.array(n, float)
    L = float(np.linalg.norm(b - a))
    mat = "iron" if kind == "screen" else "granite_ashlar"
    name = "Boundary screen" if kind == "screen" else "Boundary coping"

    def face(o, m, h):
        """Upright, looking along m, over the line a to b moved by o."""
        u = np.array([-m[1], m[0]])
        s = a + o if np.dot(b - a, u) > 0 else b + o
        z.panel((s[0], s[1], 0.0), (u[0], u[1], 0), (0, 0, 1), [(0, base), (L, base), (L, h), (0, h)], mat, vis=False)

    back = -n * depth
    k = math.hypot(depth, hi - lo)
    with z.named(name):
        if lo > base + 1e-6:                                                     # (else it leans from the wall's own edge)
            face(np.zeros(2), n, lo)
        face(back, -n, hi)
        u = np.array([-n[1], n[0]])
        s = a if np.dot(b - a, u) > 0 else b
        z.panel((s[0], s[1], lo), (u[0], u[1], 0), (-n[0] * depth / k, -n[1] * depth / k, (hi - lo) / k), [(0, 0), (L, 0), (L, k), (0, k)], mat, vis=False)
        if depth > t + 1e-6:                                                     # (under what hangs over)
            u = np.array([n[1], -n[0]])
            s = a if np.dot(b - a, u) > 0 else b
            z.panel((s[0], s[1], base), (u[0], u[1], 0), (-n[0], -n[1], 0), [(0, t), (L, t), (L, depth), (0, depth)], mat, vis=False)
        for p, m in ((a, (a - b) / L), (b, (b - a) / L)):          # the ends, looking along the wall, outwards
            # in the plane of m: u along the depth, so that u x up = m
            w = np.array([-m[1], m[0]])
            d = np.dot(back, w)                                   # how far the outer face lies along w
            q = [(0, base), (0, lo), (d, hi), (d, base)] if lo > base + 1e-6 else [(0, base), (d, hi), (d, base)]
            z.panel((p[0], p[1], 0.0), (w[0], w[1], 0), (0, 0, 1), q, mat, vis=False)


def foot(z):
    """The walls' feet on their outer side, where the ground is lower than they reach down (they begin a hand's breadth under the plaza's level): nobody comes under them."""
    N, B, I = 4.975, 4.0, 0.02                         # up to the plaza, down into the ground, so far inside the wall's face
    d = ZBED - 0.5
    runs = [((-36.0, 50.6 - I), (X_W, 50.6 - I), B, N), ((X_W + I, 50.6 - I), (X_W + I, 50.0), B, N),                                  # head of the fish ladder: to the north, to the west
            ((-36.0 + I, 58.0 - I), (-36.0 + I, 50.3), B, N), ((-I, 58.0 - I), (-36.0 + I, 58.0 - I), B, N), ((-I, 55.0), (-I, 58.0 - I), B, N),      # gatehouse: west, back, east
            ((SP_X0 + 0.44, 55.6 - I), (-I, 55.6 - I), B, N), ((SP_X0 + 0.44, 52.7 - I), (SP_X0 + 0.44, 55.6 - I), B, N),              # north of the basin, and its east end
            ((X_E + 0.3, 52.7 - I), (SP_X0 + 0.44, 52.7 - I), B, N)]                                                                   # the sluice gates
    with z.named("Boundary foot"):
        for a, b, z0, z1 in runs:
            L = math.dist(a, b)
            u = ((b[0] - a[0]) / L, (b[1] - a[1]) / L, 0.0)
            z.panel((a[0], a[1], z0), u, (0, 0, 1), [(0, 0), (L, 0), (L, z1 - z0), (0, z1 - z0)], "stone_wall", vis=False)
        # the side walls by the river stand on a block as thick as they are: with a sheet on the outer side alone the prover's program was put under the wall and fell (Nov 30)
        # (two millimetres in: no corner of it on a border of the wall, which stays as it is, and nothing of the wall's under side open beside it)
        for x0, x1, top in ((X_W - 0.598, X_W - 0.002, -0.3), (X_E + 0.002, X_E + 0.598, -0.5)):
            z.box(x0, LEVEE_S + 0.002, x1, -28.0, d, top, "stone_wall", noedge=True, vis=False, bottom=True, bevel=0.0, corner_r=0.0)


def outside(z):
    """Behind the walls: the land as it is drawn (outside.py), so that whoever falls over a wall falls on it."""
    d = json.load(open(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "outside.json")))
    v = np.array(d["v"], float)
    with z.named("Ground outside"):
        z.add_col(np.column_stack([v[:, 0], -v[:, 2], v[:, 1]]), np.array(d["t"], int), "grass", noedge=True)


def river(w, z):
    with z.named("River bed"):
        s = z.sheet(ZBED)
        s.area(geo.rect(-75, -95, 90, LEVEE_S), "river_bed")
        s.build(noedge=True)
    v = np.array([(-75, -95, ZR), (90, -95, ZR), (90, LEVEE_S, ZR), (-75, LEVEE_S, ZR)], float)
    t = np.array([(0, 1, 2), (0, 2, 3)])
    z.add_vis(v, t, v[t][:, :, :2], "water", 0.0)
    w.meta["water"].append({"name": "River", "level": ZR, "min": [-75.0, float(-LEVEE_S)], "max": [90.0, 95.0],
                               "area": [[-75.0, float(-LEVEE_S)], [90.0, float(-LEVEE_S)], [90.0, 95.0], [-75.0, 95.0]]})
    with z.named("Far bank"):
        z.box(-75, -97, 90, -95, ZBED - 0.5, 1.5, "stone_wall", noedge=True, corner_r=0.0)
        z.box(-76, -95, -75, LEVEE_S + 1, ZBED - 0.5, 6.0, "stone_wall", noedge=True, corner_r=0.0)
        z.box(90, -95, 91, LEVEE_S + 1, ZBED - 0.5, 6.0, "stone_wall", noedge=True, corner_r=0.0)
        z.box(-75, LEVEE_S - 0.1, X_W - 0.02, LEVEE_S + 0.6, ZBED - 0.5, 6.0, "stone_wall", noedge=True, corner_r=0.0)
        z.box(X_E + 0.02, LEVEE_S - 0.1, 90, LEVEE_S + 0.6, ZBED - 0.5, 6.0, "stone_wall", noedge=True, corner_r=0.0)


def viaduct(z):
    """Railway viaduct: plate girders on steel columns. Overhead, so drawn only."""
    with z.named("Viaduct"):
        ym = VIADUCT_Y
        for y in (ym - 2.2, ym + 1.8):
            z.box(-75, y, 90, y + 0.4, 13.0, 15.0, "steel_brown", col=False, corner_r=0.0, bottom=True)
        z.box(-75, ym - 2.6, 90, ym + 2.6, 15.0, 15.4, "steel_brown", col=False, corner_r=0.0, bottom=True)
        for x in [c[0] for c in PIERS] + [-49.0 - 24.0, 71.0]:
            z.box(x - 0.5, ym - 3.0, x + 0.5, ym + 3.0, 12.4, 13.0, "steel_brown", col=False, corner_r=0.0, bottom=True)
        for y0, y1 in ((ym - 2.4, ym - 1.6), (ym + 1.6, ym + 2.4)):              # flanges and stiffeners of the girders
            z.box(-75, y0, 90, y1, 12.96, 13.02, "steel_brown", col=False, bevel=0.0, corner_r=0.0, bottom=True)
        for x in np.arange(-73.0, 90.0, 3.0):
            for y in (ym - 2.36, ym + 2.2):
                z.box(x - 0.02, y, x + 0.02, y + 0.16, 13.02, 15.0, "steel_brown", col=False, bevel=0.0, corner_r=0.0)


def woods(z):
    rnd = random.Random(7)
    spots = []
    for i in range(26):
        spots.append((-40 + i * 4.3 + rnd.random() * 2, 60.5 + rnd.random() * 6))
    for i in range(16):
        spots.append((X_W - 4 - rnd.random() * 6, -30 + i * 5.2 + rnd.random() * 2))
        spots.append((X_E + 4 + rnd.random() * 6, -30 + i * 5.4 + rnd.random() * 2))
    for x, y in spots:
        if -38 < x < 2 and y < 62:
            continue
        r = 2.2 + rnd.random() * 1.4
        scenery.blob(z, (x, y, 8.5 + rnd.random() * 2.5), (r, r, r * 0.8), "leaves", rnd, 1)
        z.tube([(x, y, 2.0), (x, y, 8.5)], 0.22, "bark", sides=6, col=False, caps=False)
