"""What a skateboard keeps off the ground right under it: the sum of the shader (world.gdshaderinc: board_shade) against the truth (rays over the half of the sky, a deck with its kicks, trucks and wheels).
.venv/bin/python tools/art/under_board.py [height]      a table along and across, and the error of both the old sum and the new one"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

HALF, ACROSS, AXLE, WHEEL_V = 0.405, 0.103, 0.19, 0.0865


def truth(height=0.0, step=0.015, rays=384, lu=0.60, lv=0.27):
    """(u along, v across, share kept off) on a grid of the ground; height: how far the wheels are over it."""
    import traces
    from meshkit import Mesh
    from rays import Rays
    m = Mesh()
    traces.board(m, (0, 0, 0), (1, 0, 0), (0, 1, 0), "a", None)
    a = m.arrays()
    V = a["V"].copy()
    V[:, 1] += height - V[:, 1].min()
    R = Rays(V, a["T"])
    u, v = np.meshgrid(np.arange(0, lu, step), np.arange(0, lv, step), indexing="ij")
    P = np.column_stack([u.ravel(), np.full(u.size, 0.0008), v.ravel()])
    k = np.arange(rays) + 0.5
    r, t = np.sqrt(k / rays), np.pi * (1 + 5 ** 0.5) * k
    D = np.column_stack([r * np.cos(t), np.sqrt(1 - r * r), r * np.sin(t)])
    hit = np.zeros(len(P))
    for d in D:
        _, i = R.cast(P, np.tile(d, (len(P), 1)), 2.0)
        hit += i >= 0
    return u, v, (hit / rays).reshape(u.shape)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def corner(a, b):
    """The share of the light a rectangle keeps off that begins right over a point and goes a and b of its height far (a parallel one: the closed form)."""
    s, t = 1 / np.sqrt(1 + a * a), 1 / np.sqrt(1 + b * b)
    return (a * s * np.arctan(b * s) + b * t * np.arctan(a * t)) / (2 * np.pi)


def plate(u, v, h, hu, hv):
    """What a plate of half sizes hu, hv at the height h keeps off a place u along and v across from under its middle."""
    h = np.maximum(h, 0.004)
    c = lambda x, y: np.sign(x) * np.sign(y) * corner(np.abs(x) / h, np.abs(y) / h)
    return c(hu - u, hv - v) + c(hu + u, hv - v) + c(hu - u, hv + v) + c(hu + u, hv + v)


def new(u, v, h):
    """The shader's: h from the ground to the deck's middle (0.082 when it rolls). The deck as a plate (its nose and tail, that go up, shorten it), trucks and wheels where they stand."""
    dark = plate(u, v, h - 0.004, 0.372, 0.101)
    low = np.exp(-np.maximum(h - 0.083, 0) / 0.030)
    du = u - AXLE
    q = (du / 0.045) ** 2 + (np.maximum(v - 0.060, 0) / 0.028) ** 2
    dark = 1 - (1 - dark) * (1 - 0.32 * low * np.exp(-q))               # truck and wheels, near by
    k = (du / 0.016) ** 2 + (np.maximum(np.abs(v - WHEEL_V) - 0.008, 0) / 0.010) ** 2
    return 1 - (1 - dark) * (1 - 0.97 * low * np.exp(-k))               # where a wheel stands


def old(u, v, h):
    w = 0.014 + 0.50 * h
    half = 0.30 + 0.085 * 0.6
    over = (1 - smooth(half - w, half + w, u)) * (1 - smooth(0.100 - w, 0.100 + w, v))
    dark = 0.84 * over * np.exp(-2.0 * h) * min(1.0, 0.10 / max(w - 0.02, 0.06) + 0.25)
    low = 1 - smooth(0.085, 0.16, h)
    k = ((np.abs(u - half * 0.52)) / 0.042) ** 2 + (np.abs(v - 0.082) / 0.036) ** 2
    return 1 - (1 - dark) * (1 - 0.72 * low * np.exp(-k))


if __name__ == "__main__":
    for height in ([float(sys.argv[1])] if len(sys.argv) > 1 else [0.0, 0.06, 0.15, 0.30]):
        u, v, t = truth(height)
        h = 0.082 + height
        print("wheels %.2f m over the ground: rms error old %.3f new %.3f; truth at the middle %.2f, under a wheel %.2f, under the tail %.2f, 5 cm beside %.2f" % (height, np.sqrt(((old(u, v, h) - t) ** 2).mean()), np.sqrt(((new(u, v, h) - t) ** 2).mean()),
              t[0, 0], t[int(AXLE / 0.015), int(WHEEL_V / 0.015)], t[int(0.37 / 0.015), 0], t[0, int(0.15 / 0.015)]))
        for j in (0, 5, 7, 10):
            print("   v %.3f  truth " % v[0, j] + " ".join("%4.2f" % x for x in t[::3, j]))
            print("            new   " + " ".join("%4.2f" % x for x in new(u, v, h)[::3, j]))
