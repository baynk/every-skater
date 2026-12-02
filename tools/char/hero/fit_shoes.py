#!/usr/bin/env python3
"""Place the scanned right shoe (and its mirror) on the body's feet.
  .venv/bin/python -I tools/char/hero/fit_shoes.py PRESET
Writes work/hero/<preset>/shoes_fit.npz (right shoe then left shoe) with UVs."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import numpy as np, trimesh
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
preset = sys.argv[1]; OUT = os.path.join(ROOT, "work/hero", preset)
SOLE = .022
m = trimesh.load(os.path.join(ROOT, "assets_src/characters/objaverse/shoe_ecco_inciprocal/shoe_ecco_inciprocal.glb"), force="mesh", process=False)
x = np.array(m.vertices); x = np.c_[x[:, 0], -x[:, 2], x[:, 1]]; f = np.array(m.faces); uv = np.array(m.visual.uv)
c = x[:, :2] - x[:, :2].mean(0); ax = np.linalg.svd(c, full_matrices=False)[2][0]
if ax[0] < 0:
    ax = -ax                                   # checked by eye: toe is at +axis (see work/hero/probe_shoe2.py)
w = np.array([-ax[1], ax[0]])                  # +w is the medial (arch) side on this right shoe
t = c @ ax; s = c @ w
# build in body space: toe towards -Y, medial of the right foot towards +X
p = np.c_[s, -(t - t.min()), x[:, 2] - x[:, 2].min()]
d = np.load(OUT + "/body.npz"); names = list(d["names"]); W = d["W"]; v = d["v"]
foot = W[:, names.index("RightFoot")] + W[:, names.index("RightToes")]
fv = v[foot > .6]
L = fv[:, 1].max() - fv[:, 1].min(); want = L + .034
k = want / (t.max() - t.min())
p *= [k * 1.05, k, k * 1.06]
mid = (fv[:, 0].max() + fv[:, 0].min()) / 2
p[:, 0] += mid - (p[:, 0].max() + p[:, 0].min()) / 2
p[:, 1] += fv[:, 1].max() + .015
R = p; Lf = p * [-1, 1, 1]
det = np.linalg.det(np.array([[w[0], w[1], 0], [-ax[0], -ax[1], 0], [0, 0, 1]]))
fr = f if det > 0 else f[:, ::-1]
V = np.r_[R, Lf]; F = np.r_[fr, fr[:, ::-1] + len(R)]
np.savez_compressed(OUT + "/shoes_fit.npz", v=V, f=F, uv=np.r_[uv, uv], nR=len(R))
print("foot length", round(L, 4), "shoe length", round(want, 4), "scale", round(k, 4), "det", round(det, 2), V.min(0).round(3), V.max(0).round(3))
