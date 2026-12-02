"""What people have left who skate here: a bag, a hooded jumper over a drum, a bottle, a radio, a board on a roof. Only on what nobody rides or stands on (drums, the cable drum, the cabinet, the hut's and the
van's roofs): the level's rule is that nothing which is not solid stands where one rides. Drawn and baked with the dress (dress.py calls fit)."""
import numpy as np

UP = np.array([0.0, 1.0, 0.0])
ON = {"drums", "cable_drum", "cabinet", "hut", "van"}                       # kinds of props that carry something


def unit(v):
    v = np.asarray(v, float)
    return v / max(np.linalg.norm(v), 1e-12)


def blob(m, c, ax, r, slot, col=(0, 0, 0, 0.5), e=0.75, seg=(10, 14), dent=0.0, rng=None):
    """A rounded box or a lump: axes ax (3 unit vectors), half sizes r, e: 1 an ellipsoid, towards 0 a box; dent: how far its skin goes in and out."""
    ax, r, c = np.asarray(ax, float), np.asarray(r, float), np.asarray(c, float)
    a = np.linspace(-np.pi / 2, np.pi / 2, seg[0] + 1)
    b = np.linspace(-np.pi, np.pi, seg[1] + 1)
    f = lambda x: np.sign(x) * np.abs(x) ** e
    A, B = np.meshgrid(a, b, indexing="ij")
    q = np.stack([f(np.cos(A)) * f(np.cos(B)), f(np.sin(A)), f(np.cos(A)) * f(np.sin(B))], -1)
    if dent and rng is not None:
        k = rng.uniform(2.5, 4.5, (3, 3))
        o = rng.uniform(0, 6.28, 3)
        q = q * (1 + dent * sum(np.sin(q @ k[j] * 2.0 + o[j]) for j in range(3)) / 3)[..., None]
        q[:, -1] = q[:, 0]
    V = c + (q * r) @ ax
    du, dv = np.gradient(V, axis=0), np.gradient(V, axis=1)
    N = np.cross(dv, du)
    N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)
    N *= np.sign(((V - c) * N).sum(2, keepdims=True) + 1e-12)
    w = seg[1] + 1
    T = []
    for i in range(seg[0]):
        for j in range(seg[1]):
            p = i * w + j
            T += [(p, p + w, p + 1), (p + 1, p + w, p + w + 1)]
    V, N = V.reshape(-1, 3), N.reshape(-1, 3)
    T = np.array(T)
    g = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    ok = np.linalg.norm(g, axis=1) > 1e-9
    T, g = T[ok], g[ok]
    back = (g * N[T].mean(1)).sum(1) < 0
    T[back] = T[back][:, [0, 2, 1]]
    m.add(V, N, np.column_stack([B.ravel() * r[0], A.ravel() * r[1]]) * 1.0, T.tolist(), slot, col)


def sheet(m, P, slot, col=(0, 0, 0, 0.5), thick=0.012):
    """Cloth: a grid of points (n, k, 3), drawn from both sides."""
    P = np.asarray(P, float)
    n, k = P.shape[:2]
    N = np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0))
    N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)
    uv = np.stack(np.meshgrid(np.arange(n) * 0.04, np.arange(k) * 0.04, indexing="ij"), -1).reshape(-1, 2)
    for sg in (1, -1):
        V = (P + N * sg * thick / 2).reshape(-1, 3)
        T = []
        for i in range(n - 1):
            for j in range(k - 1):
                a = i * k + j
                T += [(a, a + 1, a + k), (a + 1, a + k + 1, a + k)] if sg > 0 else [(a, a + k, a + 1), (a + 1, a + k, a + k + 1)]
        nn = (N * sg).reshape(-1, 3)
        T = np.array(T)
        g = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
        back = (g * nn[T].mean(1)).sum(1) < 0
        T[back] = T[back][:, [0, 2, 1]]
        m.add(V, nn, uv, T.tolist(), slot, col)


