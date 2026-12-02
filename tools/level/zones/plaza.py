"""Headworks plaza and the gatehouse: red brick paving, four ledges in a row, the Wave, the gauge pool."""
import math

import numpy as np

import geo
import kit
import scenery
from layout import *
from zones.basin import HUB, STAIR_Y


def build(w):
    z = w.zone("plaza", "Headworks plaza")
    ground(z)
    wave(z)
    gatehouse(z)
    with z.spot("Planter One"):
        z.planter(-28.5, 33.8, -22.0, 36.2, ZP, 0.45, "granite")         # three quarters of a metre beside the way from the first start
    scenery.tree(z, -25.206, 35.007, ZP + 0.4, 0, 0.6145, 1.3963)
    with z.spot("The Weighbridge", "pad"):
        # rolled on to without a button, by the ramps that carts took: it lies on the way from the first start
        # (its north edge stays clear of the way to the guide wall: LOCK pressed for that is not for this)
        z.pad(geo.rect(-14.5, 33.4, -9.5, 37.4), ZP, 0.18, "steel_nosing", "conc_worn", w=0.10)
        z.approach((-14.5, 37.4), (-14.5, 33.4), ZP, 0.18, "conc_worn")
        z.approach((-9.5, 33.4), (-9.5, 37.4), ZP, 0.18, "conc_worn")
    with z.spot("Planter Two"):
        z.planter(-2.5, 32.8, 3.5, 34.8, ZP, 0.50, "granite")             # south of the way back from the slip
    guide_wall(z)
    racks(z)
    with z.spot("Gauge Rail", "rail"):
        z.rail([(-25, 43.5, ZP + 0.36), (-17, 43.5, ZP + 0.36)], 0.03, "steel_dark", ground=ZP, spacing=1.6,
               ends=([(-25.06, 43.5, ZP - 0.02)], [(-16.94, 43.5, ZP - 0.02)]))
    valve_cap(z)
    gauge_pool(z)
    # benches stand north to south: from the west one you roll on into the brick bank
    for nm, x0, y0 in (("West Bench", -32.0, 29.0), ("East Bench", 5.2, 27.2)):
        with z.spot(nm):
            z.prism(geo.rect(x0, y0, x0 + 0.45, y0 + 2.4), ZP - DEEP, ZP + 0.42, "granite")
    # turned so that no bough hangs over the planters' edges
    for nm, x0, t in (("West Tree Planter", -27.7, (-26.481, 26.625, ZP + 0.4, 1, 0.6399, 5.7596)), ("East Tree Planter", -12.7, (-11.503, 26.620, ZP + 0.4, 2, 0.5851, 2.0944))):
        with z.spot(nm):
            z.planter(x0, 25.4, x0 + 2.4, 27.8, ZP, 0.45, "granite")
        scenery.tree(z, *t)
    for x, y in ((-34.4, 31.0), (-34.4, 44.6), (-20.4, 40.8), (-4.6, 29.2)):
        scenery.lamp(z, x, y, ZP)
    for x, y, v, s, a in ((-30.949, 41.223, 2, 0.6995, 1.4734), (-8.842, 30.624, 1, 0.6911, 1.7957), (1.0, 30.4, 0, 0.7089, 5.0763)):
        scenery.tree(z, x, y, ZP, v, s, a)
    with z.spot("Corner Parapet"):
        # holds the strip in front of the hall above the east brick bank
        z.prism(geo.rect(-4.4, 22.0, -4.0, 24.4), ZF - 0.1, ZP + 0.45, "granite_ashlar", top_mat="granite", corner_r=0.0)
    with z.named("Corner coping"):
        z.saddleback((-4.2, 20.0), (-4.2, 22.0), 0.4, ZF - 0.1, ZP + 0.45, "granite")


# ---- the guide wall and the rack wall ------------------------------------------------------------

GUIDE = [(-8.0, 38.35, ZP), (-6.95, 38.35, ZP + 0.33), (-6.35, 38.35, ZP + 0.42), (-3.450, 38.35, ZP + 0.42, 12.0), (0.345, 39.019, ZP + 0.42, 12.0),
         (4.685, STAIR_Y[0] - HUB / 2, ZP + 0.42, 12.0), (9.0, STAIR_Y[0] - HUB / 2, ZP + 0.42)]          # the trash rake's trolley was let down along it: it runs on into the stairs' wall
GUIDE_W = 0.5
RAKE = [(-24.6, ZP), (-23.25, ZP + 0.42), (-17.3, ZP + 0.42), (-15.95, ZP)]           # (x, z) of the rake kerb's top
RAKE_Y = (38.2, 38.7)                                   # two metres behind Planter One: its short edge may go to the corner (an edge wants 1.9 m before something upright)
RACK = (-28.6, -21.2, 39.9, 0.45, ZP + 2.7)               # the rack wall: its ends, its south face, how thick, its ridge
LOW = 0.09                                              # an edge lower than this over the ground is none


