"""A hamlet on the far bank: what one looks at over the river, so that the long view has more in it than trees. Seven houses, a chapel with a steeple, a boathouse with a landing stage and a boat.
Seen from sixty metres and more, so: true proportions, true materials (the level's own), openings and chimneys, no more. land.py builds it with the rest of the far things and keeps trees off it.
.venv/bin/python tools/art/test_far.py holds it on the ground and out of the trees."""
import numpy as np

UP = np.array([0.0, 1.0, 0.0])

# x, z of its middle; length along its ridge, depth, height of the eaves; turned (degrees, 0: the ridge along x); walls, roof; chimneys along the ridge (-1..1); a wing?
HOUSES = [
    (14.0, 107.5, 9.5, 6.2, 4.7, 8.0, "plaster", "slate", (-0.8,), False),
    (25.5, 112.0, 8.0, 6.0, 5.6, -14.0, "stone_wall", "slate", (0.8,), True),
    (35.0, 105.5, 7.2, 5.6, 3.6, 84.0, "plinth_white", "slate", (-0.6,), False),
    (44.5, 111.5, 11.0, 6.6, 5.4, 4.0, "brick_wall", "slate", (-0.85, 0.85), False),
    (63.5, 108.5, 8.4, 6.0, 4.4, -20.0, "plaster", "slate", (0.75,), True),
    (73.0, 114.0, 9.0, 6.2, 5.0, 12.0, "stone_wall", "slate", (-0.8,), False),
    (3.0, 113.5, 8.6, 5.8, 4.2, -6.0, "brick_wall", "slate", (0.7,), False),
]
CHAPEL = (54.5, 117.5, 12.0, 7.0, 5.6, 100.0)
BOATHOUSE = (19.0, 97.2)


def frame(x, z, turn, y):
    a = np.radians(turn)
    r = np.array([np.cos(a), 0, -np.sin(a)])                            # along the ridge
    f = np.array([np.sin(a), 0, np.cos(a)])                             # across it
    return np.array([x, y, z]), r, f


