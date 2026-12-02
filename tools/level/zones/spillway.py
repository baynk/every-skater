"""Spillway: crest and its sill, ogee chute, training wall, flip bucket, pit, landing, the fan from the walk, the lane to the channel."""
import math

import numpy as np

import geo
from layout import *

PIT_Z = ZC                                      # the gap is level with the lane, so that a short jump can be rolled out of
ISL_TOP = LIP_Z                                 # the landing is as high as the lip: 10 m/s at the foot of the bucket comes down just past
ISL_N, ISL_K = -1.2, -2.0                       # the knuckle (y -2); 9 m/s makes it onto the top, 8 does not
ISL_NB = geo.prof_bank(ISL_TOP - PIT_Z, 45.0, 1.2, 0.8)
LANDING = geo.prof_bank(ISL_TOP - ZC, 26.0, 2.5, 1.0)
LAND_FOOT = ISL_K - float(LANDING[-1][0])
GAP_N, GAP_S = LIP_Y, ISL_N + float(ISL_NB[-1][0])      # the bucket's lip, the foot of the landing
FAN = geo.prof_bank(ZF - ZC, 38.0, 1.2, 1.0)
APRON_S = TER_S                                 # this zone's flat meets the channel floor here
SILL_Z = haul_z(SILL_Y)
SILL_X = (54.3, 59.3)
# the training wall's top (y, z): from the crest, beside the apron and down the chute, over the floor, and there its end turns east, off the lane
TRAIN = [(CHUTE_N, ZP), (45.65, 5.43), (43.3, 5.23), (40.6, 3.68), (37.0, 2.51), (34.0, 1.53), (33.2, 1.27), (32.4, 1.05), (31.6, 0.91), (30.6, 0.85), (28.0, 0.85)]
TRAIN_BEND = (26.2502, 20.0, 10.0)              # y of the corner, its radius, degrees
TRAIN_END = (6.600, 1.350)                      # metres from the bend to the nose, and of the nose
GATE_Y = 52.2                                   # face of the sluice gates along the crest


def isl_z(y):
    """Surface of the landing along y."""
    if y >= ISL_N:
        return PIT_Z + float(np.interp(ISL_NB[-1][0] - (y - ISL_N), ISL_NB[:, 0], ISL_NB[:, 1]))
    if y >= ISL_K:
        return ISL_TOP
    return ZC + float(np.interp(y - LAND_FOOT, LANDING[:, 0], LANDING[:, 1]))


def build(w):
    z = w.zone("spillway", "Spillway")
    with z.spot("Spillway Chute", "bank"):
        xm, y = (TRAIN_X0 + TRAIN_X1) / 2, SILL_Y + 0.1        # on the haul road's side it begins under the apron; what parts the two is the training wall
        z.sweep(geo.path([(SP_X0, CHUTE_N), (xm, CHUTE_N)]), CHUTE, "conc_smooth", z0=ZC, lip=True)
        z.sweep(geo.path([(xm, y), (SP_X1, y)]), upto(CHUTE, y - CHUTE_S), "conc_smooth", z0=ZC, lip=True)
    with z.spot("Flip Bucket", "kicker"):
        z.sweep(geo.path([(SP_X1, LIP_Y), (TRAIN_X1, LIP_Y)]), BUCKET, "conc_smooth", z0=ZC, lip=True, noedge=False)
        z.wall_strip([(TRAIN_X1, LIP_Y), (SP_X1, LIP_Y)], PIT_Z - 0.1, LIP_Z, "conc_board", out=(0, -1))
        # steel angle along the lip: it ends level with the haul road's parapet, and a grind goes on over that
        x1 = SP_X1
        k = math.tan(math.radians(BUCKET_DEG))
        z.edge([(TRAIN_X1, LIP_Y, LIP_Z), (x1, LIP_Y, LIP_Z)], "ledge", "steel", (0, -1, 0))
        z.extr([(TRAIN_X1, LIP_Y, LIP_Z), (x1, LIP_Y, LIP_Z)], [(-0.005, -0.06), (0.07, -0.06 - 0.07 * k), (0.07, 0.006 - 0.07 * k), (-0.005, 0.006)], "steel_nosing", col=False)
    flats(z)
    landing(z)
    training_wall(z)
    fan(z)
    sides(z)
    crest(z)
    crest_sill(z)


