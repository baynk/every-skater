"""The line of glazed tiles below the coping of a pool: two courses of 125 mm, on every basin, bowl and pit that stands nearly upright under its coping. Found by the
level's own edges (kind coping), so it goes where the coping goes; cut to the drawn triangles, 2 mm in front of them, with their light (UV2).

The texture (textures.pool_tiles) is eight by eight tiles; every three tiles along the wall take another place in it, cut at a joint, so that no chip comes back
a metre on.  Writes work/art/geo/skin_tiles.npz and tiles.json.      .venv/bin/python -W ignore tools/art/tiles.py"""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import anchors
from anchors import UP, area2, unit
from paintwork import CONC
from world import WORK

SIDE, TILE = 0.125, 1.0
COURSES = 2
HIGH = COURSES * SIDE
BELOW = 0.058                       # metres below the lip: clear of the steel tube
OFF = 0.002                         # in front of the wall; what is painted or has run down lies at 3 mm, over it
STEP = 3 * SIDE
STEEP = 0.45                        # no flatter than this (the upward part of the normal)
WHERE = {"basin": "tile_pool", "plaza": "tile_pool", "hall": "tile_ox"}


class Band:
    def __init__(self, surface, seed=7, uv2=None, page=None, thin=None):
        self.s, self.rng = surface, np.random.default_rng(seed)
        self.uv2, self.page, self.thin = uv2, page, thin
        self.V, self.N, self.UV, self.UV2, self.C, self.T, self.S = [], [], [], [], [], [], []
        self.pieces, self.slots, self.n = [], [], 0
        self.keep = surface.only(CONC)

    def light(self, t, X):
        """Where in the lightmap a point of a drawn triangle is."""
        if self.uv2 is None or (self.thin is not None and self.thin[t]):
            return np.full((len(X), 2), -1.0)
        i = self.s.T[t]
        a, b, c = self.s.V[i]
        w = self.s.bary(a, b, c, X)
        e = w @ self.uv2[i]
        e[:, 0] += max(int(self.page[i[0]]), 0) if self.page is not None else 0
        return e

    def line(self, pts, slot, closed=False):
        """Along a coping. Returns the metres laid."""
        p = np.asarray(pts, float)
        if closed and np.linalg.norm(p[0] - p[-1]) > 1e-6:
            p = np.vstack([p, p[:1]])
        seg = np.linalg.norm(np.diff(p, axis=0), axis=1)
        p = p[np.concatenate([[True], seg > 1e-6])]
        seg = seg[seg > 1e-6]
        s = np.concatenate([[0], np.cumsum(seg)])
        L = s[-1]
        done = 0.0

        def at(x):
            k = min(int(np.searchsorted(s, x, side="right")) - 1, len(seg) - 1)
            return p[k] + (p[k + 1] - p[k]) * (x - s[k]) / seg[k]

        x = 0.0
        while x < L - 0.02:
            w = min(STEP, L - x)
            q = at(x + w / 2)
            d = unit(at(min(x + w, L)) - at(x))
            for sd in (1, -1):
                if self.piece(q, d * sd, w, slot, w > STEP - 1e-6):
                    done += w
            x += w
        return done

    def piece(self, q, d, w, slot, whole):
        """A stretch w wide below the point q of a coping that runs along d; the wall's face is to the side UP x d points to."""
        o = unit(np.cross(UP, d))
        f = self.s.on(q - UP * (BELOW + HIGH / 2) + o * 0.02, o, 0.25)
        if f is None or f.slot not in CONC or not -0.2 < f.n[1] < STEEP or f.n @ o < 0.5:
            return False
        f = anchors.frame(f.p, f.n, f.slot, f.tri, -d if np.cross(UP, f.n) @ d < 0 else d)
        top = (q - f.p) @ f.u - BELOW
        mid = (q - f.p) @ f.h
        x0, y0 = mid - w / 2, top - HIGH
        g = self.s.decal(f, (x0, y0, x0 + w, top), self.keep, off=OFF, depth=0.12)
        if sum(area2(xy) for _, _, xy, _ in g) < 0.5 * w * HIGH:
            return False
        n = round(TILE / SIDE)
        ou, ov = self.rng.integers(0, n) / n, self.rng.integers(0, n) / n
        if slot not in self.slots:
            self.slots.append(slot)
        a = self.n
        for X, nn, xy, t in g:
            k = len(X)
            self.V.append(X); self.N.append(nn)
            self.UV.append(np.column_stack([(xy[:, 0] - x0) / TILE + ou, (top - xy[:, 1]) / TILE + ov]))
            self.UV2.append(self.light(t, X - nn * OFF))
            self.C.append(np.tile([0.0, 0.0, 0.0, 0.5], (k, 1)))
            self.T.append(np.array([(0, i, i + 1) for i in range(1, k - 1)]) + self.n)
            self.S.append(np.full(k - 2, self.slots.index(slot)))
            self.n += k
        self.pieces.append((a, self.n, whole))
        return True

    def cull(self, gap=0.05):
        """Leave out what lies under something else that is drawn close in front of it."""
        if not self.T:
            return 0
        V, N, T = np.vstack(self.V), np.vstack(self.N), np.vstack(self.T)
        c, n = V[T].mean(1), N[T].mean(1)
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        t, i = self.s.R.cast(c + n * gap, -n, 4 * gap)
        bad = (t - gap < 0.0006) | (i < 0)
        self.T, self.S = [T[~bad]], [np.concatenate(self.S)[~bad]]
        return int(bad.sum())

    def arrays(self):
        z = lambda l, k: np.vstack(l) if l else np.zeros((0, k))
        return dict(V=z(self.V, 3), N=z(self.N, 3), UV=z(self.UV, 2), UV2=z(self.UV2, 2), COL=z(self.C, 4), T=np.vstack(self.T) if self.T else np.zeros((0, 3), int),
                    slot=np.concatenate(self.S) if self.S else np.zeros(0, int), slots=np.array(self.slots), pieces=self.pieces)


def main():
    P = anchors.Place()
    g = np.load(os.path.join(WORK, "geo", "world.npz"))
    b = Band(P, uv2=g["UV2"].astype(float), page=g["PAGE"], thin=g["tpage"] < 0)
    metres = {}
    for e in json.load(open(os.path.join(anchors.LEVEL, "edges.json"))):
        if e["kind"] == "coping" and e["zone"] in WHERE:
            m = b.line(e["pts"], WHERE[e["zone"]], e.get("closed", False))
            metres[e["zone"]] = round(metres.get(e["zone"], 0) + m, 2)
    under = b.cull()
    a = b.arrays()
    a.pop("pieces")
    out = os.path.join(WORK, "geo", "skin_tiles.npz")
    if len(a["T"]):
        np.savez_compressed(out, **a)
    elif os.path.exists(out):
        os.remove(out)
    json.dump(dict(metres={k: float(v) for k, v in metres.items()}, triangles=len(a["T"]), under=under), open(os.path.join(WORK, "geo", "tiles.json"), "w"))
    print("tiles below copings:", {k: float(v) for k, v in metres.items()}, len(a["T"]), "triangles;", under, "under something")


if __name__ == "__main__":
    main()
