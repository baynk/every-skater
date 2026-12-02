"""Terrace with its parapet ledge and draft banks, the undercroft beneath, and the walk along the hall's east end."""
import math

import numpy as np

import geo
from layout import *
from zones.doubleset import hubba
from zones.hall import trench_opening

PAR_W, PAR_H = 0.4, 0.45
ARCHES = [-3.0, 11.0, 23.0, 35.0, 40.9]
ARCH_W = 5.18                                                # as wide as the bays between the draft hubbas, less a centimetre on each side
DIP_Y = -15.2
BAYS_UC = [(WING_X, 1.6), (8.4, 13.6), (20.4, 25.6), (32.4, 46.6)]
RAMP = geo.prof_bank(ZP - ZF, 10.0, 8.0, 8.0)
RAMP_N = 22.0
UCB = geo.prof_bank(1.2, 35.0, 1.0, 0.0)
PASS_Y = (-9.5, -4.5)
DIPS = ["Undercroft Dip One", "Undercroft Dip Two", "Undercroft Dip Three", "Undercroft Dip Four"]          # under the terrace ledges of the same numbers
UC_BANKS = [("Undercroft Bank West", UC_W, 23.0), ("Undercroft Bank East", 35.0, UC_E)]
TURN = (25.62, 32.38)                                        # two centimetres inside the faces of the draft hubbas' ends


DIP = geo.prof_ramp(ZC - Z_UC, -10.3 - DIP_Y, 3.6)          # 14 degrees at most: it can be pushed up with a little run
ARCH_BANK = (0.6, 30.0, 1.2)                                # height, slope and foot radius of the banks against the closed parts of the front
ARCH_BANKS = [("Arch Bank West", ARCHES[0] - ARCH_W / 2, WING_X), ("Arch Bank Middle", ARCHES[0] + ARCH_W / 2, 1.6), ("Arch Bank East", ARCHES[4] + ARCH_W / 2, 46.6)]
PASSAGE = geo.prof_ramp(ZC - Z_UC, 46.5 - UC_E, 1.5)


def dip_line(prof=DIP):
    """(y, z) from the channel floor down to the level of the undercroft."""
    return [(-10.3 - d, Z_UC + h) for d, h in prof[::-1]] + [(TER_S, Z_UC)]


def build(w):
    z = w.zone("terrace", "Terrace and undercroft")
    deck(z)
    drafts(z)
    parapets(z)
    undercroft(z)
    walk(z)


def deck(z):
    s = z.sheet(ZF)
    s.area([(WING_X, SPLAY_Y), (SPLAY_X, SPLAY_Y), (SPLAY_X, TER_S), (WALK_X1, TER_S), (WALK_X1, RAMP_N - RAMP[-1][0]), (WALK_X0, RAMP_N - RAMP[-1][0]), (WALK_X0, HY0), (WING_X, HY0)], "conc_slab")
    s.area(geo.rect(SPLAY_X, TER_S, WALK_X1, TER_S + 0.8), "granite")
    for x in PORTALS:
        s.area(geo.rect(x - 2.25, TER_S, x + 2.25, HY0), "conc_worn")
    s.build()
    with z.named("Terrace west face"):
        z.wall_strip([(WING_X, FC_S), (WING_X, SPLAY_Y)], ZC, ZF, "granite_ashlar", out=(-1, 0), noedge=True)
    with z.named("Terrace splay"):
        # the corner beside the wing wall lies in the slope of its top: a grind up it meets no wall
        zs = ZF - (SPLAY_Y - TER_S) * math.tan(math.radians(30.0))
        z.loft(np.array([[(x, SPLAY_Y, ZF), (x, TER_S, zs)] for x in (WING_X, SPLAY_X)]), "granite")
        z.wall_strip([(WING_X, TER_S), (SPLAY_X, TER_S)], Z_UC - DEEP, zs, "granite_ashlar", out=(0, -1), noedge=True)
        z.wall_strip([(SPLAY_X, UC_S), (SPLAY_X, SPLAY_Y)], zs - 0.1, ZF, "granite_ashlar", out=(-1, 0), noedge=True)
    with z.named("Undercroft front"):
        ops = [geo.arch_opening(x - SPLAY_X, ARCH_W, Z_UC, 1.1, 1.0, n=26) for x in ARCHES]
        z.wall((SPLAY_X, TER_S), (WALK_X1 - 0.5, TER_S), Z_UC - DEEP, ZF - DEEP, UC_S - TER_S, "granite_ashlar", openings=ops, back_mat="conc_board", reveal="granite", noedge=True)
        z.wall_strip([(SPLAY_X, TER_S), (SPLAY_X + 0.3, TER_S)], ZF - DEEP, ZF, "granite_ashlar", out=(0, -1), noedge=True)
        z.wall_strip([(SPLAY_X, TER_S), (SPLAY_X, UC_S)], ZF - DEEP, ZF - 0.003, "granite_ashlar", out=(-1, 0), noedge=True)          # (flush, the deck's rim would be an edge)


