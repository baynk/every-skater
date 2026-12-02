#!/usr/bin/env python3
"""Pick a few frames of real motion (retargeted CMU clips) as poses the clothes are fitted in. Writes real_poses.json beside this file.

  .venv/bin/python -I tools/char/hero/real_poses.py

The frames are not the ones tests/test_layers.py checks. The JSON is kept with the code so that a build does not need the clips.
"""
import json, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import rigmath as R
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
d = np.load(os.path.join(ROOT, "work/hero/hero/rig_T.npz")); RT = {str(n): d["RT"][i] for i, n in enumerate(d["names"])}
BODY = [b for b in R.ORDER if not any(f in b for f in ("Thumb", "Index", "Middle", "Ring", "Little", "Toes"))]
out = {}
for nm, clip, t in (("idle_a", "139_02", 1.0), ("idle_b", "139_02", 5.0), ("idle_c", "137_28", 1.0), ("idle_d", "140_06", 1.0), ("wait", "137_28", 15.0), ("lean", "140_06", 12.0), ("sit", "140_08", 3.3), ("rise", "140_08", 5.8)):
    c = np.load(os.path.join(ROOT, "work/hero/clips", clip + ".npz")); nb = [str(b) for b in c["bones"]]; i = int(np.abs(c["t"] - t).argmin())
    G = {b: c["Q"][i, nb.index(b)] @ RT[b] for b in BODY}
    h = G["Hips"] @ np.array([0, -1.0, 0]); Z = R.rot((0, 0, 1), np.degrees(np.arctan2(h[0], -h[1])) * -1)          # face -Y: heading does not matter to cloth
    G = {b: Z @ g for b, g in G.items()}
    pose = {b: (g if R.PARENT[b] is None else G[R.PARENT[b]].T @ g) for b, g in G.items()}
    out[nm] = {"clip": clip, "t": t, "bones": {b: [round(float(v), 5) for v in r.ravel()] for b, r in pose.items() if np.abs(r - np.eye(3)).max() > 1e-4}}
    chk = G["Hips"] @ np.array([0, -1.0, 0]); print(nm, clip, t, "facing", chk.round(2))
json.dump(out, open(os.path.join(HERE, "real_poses.json"), "w"), indent=0)
