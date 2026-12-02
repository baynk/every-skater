"""What the sun needs to see to draw the place's shadows: of all solid triangles, those that face it and have something lit behind them.

Floors on the ground, bowls, undersides and far sides of walls cast nothing that shows, so they are left out; the rest goes into a
few plain meshes (position only) in squares, in two sets: the big pieces, and fine work that only matters near the eye.
Writes work/art/out/casters.bin / casters.json. .venv/bin/python tools/art/casters.py"""
import json
import os
import sys

import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import flat
from rays import Rays, _sun_through
from world import WORK

CELL = 20.0
LIT_ONLY = {"land", "water", "weirwater", "river_bed"}              # they throw no shadow but have some thrown on them
NOT = {"pane", "glow", "vault", "dark_gap", "wire", "land", "water", "weirwater", "p_signs", "p_covers", "bronze"}
TINY = 0.07                                                       # a piece that is nowhere larger (metres) throws no shadow anybody sees: rivets, bolts, cups
GRID = 0.02                                                       # metres between the sun's rays


def useful(V, T, sun, N=None, samples=4, seed=1, grid=GRID, turned=False, casts=None):
    """Mask of triangles that cast a shadow on a lit face (with turned: also of those among them that face away from the sun and must be
    turned round, because there is nothing else in the sun's way there). casts: which may be in the sun's way at all; the others are only
    there to be lit.

    The sun's own rays, one every few centimetres, are followed right through the place: where one comes to a face that the game lights
    (by its shading normal N), what it went through last on the way there is needed. A few points strewn over every triangle, as it was done
    at first, miss broad decks of whose shadow only the edge falls on anything: that was light in the shadow of every bank."""
    R = Rays(V, T)
    sun = np.asarray(sun, float) / np.linalg.norm(sun)
    facing = R.N @ sun > 1e-4
    nd = np.repeat((R.N @ sun)[:, None], 3, 1) if N is None else (np.asarray(N, float)[T] @ sun)
    keep, turn = np.zeros(len(T), bool), np.zeros(len(T), bool)
    u = np.cross(sun, (0.0, 1.0, 0.0))
    u /= np.linalg.norm(u)
    v = np.cross(u, sun)
    casts = np.ones(len(T), bool) if casts is None else np.asarray(casts, bool)
    P = R.tri[casts].reshape(-1, 3)
    a, b, d = P @ u, P @ v, P @ sun
    far = float(d.max() - (R.tri.reshape(-1, 3) @ sun).min()) + 2.0
    ga = np.arange(a.min(), a.max() + grid, grid)
    gb = np.arange(b.min(), b.max() + grid, grid)
    rng = np.random.default_rng(seed)
    tree = (R.A, R.E1, R.E2) + tuple(R.tree)
    rows = max(1, int(1.5e6 // len(ga)))
    for k in range(0, len(gb), rows):
        A, B = np.meshgrid(ga, gb[k:k + rows])
        A = A.ravel() + rng.uniform(-0.5, 0.5, A.size) * grid
        B = B.ravel() + rng.uniform(-0.5, 0.5, B.size) * grid
        O = u * A[:, None] + v * B[:, None] + sun * (d.max() + 1.0)
        _sun_through(O, -sun, far, facing, casts, nd[:, 0], nd[:, 1], nd[:, 2], keep, turn, *tree)
    # what is finer than the rays are apart: points strewn over it
    rest = np.flatnonzero(facing & casts & ~keep & (np.linalg.norm(np.cross(R.E1, R.E2), axis=1) * 0.5 < 0.02))
    for j in range(samples):
        rest = rest[~keep[rest]]
        if not len(rest):
            break
        w = np.full((len(rest), 3), 1 / 3) if j == 0 else rng.dirichlet((1, 1, 1), len(rest))
        O = (R.tri[rest] * w[:, :, None]).sum(1) + sun * 2e-3
        one = np.zeros(len(T), bool)
        _sun_through(O, -sun, 260.0, facing, casts, nd[:, 0], nd[:, 1], nd[:, 2], one, np.zeros(len(T), bool), *tree)
        keep[rest] |= one[rest]
    return (keep, turn) if turned else keep & ~turn


def solids():
    """Everything that stands in the sun's way or is lit by it: V, N, T, fine (a small or thin piece), casts."""
    g = np.load(os.path.join(WORK, "geo", "world.npz"))
    info = json.load(open(os.path.join(WORK, "geo", "world.json")))
    lit = lambda slots: np.isin(slots[0], [i for i, s in enumerate(slots[1]) if s in LIT_ONLY])
    out = lambda slots: np.isin(slots[0], [i for i, s in enumerate(slots[1]) if s in NOT])
    q = (g["slot"], info["slots"])
    V, N, T, fine, n = [g["V"].astype(float)], [g["N"].astype(float)], [g["T"]], [np.zeros(len(g["T"]), bool)], len(g["V"])
    casts, there = [~out(q)], [~out(q) | lit(q)]
    d = os.path.join(WORK, "geo")
    for f in sorted(os.listdir(d)):
        if not (f.startswith("extra_") or f in ("skin_land.npz", "skin_river.npz")) or not f.endswith(".npz"):
            continue
        z = np.load(d + "/" + f)
        if "game" in z.files and not bool(z["game"]):
            continue
        Vx, Tx = z["V"].astype(float), z["T"]
        small, tiny = np.zeros(1, bool), np.zeros(1, bool)
        part = np.zeros(len(Tx), int)
        if f.startswith("extra_"):
            # fine: pieces smaller than half a metre, and thin ones
            key = np.unique(np.round(Vx * 2000).astype(np.int64), axis=0, return_inverse=True)[1].reshape(-1)
            w = key[Tx]
            m = key.max() + 1
            e = np.vstack([w[:, :2], w[:, 1:]])
            k, lab = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(m, m)), directed=False)
            part = lab[w[:, 0]]
            lo, hi = np.full((k, 3), 1e9), np.full((k, 3), -1e9)
            np.minimum.at(lo, part, Vx[Tx].min(1))
            np.maximum.at(hi, part, Vx[Tx].max(1))
            ext = np.sort(hi - lo, axis=1)
            small = (ext[:, 2] < 0.5) | (ext[:, 1] < 0.06)
            tiny = ext[:, 2] < TINY
            if "windowframes" in f:
                small[:] = False                                  # the bars draw the light on the hall floor
        fine.append(small[part])
        V.append(Vx)
        N.append(z["N"].astype(float))
        T.append(Tx + n)
        q = (z["slot"], [str(s) for s in z["slots"]])
        casts.append(~out(q) & ~tiny[part])
        there.append(~out(q) | lit(q))
        n += len(Vx)
    there = np.concatenate(there)
    return np.vstack(V), np.vstack(N), np.vstack(T)[there], np.concatenate(fine)[there], np.concatenate(casts)[there]