def upto(prof, d):
    """The part of a profile from its foot to d along it."""
    P = np.asarray(prof, float)
    return np.vstack([P[P[:, 0] < d - 1e-6], [[d, np.interp(d, P[:, 0], P[:, 1])]]])


def crest_sill(z):
    """The haul road's apron, carried on over the head of the chute as far as the training wall: whoever rolls on from the crest drops off its sill."""
    ys = [CHUTE_N] + [float(y) for y in (HAUL_S + HAUL[:, 0])[::-1] if SILL_Y + 0.02 < y < CHUTE_N - 0.02]
    with z.spot("Crest Sill", "ledge"):
        for x0, x1, top in ((TRAIN_X1 - 0.1, SP_X1, CHUTE_N), (SP_X1, HR_X0, PIER_S)):
            yy = [top] + [y for y in ys if y < top - 0.02] + [SILL_Y]
            z.loft(np.array([[(x, y, haul_z(y)) for x in (x0, x1)] for y in yy]), "granite")
        z.wall_strip([(TRAIN_X1 - 0.1, SILL_Y), (SP_X1 + 0.2, SILL_Y)], chute_z(SILL_Y) - 0.1, SILL_Z, "granite", out=(0, -1), noedge=True)
        # room to get on to it and off it at both ends: the training wall's head is on the one side, the road's round kerb on the other
        z.edge([(SILL_X[0], SILL_Y, SILL_Z), (SILL_X[1], SILL_Y, SILL_Z)], "ledge", "granite", (0, -1, 0))


def flats(z):
    s = z.sheet(ZC)
    s.area(geo.rect(SP_X0, BUCKET_S, SP_X1, CHUTE_S), "conc_smooth")
    s.area(geo.rect(SP_X0, APRON_S, TRAIN_X1 - 0.1, BUCKET_S), "conc_worn")
    s.area(geo.rect(TRAIN_X0, APRON_S, SP_X1, LAND_FOOT), "conc_worn")
    p = fan_path()
    s.hole(list(p.offset(-FAN[-1][0])) + [(SP_X0 - 1, 9.9), (SP_X0 - 1, -6.0)])
    s.area(geo.rect(TRAIN_X0, GAP_S, SP_X1, GAP_N), "conc_worn")                 # the gap: level with the lane
    s.build()


def landing(z):
    with z.spot("Flip Landing", "bank"):
        z.sweep(geo.path([(SP_X1, ISL_N), (TRAIN_X0 + 0.1, ISL_N)]), ISL_NB, "conc_smooth", z0=PIT_Z, lip=True)
        s = z.sheet(ISL_TOP)
        s.area(geo.rect(TRAIN_X0 + 0.1, ISL_K, SP_X1, ISL_N), "conc_smooth")
        s.build()
        z.sweep(geo.path([(TRAIN_X0 + 0.1, ISL_K), (SP_X1, ISL_K)]), LANDING, "conc_smooth", z0=ZC, lip=True)


def train_path():
    """(x, y, z[, radius]) of the middle of the training wall's top."""
    xm = (TRAIN_X0 + TRAIN_X1) / 2
    y, r, a = TRAIN_BEND
    q = r * math.tan(math.radians(a / 2))
    d = (math.sin(math.radians(a)), -math.cos(math.radians(a)))
    at = lambda s, z: (xm + d[0] * (q + s), y + d[1] * (q + s), z)
    return [(xm, yy, zz) for yy, zz in TRAIN] + [(xm, y, TRAIN[-1][1], r), at(TRAIN_END[0], TRAIN[-1][1]), at(sum(TRAIN_END), ZC)]


