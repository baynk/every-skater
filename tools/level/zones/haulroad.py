"""Haul road: brick setts up the east side from the channel to the crest, parapet ledges both sides with two gaps.

What faces up the road begins at the road: the parapets' upper ends and the kerb's are ramps (NOSE), not walls. Whoever rolls at one goes up it, and
a grind starts on it; past the lower gap the ramp reaches up the road to meet him who comes off the parapet above."""
import numpy as np

import geo
from layout import *
from zones.spillway import GAP_S, ISL_K, ISL_N, ISL_TOP, LAND_FOOT

H = 0.46                             # a few millimetres lower than the bucket's lip where that meets it
GAPS = [(41.6, SILL_Y), (13.0, 17.0)]        # the upper one below the crest's sill: what comes off it has the whole chute to land on and to roll across; over the lower one an ollie goes from edge to edge at 5 m/s
NOSE = geo.prof_bank(H, 24.0, 1.5, 1.5)      # the ramp at an end that faces up the road: metres along it, height over the road
NOSE_IN = 0.16


def ramp(y, up):
    """Top of a ramp on the road that is full height at y: [(y, z)] from its upper end down. up: False when it lies below y and its foot is at y instead."""
    y1 = y if up else y - float(NOSE[-1][0])
    k = [(y1 + float(NOSE[-1][0]) - float(d), float(q)) for d, q in NOSE]
    return [(q[0], haul_z(q[0]) + q[1]) for q in k]


def build(w):
    z = w.zone("haulroad", "Haul road")
    with z.named("Haul road"):
        z.sweep(geo.path([(HR_X0, HAUL_N), (HR_X1, HAUL_N)]), HAUL, "brick_sett", z0=ZC, lip=True)
    ys = lambda a, b: [a] + [y for y in np.arange(np.ceil(min(a, b) / 4) * 4, max(a, b), 4.0)[::-1] if min(a, b) + 0.5 < y < max(a, b) - 0.5] + [b]
    runs = [("Haul Parapet Middle", GAPS[0][0], GAPS[1][1]), ("Haul Parapet Bottom", GAPS[1][0], GAP_S + 0.1)]
    for nm, a, b in runs:
        with z.spot(nm, "ledge"):
            nose = ramp(a, a == GAPS[1][0])
            top = nose[-1:] + [(y, haul_z(y) + H) for y in ys(nose[-1][0], b)[1:]]
            wall(z, SP_X1, HR_X0, top)
            west = nose_block(z, SP_X1, HR_X0, nose)
            if a == GAPS[1][0]:                              # the bucket's lip meets this side of it: one line all the same
                z.edge([q for q in west if q[2] > haul_z(q[1]) + 0.09] + [(SP_X1, y, q) for y, q in top[1:]], "ledge", "granite", (-1, 0, 0))
    with z.spot("Landing Parapet", "ledge"):
        y = GAP_S + 0.1
        top = [(y, haul_z(y) + H), (ISL_N, ISL_TOP + 0.4), (ISL_K - 0.1, ISL_TOP + 0.4), (LAND_FOOT + 0.3, ZC + 0.5), (HAUL_S - 0.5, ZC + 0.5)]
        wall(z, SP_X1, HR_X0, top)
    for nm, (a, b) in zip(("Upper Haul Gap", "Lower Haul Gap"), ((ramp(GAPS[0][0], False)[-1][0], GAPS[0][1]), GAPS[1])):          # (as far as under the ramp)
        with z.spot(nm, "gap"):
            # between two parapet ends there is no room for a grind: the edge over the spillway is round
            r, D = 0.14, haul_z(b) + 0.4
            t = np.radians(np.linspace(0, 90, 10))
            prof = [(0.0, 0.0), (0.0, -D), (1.0, -D)] + [(1.0 - r + r * np.cos(q), -r + r * np.sin(q)) for q in t]
            yy = [a] + [y for y in HAUL_S + HAUL[:, 0] if a + 0.05 < y < b - 0.05] + [b]
            z.extr([(HR_X0, y, haul_z(y)) for y in yy], prof, "granite", noedge=True)
            if nm == "Upper Haul Gap":
                with z.after_all():
                    batter(z, ramp(GAPS[0][0], False), r)
    with z.named("Haul head pier"):
        # between the head of the road and the crest: a pitched cap, nothing to grind
        z.saddleback(((SP_X1 + HR_X0) / 2, PIER_S), ((SP_X1 + HR_X0) / 2, CHUTE_N), HR_X0 - SP_X1, ZP - 0.9, ZP + 0.95, "granite")
    with z.spot("Haul Kerb", "ledge"):
        nose = [(y, haul_z(y) + (q - haul_z(y)) * 0.42 / H) for y, q in ramp(HAUL_N - 4.0, False)]
        top = nose + [(y, haul_z(y) + 0.42) for y in ys(nose[-1][0], -6.0)[1:]]
        wall(z, HR_X1 - 0.45, HR_X1, top)


def batter(z, nose, r):
    """Between the side of the parapet's ramp, which draws in over the gap's round edge, and that edge: a slope of mortar from the ramp's edge down to where the round begins.
    A sliver of the round edge, nothing to five centimetres wide, lay in the corner at the foot of the ramp's side, and whoever was put on it was inside the ramp a tick later
    (the prover's fall of Nov 29 at (60.03, 4.49, -40.47)). Solid here; drawn by tools/art/outside.py."""
    y1, y0 = nose[0][0], nose[-1][0]
    ys = np.linspace(y1, y0, 22)
    top = np.interp(-ys, [-y for y, _ in nose], [q for _, q in nose])
    up = [(SP_X1 + NOSE_IN * (y - y0) / (y1 - y0) + 0.002, y, max(q - 0.012, haul_z(y) - 0.012)) for y, q in zip(ys, top)]
    low = [(SP_X1 + 0.001, y, haul_z(y) - r) for y in ys]               # (a millimetre in: on no border of the wall below, which stays as it is)
    z.loft(np.array([low, up]), "granite", (-1, 0, 0), name="Upper Haul mortar", vis=False, ride=False, noedge=True)


def nose_block(z, x0, x1, nose):
    """The ramp at a parapet's upper end. On the side of the drop it draws in towards the road, by NOSE_IN at its foot: a grind up that edge leaves it
    a little to the road's side and comes down on the kerb's top, and not on its round edge. Returns the line of that edge."""
    y1, y0 = nose[0][0], nose[-1][0]
    west = [(x0 + NOSE_IN * (y - y0) / (y1 - y0), y, q) for y, q in nose]
    east = [(x1, y, q) for y, q in nose]
    z.loft(np.array([[a, b] for a, b in zip(west, east)]), "granite", noedge=False)
    for line, out in ((west, (-1, 0, 0)), (east, (1, 0, 0))):
        z.loft(np.array([[(x, y, haul_z(y) - 0.2) for x, y, _ in line], line]), "granite", out, ride=False, noedge=False)
    return west


def wall(z, x0, x1, top):
    prof = [(-p[0], p[1]) for p in top] + [(-top[-1][0], -0.5), (-top[0][0], -0.5)]
    z.extrude_profile(prof, ((x0 + x1) / 2, 0.0, 0.0), (0, -1), x1 - x0, "granite")
