#!/usr/bin/env python3
"""Joint positions from a retargeted clip, for clip_check.gd to compare with what Godot plays.

  .venv/bin/python -I tools/char/godot/export_clip.py CLIP.npz OUT.json
"""
import json, sys
import numpy as np
d = np.load(sys.argv[1]); hn = [str(x) for x in d["bones"]]
fr = np.linspace(0, len(d["t"]) - 1, 8).astype(int)
out = {"t": [float(d["t"][f]) for f in fr],
       "x": {b: [[float(p[0]), float(p[2]), float(-p[1])] for p in d["x"][fr, hn.index(b)]]
             for b in ("Hips", "Head", "LeftFoot", "RightFoot", "LeftHand", "RightHand", "LeftLowerArm", "RightToes", "LeftIndexDistal")}}
json.dump(out, open(sys.argv[2], "w"))