def training_wall(z):
    """Two lengths of wall: one from the crest down the chute, one along the lane that climbs over the landing's west edge."""
    h = 0.45
    xm = (TRAIN_X0 + TRAIN_X1) / 2
    with z.spot("Training Wall", "ledge"):
        q = (TRAIN_X1 - TRAIN_X0) / 2
        z.extr(train_path(), [(-q, -1.5), (q, -1.5), (q, 0.0), (-q, 0.0)], "granite", step=2.0)
    # beside the bucket and beside the landing; open in between, so that a jump that falls short can roll out into the lane
    for nm, top in (("Lane Ledge", [(13.35, ZC), (12.0, ZC + h), (GAP_N, ZC + h)]),
                    ("Landing Ledge", [(GAP_S, ZC + h), (ISL_N + 0.1, ISL_TOP + 0.36), (ISL_K - 0.2, ISL_TOP + 0.36), (LAND_FOOT + 0.5, ZC + 0.42), (LAND_FOOT - 2.2, ZC + 0.42)])):
        with z.spot(nm, "ledge"):
            prof = [(-p[0], p[1]) for p in top] + [(-top[-1][0], ZC - DEEP), (-top[0][0], ZC - DEEP)]
            z.extrude_profile(prof, (xm, 0.0, 0.0), (0, -1), TRAIN_X1 - TRAIN_X0, "granite")
    with z.named("Bucket side"):
        # the bucket's west side below its lip
        z.panel((TRAIN_X1, 0, 0), (0, -1, 0), (0, 0, 1), [(-LIP_Y, PIT_Z - 0.1)] + [(d - BUCKET_S, ZC + q) for d, q in BUCKET][::-1] + [(-BUCKET_S, PIT_Z - 0.1)], "conc_board")


def fan_path():
    y0, y1 = WALK_GAP
    P, M = [], []
    for a in np.linspace(0, 90, 38):
        P.append((SP_X0, y0))
        M.append((-math.sin(math.radians(a)), math.cos(math.radians(a))))
    for a in np.linspace(0, 90, 38):
        P.append((SP_X0, y1))
        M.append((-math.cos(math.radians(a)), -math.sin(math.radians(a))))
    return geo.Path(P, M)


def fan(z):
    with z.spot("The Fan", "bank"):
        z.sweep(fan_path(), FAN, "brick_bank", z0=ZC, lip=True)


def sides(z):
    with z.named("Spillway west wall"):
        z.wall_strip([(SP_X0, WALK_GAP[0]), (SP_X0, WALK_GAP[1])], ZC - DEEP, ZF, "granite_ashlar", out=(1, 0), noedge=True)


def crest(z):
    s = z.sheet(ZP)
    s.area(geo.rect(SP_X0, CHUTE_N, SP_X1, GATE_Y + 0.25), "conc_worn")
    s.area(geo.rect(SP_X1, HAUL_N, X_E, GATE_Y + 0.25), "conc_worn")
    s.area(geo.rect(SP_X0, CHUTE_N, SP_X1, CHUTE_N + 0.6), "granite")
    s.build()
    with z.spot("Hoist Plinth", "pad"):          # of the gates' hoist, at the top of the haul road
        z.pad(geo.rect(60.8, 48.2, 64.0, 49.8), ZP, 0.18, "granite", "conc_worn", w=0.20)
        z.approach((60.8, 48.2), (64.0, 48.2), ZP, 0.18, "granite")                        # whoever comes up the road rolls on to it
    with z.spot("Sluice Gates", "wall"):
        # closed, and flush with the piers but for a finger's breadth: a wall to ride, twenty metres long
        z.wall((SP_X0 - 0.4, GATE_Y), (X_E, GATE_Y), ZP - DEEP, 9.4, 0.5, "steel_brown", noedge=True)
        for x in (47.0, 51.2, 55.4, 59.6, 63.4):
            z.box(x - 0.45, GATE_Y - 0.015, x + 0.45, 53.5, ZP - DEEP, 9.8, "granite_ashlar", noedge=True, bevel=0.01, corner_r=0.01)
