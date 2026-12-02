"""South and east side of the channel in one piece: outfall bowl, levee bank with two drain hips, landing stage, levee path."""
import math

import numpy as np

import geo
from layout import *

H = ZL - ZC
R_OUT = 2.7
O = geo.prof_quarter(R_OUT, 84.0, (H - R_OUT * (1 - math.cos(math.radians(84)))) / math.sin(math.radians(84)))
TURN = geo.Blend(H, geo.quarter_pieces(R_OUT, 84.0, h=H), geo.bank_pieces(H, 34.0, 2.0, 1.2))          # outfall -> levee bank
BANK = geo.Blend(H, geo.bank_pieces(H, 34.0, 2.0, 1.2), geo.bank_pieces(H, 48.0, 1.6, 1.0), top_step=2.0)   # levee bank <-> drain
HIP = (60.0, OUT_LIP_Y)
R_SE = 7.0
DRAINS = [("East Drain", 29.0), ("West Drain", -16.0)]
DRAIN_FLAT, DRAIN_RUN = 1.6, 4.4
XM0, XM1 = 52.9, 43.0                # outfall becomes levee bank between these
X_END = X_W
COPING_E, FLARE = X_E - 2.0, 0.25    # the coping ends before the boundary wall
PARAPET_END = 7.0                    # and the river parapet well before both
# at the west end, below the fish ladder, the bank becomes a stage to land boats at: a quarter low enough to leave, a deck, the rest of the bank
STAGE_X0, STAGE_X1 = -34.0, -41.0
STAGE_H, STAGE_R, STAGE_DECK = 1.3, 1.5, 1.3
STAGE_DEG = math.degrees(math.acos(1 - STAGE_H / STAGE_R))
_T = math.radians(34.0)
STAGE_A = geo.Blend(STAGE_H, geo.bank_pieces(STAGE_H, 34.0, 2.0, 0.0), geo.quarter_pieces(STAGE_R, STAGE_DEG), step=1.5, top_step=None, dmax=0.6)
STAGE_B = geo.Blend(H - STAGE_H, [((H - STAGE_H - 1.2 * (1 - math.cos(_T))) / math.sin(_T), 34.0, 34.0), (1.2 * _T, 34.0, 0.0)], geo.bank_pieces(H - STAGE_H, 34.0, 1.2, 1.2), step=2.2, top_step=None, dmax=0.8)
STAGE_LIP = STAGE_A.n - 1            # row of its profile that is the lip; the next one is the back of the deck
STAGE_END = X_W + 2.0                # the coping ends before the boundary wall
STAGE_COPING = 60.0


def stage_prof(u, more=0.0):
    """Foot to crest, from the levee bank (u 0) to the stage (u 1); more: how much deeper its deck is than that. The bank behind the
    deck gets its round foot before the deck is wide enough to be ridden."""
    k, r = float(geo.smooth01(u)), float(geo.smooth01(min(1.0, 2.0 * u)))
    a, b = STAGE_A.prof((1 - k, k)), STAGE_B.prof((1 - r, r))
    p = np.vstack([a, b + (a[-1, 0] + STAGE_DECK * k + more, STAGE_H)])
    p[-1, 1] = H
    return p


def drain_k(x):
    k = 0.0
    for _, x0 in DRAINS:
        k = max(k, float(1 - geo.smooth01((abs(x - x0) - DRAIN_FLAT) / DRAIN_RUN)))
    return k


def label(p):
    x, y = p
    if y > OUT_LIP_Y - 1e-6 and x > 60.7:
        return "Outfall North Wall", "quarter"
    if y > OUT_LIP_Y - 0.7:
        return "Outfall Hip", "hip"
    if x > 59.99:
        return "Outfall East Wall", "quarter"
    if x > XM0 + 1e-6:
        return "Outfall Corner", "quarter"
    for nm, x0 in DRAINS:
        if x0 - 5.6 < x <= x0 + 5.6:
            return nm, "hip"
    if x > 43.0:
        return "Outfall South Wall", "quarter"
    edges = [43.0, 34.6, 23.4, 13.0, 1.0, -10.4, -21.6, STAGE_X0]
    names = ["One", None, "Two", "Three", "Four", None, "Five"]
    for a, b, n in zip(edges[:-1], edges[1:], names):
        if b < x <= a and n:
            return "Levee Bank " + n, "bank"
    return "Landing Stage", "quarter"