def wall(m, a, b, y0, y1, slot, col):
    """An upright wall from a to b (in plan), its front to the right of who goes from a to b... seen from outside, a is on the left."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    m.quad([a[0], y0, a[2]], [b[0], y0, b[2]], [b[0], y1, b[2]], [a[0], y1, a[2]], slot, col)


def opening(m, p, r, n, w, h, frame_slot="plinth_white", dark="steel_dark", sill=True):
    """A window or a door: a dark pane behind a pale frame, as flat pieces one before the other (nobody comes near). p: the middle of its foot on the wall."""
    col = (0, 0, 0, 0.5)
    u = np.cross(n, UP)
    u = -u if u @ r < 0 else u
    c = p + UP * h / 2

    def piece(q, ww, hh, out, slot):
        z = np.cross(u, UP)
        e = u if z @ n > 0 else -u
        a = q + n * out - e * ww / 2 - UP * hh / 2
        m.quad(a, a + e * ww, a + e * ww + UP * hh, a + UP * hh, slot, col)
    piece(c, w, h, 0.02, dark)
    t = 0.10
    for s in (-1, 1):
        piece(c + u * s * w / 2, t, h + t, 0.05, frame_slot)
        piece(c + UP * s * h / 2, w + t, t, 0.05, frame_slot)
    if w < 1.4 and sill:
        piece(c, 0.05, h, 0.04, frame_slot)
        piece(c + UP * h * 0.12, w, 0.05, 0.04, frame_slot)


def house(m, x, z, L, D, e, turn, walls, roof, chimneys, wing, y, rng, pitch=0.92):
    o, r, f = frame(x, z, turn, y)
    tone = (0, 0, 0, float(rng.uniform(0.3, 0.7)))
    h = D / 2 * pitch
    c = [o - r * L / 2 + f * D / 2, o + r * L / 2 + f * D / 2, o + r * L / 2 - f * D / 2, o - r * L / 2 - f * D / 2]
    for i in range(4):
        wall(m, c[i], c[(i + 1) % 4], y - 1.2, y + e, walls, tone)
    for s in (-1, 1):                                                   # gables
        a, b = o + r * s * L / 2 - f * s * D / 2 * -1, o + r * s * L / 2 - f * s * D / 2
        tri = [a + UP * e, b + UP * e, o + r * s * L / 2 + UP * (e + h)]
        n = r * s
        if np.cross(tri[1] - tri[0], tri[2] - tri[0]) @ n < 0:
            tri = [tri[1], tri[0], tri[2]]
        m.add(tri, n, [(0, 0), (D, 0), (D / 2, h)], [(0, 1, 2)], walls, tone)
    over, ext = 0.35, 0.35
    rise = h / (D / 2)
    for s in (-1, 1):                                                   # two slopes, with eaves that stand out
        lo = o + f * s * (D / 2 + over) + UP * (e - over * rise)
        hi = o + UP * (e + h + 0.06)
        a, b = lo - r * (L / 2 + ext), lo + r * (L / 2 + ext)
        c2, d2 = hi + r * (L / 2 + ext), hi - r * (L / 2 + ext)
        n = np.cross(b - a, d2 - a)
        q = [a, b, c2, d2] if n[1] > 0 else [b, a, d2, c2]
        m.quad(*q, roof, tone)
        under = [p - UP * 0.10 for p in (q[1], q[0], q[3], q[2])]
        m.quad(*under, "timber_dark", tone)
        for p, s2 in ((a, -1), (b, 1)):                                 # the verge's board
            e2 = (d2 if s2 < 0 else c2)
            u = (e2 - p) / np.linalg.norm(e2 - p)
            m.bar(p - UP * 0.06, e2 - UP * 0.06, np.cross(u, r), r, 0.16, 0.05, "timber_dark", tone, True)
    for k in chimneys:
        p = o + r * k * (L / 2 - 0.45) + UP * (e + h + 0.35)
        m.box(p - UP * 0.5, r, UP, f * -1 if np.dot(np.cross(r, UP), f) < 0 else f, (0.75, 2.3, 0.6), "brick_wall", tone)
        m.box(p + UP * 0.70, r, UP, f * -1 if np.dot(np.cross(r, UP), f) < 0 else f, (0.9, 0.12, 0.75), "brick_wall", tone)
        for j in (-0.16, 0.16):
            m.lathe(p + r * j + UP * 0.76, UP, [(0.10, 0.0), (0.085, 0.35), (0.10, 0.38)], "brick_clay", 8, tone)
    # windows on both long sides and the ends
    two = e > 4.3
    n = max(2, int(L / 2.7))
    for s in (-1, 1):
        door = int(rng.integers(0, n)) if s < 0 else -1
        for k in range(n):
            u = (k + 0.5) / n - 0.5
            p = o + r * u * L + f * s * D / 2
            if k == door:
                opening(m, p + UP * 0.05, r if s > 0 else -r, f * s, 1.0, 2.05, dark="timber_dark", sill=False)
            else:
                opening(m, p + UP * 0.95, r if s > 0 else -r, f * s, 0.95, 1.25)
            if two:
                opening(m, p + UP * (e - 1.55), r if s > 0 else -r, f * s, 0.85, 1.10)
    for s in (-1, 1):
        for yy in ([0.95] if not two else [0.95, e - 1.55]):
            opening(m, o + r * s * L / 2 + UP * yy, f if s < 0 else -f, r * s, 0.9, 1.15)
        opening(m, o + r * s * L / 2 + UP * (e + 0.35), f if s < 0 else -f, r * s, 0.6, 0.75)
    if wing:
        q = o + r * L * 0.18 + f * -(D / 2 + 1.9)
        house(m, q[0], q[2], 4.4, 3.9, e * 0.62, turn + 90, walls, roof, (), False, y, rng)


def chapel(m, y, rng):
    x, z, L, D, e, turn = CHAPEL
    tone = (0, 0, 0, 0.45)
    house(m, x, z, L, D, e, turn, "stone_wall", "slate", (), False, y, rng, pitch=1.25)
    o, r, f = frame(x, z, turn, y)
    t = o - r * (L / 2 + 1.7)
    w, H, S = 3.6, 12.6, 9.5
    az = np.cross(r, UP)
    m.box(t + UP * (H / 2 - 0.6), r, UP, az, (w, H + 1.2, w), "stone_wall", tone, skip=("-y",))
    m.box(t + UP * (H + 0.10), r, UP, az, (w + 0.35, 0.28, w + 0.35), "granite_ashlar", tone)
    for k in (4.6, 9.2):
        m.box(t + UP * k, r, UP, az, (w + 0.16, 0.16, w + 0.16), "granite_ashlar", tone)
    top = t + UP * (H + 0.24 + S)
    c = [t + UP * (H + 0.24) + r * sx * (w / 2 + 0.05) + az * sz * (w / 2 + 0.05) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for i in range(4):
        a, b = c[i], c[(i + 1) % 4]
        n = np.cross(b - a, top - a)
        n /= np.linalg.norm(n)
        tri = [a, b, top]
        if n @ (((a + b) / 2) - t) < 0:
            tri, n = [b, a, top], -n
        m.add(tri, n, [(0, 0), (w, 0), (w / 2, S)], [(0, 1, 2)], "slate", tone)
    m.tube([top - UP * 0.3, top + UP * 1.1], [0.04, 0.03], "steel_dark", 6, tone)
    m.box(top + UP * 0.75, r, UP, az, (0.6, 0.06, 0.06), "steel_dark", tone)
    for d in (r, -r, az, -az):                                           # the bell's openings, and a clock
        p = t + d * w / 2
        s = np.cross(UP, d)
        for j in (-0.6, 0.6):
            m.box(p + s * j + UP * (H - 1.9) + d * 0.01, s, UP, d, (0.75, 1.9, 0.04), "steel_dark", tone)
        m.lathe(p + UP * (H - 4.3) + d * 0.02, d, [(0.0, 0.10), (0.78, 0.10), (0.80, 0.06), (0.86, 0.06), (0.86, 0.0)], "plinth_white", 20, tone)


def boathouse(m, L, rng):
    x, z = BOATHOUSE
    y = L.y
    tone = (0, 0, 0, 0.5)
    X, Z = np.array([1.0, 0, 0]), np.array([0, 0, 1.0])
    # on piles at the water's edge, its gable to the river
    for dx in (-1.9, 1.9):
        for dz in (-3.2, 0.0, 3.2):
            m.tube([[x + dx, y - 1.4, z + dz], [x + dx, y + 1.0, z + dz]], 0.13, "timber_dark", 8, tone)
    house(m, x, z, 6.6, 4.4, 2.5, 90.0, "timber", "slate", (), False, y + 0.95, rng, pitch=0.85)
    # the landing stage, with posts, and a boat tied up
    for k in range(34):
        m.box([x + 4.2 + 0.0, y + 0.62, z - 6.4 + 0.30 * k], X, UP, -np.cross(UP, X) if np.dot(np.cross(X, UP), -np.cross(UP, X)) > 0 else np.cross(UP, X), (1.5, 0.05, 0.26), "timber", (0, 0, 0, float(rng.random())))
    for k in range(5):
        for dx in (3.5, 4.9):
            m.tube([[x + dx, y - 1.4, z - 6.3 + 2.5 * k], [x + dx, y + (1.25 if dx > 4 else 0.8), z - 6.3 + 2.5 * k]], 0.09, "timber_dark", 8, tone)
    b = np.array([x + 6.0, y, z - 3.4])
    n = 9
    for sg in (-1, 1):
        P = []
        for i in range(n):
            t = i / (n - 1) * 2 - 1
            hw = 0.72 * (1 - abs(t) ** 2.6)
            P.append([b + Z * t * 2.1 + X * sg * (hw + 0.02) + UP * (0.42 + 0.16 * t * t), b + Z * t * 2.0 + X * sg * hw * 0.55 + UP * -0.10])
        for i in range(n - 1):
            q = [P[i][1], P[i + 1][1], P[i + 1][0], P[i][0]]
            nn = np.cross(q[1] - q[0], q[3] - q[0])
            if nn @ (X * sg) < 0:
                q = [q[1], q[0], q[3], q[2]]
            m.quad(*q, "steel_red", tone)
            m.quad(q[1], q[0], q[3], q[2], "timber", tone)
    for t in (-0.9, 0.3):
        m.box(b + Z * t + UP * 0.30, X, UP, np.cross(X, UP), (1.2, 0.04, 0.22), "timber", tone)


def barge(m, L, rng, x=-18.0, z=88.2, turn=3.0, l=17.0, w=4.3):
    """A grab barge that keeps the river's bed clear, moored: hull, hatches, wheelhouse, a short mast."""
    y = L.y
    o, r, f = frame(x, z, turn, y)
    n = 15
    t = np.linspace(-1, 1, n)
    hw = w / 2 * np.clip(1.06 - np.abs(t) ** 7, 0.30, 1.0)
    sheer = 0.95 + 0.38 * t ** 4
    tone = (0, 0, 0, 0.5)
    for sg in (-1, 1):
        for lo, hi, slot in ((-0.4, 0.28, "steel_red"), (0.28, 1.0, "steel_dark")):
            for i in range(n - 1):
                a, b = o + r * t[i] * l / 2 + f * sg * hw[i], o + r * t[i + 1] * l / 2 + f * sg * hw[i + 1]
                q = [a + UP * (lo if lo < 0 else lo), b + UP * (lo if lo < 0 else lo), b + UP * (hi if hi < 1 else sheer[i + 1]), a + UP * (hi if hi < 1 else sheer[i])]
                if np.cross(q[1] - q[0], q[3] - q[0]) @ (f * sg) < 0:
                    q = [q[1], q[0], q[3], q[2]]
                m.quad(*q, slot, tone)
        pts = [o + r * t[i] * l / 2 + f * sg * hw[i] + UP * (sheer[i] + 0.05) for i in range(n)]
        m.tube(pts, 0.07, "timber_dark", 6, tone)
    for s in (-1, 1):
        a, b = o + r * s * l / 2 - f * hw[0], o + r * s * l / 2 + f * hw[0]
        q = [a - UP * 0.4, b - UP * 0.4, b + UP * sheer[0], a + UP * sheer[0]]
        if np.cross(q[1] - q[0], q[3] - q[0]) @ (r * s) < 0:
            q = [q[1], q[0], q[3], q[2]]
        m.quad(*q, "steel_dark", tone)
    for i in range(n - 1):
        a, b = o + r * t[i] * l / 2, o + r * t[i + 1] * l / 2
        m.quad(a + f * hw[i] + UP * (sheer[i] - 0.12), b + f * hw[i + 1] + UP * (sheer[i + 1] - 0.12), b - f * hw[i + 1] + UP * (sheer[i + 1] - 0.12), a - f * hw[i] + UP * (sheer[i] - 0.12), "timber", tone, n=UP)
    az = np.cross(r, UP)
    m.box(o + r * -0.6 + UP * 1.15, r, UP, az, (7.4, 0.75, 2.7), "machine_green", tone)
    for k in range(6):
        m.box(o + r * (-3.9 + 1.3 * k) + UP * 1.55, r, UP, az, (0.10, 0.10, 2.8), "steel_dark", tone)
    c = o + r * 5.4
    m.box(c + UP * 1.75, r, UP, az, (2.6, 1.9, 2.5), "plinth_white", tone)
    m.box(c + UP * 2.76, r, UP, az, (3.0, 0.12, 2.9), "steel_red", tone)
    for d, e, ww in ((r, az, 2.1), (-r, az, 2.1), (az, r, 2.1), (-az, r, 2.1)):
        half = 1.3 if abs(d @ r) > 0.5 else 1.25
        u = np.cross(UP, d)
        m.box(c + d * (half + 0.005) + UP * 2.15, u, UP, d, (ww, 0.75, 0.03), "steel_dark", tone)
        for j in (-0.36, 0.36):
            m.box(c + d * (half + 0.02) + UP * 2.15 + u * j, u, UP, d, (0.07, 0.8, 0.03), "plinth_white", tone)
    m.tube([c + r * 0.6 + UP * 2.8, c + r * 0.6 + UP * 5.4], [0.05, 0.03], "steel_dark", 6, tone)
    m.lathe(c - r * 0.8 + UP * 2.8, UP, [(0.16, 0.0), (0.16, 0.9), (0.19, 0.92), (0.19, 1.0), (0.14, 1.0)], "steel_dark", 10, tone)
    g = o - r * 6.0
    m.box(g + UP * 1.6, r, UP, az, (1.5, 1.4, 1.5), "steel_red", tone)
    m.tube([g + UP * 2.2, g - r * 1.6 + UP * 5.2, g - r * 4.4 + UP * 5.9], [0.12, 0.10, 0.07], "steel_dark", 7, tone)
    m.tube([g + r * 0.4 + UP * 2.3, g - r * 1.6 + UP * 5.2], [0.03, 0.03], "steel_dark", 5, tone)
    m.tube([g - r * 4.4 + UP * 5.9, g - r * 4.4 + UP * 2.6], [0.02, 0.02], "steel_dark", 5, tone)
    m.box(g - r * 4.4 + UP * 2.3, r, UP, az, (0.7, 0.6, 0.7), "steel_dark", tone)


