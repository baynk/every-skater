"""The drained forebay: quarter pipe round three sides, the boat slip on the fourth, two pipe mouths, a gate pier. The east wall is the overflow sill:
0.8 m lower than the rim, with a trough and a ramp up to the deck behind it.

The wall is three open lofts that go round clockwise (deck on the left): from the west mouth to the
stairs, from the stairs round to the east mouth, and the nose between the mouths. Every station is a
lip point, a direction towards the deck and a profile; profiles are blended station by station.
"""
import math

import numpy as np

import geo
from layout import *

H = ZP - ZB
Y_LIP = 29.0                        # south lip
Y_MOUTH = 27.0
Y_HEAD = 26.4                       # back of the headwall over the mouth
Y_WALL = HY1                        # hall wall
N_LO, N_HI, HIP_X = 47.0, 51.0, 22.0
R_SW, R_NW, R_NE, R_SE, R_HIP = 3.4, 5.4, 6.5, 6.5, 0.6
STAIR_Y = (38.0, 40.6)
STAIR_N, STAIR_T = 17, 0.32
STAIR_R = H / STAIR_N
HUB = 0.5
PIER_C, PIER_L, PIER_W, PIER_H = (28.6, 39.6), 8.0, 1.6, 1.7
BANK_X = (10.0 + R_NW, 21.0)        # brick bank becomes quarter going east
SLIP_Y = (32.5, 36.4)               # quarter becomes the boat slip going north (nine tenths of it by y 35.6); from there it is as wide as it gets, to the stairs' wall
SLIP_X = 7.6                        # its rim: 2.4 m nearer the plaza than the stairs' top
SILL_DROP = 0.8                     # how much lower the overflow sill is than the rim
SILL_N, SILL_S = 50.0, (20.0, 60.0)               # degrees into the north-east and the south-east corner in which it comes up to the rim again

Q = geo.prof_quarter(BQ_R, 84.0)
QF = geo.prof_quarter(BQ_R, 84.0, step=1.5)      # in shorter facets: the sill's wall is this one pressed down, and its facets turn by half as much again at the lip
# half of the pipe with straight sides up to the deck <-> quarter; quarter <-> brick bank
CQ = geo.Blend(H, [(PIPE_R * math.pi / 2, 0.0, 90.0), (H - PIPE_R, 90.0, 90.0)], geo.quarter_pieces(BQ_R, 84.0), top_step=None)
QB = geo.Blend(H, geo.quarter_pieces(BQ_R, 84.0), geo.bank_pieces(H, 32.0, 1.2, 1.0))
# quarter <-> slip: in short facets, because its contours run askew to the way it is cut (58 degrees at the foot, as much the other way at the rim)
QS = geo.Blend(H, geo.quarter_pieces(BQ_R, 84.0), geo.bank_pieces(H, 25.0, 5.0, 7.0), step=0.9, top_step=0.5, dmax=0.2)
N_ARC = int(np.argmin(np.abs(CQ.u - (PIPE_R * math.pi / 2) / CQ.len[0])))       # facets in a quarter of the pipe
WQ = float(Q[-1][0])
WIDER = float(QB.prof((0, 1))[-1, 0]) - WQ       # how much further the bank's foot reaches out
SLIP_FOOT = SLIP_X + float(QS.prof((0, 1))[-1, 0])            # about 15.84
TROUGH_W = 1.2                      # of the trough behind the sill
_R = geo.prof_bank(SILL_DROP, 12.0, 1.5, 1.5)
SILL_U = geo.short(np.vstack([[(0.0, 0.0)], _R + (TROUGH_W, 0.0)]), 0.4)      # trough and ramp: (how far behind the lip, how high over it), in lengths that bear the twist round the corners
MOUTH_R = 2.0                       # plan radius of the lip where a mouth opens into the basin
FLARE = PIPE_R + MOUTH_R
COPING_Y = Y_MOUTH + MOUTH_R * math.sin(math.radians(49.0))


