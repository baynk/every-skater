#!/usr/bin/env python3
"""Stage 3c: seat the scanned beanie on the head.

  .venv/bin/python -I tools/char/hero/hatfit.py PRESET

The scan is turned, tipped and scaled by hand-set numbers, then the knit is eased outwards (never inwards) wherever the
head or hair would poke through, varying smoothly round the head. apply() is shared with the bake script, so the light
mesh and the 1.2 M triangle scan get exactly the same treatment.
"""
import json, os, sys
import numpy as np


def base(v, p):
    v = v - np.array(p["origin"])
    for ax, deg in (("z", p["rz"]), ("x", p["rx"]), ("y", p.get("ry", 0))):
        c, s = np.cos(np.radians(deg)), np.sin(np.radians(deg))
        m = {"z": [[c, -s, 0], [s, c, 0], [0, 0, 1]], "x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]]}[ax]
        v = v @ np.array(m).T
    return v * p["scale"] + np.array(p["pos"])


def frame(p):
    """Axes of the rim plane: origin, matrix world->rim (columns)."""
    c, s = np.cos(np.radians(p["rx"])), np.sin(np.radians(p["rx"]))
    return np.array(p["pos"]), np.array([[1, 0, 0], [0, c, -s], [0, s, c]])


def polar(v, p):
    o, A = frame(p); q = (v - o) @ A - [0, p.get("cy", 0), 0]
    return np.arctan2(q[:, 1], q[:, 0]), np.hypot(q[:, 0], q[:, 1]), q[:, 2], q


def apply(v, p):
    """Full placement of scan points (metres, as imported)."""
    x = base(v, p)
    th, r, h, q = polar(x, p)
    ta, ha, K = np.array(p["ta"]), np.array(p["ha"]), np.array(p["K"])
    ti = ((th - ta[0]) / (ta[1] - ta[0])) % len(ta); hi = np.clip((h - ha[0]) / (ha[1] - ha[0]), 0, len(ha) - 1.001)
    a = ti.astype(int) % len(ta); b = (a + 1) % len(ta); ft = ti - np.floor(ti); c = hi.astype(int); fh = hi - c
    k = (K[a, c] * (1 - ft) + K[b, c] * ft) * (1 - fh) + (K[a, c + 1] * (1 - ft) + K[b, c + 1] * ft) * fh
    o, A = frame(p)
    q2 = q.copy(); q2[:, :2] += q2[:, :2] / np.maximum(r, 1e-6)[:, None] * k[:, None]
    return (q2 + [0, p.get("cy", 0), 0]) @ A.T + o


if __name__ == "__main__":
    HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
    import presets
    from scipy import ndimage
    ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
    preset = sys.argv[1]; OUT = os.path.join(ROOT, "work/hero", preset)
    p = dict(presets.PRESETS[preset]["hat"])
    d = np.load(OUT + "/head_fit.npz"); hv, hf = d["v"], d["f"]
    s = np.load(os.path.join(ROOT, p["light"]))
    x = base(s["v"], p)
    # dense head samples
    S = np.concatenate([hv[hf].mean(1), hv[hf[:, [0, 1]]].mean(1), hv[hf[:, [1, 2]]].mean(1), hv[hf[:, [2, 0]]].mean(1), hv])
    ear = (np.abs(S[:, 0]) > .080) & (S[:, 2] < d["eyes"][0][2] + .012)
    S = S[~ear]
    nt, ha = 72, np.linspace(-.01, .17, 31); ta = -np.pi + (np.arange(nt)) * 2 * np.pi / nt
    tb, rb, hb, _ = polar(x, p); th, rh, hh, _ = polar(S, p)
    K = np.zeros((nt, len(ha)))
    for i, t in enumerate(ta):
        for j, h in enumerate(ha):
            a = (np.abs((th - t + np.pi) % (2 * np.pi) - np.pi) < .07) & (np.abs(hh - h) < .010)
            b = (np.abs((tb - t + np.pi) % (2 * np.pi) - np.pi) < .07) & (np.abs(hb - h) < .006)
            if a.any() and b.any():
                # inner wall of the knit at this spot: the near side of the scanned shell
                K[i, j] = np.percentile(rh[a], 97) + p["clear"] - np.percentile(rb[b], 12)
    K = np.maximum(K, 0)
    K = ndimage.maximum_filter(K, (3, 3), mode=("wrap", "nearest")); K = ndimage.gaussian_filter(K, (2.0, 2.0), mode=("wrap", "nearest"))
    p.update(ta=ta.tolist(), ha=ha.tolist(), K=K.round(5).tolist())
    # rim height round the head, for trimming the scalp
    y = apply(s["v"], p); tb, rb, hb, _ = polar(y, p)
    rim = np.array([np.percentile(hb[np.abs((tb - t + np.pi) % (2 * np.pi) - np.pi) < .08], 1.5) for t in ta])
    p["rim"] = ndimage.gaussian_filter1d(rim, 1.5, mode="wrap").round(5).tolist()
    json.dump(p, open(OUT + "/hat.json", "w"))
    np.savez_compressed(OUT + "/hat_light.npz", v=y, f=s["f"])
    print("hat: push-out max", K.max().round(4), "mean near rim", K[:, 2:12].mean().round(4), "rim", rim.min().round(3), rim.max().round(3), "bounds", y.min(0).round(3), y.max(0).round(3))
