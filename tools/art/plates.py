"""What is fixed to the walls that stand about the site: enamel plates with the names of its parts and its warnings, cast plates of the ties that hold old walls, swan-neck
lamps that have gone out. Called by dress.py after everything else it puts on walls; rules, no coordinates.

Which words: by the district of the ground before the wall. Where: every so many metres along a wall that is whole there, over head height where it is high enough; the same
words never twice in one view. Plates and ties stand out less than 5 cm, lamps hang 4 m over the ground or not at all (the level's own rule).
D.fixed is the list of what was put where (dress.json: fixed), for the tests, for the rust below (paintwork.py) and for what must keep clear of it."""
import json
import os

import numpy as np
from scipy.spatial import cKDTree

import cuts
import geometry
import proud
from hallfit import plate
from rays import Rays
from world import WORK

UP = np.array([0, 1.0, 0])
APART = 25.0                        # metres between two plates with the same words
SMALL = {"hydrant", "valve"}        # marks that may come again sooner
BIG = {"siren": 2.1, "gates": 1.9, "spillway": 1.9, "haul": 1.9, "tailrace": 1.9, "forebay": 1.9, "outfall": 1.9, "fishpass": 1.9, "weigh": 1.7, "name": 1.5}      # times their size on high walls
BOARDS = {
    "plaza": ["private", "weigh", "speed", "name", "hydrant"],
    "doubleset": ["steps", "private", "hydrant"],
    "forecourt": ["oil", "volts", "speed", "firept"],
    "basin": ["bathing", "forebay", "danger", "gates"],
    "penstocks": ["penstock1", "penstock2"],
    "spillway": ["gates", "spillway", "siren", "danger"],
    "haulroad": ["haul", "speed", "private", "hydrant"],
    "outfall": ["siren", "outfall", "flood", "danger"],
    "channel": ["siren", "tailrace", "danger"],
    "fishladder": ["fishpass", "fishing", "steps", "valve"],
    "terrace": ["tailrace", "siren", "flood", "valve"],
    "elbow": ["siren", "danger"],
}
WALLS = ["stone_wall", "brick_wall", "granite_ashlar", "granite", "granite_rust", "conc_board", "conc_wall", "conc_smooth", "brick_infill"]
SHADE = {"spillway": "steel_red", "haulroad": "steel_red", "outfall": "steel_red", "forecourt": "steel_yellow"}      # lamp shades wear the district's colour, the works' own elsewhere


SUN = np.array([-0.725, 0.391, 0.567])
MOTTOES = [(("THE RIVER", "LIGHTS", "THE TOWN"), "red"), (("POWER", "FOR MILL", "AND HOME"), "blue")]      # the parts of one, a bay to each, and what with
WIDE = 0.665                        # a motto's width: cap heights per letter, the spaces counted (letters.py), a little over


def stretches(good, us):
    """The runs of True: [(first place, last place)]."""
    out, st = [], None
    for k, g in enumerate(list(good) + [False]):
        if g and st is None:
            st = k
        if not g and st is not None:
            out.append((us[st], us[k - 1]))
            st = None
    return out


