"""How much of the sky a man keeps off the ground: the sums of the shader (world.gdshaderinc, body_shade) against the truth.

He is nineteen capsules (the truth: rays over the hemisphere) or what the shader takes him for: until round 1 two balls at the board, hips and a capsule to
the chest (old); now tubes along his limbs, his trunk and the board, each with the closed form for the light a tube keeps off, and balls for the hips and
the hands (new). Poses come from the game (tools/art/poses.json: bones of him lying, sitting, with a hand down, riding, beside a wall).
.venv/bin/python tools/art/contact.py [--poses FILE]   prints darkening beside every part that is near the ground, and the error of both"""
import argparse
import json
import os

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
CAP, CAP_BALL, FLOOR = 0.80, 0.75, 0.32
# from, to, radius, beyond the far end
TUBES = [("Hips", "Head", 0.155, 0.16), ("LeftUpperLeg", "LeftLowerLeg", 0.080, 0.0), ("RightUpperLeg", "RightLowerLeg", 0.080, 0.0),
         ("LeftLowerLeg", "LeftFoot", 0.064, 0.0), ("RightLowerLeg", "RightFoot", 0.064, 0.0), ("LeftLowerArm", "LeftHand", 0.042, 0.0),
         ("RightLowerArm", "RightHand", 0.042, 0.0), ("LeftFoot", "LeftToes", 0.048, 0.08), ("RightFoot", "RightToes", 0.048, 0.08)]
BALLS = [("Hips", 0.15), ("LeftHand", 0.062), ("RightHand", 0.062)]
BOARD = (0.30, 0.085, 0.082)              # half its length, radius, height of the deck over the board's own origin


def tube(P, N, a, b, R):
    """Share of the light a tube from a to b keeps off points P with normals N (the closed form for a thin one: R / pi times the integral)."""
    d = b - a
    L = np.linalg.norm(d)
    d = d / max(L, 1e-6)
    q = a - P
    l1 = q @ d
    l2 = l1 + L
    o = q - d * l1[:, None]
    d2 = np.maximum((o * o).sum(1), R * R * 0.5)
    r1, r2 = d2 + l1 * l1, d2 + l2 * l2
    dd = np.sqrt(d2)
    ang = np.arctan2(dd * L, d2 + l1 * l2)
    I = (N * o).sum(1) * ((l2 / r2 - l1 / r1) / dd + ang / d2) + (N @ d) * dd * (1 / r1 - 1 / r2)
    return np.clip(R / np.pi * I, 0.0, CAP)


def ball(P, N, c, R):
    q = c - P
    l2 = np.maximum((q * q).sum(1), 1e-4)
    return np.clip((N * q).sum(1) / np.sqrt(l2) * R * R / l2, 0.0, CAP_BALL)


def shape(B):
    """Tubes and balls of a pose (bones by name, board: origin, up, back)."""
    g = {k: np.array(v, float) for k, v in B.items() if k not in ("board", "ground")}
    t = []
    for f, e, R, more in TUBES:
        a, b = g[f], g[e]
        b = b + (b - a) / max(np.linalg.norm(b - a), 1e-6) * more
        t.append((a, b, R))
    o, u, z = (np.array(x, float) for x in B["board"])
    c = o + u * BOARD[2]
    t.append((c - z * BOARD[0], c + z * BOARD[0], BOARD[1]))
    hand = lambda s: g[s + "Hand"] + ((g[s + "MiddleProximal"] - g[s + "Hand"]) if s + "MiddleProximal" in g else (g[s + "Hand"] - g[s + "LowerArm"]) * 0.33)
    b = [(g["Hips"], BALLS[0][1]), (hand("Left"), BALLS[1][1]), (hand("Right"), BALLS[2][1])]
    return t, b


def new(P, N, B):
    t, b = shape(B)
    k = np.ones(len(P))
    for a, e, R in t:
        k *= 1.0 - tube(P, N, a, e, R)
    for c, R in b:
        k *= 1.0 - ball(P, N, c, R)
    wall = 0.5 + 0.5 * np.abs(N[:, 1])
    return np.maximum(1.0 - (1.0 - k) * wall, FLOOR)


def old(P, N, B):
    """body_shade() as it was until round 1."""
    g = {k: np.array(v, float) for k, v in B.items() if k not in ("board", "ground")}
    o, u, z = (np.array(x, float) for x in B["board"])
    p = o + u * 0.10
    b0, b1 = p - z * 0.24, p + z * 0.24
    k = np.ones(len(P))
    for c in (b0, b1):
        q = c - P
        l2 = np.maximum((q * q).sum(1), 1e-4)
        k *= 1 - np.minimum(np.maximum((N * q).sum(1) / np.sqrt(l2), 0) * 0.0144 / l2, 0.8)
    a = g["Hips"] - P
    ab = (g["UpperChest"] - g["Hips"]) * 1.75
    s = np.clip(-(a @ ab) / max(ab @ ab, 1e-4), 0, 1)
    q = a + ab * s[:, None]
    l2 = (q * q).sum(1) + 0.02
    k *= 1 - np.minimum(np.maximum((N * q).sum(1) / np.sqrt(l2), 0) * 0.0625 / l2, 0.75) * (0.62 + 0.38 * np.abs(N[:, 1]))
    k = np.maximum(k, 0.34)
    return np.where(((b0 - P) ** 2).sum(1) > 5.0, 1.0, k)