def draft_hubba():
    """Top of the walls beside the draft banks: level, 30 degrees down, level again past the foot."""
    ye = -10.32 - (ZF - ZC) / math.tan(math.radians(30.0))
    return [(-8.8, ZF + PAR_H), (-10.32, ZF + PAR_H), (ye, ZC + PAR_H), (-16.0, ZC + PAR_H)]


def wing_top():
    """Top of the wall at the terrace's east end: down at 30 degrees and into the channel floor, so that a grind rolls out of it."""
    a, b = math.tan(math.radians(30.0)), math.radians(30.0)
    r = 1.5
    y0 = -10.32 - (ZF + PAR_H - ZC) / a                          # where the slope would meet the floor
    n = 16
    arc = [(y0 - r * math.tan(b / 2) + r * math.sin(t), ZC + r * (1 - math.cos(t))) for t in np.linspace(b, 0.0, n + 1)]
    return [(TER_S, ZF + PAR_H), (-10.32, ZF + PAR_H)] + arc


def drafts(z):
    top = draft_hubba()
    for i, x in enumerate(PORTALS):
        nm = ("West", "Middle", "East")[i]
        with z.spot(nm + " Draft Bank", "bank"):
            z.sweep(geo.path([(x - 3, TER_S), (x + 3, TER_S)]), DRAFT_BANK, "conc_smooth", z0=ZC, lip=True)
        for sd, sx in (("West", -3.2), ("East", 3.2)):
            with z.spot("%s Draft Hubba %s" % (nm, sd), "hubba"):
                hubba(z, x + sx, 0.4, top, Z_UC - DEEP)


def parapets(z):
    with z.spot("East Wing Wall", "hubba"):
        hubba(z, WALK_X1 - 0.2, 0.4, wing_top(), Z_UC - DEEP)
    runs = [("Terrace Ledge One", SPLAY_X + 0.3, 1.6), ("Terrace Ledge Two", 8.4, 13.6), ("Terrace Ledge Three", 20.4, 25.6), ("Terrace Ledge Four", 32.4, WALK_X1 - PAR_W)]
    for nm, a, b in runs:
        with z.spot(nm, "ledge"):
            z.box(a, TER_S, b, TER_S + PAR_W, ZF - DEEP, ZF + PAR_H, "granite")
    with z.spot("Walk Ledge South", "ledge"):
        z.box(WALK_X1 - PAR_W, TER_S, WALK_X1, WALK_GAP[0], ZF - DEEP, ZF + PAR_H, "granite")
    y0 = RAMP_N - RAMP[-1][0]
    rz = lambda y: ZF + float(np.interp(y - y0, RAMP[:, 0], RAMP[:, 1])) if y > y0 else ZF
    ys = [WALK_GAP[1], y0 - 0.4] + [y0 + d for d in (1.6, 13.4)] + [RAMP_N + 0.5, 47.0]
    pts = [(y, rz(y) + PAR_H) for y in ys]
    # straight runs that stay 0.40-0.52 above the ramp
    with z.spot("Walk Ledge North", "ledge"):
        prof = [(p[0], p[1]) for p in pts] + [(pts[-1][0], ZC - DEEP), (pts[0][0], ZC - DEEP)]
        z.extrude_profile(prof, (WALK_X1 - PAR_W / 2, 0.0, 0.0), (0, 1), PAR_W, "granite")
        for x, side in ((WALK_X1, 1), (WALK_X1 - PAR_W, -1)):                         # steel all the way: forty metres, and no stone to slow on
            z.steel_edge([(x, y, q) for y, q in pts], side)


