"""Turbine hall: two pits, Number Three, marble ledges, crane rail, bus gallery, control balcony with roll-in and stairs."""
import math

import numpy as np

import geo
import scenery
from layout import *
from layout import P1 as P1_C
from zones.penstocks import opening as pipe_opening

# Pit One: quarter all round, opening to a 44 degree spout on the south; the race from the penstock runs down into it from the
# north, gently enough to be ridden at full speed (off a lip there everything comes down on the flat and stops)
P1_D, P1_R, P1_DEG = 1.55, 1.7, 80.0
SPOUT_DEG = 38.0                                # the spout: a kicker out of the pit towards the middle portal
P1 = geo.Blend(P1_D, geo.quarter_pieces(P1_R, P1_DEG, h=P1_D), geo.quarter_pieces(P1_R, SPOUT_DEG, h=P1_D), top_step=None, dmax=0.1)
P1_FOOT = PIT_R - float(P1.prof((1, 0))[-1, 0])
SPOUT_FULL, SPOUT_FADE = 14.0, 44.0             # degrees either side of south
COPING = 60.0                                   # only on lips steeper than this
RC_HALF, RC_FIL = 1.3, 2.3                      # half the width of the race's floor, radius at the foot of the corners it makes with the pit
RACE = geo.prof_bank(P1_D, 24.0, 2.5, 5.5)      # its floor: metres north of its foot, height
RC_DY = math.sqrt((P1_FOOT + RC_FIL) ** 2 - (RC_HALF + RC_FIL) ** 2)
RC_Y0 = P1_C[1] + RC_DY                         # foot of the race
RC_Y1 = RC_Y0 + float(RACE[-1][0])              # where it leaves the hall floor
# Pit Two: deeper, with the draft trench leaving southwards under the floor
P2_D, P2_R, P2_DEG = 2.2, 2.4, math.degrees(math.acos(1 - 2.2 / 2.4))
P2_W = P2_R * math.sin(math.radians(P2_DEG))
P2_FOOT = PIT_R - P2_W
TR_HALF, TR_FIL = 0.8, 3.0
TR_TOP = 2.32                                   # the trench walls go on a little above the soffit
TR_Y0 = 0.0                                     # trench loft ends here; the wall's reveal carries it on to UC_N
TR_MOUTH_R = 0.15                               # foot radius of its walls there: like a draft tube it opens out, and ends nearly square
TR_FLARE = (0.35, 4.75)                         # between these (north of the mouth) the pit's quarter turns into that
ZPIT2 = ZF - P2_D

ROLL_X1 = 1.0
ROLL = geo.prof_bank(ZP - ZF, 50.0, 2.0, 1.2)
BS_Y = (13.0, 16.5)
BS_N, BS_R, BS_T = 16, 0.15, 0.32
GAL = (20.9, 17.2, 25.6, 19.4)
GAL_BANK = geo.prof_bank(0.7, 28.0, 1.0, 0.6)
N3 = (23.0, 2.6)
GEN = (39.6, 14.8)
MARBLE_Y = 0.4


def build(w):
    z = w.zone("hall", "Turbine hall")
    walls(z)
    floor(z, pit_one(z))
    pit_two(z)
    plinths(z)
    ledges(z)
    gallery(z)
    balcony(z)
    roof(z)


def floor(z, lip1):
    s = z.sheet(ZF)
    s.area(geo.rect(HX0 + WALL, HY0 + WALL, HX1 - WALL, HY1 - WALL), "tile_floor")
    for x in PIPES:
        s.area(geo.rect(x - 1.5, RC_Y1 if x == P1_C[0] else 13.0, x + 1.5, HY1 - WALL), "conc_worn")
        s.area(geo.rect(x - 2.0, HY0 + WALL, x + 2.0, 5.0), "conc_worn")
    s.area(geo.rect(HX0 + WALL, DOOR_Y0, HX1 - WALL, 0.3), "conc_worn")
    s.hole(lip1)
    s.hole(p2_ring())
    s.hole(geo.rect(BALC[0], BALC[1] - ROLL[-1][0], ROLL_X1, BALC[1]))
    s.hole(geo.rect(BALC[0], BALC[1], BALC[2], BALC[3]))
    s.hole(geo.rect(GAL[0] - GAL_BANK[-1][0], GAL[1] + 0.02, GAL[2] + GAL_BANK[-1][0], GAL[3] - 0.02))
    s.build()