def pieces():
    """Four walls that follow one another: [(path, profiles)]; a decimetre between them is left for the strips."""
    # past its coping the lip bends away a little: who rolls off the end straight on comes down on the deck beside it, not on the lip
    a = geo.path([(X_E, OUT_LIP_Y + FLARE), (COPING_E, OUT_LIP_Y, 8.0), (HIP[0], HIP[1], 0.6), (60.0, EMB_CREST, R_SE), (XM0 + 0.1, EMB_CREST)])
    a.m[0] = (0.0, -1.0)                                                    # it ends square against the boundary wall
    xs = geo.stations(XM0, XM1, 84.0, 2.6)
    b = geo.path([(x, EMB_CREST) for x in xs])
    pb = np.array([TURN.prof((1 - k, k)) for k in geo.smooth01((XM0 - b.pts[:, 0]) / (XM0 - XM1))])
    xs = [XM1 - 0.1]
    marks = sorted([x0 + s * d for _, x0 in DRAINS for s in (-1, 1) for d in (DRAIN_FLAT, DRAIN_FLAT + DRAIN_RUN)] + [STAGE_X0], reverse=True)
    for m in marks:
        mid = 0.5 * (xs[-1] + m)
        turning = any(DRAIN_FLAT < abs(mid - x0) < DRAIN_FLAT + DRAIN_RUN for _, x0 in DRAINS)
        if turning:
            xs += list(geo.stations(xs[-1], m, 14.0, 1.9, plan_step=3.0, dmax=0.2)[1:])
        else:
            n = max(1, math.ceil(abs(xs[-1] - m) / 1.6))
            xs += list(np.linspace(xs[-1], m, n + 1)[1:])
    c = geo.path([(x, EMB_CREST) for x in xs])
    pc = np.array([BANK.prof((1 - k, k)) for k in (drain_k(x) for x in c.pts[:, 0])])
    x0 = STAGE_X0 - 0.1
    wider = float(stage_prof(1.0)[-1, 0] - stage_prof(0.0)[-1, 0]) + STAGE_DECK
    xs = list(geo.stations(x0, STAGE_X1, STAGE_DEG - 34.0, wider, step=1.6, plan_step=2.4, dmax=0.15))
    xs += list(np.linspace(STAGE_X1, STAGE_END, 5)[1:]) + list(geo.stations(STAGE_END, X_END, 0.0, FLARE, plan_step=2.4, dmax=0.5)[1:])
    d = geo.path([(x, EMB_CREST) for x in xs])
    pd = np.array([stage_prof(min(1.0, (x0 - x) / (x0 - STAGE_X1)), FLARE * float(geo.smooth01((STAGE_END - x) / (STAGE_END - X_END)))) for x in d.pts[:, 0]])
    return [(a, np.repeat(O[None], len(a.pts), 0)), (b, pb), (c, pc), (d, pd)]


def line(P):
    """Without doubled points."""
    return np.array([p for i, p in enumerate(P) if i == 0 or np.linalg.norm(p - P[i - 1]) > 1e-6])


_cache = []


def lines():
    """[(path, profiles)], lip line, foot line."""
    if not _cache:
        pp = pieces()
        lip = np.vstack([p.pts for p, _ in pp])
        foot = np.vstack([p.pts - p.m * f[:, -1, :1] for p, f in pp])
        _cache.extend([pp, lip, foot])
    return _cache