def aprons(z):
    """Dips from the channel floor to the arches. Where the front is closed they turn up into a bank that dies away towards the arch:
    whoever stands at the foot of fourteen degrees with a wall behind him has no run to push up it."""
    h, deg, r = ARCH_BANK
    bank = geo.prof_bank(h, deg, r, 0.0, step=0.1)
    fine = np.array(dip_line(geo.prof_ramp(ZC - Z_UC, -10.3 - DIP_Y, 3.6, step=0.1)))
    yf = TER_S - float(bank[-1][0])
    south = [p for p in dip_line() if p[0] < yf - 0.05]
    ys = np.concatenate([np.linspace(yf, yf + r * math.sin(math.radians(deg)), 21), np.linspace(yf + r * math.sin(math.radians(deg)), TER_S, 17)[1:]])
    zd = np.interp(ys, fine[:, 0], fine[:, 1])
    up = np.interp(ys - yf, bank[:, 0], bank[:, 1])
    grid = lambda xs, env: np.stack([np.stack([xs, np.full(len(xs), y), q + env * u], 1) for y, q, u in zip(ys, zd, up)])
    for dip, (a, b) in zip(DIPS, BAYS_UC):
        with z.spot(dip, "bank"):
            z.loft(np.array([[(x, y, q) for y, q in south] for x in (a, b)]), "conc_worn")
        line, at = [a], a
        for nm, x0, x1 in sorted([k for k in ARCH_BANKS if a - 1e-6 <= min(k[1:]) and max(k[1:]) <= b + 1e-6], key=lambda k: min(k[1:])):
            s = 1.0 if x1 > x0 else -1.0
            xs = np.append(x0 + s * 1.5 * np.linspace(0.0, 1.0, 57), x1)
            env = geo.smooth01((xs - x0) * s / 1.5)
            if s < 0:
                xs, env = xs[::-1], env[::-1]
            if xs[0] > at + 1e-6:
                with z.spot(dip, "bank"):
                    z.loft(grid(np.array([at, xs[0]]), np.zeros(2)), "conc_worn")
            with z.spot(nm, "bank"):
                z.loft(grid(xs, env), "conc_worn")
            line += [float(x) for x in xs]
            at = float(xs[-1])
        if at < b - 1e-6:
            with z.spot(dip, "bank"):
                z.loft(grid(np.array([at, b]), np.zeros(2)), "conc_worn")
            line.append(b)
        line = [x for i, x in enumerate(line) if i == 0 or x > line[i - 1] + 1e-9]
        y0, q0 = south[-1]
        with z.spot(dip, "bank"):
            z.zip_strip([(a, y0, q0), (b, y0, q0)], [(x, yf, zd[0]) for x in line], "conc_worn")