def ghost_bands(s, more):
    """Where the works' mottoes are painted: along the tops of the longest walls that the sun sees, over head height, a part to each bay between the piers.
    more: rays against what dress.py has put on the walls. [{text, w, u0, u1, y0, y1, cap, paint}]"""
    v = s.V[s.T[s.zone != s.zones.index("bounds")]].reshape(-1, 3) if "bounds" in s.zones else s.V
    mid = (v.min(0) + v.max(0)) / 2
    out, n = [], 0
    for w in s.walls(slots=["stone_wall"], min_len=30, min_h=3.5, min_area=90):
        if n >= len(MOTTOES) or w["n"] @ (mid - s.on(w, (w["u0"] + w["u1"]) / 2, 0)) < 0 or w["n"] @ SUN < 0.15:
            continue
        us = np.arange(w["u0"] + 0.5, w["u1"] - 0.4, 0.25)
        top = w["y1"] - 0.45
        t, i = s.R.cast(np.array([s.on(w, u, top, 0.7) for u in us]), (0, -1, 0), 40)
        clear = np.where(i >= 0, t, 0.0)
        ys = np.arange(top - 1.6, top + 0.01, 0.4)
        whole = s.flat(w, np.repeat(us[:, None], len(ys), 1), np.repeat(ys[None], len(us), 0), 0.4, 0.02).all(1)
        P = np.array([s.on(w, u, y, 0.4) for u in us for y in ys])
        shut = (more.cast(P, -w["n"], 0.398)[1] >= 0).reshape(len(us), len(ys)).any(1)
        bays = [q for q in stretches(whole & ~shut & (clear > 3.6), us) if q[1] - q[0] > 3.5]
        parts, paint = MOTTOES[n]
        best = None
        for k in range(len(bays) - len(parts) + 1):
            q = bays[k:k + len(parts)]
            if any(b[0] - a[1] > 1.8 for a, b in zip(q, q[1:])):
                continue
            c = min(clear[(us >= a) & (us <= b)].min() for a, b in q)
            cap = min([1.30, (c - 2.45) * 0.80] + [(b - a) * 0.97 / (len(p) * WIDE) for (a, b), p in zip(q, parts)])
            far = abs((q[0][0] + q[-1][1]) / 2 - (w["u0"] + w["u1"]) / 2)
            if cap >= 0.7 and (best is None or cap - 0.004 * far > best[0]):
                best = (cap - 0.004 * far, cap, q)
        if best is None:
            continue
        cap = best[1]
        for (a, b), p in zip(best[2], parts):
            half, m = len(p) * WIDE * cap / 2, (a + b) / 2
            out.append(dict(text=p, w=w, u0=m - half, u1=m + half, y0=top - cap * 1.12, y1=top, cap=cap, paint=paint))
        n += 1
    return out


def places(a, b, pitch):
    """Places along a run, about so far apart, never at its very ends."""
    n = max(1, int(round((b - a) / pitch)))
    return [a + (b - a) * (k + 0.5) / n for k in range(n)]


def choose(names, done, p, k):
    """The next of the names that is not near already; None if all are."""
    for j in range(len(names)):
        n = names[(k + j) % len(names)]
        far = 18.0 if n in SMALL else APART
        if all(m != n or np.linalg.norm(q - p) > far for m, q in done):
            return n
    return None


