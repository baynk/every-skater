"""What is fixed to the walls and roof of a machine hall, and the plates and gauges round the site. Called by dress.py; rules, no coordinates."""
import json
import os

import numpy as np

from meshkit import Mesh
from world import WORK

UP = np.array([0, 1.0, 0])


def components_of(s, slots, zone=None):
    """Welded pieces of these slots: list of dicts lo hi tris slot area."""
    from charts import components
    from dress import weld
    k = np.isin(s.slot, [s.slots.index(x) for x in slots if x in s.slots])
    if zone:
        k &= s.zone == s.zones.index(zone)
    idx = np.flatnonzero(k)
    if not len(idx):
        return []
    T = weld(s.V, s.T[idx])
    lab = components(T, int(T.max()) + 1)
    out = []
    for l in np.unique(lab):
        t = idx[lab == l]
        p = s.V[s.T[t]].reshape(-1, 3)
        out.append(dict(lo=p.min(0), hi=p.max(0), tris=t, slot=s.slots[s.slot[t[0]]], area=float(s.A[t].sum())))
    return out


def plate(D, w, u, y, name, d=0.010, scale=1.0, M=None):
    """An enamel plate or dial from the signs atlas, its middle at (u, y) on a wall."""
    q = D.signs[name]
    pw, ph = q["size"][0] * scale, q["size"][1] * scale
    u0, v0, u1, v1 = q["uv"]
    M = M or D.M
    c = (1, 1, 1, 1)
    if q["round"]:
        n = 28
        th = np.linspace(0, 2 * np.pi, n, endpoint=False)
        P = [D.s.on(w, u + np.cos(t) * pw / 2, y + np.sin(t) * ph / 2, d) for t in th]
        uv = [((u0 + u1) / 2 + np.cos(t) * (u1 - u0) / 2 * 0.985, (v0 + v1) / 2 - np.sin(t) * (v1 - v0) / 2 * 0.985) for t in th]
        M.add(P, w["n"], uv, [(0, i, i + 1) for i in range(1, n - 1)], "p_signs", c)
        B = [D.s.on(w, u + np.cos(t) * pw / 2, y + np.sin(t) * ph / 2, 0) for t in th]
        for k in range(n):
            j = (k + 1) % n
            M.quad(B[k], B[j], P[j], P[k], "steel_dark", (0, 0, 0, 0.2))
    else:
        P = [D.s.on(w, u + a * pw / 2, y + b * ph / 2, d) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        M.add(P, w["n"], [(u0, v1), (u1, v1), (u1, v0), (u0, v0)], [(0, 1, 2), (0, 2, 3)], "p_signs", c)
        B = [D.s.on(w, u + a * pw / 2, y + b * ph / 2, 0) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        for k in range(4):
            j = (k + 1) % 4
            M.quad(B[k], B[j], P[j], P[k], "steel_dark", (0, 0, 0, 0.2))
    D.count("plates")
    if d <= 0.02 and "n" in w and abs(w["n"][1]) < 0.01:
        D.fixed.append(dict(kind="plate", name=name, p=D.s.on(w, u, y).round(4).tolist(), n=[float(x) for x in w["n"]], w=float(pw), h=float(ph), proud=float(d), zone=w.get("zone", ""), round=bool(q["round"])))


def dial(D, w, u, y, name, d, scale=1.0, depth=0.04):
    """An instrument: a short drum with a bezel, the face in it."""
    q = D.signs[name]
    r = q["size"][0] * scale / 2
    b = D.s.on(w, u, y, d)
    D.M.lathe(b, w["n"], [(r * 1.10, 0), (r * 1.10, depth), (r * 1.04, depth + 0.006), (r * 0.99, depth + 0.002), (r * 0.98, depth - 0.006)], "brass_dull" if scale < 2 else "steel_dark", 28, D.col(), up=w["u"])
    plate(D, w, u, y, name, d + depth - 0.006, scale * 0.985)


def insulator(D, b, n, up, L=0.12, r=0.035, slot="porcelain"):
    prof = [(r * 0.5, 0)]
    k = 3
    for i in range(k):
        z = L * (0.12 + 0.26 * i)
        prof += [(r * 0.5, z), (r, z + L * 0.07), (r * 0.95, z + L * 0.12), (r * 0.5, z + L * 0.18)]
    prof += [(r * 0.5, L * 0.92), (r * 0.42, L), (0.0, L)]
    D.M.lathe(b, n, prof, slot, 10, D.col(), up=up, smooth=50)


def fit(D):
    D.signs = json.load(open(os.path.join(WORK, "geo", "signs.json")))
    s = D.s
    rooms = [v for v in D.meta.get("volumes", []) if (np.array(v["box"][1]) - np.array(v["box"][0]))[1] > 9]
    for v in rooms:
        hall(D, np.array(v["box"][0]), np.array(v["box"][1]))
    crane(D)
    for g in generators(D):
        dress_generator(D, *g)
    plates(D)


def room_walls(D, lo, hi):
    s = D.s
    out = []
    c = (lo + hi) / 2
    for w in s.walls(slots=["plaster"], min_len=8, min_h=3, min_area=20):
        p = s.on(w, (w["u0"] + w["u1"]) / 2, w["y0"])
        if np.all(p[[0, 2]] > lo[[0, 2]] - 0.5) and np.all(p[[0, 2]] < hi[[0, 2]] + 0.5) and w["n"] @ (c - p) > 0:
            out.append(w)
    return out


def span(D, w, y0, y1, want, step=0.1, tol=0.03):
    """Longest clear stretch of a wall between two heights, as (u0, u1)."""
    g = D.gaps(w, y0, y1, step)
    return max(g, key=lambda x: x[1] - x[0]) if g else None


def free_of_reach(D, w, spans, y, lo, hi, reach=3.6):
    """The parts of spans along a wall that are further than reach from any floor in the room in front of it, and two metres over any behind it."""
    s = D.s
    u = np.arange(w["u0"], w["u1"] + 0.01, 0.5)
    d = np.arange(0.3, reach + 0.5, 0.5)
    U, Q = np.meshgrid(u, d, indexing="ij")
    P = np.array([s.on(w, a, y, b) for a, b in zip(U.ravel(), Q.ravel())])
    t, i = s.R.cast(P, (0, -1, 0), 12)
    h = np.where(i >= 0, y - t, -99).reshape(U.shape)
    ok = np.ones(len(u), bool)
    back = s.R.cast(np.array([s.on(w, a, y, -b) for a in u for b in (0.9, 1.2)]), (0, -1, 0), 2.02)[1].reshape(-1, 2).max(1) >= 0
    for k in range(len(u)):
        if back[np.abs(u - u[k]) < 1.01].any():
            ok[k] = False
            continue
        near = np.abs(u - u[k]) < reach
        r = np.sqrt((u[near] - u[k])[:, None] ** 2 + (d - 0.17)[None] ** 2 + (y - h[near]) ** 2)
        ok[k] = r.min() > reach
    out = []
    for a, b in spans:
        k = np.flatnonzero((u > a) & (u < b))
        run = None
        for j in list(k) + [None]:
            if j is not None and ok[j]:
                run = (run or (max(a, u[j]), 0))[0], min(b, u[j])
            else:
                if run and run[1] - run[0] > 0.5:
                    out.append(run)
                run = None
    return out


def hall(D, lo, hi):
    s = D.s
    ws = room_walls(D, lo, hi)
    if not ws:
        return
    floor = min(s.ground(x, z, hi[1] - 5)[0] or 99 for x, z in [((lo[0] + hi[0]) / 2 + a, (lo[2] + hi[2]) / 2 + b) for a in (-18, 18) for b in (-9.5, 9.5)])
    floor = max(floor, np.median([D.above(w, (w["u0"] + w["u1"]) / 2 + k, w["y1"] - 1, 0.6) * -1 + w["y1"] - 1 for w in ws for k in (-3, 0, 3)]))
    long_ = sorted((w for w in ws if w["u1"] - w["u0"] > 30), key=lambda w: w["n"][2])
    gable = [w for w in ws if w["u1"] - w["u0"] <= 30]
    # --- bus bars and pipes along the long walls, over head height
    for j, w in enumerate(long_):
        base = floor + 4.45                                           # two metres over the deck on the other side of the wall, under the sills
        for k, yy in enumerate((base, base + 0.14, base + 0.28)):
            for a, b in free_of_reach(D, w, D.gaps(w, yy - 0.05, yy + 0.05, 0.1), base, lo, hi) if w["n"][2] > 0 else []:
                if b - a < 4:
                    continue
                D.M.bar(s.on(w, a + 0.2, yy, 0.17), s.on(w, b - 0.2, yy, 0.17), UP, w["n"], 0.06, 0.010, "copper_bar", D.col(), True)
                for u in np.arange(a + 0.5, b - 0.3, 1.25):
                    insulator(D, s.on(w, u, yy, 0.0), w["n"], UP, 0.165, 0.042)
        rail = [b for b in getattr(D, "rails_y", [])]
        # cooling pipes under the runway
        for yy, r, slot in ((w["y1"] - 1.93, 0.085, "pipe_green"), (w["y1"] - 2.16, 0.045, "pipe_red")):
            for a, b in D.gaps(w, yy - 0.15, yy + 0.15, 0.1):
                if b - a < 6:
                    continue
                p, q = s.on(w, a + 0.35, yy, 0.16), s.on(w, b - 0.35, yy, 0.16)
                D.M.tube([p, q], r, slot, 12, D.col())
                for u in np.arange(a + 0.6, b - 0.4, 2.9):
                    c = s.on(w, u, yy, 0.16)
                    D.M.lathe(c - w["u"] * 0.02, w["u"], [(r, 0), (r * 1.55, 0.0), (r * 1.55, 0.018), (r * 1.55, 0.04), (r, 0.04)], slot, 14, D.col(), up=UP, smooth=20)
                    D.M.bar(s.on(w, u + 0.4, yy - r - 0.02, 0.0), s.on(w, u + 0.4, yy - r - 0.02, 0.16 + r), w["u"], UP, 0.05, 0.02, "steel_dark")
                D.count("pipes")
        # conduits down the wall with junction boxes
        g = [x for x in D.gaps(w, floor + 0.6, w["y1"] - 2.6, 0.1) if x[1] - x[0] > 0.8]
        for a, b in g:
            if D.rng.random() < 0.35:
                continue
            u = a + 0.25 if D.rng.random() < 0.5 else b - 0.25
            for k in range(int(D.rng.integers(1, 4))):
                x = u + k * 0.06 * (1 if u < (a + b) / 2 else -1)
                y0 = floor + D.rng.uniform(1.1, 1.6) if k == 0 else floor + D.rng.uniform(1.6, 4.0)
                D.M.tube([s.on(w, x, y0, 0.016), s.on(w, x, w["y1"] - 2.45, 0.016)], 0.0125, "conduit", 6, D.col())
                for yy in np.arange(y0 + 0.4, w["y1"] - 2.6, 1.3):
                    D.wbox(w, x - 0.03, x + 0.03, yy, yy + 0.025, 0, 0.032, "conduit")
                if k == 0:
                    D.wbox(w, x - 0.08, x + 0.08, y0 - 0.22, y0, 0, 0.045, "conduit", bevel=0.008)
        # stains under the window sills are made by sills(); soot and leaks from the runway
        D.run_down(w, w["u0"] + 0.5, w["u1"] - 0.5, w["y1"] - 0.2, 2.2, 1, 0.45, 0.5)
    # --- number plates over round mouths low in the walls, big clock and name on the gables
    k = 0
    for w in long_:
        for a in sorted(s.arcs(w), key=lambda a: a["c"][0]):
            h = D.above(w, a["c"][0] + a["r"] + 0.6, a["c"][1], 0.8)
            if 1.2 < a["r"] < 1.8 and h < 2.4:
                k += 1
                plate(D, w, a["c"][0], a["c"][1] + a["r"] + 0.75, "no%d" % min(k, 6), scale=2.2)
    for w in gable:
        big = [a for a in s.arcs(w) if a["r"] > 2.6]
        hw = [a for a in s.arcs(w) if a["r"] < 2.6]
        if len(hw) >= 2:
            u = sum(a["c"][0] for a in hw[:2]) / 2
            y = max(a["c"][1] + a["r"] for a in hw) + 1.25
            if s.flat(w, [u - 1, u + 1, u, u], [y, y, y - 1, y + 1], 0.5).all():
                dial(D, w, u, y, "clock", 0.0, 1.8, 0.10)
        for a in big:
            y = a["c"][1] + a["r"] + 0.75
            if s.flat(w, [a["c"][0] - 1, a["c"][0] + 1], y, 0.5).all():
                plate(D, w, a["c"][0], y, "turbine", scale=1.9)
    # --- switchboard
    gen = generators(D)
    board(D, ws, floor, gen[0][0] if gen else (lo + hi) / 2)
    # --- pendant lamps from the ties
    D.lamps, D.lit = [], []
    cr = components_of(s, ["machine_green"])
    cr = [c for c in cr if (c["hi"] - c["lo"])[[0, 2]].max() > 12]
    for t in getattr(D, "ties", []):
        k = 2 if t["axis"] == 0 else 0
        for f in (0.22, 0.78):
            x = t["lo"] + (t["hi"] - t["lo"]) * f
            p = np.array([t["at"], t["y"], x]) if t["axis"] == 0 else np.array([x, t["y"], t["at"]])
            if not (np.all(p > lo) and np.all(p < hi)) or min(abs(p[0] - lo[0]), abs(p[0] - hi[0])) < 1.5:
                continue
            if any(np.all(p[[0, 2]] > c["lo"][[0, 2]] - 1.2) and np.all(p[[0, 2]] < c["hi"][[0, 2]] + 1.2) for c in cr):
                continue
            drop = 2.3
            D.M.tube([p - UP * 0.05, p - UP * drop], 0.012, "conduit", 5)
            D.lamps.append((p - UP * drop).tolist())
            if len(D.lamps) % 4 != 3:                             # one in four has died (of the row the sun does not need)
                q = p - UP * (drop + 1.325)
                D.M.lathe(q, (0, -1, 0), [(0.222, 0.0), (0.20, 0.010), (0.13, 0.017), (0.06, 0.020), (0.004, 0.021)], "glow", 20, (0, 0, 0, 0.3))
                D.lit.append((q - UP * 0.08).round(4).tolist())


def board(D, ws, floor, near):
    """Seven slate panels with instruments, flat on the wall nearest the generator."""
    s = D.s
    best = None
    W, H = 6.4, 2.25
    for w in ws:
        for u in np.arange(w["u0"] + W / 2 + 0.3, w["u1"] - W / 2 - 0.2, 0.2):
            us = np.linspace(u - W / 2, u + W / 2, 14)
            ys = np.array([0.15, 0.5, 1.0, 1.5, 2.0, 2.3]) + floor
            P = np.array([s.on(w, a, b, 1.2) for a in us for b in ys])
            t, i = s.R.cast(P, -w["n"], 2.0)
            if (i < 0).any() or np.ptp(t) > 0.07:
                continue
            d = np.linalg.norm((s.on(w, u, floor, 0) - near)[[0, 2]])
            if best is None or d < best[0]:
                best = (d, w, u, 1.2 - float(t.min()))
    if best is None:
        return
    _, w, u, d0 = best
    w = dict(w)
    w["o"] = w["o"] + d0
    n = 7
    pw = W / n
    faces = [["amps", "volts_d"], ["kw", "hz"], ["amps", "amps"], ["volts_d", "kw"], ["amps", "amps"], ["kw", "volts_d"], ["hz", "feet"]]
    for k in range(n):
        a = u - W / 2 + pw * k
        y0 = floor + 0.12
        D.wbox(w, a + 0.012, a + pw - 0.012, y0, y0 + 0.62, 0, 0.026, "slate_panel", bevel=0.004)
        D.wbox(w, a + 0.012, a + pw - 0.012, y0 + 0.635, y0 + H, 0, 0.026, "slate_panel", bevel=0.004)
        m = a + pw / 2
        for j, nm in enumerate(faces[k]):
            dial(D, w, m + (j - 0.5) * 0.42, y0 + H - 0.30, nm, 0.026, 1.0, 0.020)
        # ammeter row below, switch blades, rheostat wheel, pilot lamps
        for j in range(3):
            x = m + (j - 1) * 0.24
            D.wbox(w, x - 0.075, x + 0.075, y0 + 1.28, y0 + 1.62, 0.026, 0.034, "copper_bar", bevel=0.003)
            D.wbox(w, x - 0.012, x + 0.012, y0 + 1.26, y0 + 1.66, 0.034, 0.048, "copper_bar")
            D.wbox(w, x - 0.02, x + 0.02, y0 + 1.16, y0 + 1.28, 0.030, 0.050, "timber_dark", bevel=0.006)
        D.M.lathe(s.on(w, m, y0 + 0.92, 0.026), w["n"], [(0.03, 0), (0.03, 0.012), (0.12, 0.012), (0.135, 0.018), (0.12, 0.024), (0.03, 0.020), (0.02, 0.024), (0, 0.024)], "steel_dark", 20, D.col(), up=w["u"])
        for j in (-1, 1):
            D.M.lathe(s.on(w, m + j * 0.30, y0 + 1.80, 0.026), w["n"], [(0.028, 0), (0.028, 0.012), (0.02, 0.022), (0, 0.024)], "brass_dull", 12, D.col(), up=w["u"])
        if k in (1, 5):
            plate(D, w, m, y0 + 0.33, "volts", 0.030, 0.9)
        if k == 3:
            plate(D, w, m, y0 + 0.33, "brass", 0.030, 1.4)
    # frame and top rail
    for k in range(n + 1):
        a = u - W / 2 + pw * k
        D.wbox(w, a - 0.018, a + 0.018, floor, floor + H + 0.16, 0, 0.034, "steel_dark")
    D.wbox(w, u - W / 2 - 0.03, u + W / 2 + 0.03, floor + H + 0.14, floor + H + 0.22, 0, 0.048, "brass_dull", bevel=0.006)
    D.wbox(w, u - W / 2 - 0.02, u + W / 2 + 0.02, floor, floor + 0.12, 0, 0.040, "slate_trim")
    # risers from the board to the bus bars
    for j in range(6):
        x = u - W / 2 + 0.6 + j * (W - 1.2) / 5
        D.M.tube([s.on(w, x, floor + H + 0.2, 0.02), s.on(w, x, floor + 4.75, 0.02)], 0.014, "conduit", 6, D.col())
    plate(D, w, u, floor + H + 0.62, "name", 0.008, 1.0)
    D.count("switchboard")


def generators(D):
    """Round machines: stacks of concentric machine_green drums. Returns [(centre, [(r, y0, y1), ...])]."""
    out = []
    for c in components_of(D.s, ["machine_green"]):
        d = c["hi"] - c["lo"]
        if len(c["tris"]) > 100 and abs(d[0] - d[2]) < 0.1 and 0.4 < d[0] < 6:
            m = (c["lo"] + c["hi"]) / 2
            for g in out:
                if np.hypot(*(g[0] - m)[[0, 2]]) < 0.1:
                    g[1].append((d[0] / 2, c["lo"][1], c["hi"][1]))
                    break
            else:
                out.append((m, [(d[0] / 2, c["lo"][1], c["hi"][1])]))
    return [(m, sorted(p, key=lambda x: x[1])) for m, p in out if len(p) >= 2]


def dress_generator(D, m, drums):
    M = D.M
    R, y0, y1 = drums[0]
    c = np.array([m[0], 0, m[2]])
    ring = lambda a: np.array([np.cos(a), 0, np.sin(a)])
    # flanges at foot and head, bolted
    for y, h in ((y0 + 0.01, 0.10), (y1 - 0.13, 0.12)):
        M.lathe(c + UP * y, UP, [(R - 0.01, 0), (R + 0.045, 0.0), (R + 0.045, h - 0.015), (R + 0.03, h), (R - 0.01, h)], "machine_green", 64, (0, 0, 0, 0.3), smooth=20)
        for k in range(40):
            a = 2 * np.pi * (k + 0.5) / 40
            D.rivet(c + UP * (y + h) + ring(a) * (R + 0.012), UP, 0.016, "steel_dark")
    # ribs and dark air slots between them
    n = 24
    for k in range(n):
        a = 2 * np.pi * k / n
        o, t = ring(a), ring(a + np.pi / 2)
        M.box(c + UP * (y0 + y1) / 2 + o * (R + 0.018), t, UP, o if np.dot(np.cross(t, UP), o) > 0 else -o, (0.05, y1 - y0 - 0.26, 0.046), "machine_green", (0, 0, 0, 0.3), (), 0.008) if np.dot(np.cross(t, UP), o) > 0 else \
            M.box(c + UP * (y0 + y1) / 2 + o * (R + 0.018), -t, UP, o, (0.05, y1 - y0 - 0.26, 0.046), "machine_green", (0, 0, 0, 0.3), (), 0.008)
        a2 = a + np.pi / n
        for j in range(5):
            yy = y0 + 0.42 + j * (y1 - y0 - 0.75) / 5
            pts = [c + UP * y + ring(b) * (R + 0.004) for b, y in ((a2 + 0.075, yy), (a2 - 0.075, yy), (a2 - 0.075, yy + 0.15), (a2 + 0.075, yy + 0.15))]
            V = np.array(pts)
            nn = ring(a2)
            T = [(0, 1, 2), (0, 2, 3)]
            if np.cross(V[1] - V[0], V[2] - V[0]) @ nn < 0:
                T = [(a_, c_, b_) for a_, b_, c_ in T]
            M.add(V, nn, [(0, 0), (0.2, 0), (0.2, 0.15), (0, 0.15)], T, "dark_gap", (0, 0, 0, 0.5))
            M.bar(pts[0] - UP * 0.01 + nn * 0.004, pts[1] - UP * 0.01 + nn * 0.004, UP, nn, 0.02, 0.02, "machine_green", (0, 0, 0, 0.3))
            M.bar(pts[3] + UP * 0.01 + nn * 0.004, pts[2] + UP * 0.01 + nn * 0.004, UP, nn, 0.02, 0.02, "machine_green", (0, 0, 0, 0.3))
    # top: bearing arms, rail, exciter with its commutator
    r1 = drums[1][0]
    for k in range(6):
        a = 2 * np.pi * k / 6 + 0.26
        o, t = ring(a), ring(a + np.pi / 2)
        p, q = c + UP * (y1 - 0.068) + o * (r1 - 0.05), c + UP * (y1 - 0.072) + o * (R - 0.06)          # (no more than 5 cm over what is solid: one can stand up there)
        M.bar(p, q, t, UP, 0.16, 0.20, "machine_green", (0, 0, 0, 0.3), True)
        D.rivet(q + UP * 0.10 - o * 0.1, UP, 0.03)
    rr = R - 0.08
    for k in range(16):
        a = 2 * np.pi * k / 16
        M.tube([c + UP * y1 + ring(a) * rr, c + UP * (y1 + 0.85) + ring(a) * rr], 0.016, "rail_top", 6)
        M.lathe(c + UP * (y1 + 0.43) + ring(a) * rr, UP, [(0.0, -0.03), (0.03, -0.015), (0.034, 0), (0.03, 0.015), (0.0, 0.03)], "rail_top", 8)
    for h in (0.43, 0.86):
        th = np.linspace(0, 2 * np.pi, 49)
        M.tube([c + UP * (y1 + h) + ring(t) * rr for t in th], 0.016, "rail_top", 6)
    if len(drums) > 1:
        r2, a0, a1 = drums[1]
        M.lathe(c + UP * a1, UP, [(r2, 0), (r2 + 0.03, 0), (r2 + 0.03, 0.05), (r2, 0.05)], "machine_green", 48, (0, 0, 0, 0.3), smooth=20)
        for k in range(24):
            D.rivet(c + UP * (a1 + 0.05) + ring(2 * np.pi * k / 24) * (r2 + 0.01), UP, 0.018)
    top = drums[-1]
    r3, b0, b1 = top
    M.lathe(c + UP * (b0 + 0.05), UP, [(r3 + 0.005, 0), (r3 + 0.04, 0), (r3 + 0.04, (b1 - b0) * 0.55), (r3 + 0.005, (b1 - b0) * 0.55)], "copper_bar", 60, (0, 0, 0, 0.3), smooth=20)
    for k in range(60):
        a = 2 * np.pi * k / 60
        M.bar(c + UP * (b0 + 0.06) + ring(a) * (r3 + 0.041), c + UP * (b0 + 0.04 + (b1 - b0) * 0.55) + ring(a) * (r3 + 0.041), ring(a + np.pi / 2), ring(a), 0.006, 0.003, "dark_gap")
    for k in range(6):
        a = 2 * np.pi * k / 6
        M.box(c + UP * (b0 + (b1 - b0) * 0.35) + ring(a) * (r3 + 0.07), -ring(a + np.pi / 2), UP, ring(a), (0.07, 0.10, 0.06), "brass_dull", D.col(), (), 0.006)
    M.lathe(c + UP * b1, UP, [(r3 + 0.02, -0.04), (r3 + 0.05, 0.0), (r3 * 0.9, 0.10), (r3 * 0.4, 0.16), (0.10, 0.18), (0.10, 0.26), (0.06, 0.30), (0, 0.30)], "machine_green", 40, (0, 0, 0, 0.3))
    # plates looking at the middle of the hall
    d = D.mid - c
    d[1] = 0
    d /= np.linalg.norm(d)
    u = np.array([d[2], 0, -d[0]])
    w = dict(n=d, u=u, o=float(c @ d) + R + 0.004, u0=-99, u1=99)
    cu = float(c @ u)
    y = (y0 + y1) / 2 + 0.25
    M.box(D.s.on(w, cu, y, -0.01), u, UP, d, (0.62, 0.22, 0.05), "machine_green", (0, 0, 0, 0.3), (), 0.01)
    plate(D, w, cu, y, "brass", 0.019, 1.35)
    D.count("generators")


def crane(D):
    """Built-up details on crane girders: flanges, stiffeners, end carriages, a walkway, the crab's drums, ropes and hook block."""
    s, M = D.s, D.M
    cs = components_of(s, ["machine_green"])
    gs = [c for c in cs if (c["hi"] - c["lo"])[[0, 2]].max() > 12 and (c["hi"] - c["lo"]).min() < 1.5]
    if len(gs) < 2:
        return
    k = 2 if (gs[0]["hi"] - gs[0]["lo"])[2] > (gs[0]["hi"] - gs[0]["lo"])[0] else 0
    o = 2 - k
    ax = np.array([0, 0, 1.0]) if k == 2 else np.array([1.0, 0, 0])
    sd = np.array([1.0, 0, 0]) if k == 2 else np.array([0, 0, 1.0])
    mid = np.mean([(g["lo"] + g["hi"]) / 2 for g in gs[:2]], axis=0)
    for g in gs[:2]:
        lo, hi = g["lo"], g["hi"]
        c = (lo + hi) / 2
        L, h, w = hi[k] - lo[k], hi[1] - lo[1], hi[o] - lo[o]
        for sg in (1, -1):
            y = c[1] + sg * (h / 2 + 0.012)
            p = c * 1.0
            p[1] = y
            M.box(p, sd, UP, np.cross(sd, UP), (w + 0.16, 0.026, L) if k == 2 else (L, 0.026, w + 0.16), "machine_green", (0, 0, 0, 0.3)) if k == 2 else M.box(p, np.array([1.0, 0, 0]), UP, np.array([0, 0, 1.0]), (L, 0.026, w + 0.16), "machine_green", (0, 0, 0, 0.3))
        n = int(L / 0.95)
        for i in range(n + 1):
            t = lo[k] + 0.15 + (L - 0.3) * i / n
            for sg in (1, -1):
                p = c * 1.0
                p[k] = t
                p = p + sd * sg * (w / 2 + 0.03)
                M.bar(p - UP * h * 0.49, p + UP * h * 0.49, ax, sd, 0.012, 0.06, "machine_green", (0, 0, 0, 0.3))
                for yy in np.linspace(-0.4, 0.4, 5):
                    D.rivet(c + (t - c[k]) * ax + ax * 0.04 + UP * yy * h + sd * sg * w / 2, sd * sg, 0.014, "machine_green")
        # crab rails
        p0, p1 = c * 1.0, c * 1.0
        p0[k], p1[k] = lo[k] + 0.1, hi[k] - 0.1
        M.bar(p0 + UP * (h / 2 + 0.055), p1 + UP * (h / 2 + 0.055), sd, UP, 0.06, 0.06, "rail_top")
    a, b = gs[0], gs[1]
    out = {}
    # end carriages with wheels
    for e, sg in ((a["lo"][k], 1), (a["hi"][k], -1)):
        p = mid * 1.0
        p[k] = e + sg * 0.28
        p[1] = a["lo"][1] + 0.16
        span_ = abs(((a["lo"] + a["hi"]) / 2 - (b["lo"] + b["hi"]) / 2)[o]) + 1.5
        M.box(p, np.array([1.0, 0, 0]), UP, np.array([0, 0, 1.0]), (span_, 0.44, 0.34) if k == 2 else (0.34, 0.44, span_), "machine_green", (0, 0, 0, 0.3), (), 0.01)
        for f in (-1, 1):
            q = p + sd * f * (span_ / 2 - 0.35) - UP * 0.18
            M.lathe(q - ax * 0.09, ax, [(0.0, 0), (0.30, 0.0), (0.30, 0.03), (0.26, 0.04), (0.26, 0.14), (0.30, 0.15), (0.30, 0.18), (0.0, 0.18)], "steel_dark", 24, (0, 0, 0, 0.4), smooth=25)
    # walkway along one girder
    g = a if a["lo"][o] < b["lo"][o] else b
    y = g["hi"][1] + 0.02
    for f in np.arange(g["lo"][k] + 0.2, g["hi"][k] - 0.2, 1.9):
        p = np.zeros(3)
        p[k], p[1], p[o] = f, y - 0.25, g["lo"][o]
        M.bar(p, p - sd * 0.85 + UP * 0.22, ax, UP, 0.05, 0.05, "steel_dark")
        q = p - sd * 0.85 + UP * 0.25
        M.tube([q, q + UP * 1.0], 0.017, "rail_top", 6)
    e0, e1 = np.zeros(3), np.zeros(3)
    e0[k], e1[k] = g["lo"][k] + 0.2, g["hi"][k] - 0.2
    for v, off in ((e0, 0), (e1, 0)):
        v[1], v[o] = y - 0.02, g["lo"][o] - 0.45
    M.bar(e0, e1, sd, UP, 0.80, 0.035, "timber_dark")
    for h in (0.5, 1.02):
        M.tube([e0 - sd * 0.40 + UP * h, e1 - sd * 0.40 + UP * h], 0.017, "rail_top", 6)
    # crab: the box on top of the girders, with drum and ropes
    crab = [c for c in cs if c["lo"][1] > a["hi"][1] - 0.2 and (c["hi"] - c["lo"])[[0, 2]].max() < 6]
    if crab:
        c = max(crab, key=lambda c: c["area"])
        m = (c["lo"] + c["hi"]) / 2
        top = c["hi"][1]
        M.lathe(m + UP * (top - m[1] + 0.22) - sd * 0.75, sd, [(0.0, 0), (0.30, 0.0), (0.30, 0.04), (0.22, 0.05), (0.22, 1.45), (0.30, 1.46), (0.30, 1.50), (0.0, 1.50)], "steel_dark", 28, (0, 0, 0, 0.4), smooth=25)
        for i in range(26):
            z = -0.68 + i * 0.052
            th = np.linspace(0, 2 * np.pi, 17)
            M.tube([m + UP * (top - m[1] + 0.22) + sd * (z + 0.026 * t / np.pi) + (np.cos(t) * ax + np.sin(t) * UP) * 0.228 for t in th], 0.016, "rope", 5)
        M.box(m + UP * (top - m[1] + 0.26) + ax * 0.75, np.array([1.0, 0, 0]), UP, np.array([0, 0, 1.0]), (0.8, 0.5, 0.5), "machine_green", (0, 0, 0, 0.3), (), 0.02)
        M.lathe(m + UP * (top - m[1] + 0.30) + ax * 0.75 + sd * 0.4, sd, [(0.0, 0), (0.22, 0), (0.22, 0.45), (0.18, 0.5), (0, 0.5)], "steel_dark", 20, (0, 0, 0, 0.4))
        # ropes to the hook block, held high over the floor
        drop = 3.2
        for i, (dx, dz) in enumerate(((-0.22, -0.10), (-0.22, 0.10), (0.22, -0.10), (0.22, 0.10))):
            M.tube([m + sd * dx + ax * dz + UP * (a["lo"][1] - m[1] + 0.3), m + sd * dx * 0.9 + ax * dz + UP * (a["lo"][1] - m[1] - drop)], 0.013, "rope", 5)
        D.hook = (m + UP * (a["lo"][1] - m[1] - drop)).tolist()
        b_ = m + UP * (a["lo"][1] - m[1] - drop)
        for f in (-0.11, 0.11):
            M.lathe(b_ + sd * -0.04 + ax * f, ax if f > 0 else -ax, [(0.0, 0), (0.26, 0.0), (0.26, 0.02), (0.22, 0.035), (0.22, 0.05), (0.26, 0.065), (0.26, 0.08), (0.0, 0.08)], "steel_dark", 24, (0, 0, 0, 0.4), smooth=25)
        M.box(b_ - UP * 0.05, np.array([1.0, 0, 0]), UP, np.array([0, 0, 1.0]), (0.30, 0.56, 0.10), "machine_green", (0, 0, 0, 0.3), (), 0.015)
        # hook: a bent taper
        th = np.linspace(np.radians(100), np.radians(-150), 22)
        hc = b_ - UP * 0.72
        pts = [b_ - UP * 0.30, b_ - UP * 0.46] + [hc + (np.cos(t) * sd + np.sin(t) * UP) * 0.19 for t in th]
        rad = [0.05, 0.05] + list(np.interp(np.linspace(0, 1, 22), [0, 0.45, 1], [0.05, 0.075, 0.018]))
        M.tube(pts, rad, "steel_dark", 10, (0, 0, 0, 0.4), up=ax)
    # what it lifts, on the girder that faces the length of the hall
    for g, sg in ((gs[0], 1), (gs[1], -1)):
        c = (g["lo"] + g["hi"]) / 2
        sg = np.sign((c - mid)[o])
        n = sd * sg
        u = np.array([n[2], 0, -n[0]])
        w = dict(n=n, u=u, o=float(c @ n) + (g["hi"] - g["lo"])[o] / 2, u0=-99, u1=99)
        plate(D, w, float(c @ u), c[1], "load", 0.012, 2.0)
    D.count("crane")


def plates(D):
    s = D.s
    # gatehouse arches are numbered, on the brick that fills them
    for w in s.walls(slots=["granite_rust"], min_len=20, min_h=5, min_area=100):
        if not D.inner(w):
            continue
        ar = sorted(s.arcs(w), key=lambda a: a["c"][0])
        for i, a in enumerate(ar):
            f = [x for x in s.walls(slots=["brick_infill"], min_len=3, min_h=2, min_area=4) if x["n"] @ w["n"] > 0.99]
            p = s.on(w, a["c"][0], a["c"][1], 0.5)
            t, k = s.R.cast([p], -w["n"], 3)
            if k[0] < 0:
                continue
            v = dict(w)
            v["o"] = float((p - w["n"] * t[0]) @ w["n"])
            plate(D, v, a["c"][0], a["c"][1] + a["r"] * 0.42, "no%d" % (i + 1), 0.010, 1.5)
    # water: gauge boards on masonry that stands in the channel, warnings on the river side
    n = 0
    for w in s.walls(slots=["granite_ashlar", "conc_board", "granite"], zones=["terrace", "channel", "basin", "spillway", "outfall"], min_len=6, min_h=1.9, min_area=10):
        us = [u for u in np.linspace(w["u0"] + 1.5, w["u1"] - 1.5, 9)]
        for u in us[1::4]:
            h = D.above(w, u, w["y1"] - 0.1, 0.6)
            if not 1.8 < h < 4.5:
                continue
            y0 = w["y1"] - 0.1 - h + 0.05
            k = int(min(3, (w["y1"] - y0 - 0.05)))
            if k < 1 or not s.flat(w, [u - 0.1, u + 0.1] * 3, [y0 + 0.2] * 2 + [y0 + k / 2] * 2 + [y0 + k - 0.1] * 2, 0.4, 0.02).all():
                continue
            for j in range(k):
                plate(D, w, u, y0 + j + 0.5, "staff", 0.010, 1.0)
            n += 1
            if n >= 12:
                break
        if n >= 12:
            break
    # draft arches and the portals of the hall
    for w in s.walls(slots=["granite_ashlar", "conc_board"], zones=["terrace"], min_len=20, min_h=2, min_area=40):
        ar = sorted(s.arcs(w), key=lambda a: a["c"][0])
        for i, a in enumerate(ar):
            y = a["c"][1] + a["r"] + 0.26
            if y + 0.1 < w["y1"] and s.flat(w, [a["c"][0] - 0.3, a["c"][0] + 0.3], y, 0.4, 0.02).all():
                plate(D, w, a["c"][0], y, "draft" if i % 2 else "undercroft", 0.010, 0.9)
    for w in s.walls(slots=["brick_wall"], min_len=12, min_h=6, min_area=60):
        for a in s.arcs(w):
            if a["r"] > 2.0 and D.gable(w):
                y = a["c"][1] + a["r"] + 1.15
                if s.flat(w, [a["c"][0] - 1, a["c"][0] + 1], y, 0.5).all():
                    plate(D, w, a["c"][0], y, "turbine", 0.012, 2.2)
                for sg in (1, -1):
                    u = a["c"][0] + sg * (a["r"] + 1.6)
                    yy = a["c"][1] + 0.35
                    yy += max(0.0, 2.34 - D.above(w, u, yy, 0.6))                       # over what wheels reach on a wall
                    if w["u0"] + 1 < u < w["u1"] - 1 and s.flat(w, [u - 0.6, u + 0.6, u, u], [yy, yy, yy + 0.25, yy - 0.25], 0.5, 0.02).all():
                        plate(D, w, u, yy, "name" if sg > 0 else "admit", 0.012, 1.0)
