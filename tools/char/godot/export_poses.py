#!/usr/bin/env python3
"""Write the test poses as local bone transforms for tools/char/godot/check.gd.

  .venv/bin/python -I tools/char/godot/export_poses.py PRESET GLB OUT.json
"""
import json, os, sys
import numpy as np
H = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "hero"); sys.path.insert(0, H)
import rigmath as R, engine_mesh as EM, meshutil as M
preset, glb, dst = sys.argv[1:4]
ROOT = os.path.abspath(os.path.join(H, "..", "..", ".."))
d = np.load(os.path.join(ROOT, "work/hero", preset, "rig_T.npz")); names = [str(n) for n in d["names"]]
RT = {n: d["RT"][i] for i, n in enumerate(names)}; XT = {n: d["XT"][i] for i, n in enumerate(names)}; J = {n: d["J"][i] for i, n in enumerate(names)}
g = EM.Glb(glb); C = EM.C
out = {}
for nm, p in (("rest", None), ("stance", R.STANCE), ("crouch", R.CROUCH), ("armsup", R.ARMSUP), ("idle", R.IDLE)):
    if p is None:
        Q = {n: (np.eye(3), XT[n]) for n in names}
    else:
        G = R.fk(J, p, 1, (0, 0, R.ground_root(J, p))); Q = {n: (G[n][0] @ RT[n].T, G[n][1]) for n in G}
    W = {}
    for b in g.joints:
        r, pa = g.rest[b], g.parent[b]
        if b in Q:
            m = np.eye(4); m[:3, :3] = C @ Q[b][0] @ C.T @ r[:3, :3]; m[:3, 3] = C @ Q[b][1]
        else:
            m = W[pa] @ np.linalg.inv(g.rest[pa]) @ r if pa in W else r.copy()
        W[b] = m
    loc = {}
    for b in g.joints:
        pa = g.parent[b]; L = np.linalg.inv(W[pa]) @ W[b] if pa in W else W[b]
        loc[b] = {"p": L[:3, 3].tolist(), "q": [float(x) for x in M.quat(L[:3, :3])]}
    mats = g.matrices(Q); w = R.drivers_q(J, RT, Q)
    # a few skinned points for the engine to match
    pts = {}
    for k in ("TshirtMesh", "TrousersMesh"):
        x, _ = g.skin(k, mats, w); pts[k] = {"min": (x @ C.T).min(0).tolist(), "max": (x @ C.T).max(0).tolist()}
    out[nm] = {"bones": loc, "weights": w, "bounds": pts}
json.dump(out, open(dst, "w")); print("wrote", dst)
