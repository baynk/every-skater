"""Faces that lie in a joint: the surfaces whose stones are cut across the block's own axis (materials.gd, panel_axis) take the place along that axis for
where the joints are, and on the end of a block that place is the same everywhere. Where it falls on a multiple of the stone's length the whole end is a joint
(critic, round 1, picture 144: an end face of 4 to 12 of 255 in daylight).
Counts the square metres of faces that the shader of the world paints as joint although they are faces, with the shader's own sums (panels() in
world.gdshaderinc), and names the biggest.
.venv/bin/python tools/art/joints.py [--out work/art/look/joints.json] [--views FILE.json]"""
import argparse
import json
import os
import re
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from world import ROOT, WORK


def slots():
    """slot -> (stone's length, joint's width) of the surfaces that are cut across the block's axis, as materials.gd says."""
    s = open(os.path.join(ROOT, "game", "src", "art", "materials.gd")).read()
    out = {}
    for m in re.finditer(r'^\t"(\w+)": \[(.*)\],?$', s, re.M):
        if '"panel_axis": true' not in m.group(2):
            continue
        size = float(re.search(r'"panel_size": Vector2\(([\d.]+)', m.group(2)).group(1))
        w = re.search(r'"joint_w": ([\d.]+)', m.group(2))
        out[m.group(1)] = (size, float(w.group(1)) if w else 0.006)
    return out


def across(shader=None):
    """What the shader does with a face that looks along the block's axis: how much of the joint is left for |n . axis| (None: all of it, as it was)."""
    s = open(shader or os.path.join(ROOT, "game", "art", "shaders", "world.gdshaderinc")).read()
    m = re.search(r"across = smoothstep\(([\d.]+), ([\d.]+), abs\(dot\(wnrm\.xz, caxis\)\)\)", s)
    return (float(m.group(1)), float(m.group(2))) if m else None


def painted(g, info, fade):
    """Per triangle: how much of it is painted as joint because it lies in one (0..1), and which triangles look along their block's axis."""
    V, T = g["V"].astype(float), g["T"]
    p = V[T]
    c = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    A = np.linalg.norm(c, axis=1) / 2
    N = g["N"][T].astype(float).mean(1)
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    b = g["COL"][T[:, 0], 2].astype(float)
    ang = (np.floor(b * 255.0 + 0.5) - 1.0) / 254.0 * np.pi
    ax = np.stack([np.cos(ang), np.sin(ang)], 1)
    along = np.abs((N[:, [0, 2]] * ax).sum(1))
    part = np.zeros(len(T))
    for s, (size, jw) in slots().items():
        if s not in info["slots"]:
            continue
        m = (g["slot"] == info["slots"].index(s)) & (b > 0.001)
        q = (p[:, :, [0, 2]] * ax[:, None, :]).sum(2) / size                  # the place along the axis at the three corners, in stones
        f = np.abs(q - np.round(q)) * size
        w = jw / 2
        j = 1.0 - np.clip((f - w) / max(w * 0.2, 1e-4), 0, 1)
        part = np.where(m & (along > 0.9), j.min(1), part)                    # all of the face in it
    if fade:
        x = np.clip((along - fade[0]) / (fade[1] - fade[0]), 0, 1)
        part = part * (1.0 - x * x * (3 - 2 * x))
    return part, A, N, along


def measure(shader=None):
    g = np.load(os.path.join(WORK, "geo", "world.npz"))
    info = json.load(open(os.path.join(WORK, "geo", "world.json")))
    part, A, N, along = painted(g, info, across(shader))
    return g, info, part, A, N


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--out")
    ap.add_argument("--views", help="write a camera before each of the biggest, for src/art/shots.gd")
    ap.add_argument("--shader")
    ap.add_argument("--plain", action="store_true", help="as the shader was")
    a = ap.parse_args()
    g, info, part, A, N = measure(a.shader)
    if a.plain:
        part, A, N, _ = painted(g, info, None)
    hit = part > 0.5
    print("faces that lie in a joint: %d triangles, %.2f m2" % (hit.sum(), A[hit].sum()))
    p = g["V"].astype(float)[g["T"]]
    rows = []
    k = np.flatnonzero(hit)
    key = np.stack([g["zone"][k], *np.round(p[k].mean(1) / 1.2).astype(int).T, *np.round(N[k] * 2).astype(int).T], 1)
    u, inv = np.unique(key, axis=0, return_inverse=True)
    inv = inv.reshape(-1)
    for j in range(len(u)):
        m = k[inv == j]
        rows.append(dict(m2=round(float(A[m].sum()), 3), zone=info["zones"][g["zone"][m[0]]], slot=info["slots"][g["slot"][m[0]]],
                         at=[round(float(x), 3) for x in (p[m].mean(1) * A[m][:, None]).sum(0) / A[m].sum()], n=[round(float(x), 2) for x in N[m].mean(0)]))
    rows.sort(key=lambda r: -r["m2"])
    for r in rows[:40]:
        print(r)
    if a.out:
        json.dump(dict(m2=float(A[hit].sum()), faces=rows), open(a.out, "w"), indent=1)
    if a.views:
        vs = []
        for i, r in enumerate(rows[:16]):
            c, n = np.array(r["at"]), np.array(r["n"])
            e = c + n * 1.6 + np.array([0.0, 0.45, 0.0]) + np.array([n[2], 0, -n[0]]) * 0.5
            vs.append(dict(name="j%02d_%s" % (i, r["zone"]), pos=[round(float(x), 3) for x in e], look=r["at"], fov=60))
        json.dump(vs, open(a.views, "w"), indent=1)
