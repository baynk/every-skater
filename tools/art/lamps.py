"""Bulkhead lamps under the ceilings of low dark rooms: flush fittings (within the 5 cm rule) that are lit. Called by dress.py.

Writes work/art/geo/lamps.json for the bake (jobs L and PL in bl_bake.py)."""
import json
import os

import numpy as np

from world import LEVEL, WORK

UP = np.array([0, 1.0, 0])
# how strong the one in the draft trench is (it hangs a hand over the throat through which one rides: a red bulb there filled the whole picture for a second,
# and mercury bulbs at the ends of the Undercroft turned whoever rode there green. Now all of them are plain bulbs)
TRENCH = 0.30
# the stretch between the draft trench and the wall over against it has no light of its own but the rectifier's (game/src/art/rectifier.gd): x from, to
DARK = (23.5, 35.5)
# but lamps that are off, until somebody comes (game/src/art/lamps_ahead.gd: their glass and light; here are the rings and bars; the bake knows nothing of them): x, z
AHEAD = [(29.0, -3.2), (27.3, -1.0), (30.7, -1.0), (26.7, 1.6), (31.4, 1.6), (26.9, 4.6), (31.0, 4.8), (28.4, 7.0), (32.2, 7.6), (35.2, 7.6)]


def fit(D):
    s = D.s
    meta = json.load(open(os.path.join(LEVEL, "meta.json")))
    out = []
    for v in meta.get("volumes", []):
        if v.get("reverb") not in ("tunnel", "pipe"):
            continue
        pipe = v["reverb"] == "pipe"
        lo, hi = np.array(v["box"][0], float), np.array(v["box"][1], float)
        ax = 0 if hi[0] - lo[0] > hi[2] - lo[2] else 2
        cr = 2 - ax
        L = hi[ax] - lo[ax]
        n = max(1, int(round(L / (3.5 if pipe else 6.2))))
        for k in range(n):
            for tr in (0.0, 0.5, -0.5, 1.0, -1.0):
                p = np.zeros(3)
                p[ax] = lo[ax] + L * (k + 0.5) / n + tr
                p[cr] = lo[cr] + (hi[cr] - lo[cr]) * (0.5 if hi[cr] - lo[cr] < 6 else (0.30 if k % 2 else 0.66))
                p[1] = (lo[1] + hi[1]) / 2 + 0.3
                t, i = s.R.cast([p], (0, 1, 0), 6)
                if i[0] < 0 or s.N[i[0], 1] > -0.95 or t[0] > 2.6:
                    continue
                c = p + UP * t[0]
                off = np.array([[0.22, 0], [-0.22, 0], [0, 0.22], [0, -0.22]]) * (0.35 if pipe else 1.0)     # the crown of a pipe is round
                q = np.array([p + [a, 0, b] for a, b in off])
                t2, i2 = s.R.cast(q, (0, 1, 0), 6)
                if np.any(i2 < 0) or np.any(np.abs(t2 - t[0]) > 0.01):
                    continue
                if DARK[0] < c[0] < DARK[1] and not pipe:
                    break
                lamp(D, c, ax)
                out.append(dict(p=(c - UP * 0.10).round(4).tolist(), room=v["name"], w=0.22 if pipe else TRENCH if "trench" in v["name"].lower() else 0.8))
                break
        if not pipe and "undercroft" in v["name"].lower():
            for x, z in AHEAD:
                q = np.array([[x, 0.6, z]])
                t, i = s.R.cast(q, (0, 1, 0), 6)
                if i[0] >= 0 and s.N[i[0], 1] < -0.95:
                    lamp(D, q[0] + UP * t[0], 0, glass=False)
            out += vaults(D, v["name"], lo, hi, out)
            pipes(D, v["name"], lo, hi)
            leads(D, hi)
    out += [dict(p=q, room="hall", w=0.9, cone=140) for q in getattr(D, "lit", [])]      # the pendants that still burn
    json.dump(out, open(os.path.join(WORK, "geo", "lamps.json"), "w"))
    D.count("bulkhead lamps", len(out))


VAULT = (2.16, 1.08)                                                # metres along and across
DAY = (0.80, 0.92, 1.06)