class Wall:
    """One length of the wall: stations (lip point, direction to the deck, profile, name)."""

    def __init__(self):
        self.p, self.m, self.f, self.name, self.mat = [], [], [], [], []

    def put(self, p, m, prof, name, mat="conc_smooth"):
        if self.p and np.linalg.norm(np.asarray(p) - self.p[-1]) < 1e-6:
            return
        self.p.append(np.asarray(p, float))
        self.m.append(np.asarray(m, float))
        self.f.append(prof)
        self.name.append((name, KINDS.get(name, "quarter")))
        self.mat.append(mat)

    def along(self, corners, k=None, name=None, prof=None, step=geo.STEP):
        p = geo.path(corners, step=step)
        for q, m in zip(p.pts, p.m):
            t = k(q) if k else 0.0
            f = QB.prof((1 - t, t)) if k else Q if prof is None else prof
            low = sill_t(q)
            if low > 0.0:                                      # the sill: as far out at its foot, but not as high
                f = f * (1.0, (H - SILL_DROP * low) / H)
            self.put(q, m, f, name(q), "brick_bank" if t > 0.5 else "conc_smooth")
        return self

    def slip(self, yn):
        """The boat slip: the corner's quarter turns into it while its rim goes back from the basin, then straight to y = yn."""
        ys = [float(y) for y in geo.stations(*SLIP_Y, 84.0, SLIP_FOOT - (BX0 + WQ), weight=QS.at_width)]
        for y in ys + [yn]:
            x, prof, t = slip_at(y)
            p = (x, y)
            self.put(p, (-1.0, 0.0), prof, label(p), "granite" if t > 0.5 else "conc_smooth")
        return self

    def mouth(self, x0, side, out, name):
        """One side of a mouth. side -1 west, +1 east of the pipe at x0; out True: from the mouth to the lip.

        The lip is a quarter circle from the headwall's jamb to the basin's south lip; half of the pipe with
        upright sides turns into the basin's quarter on the way.
        """
        n = 60
        items = []
        c = np.array([x0 + side * FLARE, Y_MOUTH])
        for i in range(n + 1):
            a = 90.0 * i / n
            t = float(geo.smooth01(a / 90.0))
            dirn = np.array([-side * math.cos(math.radians(a)), math.sin(math.radians(a))])
            items.append((c + dirn * MOUTH_R, -dirn, CQ.prof((1 - t, t))))
        for it in (items if out else items[::-1]):
            self.put(*it, name)
        return self


KINDS = {"The Slip": "bank", "Basin Hip": "hip", "Basin Shoulder": "quarter"}


def slip_at(y):
    """The slip at y: where its rim is, its profile, and how far on its way from the corner's quarter it is (0 to 1). Rim and foot go their ways at one
    pace, so the contours between bend as little as the room lets them, and nobody who carves round it is thrown off."""
    t = float(geo.smooth01((y - SLIP_Y[0]) / (SLIP_Y[1] - SLIP_Y[0])))
    k = float(QS.at_width(t))
    return BX0 - (BX0 - SLIP_X) * t, QS.prof((1 - k, k)), t


def sill_t(q):
    """How much of the overflow sill's drop the lip has at a place: all of it along the east wall, none past the corners."""
    x, y = q
    yn, ys, xc = N_HI - R_NE, Y_LIP + R_SE, BX1 - R_NE
    if y > yn:
        a = math.degrees(math.atan2(y - yn, x - xc))
        return 1.0 - float(geo.smooth01(a / SILL_N))
    if y < ys:
        a = math.degrees(math.atan2(ys - y, x - xc))
        return 1.0 - float(geo.smooth01((a - SILL_S[0]) / (SILL_S[1] - SILL_S[0])))
    return 1.0 if x > xc else 0.0


def label(q):
    x, y = q
    if y < SLIP_Y[0] - 1e-6 and x < 14:
        return "Basin South-west Corner"
    if x < 10.01 and y < 40.0:
        return "The Slip"
    if x < 10 + R_NW - 1e-6 and y > 40:
        return "Basin North-west Corner"
    if y < N_LO + 0.01 and x < HIP_X - R_HIP - 1e-6:
        return "Basin Shoulder"
    if x < HIP_X + 3.4 - 1e-6 and y > 45:
        return "Basin Hip"
    if y > N_HI - 1e-6 and x < BX1 - R_NE - 1e-6:
        return "Basin North Wall"
    if y > N_HI - R_NE + 1e-6:
        return "Basin North-east Corner"
    if y > Y_LIP + R_SE + 1e-6:
        return "Basin East Wall"
    return "Basin South-east Corner"


