"""Where the irradiance probes stand, and (after the bake) their packing into 3D textures.

probes.py place    -> work/art/geo/probes.npz
probes.py pack DIR -> work/art/light/vol.bin + vol.json   (L1 irradiance, linear, combined with look.json)
One open-air grid over the place, and a finer one inside every closed room listed in meta.json "volumes".
"""
import json
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from world import LEVEL, WORK

OPEN_STEP = (1.5, 1.25, 1.5)
ROOM_STEP = {"Turbine hall": (1.0, 1.0, 1.0)}
ROOM_DEFAULT = (0.75, 0.65, 0.75)
MAX_ROOMS = 5


def place():
    from geometry import collision, walkable
    col, tri = collision()
    w = walkable(col, tri)
    lo, hi = np.percentile(w, 0.2, axis=0), np.percentile(w, 99.8, axis=0)
    lo = lo - [3, 1.2, 3]
    hi = hi + [3, 6.5, 3]
    meta = json.load(open(os.path.join(LEVEL, "meta.json")))
    grids = [dict(name="open", lo=lo, hi=hi, step=OPEN_STEP)]
    rooms = sorted(meta.get("volumes", []), key=lambda v: -np.prod(np.array(v["box"][1]) - v["box"][0]))[:MAX_ROOMS]
    for v in rooms:
        grids.append(dict(name=v["name"], lo=np.array(v["box"][0], float), hi=np.array(v["box"][1], float), step=ROOM_STEP.get(v["name"], ROOM_DEFAULT)))
    P, out = [], []
    for g in grids:
        n = np.maximum(2, np.ceil((g["hi"] - g["lo"]) / np.array(g["step"])).astype(int) + 1)
        ax = [np.linspace(g["lo"][k], g["hi"][k], n[k]) for k in range(3)]
        X, Y, Z = np.meshgrid(*ax, indexing="ij")
        q = np.stack([X, Y, Z], -1).reshape(-1, 3)
        out.append(dict(name=g["name"], lo=g["lo"].tolist(), hi=g["hi"].tolist(), n=n.tolist(), start=sum(len(p) for p in P), count=len(q)))
        P.append(q)
    np.savez(os.path.join(WORK, "geo", "probes.npz"), P=np.vstack(P))
    json.dump(out, open(os.path.join(WORK, "geo", "probes.json"), "w"))
    print({g["name"]: g["n"] for g in out}, sum(len(p) for p in P), "probes")


def dilate(f, ok, rounds=64):
    f = np.where(ok[..., None], f, 0.0)
    ok = ok.copy()
    for _ in range(rounds):
        if ok.all():
            break
        s = np.zeros_like(f)
        c = np.zeros(ok.shape)
        for ax in range(3):
            for d in (-1, 1):
                q = np.roll(f, d, ax)
                o = np.roll(ok, d, ax)
                sl = [slice(None)] * 3
                sl[ax] = 0 if d == 1 else -1
                o[tuple(sl)] = False
                s += q * o[..., None]
                c += o
        new = (~ok) & (c > 0)
        f[new] = s[new] / c[new][:, None]
        ok |= new
    return f, ok


def sh(l0, l1, n):
    """Light on surfaces with the normals n (k, 3) from L0 and L1 (3): what art_sh in ambient.gdshaderinc does."""
    L = max(float(np.linalg.norm(l1)), 1e-6)
    d = n @ np.asarray(l1, float)
    k = min(L / (2.0 * max(l0, 1e-6)), 0.92)
    a, w = (1.0 - k) / (1.0 + k), 1.0 + 2.0 * k
    f = l0 * (a + (1.0 - a) * (w + 1.0) * np.clip(0.5 + 0.5 * d / L, 0.0, 1.0) ** w)
    t = np.clip((k - 0.3) / 0.2, 0.0, 1.0)
    t = t * t * (3.0 - 2.0 * t)
    return np.maximum((l0 + d) * (1.0 - t) + f * t, 0.0)


