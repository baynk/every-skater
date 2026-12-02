"""The sluice gates' own iron, called by dress.py: flat bars and rivets on the plates (14 mm proud at most: one rides over them), and over them, where nobody comes, what lifts the gates:
a walkway on brackets with its rail, a hoist with a hand wheel to each gate, screws, the shaft that joins them, and the plates that warn. Found from the wall by rule.

The walkway keeps the level's own rule: what stands out more than 5 cm is at least 4 m over ground that can be ridden. It throws its shade on the gates' upper third."""
import numpy as np

UP = np.array([0, 1.0, 0])
PROUD = 0.014
HIGH = 4.0
OUT = 1.45                                   # how far the walkway stands out


def bays(s, w, slot="steel_brown", y=None, step=0.05):
    """The plates between the piers: (from, to) along the wall."""
    y = (w["y0"] + w["y1"]) / 2 if y is None else y
    us = np.arange(w["u0"] + 0.05, w["u1"], step)
    at = np.array([s.on(w, u, y, 0.4) for u in us])
    t, i = s.R.cast(at, np.tile(-w["n"], (len(at), 1)), 0.9)
    ok = (i >= 0) & (np.abs(t - 0.4) < 0.02) & (s.slot[np.maximum(i, 0)] == s.slots.index(slot))
    out, st = [], None
    for k, q in enumerate(list(ok) + [False]):
        if q and st is None:
            st = us[k]
        if not q and st is not None:
            if us[k - 1] - st > 1.0:
                out.append((float(st), float(us[k - 1])))
            st = None
    return out


def fit(D):
    s, M = D.s, D.M
    for w in s.walls(slots=["steel_brown"], zones=["spillway"], min_len=6, min_h=3, min_area=20):
        if w["n"][2] < 0.7:
            continue
        g, _ = s.ground(*s.on(w, (w["u0"] + w["u1"]) / 2, 0, 0.6)[[0, 2]], w["y1"])
        if g is None:
            continue
        B = bays(s, w)
        for a, b in B:
            iron(D, w, a, b, g, w["y1"])
        if B:
            headgear(D, w, B, g)


def iron(D, w, a, b, y0, y1):
    """Flat bars round a plate and across it where its figure is not, riveted."""
    n, r = 0, 0

    def strap(u0, u1, v0, v1):
        nonlocal n
        D.wbox(w, u0, u1, v0, v1, 0.0, PROUD, "steel_gate", bevel=0.006, skip=("-z",))
        n += 1

    def rivets(p, q):
        nonlocal r
        p, q = np.array(p, float), np.array(q, float)
        L = np.linalg.norm(q - p)
        for k in range(int(L / 0.165) + 1):
            c = p + (q - p) / L * (0.04 + k * 0.165)
            if np.linalg.norm(c - p) > L - 0.03:
                break
            D.M.lathe(D.s.on(w, c[0], c[1], PROUD - 0.001), w["n"], [(0.017, 0.0), (0.011, 0.010), (0.0, 0.013)], "steel_gate", 5, (1.0, 0, 0, 0.5), smooth=60)
            r += 1
    lo, hi = y0 + 0.05, y1 - 0.05
    W = 0.12
    for u in (a + 0.07, b - 0.07 - W):
        strap(u, u + W, lo, hi)
        rivets((u + W / 2, lo), (u + W / 2, hi))
    rows = [y0 + 0.10, y0 + 1.42, y1 - 0.72]
    for y in rows:
        strap(a + 0.07 + W, b - 0.07 - W, y, y + W)
        rivets((a + 0.07 + W, y + W / 2), (b - 0.07 - W, y + W / 2))
    # two uprights below the figure
    for f in (1 / 3, 2 / 3):
        u = a + (b - a) * f - 0.05
        strap(u, u + 0.10, rows[0] + W, rows[1])
        rivets((u + 0.05, rows[0] + W), (u + 0.05, rows[1]))
    D.count("bars on the gates", n)
    D.count("rivets on the gates", r)


