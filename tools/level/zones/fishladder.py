"""Fish ladder: pools with cross walls worn low at one end, pale concrete steps with the Eel rail, towpath, and the wall along the forecourt."""
import math

import numpy as np

import geo
from layout import *
from zones.doubleset import hubba
from zones.forecourt import FW_OPEN, WB_Y0, WB_Y1

RW = geo.prof_bank(4.2 - ZF, 26.0, 1.5, 1.5)          # end of the retaining wall, down on to the elbow's deck
RW_FOOT = WB_Y0 - 0.2 - float(RW[-1][0])
SETS = 6
SET_Y = [33.0 - 8.8 * i for i in range(SETS)]
ZS = [5.0, 4.2, 3.4, 2.6, 2.6 - (2.6 - ZC) / 3, ZC + (2.6 - ZC) / 3, ZC]
ST = 0.36
NR = 5
SRUN = (NR - 1) * ST
POOL_L, POOLS = 6.6, 8
POOL_Z = [4.55 - (4.55 - ZC) / (POOLS - 1) * k for k in range(POOLS)]
CW = 0.4
# each cross wall is benched on its upstream side: a pool is six metres long, and whoever stands in one rolls out of it
_W = geo.prof_bank(0.28, 18.0, 1.2, 0.0)
WEIR = np.vstack([_W[:-1], _W[-2] + (_W[-1] - _W[-2]) * np.linspace(0.0, 1.0, 7)[1:, None]])      # its straight part in short lengths: it is twisted beside the low end
WEIR_FLAT, WEIR_SIDE = 1.25, 1.7                # its low end, and how far from there it takes to rise
EEL_X = -39.5
PAR_N = 33.5                                    # the plaza's parapet ends there, and the way through to the platform begins
# base of the screens at the ladder's head: whoever comes west over the plaza without doing anything is turned round by it
SCREENS_Q = geo.prof_quarter(1.675, 84.0)
SCREENS_X, SCREENS_Y, SCREENS_BACK = -43.4, (35.6, 40.0), -45.0


def build(w):
    z = w.zone("fishladder", "Fish ladder")
    platform(z)
    screens(z)
    steps(z)
    eel(z)
    pools(z)
    towpath(z)
    forecourt_wall(z)


def platform(z):
    s = z.sheet(ZP)
    s.area([(X_W, TOW_N), (TOW_X1, TOW_N), (STEP_X0, 33.0), (STEP_X0, 33.35), (STEP_X1, 33.35), (FW_X0, 33.0), (FW_X1, PAR_N), (FW_X1, 47.0), (FW_X0, 47.0), (FW_X0, 50.0), (X_W, 50.0)], "conc_pale")
    s.area(geo.rect(FW_X0, PAR_N, FW_X1, 47.0), "granite")
    s.hole([(FW_X0, 33.0), (FW_X1 + 1, 33.0), (FW_X1 + 1, PAR_N), (FW_X0, PAR_N)])
    s.hole(geo.rect(SCREENS_BACK, SCREENS_Y[0], SCREENS_X + SCREENS_Q[-1][0], SCREENS_Y[1]))
    s.build()
    with z.spot("Counting House", "pad"):          # footing of the old fish-counting hut
        z.pad(geo.rect(-46.5, 40.5, -41.5, 43.5), ZP, 0.30, "granite", "conc_worn", w=0.25)


def screens(z):
    y0, y1 = SCREENS_Y
    with z.spot("Screens Quarter", "quarter"):
        p = geo.path([(SCREENS_X, y0), (SCREENS_X, y1)])
        g = z.sweep(p, SCREENS_Q, "conc_smooth", z0=ZP, lip=True, caps=(0.0, 0.0))
        z.coping(g.lip, p.m)
        z.box(SCREENS_BACK, y0, SCREENS_X, y1, ZP - DEEP, ZP + SCREENS_Q[-1][1], "granite", bevel=0.0, corner_r=0.0, noedge=True, top_mat="conc_worn")


def steps(z):
    xm = (STEP_X0 + STEP_X1) / 2
    wd = STEP_X1 - STEP_X0
    for i in range(SETS):
        with z.spot("Fish Steps %s" % ("One", "Two", "Three", "Four", "Five", "Six")[i], "stairs"):
            z.stairs((xm, SET_Y[i], ZS[i]), (0, -1), wd, NR, (ZS[i] - ZS[i + 1]) / NR, ST, "conc_pale", nose_mat="conc_pale")
        if i < SETS - 1:
            s = z.sheet(ZS[i + 1], name="Fish steps landing")
            s.area(geo.rect(STEP_X0, SET_Y[i + 1] + 0.35, STEP_X1, SET_Y[i] - SRUN), "conc_pale")
            s.build()


def step_z(y):
    for i in range(SETS):
        if y >= SET_Y[i]:
            return ZS[i]
        if y > SET_Y[i] - SRUN - 1e-9:
            return ZS[i] - (ZS[i] - ZS[i + 1]) / NR * math.ceil((SET_Y[i] - y) / ST - 1e-9)
    return ZS[-1]


def eel(z):
    k = 0.16 / ST
    pts = [(EEL_X, 35.5, ZP + 0.5)]
    for i in range(SETS):
        d = (ZS[i] - ZS[i + 1])
        pts.append((EEL_X, SET_Y[i] + 0.06, ZS[i] + 0.5))
        pts.append((EEL_X, SET_Y[i] + 0.06 - d / k, ZS[i + 1] + 0.5))
    pts.append((EEL_X, -14.6, ZC + 0.5))
    with z.spot("Eel Rail", "rail"):
        z.rail(pts, 0.03, "steel_dark", ground=lambda x, y: step_z(y), spacing=1.9, bend=0.25,
               ends=([(EEL_X, 35.56, ZP - 0.03)], [(EEL_X, -14.66, ZC - 0.03)]))