# ---- shell --------------------------------------------------------------------------------

def walls(z):
    win = lambda s, sill=5.2, spring=8.8, w=3.2: geo.arch_opening(s, w, sill, spring, n=14)
    out_b = [(3.4, "granite_rust", "tile_green"), (4.3, "brick_wall", "tile_cream")]
    kw = dict(reveal="granite", back_mat="plaster", top_mat="granite_ashlar", noedge=True, bands=out_b)
    ops = [geo.arch_opening(x - HX0, 4.5, ZF, 4.9, n=30) for x in PORTALS]
    ops += [win(x - HX0) for x in BAYS if x not in PORTALS]
    ops += [win(x - HX0, 8.4, 9.2) for x in PORTALS]
    with z.spot("Hall South Wall", "wall"):
        z.wall((HX0, HY0), (HX1, HY0), ZF - DEEP, EAVES, WALL, "brick_wall", openings=ops, **kw)
    n_open = [np.column_stack([HX1 - pipe_opening(x)[:, 0], pipe_opening(x)[:, 1]])[::-1] for x in PIPES]
    n_open += [geo.arch_opening(HX1 + 1.5, 2.4, ZP, 6.7, n=24)]
    n_open += [win(HX1 - x, 7.4, 9.0) for x in BAYS if x != -1.0]
    kw2 = dict(kw)
    kw2["bands"] = [(3.4, "granite_rust", "tile_green"), (4.3, "brick_wall", "tile_cream")]
    with z.spot("Hall North Wall", "wall"):
        z.wall((HX1, HY1), (HX0, HY1), ZF - DEEP, EAVES, WALL, "brick_wall", openings=n_open, **kw2)
    L = HY1 - HY0 - 2 * WALL
    gable = [(0.0, EAVES), (L / 2, 17.3), (L, EAVES)]
    yc = (DOOR_Y0 + DOOR_Y1) / 2
    dw = DOOR_Y1 - DOOR_Y0
    with z.spot("Hall West Gable", "wall"):
        z.wall((HX0, HY1 - WALL), (HX0, HY0 + WALL), ZF - DEEP, EAVES, WALL, "brick_wall", top_fn=gable,
               openings=[geo.arch_opening(HY1 - WALL - yc, dw, ZF, 4.9, 2.0, n=30), win(HY1 - WALL - 12.0, 8.2, 10.4), win(HY1 - WALL - 6.6, 8.2, 10.4)], **kw)
    with z.spot("Hall East Gable", "wall"):
        z.wall((HX1, HY0 + WALL), (HX1, HY1 - WALL), ZF - DEEP, EAVES, WALL, "brick_wall", top_fn=gable,
               openings=[geo.arch_opening(yc - HY0 - WALL, dw, ZF, 4.9, 2.0, n=30), win(12.0 - HY0 - WALL, 6.2, 9.4), win(7.4 - HY0 - WALL, 8.2, 10.4)], **kw)
    # glazing: one pane deep in the wall; the art pass breaks some of them, only above 3.2 m over the floor
    with z.named("Window"):
        for x in BAYS:
            if x not in PORTALS:
                pane(z, (x - 1.6, HY0 + 0.3), (1, 0), 3.2, 5.2, 8.8)
            else:
                pane(z, (x - 1.6, HY0 + 0.3), (1, 0), 3.2, 8.4, 9.2)
            if x != -1.0:
                pane(z, (x + 1.6, HY1 - 0.3), (-1, 0), 3.2, 7.4, 9.0)
        for y in (12.0, 6.6):
            pane(z, (HX0 + 0.3, y + 1.6), (0, -1), 3.2, 8.2, 10.4)
        pane(z, (HX1 - 0.3, 12.0 - 1.6), (0, 1), 3.2, 6.2, 9.4)
        pane(z, (HX1 - 0.3, 7.4 - 1.6), (0, 1), 3.2, 8.2, 10.4)