class Walls:
    """Where walls are whole, how high they stand over the ground before them, and what is on them already."""

    def __init__(self, D):
        self.D, self.s = D, D.s
        a = D.M.arrays()
        self.more = Rays(a["V"].astype(float), a["T"])
        self.words = []
        p = os.path.join(WORK, "geo", "paint.json")
        if os.path.exists(p):
            self.words = json.load(open(p)).get("words", [])
        self.ghosts = ghost_bands(D.s, self.more)
        D.ghosts = [dict(text=b["text"], p=D.s.on(b["w"], (b["u0"] + b["u1"]) / 2, (b["y0"] + b["y1"]) / 2).round(4).tolist(), n=[float(x) for x in b["w"]["n"]], w=float(b["u1"] - b["u0"]),
                         h=float(b["y1"] - b["y0"]), cap=float(b["cap"]), paint=b["paint"], zone=b["w"]["zone"]) for b in self.ghosts]
        self.words = [q for q in self.words if not any(q["text"] in m for m, _ in MOTTOES)]
        self.done = [(q["name"], np.array(q["p"])) for q in D.fixed if q["kind"] == "plate"]

    def ridden(self, p):
        """Is a place on a wall that is an obstacle (people ride up it)?"""
        if not hasattr(self, "walls"):
            import coats
            kind = {q["name"]: q["kind"] for q in self.D.meta["groups"].values()}
            self.walls = [b for n, b in coats.boxes().items() if kind[n] == "wall"]
        return any((p > lo - 0.25).all() and (p < hi + 0.25).all() for lo, hi in self.walls)

    def runs(self, w, step=0.5, dy=0.25):
        """Stretches of a wall before one district: (zone, us, top, ground) with the height to which it is whole at every u."""
        s = self.s
        us = np.arange(w["u0"] + 0.5, w["u1"] - 0.45, step)
        ys = np.arange(w["y0"] + 0.15, w["y1"] - 0.05, dy)
        if len(us) < 2 or not len(ys):
            return []
        ok = s.flat(w, np.repeat(us[:, None], len(ys), 1), np.repeat(ys[None], len(us), 0), 0.5, 0.02)
        top = np.where(ok.any(1), ys[len(ys) - 1 - np.argmax(ok[:, ::-1], 1)], np.nan)
        P = np.array([s.on(w, u, 0.0 if np.isnan(t) else t, 0.8) for u, t in zip(us, top)])
        t, i = s.R.cast(P, (0, -1, 0), 40)
        zone = [None if np.isnan(a) or k < 0 else s.zones[s.zone[k]] for a, k in zip(top, i)]
        ground = np.where(i >= 0, P[:, 1] - t, np.nan)
        out, a = [], 0
        for j in range(1, len(us) + 1):
            if j == len(us) or zone[j] != zone[a]:
                if zone[a] is not None and j - a >= 2:
                    out.append((zone[a], us[a:j], top[a:j], ground[a:j]))
                a = j
        return out

    def clear(self, w, u, y, pw, ph, m=0.06, proud=0.5):
        """Is the wall whole under a rectangle, with nothing on it."""
        U = np.array([u + f * (pw / 2 + m) for f in (-1, -0.5, 0, 0.5, 1)])
        Y = np.array([y + f * (ph / 2 + m) for f in (-1, 0, 1)])
        UU, YY = np.meshgrid(U, Y)
        if not self.s.flat(w, UU, YY, 0.5, 0.02).all():
            return False
        if cuts.covers([self.s.on(w, a, b) for a, b in zip(UU.ravel(), YY.ravel())], 0.15).any():          # what is drawn of the wall has a hole there
            return False
        P = np.array([self.s.on(w, a, b, proud) for a, b in zip(UU.ravel(), YY.ravel())])
        t, i = self.more.cast(P, -w["n"], proud - 0.002)
        if (i >= 0).any():
            return False
        t, i = self.s.R.cast(P, -w["n"], proud + 0.1)
        if (i < 0).any() or not all(self.s.slots[self.s.slot[k]] == w["slot"] for k in i):          # not across the joint of two things
            return False
        for b in self.ghosts:
            if abs(b["w"]["o"] - w["o"]) < 0.3 and b["w"]["n"] @ w["n"] > 0.99 and b["u0"] - pw / 2 - 0.15 < u < b["u1"] + pw / 2 + 0.15 and b["y0"] - ph / 2 - 0.1 < y < b["y1"] + ph / 2 + 0.1:
                return False
        c = self.s.on(w, u, y)
        for q in self.D.fixed:
            d = np.array(q["p"]) - c
            if abs(d @ w["n"]) < 0.3 and np.array(q["n"]) @ w["n"] > 0.9 and max(abs(d @ w["u"]) - (pw + q["w"]) / 2, abs(d[1]) - (ph + q["h"]) / 2) < 0.12:
                return False
        for q in self.words:
            d = np.array(q["p"]) - c
            if abs(d @ w["n"]) < 0.1 and abs(d @ w["u"]) < q["r"] + pw / 2 + 0.1 and abs(d[1]) < q["cap"] / 2 + ph / 2 + 0.1:
                return False
        return True


def fix(D, kind, name, w, u, y, pw, ph, proud, zone, **more):
    D.fixed.append(dict(kind=kind, name=name, p=D.s.on(w, u, y).round(4).tolist(), n=[float(x) for x in w["n"]], w=float(pw), h=float(ph), proud=proud, zone=zone, **more))


