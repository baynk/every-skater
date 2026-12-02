"""The channel's north-west corner: a big transition that becomes the brick bank below the forecourt."""
import math

import numpy as np

import geo
from kit import COPING_ANG
from layout import *
from zones.fishladder import RW_FOOT

H = ZF - ZC
QUARTER = geo.prof_quarter(ELBOW_QR, 84.0)
BLEND = geo.Blend(H, geo.quarter_pieces(ELBOW_QR, 84.0), geo.bank_pieces(H, 30.0, 2.0, 1.5))


def pieces():
    """The quarter (path, profile) and the wall that turns into the bank (path, profiles, share of bank)."""
    p = elbow_path()
    n = int(np.flatnonzero(np.abs(p.pts[:, 0] - ELBOW_X0) < 1e-4)[0])
    a = geo.Path(p.pts[:n], p.m[:n])
    b = geo.Path(p.pts[n:], p.m[n:])
    k = geo.smooth01((b.pts[:, 0] - ELBOW_X0) / (ELBOW_X1 - ELBOW_X0))
    return a, b, np.array([BLEND.prof((1 - q, q)) for q in k]), k


def build(w):
    z = w.zone("elbow", "The Elbow")
    a, b, prof, k = pieces()
    x = b.pts[:, 0]
    j = lambda xx: int(np.flatnonzero(x >= xx - 1e-6)[0])
    with z.spot("The Elbow", "quarter"):
        g = z.sweep(a, QUARTER, "conc_smooth", z0=ZC, lip=True)
        z.sweep_cap(g, a, 0, ZC, 1.0, "conc_wall", True)
    parts = [(j(-25.0), "The Elbow", "quarter"), (j(-15.0), "Forecourt Bank West", "bank"), (len(x) - 1, "Forecourt Bank East", "bank")]
    h = z.sweep(b, prof, "conc_smooth", z0=ZC, lip=True, parts=parts, jmats=[(j(-25.0), "conc_smooth"), (len(x) - 1, "brick_bank")], v0=a.L + 0.1)
    with z.spot("The Elbow", "quarter"):
        z.zip_strip(g.end, h.start, "conc_smooth", v0=a.L)
    last = int(np.flatnonzero([BLEND.lip_angle((1 - q, q)) > COPING_ANG for q in k])[-1])
    with z.spot("The Elbow", "quarter"):
        z.coping(np.vstack([g.lip, h.lip[:last + 1]]), np.vstack([a.m, b.m[:last + 1]]))
    with z.spot("Elbow Deck", "ledge"):
        s = z.sheet(ZF)
        s.area(geo.rect(FW_X0, ELBOW_END, FW_X1, RW_FOOT), "conc_slab")
        s.build()


def foot():
    """Plan line of the foot from the apron to the wing wall."""
    a, b, prof, k = pieces()
    return np.vstack([a.pts - a.m * QUARTER[-1][0], b.pts - b.m * prof[:, -1, :1]])
