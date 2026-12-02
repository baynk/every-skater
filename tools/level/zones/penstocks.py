"""Two riveted pipes from the basin to the hall: ridden inside, and over where their backs break the deck."""
import math

import numpy as np

import geo
from layout import *
from zones.basin import HUMP_Y, N_ARC, Y_HEAD, Y_MOUTH, Y_WALL, hump, invert

N_TOP = 41
Y_MORPH = 22.6
RC_END = 0.45
HEAD_H = 0.9                                             # of the headwall above the deck over the pipe
WING_FLAT, WING_IN, WING_OUT, WING_LOW = 1.75, 3.2, 4.6, 0.40        # its wings: level to here, low ends towards the nose and away from it, height there


def ring(x0, y):
    """Closed outline (x, z) of the pipe at y: a circle that becomes a flat-bottomed arch at the hall wall."""
    inv = invert(y)
    rc = PIPE_R - (PIPE_R - RC_END) * float(geo.smoother01((Y_MORPH - y) / (Y_MORPH - Y_WALL)))
    r = PIPE_R
    q = []
    f = r - rc
    a = np.radians(np.linspace(0, 90, N_ARC + 1))
    right = np.column_stack([f + rc * np.sin(a), inv + rc - rc * np.cos(a)])
    top = np.radians(np.linspace(0, 180, 2 * N_TOP + 1))
    up = np.column_stack([r * np.cos(top), inv + r + r * np.sin(top)])
    left = np.column_stack([-(f + rc * np.sin(a)), inv + rc - rc * np.cos(a)])[::-1]
    q = [(0.0, inv)] + [tuple(p) for p in right] + [tuple(p) for p in up] + [tuple(p) for p in left]
    return np.array([(x0 + p[0], p[1]) for p in q])


def opening(x0):
    """Outline of the hole in the hall wall: the pipe's end, without doubled points."""
    q = ring(x0, Y_WALL)
    out = [q[0]]
    for p in q[1:]:
        if np.linalg.norm(p - out[-1]) > 1e-6:
            out.append(p)
    return np.array(out)


def build(w):
    z = w.zone("penstocks", "Penstocks")
    ys = np.concatenate([[Y_MOUTH], np.linspace(26.0, Y_MORPH, 8), np.linspace(Y_MORPH, Y_WALL, 26)[1:]])
    for nm, x0 in (("West Penstock", PIPES[0]), ("East Penstock", PIPES[1])):
        with z.spot(nm, "pipe"):
            P = np.empty((len(ring(x0, 27.0)), len(ys), 3))
            for j, y in enumerate(ys):
                q = ring(x0, y)
                P[:, j, 0], P[:, j, 1], P[:, j, 2] = q[:, 0], y, q[:, 1]

            def hint(cen, x0=x0):
                h = np.zeros_like(cen)
                h[:, 0] = x0 - cen[:, 0]
                h[:, 2] = np.array([invert(y) for y in cen[:, 1]]) + PIPE_R - cen[:, 2]
                return h
            z.loft(P, "steel_rivet", hint, closed_u=True, v_len=ys[0] - ys)
        back(z, nm, x0)
        headwall(z, nm.split()[0] + " Headwall", x0)


def back(z, nm, x0):
    """The pipe's back above the deck, with a concrete fillet each side: a roll-over."""
    nf, nc = 21, 48
    P = np.empty((2 * (nf + 1) + nc - 1, len(HUMP_Y), 3))
    for j, y in enumerate(HUMP_Y):
        a, f, c, X, th = hump(y)
        b = np.linspace(0, th, nf + 1)
        left = np.column_stack([-X + f * np.sin(b), ZP + f - f * np.cos(b)])
        g = np.linspace(-th, th, nc + 1)[1:-1]
        top = np.column_stack([a * np.sin(g), ZP - c + a * np.cos(g)])
        q = np.vstack([left, top, np.column_stack([-left[::-1, 0], left[::-1, 1]])])
        P[:, j, 0], P[:, j, 1], P[:, j, 2] = x0 + q[:, 0], y, q[:, 1]
    with z.spot(nm.split()[0] + " Pipe Back", "bump"):
        z.loft(P, "steel_rivet", "up", seg_mats=["conc_worn"] * nf + ["steel_rivet"] * nc + ["conc_worn"] * nf)


def headwall(z, nm, x0):
    r = PIPE_R
    zc = invert(Y_MOUTH) + r
    side = 1.0 if x0 > sum(PIPES) / 2 else -1.0
    # level over the pipe and down to both sides, as a culvert's wing walls are: low enough at the ends to be hopped on to
    top = sorted((side * t, ZP + h) for t, h in ((-WING_IN, WING_LOW), (-WING_FLAT, HEAD_H), (WING_FLAT, HEAD_H), (WING_OUT, WING_LOW)))
    w0, w1 = top[0][0], top[-1][0]
    arc = [(-p[0], p[1]) for p in geo.arc(0.0, zc, r, 0, 180, n=2 * N_TOP)]          # from -r over the crown to +r
    with z.spot(nm, "ledge"):
        o = [(w0, ZP), (-r, ZP)] + arc + [(r, ZP), (w1, ZP)] + top[::-1]
        z.panel((x0, Y_MOUTH, 0), (-1, 0, 0), (0, 0, 1), [(-p[0], p[1]) for p in o], "granite_ashlar", noedge=False)
        r2 = r + 0.03
        zb = invert(Y_HEAD) + r
        a0 = math.degrees(math.asin((ZP - zb) / r2))
        arc2 = [(-p[0], p[1]) for p in geo.arc(0.0, zb, r2, a0, 180 - a0, n=24)]
        o = [(w0, ZP)] + arc2 + [(w1, ZP)] + top[::-1]
        z.panel((x0, Y_HEAD, 0), (1, 0, 0), (0, 0, 1), o, "granite_ashlar", noedge=False)
        for s, w, h in ((-1, w0, top[0][1]), (1, w1, top[-1][1])):
            z.panel((x0 + w, Y_HEAD if s > 0 else Y_MOUTH, 0), (0, s, 0), (0, 0, 1), [(0, ZP - DEEP), (Y_MOUTH - Y_HEAD, ZP - DEEP), (Y_MOUTH - Y_HEAD, h), (0, h)], "granite_ashlar", noedge=False)
        z.loft(np.array([[(x0 + x, y, q) for x, q in top] for y in (Y_HEAD, Y_MOUTH)]), "granite", ride=False, noedge=False, crease=1.0)