def chains():
    """Three runs of wall, each a list of Walls that follow one another with a decimetre between them."""
    ya, yb = STAIR_Y[0] - HUB, STAIR_Y[1] + HUB
    s = geo.smooth01
    a = [Wall().mouth(PIPES[0], -1, True, "West Mouth"),
         Wall().along([(PIPES[0] - FLARE - 0.1, Y_LIP), (BX0, Y_LIP, R_SW), (BX0, SLIP_Y[0] - 0.1)], name=label),
         Wall().slip(ya)]
    b = [Wall().along([(BX0, yb), (BX0, N_LO, R_NW)] + [(x, N_LO) for x in geo.stations(*BANK_X, 84.0, WIDER)[1:]],
                      lambda q: 1.0 - float(s((q[0] - BANK_X[0]) / (BANK_X[1] - BANK_X[0]))), label),
         Wall().along([(BANK_X[1] + 0.1, N_LO), (HIP_X, N_LO, R_HIP), (HIP_X, N_HI, 3.4), (30.0, N_HI)], name=label),
         Wall().along([(30.1, N_HI), (BX1, N_HI, R_NE), (BX1, Y_LIP, R_SE), (PIPES[1] + FLARE + 0.1, Y_LIP)], name=label, prof=QF, step=1.4),
         Wall().mouth(PIPES[1], +1, False, "East Mouth")]
    c = Wall().mouth(PIPES[1], -1, True, "East Mouth")
    c.name[-1] = ("Intake Nose", "quarter")
    c.mouth(PIPES[0], +1, False, "West Mouth")
    return a, b, [c]


def build(w):
    z = w.zone("basin", "Forebay basin")
    feet, lips, kerb = [], [], []
    for walls in chains():
        prev, at = None, 0.0
        lip, m, ang, names = [], [], [], []
        for q in walls:
            path, prof = geo.Path(q.p, q.m), np.array(q.f)
            g = z.sweep(path, prof, "conc_smooth", z0=ZB, lip=True, parts=geo.runs(q.name[:-1]), jmats=geo.runs(q.mat[:-1]), v0=at)
            at += path.L + 0.1
            if prev is not None:
                with z.spot(*q.name[0]):
                    z.zip_strip(prev.end, g.start, "conc_smooth", v0=at)
                names.append(q.name[0])
            prev = g
            lip.append(g.lip)
            m.append(path.m)
            ang.append(geo.lip_angles(prof))
            names += q.name[:-1]
            feet.append(g.foot[:, :2])
        lip, m = np.vstack(lip), np.vstack(m)
        rim, stone = sill(z, lip, m)
        lips.append(rim)
        kerb += stone
        # the coping of a mouth ends where there is still room for a board to the headwall straight on
        z.coping_run(lip, m, np.where(lip[:, 1] < COPING_Y - 1e-6, 0.0, np.concatenate(ang)), names)
    rim_of_slip(z)
    floor(z, feet)
    stairs(z)
    slip_rails(z)
    pier(z)
    deck(w, z, lips, kerb)


def sill(z, lip, m):
    """Trough and ramp behind the lip where that is the overflow sill. Returns the hole this length of lip makes in the deck, and the flush stone
    along the ramp's head: [[(x, y)]]."""
    t = np.array([sill_t(q[:2]) for q in lip])
    k = np.flatnonzero(t > 0.0)
    if not len(k):
        return lip[:, :2], []
    a, b = k[0] - 1, k[-1] + 1                                 # from where the lip is at the rim's height to where it is again
    n = m[a:b + 1] / np.linalg.norm(m[a:b + 1], axis=1)[:, None]
    P = np.empty((len(SILL_U), b - a + 1, 3))
    for i, (u, h) in enumerate(SILL_U):
        P[i, :, :2] = lip[a:b + 1, :2] + n * u
        P[i, :, 2] = lip[a:b + 1, 2] + h * t[a:b + 1]
    P[-1, :, 2] = ZP
    P[:, 0, 2] = P[:, -1, 2] = ZP
    with z.spot("Overflow Sill", "bank"):
        z.loft(P, "conc_worn")
    out = [tuple(q) for q in lip[:a, :2]] + [tuple(q) for q in P[:, 0, :2]] + [tuple(q) for q in P[-1, 1:-1, :2]] + [tuple(q) for q in P[::-1, -1, :2]] + [tuple(q) for q in lip[b + 1:, :2]]
    stone = [tuple(q) for q in P[-1, :, :2]] + [tuple(q) for q in (P[-1, :, :2] + n * 0.30)[::-1]]
    return np.array(out), [stone]