def pane(z, a, u, w, sill, spring):
    o = geo.arch_opening(w / 2, w, sill, spring, n=14)
    U = (u[0], u[1], 0.0)
    z.panel((a[0], a[1], 0.0), U, (0, 0, 1), o, "glass")
    b = (a[0] + u[0] * w, a[1] + u[1] * w, 0.0)
    z.panel(b, (-u[0], -u[1], 0.0), (0, 0, 1), np.column_stack([w - o[:, 0], o[:, 1]]), "glass")


def roof(z):
    y0, y1, ym = HY0 - 0.5, HY1 + 0.5, (HY0 + HY1) / 2
    ze, zr = EAVES - 0.1, 17.4
    k = (zr - ze) / (ym - y0)
    sky = 2.6                                   # half width of the skylight
    v = []
    x0, x1 = HX0 - 0.3, HX1 + 0.3
    for y, zz in ((y0, ze), (ym - sky, zr - k * sky), (ym, zr + 0.35), (ym + sky, zr - k * sky), (y1, ze)):
        v += [(x0, y, zz), (x1, y, zz)]
    scenery.faces(z, v, [(0, 1, 3, 2), (6, 7, 9, 8)], "slate")
    scenery.faces(z, v, [(2, 3, 1, 0), (8, 9, 7, 6)], "timber")
    scenery.faces(z, v, [(2, 3, 5, 4), (4, 5, 7, 6), (4, 5, 3, 2), (6, 7, 5, 4)], "glass")
    for i in range(9):                          # trusses
        x = HX0 + 0.4 + (HX1 - HX0 - 0.8) * i / 8
        m = lambda a, b, r=0.07: z.tube([a, b], r, "steel_dark", sides=6, col=False, caps=False)
        a, b, c = (x, HY0 + WALL, 13.0), (x, HY1 - WALL, 13.0), (x, ym, zr - 0.2)
        m(a, b, 0.09)
        m(a, c, 0.09)
        m(c, b, 0.09)
        for t in (0.25, 0.5, 0.75):
            p = (x, a[1] + (ym - a[1]) * t, 13.0)
            q = (x, a[1] + (ym - a[1]) * t, 13.0 + (c[2] - 13.0) * t)
            m(p, q)
            m((x, 2 * ym - p[1], p[2]), (x, 2 * ym - q[1], q[2]))
        m((x, ym, 13.0), c)
    with z.named("Travelling crane"):
        for y in (HY0 + WALL + 0.35, HY1 - WALL - 0.35):
            z.box(HX0 + WALL, y - 0.18, HX1 - WALL, y + 0.18, 11.4, 11.9, "steel_dark", col=False, bevel=0.0, corner_r=0.0, bottom=True)
        for x in (26.0, 28.0):
            z.box(x - 0.2, HY0 + WALL + 0.2, x + 0.2, HY1 - WALL - 0.2, 11.9, 12.6, "machine_green", col=False, bevel=0.0, corner_r=0.0, bottom=True)
        z.box(25.7, 8.0, 28.3, 10.6, 12.6, 13.0, "machine_green", col=False, bottom=True)


# ---- pits ---------------------------------------------------------------------------------

def p1_cut(h):
    """Pit One's wall cut off at height h: its facets stay where they are, those above h are nothing. And how steep it is up there."""
    whole = P1.prof((1, 0))
    a = min(math.acos(1.0 - h / P1_R), math.radians(P1_DEG))
    rest = max(0.0, h - P1_R * (1 - math.cos(a)))
    lip = np.array([P1_R * math.sin(a) + rest / math.tan(a) if rest > 0 else P1_R * math.sin(a), h])
    q = np.where(whole[:, 1:] < h - 1e-6, whole, lip)
    q[-1] = lip
    return q, math.degrees(a)


