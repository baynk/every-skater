"""Tailrace channel: the floor, viaduct piers with skirts, weir, baffles and the pipe bridge rail."""
import math

import numpy as np

import geo
from layout import *
from zones import elbow, outfall
from zones.terrace import BAYS_UC, DIP_Y

VIADUCT_Y = -20.5                             # the middle of the channel: a lane of three metres or more on both sides of the piers
PIERS = [(x, VIADUCT_Y) for x in (-25.0, -1.0, 23.0, 47.0)]
PL, PH, PR = 3.0, 1.5, 0.35
SK = geo.prof_quarter(PH / (1 - math.cos(math.radians(84))), 84.0)
WEIR_X, WEIR_N, WEIR_S = 11.0, -17.2, -25.4                 # past its south end there are 2.7 m of floor and the bank


def pier_path(c):
    h = PL / 2
    x, y = c
    return geo.path([(x - h, y - h, PR), (x + h, y - h, PR), (x + h, y + h, PR), (x - h, y + h, PR)], closed=True, step=2.4)


def build(w):
    z = w.zone("channel", "Tailrace channel")
    floor(z)
    for i, c in enumerate(PIERS):
        pier(z, c, "Viaduct Pier %s" % ("One", "Two", "Three", "Four")[i])
    with z.spot("The Weir", "ledge"):
        z.box(WEIR_X - 0.25, WEIR_S, WEIR_X + 0.25, WEIR_N, ZC - DEEP, ZC + 0.45, "granite")
    k = 0
    for x, ys in ((37.0, (-18.0, -21.3, -24.6)), (33.5, (-19.3, -22.65, -26.0))):
        for y in ys:
            k += 1
            with z.spot("Baffle %d" % k, "ledge"):
                z.box(x - 0.65, y - 0.65, x + 0.65, y + 0.65, ZC - DEEP, ZC + 0.5, "conc_board", bevel=0.012)
    with z.spot("Pipe Bridge", "rail"):
        x = -14.0
        z.rail([(x, -17.0, ZC + 0.45), (x, -26.0, ZC + 0.45)], 0.055, "steel_rivet", grind=(0.0, 0.0))
        for y in (-17.0, -26.0):
            z.box(x - 0.2, y - 0.18, x + 0.2, y + 0.18, ZC - DEEP, ZC + 0.34, "conc_board", noedge=True)
        z.box(x - 0.15, -21.65, x + 0.15, -21.35, ZC - DEEP, ZC + 0.34, "conc_board", noedge=True)


def floor(z):
    _, _, foot = outfall.lines()
    s = z.sheet(ZC)
    far = -32.0                                  # well under the bank; its foot is cut out below
    s.area(geo.rect(X_W, far, 60.0, TER_S), "conc_worn")
    s.area(geo.rect(60.0, far, X_E, HAUL_S), "conc_worn")
    s.area(geo.rect(X_W, far, TOW_X1, TOW_S), "conc_worn")
    s.area(geo.rect(POOL_X0, far, POOL_X1, -19.8), "conc_worn")
    s.area(geo.rect(STEP_X0, far, STEP_X1, -12.44), "conc_worn")
    s.area(geo.rect(X_W, -24.0, 60.0, -20.5), "conc_smooth")
    # south and east: the foot of the levee bank and the outfall
    out = [tuple(q) for q in foot] + [(X_W - 5.0, foot[-1][1]), (X_W - 5.0, -50.0), (X_E + 5.0, -50.0), (X_E + 5.0, foot[0][1])]
    s.hole(out)
    # north: the elbow and the forecourt bank
    ef = elbow.foot()
    s.hole([tuple(q) for q in ef] + [(WING_X, 5.0), (FW_X0, 5.0), (FW_X0, ELBOW_END), (FW_X1, ELBOW_END)])
    s.hole(geo.rect(FW_X0, ELBOW_END, FW_X1 + 0.5, 0.0))
    for a, b in BAYS_UC:
        s.hole(geo.rect(a, DIP_Y, b, TER_S + 1.0))
    for x in PORTALS:
        s.hole(geo.rect(x - 3.0, DRAFT_FOOT, x + 3.0, TER_S + 1.0))
    # between the fish ladder's strips nothing is left open
    s.hole(geo.rect(TOW_X0, TOW_S, TOW_X1, 0.0))
    s.hole(geo.rect(POOL_X0, -19.8, POOL_X1, 0.0))                 # the last fish pool has its own floor
    for c in PIERS:
        s.hole(pier_path(c).offset(-SK[-1][0]))
    s.build()


def pier(z, c, nm):
    p = pier_path(c)
    with z.spot(nm, "quarter"):
        z.sweep(p, SK, "conc_smooth", z0=ZC, lip=True)
        s = z.sheet(ZC + PH)
        s.area(p.pts, "plinth_white")
        s.build(noedge=True)
        z.curve_edge(np.column_stack([p.pts, np.full(len(p.pts), ZC + PH)]), +1, "coping", "concrete", closed=True)
        z.box(c[0] - 0.55, c[1] - 0.55, c[0] + 0.55, c[1] + 0.55, ZC + PH - 0.05, ZC + PH + 0.5, "conc_pale", bevel=0.02, corner_r=0.02, noedge=True)
        z.box(c[0] - 0.4, c[1] - 0.4, c[0] + 0.4, c[1] + 0.4, ZC + PH + 0.45, 12.7, "steel_brown", bevel=0.01, noedge=True)
