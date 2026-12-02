"""What is under a pixel of one of the standard views: chart, slot, lightmap texel, masks.  .venv/bin/python tools/art/probe_px.py VIEWS.json NAME x y [x y ...] (1920x1080 pixels)"""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rays
from world import WORK


def main(views, name, *xy):
    v = json.load(open(views))
    v = v["views"] if isinstance(v, dict) and "views" in v else v
    q = next(x for x in v if x["name"].startswith(name))
    g = np.load(os.path.join(WORK, "geo", "world.npz"), allow_pickle=True)
    info = json.load(open(os.path.join(WORK, "geo", "world.json")))
    R = rays.Rays(g["V"].astype(float), g["T"])
    eye, at = np.array(q["pos"], float), np.array(q["look"], float)
    f = at - eye
    f /= np.linalg.norm(f)
    s = np.cross(f, (0, 1, 0))
    s /= np.linalg.norm(s)
    u = np.cross(s, f)
    k = np.tan(np.radians(q.get("fov", 75)) / 2)
    for x, y in zip(xy[::2], xy[1::2]):
        nx, ny = (float(x) / 1920 * 2 - 1) * k * 1920 / 1080, (1 - float(y) / 1080 * 2) * k
        d = f + s * nx + u * ny
        d /= np.linalg.norm(d)
        t, i = R.cast([eye], d)
        if i[0] < 0:
            print(x, y, "nothing")
            continue
        p = eye + d * t[0]
        tri = g["T"][i[0]]
        a, b, c = g["V"][tri].astype(float)
        w = np.linalg.lstsq(np.array([b - a, c - a]).T, p - a, rcond=None)[0]
        uv2 = g["UV2"][tri]
        st = uv2[0] + w[0] * (uv2[1] - uv2[0]) + w[1] * (uv2[2] - uv2[0])
        print(x, y, "hit %.2f m at" % t[0], np.round(p, 3), "slot", info["slots"][g["slot"][i[0]]], "tri", int(i[0]), "chart", int(g["chart"][i[0]]) if "chart" in g else "", "uv2", np.round(st, 5), "normal", np.round(R.N[i[0]], 2))


if __name__ == "__main__":
    main(*sys.argv[1:])