def pit_one_path():
    """Stations clockwise from the far end of the race on its east side, round the pit, to the far end on its west side.

    Foot points, directions to the wall, heights of the foot, profiles, names, slopes at the lip; and the first and last
    station round the pit.
    """
    cx, cy = P1_C
    lo, hi = SPOUT_FULL, SPOUT_FULL + SPOUT_FADE
    al = math.degrees(math.atan2(RC_DY, RC_HALF + RC_FIL))
    end = 90.0 + al                                                 # degrees from south at which the pit's round wall ends
    whole = P1.prof((1, 0))
    P, M, Z, F, N, A = [], [], [], [], [], []

    def put(p, m, h, prof, name, ang):
        A.append(ang)
        P.append(np.asarray(p, float))
        M.append(np.asarray(m, float))
        Z.append(ZF - h)
        F.append(prof)
        N.append(name)
    race = [(0.0, 0.0)]                                             # the race's floor, straight part cut into short lengths
    for (d0, h0), (d1, h1) in zip(RACE[:-1], RACE[1:]):
        k = max(1, math.ceil((d1 - d0) / 0.12))
        race += [(d0 + (d1 - d0) * i / k, h0 + (h1 - h0) * i / k) for i in range(1, k + 1)]
    hr, hb = ("The Headrace", "hip"), ("Pit One", "bowl")
    race = [(d, min(q, P1_D)) for d, q in race]
    for d, q in race[::-1]:
        cut, ang = p1_cut(P1_D - q)
        put((cx + RC_HALF, RC_Y0 + d), (1, 0), P1_D - q, cut, hr, ang)
    nf = math.ceil(al / 2.2)
    c = np.array([cx + RC_HALF + RC_FIL, RC_Y0])
    for i in range(1, nf + 1):
        t = math.radians(180.0 + al * i / nf)
        d = np.array([math.cos(t), math.sin(t)])
        put(c + d * RC_FIL, -d, P1_D, whole, hr, P1_DEG)
    k0 = len(race) - 1
    fade = np.degrees(geo.stations(math.radians(lo) * PIT_R, math.radians(hi) * PIT_R, P1_DEG - SPOUT_DEG, 0.65, step=0.85, plan_step=1.5, dmax=0.1) / PIT_R)
    off = np.concatenate([np.linspace(0.0, lo, 8)[:-1], fade, np.linspace(hi, end, math.ceil((end - hi) / 2.2) + 1)[1:]])
    off = np.concatenate([off[::-1], -off[1:]])[1:]
    for o in off:
        k = 1 - float(geo.smooth01((abs(o) - lo) / SPOUT_FADE))
        a = math.radians(-90.0 + o)
        d = np.array([math.cos(a), math.sin(a)])
        prof = P1.prof((1 - k, k))
        put(np.array(P1_C) + d * (PIT_R - float(prof[-1, 0])), d, P1_D, prof, hb, P1.lip_angle((1 - k, k)))
    c = np.array([cx - RC_HALF - RC_FIL, RC_Y0])
    for i in range(1, nf + 1):
        t = math.radians(-al + al * i / nf)
        d = np.array([math.cos(t), math.sin(t)])
        put(c + d * RC_FIL, -d, P1_D, whole, hr, P1_DEG)
        if i == 1:
            N[-2] = hr
    k1 = len(P) - 1
    for d, q in race[1:]:
        cut, ang = p1_cut(P1_D - q)
        put((cx - RC_HALF, RC_Y0 + d), (-1, 0), P1_D - q, cut, hr, ang)
    for i in range(k0, k1):                                         # the spout is where there is no coping
        if N[i] == hb and min(A[i], A[i + 1]) <= COPING:
            N[i] = ("Pit One Spout", "kicker")
    return np.array(P), np.array(M), np.array(Z), np.array(F), N[:-1], np.array(A), k0, k1