def main():
    sun = np.array(json.load(open(os.path.join(WORK, "sky", "sky.json")))["dir"], float)
    sun /= np.linalg.norm(sun)
    V, N, T, fine, casts = solids()
    keep, turn = useful(V, T, sun, N=N, turned=True, casts=casts)
    T = T.copy()
    T[turn] = T[turn][:, ::-1]
    print("casters: %d of %d triangles (%d fine, %d turned round)" % (keep.sum(), len(T), (keep & fine).sum(), turn.sum()), flush=True)
    blob, man, off = [], [], 0
    cen = V[T].mean(1)
    for name, sel in (("big", keep & ~fine), ("fine", keep & fine)):
        idx = np.flatnonzero(sel)
        c = np.floor(cen[idx][:, [0, 2]] / (CELL if name == "big" else CELL * 0.75)).astype(int)
        # a tall wall's shadow lies downstream, but its square is where it stands: that is what culling wants
        key = c[:, 0] * 4096 + c[:, 1]
        for q in np.unique(key):
            tri = T[idx[key == q]]
            # weld: shadows need no normals
            used, inv = np.unique(tri, return_inverse=True)
            P = V[used]
            u, back = np.unique(np.round(P * 4000).astype(np.int64), axis=0, return_inverse=True)
            P = u / 4000.0
            tri = back.reshape(-1)[inv].reshape(-1, 3)
            tri = tri[(tri[:, 0] != tri[:, 1]) & (tri[:, 1] != tri[:, 2]) & (tri[:, 0] != tri[:, 2])]
            if not len(tri):
                continue
            # a shadow's edge may be two millimetres off
            tri = flat.simplify(P, None, [], tri, border=True, eps=2e-3)
            used, inv = np.unique(tri, return_inverse=True)
            P, tri = P[used], inv.reshape(-1, 3)
            raw = [P.astype(np.float32).tobytes(), tri[:, [0, 2, 1]].astype(np.int32).tobytes()]
            man.append(dict(kind=name, n=len(P), t=len(tri), off=off))
            for r in raw:
                blob.append(r)
                off += len(r)
    open(os.path.join(WORK, "out", "casters.bin"), "wb").write(b"".join(blob))
    json.dump(man, open(os.path.join(WORK, "out", "casters.json"), "w"))
    for k in ("big", "fine"):
        m = [x for x in man if x["kind"] == k]
        print(k, len(m), "meshes", sum(x["t"] for x in m), "triangles", off // 1024, "KB in all")


if __name__ == "__main__":
    main()