def guide_path():
    """Plan path of the guide wall and the height of its top at every point of it."""
    c = [(q[0], q[1], q[3] if len(q) > 3 else 0.0) for q in GUIDE]
    p = geo.path(c, step=3.0)
    pts = [p.pts[0]]
    for q in p.pts[1:]:
        if np.linalg.norm(q - pts[-1]) > 0.005:              # (two arcs that end a millimetre from one another)
            pts.append(q)
    z = kit._carry_z(geo.Path(pts, np.zeros((len(pts), 2))), np.array([q[:2] for q in c]), np.array([q[2] for q in GUIDE]), False)
    return geo.poly_path(pts), z


def from_height(line, ground, low=LOW):
    """The part of a line (n, 3) that lies at least `low` over the ground at its first end: where the stone has grown to something a board can be on."""
    line = np.asarray(line, float)
    k = next(i for i in range(len(line)) if line[i][2] > ground + low + 1e-9)
    if k == 0:
        return line
    f = (ground + low - line[k - 1][2]) / (line[k][2] - line[k - 1][2])
    return np.vstack([line[k - 1] + (line[k] - line[k - 1]) * f, line[k:]])


def guide_wall(z):
    p, h = guide_path()
    with z.spot("Guide Wall", "ledge"):
        w = GUIDE_W / 2
        # down to a metre under its top: past x 7.6 the slip falls away beside it. Its ends are in the ground and in the stairs' wall
        z.extr([(q[0], q[1], t) for q, t in zip(p.pts, h)], [(-w, -1.0), (w, -1.0), (w, 0.0), (-w, 0.0)], "granite", caps=False)
        for d, side in ((w, -1), (-w, 1)):
            z.steel_edge(from_height(np.column_stack([p.offset(d), h]), ZP), side)


def racks(z):
    x0, x1, y, t, top = RACK
    with z.spot("Rack Wall", "wall"):
        # back wall of the lean-to in which the spare trash racks stood
        z.wall((x0, y), (x1, y), ZP - DEEP, top - 0.30, t, "brick_wall", top_mat="granite", noedge=True)
        z.saddleback((x0, y + t / 2), (x1, y + t / 2), t, top - 0.30, top, "granite", pitch=40.0)          # flush: nothing is in the way of a wallride
    with z.spot("Rake Kerb", "ledge"):
        y0, y1 = RAKE_Y
        z.extrude_profile(list(RAKE) + [(RAKE[-1][0], ZP - DEEP), (RAKE[0][0], ZP - DEEP)], (0.0, (y0 + y1) / 2, 0.0), (1, 0), y1 - y0, "granite")
        for yy, side in ((y1, -1), (y0, 1)):
            line = from_height([(x, yy, q) for x, q in RAKE], ZP)
            line = from_height(line[::-1], ZP)[::-1]
            z.steel_edge(line, side)


def ground(z):
    s = z.sheet(ZP)
    s.area([(-36, 24), (-4, 24), (-4, 20), (10, 20), (10, 24), (6.5, 24), (6.5, 55), (0, 55), (0, 50), (-36, 50)], "brick_paving")
    for x in (-36.0, -21.2, -6.6, 6.1):                                  # granite bands across
        s.area(geo.rect(x, 24, x + 0.4, 46.2), "granite")
    for y in (24.0, 32.0, 39.6):
        s.area(geo.rect(-36, y, 6.5, y + 0.4), "granite")
    s.hole(geo.rect(-32, 46.2, -4, 50))
    s.hole(geo.rect(SET_X0 + 0.5, SET_TOP, SET_X1 - 0.5, SET_TOP + 0.35))          # top tread of the double set
    s.hole(geo.rect(*VALVE_FOOT))
    s.hole(geo.circle(POOL_C[0], POOL_C[1], 3.0))
    for nm, deg, a0, a1 in POOL_RAMPS:
        p, prof = pool_ramp(deg, a0, a1)
        s.hole(list(p.offset(-prof[-1][0])) + list(p.offset(0.3))[::-1])
    s.build()


# ---- the Wave ------------------------------------------------------------------------------

def wave_h(x):
    env = geo.smooth01((x + 32.0) / 5.0) * geo.smooth01((-4.0 - x) / 5.0)
    return env * (1.4 + 0.5 * np.cos(2 * math.pi * (x + 18.0) / 6.5))