def jumper(m, e, t, o, slot, rng, inner=0.24, drop=0.44, width=0.50, bend=None):
    """A hooded jumper over an edge at e: t along the edge, o outwards. bend: (middle, radius) of a round top it lies on."""
    t, o = unit(t), unit(o)
    path = [(-inner, 0.016), (-inner * 0.5, 0.012), (-0.02, 0.012), (0.015, -0.004)] + [(0.022 + 0.004 * k, -drop * (k + 1) / 8) for k in range(8)]
    u = np.linspace(-0.5, 0.5, 15)
    ph = rng.uniform(0, 6.28, 2)
    P = np.zeros((len(path), len(u), 3))
    for i, (x, y) in enumerate(path):
        hang = max(0.0, -y / drop)
        w = width * (1 - 0.10 * hang + 0.06 * np.sin(i * 0.9))
        f = 0.030 * hang * np.sin(u * 21 + ph[0]) + 0.010 * np.sin(u * 9 + ph[1]) * (0.3 + hang)
        for j, uu in enumerate(u):
            q = np.asarray(e, float) + t * (uu * w) + o * (x + abs(f[j]) * (1 if y < 0 else 0)) + UP * (y + (abs(f[j]) * 0.8 if y > 0 else 0.016 * hang * np.cos(uu * 7 + ph[1])))
            P[i, j] = q
    if bend is not None:                                            # on a round top: it follows the round
        c, r = np.asarray(bend[0], float), bend[1]
        a0 = np.arctan2((np.asarray(e, float) - c) @ o, (np.asarray(e, float) - c) @ UP)
        for i, (x, y) in enumerate(path):
            th = a0 + ((x if y >= 0 else 0.015 - y)) / r
            w = width * (1 - 0.06 * max(0.0, -y / drop) + 0.06 * np.sin(i * 0.9))
            for j, uu in enumerate(u):
                f = 0.016 + 0.013 * (1 + np.sin(uu * 19 + ph[0] + i * 0.35)) * (0.35 + max(0.0, -y / drop))
                P[i, j] = c + t * ((np.asarray(e, float) - c) @ t + uu * w) + (UP * np.cos(th) + o * np.sin(th)) * (r + f)
    sheet(m, P, slot)
    for sg in (-1, 1):                                              # sleeves
        a = np.asarray(e, float) + t * (sg * width * 0.42) + o * 0.030 - UP * 0.015
        b = a + t * (sg * 0.055) + o * 0.035 - UP * rng.uniform(0.20, 0.25)
        d = b + t * (sg * rng.uniform(-0.07, 0.02)) + o * 0.012 - UP * rng.uniform(0.16, 0.22)
        if bend is not None:
            g = lambda s_, w_, h_: np.asarray(bend[0], float) + t * ((np.asarray(e, float) - bend[0]) @ t + sg * w_) + (UP * np.cos(a0 + s_ / bend[1]) + o * np.sin(a0 + s_ / bend[1])) * (bend[1] + h_)
            a, b, d = g(-0.02, width * 0.44, 0.05), g(0.20, width * 0.60, 0.05), g(0.42, width * 0.55, 0.045)
        m.tube([a, (a + b) / 2 + o * 0.015, b, (b + d) / 2, d], np.array([0.062, 0.058, 0.052, 0.046, 0.044]), slot, 9, (0, 0, 0, 0.5), caps=True)
    h = (np.asarray(e, float) - o * inner * 0.75 + UP * 0.045) if bend is None else np.asarray(bend[0], float) + t * ((np.asarray(e, float) - bend[0]) @ t) + (UP * np.cos(a0 - 0.2 / bend[1]) + o * np.sin(a0 - 0.2 / bend[1])) * (bend[1] + 0.05)              # the hood, crumpled
    blob(m, h, (t, UP, o), (0.15, 0.048, 0.11), slot, e=0.9, dent=0.22, rng=rng)


def bag(m, p, o, slot, trim, rng):
    """A rucksack that stands at p, its front towards o."""
    o = unit(o)
    t = np.cross(UP, o)
    lean = unit(UP - o * 0.12)
    f = unit(np.cross(t, lean))
    c = np.asarray(p, float) + lean * 0.225
    blob(m, c, (t, lean, f), (0.155, 0.225, 0.095), slot, e=0.55, dent=0.05, rng=rng, seg=(12, 16))
    blob(m, c - lean * 0.085 + f * 0.085, (t, lean, f), (0.120, 0.105, 0.045), slot, e=0.5, dent=0.06, rng=rng)
    blob(m, c + lean * 0.10 + f * 0.088, (t, lean, f), (0.105, 0.006, 0.012), trim, e=0.6)
    for sg in (-1, 1):
        a = c + lean * 0.17 - f * 0.085 + t * sg * 0.06
        m.tube([a, a - f * 0.05 - lean * 0.07 + t * sg * 0.02, a - f * 0.055 - lean * 0.20 + t * sg * 0.035, a - f * 0.01 - lean * 0.32 + t * sg * 0.04], np.array([0.017, 0.019, 0.018, 0.012]), trim, 6, (0, 0, 0, 0.5), caps=True)
    m.tube([c + lean * 0.215 + t * 0.03 - f * 0.04, c + lean * 0.262 - f * 0.045, c + lean * 0.215 - t * 0.03 - f * 0.04], np.array([0.009, 0.010, 0.009]), trim, 6, (0, 0, 0, 0.5))