def rim_of_slip(z):
    """The slip's crest is round: as long as it is all but level (six degrees) it is deck to whoever pops there, and has no obstacle's number. A jump from
    an obstacle on to the same obstacle is no gap, and the best of them leave from there and come down on the slip's foot."""
    for p in [q for q in z.col if q["name"] == "The Slip"]:
        a, b, c = (p["v"][p["t"][:, k]] for k in range(3))
        n = np.cross(b - a, c - a)
        up = (n[:, 2] > math.cos(math.radians(5.9)) * np.linalg.norm(n, axis=1)) & ((a + b + c)[:, 2] / 3 > ZP - 0.5)
        if up.any():
            z.col.append(dict(p, t=p["t"][up], ts=p["ts"][up], name="Forebay basin", group=0))
            p["t"], p["ts"] = p["t"][~up], p["ts"][~up]


def slip_rails(z):
    """The trolley's rails, let into the slip and the deck before it: nothing but a picture, a few millimetres over the stone."""
    def line(y):
        x, prof, _ = slip_at(y)
        foot = x + float(prof[-1, 0])
        return [(6.5, ZP), (x - 0.02, ZP)] + [(foot - float(d), ZB + float(h)) for d, h in prof[::-1]] + [(foot + 0.6, ZB)]
    with z.named("Slip rails"):
        for y in (36.25, 37.15):
            z.loft(np.array([[(x, q, zz + 0.005) for x, zz in line(q)] for q in (y - 0.03, y + 0.03)]), "iron", col=False)


def floor(z, feet):
    keep = lambda f: [tuple(q) for q in f]
    xs = BX0 + (STAIR_N - 1) * STAIR_T
    ring = []
    for f in feet[:3]:
        ring += keep(f)
    ring += [(xs + 0.1, STAIR_Y[0] - HUB), (xs + 0.1, STAIR_Y[1] + HUB)]          # (the slip's foot lies further east than the stairs')
    for f in feet[3:]:
        ring += keep(f)
    out = []
    for q in ring:
        if not out or math.hypot(q[0] - out[-1][0], q[1] - out[-1][1]) > 1e-6:
            out.append(q)
    if math.hypot(out[0][0] - out[-1][0], out[0][1] - out[-1][1]) < 1e-6:
        out.pop()
    s = z.sheet(ZB)
    s.area(out, "conc_smooth")
    s.area(geo.rect(13.0, STAIR_Y[0] - HUB, xs + 0.1, STAIR_Y[1] + HUB), "conc_smooth")
    s.hole(pier_path().offset(-PIER_PROF[-1][0]))
    s.build()


# ---- west stairs --------------------------------------------------------------------------------

def stairs(z):
    ym = sum(STAIR_Y) / 2
    with z.spot("Basin Stairs", "stairs"):
        z.stairs((BX0, ym, ZP), (1, 0), STAIR_Y[1] - STAIR_Y[0], STAIR_N, STAIR_R, STAIR_T, "granite", nose_mat="steel_nosing")
    k = STAIR_R / STAIR_T
    xe = BX0 + (STAIR_N - 1) * STAIR_T + 0.2
    ze = ZP + 0.42 - (xe - BX0) * k
    # the low end is a nose, flush with the floor: it is rolled off, and what comes along the basin's west side meets no block
    top = [(9.0, ZP + 0.42), (BX0, ZP + 0.42), (xe, ze), (xe + 0.15, ze), (xe + 1.23, ZB)]
    prof = [(p[0] - BX0, p[1]) for p in top] + [(top[-1][0] - BX0, ZB - DEEP), (top[0][0] - BX0, ZB - DEEP)]
    for nm, y in (("Basin Hubba South", STAIR_Y[0] - HUB / 2), ("Basin Hubba North", STAIR_Y[1] + HUB / 2)):
        with z.spot(nm, "hubba"):
            z.extrude_profile(prof, (BX0, y, 0.0), (1, 0), HUB, "granite")


# ---- gate pier --------------------------------------------------------------------------------

PIER_PROF = geo.prof_quarter(1.4, 84.0, (PIER_H - 1.4 * (1 - math.cos(math.radians(84)))) / math.sin(math.radians(84)))