def build(m, L):
    rng = np.random.default_rng(61)
    n = 0
    barge(m, L, rng)
    for h in HOUSES:
        y = ground(L, h[0], h[1])
        house(m, *h, y, rng)
        n += 1
    chapel(m, ground(L, CHAPEL[0], CHAPEL[1]), rng)
    boathouse(m, L, rng)
    # walls of field stone between the gardens
    for x0, z0, x1, z1 in ((9.0, 103.6, 20.0, 103.2), (29.0, 102.5, 40.5, 102.2), (40.5, 102.2, 50.0, 104.0), (60.0, 103.4, 79.0, 105.5)):
        a, b = np.array([x0, 0, z0]), np.array([x1, 0, z1])
        k = max(2, int(np.linalg.norm(b - a) / 3))
        for i in range(k):
            p, q = a + (b - a) * i / k, a + (b - a) * (i + 1) / k
            p[1], q[1] = ground(L, p[0], p[2]) + 0.35, ground(L, q[0], q[2]) + 0.35
            d = (q - p) / np.linalg.norm(q - p)
            m.bar(p, q, np.cross(d, UP), UP, 0.42, 1.25, "stone_wall", (0, 0, 0, float(rng.random())), True)
    return n


def ground(L, x, z):
    return float(L.h(np.array([float(x)]), np.array([float(z)]))[0])