def wave(z):
    a = 0.45
    k = 1 - a / 2
    xs = np.linspace(-32.0, -4.0, 353)
    ts = np.concatenate([np.linspace(0, a, 21)[:-1], np.linspace(a, 0.935, 8), [1.0]])
    f = np.where(ts < a, ts * ts / (2 * a * k), (ts - a / 2) / k)
    P = np.empty((len(ts), len(xs), 3))
    P[:, :, 0] = xs
    P[:, :, 1] = 46.2 + 3.8 * ts[:, None]
    P[:, :, 2] = ZP + f[:, None] * wave_h(xs)[None, :]
    with z.spot("The Wave", "bank"):
        z.loft(P, "brick_bank", seg_mats=["brick_bank"] * (len(ts) - 2) + ["granite_nosing"])


# ---- gatehouse -----------------------------------------------------------------------------

def gatehouse(z):
    sill = 7.3
    bays = [-31.0, -24.5, -18.0, -11.5, -5.0]
    with z.spot("Gatehouse Wall", "wall"):
        z.wall((-36, 50), (0, 50), ZP - 0.1, sill, 0.35, "plinth_white", top_mat="granite", noedge=True)
        z.wall((-36, 50), (0, 50), sill, 15.0, 0.35, "granite_rust", openings=[geo.arch_opening(x + 36.0, 4.2, sill, 9.9) for x in bays], bottom=False, noedge=True,
               bands=())
        for x in bays:                                       # sills slope as steeply as rain wants them to
            z.extrude_profile([(0.0, 0.0), (0.35, 0.0), (0.35, 0.36)], (x, 50.0, sill), (0, 1), 4.2, "granite", noedge=True)
    with z.named("Gatehouse"):
        z.panel((-36, 50.35, sill), (1, 0, 0), (0, 0, 1), [(0, 0), (36, 0), (36, 7.7), (0, 7.7)], "brick_infill")
        z.wall((0, 50.35), (0, 58), ZP - 0.1, 15.0, 0.4, "granite_rust", noedge=True)
        z.wall((-36, 58), (-36, 50.35), ZP - 0.1, 15.0, 0.4, "granite_rust", noedge=True)
        z.box(-36.25, 49.78, 0.25, 50.2, 13.9, 14.3, "granite_ashlar", noedge=True, col=False, bottom=True)
        z.box(-36.35, 49.68, 0.35, 50.2, 14.6, 15.1, "granite_ashlar", noedge=True, col=False, bottom=True)
        with z.after_all():
            # a house that is closed: its roof is solid as it is drawn, and so are a back, a floor and the hand's breadth between walls and roof (drawn by tools/art/outside.py; nobody
            # sees them from the place). It was a front with two sides: whoever came over it fell out of the world behind it (the prover, Nov 29)
            z.wall((-0.4, 58), (-35.6, 58), ZP - 0.1, 15.0, 0.4, "granite_rust", name="Gatehouse back", noedge=True, vis=False)
            # (and solid right behind its front: whoever the prover puts into the room is farther from the plaza than its own border)
            z.box(-35.6, 50.35, -0.4, 51.4, ZP - 0.1, 15.1, "granite_rust", name="Gatehouse back", noedge=True, vis=False, bottom=True, bevel=0.0, corner_r=0.0)
            s = z.sheet(ZP, name="Gatehouse floor")
            s.area(geo.rect(-35.6, 51.4, -0.4, 57.6), "conc_board")
            s.build(vis=False, ride=False, noedge=True)
            # (the roof is solid as far as the walls reach: its eaves stand out half a metre, 15 m up, and end in an edge as thin as a hair)
            e = 15.1 + 3.4 / 4.5 * 0.5
            for a, u, L in (((-36, 50), (1, 0, 0), 36), ((0, 50), (0, 1, 0), 8), ((0, 58), (-1, 0, 0), 36), ((-36, 58), (0, -1, 0), 8)):
                z.panel((a[0], a[1], 15.0), u, (0, 0, 1), [(0, 0), (L, 0), (L, e - 15.0), (0, e - 15.0)], "granite_rust", name="Gatehouse eaves", vis=False)
            v = np.array([(-36, 50, e), (0, 50, e), (0, 58, e), (-36, 58, e), (-32, 54, 18.5), (-4, 54, 18.5), (-36, 50, 15.1), (0, 50, 15.1), (0, 58, 15.1), (-36, 58, 15.1)], float)
            z.add_col(v, [(0, 1, 5), (0, 5, 4), (1, 2, 5), (2, 3, 4), (2, 4, 5), (3, 0, 4), (9, 8, 7), (9, 7, 6)], "rough", noedge=True)
        scenery.hip_roof(z, -36, 50, 0, 58, 15.1, 3.4)