def vaults(D, room, lo, hi, lit):
    """Pavement lights: iron gratings of glass lenses let into the deck over a cellar, as streets have them, through which day comes down. Flush on both sides.
    Returns what the bake has of them (a cool field each)."""
    s = D.s
    out = []
    ax = 0 if hi[0] - lo[0] > hi[2] - lo[2] else 2
    for x in np.arange(lo[ax] + 3.0, hi[ax] - 3.0, 4.6):
        for f in (0.22, 0.30, 0.38, 0.14):
            c = np.zeros(3)
            c[ax], c[2 - ax] = x, lo[2 - ax] + (hi[2 - ax] - lo[2 - ax]) * f
            c[1] = (lo[1] + hi[1]) / 2 + 0.3
            w, h = VAULT[0] / 2 + 0.08, VAULT[1] / 2 + 0.08
            q = np.array([c + ([a * w, 0, b * h] if ax == 0 else [b * h, 0, a * w]) for a in (-1, -0.5, 0, 0.5, 1) for b in (-1, 0, 1)])
            t, i = s.R.cast(q, (0, 1, 0), 6)
            if (i < 0).any() or np.abs(t - t[0]).max() > 0.004 or (s.N[i, 1] > -0.95).any():
                continue
            y = c[1] + t[0]
            if DARK[0] < c[0] < DARK[1]:
                break
            if any(np.hypot(*(np.array(o["p"])[[0, 2]] - c[[0, 2]])) < 1.9 for o in lit + out if o["room"] == room):
                continue
            # over it: the deck, open and plain
            up = q + UP * (y + 6.0 - q[:, 1:2])
            t2, i2 = s.R.cast(up, (0, -1, 0), 6.5)
            top = up[:, 1] - t2
            plain = (i2 >= 0).all() and np.abs(top - top[0]).max() < 0.004 and 0.05 < top[0] - y < 0.8 and (s.N[i2, 1] > 0.999).all()
            for yy, d in ((y - 0.014, -1), (top[0] + 0.004, 1)) if plain else ((y - 0.014, -1),):
                p = np.array([c[0], yy, c[2]])
                a, b = np.array([1.0, 0, 0]) * (VAULT[0] / 2), np.array([0, 0, 1.0]) * (VAULT[1] / 2)
                if ax == 2:
                    a, b = np.array([0, 0, 1.0]) * (VAULT[0] / 2), np.array([1.0, 0, 0]) * (VAULT[1] / 2)
                r = [p - a - b, p + a - b, p + a + b, p - a + b]
                n = np.array([0, float(d), 0])
                if np.cross(r[1] - r[0], r[3] - r[0])[1] * d < 0:
                    r = [r[1], r[0], r[3], r[2]]
                    uv = [(VAULT[0], 0), (0, 0), (0, VAULT[1]), (VAULT[0], VAULT[1])]
                else:
                    uv = [(0, 0), (VAULT[0], 0), (VAULT[0], VAULT[1]), (0, VAULT[1])]
                D.M.quad(*r, "vault", (0.0 if d > 0 else 1.0, 0, 0, float(D.rng.random()) if hasattr(D, "rng") else 0.3), uv, n)
            out.append(dict(p=(np.array([c[0], y - 0.06, c[2]])).round(4).tolist(), room=room, w=0.26, color=list(DAY), area=[VAULT[0] if ax == 0 else VAULT[1], VAULT[1] if ax == 0 else VAULT[0]]))
            break
    D.count("pavement lights", len(out))
    return out


def pipes(D, room, lo, hi):
    """Pipes and conduits clipped up under the deck of a cellar, all its length, within the 5 cm rule; they stop where the deck is not flat."""
    s, M = D.s, D.M
    ax = 0 if hi[0] - lo[0] > hi[2] - lo[2] else 2
    n = 0
    for f, r, slot in ((0.055, 0.0225, "pipe_red"), (0.066, 0.0225, "pipe_green"), (0.076, 0.011, "conduit"), (0.081, 0.011, "conduit"), (0.93, 0.0225, "pipe_green"), (0.942, 0.011, "conduit")):
        x = np.arange(lo[ax] + 0.4, hi[ax] - 0.4, 0.5)
        q = np.zeros((len(x), 3))
        q[:, ax], q[:, 2 - ax], q[:, 1] = x, lo[2 - ax] + (hi[2 - ax] - lo[2 - ax]) * f, (lo[1] + hi[1]) / 2 + 0.3
        t, i = s.R.cast(q, np.tile([0, 1.0, 0], (len(q), 1)), 5)
        ok = (i >= 0) & (s.N[np.maximum(i, 0), 1] < -0.95) & (np.abs(t - np.median(t[i >= 0])) < 0.004)
        k = 0
        while k < len(x):
            if not ok[k]:
                k += 1
                continue
            e = k
            while e + 1 < len(x) and ok[e + 1]:
                e += 1
            if e - k >= 3:
                p = q[[k, e]].copy()
                p[:, 1] = q[k, 1] + t[k] - r - 0.0035
                M.tube(p, r, slot, 8, (0, 0, 0, float(D.rng.random())), caps=True)
                n += 1
                for j in range(k + 1, e, 4):
                    c = q[j].copy()
                    c[1] = q[k, 1] + t[k] - r - 0.002
                    d = np.zeros(3)
                    d[ax] = 1.0
                    M.box(c, (1.0, 0, 0), UP, (0, 0, 1.0), (0.03 if ax == 0 else 2 * r + 0.012, 2 * r + 0.006, 2 * r + 0.012 if ax == 0 else 0.03), "steel_dark", (0, 0, 0, 0.3), ("+y",))
            k = e + 1
    D.count("pipes under the deck", n)