def build(w):
    z = w.zone("outfall", "Outfall and levee")
    pp, lip, foot = lines()
    prev, at, run = None, 0.0, []
    for path, prof in pp:
        n = len(path.pts)
        names = [label(0.5 * (path.pts[j - 1] + path.pts[j])) for j in range(1, n)]
        mats = ["conc_smooth" if path.pts[j][0] > 46.0 or path.pts[j][1] > EMB_CREST + 0.01 else "conc_worn" for j in range(1, n)]
        kw = dict(jmats=geo.runs(mats))
        if path is pp[-1][0]:
            k, r = STAGE_LIP, prof.shape[1]
            kw = dict(seg_mats=["conc_smooth"] * k + ["granite"] + ["conc_worn"] * (r - k - 2))
        g = z.sweep(path, prof, "conc_smooth", z0=ZC, lip=True, parts=geo.runs(names), v0=at, **kw)
        at += path.L
        if prev is not None:
            nm = label(0.5 * (prev.lip[-1, :2] + g.lip[0, :2]))
            with z.spot(*nm):
                z.zip_strip(line(prev.end), line(g.start), mats[0], v0=at)
            run.append([nm])
        at += 0.1
        prev = g
        run.append((g.lip, path.m, geo.lip_angles(prof), names))
    full = [q for q in run if isinstance(q, tuple)]
    names = []
    for q in run:
        names += q if isinstance(q, list) else q[3]
    edge = np.vstack([q[0] for q in full])
    ang = np.concatenate([q[2] for q in full])
    z.coping_run(edge, np.vstack([q[1] for q in full]), np.where(edge[:, 0] > COPING_E + 1e-6, 0.0, ang), names)
    stage_coping(z, g, *pp[-1])
    levee(z, lip)
    with z.spot("Gauge House", "pad"):           # footing of the old gauge house, at the end of the river parapet
        z.pad(geo.rect(62.4, -30.5, 65.0, -26.5), ZL, 0.18, "granite", "conc_worn", w=0.20)


def stage_coping(z, g, path, prof):
    lip = g.P[STAGE_LIP]
    ang = geo.lip_angles(prof[:, :STAGE_LIP + 1])
    ang = np.where(path.pts[:, 0] < STAGE_END - 1e-6, 0.0, ang)
    t = np.gradient(lip[:, :2], axis=0)
    m = np.column_stack([-t[:, 1], t[:, 0]]) / np.linalg.norm(t, axis=1)[:, None]        # left of the way along it: the deck
    z.coping_run(lip, m, ang, [("Landing Stage", "quarter")] * (len(lip) - 1), min_ang=STAGE_COPING)


def levee(z, lip):
    s = z.sheet(ZL)
    ring = [tuple(q) for q in lip] + [(X_END, LEVEE_S), (X_E, LEVEE_S)]
    s.area(ring, "conc_worn")
    s.area([(X_END, LEVEE_S + 0.4), (X_END, LEVEE_S + 1.2), (X_E, LEVEE_S + 1.2), (X_E, LEVEE_S + 0.4)], "granite")
    s.build()
    n = 6
    xs = np.linspace(X_END, X_E, n + 1)
    xs[0], xs[-1] = X_END + PARAPET_END, X_E - PARAPET_END
    for i in range(n):
        with z.spot("River Parapet %d" % (n - i), "ledge"):
            z.box(xs[i], LEVEE_S, xs[i + 1], LEVEE_S + 0.4, ZL - 0.1, ZL + 0.5, "granite", corner_r=0.0)
    with z.named("River coping"):                            # pitched for the last metres before the walls of the world
        for a, b in ((X_END, xs[0]), (xs[-1], X_E)):
            z.saddleback((a, LEVEE_S + 0.2), (b, LEVEE_S + 0.2), 0.4, ZL - 0.1, ZL + 0.5, "granite")
    with z.named("River wall"):
        z.wall_strip([(X_END, LEVEE_S), (X_E, LEVEE_S)], ZBED - 0.2, ZL - 0.1, "granite_ashlar", out=(0, -1), noedge=True)
