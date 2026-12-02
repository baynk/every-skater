"""Forecourt: mosaic block, transformer pads, retaining bank on the west, quarter on the hall gable."""
import math

import numpy as np

import geo
from layout import *
from zones.doubleset import hubba

WB_Y0, WB_Y1 = -6.0, 6.0
WB = geo.prof_bank(1.6, 45.0, 1.2, 0.0)
GQ = geo.prof_quarter(2.0, 84.0)
GQ_Y0, GQ_Y1 = 5.7, 12.7
GQ_X = -5.0
FW_OPEN = (6.6, 13.0)            # way through to the fish steps


def build(w):
    z = w.zone("forecourt", "Forecourt")
    ground(z)
    with z.spot("Retaining Bank", "bank"):
        z.sweep(geo.path([(FW_X1, WB_Y0), (FW_X1, WB_Y1)]), WB, "brick_bank", z0=ZF, lip=True, caps=(0.0, 0.0))
    with z.spot("Gable Quarter", "quarter"):
        p = geo.path([(GQ_X, GQ_Y1), (GQ_X, GQ_Y0)])
        g = z.sweep(p, GQ, "conc_smooth", z0=ZF, lip=True, caps=(0.0, 0.0))
        z.coping(g.lip, p.m)
        z.box(GQ_X, GQ_Y0, HX0 + 0.02, GQ_Y1, ZF - DEEP, ZF + GQ[-1][1], "conc_smooth", bevel=0.0, corner_r=0.0, noedge=True)
    with z.spot("The Mosaic", "ledge"):
        z.prism(geo.rect(-20.6, -2.1, -17.4, 1.1), ZF - DEEP, ZF + 0.5, "mosaic", top_mat="mosaic")        # 10 m from the foot of the stairs
    with z.spot("Transformer Pads", "pad"):
        # each narrower than the one before, so that the edges of the lower run out beside the higher and not into it
        for i, h in enumerate((0.28, 0.45, 0.60)):
            y1, half = 4.0 - 3.0 * i, 1.6 - 0.45 * i
            z.pad(geo.rect(-26.6 - half, y1 - 3.0, -26.6 + half, y1), ZF, h, "steel_nosing", "conc_worn", w=0.08)
    with z.spot("Bus Rail", "rail"):
        z.rail([(-30.6, 4.0, ZF + 0.40), (-30.6, -3.6, ZF + 0.40)], 0.03, "steel_brown", ground=ZF, spacing=1.9,
               ends=([(-30.6, 4.06, ZF - 0.02)], [(-30.6, -3.66, ZF - 0.02)]))
    with z.spot("Wing Wall", "hubba"):
        ye = WING_Y - (ZF - ZC) / math.tan(math.radians(30.0))
        hubba(z, WING_X - 0.2, 0.4, [(-6.4, ZF + WING_H), (WING_Y, ZF + WING_H), (ye, ZC + WING_H), (-15.6, ZC + WING_H)], Z_UC - DEEP)        # to the end of the dip beside it


def ground(z):
    p = elbow_path()
    lip = p.pts[p.pts[:, 1] > -15.0 - 1e-6]                 # from the end of the straight by the apron, round to the wing wall
    out = [tuple(q) for q in lip] + [(-8, -4), (-4, -4), (-4, SET_BANK_FOOT), (SET_X1, SET_BANK_FOOT), (SET_X1, SET_FOOT), (SET_X0, SET_FOOT), (SET_X0, SET_BANK_FOOT),
                                     (-36, SET_BANK_FOOT)]
    s = z.sheet(ZF)
    s.area(out, "conc_slab")
    s.area([(-37, FW_OPEN[0] - 0.3), (-36, FW_OPEN[0] - 0.3), (-36, FW_OPEN[1] + 0.1), (-37, FW_OPEN[1] + 0.1)], "granite")
    for r in ((-36, -8 + 0.0, -35.2, SET_BANK_FOOT), (SET_X0 - 0.8, SET_FOOT, SET_X0, SET_BANK_FOOT), (SET_X1, SET_FOOT, SET_X1 + 0.8, SET_BANK_FOOT), (-4.8, -4, -4, SET_BANK_FOOT),
              (-36, SET_BANK_FOOT - 0.8, SET_X0, SET_BANK_FOOT), (SET_X1, SET_BANK_FOOT - 0.8, -4, SET_BANK_FOOT), (SET_X0, SET_FOOT - 0.8, SET_X1, SET_FOOT), (-28, -8, -8, -7.2)):
        s.area(geo.rect(*r), "brick_paving")
    s.hole(geo.rect(FW_X1 - 5, WB_Y0, FW_X1 + WB[-1][0], WB_Y1))
    s.hole(geo.rect(GQ_X - GQ[-1][0], GQ_Y0, HX0, GQ_Y1))
    s.build()