def undercroft(z):
    aprons(z)
    s = z.sheet(Z_UC)
    s.area(geo.rect(UC_W, UC_S, UC_E, UC_N), "conc_smooth")
    for nm, a, b in UC_BANKS:
        s.hole(geo.rect(a, UC_N - float(UCB[-1][0]), b, UC_N + 1.0))
    s.hole(geo.rect(TURN[0], UC_S - 1.0, TURN[1], UC_S + float(UCB[-1][0])))
    s.build()
    c = z.sheet(SOFFIT, down=True)
    c.area(geo.rect(SPLAY_X, TER_S, WALK_X1, UC_N), "conc_board")
    c.build(ride=False, noedge=True)
    with z.named("Undercroft wall"):
        z.wall((UC_W, UC_N), (UC_E, UC_N), Z_UC - DEEP, SOFFIT + 0.2, TRENCH_WALL, "conc_board", openings=[np.column_stack([trench_opening()[:, 0] - UC_W, trench_opening()[:, 1]])],
               reveal="conc_smooth", noedge=True)
        z.wall_strip([(UC_W, UC_S), (UC_W, UC_N)], Z_UC - DEEP, SOFFIT + 0.02, "conc_board", out=(1, 0), noedge=True)
        z.wall_strip([(UC_E, PASS_Y[1]), (UC_E, UC_N)], Z_UC - DEEP, SOFFIT + 0.02, "conc_board", out=(-1, 0), noedge=True)
        z.wall_strip([(UC_E, PASS_Y[1]), (WALK_X1 - 0.4, PASS_Y[1])], Z_UC - DEEP, SOFFIT + 0.02, "conc_board", out=(0, -1), noedge=True)
        z.wall((WALK_X1, PASS_Y[0] - 0.5), (WALK_X1, WALK_GAP[0]), ZC - DEEP, ZF - DEEP, 0.5, "granite_ashlar", openings=[geo.arch_opening(-7.0 - PASS_Y[0] + 0.5, 4.2, ZC, 1.65, 0.55, n=26)],
               back_mat="conc_board", reveal="granite", noedge=True)
        # between the front and the wing wall, below the level of the lane
        z.wall_strip([(WALK_X1 - 0.5, TER_S), (WALK_X1 - 0.4, TER_S)], Z_UC - DEEP, ZC - DEEP, "granite_ashlar", out=(0, -1), noedge=True)
    with z.named("Undercroft column"):
        for x in (2.0, 8.0, 14.0, 20.0, 38.0):
            z.box(x - 0.3, -5.3, x + 0.3, -4.7, Z_UC - DEEP, SOFFIT + 0.02, "conc_board", noedge=True, bevel=0.02, corner_r=0.02)
    # passage to the spillway lane
    P = np.array([[(UC_E + d, y, Z_UC + h) for d, h in PASSAGE] for y in PASS_Y])
    with z.spot("Undercroft Passage", "bank"):
        z.loft(P, "conc_smooth")
    # banks against the back wall and the turnaround opposite the trench
    for nm, a, b in UC_BANKS:
        with z.spot(nm, "bank"):
            z.sweep(geo.path([(a, UC_N), (b, UC_N)]), UCB, "conc_smooth", z0=Z_UC, lip=True, caps=(0.0, 0.0))
    with z.spot("The Turnaround", "bank"):
        z.sweep(geo.path([(TURN[1], UC_S), (TURN[0], UC_S)]), UCB, "conc_smooth", z0=Z_UC, lip=True, caps=(0.0, 0.0))
    for nm, a, b in (("Undercroft Ledge West", 1.0, 8.0), ("Undercroft Ledge East", 13.6, 20.6)):
        with z.spot(nm, "ledge"):
            z.box(a, -7.7, b, -7.1, Z_UC - DEEP, Z_UC + 0.4, "granite")
    # where the gates of the draft tubes are laid down: something to roll on to behind the banks
    for nm, r in (("Stoplog Slab West", (9.2, -4.3, 12.2, -3.0)), ("Stoplog Slab East", (28.2, -5.7, 29.8, -3.1))):
        with z.spot(nm, "pad"):
            z.pad(geo.rect(*r), Z_UC, 0.16, "steel_nosing", "conc_worn", w=0.08)
            if nm.endswith("East"):                    # it lies where the trench leads to: with a ramp either way
                z.approach((r[2], r[3]), (r[0], r[3]), Z_UC, 0.16, "conc_worn", 15.0, 0.8)
                z.approach((r[0], r[1]), (r[2], r[1]), Z_UC, 0.16, "conc_worn", 15.0, 0.8)


TRENCH_WALL = 0.5


def walk(z):
    with z.spot("Walk Ramp", "bank"):
        z.sweep(geo.path([(WALK_X0, RAMP_N), (WALK_X1, RAMP_N)]), RAMP, "conc_worn", z0=ZF, lip=True)
    with z.named("Walk ramp wall"):
        z.wall_strip([(WALK_X0, HY1), (WALK_X0, RAMP_N)], ZF, ZP, "granite_ashlar", out=(1, 0), noedge=True)
