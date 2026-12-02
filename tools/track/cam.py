#!/usr/bin/env python3
"""Gravity direction and focal length per frame from GeoCalib (code Apache-2.0, weights CC BY 4.0).

  cam.py NAME [NAME ...]      writes work/track/seg/NAME/cam.json
"""
import os
import sys
import time
os.environ["PYTORCH_ENABLE_MPS_FALLBACK"] = "1"
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import torch
import segio
from segs import SEGS

W = os.path.join(segio.ROOT, "work", "models", "geocalib")


def main(names):
    from geocalib import GeoCalib
    torch.set_num_threads(3)
    models = {}
    for name in names:
        out = segio.d(name, "cam.json")
        if os.path.exists(out):
            continue
        s = SEGS[name]
        ns = segio.cache_frames(name)
        if s["cam"] == "static":
            pick = [ns[i] for i in np.unique(np.linspace(0, len(ns) - 1, 5).astype(int))]
        elif s["cam"] == "still":
            pick = ns
        else:
            pick = [ns[i] for i in np.unique(np.linspace(0, len(ns) - 1, 11).astype(int))]
        kind = "distorted" if s.get("fisheye") else "pinhole"
        if kind not in models:
            models[kind] = GeoCalib(weights=os.path.join(W, f"geocalib-{kind}.tar")).to("mps")
        t = time.time()
        res = {}
        for n in pick:
            im = segio.load_frame(name, n)[:, :, ::-1].copy()
            x = torch.from_numpy(im).permute(2, 0, 1).float().to("mps") / 255
            r = models[kind].calibrate(x, camera_model="simple_divisional" if kind == "distorted" else "pinhole")
            c, g = r["camera"], r["gravity"]
            rp = g.rp[0].tolist()
            res[n] = dict(f=[float(v) for v in c.f[0].tolist()], g=[float(v) for v in g.vec3d[0].tolist()],
                          roll=float(np.degrees(rp[0])), pitch=float(np.degrees(rp[1])),
                          f_unc=float(r["focal_uncertainty"][0]), r_unc=float(np.degrees(float(r["roll_uncertainty"][0]))),
                          p_unc=float(np.degrees(float(r["pitch_uncertainty"][0]))), size=[im.shape[1], im.shape[0]])
            if kind == "distorted":
                res[n]["dist"] = [float(v) for v in c.dist[0].tolist()]
        segio.jsave(out, res)
        fs = [v["f"][0] for v in res.values()]
        print(name, len(res), round(time.time() - t, 1), "s  f", round(np.median(fs)), "+-", round(np.std(fs)), "pitch", [round(v["pitch"], 1) for v in list(res.values())[:8]],
              "roll", [round(v["roll"], 1) for v in list(res.values())[:8]], flush=True)


if __name__ == "__main__":
    main(sys.argv[1:] or list(SEGS))