# ---- valve cap -----------------------------------------------------------------------------

VALVE_C = (-7.5, 42.0)
VALVE_TOP = 0.9
VALVE_PROF = geo.prof_bank(0.75, 25.1, 1.2, 0.0)
VALVE_FOOT = (VALVE_C[0] - VALVE_TOP - VALVE_PROF[-1][0], VALVE_C[1] - VALVE_TOP - VALVE_PROF[-1][0],
              VALVE_C[0] + VALVE_TOP + VALVE_PROF[-1][0], VALVE_C[1] + VALVE_TOP + VALVE_PROF[-1][0])


def valve_cap(z):
    x, y = VALVE_C
    t = VALVE_TOP
    with z.spot("Valve Cap", "bank"):
        p = geo.path([(x - t, y - t), (x + t, y - t), (x + t, y + t), (x - t, y + t)], closed=True)
        z.sweep(p, VALVE_PROF, "brick_bank", z0=ZP, lip=True)
        s = z.sheet(ZP + 0.75)
        s.area(geo.rect(x - t, y - t, x + t, y + t), "granite")
        s.build()


# ---- gauge pool ----------------------------------------------------------------------------

POOL_C = (3.0, 44.0)
POOL_R0, POOL_R, POOL_H = 2.75, 3.2, 0.36               # its kerb: inside, outside, how high
# barrow ramps of the men who cleaned it: name, how steep, and from where to where round the kerb (degrees, east 0, north 90)
# (the way to the west one with nothing in it is between the Wave and the cap, and it is five metres over the pool from there; over the cap it is nearly six)
POOL_RAMPS = [("Pool Ramp West", 18.0, 148.0, 217.0), ("Pool Ramp East", 12.7, -32.0, 32.0)]


def pool_ramp(deg, a0, a1):
    """Its lip along the kerb (the kerb's side is the rising side), and its profile."""
    t = np.radians(np.linspace(a0, a1, int(round((a1 - a0) / 2.0)) + 1))
    u = np.column_stack([np.cos(t), np.sin(t)])
    return geo.Path(np.array(POOL_C) + POOL_R * u, -u), geo.prof_bank(POOL_H, deg, 1.2, 0.0)


def gauge_pool(z):
    c = POOL_C
    prof = geo.prof_quarter(0.9, math.degrees(math.acos(1 - 0.71 / 0.9)))
    W = prof[-1][0]
    n = 160
    with z.spot("Gauge Pool", "bowl"):
        z.lathe(c, [(POOL_R0 - W + d, ZP - 0.35 + h) for d, h in prof], "conc_smooth", toward_axis=True, n=n)
        z.lathe(c, [(3.2, ZP - 0.06), (3.2, ZP + 0.345), (3.1956, ZP + 0.3556), (3.185, ZP + 0.36), (2.75, ZP + 0.36)], "granite", toward_axis=False, n=n, ride=False, noedge=True, col=False)
        z.lathe(c, [(3.2, ZP - 0.06), (3.2, ZP + 0.36), (2.75, ZP + 0.36)], "granite", toward_axis=False, n=n, ride=False, noedge=True, vis=False)
        s = z.sheet(ZP - 0.35)
        s.area(geo.circle(c[0], c[1], 2.75 - W, n), "conc_smooth")
        s.build(noedge=True)
        # the kerb's outer edge runs from ramp to ramp
        ends = [r[2:] for r in POOL_RAMPS]
        for a, b in ((ends[1][1], ends[0][0]), (ends[0][1], ends[1][0] + 360.0)):
            t = np.radians(np.linspace(a, b, int(round((b - a) / 2.25)) + 1))
            z.curve_edge(np.column_stack([c[0] + POOL_R * np.cos(t), c[1] + POOL_R * np.sin(t), np.full(len(t), ZP + POOL_H)]), +1, "ledge", "granite")
        ring = geo.circle(c[0], c[1], 2.75, n)[::-1]
        z.curve_edge(np.column_stack([ring, np.full(n, ZP + 0.36)]), +1, "coping", "granite", closed=True)
    for (nm, deg, a0, a1), kind in zip(POOL_RAMPS, ("kicker", "bank")):
        with z.spot(nm, kind):
            p, prof = pool_ramp(deg, a0, a1)
            z.sweep(p, prof, "conc_worn", z0=ZP, lip=True, caps=(0.0, 0.0))
            # the kerb's drawn corner is round: over it as far as its flat top, or one sees under the ramp from the pool
            over = np.full((len(p), 1), ZP + POOL_H)
            z.loft(np.stack([np.hstack([p.offset(0.0149), over]), np.hstack([p.pts, over])]), "conc_worn", ride=False, col=False)