def headgear(D, w, B, g):
    s, M = D.s, D.M
    u0, u1 = B[0][0] - 0.2, B[-1][1] + 0.2
    top = w["y1"]
    deck = top + 0.20
    assert deck - 0.62 - g > HIGH - 0.45
    at = lambda u, y, d: s.on(w, u, y, d)
    c = (0, 0, 0, 0.4)
    # the walkway: chequered plates on two channels, brackets at the piers
    M.box(at((u0 + u1) / 2, deck, (OUT - 0.5) / 2), w["u"], UP, w["n"], (u1 - u0, 0.03, OUT + 0.5), "steel_works", c)
    for d in (0.10, OUT - 0.05):
        M.box(at((u0 + u1) / 2, deck - 0.085, d), w["u"], UP, w["n"], (u1 - u0, 0.14, 0.05), "steel_works", c)
    piers = [B[0][0] - 0.25] + [(p[1] + q[0]) / 2 for p, q in zip(B, B[1:])] + [B[-1][1] + 0.25]
    mids = [(a + b) / 2 for a, b in B]
    for u in piers + mids:
        y = max(g + HIGH + 0.02, deck - 0.62)
        p, q = at(u, y, 0.02), at(u, deck - 0.15, OUT - 0.08)
        M.bar(p, q, w["u"], UP, 0.07, 0.07, "steel_works", c)
        M.box(at(u, y + 0.12, 0.012), w["u"], UP, w["n"], (0.16, 0.30, 0.02), "steel_works", c)
    # its rail
    for u in np.linspace(u0 + 0.05, u1 - 0.05, int((u1 - u0) / 1.35) + 1):
        M.tube(np.array([at(u, deck + 0.015, OUT - 0.04), at(u, deck + 1.05, OUT - 0.04)]), 0.021, "steel_works", 4, c)
    for h in (0.55, 1.05):
        M.tube(np.array([at(u0, deck + h, OUT - 0.04), at(u1, deck + h, OUT - 0.04)]), 0.021, "steel_works", 5, c)
    M.box(at((u0 + u1) / 2, deck + 0.075, OUT - 0.01), w["u"], UP, w["n"], (u1 - u0, 0.12, 0.012), "steel_works", c)
    # hoists: a cast housing over each gate with its hand wheel, two screws that go down into the gate, a yoke over them, one shaft along all of them
    y = top + 0.95
    for a, b in B:
        m = (a + b) / 2
        M.box(at(m, top + 0.50, -0.60), w["u"], UP, w["n"], (0.62, 1.0, 0.52), "machine_green", c, bevel=0.03)
        M.box(at(m, top + 1.08, -0.60), w["u"], UP, w["n"], (0.46, 0.18, 0.40), "machine_green", c, bevel=0.03)
        wheel(M, at(m, y, -0.20), w["n"], w["u"], 0.40)
        M.tube(np.array([at(m, y, -0.36), at(m, y, -0.19)]), 0.035, "iron", 5, c)
        for o in (-0.95, 0.95):
            M.tube(np.array([at(m + o, top - 0.02, -0.60), at(m + o, top + 2.05, -0.60)]), 0.048, "steel_dark", 6, c, caps=True)
            M.lathe(at(m + o, top + 0.02, -0.60), UP, [(0.15, 0.0), (0.15, 0.05), (0.10, 0.07), (0.10, 0.22), (0.0, 0.22)], "machine_green", 7, c)
            M.box(at(m + o, top + 1.55, -0.60), w["u"], UP, w["n"], (0.30, 0.26, 0.30), "machine_green", c, bevel=0.02)
        M.box(at(m, top + 1.55, -0.60), w["u"], UP, w["n"], (1.75, 0.16, 0.10), "steel_works", c)
        for o in (-1.3, 1.3):
            M.bar(at(m + o, top, -0.60), at(m + o * 0.73, top + 1.5, -0.60), w["u"], w["n"], 0.09, 0.09, "steel_works", c)
    M.tube(np.array([at(B[0][0], y - 0.20, -0.60), at(B[-1][1], y - 0.20, -0.60)]), 0.032, "steel_dark", 5, c)
    # what it says, on the rail
    q = dict(w, o=w["o"] + OUT + 0.0)
    if getattr(D, "signs", None):
        import hallfit
        for k, (a, b) in enumerate(B):
            if k in (1, 3):
                hallfit.plate(D, q, (a + b) / 2, deck + 0.58, "gates" if k == 1 else "siren", 0.012, 1.5)
    D.count("hoists over the gates", len(B))


def wheel(M, c, axis, side, r):
    """A hand wheel: rim, hub, five spokes."""
    up = np.cross(axis, side)
    t = np.linspace(0, 2 * np.pi, 15)
    M.tube(np.array([c + (side * np.cos(k) + up * np.sin(k)) * r for k in t]), 0.020, "iron", 4, (0, 0, 0, 0.3), up=axis)
    for k in range(5):
        e = side * np.cos(2 * np.pi * k / 5 + 0.3) + up * np.sin(2 * np.pi * k / 5 + 0.3)
        M.tube(np.array([c, c + e * r]), 0.014, "iron", 3, (0, 0, 0, 0.3), up=axis)
    M.lathe(c - axis * 0.04, axis, [(0.06, 0.0), (0.06, 0.08), (0.0, 0.08)], "iron", 10, (0, 0, 0, 0.3))
