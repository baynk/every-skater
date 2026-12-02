"""The part of the plaza's trees that somebody can meet: the trunk of the drawn model and the great boughs that fork off it, cut off above where anyone gets to.

    .venv/bin/python -W ignore tools/level/trunk.py

Reads work/art/geo/trees.npz (the art desk's models, tools/art/foliage.py), writes tools/level/trunk.json: one closed mesh in the model's own axes (y up), at its
own size. scenery.tree() makes it solid, meta.json's "trees" tells the art desk where each stands, how large and how turned: one tree, not two that resemble
each other. Run it again only when the model of the tree changes."""
import json
import os

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "..", "work", "art", "geo", "trees.npz")
TOP = 7.3                     # in the model's metres; at the size they stand (0.58 to 0.71) 4.2 to 5.2 m over the foot
LOW = 2.0                     # a bough that starts lower than this and is thick there counts
THICK = 0.11


def pieces(V, T):
    """Welded vertices, and the triangles of each separate piece."""
    _, idx, inv = np.unique(np.round(V * 2000).astype(np.int64), axis=0, return_index=True, return_inverse=True)
    P, F = V[idx], inv.reshape(-1)[T]
    F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]
    lab = np.arange(len(P))
    while True:                                                       # smallest number in reach, until nothing changes
        m = lab[F].min(1)
        new = lab.copy()
        for k in range(3):
            np.minimum.at(new, F[:, k], m)
        new = new[new]
        if (new == lab).all():
            break
        lab = new
    return P, [F[lab[F[:, 0]] == c] for c in np.unique(lab[F[:, 0]])]


def cut(P, F, top):
    """What of it lies below a height."""
    P, out, new = [tuple(p) for p in P], [], {}

    def at(a, b):
        k = (min(a, b), max(a, b))
        if k not in new:
            p, q = np.array(P[k[0]]), np.array(P[k[1]])
            new[k] = len(P)
            P.append(tuple(p + (q - p) * (top - p[1]) / (q[1] - p[1])))
        return new[k]
    for f in F.tolist():
        low = [P[i][1] <= top for i in f]
        if all(low):
            out.append(f)
        elif any(low):
            poly = []
            for i in range(3):
                a, b = f[i], f[(i + 1) % 3]
                if P[a][1] <= top:
                    poly.append(a)
                if (P[a][1] <= top) != (P[b][1] <= top):
                    poly.append(at(a, b))
            out += [[poly[0], poly[k], poly[k + 1]] for k in range(1, len(poly) - 1)]
    return np.array(P), np.array(out)


def close(P, F):
    """Every open loop gets a lid, a fan about its middle; those on top a point (2 x as high as they are wide), so that nothing stands there.
    Also the middles of the others: they lie inside the wood, where one piece grows out of another, or in the ground."""
    half = {(int(a), int(b)) for f in F for a, b in ((f[0], f[1]), (f[1], f[2]), (f[2], f[0]))}
    nxt = {a: b for b, a in half if (a, b) not in half}               # the lid runs the other way round
    P, F, inside = [p for p in P], F.tolist(), []
    while nxt:
        a = min(nxt)
        loop = []
        while a in nxt:
            loop.append(a)
            a = nxt.pop(a)
        m, q = len(P), np.array([P[i] for i in loop])
        c = q.mean(0)
        P.append(c + (0.0, 2.1 * np.linalg.norm(q - c, axis=1).max() if c[1] > TOP - 0.01 else 0.0, 0.0))
        F += [[m, loop[k], loop[(k + 1) % len(loop)]] for k in range(len(loop))]
        if c[1] <= TOP - 0.01:
            inside.append(m)
    return np.array(P), np.array(F), inside


def reach(P, F):
    """How far a piece extends sideways (half its greater width) at LOW, 0 where it is not cut there."""
    q = P[F]
    e = [(q[:, i], q[:, (i + 1) % 3]) for i in range(3)]
    c = [a[k] + (b[k] - a[k]) * ((LOW - a[k, 1]) / (b[k, 1] - a[k, 1]))[:, None] for a, b in e for k in [(a[:, 1] > LOW) != (b[:, 1] > LOW)]]
    c = np.vstack(c)
    return 0.0 if len(c) < 3 else float(np.ptp(c[:, [0, 2]], axis=0).max() / 2)


def build():
    q = np.load(SRC, allow_pickle=True)
    P, parts = pieces(q["0_0_bark_V"], q["0_0_bark_T"])
    V, T, lids, n = [], [], [], 0
    for F in parts:
        if reach(P, F) < THICK:
            continue
        a, f, mid = close(*cut(P, F, TOP))
        use, inv = np.unique(f, return_inverse=True)
        lids += (n + np.searchsorted(use, mid)).tolist()
        V.append(a[use])
        T.append(inv.reshape(-1, 3) + n)
        n += len(use)
        print("piece of %d triangles, %.2f to %.2f m" % (len(f), a[use][:, 1].min(), a[use][:, 1].max()))
    V, T = np.vstack(V), np.vstack(T)
    vol = float((V[T[:, 0]] * np.cross(V[T[:, 1]], V[T[:, 2]])).sum() / 6)
    print(len(T), "triangles, volume %.2f" % vol)
    json.dump({"from": "assets_src/models/bistro_linde_tree (CC BY 4.0), as tools/art/foliage.py shapes it", "top": TOP, "inside": lids, "V": V.round(4).tolist(), "T": T.tolist()},
              open(os.path.join(HERE, "trunk.json"), "w"), separators=(",", ":"))


if __name__ == "__main__":
    build()
