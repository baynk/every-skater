"""Holes in what is drawn of a wall (what is solid stays as it is): a niche behind bars. Export cuts them out of every mesh that lies in the wall's face.

    cuts.py        writes work/art/geo/extra_grille.npz: the bars before it, of the place's own iron (the rectifier's light throws shadows of the same bars, game/src/art/rectifier.gd)

A cut is a thin box: whatever lies wholly within its thickness (z here) loses the part that is within its width and height."""
import os
import sys

import numpy as np

# the mercury-arc rectifier's cell in the wall over against the draft trench (game/src/art/rectifier.gd has the same numbers; t97 holds them together)
CUTS = [dict(name="rectifier", lo=(28.00, 0.70, 9.45), hi=(30.20, 2.02, 9.55))]


def _clip(P, k, v, sign):
    """The part of a polygon (rows; columns k: the coordinate) where sign * (x - v) <= 0."""
    d = sign * (P[:, k] - v)
    out = []
    for i in range(len(P)):
        j = (i + 1) % len(P)
        if d[i] <= 0:
            out.append(P[i])
        if (d[i] < 0 < d[j]) or (d[j] < 0 < d[i]):
            t = d[i] / (d[i] - d[j])
            out.append(P[i] + (P[j] - P[i]) * t)
    return np.array(out) if len(out) >= 3 else None


def cut(A, T, boxes=None):
    """A: rows per corner, the first three columns its place, the others go along (they are linear over a face). T: triangles. Returns both without what the cuts take."""
    boxes = CUTS if boxes is None else boxes
    for b in boxes:
        lo, hi = np.array(b["lo"], float), np.array(b["hi"], float)
        v = A[T][..., :3]
        mn, mx = v.min(1), v.max(1)
        hit = np.all((mn < hi) & (mx > lo), axis=1) & (mn[:, 2] >= lo[2]) & (mx[:, 2] <= hi[2])
        if not hit.any():
            continue
        new, tri, n = [], [], len(A)
        for t in np.flatnonzero(hit):
            rest = A[T[t]]
            for k, at, s in ((0, lo[0], 1), (0, hi[0], -1), (1, lo[1], 1), (1, hi[1], -1)):
                part = _clip(rest, k, at, s)                        # outside this side: kept
                if part is not None:
                    new.append(part)
                    tri += [(n, n + i, n + i + 1) for i in range(1, len(part) - 1)]
                    n += len(part)
                rest = _clip(rest, k, at, -s)
                if rest is None:
                    break
        T = np.vstack([T[~hit], np.array(tri, dtype=T.dtype).reshape(-1, 3)])
        A = np.vstack([A] + new) if new else A
    return A, T


def apply(parts, T, boxes=None):
    """The same for a list of arrays that belong together (the first one the places)."""
    w = [p.reshape(len(p), -1).shape[1] for p in parts]
    A = np.hstack([p.reshape(len(p), -1).astype(np.float64) for p in parts])
    B, T2 = cut(A, np.asarray(T), boxes)
    if T2 is T or (len(B) == len(A) and len(T2) == len(T)):
        return parts, T
    used, inv = np.unique(T2, return_inverse=True)
    B = B[used]
    out, o = [], 0
    for p, k in zip(parts, w):
        out.append(B[:, o:o + k].astype(p.dtype) if p.ndim > 1 else B[:, o].astype(p.dtype))
        o += k
    return out, inv.reshape(-1, 3).astype(np.asarray(T).dtype)


def covers(p, r=0.0):
    """Is a place (or what is r round it) in a cut? For who paints or fits something there."""
    p = np.atleast_2d(np.asarray(p, float))
    k = np.zeros(len(p), bool)
    for b in CUTS:
        lo, hi = np.array(b["lo"]) - [r, r, 0.12], np.array(b["hi"]) + [r, r, 0.12]
        k |= np.all((p > lo) & (p < hi), axis=1)
    return k


FACE = 9.5
SPACING, THICK, RAILS = 0.0880, 0.0160, (1.13, 1.60)


def grille():
    """Upright bars, two flat rails, a frame, a door's frame and its lock: flush with the wall's face, as rectifier.gd has them."""
    from meshkit import Mesh
    M = Mesh()
    lo, hi = CUTS[0]["lo"], CUTS[0]["hi"]
    X, Y, Z = np.eye(3)
    box = lambda x0, y0, z0, x1, y1, z1: M.box(((x0 + x1) / 2, (y0 + y1) / 2, FACE + (z0 + z1) / 2), X, Y, Z, (x1 - x0, y1 - y0, z1 - z0), "steel_dark", (0, 0, 0, 0.35))
    n = int(round((hi[0] - lo[0]) / SPACING))
    for k in range(1, n):
        x = lo[0] + k * (hi[0] - lo[0]) / n
        M.tube([(x, lo[1], FACE + THICK / 2), (x, hi[1], FACE + THICK / 2)], THICK / 2, "steel_dark", 8, (0, 0, 0, 0.35), up=(1, 0, 0))
    for y in RAILS:
        box(lo[0], y - 0.018, 0.002, hi[0], y + 0.018, 0.012)
    for a, b, c, d in ((lo[0], lo[1], lo[0] + 0.045, hi[1]), (hi[0] - 0.045, lo[1], hi[0], hi[1]), (lo[0], lo[1], hi[0], lo[1] + 0.045), (lo[0], hi[1] - 0.045, hi[0], hi[1]), (29.42, lo[1], 29.45, hi[1])):
        box(a, b, 0.0005, c, d, 0.030)
    box(29.36, 1.32, 0.001, 29.50, 1.42, 0.05)
    return M


if __name__ == "__main__":
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from world import WORK
    g = grille()
    g.save(os.path.join(WORK, "geo", "extra_grille.npz"))
    print("grille", len(g.arrays()["T"]), "triangles")