def div_top(y):
    return tow_z(y) + 0.40


def weir_place(k):
    """Cross wall k (the one above pool k): where its benching begins, its downstream face, the floor upstream, its height above that."""
    y0 = 33.0 - POOL_L * k - CW if k else 33.0 - float(WEIR[-1][0])
    zu = ZP if k == 0 else POOL_Z[k - 1]
    return y0 + float(WEIR[-1][0]), y0, zu, min(0.28, div_top(y0) - 0.08 - zu)      # below the side walls' edges: a grind along those passes over


def weir_xs(k):
    a, b = POOL_X0 + 0.15, POOL_X1 - 0.15                    # a little way into the side walls
    t = np.concatenate([[0.0], np.linspace(0.05 + WEIR_FLAT, 0.05 + WEIR_FLAT + WEIR_SIDE, 26), [b - a]])
    return a + t if k % 2 == 0 else (b - t)[::-1]


def weir_points(k):
    """Its surface, from the foot of the benching to the edge. It is worn low at the west end and at the east end by turns: no room to
    grind it between two walls five metres apart, and it looks so."""
    y1, _, zu, h = weir_place(k)
    xs = weir_xs(k)
    t = xs - (POOL_X0 + 0.2) if k % 2 == 0 else (POOL_X1 - 0.2) - xs
    env = geo.smooth01((t - WEIR_FLAT) / WEIR_SIDE) * h / WEIR[-1][1]
    return np.stack([np.stack([xs, np.full(len(xs), y1 - d), zu + env * q], 1) for d, q in WEIR])


def pools(z):
    ys = [33.0 - POOL_L * k for k in range(POOLS + 1)]
    for k in range(POOLS):
        s = z.sheet(POOL_Z[k], name="Fish pool")
        s.area(geo.rect(POOL_X0, weir_place(k + 1)[0] if k + 1 < POOLS else ys[k + 1], POOL_X1, ys[k]), "conc_worn")
        s.build(noedge=True)
        with z.spot("Fish Pool Weirs", "bump"):
            P = weir_points(k)
            z.loft(P, "conc_pale")
            low = P[-1].copy()
            low[:, 2] = POOL_Z[k] - 0.1
            z.loft(np.stack([low, P[-1]]), "conc_pale", (0, -1, 0), ride=False)
    yy = [33.0] + [float(y) for y in np.arange(31.0, -19.0, -4.0)] + [-18.0, TOW_S + 0.2]
    for nm, x in (("Pool Wall West", POOL_X0), ("Pool Wall East", POOL_X1)):
        with z.spot(nm, "ledge"):
            hubba(z, x, 0.4, [(y, div_top(y)) for y in yy], -0.1, "conc_pale")


def towpath(z):
    with z.named("Towpath"):
        z.sweep(geo.path([(TOW_X0, TOW_N), (TOW_X1, TOW_N)]), TOW, "conc_smooth", z0=ZC, lip=True)
    with z.spot("Towpath Kerb", "ledge"):
        yy = [TOW_N] + [float(y) for y in np.arange(31.0, -19.0, -4.0)] + [-18.0, TOW_S]
        hubba(z, X_W + 0.25, 0.5, [(y, tow_z(y) + 0.32) for y in yy], -0.1, "granite")


def forecourt_wall(z):
    """The wall between the fish steps and everything east of it, 1 m thick; its top is a ledge all the way."""
    x, wd = (FW_X0 + FW_X1) / 2, FW_X1 - FW_X0
    with z.named("Plaza gate pillar"):                       # three metres against the wall are no ledge: a pillar with a cap
        z.box(FW_X0, 47.0, FW_X1, 50.15, ZP - DEEP, ZP + 2.6, "granite_ashlar", bevel=0.02, corner_r=0.02, noedge=True)
        z.box(FW_X0 - 0.07, 46.93, FW_X1 + 0.07, 50.0, ZP + 2.6, ZP + 2.8, "granite", bottom=True, noedge=True)
    with z.spot("Plaza Parapet", "ledge"):
        hubba(z, x, wd, [(PAR_N, ZP + 0.5), (SET_TOP, ZP + 0.5), (21.0, 3.9), (15.6, 3.9), (14.16, 3.1), (FW_OPEN[1], 3.1)], ZF - 0.4, "granite")
    with z.spot("Retaining Wall Ledge", "ledge"):
        # its south end runs down on to the elbow's deck: the edges of the deck and of the wall are one line
        top = [(FW_OPEN[0], 4.2)] + [(RW_FOOT + d, ZF + h) for d, h in RW[::-1]]
        i = next(k for k, q in enumerate(top) if q[0] < FC_S)
        f = (top[i - 1][0] - FC_S) / (top[i - 1][0] - top[i][0])
        top.insert(i, (FC_S, top[i - 1][1] + (top[i][1] - top[i - 1][1]) * f))
        prof = [(-q[0], q[1]) for q in top] + [(-FC_S, ZF), (-FC_S, -0.1), (-top[0][0], -0.1)]
        z.extrude_profile(prof, (x, 0.0, 0.0), (0, -1), wd, "granite")
    with z.named("Elbow deck side"):
        z.wall_strip([(FW_X0, ELBOW_END), (FW_X0, FC_S)], ZC - DEEP, ZF, "granite_ashlar", out=(-1, 0), noedge=False)