def pit_one(z):
    P, M, z0, prof, names, ang, k0, k1 = pit_one_path()
    g = z.sweep(geo.Path(P, M), prof, "conc_smooth", z0=z0, parts=geo.runs(names))
    s = z.sheet(ZF - P1_D)
    s.area(g.foot[k0:k1 + 1, :2], "conc_smooth")
    with z.spot("Pit One", "bowl"):
        s.build(noedge=True)
    with z.spot("The Headrace", "hip"):
        z.loft(np.stack([g.foot[k1:], g.foot[:k0 + 1][::-1]]), "conc_smooth")
    z.coping_run(g.lip, M, ang, names, min_ang=COPING)
    return g.lip[:, :2]


def trench_z(y):
    return ZPIT2 - (ZPIT2 - Z_UC) * geo.smooth01((5.0 - np.asarray(y, float)) / 4.8)


def p2_angles():
    """Where Pit Two's circle meets the trench: angle al below the horizontal, and the cuts round the pit (clockwise)."""
    dy = math.sqrt((P2_FOOT + TR_FIL) ** 2 - (TR_HALF + TR_FIL) ** 2)
    al = math.degrees(math.atan2(dy, TR_HALF + TR_FIL))
    a0, a1 = 180.0 + al, -al
    return dy, al, np.linspace(a0, a1, math.ceil((a0 - a1) / 2.2) + 1), np.linspace(a1, a0 - 360.0, 21)


def p2_ring():
    """Rim of Pit Two, clockwise: the cuts of its wall, then across the trench."""
    _, _, pit, over = p2_angles()
    t = np.radians(np.concatenate([pit, over[1:-1]]))
    return np.column_stack([P2[0] + PIT_R * np.cos(t), P2[1] + PIT_R * np.sin(t)])


def trench_r(y):
    return P2_R - (P2_R - TR_MOUTH_R) * float(geo.smooth01((TR_FLARE[1] - y) / (TR_FLARE[1] - TR_FLARE[0])))


def trench_half(y):
    """Half the width of the trench's floor: the tops of its walls stay where they are, whatever their radius."""
    h = TR_TOP - float(trench_z(y))
    return TR_HALF + wall_prof(h)[-1, 0] - wall_prof(h, trench_r(y))[-1, 0]


def trench_cuts():
    """Where the trench is cut across, from its mouth to the pit."""
    fy = P2[1] - p2_angles()[0]
    off = wall_prof(TR_TOP - Z_UC)[-1, 0] - wall_prof(TR_TOP - Z_UC, TR_MOUTH_R)[-1, 0]
    return np.concatenate([[TR_Y0, 0.5 * (TR_Y0 + TR_FLARE[0])], geo.stations(TR_FLARE[0], TR_FLARE[1], 85.0, off, step=2.2, plan_step=1.7, dmax=0.13)[:-1], np.linspace(TR_FLARE[1], fy, 5)])


def corner_top(phi, base):
    """How high the wall goes on the corner from the pit into the trench, phi degrees from the pit: to where it has passed behind the edge of the
    floor slab over it, and a little more."""
    if phi < 1e-9:
        return ZF
    D, c = P2_FOOT + TR_FIL, math.cos(math.radians(phi))
    q = (D * c) ** 2 - D * D + PIT_R ** 2
    x = TR_FIL - (D * c - math.sqrt(q)) if q > 0 else 0.0
    z = base + P2_R - math.sqrt(max(0.0, P2_R ** 2 - min(max(x, 0.0), P2_R) ** 2))
    return min(ZF, max(TR_TOP, z + min(0.03, max(0.0, ZF - z) / 2)))