def bottle(m, p, rng):
    m.lathe(p, UP, [(0.0, 0.0), (0.031, 0.002), (0.033, 0.02), (0.033, 0.135), (0.027, 0.165), (0.013, 0.188), (0.013, 0.212), (0.0, 0.213)], "bottle", 14, (0, 0, 0, 0.4))
    m.lathe(np.asarray(p) + UP * 0.205, UP, [(0.0, 0.0), (0.0155, 0.0), (0.0155, 0.018), (0.0, 0.019)], "cloth_rust", 12, (0, 0, 0, 0.4))


def board(m, p, along, up, slot="board", rng=None):
    """A skateboard that lies at p: along its length, up the way its upper side looks. Deck, trucks, wheels."""
    a, u = unit(along), unit(up)
    s = np.cross(u, a)
    x = np.linspace(-0.405, 0.405, 19)
    k = np.abs(x)
    lift = 0.40 * np.maximum(k - 0.25, 0.0) ** 1.2
    half = 0.103 * np.sqrt(np.clip(1 - np.maximum(0, (k - 0.31) / 0.097) ** 2, 0, 1)) + 1e-4
    v = np.array([-1.0, -0.6, 0.0, 0.6, 1.0])
    conc = 0.010 * np.abs(v) ** 2
    c = np.asarray(p, float) + u * 0.085
    G = np.array([[c + a * xx + s * (vv * h) + u * (l + cc * (1 if kk < 0.3 else 0.4)) for vv, cc in zip(v, conc)] for xx, h, l, kk in zip(x, half, lift, k)])
    n = len(x)
    for sg, sl in ((1, "cloth_grip"), (-1, slot)):
        V = (G + u * sg * 0.0055).reshape(-1, 3)
        N = np.tile(u * sg, (len(V), 1))
        T = []
        for i in range(n - 1):
            for j in range(4):
                b = i * 5 + j
                T += [(b, b + 1, b + 5), (b + 1, b + 6, b + 5)]
        T = np.array(T)
        g = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
        back = (g @ (u * sg)) < 0
        T[back] = T[back][:, [0, 2, 1]]
        m.add(V, N, np.column_stack([np.repeat(x, 5), np.tile(v * 0.1, n)]), T.tolist(), sl, (0, 0, 0, 0.5))
    rim = np.vstack([G[:, 0], G[::-1, 4]])
    for i in range(len(rim)):
        A, B = rim[i], rim[(i + 1) % len(rim)]
        o = unit(np.cross(B - A, u)) if np.linalg.norm(B - A) > 1e-6 else s
        if o @ ((A + B) / 2 - c) < 0:
            o, A, B = -o, B, A
        m.quad(A - u * 0.0055, B - u * 0.0055, B + u * 0.0055, A + u * 0.0055, slot, (0, 0, 0, 0.5), n=o)
    for sg in (-1, 1):
        w = c + a * sg * 0.18 - u * 0.0055
        m.box(w - u * 0.012, a, u, -s, (0.075, 0.024, 0.055), "rail_top", (0, 0, 0, 0.5))
        m.tube([w - u * 0.045 - s * 0.098, w - u * 0.045 + s * 0.098], np.array([0.010, 0.010]), "rail_top", 8, (0, 0, 0, 0.5))
        m.box(w - u * 0.030, a, u, -s, (0.030, 0.030, 0.10), "rail_top", (0, 0, 0, 0.5))
        for q in (-1, 1):
            e = w - u * 0.0525 + s * q * 0.083
            m.lathe(e - s * 0.0165, s, [(0.0, 0.0), (0.020, 0.0), (0.0265, 0.005), (0.0265, 0.028), (0.020, 0.033), (0.0, 0.033)], "cloth_cream", 14, (0, 0, 0, 0.5))