CAPS = [("LeftUpperLeg", "LeftLowerLeg", .080, 0), ("RightUpperLeg", "RightLowerLeg", .080, 0), ("LeftLowerLeg", "LeftFoot", .062, 0), ("RightLowerLeg", "RightFoot", .062, 0),
        ("LeftFoot", "LeftToes", .040, .08), ("RightFoot", "RightToes", .040, .08), ("LeftUpperArm", "LeftLowerArm", .050, 0), ("RightUpperArm", "RightLowerArm", .050, 0),
        ("LeftLowerArm", "LeftHand", .040, 0), ("RightLowerArm", "RightHand", .040, 0), ("Hips", "Spine", .140, 0), ("Spine", "Chest", .135, 0), ("Chest", "UpperChest", .140, 0),
        ("UpperChest", "Neck", .120, 0), ("Head", "Head", .105, .10), ("LeftHand", "LeftMiddleProximal", .034, .07), ("RightHand", "RightMiddleProximal", .034, .07)]


def solid(B):
    g = {k: np.array(v, float) for k, v in B.items() if k not in ("board", "ground")}
    out = []
    for f, e, R, more in CAPS:
        if f not in g or e not in g:
            continue
        a, b = g[f], g[e]
        d = b - a
        if f == "Head":
            d = g["Head"] - g["Neck"]
        b = b + d / max(np.linalg.norm(d), 1e-6) * more
        out.append((a, b, R))
    return out


def rays(n, seed=3):
    r = np.random.default_rng(seed)
    u, v = (np.arange(n) + 0.5) / n, r.permutation(n) / n
    s = np.sqrt(u)
    return np.stack([s * np.cos(2 * np.pi * v), np.sqrt(1 - u), s * np.sin(2 * np.pi * v)], 1)       # cosine over the hemisphere round +y


def blocked(p, D, B):
    """Which of the directions D from p meet him or his board."""
    hit = np.zeros(len(D), bool)
    o, u, z = (np.array(x, float) for x in B["board"])
    x = np.cross(u, z)
    for a, b, R in solid(B):
        ba, oa = b - a, p - a
        baba, bard, baoa = ba @ ba, D @ ba, ba @ oa
        rdoa, oaoa = D @ oa, oa @ oa
        A = baba - bard * bard
        Bq = baba * rdoa - baoa * bard
        C = baba * oaoa - baoa * baoa - R * R * baba
        h = Bq * Bq - A * C
        ok = h >= 0
        tt = np.where(ok, (-Bq - np.sqrt(np.maximum(h, 0))) / np.where(np.abs(A) < 1e-9, 1e-9, A), -1)
        y = baoa + tt * bard
        body = ok & (y > 0) & (y < baba) & (tt > 0)
        for e, oc in ((y <= 0, oa), (y > 0, p - b)):
            bq = D @ oc
            cq = oc @ oc - R * R
            hq = bq * bq - cq
            body |= e & (hq > 0) & (-bq - np.sqrt(np.maximum(hq, 0)) > 0)
        hit |= body
    c = o + u * 0.09
    den = D @ u
    tt = ((c - p) @ u) / np.where(np.abs(den) < 1e-9, 1e-9, den)
    q = p + D * tt[:, None] - c
    return hit | ((tt > 0) & (np.abs(q @ z) < 0.40) & (np.abs(q @ x) < 0.10))


def truth(P, N, B, n=1500):
    """The same by rays against capsules, and against the deck as a flat thing."""
    H = rays(n)
    out = np.zeros(len(P))
    for i in range(len(P)):
        m = N[i]
        t = np.cross(m, [0.3, 0.1, 0.9] if abs(m[1]) > 0.7 else [0, 1, 0])
        t /= np.linalg.norm(t)
        D = H[:, :1] * t + H[:, 1:2] * m + H[:, 2:] * np.cross(t, m)
        out[i] = 1.0 - blocked(P[i], D, B).mean()
    return out


WIDE = 0.42                                # tangent of half the width of the light that body_cast() in world.gdshaderinc stands for