# what leads to the rectifier's cell (game/src/art/rectifier.gd): its opening in the wall, x from, to, top
CELL = (28.0, 30.2, 2.02)


def leads(D, hi):
    """Lead-covered cables and conduits from the cell up the wall and along under the deck to the hall, on cleats, within the 5 cm rule; a plate that warns on each side of it."""
    s, M = D.s, D.M
    n = 0
    z0 = None
    for x, r, slot in ((28.42, 0.022, "conduit"), (28.50, 0.022, "conduit"), (28.58, 0.022, "conduit"), (29.62, 0.016, "pipe_red"), (29.70, 0.016, "conduit"), (30.00, 0.011, "conduit")):
        t, i = s.R.cast([(x, 2.12, hi[2] - 2.0)], (0, 0, 1), 4)
        if i[0] < 0 or s.N[i[0], 2] > -0.95:
            continue
        zw = hi[2] - 2.0 + t[0] - r - 0.003
        up, j = s.R.cast([(x, 1.6, zw - 0.4)], (0, 1, 0), 3)
        if j[0] < 0:
            continue
        yc = 1.6 + up[0] - r - 0.003
        # along under the deck, as far as it is flat
        zs = np.arange(zw, -4.0, -0.25)
        t2, i2 = s.R.cast(np.array([(x, 1.6, z) for z in zs]), (0, 1, 0), 3)
        flat = (i2 >= 0) & (np.abs(1.6 + t2 - (yc + r + 0.003)) < 0.004)
        k = int(np.argmax(~flat)) if (~flat).any() else len(zs)
        if k < 4:
            continue
        a = 0.05
        M.tube(np.array([(x, CELL[2] - 0.01, zw), (x, yc - a, zw), (x, yc - a * 0.3, zw - a * 0.3), (x, yc, zw - a), (x, yc, zs[k - 1])]), r, slot, 8, (0, 0, 0, float(D.rng.random())), caps=True)
        for m in range(2, k - 1, 5):
            M.box((x, yc, zs[m]), (1.0, 0, 0), UP, (0, 0, 1.0), (2 * r + 0.012, 2 * r + 0.006, 0.03), "steel_dark", (0, 0, 0, 0.3), ("+y",))
        n += 1
    D.count("leads to the rectifier", n)
    import hallfit
    for w in s.walls(slots=["conc_board"], min_len=3.0, min_h=0.8, min_area=3.0):
        if w["n"][2] > -0.9 or abs(w["o"] + hi[2]) > 0.1:
            continue
        for x, y, name, sc in ((CELL[1] + 0.62, 1.52, "volts", 1.15), (CELL[0] - 1.15, 1.52, "admit", 1.0)):
            u = float(np.dot((x, 0, 0), w["u"]))
            if w["u0"] + 0.4 < u < w["u1"] - 0.4 and w["y0"] < y - 0.3 and y + 0.3 < w["y1"] + 0.4:
                hallfit.plate(D, w, u, y, name, 0.010, sc)


def lamp(D, c, ax, glass=True):
    """Cast ring, ribbed glass, three bars; 4.6 cm proud."""
    M = D.M
    col = (0, 0, 0, 0.3)
    M.lathe(c, (0, -1, 0), [(0.165, 0.0), (0.165, 0.012), (0.155, 0.020), (0.135, 0.026), (0.120, 0.026)], "steel_dark", 24 if glass else 14, col)
    if glass:
        M.lathe(c, (0, -1, 0), [(0.122, 0.010), (0.112, 0.030), (0.085, 0.038), (0.045, 0.0425), (0.004, 0.0435)], "glow", 20, col)
    d = np.zeros(3)
    d[ax] = 1.0
    e = np.cross(d, UP)
    for o in (-0.055, 0.0, 0.055):
        w = np.sqrt(0.14 ** 2 - o ** 2)
        pts = [c + e * o + d * w * f - UP * h for f, h in ((-1.0, 0.020), (-0.75, 0.042), (0.0, 0.0465), (0.75, 0.042), (1.0, 0.020))]
        M.tube(pts, 0.0035, "steel_dark", 5 if glass else 3, col)
    if not glass:
        return
    # its conduit runs along the ceiling to the nearest wall it can reach
    R = D.s.R
    best = None
    for v in (e, -e, d, -d):
        o = c + v * 0.16 - UP * 0.012
        t, i = R.cast([o], v, 16.0)
        if i[0] < 0 or abs(R.N[i[0]] @ v) < 0.9:
            continue
        x = np.arange(0.1, t[0] - 0.05, 0.4)
        up, _ = R.cast(o + x[:, None] * v, UP, 0.5) if len(x) else (np.zeros(0), None)
        if len(x) and np.abs(up - 0.012).max() < 0.004 and (best is None or t[0] < best[0]):
            best = (t[0], o, v)
    if best is not None:
        M.tube([best[1], best[1] + best[2] * best[0]], 0.011, "conduit", 6, col)
