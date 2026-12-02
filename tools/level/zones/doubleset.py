"""Two flights of eight with hubbas, handrails and a brick bank each side, plaza to forecourt."""
import math

import numpy as np

import geo
from layout import *

SLOPE = RISE / TREAD


def flight_z(y):
    """Height of what a post stands on."""
    for top, z0 in ((SET_TOP, ZP), (LAND_Y1, ZLAND)):
        foot = top - (STEPS - 1) * TREAD
        if y >= top:
            return z0
        if y > foot - 1e-9:
            return z0 - RISE * math.ceil((top - y) / TREAD - 1e-9)
    return ZF if y < SET_FOOT else ZLAND


def build(w):
    z = w.zone("doubleset", "Double set")
    for nm, xa, xb in (("West Brick Bank", FW_X1, SET_X0), ("East Brick Bank", SET_X1, HX0)):
        with z.spot(nm, "bank"):
            z.sweep(geo.path([(xa, SET_TOP), (xb, SET_TOP)]), SET_BANK, "brick_bank", z0=ZF, lip=True)
    xm = (SET_X0 + SET_X1) / 2
    for nm, y, zt in (("Upper Eight", SET_TOP, ZP), ("Lower Eight", LAND_Y1, ZLAND)):
        with z.spot(nm, "stairs"):
            z.stairs((xm, y, zt), (0, -1), 9.0, STEPS, RISE, TREAD, "granite", nose_mat="steel_nosing")
    s = z.sheet(ZLAND, name="Double set landing")
    s.area(geo.rect(SET_X0 + 0.5, LAND_Y1 + 0.35, SET_X1 - 0.5, LAND_Y0), "granite")
    s.build()
    top = [(25.0, 5.42), (24.0, 5.42), (21.28, 4.22), (13.62, 4.22), (10.9, 3.02), (10.3, 3.02)]
    for nm, x in (("West Hubba", SET_X0 + 0.25), ("East Hubba", SET_X1 - 0.25)):
        with z.spot(nm, "hubba"):
            hubba(z, x, 0.5, top, ZF - DEEP)
    for nm, y, zt in (("Upper Handrail", SET_TOP, ZP), ("Lower Handrail", LAND_Y1, ZLAND)):
        with z.spot(nm, "rail"):
            a, b = zt + 0.55, zt + 0.55 - 2.87 * SLOPE
            z.rail([(xm, y + 0.5, a), (xm, y + 0.07, a), (xm, y - 2.8, b), (xm, y - 3.3, b)], 0.028, "steel_dark", ground=lambda _x, yy: flight_z(yy), spacing=1.5, bend=0.2,
                   ends=([(xm, y + 0.56, zt - 0.05)], [(xm, y - 3.36, zt - 1.2 - 0.05)]))


def hubba(z, x, width, top, zbot, mat="granite"):
    """Solid wall along y whose top follows (y, z) points."""
    prof = [(-p[0], p[1]) for p in top] + [(-top[-1][0], zbot), (-top[0][0], zbot)]
    z.extrude_profile(prof, (x, 0.0, 0.0), (0, -1), width, mat)