def radio(m, p, o, rng):
    o = unit(o)
    t = np.cross(UP, o)
    c = np.asarray(p, float)
    m.box(c + UP * 0.115, t, UP, o, (0.46, 0.21, 0.13), "cloth_grip", (0, 0, 0, 0.5), bevel=0.012)
    for sg in (-1, 1):
        m.lathe(c + UP * 0.10 + t * sg * 0.145 + o * 0.066, o, [(0.0, 0.004), (0.045, 0.001), (0.066, 0.006), (0.072, 0.010), (0.075, 0.0)], "steel_dark", 20, (0, 0, 0, 0.4))
        m.tube([c + UP * 0.215 + t * sg * 0.17, c + UP * 0.275 + t * sg * 0.15], np.array([0.008, 0.008]), "steel_dark", 6, (0, 0, 0, 0.5))
    m.tube([c + UP * 0.275 - t * 0.15, c + UP * 0.275 + t * 0.15], np.array([0.011, 0.011]), "steel_dark", 8, (0, 0, 0, 0.5), caps=True)
    m.box(c + UP * 0.155 + o * 0.067, t, UP, o, (0.12, 0.055, 0.008), "rail_top", (0, 0, 0, 0.5))
    m.tube([c + UP * 0.22 + t * 0.19 - o * 0.05, c + UP * 0.62 + t * 0.30 - o * 0.06], np.array([0.0035, 0.0020]), "rail_top", 5, (0, 0, 0, 0.5))


def top(q, yaw_too=True):
    """Where a prop's upper side is: its middle."""
    return np.asarray(q["pos"], float) + UP * q["size"][1]


def laid(m, p, o, slot, rng, w=0.46, d=0.30):
    """Cloth that lies folded on something, flat (4 cm at most): p its middle, o which way its longer side looks."""
    o = unit(np.asarray(o, float) * [1, 0, 1])
    t = np.cross(UP, o)
    for k, (kw, kd, y) in enumerate(((1.0, 1.0, 0.006), (0.92, 0.90, 0.019))):
        ph = rng.uniform(0, 6.28, 4)
        u, v = np.linspace(-0.5, 0.5, 13), np.linspace(-0.5, 0.5, 9)
        P = np.zeros((len(u), len(v), 3))
        for i, a in enumerate(u):
            for j, b in enumerate(v):
                e = 1 - 0.10 * (np.sin(7 * b + ph[0]) + 1) / 2
                edge = max(0.0, max(abs(a), abs(b)) - 0.40) / 0.10
                P[i, j] = np.asarray(p, float) + t * (a * w * kw * e) + o * (b * d * kd * (1 - 0.08 * np.sin(6 * a + ph[1]))) + UP * (y + 0.0065 * (1 + np.sin(9 * a + 4 * b + ph[2]) * np.sin(8 * b + ph[3])) * (1 - 0.8 * edge))
        sheet(m, P, slot)


# Where nobody can ride: the top of the wall north of the basin, beside those who sit there (people.py), and the viaduct. y, z of the wall's top; x along it
WALL = (9.6, -55.28)
DECK = (15.4, 18.75)


def fit(d):
    """What lies where (d: dress.Dress). On what somebody can jump on (drums) only what is flat; whatever stands up is out of everybody's reach."""
    m, rng = d.M, np.random.default_rng(404)
    P = {q["name"]: q for q in d.meta["props"] if q["kind"] in ON}
    n = 0

    def has(name):
        return name in P
    for name, o, slot in (("Yard Drum Two", (0.8, 0, 0.6), "cloth_navy"), ("Yard Drum Three", (-0.75, 0, 0.66), "cloth_rust"), ("Hall Drum One", (-0.9, 0, -0.4), "cloth_olive")):
        if has(name):
            q = P[name]
            r = min(q["size"][0], q["size"][2]) / 2
            k = min(1.0, 2 * r * 0.80 / np.hypot(0.46, 0.30)) if q["size"][0] < 0.75 else 1.0
            laid(m, top(q), o, slot, rng, w=0.46 * k, d=0.30 * k)
            n += 1
    y, z = WALL
    if d.meta.get("groups"):
        bag(m, (26.72, y, z), unit((-0.25, 0, 1.0)), "cloth_navy", "cloth_grip", rng)
        bottle(m, (25.30, y, z + 0.06), rng)
        board(m, (23.62, y + 0.002, z + 0.02), unit((1.0, 0, 0.06)), UP, "board_red", rng)
        radio(m, (12.45, y, z), unit((0.3, 0, 1.0)), rng)
        bottle(m, (14.02, y, z + 0.05), rng)
        y, z = DECK
        bag(m, (-34.35, y, z), unit((0.5, 0, -1.0)), "cloth_olive", "cloth_grip", rng)
        board(m, (-31.2, y + 0.002, z + 0.10), unit((1.0, 0, 0.25)), UP, "board_green", rng)
        n += 7
    if has("Works Hut"):
        q = top(P["Works Hut"])
        board(m, q + (0.45, 0.005, 0.9), unit((0.9, 0, 0.35)), UP, "board_red", rng)
        n += 1
    if has("Works Van"):
        q = top(P["Works Van"])
        board(m, q + (-0.4, 0.005, 0.2), unit((1.0, 0, 0.12)), UP, "board_green", rng)
        n += 1
    d.count("left by skaters", n)
    return n