def pack(bake, look=None, out=None):
    """bake: where the bake's PA, PB, PV and PL are, or a dict of them. The volume goes to work/art/light, or to `out`."""
    look = look or json.load(open(os.path.join(HERE, "look.json")))
    out = out or os.path.join(WORK, "light")
    gr = json.load(open(os.path.join(WORK, "geo", "probes.json")))
    P = np.load(os.path.join(WORK, "geo", "probes.npz"))["P"]
    if not isinstance(bake, dict):
        bake = {k: np.load(os.path.join(bake, k + ".npy")) for k in ("PA", "PB", "PV", "PL") if os.path.exists(os.path.join(bake, k + ".npy"))}
    A, B = bake["PA"], bake["PB"]
    V = bake["PV"][..., 0].mean(1)
    from light import bulbs, lift, rooms
    k = rooms(P.astype(np.float32), np.zeros_like(P, np.float32), look)[:, None, :]
    E = A * k[..., 0:1] * np.array(look["sky_tint"]) * look["sky_gain"] * look.get("ambient_gain", 1.0) + B * k[..., 1:2] * np.array(look["sun_color"]) * look["sun_energy"] * look["bounce_gain"]
    if len(bake.get("PL", ())) == len(E):
        E = E + bulbs(bake["PL"], look) * k[..., 2:3] * np.array(look["lamp_color"]) * look["lamp_gain"]
    # six faces +x -x +y -y +z -z -> L0 and L1
    L0 = E.mean(1)
    L1 = np.stack([(E[:, 2 * k] - E[:, 2 * k + 1]) * 0.5 for k in range(3)], 1)
    up = lift(L0, look) / np.maximum(L0, 1e-9)                # the same dodge as the lightmap's
    L0, L1 = L0 * up, L1 * up[:, None]
    ok = V < 0.3                                         # not inside a solid or underground
    deep = float((V > 0.6).mean())
    rooms = [g for g in gr if g["name"] != "open"]
    for g in rooms:                                      # open-air probes inside a room take their light from outside
        s = gr[0]
        q = P[s["start"]:s["start"] + s["count"]]
        ins = np.all(q > np.array(g["lo"]) - 0.05, axis=1) & np.all(q < np.array(g["hi"]) + 0.05, axis=1)
        ok[s["start"]:s["start"] + s["count"]] &= ~ins
    C = np.concatenate([L0[:, :, None], L1.transpose(0, 2, 1)], 2)          # n, rgb, 4
    W, H = max(g["n"][0] for g in gr), max(g["n"][2] for g in gr)
    D = sum(g["n"][1] for g in gr)
    tex = np.zeros((3, D, H, W, 4), np.float32)
    z0, meta = 0, []
    for g in gr:
        nx, ny, nz = g["n"]
        s = slice(g["start"], g["start"] + g["count"])
        f = C[s].reshape(nx, ny, nz, 12)
        o = ok[s].reshape(nx, ny, nz)
        f, o2 = dilate(f, o)
        f = f.reshape(nx, ny, nz, 3, 4)
        for c in range(3):
            tex[c, z0:z0 + ny, :nz, :nx] = f[..., c, :].transpose(1, 2, 0, 3)
        meta.append(dict(name=g["name"], lo=g["lo"], hi=g["hi"], uv0=[0.5 / W, 0.5 / H, (z0 + 0.5) / D], uv1=[(nx - 0.5) / W, (nz - 0.5) / H, (z0 + ny - 0.5) / D], valid=float(o.mean())))
        z0 += ny
    tex = np.concatenate([tex, (tex * np.array([0.3, 0.5, 0.2], np.float32)[:, None, None, None, None]).sum(0, keepdims=True)])
    tex.astype(np.float16).tofile(os.path.join(out, "vol.bin"))
    json.dump(dict(w=W, h=H, d=D, inside=deep, grids=meta), open(os.path.join(out, "vol.json"), "w"), indent=1)
    print("volume", W, H, D, [(m["name"], round(m["valid"], 2)) for m in meta])


if __name__ == "__main__":
    if sys.argv[1] == "place":
        place()
    else:
        pack(sys.argv[2])