def fit(D):
    W = Walls(D)
    s = D.s
    walls = [w for w in s.walls(slots=WALLS, min_len=2.4, min_h=1.2, min_area=4) if D.inner(w) or w["zone"] != "bounds"]
    runs = [(w, *r) for w in walls for r in W.runs(w) if r[0] in BOARDS]
    racks(D, W, walls)
    boards(D, W, runs)
    ties(D, W, runs)
    lamps(D, W, runs)


def boards(D, W, runs):
    """Enamel plates."""
    s = D.s
    count, small = {}, {}
    for w, zone, us, top, ground in sorted(runs, key=lambda r: -(r[2][-1] - r[2][0])):
        h = top - ground
        if np.nanmedian(h) < 1.35 or us[-1] - us[0] < 1.6:
            continue
        for at in places(us[0] - 0.25, us[-1] + 0.25, 6.5 if w["slot"] == "brick_wall" else 10.5):
            for d in (0.0, 0.7, -0.7, 1.4, -1.4, 2.2, -2.2, 3.2, -3.2):
                u = at + d
                if not us[0] - 0.2 < u < us[-1] + 0.2:
                    continue
                j = int(np.argmin(np.abs(us - u)))
                k = count.get(zone, 0)
                names = [n for n in BOARDS[zone] if n not in SMALL or small.get(zone, 0) < 3]
                name = choose(names, W.done, s.on(w, u, ground[j] + 2.3), k)
                if name is None:
                    continue
                q = D.signs[name]
                sc = 1.0 if name in SMALL or h[j] < 3.0 else (BIG.get(name, 1.4) if h[j] >= 4.0 else 1 + (BIG.get(name, 1.4) - 1) * 0.5)
                pw, ph = q["size"][0] * sc, q["size"][1] * sc
                y = ground[j] + (1.15 if name in SMALL else 2.72 if name == "flood" and h[j] > 2.9 else 2.25 + ph / 2 + 0.10 if h[j] >= 3.2 else min(1.40, h[j] - ph / 2 - 0.22))
                if y + ph / 2 > top[j] - 0.10 or y - ph / 2 < ground[j] + 0.35 or not W.clear(w, u, y, pw, ph):
                    continue
                if choose([name], W.done, s.on(w, u, y), 0) is None or (y - ph / 2 < ground[j] + 2.0 and W.ridden(s.on(w, u, y))):
                    continue
                plate(D, w, u, y, name, 0.010, sc)
                D.fixed[-1]["zone"] = zone
                W.done.append((name, s.on(w, u, y)))
                count[zone] = k + 1
                small[zone] = small.get(zone, 0) + (name in SMALL)
                break


def racks(D, W, walls):
    """Hooks for the spare trash racks along the wall that kept them, and its plate: above where wheels go, flat as everything on walls."""
    names = {q["name"]: int(k) for k, q in D.meta["groups"].items()}
    if "Rack Wall" not in names:
        return
    c = np.array(next(q["pos"] for q in D.meta["spots"] if q["name"] == "Rack Wall"), float)
    for w in sorted(walls, key=lambda w: -w["area"]):
        if w["slot"] != "brick_wall" or w["n"] @ SUN < 0.15 or abs(c @ w["n"] - w["o"]) > 0.6 or not w["u0"] - 0.5 < c @ w["u"] < w["u1"] + 0.5 or w["u1"] - w["u0"] > 12:
            continue
        ground = D.s.R.cast([D.s.on(w, (w["u0"] + w["u1"]) / 2, w["y1"] - 0.2, 0.7)], (0, -1, 0), 9)[0][0]
        y = min(w["y1"] - 0.15, w["y1"] - 0.2 - ground + 2.22)
        L = w["u1"] - w["u0"]
        at = [w["u0"] + L * (k + 0.5) / 6 for k in range(6)]
        n = 0
        for k, u in enumerate(at):
            if not W.clear(w, u, y - 0.04, 0.10, 0.34, 0.02):
                continue
            hook(D, w, u, y)
            fix(D, "hook", "hook %d" % (k + 1), w, u, y - 0.03, 0.10, 0.34, 0.046, w["zone"])
            n += 1
        q = D.signs["racks"]
        for u in ((at[2] + at[3]) / 2, (at[1] + at[2]) / 2):
            if W.clear(w, u, y, *q["size"], 0.03):
                plate(D, w, u, y, "racks", 0.010, 1.0)
                break
        D.count("rack hooks", n)
        return