def pit_two_path():
    """Foot line: up the trench's west side, round the pit clockwise, down the east side. Left is the wall.

    Points, directions to the wall, heights of its top, its radius; where the trench meets the pit's fillet, its angle.
    """
    cx, cy = P2
    dy, al, pit, _ = p2_angles()
    fy = cy - dy
    P, M, top, rad = [], [], [], []

    def put(p, m, tz, r=P2_R):
        P.append(np.array(p, float))
        M.append(np.array(m, float))
        top.append(tz)
        rad.append(r)
    ys = trench_cuts()[:-1]
    for y in ys:
        put((cx - trench_half(y), y), (-1, 0), TR_TOP, trench_r(y))
    nf = 24
    fx = cx - TR_HALF - TR_FIL
    for i in range(nf + 1):
        t = al * i / nf
        d = np.array([math.cos(math.radians(t)), math.sin(math.radians(t))])
        p = np.array([fx, fy]) + d * TR_FIL
        put(p, -d, corner_top(al - t, float(trench_z(p[1]))))
    for t in pit[1:]:
        d = np.array([math.cos(math.radians(t)), math.sin(math.radians(t))])
        put(np.array(P2) + d * P2_FOOT, d, ZF)
    fx = cx + TR_HALF + TR_FIL
    for i in range(1, nf + 1):
        t = 180.0 - al + al * i / nf
        d = np.array([math.cos(math.radians(t)), math.sin(math.radians(t))])
        p = np.array([fx, fy]) + d * TR_FIL
        put(p, -d, corner_top(al * i / nf, float(trench_z(p[1]))))
    for y in ys[::-1]:
        put((cx + trench_half(y), y), (1, 0), TR_TOP, trench_r(y))
    return np.array(P), np.array(M), np.array(top), np.array(rad), fy, al


def wall_prof(h, r=P2_R):
    """Pit Two's quarter (or one like it of radius r) cut or carried on to height h: facets stay where they are, the last few rows
    take up the difference."""
    fixed = geo.prof_quarter(r, 78.0, 0.0, 1.91)
    t = math.radians(P2_DEG)
    full = r * (1 - math.cos(t))
    if h <= full + 1e-6:
        d = math.degrees(math.acos(1 - min(h, full) / r))
        a = np.radians(np.linspace(78.0, d, 7))[1:]
        rest = np.stack([r * np.sin(a), r * (1 - np.cos(a))], 1)
    else:
        a = np.radians(np.linspace(78.0, P2_DEG, 6))[1:]
        rest = np.stack([r * np.sin(a), r * (1 - np.cos(a))], 1)
        rest = np.vstack([rest, rest[-1] + np.array([math.cos(t), math.sin(t)]) * (h - full) / math.sin(t)])
    p = np.vstack([fixed, rest])
    p[-1, 1] = h
    return p


