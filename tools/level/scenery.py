"""Trees, lamps, roofs and other things that are looked at rather than ridden. Stand-ins for the art pass."""
import json
import math
import os
import random

import numpy as np

import geo
from kit import surf_of


def ico(sub=1):
    f = (1 + math.sqrt(5)) / 2
    v = [(-1, f, 0), (1, f, 0), (-1, -f, 0), (1, -f, 0), (0, -1, f), (0, 1, f), (0, -1, -f), (0, 1, -f), (f, 0, -1), (f, 0, 1), (-f, 0, -1), (-f, 0, 1)]
    t = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6),
         (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    v = [np.array(p, float) / np.linalg.norm(p) for p in v]
    for _ in range(sub):
        mid, t2 = {}, []

        def m(a, b):
            k = (min(a, b), max(a, b))
            if k not in mid:
                p = v[a] + v[b]
                v.append(p / np.linalg.norm(p))
                mid[k] = len(v) - 1
            return mid[k]
        for a, b, c in t:
            ab, bc, ca = m(a, b), m(b, c), m(c, a)
            t2 += [(a, ab, ca), (b, bc, ab), (c, ca, bc), (ab, bc, ca)]
        t = t2
    return np.array(v), np.array(t)


def blob(z, c, r, mat, rnd, sub=1):
    v, t = ico(sub)
    k = np.array([1 + 0.22 * (rnd.random() - 0.5) for _ in v])[:, None]
    p = np.asarray(c, float) + v * k * np.asarray(r, float)
    z.add_vis(p, t, np.stack([p[t][:, :, 0], p[t][:, :, 2]], -1), mat, 60.0)


TRUNK = None


def trunk(v, s, a):
    """Trunk and great boughs of the drawn tree about its foot: variant v (the second is the first in a mirror), size s, turned by a. Plan space."""
    global TRUNK
    if TRUNK is None:
        q = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "trunk.json")))
        TRUNK = np.array(q["V"], float), np.array(q["T"], int)
    V, T = TRUNK[0].copy(), TRUNK[1]
    if v == 1:
        V[:, 0] *= -1
        T = T[:, ::-1]
    c, n = math.cos(a), math.sin(a)
    V = s * np.stack([c * V[:, 0] + n * V[:, 2], V[:, 1], c * V[:, 2] - n * V[:, 0]], 1)            # as tools/art/foliage.py turns it
    return np.stack([V[:, 0], -V[:, 2], V[:, 1]], 1), T


def unburied(z, nv, nc, z0):
    """Takes away what lies wholly under the floor of the parts put down since there were nv (seen) and nc (solid): the lids of what stands in it."""
    for parts in (z.vis[nv:], z.col[nc:]):
        for p in parts:
            keep = (p["v"][:, 2][p["t"]] > z0 - 1e-4).any(1)
            if not keep.all():
                p["t"] = p["t"][keep]
                for k in ("uv", "tm", "ts", "n"):
                    if p.get(k) is not None:
                        p[k] = p[k][keep]


def tree(z, x, y, z0, v, s, a, crown="leaves"):
    """The plaza's lime number v, s times its size, turned by a, its foot 0.2 m under z0. Trunk and great boughs are solid as they are drawn
    (trunk.py); what is drawn here is a stand-in, meta.json's "trees" tells the art desk what stands there."""
    rnd = random.Random(int(round(1000 * a)))
    nv, nc = len(z.vis), len(z.col)
    z.world.meta.setdefault("trees", []).append({"pos": [round(float(q), 4) for q in (x, z0 - 0.2, -y)], "v": v, "s": s, "a": a})
    with z.named("Tree"):
        V, T = trunk(v, s, a)
        V = V + (x, y, z0 - 0.2)
        p = V[T]
        z.add_vis(V, T, np.stack([p[:, :, 0] + p[:, :, 1], p[:, :, 2]], -1), "bark", 60.0)
        z.add_col(V, T, surf_of("bark"), noedge=True)
        unburied(z, nv, nc, z0)
        top, h = V[V[:, 2] > V[:, 2].max() - 0.01].mean(0), 11.0 * s
        for i in range(6):
            q = i * 2 * math.pi / 6 + rnd.random()
            l = h * (0.22 + 0.16 * rnd.random())
            blob(z, (top[0] + math.cos(q) * l, top[1] + math.sin(q) * l, top[2] + h * (0.15 + 0.2 * rnd.random())), (h * 0.17, h * 0.17, h * 0.13), crown, rnd, 1)
        blob(z, (x, y, z0 + h * 0.85), (h * 0.2, h * 0.2, h * 0.16), crown, rnd, 1)


def lamp(z, x, y, z0, h=4.2):
    nv, nc = len(z.vis), len(z.col)
    with z.named("Lamp post"):
        z.tube([(x, y, z0 - 0.05), (x, y, z0 + 0.46)], 0.09, "iron", sides=16, col_sides=16)        # as thick as the art desk's lamp (test_kit Lamp)
        unburied(z, nv, nc, z0)
        z.tube([(x, y, z0 + 0.45), (x, y, z0 + h)], 0.055, "iron", sides=10, col_sides=8)
        z.prism(geo.obox(x, y, 0.30, 0.30), z0 + h, z0 + h + 0.42, "lamp_glass", col=False, bevel=0.02, bottom=True)
        z.prism(geo.obox(x, y, 0.40, 0.40), z0 + h + 0.42, z0 + h + 0.50, "iron", col=False, bevel=0.02, bottom=True)


def faces(z, v, polys, mat, crease=0.0):
    """Planar polygons (fans) for looks only; uv from the dominant plane of each."""
    v = np.asarray(v, float)
    t, uv = [], []
    for p in polys:
        a, b, c = v[p[0]], v[p[1]], v[p[2]]
        n = geo.unit(np.cross(b - a, c - a))
        u = geo.unit(b - a)
        w = np.cross(n, u)
        q = [((v[i] - a) @ u, (v[i] - a) @ w) for i in p]
        for k in range(1, len(p) - 1):
            t.append((p[0], p[k], p[k + 1]))
            uv.append((q[0], q[k], q[k + 1]))
    z.add_vis(v, t, uv, mat, crease)


def hip_roof(z, x0, y0, x1, y1, z0, h, over=0.5, mat="slate"):
    x0, y0, x1, y1 = x0 - over, y0 - over, x1 + over, y1 + over
    w = (y1 - y0) / 2
    ym = (y0 + y1) / 2
    v = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0 + w, ym, z0 + h), (x1 - w, ym, z0 + h)]
    faces(z, v, [(0, 1, 5, 4), (1, 2, 5), (2, 3, 4, 5), (3, 0, 4), (3, 2, 1, 0)], mat)