# The old tip rails: out of the hall's western door and round to the edge of the channel, where the carts with what the rakes brought up were tipped. Flush with the yard.
RAILS = dict(y=2.6, start=(-5.0, -2.0), bend=(-19.8, 1.0), r=3.0, end=7.85, gauge=0.60)


def rail_way(step=0.2):
    """The middle of the track in plan (x, z)."""
    a, c, r = RAILS["start"], RAILS["bend"], RAILS["r"]
    out = [(x, a[1]) for x in np.arange(a[0], c[0], -1.4)]
    t = np.linspace(0, np.pi / 2, int(r * np.pi / 2 / step) + 1)
    out += [(c[0] - r * np.sin(k), c[1] - r * np.cos(k)) for k in t]
    out += [(c[0] - r, z) for z in np.linspace(c[1], RAILS["end"], 6)[1:]]
    return np.array(out)


def strip(m, way, off, half, y, slot, col=(0, 0, 0, 0.5)):
    """A flat strip along a way in plan, `off` metres to its right."""
    way = np.asarray(way, float)
    d = np.gradient(way, axis=0)
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    e = np.column_stack([-d[:, 1], d[:, 0]])                                     # to the right of who walks along it, seen from above with z towards him
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(way, axis=0), axis=1))])
    A, B = way + e * (off - half), way + e * (off + half)
    n = len(way)
    V = np.zeros((2 * n, 3))
    V[0::2, 0], V[0::2, 2] = A[:, 0], A[:, 1]
    V[1::2, 0], V[1::2, 2] = B[:, 0], B[:, 1]
    V[:, 1] = y
    uv = np.column_stack([np.repeat(L, 2), np.tile([off - half, off + half], n)])
    T = []
    for i in range(n - 1):
        T += [(2 * i, 2 * i + 2, 2 * i + 1), (2 * i + 1, 2 * i + 2, 2 * i + 3)]
    T = np.array(T)
    g = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    T[g[:, 1] < 0] = T[g[:, 1] < 0][:, [0, 2, 1]]
    m.add(V, np.tile(UP, (2 * n, 1)), uv, T.tolist(), slot, col)


def tracks(d, way=None):
    """The rails themselves: the head, worn bright, the groove the flange ran in, and the bar that keeps the concrete off it."""
    way = rail_way() if way is None else way
    y = RAILS["y"]
    n = 0
    # (in lengths, with the gap of a fishplate between them)
    for a in range(0, len(way) - 1, 8):
        w = way[a:a + 9]
        if len(w) < 2:
            break
        for sg in (-1, 1):
            o = sg * RAILS["gauge"] / 2
            strip(d.M, w, o, 0.030, y + 0.006, "iron_strip")
            strip(d.M, w, o - sg * 0.049, 0.021, y + 0.003, "steel_dark")
            strip(d.M, w, o - sg * 0.080, 0.010, y + 0.005, "iron")
            n += 1
    d.count("rails in the yard", n)
    return n


def forks(d):
    """The fork of a tree where the solid trunk ends higher than what is drawn of it (seen by tests/prove/prove_drawn): a knot of wood stands there."""
    rng, n = np.random.default_rng(12), 0
    for t in d.meta.get("trees", []):
        if abs(t["pos"][0] - 1.0) < 0.2 and abs(t["pos"][2] + 30.4) < 0.2:
            for at, r in (((0.945, 6.105, -30.40), 0.050), ((1.025, 6.128, -30.335), 0.040)):
                blob(d.M, at, np.eye(3), (r, r, r), "bark_stem", e=0.95, dent=0.10, rng=rng)
            n += 1
    d.count("knots", n)
