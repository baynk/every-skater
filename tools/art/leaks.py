"""Sun where no sun can be: the square metres of the place that the game lights (shading normal towards the sun) although something solid
stands between them and the sun, because the thing that should throw the shadow is not among the shadow casters.

Points are strewn over every face of the world (work/art/geo/world.npz); from each a ray goes to the sun, once against everything that is solid
(the truth) and once against what the game throws shadows with (work/art/out/casters.bin, or --res: the casters of an earlier build).
Also the other way round (a shadow of nothing), and how much of it is the terminator: a facet that faces away from the sun under a shading
normal that faces it.
.venv/bin/python tools/art/leaks.py [--per 60] [--out work/art/look/leaks.json] [--casters DIR] [--zone channel,outfall]"""
import argparse
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from casters import NOT
from rays import Rays
from world import WORK


def solids():
    """V, T of all that stops the sun."""
    g = np.load(os.path.join(WORK, "geo", "world.npz"))
    info = json.load(open(os.path.join(WORK, "geo", "world.json")))
    V, T, n = [g["V"].astype(float)], [g["T"][~np.isin(g["slot"], [i for i, s in enumerate(info["slots"]) if s in NOT])]], len(g["V"])
    d = os.path.join(WORK, "geo")
    for f in sorted(os.listdir(d)):
        if f.startswith("extra_") and f.endswith(".npz"):
            z = np.load(os.path.join(d, f))
            if "game" in z.files and not bool(z["game"]):
                continue
            T.append(z["T"][~np.isin(z["slot"], [i for i, s in enumerate(z["slots"]) if str(s) in NOT])] + n)
            V.append(z["V"].astype(float))
            n += len(z["V"])
    return np.vstack(V), np.vstack(T), g, info


def casters(folder):
    man = json.load(open(os.path.join(folder, "casters.json")))
    b = open(os.path.join(folder, "casters.bin"), "rb").read()
    V, T, n, kind = [], [], 0, []
    for m in man:
        o = m["off"]
        P = np.frombuffer(b, np.float32, m["n"] * 3, o).reshape(-1, 3)
        I = np.frombuffer(b, np.int32, m["t"] * 3, o + m["n"] * 12).reshape(-1, 3)
        V.append(P.astype(float))
        T.append(I[:, [0, 2, 1]] + n)
        kind.append(np.full(len(I), m["kind"] == "fine"))
        n += len(P)
    return np.vstack(V), np.vstack(T), np.concatenate(kind)


def strew(g, per, rng, sun, pick=None):
    """Points on the faces: position, shading normal, geometric normal, triangle, area each stands for. Only where the shading normal sees the sun."""
    V, N, T = g["V"].astype(float), g["N"].astype(float), g["T"]
    p = V[T]
    c = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    A = 0.5 * np.linalg.norm(c, axis=1)
    G = c / np.maximum(np.linalg.norm(c, axis=1, keepdims=True), 1e-12)
    see = (N[T] @ sun).max(1) > 0.0
    if pick is not None:
        see &= pick
    cand = np.flatnonzero(see & (A > 0))
    k = A[cand] * per
    n = np.floor(k).astype(int) + (rng.random(len(cand)) < k - np.floor(k))
    t = np.repeat(cand, n)
    area = np.repeat(A[cand] / np.maximum(k, 1e-12), n)                 # each point stands for 1 / per square metres
    b = rng.dirichlet((1, 1, 1), len(t))
    P = (p[t] * b[:, :, None]).sum(1)
    S = (N[T[t]] * b[:, :, None]).sum(1)
    S /= np.maximum(np.linalg.norm(S, axis=1, keepdims=True), 1e-9)
    ok = S @ sun > 0.01
    return P[ok], S[ok], G[t[ok]], t[ok], area[ok]


def measure(per=60, folder=None, zones=None, seed=5, lift=0.012):
    """Dictionary of square metres, and the points themselves."""
    sun = np.array(json.load(open(os.path.join(WORK, "sky", "sky.json")))["dir"], float)
    sun /= np.linalg.norm(sun)
    V, T, g, info = solids()
    pick = None
    if zones:
        pick = np.isin(g["zone"], [i for i, z in enumerate(info["zones"]) if z in zones])
    skip = np.isin(g["slot"], [i for i, s in enumerate(info["slots"]) if s in ("water", "glass", "leaves", "bark", "lamp_glass")])
    pick = ~skip if pick is None else pick & ~skip
    P, S, G, t, area = strew(g, per, np.random.default_rng(seed), sun, pick)
    full = Rays(V, T)
    O = P + G * lift
    # hidden inside another thing: nobody sees it
    inside = full.cast(O, G, 0.0)                                      # (kept for its shape)
    d, i = full.cast(O, sun, 400.0)
    truth = i >= 0
    # what the ray meets first from behind is the inside of the thing the point stands on: buried points
    cv, ct, fine = casters(folder or os.path.join(WORK, "out"))
    R = Rays(cv, ct)
    dg, ig = R.cast(O, sun, 400.0)
    game = ig >= 0
    ndl = S @ sun
    away = G @ sun <= 0.0
    leak = truth & ~game
    r = dict(points=len(P), lit_by_normal_m2=float(area.sum()),
             leak_m2=float(area[leak].sum()), leak_flat_m2=float(area[leak & ~away].sum()), leak_away_m2=float(area[leak & away].sum()),
             leak_strong_m2=float(area[leak & (ndl > 0.12)].sum()), ghost_m2=float(area[~truth & game].sum()),
             fine_only_m2=float(area[game & np.concatenate([fine, [False]])[ig]].sum()))
    return r, dict(P=P, S=S, G=G, t=t, area=area, truth=truth, game=game, leak=leak, ndl=ndl, away=away, d=d, tri=i, g=g, info=info, V=V, T=T, sun=sun)


def places(q, cell=4.0, top=40):
    """Where it leaks most, in squares of the plan."""
    k = np.flatnonzero(q["leak"])
    w = q["area"][k] * q["ndl"][k]
    key = np.floor(q["P"][k] / cell).astype(int)
    u, inv = np.unique(key, axis=0, return_inverse=True)
    inv = inv.reshape(-1)
    s = np.bincount(inv, w)
    out = []
    for j in np.argsort(-s)[:top]:
        m = k[inv == j]
        z = q["info"]["zones"][np.bincount(q["g"]["zone"][q["t"][m]]).argmax()]
        sl = q["info"]["slots"][np.bincount(q["g"]["slot"][q["t"][m]]).argmax()]
        out.append(dict(light=round(float(s[j]), 3), m2=round(float(q["area"][m].sum()), 3), at=[round(float(x), 2) for x in q["P"][m].mean(0)], zone=z, slot=sl,
                        ndl=round(float(q["ndl"][m].mean()), 2), away=round(float(q["away"][m].mean()), 2), gap=round(float(np.median(q["d"][m])), 2)))
    return out


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--per", type=float, default=60)
    ap.add_argument("--casters")
    ap.add_argument("--zone")
    ap.add_argument("--out")
    ap.add_argument("--top", type=int, default=40)
    a = ap.parse_args()
    r, q = measure(a.per, a.casters, a.zone.split(",") if a.zone else None)
    print(json.dumps(r, indent=1))
    pl = places(q, top=a.top)
    for x in pl:
        print(x)
    if a.out:
        json.dump(dict(sum=r, places=pl), open(a.out, "w"), indent=1)