def pit_two(z):
    P, M, top, rad, fy, al = pit_two_path()
    z0 = trench_z(P[:, 1])
    prof = np.array([wall_prof(t - b, r) for t, b, r in zip(top, z0, rad)])
    path = geo.Path(P, M)
    n = len(P)
    inpit = np.hypot(P[:, 0] - P2[0], P[:, 1] - P2[1]) < P2_FOOT + 1e-6
    i0, i1 = int(np.flatnonzero(inpit)[0]), int(np.flatnonzero(inpit)[-1])
    parts = [(i0, "Draft Trench West", "quarter"), (i1, "Pit Two", "bowl"), (n - 1, "Draft Trench East", "quarter")]
    g = z.sweep(path, prof, "conc_smooth", z0=z0, parts=parts)
    # floors
    k0 = len(trench_cuts()) - 1
    k1 = n - k0 - 1
    s = z.sheet(ZPIT2)
    s.area(P[k0:k1 + 1], "conc_smooth")
    with z.spot("Pit Two", "bowl"):
        s.build(noedge=True)
    west, east = g.foot[:k0 + 1], g.foot[k1:][::-1]
    with z.spot("Draft Trench", "bank"):
        z.loft(np.stack([west, east]), "conc_smooth")
    # rim
    ring = p2_ring()
    d = (ring - np.array(P2)) / PIT_R
    with z.spot("Pit Two", "bowl"):
        z.coping(np.column_stack([ring, np.full(len(ring), ZF)]), d, closed=True)
        # edge of the floor slab over the trench
        t = np.radians(p2_angles()[3][::-1])
        sp = np.column_stack([P2[0] + PIT_R * np.cos(t), P2[1] + PIT_R * np.sin(t)])
        z.wall_strip(sp, SOFFIT, ZF, "conc_board", out=(0, 1), noedge=True)
    with z.named("Draft trench soffit"):
        c = z.sheet(SOFFIT, down=True)
        c.area(geo.rect(P2[0] - 5.0, UC_N, P2[0] + 5.0, 6.6), "conc_board")
        c.hole(p2_ring())
        c.build(ride=False, noedge=True)
    # the slab is not hollow: two layers in it. Who meets a wall right under it is lifted over what is low if its top is near (SkaterSim._meet), and a look down from inside the slab took
    # the soffit, seen from its back, for that top: at 13 m/s he was lifted into the slab (the prover's board at (31.4, 2.2, -4.8), Nov 29). What it meets first now is too high for that.
    ring = np.array(P2) + (p2_ring() - np.array(P2)) * (1 + 0.03 / PIT_R)
    with z.named("Draft trench slab"), z.after_all():
        for q in (SOFFIT + 0.08, SOFFIT + 0.15):
            c = z.sheet(q)
            c.area(geo.rect(P2[0] - 4.97, UC_N + 0.03, P2[0] + 4.97, 6.57), "conc_board")
            c.hole(ring)
            c.build(vis=False, ride=False, noedge=True)


def trench_opening():
    """Outline (x, z) of the trench where it goes through the undercroft's back wall."""
    p, w = wall_prof(TR_TOP - Z_UC, TR_MOUTH_R), trench_half(TR_Y0)
    right = [(P2[0] + w + d, Z_UC + q) for d, q in p]
    left_ = [(P2[0] - w - d, Z_UC + q) for d, q in p][::-1]
    return np.array(right + left_)


# ---- things on the floor ----------------------------------------------------------------------

def disc(z, c, r, h, mat, kind="ledge"):
    n = 168
    poly = geo.circle(c[0], c[1], r, n)
    z.prism(poly, ZF - DEEP, ZF + h, mat, corner_r=0.0, noedge=True, crease=30.0)
    z.curve_edge(np.column_stack([poly, np.full(n, ZF + h)]), +1, kind, "granite", closed=True)


def plinths(z):
    with z.spot("Number Three", "ledge"):
        disc(z, N3, 2.2, 0.48, "marble")
    with z.spot("Generator Plinth", "ledge"):
        disc(z, GEN, 2.2, 0.48, "marble")
    with z.named("Generator"):
        z.cyl(GEN[0], GEN[1], 1.7, ZF + 0.46, ZF + 2.4, "machine_green", n=40, bevel=0.03)
        z.cyl(GEN[0], GEN[1], 1.2, ZF + 2.4, ZF + 2.9, "machine_green", n=40, bevel=0.06)
        z.cyl(GEN[0], GEN[1], 0.5, ZF + 2.9, ZF + 3.5, "machine_green", n=24, bevel=0.06)


def ledges(z):
    for nm, x0, x1 in (("Marble One", 3.5, 12.0), ("Marble Two", 34.5, 42.0)):
        with z.spot(nm, "ledge"):
            z.box(x0, MARBLE_Y, x1, MARBLE_Y + 0.8, ZF - DEEP, ZF + 0.42, "marble")
    with z.spot("Crane Rail", "rail"):
        z.bar([(18.5, -1.5, ZF + 0.32), (26.0, -1.5, ZF + 0.32)], 0.09, 0.10, "steel_brown", ground=ZF, spacing=1.5, post_w=0.10)


