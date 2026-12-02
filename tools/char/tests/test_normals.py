#!/usr/bin/env python3
"""Do the shading normals the engine will compute (bind normal + shape deltas, then skinned) agree with the posed cloth surface?

  .venv/bin/python -I tools/char/tests/test_normals.py [hero]

Passes if, in every pose, at most 1 % of visible cloth vertices are more than 60 degrees off.
"""
import os, sys
import numpy as np
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
H = os.path.join(ROOT, "tools/char/hero"); sys.path.insert(0, H)
import rigmath as R, meshutil as M
preset = sys.argv[1] if len(sys.argv) > 1 else "hero"
D = np.load(os.path.join(ROOT, "work/hero", preset, "parts.npz")); T = np.load(os.path.join(ROOT, "work/hero", preset, "rig_T.npz"))
names = [str(b) for b in D["bones"]][:-3]; J = {n: D["J"][i] for i, n in enumerate(names)}
GB = {n: (D["GB_R"][i], D["GB_x"][i]) for i, n in enumerate(names)}; RT = {n: T["RT"][i] for i, n in enumerate(names)}
fail = 0
for nm, pose in (("T pose", None), ("bind", R.BIND), ("half crouch", R.blend(R.BIND, R.CROUCH, .4)), ("stance", R.STANCE), ("crouch", R.CROUCH), ("arms up", R.ARMSUP), ("idle", R.IDLE),
                 ("stance, arms up", {**R.STANCE, **{k: R.ARMSUP[k] for k in R.ARMSUP if "Arm" in k or "Shoulder" in k}})):
    sh = R.drivers(J, RT, pose)
    G = {n: (RT[n], T["XT"][i]) for i, n in enumerate(names)} if pose is None else R.fk(J, pose, 1, (0, 0, R.ground_root(J, pose)))
    A = np.array([G[n][0] @ GB[n][0].T for n in names]); t = np.array([G[n][1] - a @ GB[n][1] for a, n in zip(A, names)])
    for part in ("tshirt", "trousers"):
        v, n = D[part + "_v"].copy(), D[part + "_n"].copy()
        for k in D.files:
            if k.startswith(part + "_m_"):
                v = v + sh.get(k[len(part) + 3:], 0) * D[k]
            elif k.startswith(part + "_mn_"):
                n = n + sh.get(k[len(part) + 4:], 0) * D[k]
        W = D[part + "_W"][:, :len(names)]; B = np.einsum("vb,bij->vij", W, A)
        p = np.einsum("vij,vj->vi", B, v) + W @ t; nn = np.einsum("vij,vj->vi", B, n); nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
        ok = D[part + "_lip"] < .5; f = D[part + "_f"]; f = f[ok[f].all(1)]
        weld = M.weld_by_pos(D[part + "_v"]); weld[~ok] += weld.max() + 1; gn = M.normals(p, f, weld)
        a = np.degrees(np.arccos(np.clip((nn * gn).sum(1)[ok], -1, 1))); pc = 100 * (a > 60).mean(); fail += pc > 1
        print("ok   " if pc <= 1 else "FAIL ", f"{nm:16s} {part:9s} mean {a.mean():.1f} p95 {np.percentile(a, 95):.0f} deg; over 60: {pc:.2f} %")
print("failed", fail)
sys.exit(int(fail > 0))