def pier_path():
    """Lip of the pier: a stadium, counter-clockwise (left is inside, the rising side)."""
    x, y = PIER_C
    r = PIER_W / 2
    a, b = x - PIER_L / 2 + r, x + PIER_L / 2 - r
    pts = [(a, y - r), (b, y - r)]
    e = geo.arc(b, y, r, -90, 90, 2.4)
    f = geo.arc(a, y, r, 90, 270, 2.4)
    P, M = [], []
    for q in e:
        P.append(q)
        M.append((np.array([b, y]) - q) / r)
    for q in f:
        P.append(q)
        M.append((np.array([a, y]) - q) / r)
    del pts
    return geo.Path(P[:-1] if np.linalg.norm(P[0] - P[-1]) < 1e-9 else P, M[:-1] if np.linalg.norm(P[0] - P[-1]) < 1e-9 else M, closed=True)


def pier(z):
    p = pier_path()
    with z.spot("Gate Pier", "quarter"):
        g = z.sweep(p, PIER_PROF, "conc_smooth", z0=ZB, lip=True)
        s = z.sheet(ZB + PIER_H)
        s.area(p.pts, "granite")
        s.build(noedge=True)
        n = len(p.pts)
        lip = np.column_stack([p.pts, np.full(n, ZB + PIER_H)])
        z.curve_edge(lip, +1, "coping", "granite", closed=True)


# ---- rim ------------------------------------------------------------------------------------

def hump(y):
    """Half width and slope angle of the pipe's back where it comes out of the deck at y."""
    a, f = PIPE_R + 0.05, 2.0
    c = ZP - (invert(y) + PIPE_R)
    x = math.sqrt((a + f) ** 2 - (c + f) ** 2)
    return a, f, c, x, math.asin(x / (a + f))


def invert(y):
    return ZB + (ZF - ZB) * float(geo.smooth01((26.0 - y) / 5.5))


HUMP_Y = np.linspace(Y_WALL, Y_HEAD, 14)


def deck(w, z, lips, kerb):
    s = z.sheet(ZP)
    s.area(geo.rect(6.5, 24, 47, 55), "conc_worn")
    s.area(geo.rect(10, 20, 44, 24), "conc_worn")
    s.area(geo.rect(44, 22, 47, 24), "conc_worn")
    s.area(geo.rect(6.5, 24, 10.0 - 0.8, 55), "brick_paving")
    # the stone of the rim, 0.8 m wide, follows the slip
    rim = [(q[0], q[1]) for q in Wall().slip(STAIR_Y[0] - HUB).p]
    s.area([(BX0, N_LO)] + [(BX0 - 0.8, N_LO), (BX0 - 0.8, STAIR_Y[0] - HUB / 2), (SLIP_X - 0.8, STAIR_Y[0] - HUB / 2)] + [(x - 0.8, y) for x, y in rim[:-1][::-1]] + rim + [(BX0, STAIR_Y[0] - HUB)], "granite")
    for q in kerb:
        s.area(q, "granite")
    for x0 in PIPES:
        left = [(x0 - hump(y)[3], y) for y in HUMP_Y]
        right = [(x0 + hump(y)[3], y) for y in HUMP_Y]
        s.hole(left + [(x0 - 1.9, Y_HEAD + 1e-3), (x0 - 1.9, Y_MOUTH), (x0 + 1.9, Y_MOUTH), (x0 + 1.9, Y_HEAD + 1e-3)] + right[::-1])
    from zones.plaza import POOL_RAMPS, pool_ramp                 # (plaza.py reads this file)
    for _, deg, a0, a1 in POOL_RAMPS:
        p, prof = pool_ramp(deg, a0, a1)
        s.hole(list(p.offset(-prof[-1][0])) + list(p.offset(0.3))[::-1])        # what of them lies on this side of x 6.5
    ring = [tuple(q) for q in lips[0]] + [(BX0, STAIR_Y[0] - HUB)] + [tuple(q) for l in lips[1:] for q in l]
    out = []
    for q in ring:
        if not out or math.hypot(q[0] - out[-1][0], q[1] - out[-1][1]) > 1e-6:
            out.append(q)
    s.hole(out)
    s.hole(geo.rect(BX0 - 0.35, STAIR_Y[0], BX0 + 0.01, STAIR_Y[1]))
    s.build()