def clear(x, z, h=99.0):
    """Is a tree so high at this place in the hamlet's way? Round a house and before it (towards the river, where one looks from) nothing higher than a garden's bush."""
    if h < 3.4:
        return False
    for q in [(H[0], H[1], H[2], H[3]) for H in HOUSES] + [(CHAPEL[0], CHAPEL[1], 12.0, 12.0)]:
        r = max(q[2], q[3]) / 2
        if np.hypot(x - q[0], z - q[1]) < r + 3.2:
            return True
        if abs(x - q[0]) < r + 1.5 and q[1] - 26 < z < q[1]:
            return True
    return abs(x - BOATHOUSE[0] - 1.5) < 6.5 and abs(z - BOATHOUSE[1]) < 6.5


def smoke(L, rng):
    """Of two hearths: soft cards that go up and lean with the air (as dam.py's mist: x, y, z, half the size, its own time, how thick)."""
    out = []
    for i in (0, 3):
        x, z, l, d, e, turn, _, _, ch, _ = HOUSES[i]
        o, r, f = frame(x, z, turn, ground(L, x, z))
        p = o + r * ch[0] * (l / 2 - 0.45) + UP * (e + d / 2 * 0.92 + 2.6)
        for k in range(8):
            out.append((p[0] + 0.45 * k ** 1.35 + rng.normal(0, 0.10), p[1] + 1.15 * k, p[2] + rng.normal(0, 0.2), 0.55 + 0.36 * k, float(rng.random()), 0.34 * (1 - k / 9.0) ** 1.3))
    return out