def hook(D, w, u, y):
    """A strap with two bolts and a hook of round iron below it, 4.6 cm out at the most."""
    s, M = D.s, D.M
    col = D.col()
    M.box(s.on(w, u, y, 0.004), w["u"], UP, w["n"], (0.062, 0.22, 0.008), "iron", col, ("-z",), 0.002)
    for b in (-0.08, 0.075):
        M.lathe(s.on(w, u, y + b, 0.008), w["n"], [(0.013, 0.0), (0.013, 0.008), (0.006, 0.011), (0.0, 0.011)], "iron", 6, col, up=UP, smooth=20)
    M.tube([s.on(w, u, y + a, d) for a, d in ((-0.02, 0.012), (-0.09, 0.016), (-0.145, 0.018), (-0.172, 0.026), (-0.165, 0.034), (-0.12, 0.0345), (-0.095, 0.0345))], 0.0115, "iron", 8, col)


def ties(D, W, runs):
    """Cast crosses where a tie rod comes through, one row over head height."""
    s = D.s
    n = 0
    for w, zone, us, top, ground in runs:
        if w["slot"] not in ("stone_wall", "brick_wall") or us[-1] - us[0] < 5:
            continue
        h = top - ground
        for at in places(us[0] + 0.6, us[-1] - 0.6, 3.7):
            j = int(np.argmin(np.abs(us - at)))
            if h[j] < 3.9:
                continue
            y = float(np.nanmedian(ground)) + (3.35 if h[j] < 6 else 4.4)
            r = 0.19
            if y + r > top[j] - 0.15 or not W.clear(w, at, y, 2 * r, 2 * r, 0.05):
                continue
            cross(D, w, at, y, r)                                      # (round ones on stone looked like balls without a bracket)
            fix(D, "tie", "tie", w, at, y, 2 * r, 2 * r, 0.046, zone, round=True)
            n += 1
    D.count("tie plates", n)


def disc(D, w, u, y, r):
    D.M.lathe(D.s.on(w, u, y), w["n"], [(r, 0.0), (r, 0.011), (r * 0.93, 0.018), (r * 0.36, 0.022), (r * 0.30, 0.034), (r * 0.17, 0.034), (r * 0.17, 0.046), (0.0, 0.046)], "iron", 18, D.col(), up=UP, smooth=30)


def cross(D, w, u, y, r):
    s = D.s
    for k in (1, -1):
        a = (w["u"] * k + UP) / np.sqrt(2)
        b = (UP - w["u"] * k) / np.sqrt(2)
        if np.cross(a, b) @ w["n"] < 0:
            b = -b
        D.M.box(s.on(w, u, y, 0.012 + (0.004 if k > 0 else 0.0)), a, b, w["n"], (2 * r * 0.97, 0.062, 0.024), "iron", D.col(), ("-z",), 0.005)
    D.M.lathe(s.on(w, u, y, 0.027), w["n"], [(0.034, 0.0), (0.034, 0.012), (0.018, 0.012), (0.016, 0.019), (0.0, 0.019)], "iron", 6, D.col(), up=UP, smooth=20)