def gallery(z):
    x0, y0, x1, y1 = GAL
    b, W = GAL_BANK, GAL_BANK[-1][0]
    up = [(x0 - W + d, q) for d, q in b]
    down = [(x1 + W - d, q) for d, q in b][::-1]
    prof = up + down + [(x1 + W, -DEEP), (x0 - W, -DEEP)]
    with z.spot("Bus Gallery", "ledge"):
        z.extrude_profile(prof, (0.0, (y0 + y1) / 2, ZF), (1, 0), y1 - y0, "conc_worn", ride=True, caps=True, noedge=True)
        line = np.array([(x, y0, ZF + q) for x, q in up[12:] + down[:-12]])
        z.edge(line, "ledge", "steel", (0, -1, 0))
        z.extr([(p[0], p[1], p[2]) for p in line], [(-0.005, -0.05), (0.06, -0.05), (0.06, 0.006), (-0.005, 0.006)], "steel_nosing", col=False)


def balcony(z):
    x0, y0, x1, y1 = BALC
    s = z.sheet(ZP)
    s.area(geo.rect(x0, y0, x1, y1), "tile_floor")
    s.hole(geo.rect(x1 - 0.35, BS_Y[0], x1 + 0.01, BS_Y[1]))
    with z.spot("Control Balcony", "ledge"):
        s.build()
        z.wall_strip([(ROLL_X1, y0), (x1, y0)], ZF - DEEP, ZP, "tile_cream", out=(0, -1))
        z.wall_strip([(x1, y0), (x1, BS_Y[0])], ZF - DEEP, ZP, "tile_cream", out=(1, 0))
        z.wall_strip([(x1, BS_Y[1]), (x1, y1)], ZF - DEEP, ZP, "tile_cream", out=(1, 0))
    with z.spot("Roll-in", "bank"):
        z.sweep(geo.path([(x0, y0), (ROLL_X1, y0)]), ROLL, "conc_smooth", z0=ZF, lip=True, caps=(None, 0.0), cap_mat="tile_cream")
    ym = sum(BS_Y) / 2
    with z.spot("Balcony Sixteen", "stairs"):
        z.stairs((x1, ym, ZP), (1, 0), BS_Y[1] - BS_Y[0], BS_N, BS_R, BS_T, "granite", nose_mat="steel_nosing", depth=0.2)
        # side of the stairs towards the north
    k = BS_R / BS_T
    xe = x1 + (BS_N - 1) * BS_T + 0.15
    ze = ZP + 0.42 - (xe - x1) * k
    with z.spot("Balcony Hubba", "hubba"):
        top = [(3.0, ZP + 0.42), (x1, ZP + 0.42), (xe, ze), (xe + 0.7, ze)]
        z.extrude_profile([(p[0], p[1]) for p in top] + [(xe + 0.7, ZF - DEEP), (3.0, ZF - DEEP)], (0.0, BS_Y[0] - 0.2, 0.0), (1, 0), 0.4, "granite")
    with z.spot("Balcony Wall Hubba", "hubba"):
        top = [(3.0, ZP + 0.42), (x1, ZP + 0.42), (xe, ze), (xe + 0.7, ze)]
        z.extrude_profile([(p[0], p[1]) for p in top] + [(xe + 0.7, ZF - DEEP), (3.0, ZF - DEEP)], (0.0, BS_Y[1] + 0.2, 0.0), (1, 0), 0.4, "granite")
    with z.spot("Balcony Handrail", "rail"):
        a, b = ZP + 0.56, ZP + 0.56 - 5.0 * k
        z.rail([(x1 - 0.5, ym, a), (x1 - 0.05, ym, a), (x1 + 4.95, ym, b), (x1 + 5.5, ym, b)], 0.028, "steel_dark",
               ground=lambda x, y: ZP if x < x1 else max(ZF, ZP - BS_R * math.ceil((x - x1) / BS_T)), spacing=1.5, bend=0.2,
               ends=([(x1 - 0.56, ym, ZP - 0.05)], [(x1 + 5.56, ym, ZF - 0.05)]))
