#!/usr/bin/env python3
"""Cloth solver sanity checks.  .venv/bin/python -I tools/char/tests/test_cloth.py"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "hero"))
import numpy as np
import cloth as C
bad = 0


def check(ok, msg):
    global bad
    print(("ok   " if ok else "FAIL ") + msg); bad += not ok


sq = [("a", [[0, 0], [.6, 0]]), ("b", [[.6, 0], [.6, .6]]), ("c", [[.6, .6], [0, .6]]), ("d", [[0, .6], [0, 0]])]
g = C.Garment([C.Panel("p", sq)], []).build(.02)
area = .5 * np.abs(np.cross(g.uv[g.tri[:, 1]] - g.uv[g.tri[:, 0]], g.uv[g.tri[:, 2]] - g.uv[g.tri[:, 0]])).sum()
check(abs(area - .36) < 1e-6, f"triangulation fills the panel: {area:.5f} m2")
x = np.c_[g.uv, np.zeros(len(g.uv)) + 1.0]
fab = dict(rho=.4, k=1500, b=6e-5, thick=.004)
s = C.Sim(g, x, fab, welded=True)
top = np.where(g.uv[:, 1] > .599)[0]; s.w[top] = 0
far = np.array([[9., 9, 9]]); nn = np.array([[0., 0, 1]])
for i in range(150):
    s.frame(far, far, nn, nsub=20)
check(np.isfinite(s.x).all(), "hanging sheet stays finite")
st = s.strain(); check(st[2] < .03, f"denim stretches < 3% under its own weight (99th pct {st[2]:.3f})")
check(abs(s.x[:, 2].min() - .4) < .03, f"hangs to its full length: lowest z {s.x[:,2].min():.3f} (expect about 0.40)")
# drop on a sphere: must not go through
g2 = C.Garment([C.Panel("p", sq)], []).build(.015)
x = np.c_[g2.uv - .3, np.zeros(len(g2.uv)) + .26]
u = np.random.default_rng(0).normal(size=(20000, 3)); nrm = u / np.linalg.norm(u, axis=1, keepdims=True); ball = nrm * .2
s = C.Sim(g2, x, dict(rho=.18, k=120, b=6e-6, thick=.004), welded=True)
for i in range(120):
    s.frame(ball, ball, nrm, nsub=12)
r = np.linalg.norm(s.x, axis=1)
check(r.min() > .2, f"cloth stays outside the ball: closest {r.min():.4f} m (radius 0.2)")
check(s.x[:, 2].min() < .12, "corners fall past the ball")
# sewing two squares along one edge, then weld
g3 = C.Garment([C.Panel("p", sq), C.Panel("q", sq)], [(("p", "b"), ("q", "b"), False)]).build(.03)
x = np.c_[g3.uv, np.zeros(len(g3.uv))]; x[g3.pid == 1, 2] = .2
s = C.Sim(g3, x, fab, welded=False)
d0 = np.linalg.norm(x[g3.sew[:, 0]] - x[g3.sew[:, 1]], axis=1)
for i in range(80):
    s.frame(far, far, nn, nsub=12, gravity=0, sew_rest=d0 * max(0, 1 - i / 50), drag=4)
gap = np.linalg.norm(s.x[g3.sew[:, 0]] - s.x[g3.sew[:, 1]], axis=1).max()
check(gap < .002, f"sewing closes the seam: widest gap {gap*1000:.2f} mm")
check(g3.nw == len(g3.uv) - len(g3.sew), "welding merges each sewn pair")
sys.exit(1 if bad else 0)