def lamps(D, W, runs):
    """Swan-neck lamps, out since the works were: on walls high enough for them."""
    s = D.s
    n = 0
    for w, zone, us, top, ground in runs:
        if us[-1] - us[0] < 4 or w["slot"] not in ("stone_wall", "brick_wall", "granite_ashlar", "granite", "granite_rust"):
            continue
        for at in places(us[0] - 0.25, us[-1] + 0.25, 13.0):
            for d in (0.0, 1.0, -1.0, 2.0, -2.0):
                u = at + d
                if not us[0] < u < us[-1]:
                    continue
                j = int(np.argmin(np.abs(us - u)))
                y = ground[j] + 4.29
                if not y + 0.14 < top[j] + 0.2 or not W.clear(w, u, y - 0.06, 0.24, 0.30, 0.03, 0.9) or not high_enough(D, w, u, y - 0.24):
                    continue
                swan(D, w, u, y, SHADE.get(zone, "steel_works"))
                fix(D, "lamp", "lamp", w, u, y, 0.5, 0.6, 0.86, zone, low=-0.24)
                n += 1
                break
    D.count("swan-neck lamps", n)


def high_enough(D, w, u, y):
    """Is y 4 m over the ground all round before the wall, and whatever hangs there out of reach of everything that is ridden: a ledge beside it, the wall's own top."""
    P = np.array([D.s.on(w, u + a, y, d) for a in (-1.2, 0, 1.2) for d in (0.15, 0.5, 0.9, 1.4)])
    t, i = D.s.R.cast(P, (0, -1, 0), 30)
    if not ((i < 0) | (t > 4.0)).all():
        return False
    Q = np.array([D.s.on(w, u, y + b, a) for a, b in ((0.02, 0.0), (0.02, 0.25), (0.25, 0.1), (0.45, 0.5), (0.65, 0.0), (0.88, 0.0))])
    return bool(ridden().query(Q)[0].min() > proud.REACH + 0.06)


def ridden():
    """Everything that can be stood on and is within anybody's reach (proud.py), a point about every metre."""
    if not hasattr(ridden, "tree"):
        col, tri = geometry.collision()
        g = geometry.walkable(col, tri, proud.NOBODY)
        ridden.tree = cKDTree(g[g[:, 1] < proud.TOP])
    return ridden.tree


def swan(D, w, u, y, shade):
    """A cast rose on the wall, a bent pipe, an enamelled shade white inside, a dead bulb. Its lowest point is 0.24 m below y."""
    s, M = D.s, D.M
    col = D.col()
    M.lathe(s.on(w, u, y), w["n"], [(0.085, 0.0), (0.085, 0.010), (0.040, 0.022), (0.028, 0.040)], "gutter", 16, col, up=UP, smooth=35)
    q = [(0.00, 0.00), (0.14, 0.015), (0.26, 0.09), (0.36, 0.19), (0.47, 0.245), (0.57, 0.215), (0.63, 0.13), (0.645, 0.02)]
    M.tube([s.on(w, u, y + b, a) for a, b in q], 0.0165, "gutter", 8, col)
    M.tube([s.on(w, u, y - 0.16, 0.0), s.on(w, u, y - 0.10, 0.16), s.on(w, u, y + 0.035, 0.205)], 0.008, "gutter", 6, col)          # a stay
    c = s.on(w, u, y + 0.03, 0.645)
    M.lathe(c, -UP, [(0.0, 0.0), (0.042, 0.0), (0.046, 0.055), (0.072, 0.085), (0.195, 0.175), (0.215, 0.200), (0.215, 0.206)], shade, 20, col, up=w["n"], smooth=40)
    M.lathe(c, -UP, [(0.212, 0.2055), (0.192, 0.180), (0.070, 0.092), (0.0, 0.088)], "steel_cream", 20, col, up=w["n"], smooth=40)
    M.lathe(c, -UP, [(0.020, 0.088), (0.022, 0.120), (0.042, 0.160), (0.044, 0.185), (0.030, 0.212), (0.0, 0.222)], "steel_cream", 10, col, up=w["n"], smooth=60)
