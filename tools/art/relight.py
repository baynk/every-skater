"""Another look (look.json) or coloured lamps without a new bake. The lightmap and the light volume as they are, times what the new look makes of the bake's own parts (sky,
bounced sun, lamps), which are kept at half their size (work/art/light/half_*.npz) and for the probes (work/art/bake/hi/P16.npz). A new bake does it properly: this is for
trying, and for a level that is baked already.

  relight.py OUT --was OLD.json [--look NEW.json]      OUT/light/lm_*.bin, vol.bin, light.json, vol.json     then: ART_WORK=OUT gd light
"""
import argparse
import json
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import light
import probes
from world import WORK


def lamps():
    p = os.path.join(WORK, "geo", "lamps.json")
    return json.load(open(p)) if os.path.exists(p) else []


def tint(P, N, L, bulb):
    """What the colours of the lamps make of the lamps' light at places P with normals N: a factor per channel. Every lamp counts by the light it would throw there if nothing
    were in its way, and all of them together for what comes round corners."""
    P = np.asarray(P, np.float32).reshape(-1, 3)
    N = np.asarray(N, np.float32).reshape(-1, 3)
    bulb = np.array(bulb, np.float32)
    own, share = np.zeros((len(P), 3), np.float32), np.zeros(len(P), np.float32)
    far, all_ = np.zeros((len(P), 3), np.float32), np.zeros(len(P), np.float32)
    for q in L:
        d = np.array(q["p"], np.float32) - P
        r2 = (d * d).sum(1)
        k = np.flatnonzero(r2 < 24.0 ** 2)
        if not len(k):
            continue
        r = np.sqrt(np.maximum(r2[k], 1e-4))
        down = d[k, 1] / r                                                # how far off the lamp's axis
        edge = np.cos(np.radians(q.get("cone", 168) / 2))
        wb = q.get("baked_w", q.get("w", 1.0))                            # how strong it was when it was baked
        w = wb * np.clip((down - edge) / (0.35 * (1 - edge)), 0, 1) * np.clip((d[k] * N[k]).sum(1) / r, 0, 1) / np.maximum(r2[k], 0.04)
        c = np.array(q.get("color", bulb), np.float32) / bulb * (q.get("w", 1.0) / wb)
        own[k] += w[:, None] * c
        share[k] += w
        f = wb / (r2[k] + 5.0) * 0.14
        far[k] += f[:, None] * c
        all_[k] += f
    s = share + all_
    return np.where(s[:, None] > 1e-7, (own + far) / np.maximum(s, 1e-7)[:, None], 1.0)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--look", default=os.path.join(HERE, "look.json"))
    ap.add_argument("--was", required=True)
    a = ap.parse_args()
    import cv2
    new, old = json.load(open(a.look)), json.load(open(a.was))
    out = os.path.join(a.out, "light")
    os.makedirs(out, exist_ok=True)
    info = json.load(open(os.path.join(WORK, "light", "light.json")))
    r = info["res"]
    LL = [q for q in lamps()]
    coloured = any("color" in q for q in LL)
    g, _ = light.geo()
    for p in range(info["pages"]):
        z = np.load(os.path.join(WORK, "light", "half_%d.npz" % p))
        A, B, L = (z[k].astype(np.float32) for k in "abl")
        h = A.shape[0]
        L2 = L
        if coloured:
            tx = light.texels(g, p, h, grow=3.0)
            k = tx["ok"] & (L.max(2) > 1e-5)
            L2 = L.copy()
            L2[k] = L[k] * tint(tx["P"][k], tx["N"][k], LL, old["lamp_color"])
        was, now = light.combine(A, B, L, old), light.combine(A, B, L2, new)
        k = np.clip(now / np.maximum(was, 1e-5), 0.05, 6.0)
        k = cv2.resize(k, (r, r), interpolation=cv2.INTER_LINEAR)
        lm = np.fromfile(os.path.join(WORK, "light", "lm_%d.bin" % p), np.float16).reshape(r, r, 3).astype(np.float32)
        (lm * k).astype(np.float16).tofile(os.path.join(out, "lm_%d.bin" % p))
        print("page", p, "mean factor", k.reshape(-1, 3).mean(0).round(3), flush=True)
    json.dump(info, open(os.path.join(out, "light.json"), "w"))
    z = np.load(os.path.join(WORK, "bake", "hi", "P16.npz"))
    bake = {k: z[k].astype(np.float32) for k in z.files}
    if coloured:
        P = np.load(os.path.join(WORK, "geo", "probes.npz"))["P"]
        for j, n in enumerate(([1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1])):
            bake["PL"][:, j] *= tint(P, np.tile(n, (len(P), 1)), LL, old["lamp_color"])
    probes.pack(bake, look=new, out=out)


if __name__ == "__main__":
    main()