def cover(P, d, a, b, R):
    """tube_cover() of the shader: how much of a wide light from d a tube covers."""
    t = b - a
    L = np.linalg.norm(t)
    t = t / max(L, 1e-6)
    o = P - a
    od, dt, ot = o @ d, d @ t, o @ t
    s = np.clip((ot - od * dt) / max(1 - dt * dt, 1e-3), 0, L)
    q = a + t * s[:, None] - P
    h = q @ d
    v = np.clip(0.5 - 1.15 * (np.linalg.norm(q - d * h[:, None], axis=1) - R) / np.maximum(h, 0.02), 0, 1)
    return np.where(h < 0, 0.0, v * v * (3 - 2 * v) * np.minimum(1.0, R * 1.8 / (0.18 + 0.42 * h)))


def cast(P, d, B):
    """body_cast() of the shader (without its edge): the share of a wide light from d that he keeps off."""
    d = np.asarray(d, float) / np.linalg.norm(d)
    tubes, _ = shape(B)
    return np.minimum(sum(cover(P, d, a, b, R) for a, b, R in tubes), 0.92)


def truth_cast(P, d, B, n=400):
    d = np.asarray(d, float) / np.linalg.norm(d)
    r = np.random.default_rng(6)
    rr, w = np.sqrt((np.arange(n) + 0.5) / n) * WIDE, r.permutation(n) / n * 2 * np.pi
    t = np.cross(d, [0.3, 0.1, 0.9] if abs(d[1]) > 0.7 else [0, 1, 0])
    t /= np.linalg.norm(t)
    D = d + (np.cos(w) * rr)[:, None] * t + (np.sin(w) * rr)[:, None] * np.cross(d, t)
    D /= np.linalg.norm(D, axis=1, keepdims=True)
    return np.array([blocked(p, D, B).mean() for p in P])


def spots(B, ground):
    """Points on the ground beside every part that is within 0.16 m of it, 0.06 and 0.14 m out on four sides; and a grid round him."""
    g = {k: np.array(v, float) for k, v in B.items() if k not in ("board", "ground")}
    P, name = [], []
    for k in ("LeftHand", "RightHand", "Hips", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot", "Head", "LeftLowerArm", "RightLowerArm"):
        h = g[k][1] - ground
        if h > (0.30 if k in ("Hips", "Head") else 0.17):
            continue
        for r in ((0.06, 0.14) if k not in ("Hips", "Head") else (0.16, 0.28)):
            for w in range(4):
                P.append([g[k][0] + r * np.cos(w * np.pi / 2 + 0.4), ground, g[k][2] + r * np.sin(w * np.pi / 2 + 0.4)])
                name.append((k, r))
    return np.array(P).reshape(-1, 3), name


def grid(B, ground, half=1.1, step=0.1):
    c = np.array(B["Hips"], float)
    x = np.arange(-half, half + 1e-6, step)
    X, Z = np.meshgrid(c[0] + x, c[2] + x)
    return np.stack([X.ravel(), np.full(X.size, ground), Z.ravel()], 1)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--poses", default=os.path.join(HERE, "poses.json"))
    a = ap.parse_args()
    for name, B in json.load(open(a.poses)).items():
        lows = [v[1] for k, v in B.items() if k not in ("board", "ground")] + [B["board"][0][1]]
        ground = B.get("ground", min(lows) - 0.02)
        P, what = spots(B, ground)
        G = grid(B, ground)
        up = lambda Q: np.tile([0.0, 1.0, 0.0], (len(Q), 1))
        tg = truth(G, up(G), B, 600)
        print("\n%s: round him (grid of 0.1 m): truth keeps off %.3f on the average, old %.3f (rms error %.3f), new %.3f (rms error %.3f)" % (
            name, 1 - tg.mean(), 1 - old(G, up(G), B).mean(), np.sqrt(((old(G, up(G), B) - tg) ** 2).mean()), 1 - new(G, up(G), B).mean(),
            np.sqrt(((new(G, up(G), B) - tg) ** 2).mean())))
        if len(P):
            t, o, n = truth(P, up(P), B, 900), old(P, up(P), B), new(P, up(P), B)
            for key in sorted(set(what)):
                m = [i for i, w in enumerate(what) if w == key]
                print("  %-13s %.2f m beside: truth %.2f  old %.2f  new %.2f" % (key[0], key[1], 1 - t[m].mean(), 1 - o[m].mean(), 1 - n[m].mean()))
        # a wall 0.30 m behind the hips
        h = np.array(B["Hips"], float)
        for dist in (0.25, 0.45):
            y = np.arange(ground + 0.1, ground + 1.8, 0.1)
            z = np.arange(-0.8, 0.81, 0.1)
            Y, Z = np.meshgrid(y, z)
            W = np.stack([np.full(Y.size, h[0] - dist), Y.ravel(), h[2] + Z.ravel()], 1)
            nw = np.tile([1.0, 0.0, 0.0], (len(W), 1))
            print("  wall %.2f m off: darkest truth %.2f  old %.2f  new %.2f" % (dist, 1 - truth(W, nw, B, 400).min(), 1 - old(W, nw, B).min(), 1 - new(W, nw, B).min()))
