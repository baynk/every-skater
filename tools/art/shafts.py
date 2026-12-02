"""Sun maps of the closed rooms: for every ray of the (fixed) sun, how far it gets before it meets something solid and how much the
glass on the way leaves of it. The game marches through these to draw the shafts of light.
Writes work/art/out/shaft_<n>.bin (RG half: distance along the ray / range, glass) and shafts.json.
"""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import raster
from world import LEVEL, WORK

TEXEL = 0.024


def basis():
    d = np.array(json.load(open(os.path.join(WORK, "sky", "sky.json")))["dir"], float)
    u = np.cross([0, 1, 0], d)
    u /= np.linalg.norm(u)
    return d, u, np.cross(d, u)


def sunmap(box, tris, panes, pane_t, texel=TEXEL, reach=60.0):
    """box (2,3); tris (n,3,3) solid, panes (m,3,3) glass with transmission pane_t. Returns depth, glass, meta."""
    d, u, v = basis()
    lo, hi = np.asarray(box, float)
    c = np.array([[(lo, hi)[i][0], (lo, hi)[j][1], (lo, hi)[k][2]] for i in (0, 1) for j in (0, 1) for k in (0, 1)])
    a, b, t = c @ u, c @ v, -(c @ d)
    a0, b0 = a.min() - 0.1, b.min() - 0.1
    w, h = int(np.ceil((a.max() + 0.1 - a0) / texel)), int(np.ceil((b.max() + 0.1 - b0) / texel))
    t0, t1 = t.min() - reach, t.max() + 0.5

    def proj(x):
        return np.stack([(x @ u - a0) / texel, (x @ v - b0) / texel, (-(x @ d) - t0) / (t1 - t0)], -1)

    def near(p):
        mn, mx = p[..., :2].min(1), p[..., :2].max(1)
        return (mx[:, 0] > 0) & (mn[:, 0] < w) & (mx[:, 1] > 0) & (mn[:, 1] < h) & (p[..., 2].min(1) < 1)
    z = np.full((h, w), 1.0)
    p = proj(tris)
    raster.zbuffer(p[near(p)], h, w, z)
    g = np.ones((h, w))
    if len(panes):
        q = proj(panes)
        k = near(q)
        raster.through(q[k], np.asarray(pane_t, float)[k], h, w, z, g)
    return z, g, dict(w=w, h=h, u=u.tolist(), v=v.tolist(), d=d.tolist(), a0=a0, b0=b0, t0=t0, t1=t1, texel=texel, lo=lo.tolist(), hi=hi.tolist())


def pack(z, g, m):
    """What the game reads, with mipmaps: r the depth times g, g what the glass leaves of the sun, 0 where it never comes into the room. So a mean over an edge is the share
    of it that is lit, and the depth of that share alone."""
    d, u, v = np.array(m["d"]), np.array(m["u"]), np.array(m["v"])
    lo, hi = np.array(m["lo"]), np.array(m["hi"])
    A = m["a0"] + (np.arange(m["w"]) + 0.5) * m["texel"]
    B = m["b0"] + (np.arange(m["h"]) + 0.5) * m["texel"]
    # along -d from the plane through the origin: where it goes into the box
    first = np.full((m["h"], m["w"]), -1e9)
    for k in range(3):
        o = B[:, None] * v[k] + A[None, :] * u[k]
        if abs(d[k]) < 1e-9:
            continue
        a, b = (o - lo[k]) / d[k], (o - hi[k]) / d[k]
        first = np.maximum(first, np.minimum(a, b))
    at = m["t0"] + z * (m["t1"] - m["t0"])
    G = np.where(at > first + 0.9, g, 0.0)
    return np.stack([z * G, G], -1)


def build():
    g = np.load(os.path.join(WORK, "geo", "world.npz"))
    solid = [g["V"][g["T"]].astype(float)]
    f = np.load(os.path.join(WORK, "geo", "extra_windowframes.npz"))
    solid.append(f["V"][f["T"]])
    q = np.load(os.path.join(WORK, "geo", "extra_windowpanes.npz"))
    panes = q["V"][q["T"]]
    dirt = q["COL"][q["T"][:, 0], 0]
    trans = np.clip(0.80 - 0.55 * dirt, 0.15, 0.9)
    tris = np.vstack(solid)
    out = []
    rooms = [v for v in json.load(open(os.path.join(LEVEL, "meta.json"))).get("volumes", [])]
    for v in rooms:
        lo, hi = np.array(v["box"][0], float) - 0.35, np.array(v["box"][1], float) + 0.35
        if np.prod(hi - lo) < 600:
            continue
        z, gl, m = sunmap((lo, hi), tris, panes, trans)
        # is anything inside lit at all
        d, u, w_ = basis()
        rng = np.random.default_rng(0)
        P = rng.uniform(lo, hi, (40000, 3))
        ia = ((P @ np.array(m["u"]) - m["a0"]) / m["texel"]).astype(int).clip(0, m["w"] - 1)
        ib = ((P @ np.array(m["v"]) - m["b0"]) / m["texel"]).astype(int).clip(0, m["h"] - 1)
        t = (-(P @ d) - m["t0"]) / (m["t1"] - m["t0"])
        share = float((t < z[ib, ia] - 1e-3).mean())
        m["name"], m["lit"] = v["name"], share
        print(v["name"], m["w"], m["h"], "lit share %.3f" % share)
        if share < 0.004:
            continue
        n = len(out)
        pack(z, gl, m).astype(np.float16).tofile(os.path.join(WORK, "out", "shaft_%d.bin" % n))
        import cv2
        cv2.imwrite(os.path.join(WORK, "look", "shaft_%d.jpg" % n), (np.clip(gl, 0, 1) * np.clip(z * 1.0, 0, 1) * 255).astype(np.uint8))
        out.append(m)
    json.dump(out, open(os.path.join(WORK, "out", "shafts.json"), "w"), indent=1)


if __name__ == "__main__":
    build()
