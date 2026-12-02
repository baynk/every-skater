"""Six frames of a retargeted clip on the hero, from a fixed camera.

  blender -b --factory-startup --python-exit-code 1 -P tools/char/hero/render_clip.py -- PRESET GLB CLIP.npz OUTPREFIX [--rel [--endheading]: --az counts from where the hips face] [--n 6] [--times 0,1.2,...] [--az 35] [--dist 4.6] [--samples 64]
"""
import os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); sys.path.insert(0, os.path.join(HERE, ".."))
import render_hero as RH, evalrig as E
a = sys.argv[sys.argv.index("--") + 1:]
preset, glb, clip, out = a[:4]
opt = lambda k, d: a[a.index(k) + 1] if k in a else d
st = RH.Stage(preset, glb, int(opt("--w", 640)), int(opt("--h", 640)), int(opt("--samples", 64)), float(opt("--sunaz", 20)))
d = np.load(clip); names = [str(n) for n in d["bones"]]; sn = [str(n) for n in d["shape_names"]]; F = len(d["t"])
times = [float(t) for t in opt("--times", "").split(",")] if "--times" in a else np.linspace(0, d["t"][-1], int(opt("--n", 6)))
hip = d["x"][:, names.index("Hips")]; head = d["x"][:, names.index("Head")]
c = np.array([(hip[:, 0].min() + hip[:, 0].max()) / 2, (hip[:, 1].min() + hip[:, 1].max()) / 2, float(opt("--zc", .85))])
fwd = d["Q"][-1 if "--endheading" in a else 0, names.index("Hips")] @ np.array([0, -1.0, 0]); head_az = np.degrees(np.arctan2(fwd[0], -fwd[1])) if "--rel" in a else 0.0
for k, t in enumerate(times):
    f = int(np.clip(round(t * float(d["fps"])), 0, F - 1))
    st.set({n: (d["Q"][f, i], d["x"][f, i]) for i, n in enumerate(names)}, {s: float(d["shapes"][f, i]) for i, s in enumerate(sn)})
    E.orbit(tuple(c), float(opt("--dist", 4.6)), head_az + float(opt("--az", 35)), float(opt("--camz", 1.35)), 50)
    E.render(f"{out}_{k}.png"); print("frame", k, "t", round(float(d["t"][f]), 2), flush=True)
