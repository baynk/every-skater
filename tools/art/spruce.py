"""A spruce, grown from nothing: whole branches modelled needle by needle, drawn flat into a cut-out sheet, then set on a stem as folded, drooping cards.

.venv/bin/python tools/art/spruce.py   writes work/art/tex/spruce.png (+ tex.json) and work/art/geo/spruce.npz (three trees, three levels of detail)."""
import json
import os
import sys

import cv2
import numpy as np
from scipy import ndimage as ndi

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from impostor import draw
from world import WORK

CW, CH, SS = 512, 1024, 3                                          # one branch: 1.3 m across, 2.6 m long
LONG, HALF = 2.6, 0.65


def twig(a, b, sag, n):
    """Points of a twig from a to b that hangs a little."""
    t = np.linspace(0, 1, n)[:, None]
    p = a + (b - a) * t
    p[:, 2] -= sag * (t[:, 0] ** 2)
    return p


def branch(rng, young=False):
    """Segments (a, b, radius, age) of one branch lying along +y from the stem, x across, z up; age 0 at the tips."""
    seg = []
    L = LONG * 0.97
    ax = np.column_stack([np.cumsum(rng.normal(0, 0.006, 40)), np.linspace(0, L, 40), 0.05 * np.sin(np.linspace(0, 2.4, 40))])
    for i in range(39):
        seg.append((ax[i], ax[i + 1], 0.014 * (1 - i / 42), 1 - i / 39))
    y = 0.16 if not young else 0.05
    side = 1
    while y < L * 0.985:
        f = y / L
        k = min(int(f * 39), 38)
        c = ax[k] + (ax[k + 1] - ax[k]) * (f * 39 - k)
        for s in (side, -side):
            prof = (1 - f) ** 0.62 * min(1.0, 0.30 + f * 2.6)
            ln = HALF * 1.12 * prof * rng.choice([1.0, 0.88, 0.72, 0.5, 0.95], p=[0.3, 0.25, 0.2, 0.1, 0.15]) * rng.uniform(0.85, 1.08) + 0.03
            if rng.random() < 0.10:
                continue
            ang = np.radians(rng.normal(52 - 10 * f, 7))
            d = np.array([s * np.sin(ang), np.cos(ang), rng.normal(-0.10, 0.12)])
            c0 = c + np.array([0, rng.normal(0, 0.02), 0])
            q = twig(c0, c0 + d / np.linalg.norm(d) * ln, 0.22 * ln, 7)
            for i in range(6):
                seg.append((q[i], q[i + 1], 0.005, (1 - i / 6) * 0.7))
            # side shoots, shorter towards the tip
            u = 0.10
            while u < 0.93 and ln > 0.10:
                j = min(int(u * 6), 5)
                e0 = q[j] + (q[j + 1] - q[j]) * (u * 6 - j)
                for s2 in (-1, 1):
                    if rng.random() < 0.30:
                        continue
                    a2 = ang * s + s2 * np.radians(rng.normal(44, 8))
                    l2 = ln * 0.36 * (1 - u) ** 0.8 * rng.uniform(0.6, 1.15) + 0.022
                    d2 = np.array([np.sin(a2), np.cos(a2), rng.normal(-0.30, 0.2)])
                    q2 = twig(e0, e0 + d2 / np.linalg.norm(d2) * l2, 0.2 * l2, 4)
                    for i in range(3):
                        seg.append((q2[i], q2[i + 1], 0.003, (1 - i / 3) * 0.35))
                u += rng.uniform(0.045, 0.075) / ln
        side = -side
        y += rng.uniform(0.050, 0.085) * (0.8 if young else 1.0)
    return seg


def dress_twigs(seg, rng):
    """Triangles with colour for the twigs' wood and needles."""
    V, C, n = [], [], 0
    A = np.array([s[0] for s in seg])
    B = np.array([s[1] for s in seg])
    R = np.array([s[2] for s in seg])
    age = np.array([s[3] for s in seg])
    d = B - A
    L = np.linalg.norm(d, axis=1)
    d /= np.maximum(L, 1e-9)[:, None]
    up = np.array([0, 0, 1.0])
    side = np.cross(d, up)
    side /= np.maximum(np.linalg.norm(side, axis=1, keepdims=True), 1e-6)
    quads = np.stack([A - side * R[:, None], A + side * R[:, None], B + side * R[:, None], B - side * R[:, None]], 1)
    cols = np.repeat((np.array([0.060, 0.040, 0.026]) * (0.7 + 0.5 * rng.random((len(A), 1))))[:, None], 4, 1)
    V.append(quads)
    C.append(cols)
    per = np.maximum(1, (L * 760).astype(int))
    i = np.repeat(np.arange(len(A)), per)
    t = rng.random(len(i))
    p = A[i] + d[i] * (L[i] * t)[:, None]
    up2 = np.cross(side, d)
    phi = rng.uniform(0, 2 * np.pi, len(i))
    rad = side[i] * np.cos(phi)[:, None] + up2[i] * (np.abs(np.sin(phi)) * 0.8 + np.sin(phi) * 0.2)[:, None]
    lean = np.radians(rng.normal(52, 12, len(i)))
    nd = d[i] * np.cos(lean)[:, None] + rad * np.sin(lean)[:, None]
    ln = rng.uniform(0.013, 0.021, len(i))
    w = np.cross(nd, up)
    w /= np.maximum(np.linalg.norm(w, axis=1, keepdims=True), 1e-6)
    w *= 0.0011
    tip = p + nd * ln[:, None]
    quads = np.stack([p - w, p + w, tip + w * 0.5, tip - w * 0.5], 1)
    fresh = np.clip(1 - age[i] * 2.2, 0, 1)[:, None]
    base = np.array([0.028, 0.050, 0.022]) * (1 - fresh) + np.array([0.060, 0.098, 0.032]) * fresh
    base = base * rng.uniform(0.6, 1.35, (len(i), 1)) + np.array([0.012, 0.008, 0.0]) * rng.random((len(i), 1))
    dead = rng.random((len(i), 1)) < 0.012
    base = np.where(dead, np.array([0.14, 0.085, 0.04]), base)
    cols = np.stack([base * 0.75, base * 0.75, base * 1.1, base * 1.1], 1)
    V.append(quads)
    C.append(cols)
    V, C = np.concatenate(V), np.concatenate(C)
    T = np.arange(len(V) * 4).reshape(-1, 4)
    return V.reshape(-1, 3), np.column_stack([C.reshape(-1, 3), np.ones(len(V) * 4)]), np.vstack([T[:, [0, 1, 2]], T[:, [0, 2, 3]]])


def sheet():
    """Four branches side by side, seen from above; the stem runs up the sheet from the root at the bottom."""
    rgb, al = np.zeros((CH, CW * 4, 3), np.float32), np.zeros((CH, CW * 4), np.float32)
    white = np.ones((4, 4, 4), np.float32)
    for k in range(4):
        rng = np.random.default_rng(40 + k)
        V, C, T = dress_twigs(branch(rng, young=k == 3), rng)
        M, W = CH * SS, CW * SS
        s = (M - 8) / LONG
        # drawn on the tall canvas: x right, y up the branch, z towards the eye
        x = np.stack([W / 2 + V[:, 0] * s, M - 4 - V[:, 1] * s], 1).astype(np.float32)
        out, zb = np.zeros((M, W, 8), np.float32), np.full((M, W), -1e9, np.float32)
        nrm = np.zeros_like(V, np.float32)
        nrm[:, 2] = 1
        draw(x[T], V[:, 2][T].astype(np.float32), np.zeros((len(T), 3, 2), np.float32), C[T].astype(np.float32), nrm[T], white, False, out, zb)
        cov = out[..., 3]
        z = np.where(cov > 0, zb, 0)
        near = ndi.gaussian_filter(np.where(cov > 0, z, 0), 10 * SS) / np.maximum(ndi.gaussian_filter(cov, 10 * SS), 1e-3)
        deep = np.clip(1.0 + (z - near) / 0.07, 0.35, 1.25)
        # the inside of the branch is shaded by what grows over it
        dens = ndi.gaussian_filter(cov, 14 * SS)
        shade = np.clip(1.12 - 0.45 * dens, 0.5, 1.1)
        col = out[..., :3] * (deep * shade * cov)[..., None]
        A = cv2.resize(cov, (CW, CH), interpolation=cv2.INTER_AREA)
        c = cv2.resize(col, (CW, CH), interpolation=cv2.INTER_AREA) / np.maximum(A, 1e-3)[..., None]
        ok = A > 0.2
        idx = ndi.distance_transform_edt(~ok, return_distances=False, return_indices=True)
        c = c[idx[0], idx[1]]
        rgb[:, k * CW:(k + 1) * CW] = c
        al[:, k * CW:(k + 1) * CW] = A
        print("branch", k, len(T), "triangles, cover %.2f" % (A > 0.4).mean(), "mean", c[ok].mean(0).round(3), flush=True)
    q = np.clip(rgb * 4.0, 0, 1)                                   # stored at four times the colour so eight bits hold the dark greens
    s = np.where(q <= 0.0031308, 12.92 * q, 1.055 * np.maximum(q, 0) ** (1 / 2.4) - 0.055)
    cv2.imwrite(os.path.join(WORK, "tex", "spruce.png"), (np.dstack([s[..., ::-1], np.clip(al * 1.3, 0, 1)]) * 255 + 0.5).astype(np.uint8))
    bg = np.full(rgb.shape, 0.55)
    cv2.imwrite(os.path.join(WORK, "look", "spruce.jpg"), (np.clip(s * al[..., None] + bg * (1 - al[..., None]), 0, 1)[..., ::-1] * 255).astype(np.uint8))
    p = os.path.join(WORK, "tex", "tex.json")
    m = json.load(open(p))
    m["spruce"] = dict(tile=1.0, mean=[0.03, 0.06, 0.03], cutout=True, cut=0.40, **{"from": [dict(id="own", page="tools/art/spruce.py", author="this project", licence="own work")]})
    json.dump(m, open(p, "w"), indent=1)


def unit(v):
    return v / np.maximum(np.linalg.norm(v), 1e-9)


def tree(seed, H, R, lod):
    rng = np.random.default_rng(seed)
    V, Nn, UV, T, C = [], [], [], [], []
    n = 0
    per = (7, 7, 6)[lod]
    gap = (0.36, 0.50, 0.74)[lod] * (0.7 + 0.3 * H / 20)
    wide = (1.0, 1.18, 1.45)[lod]
    y = 0.05 * H
    k = 0
    while y < H * 0.988:
        f = y / H
        r = R * (1 - f) ** 0.78 * (0.90 + 0.10 * np.sin(f * 41 + seed * 2)) + 0.14
        if f < 0.14:
            r *= 0.62 + 0.38 * f / 0.14
        rows = [(per, 1.0, 0.0)]
        if lod == 0 or (lod == 1 and k % 2 == 0):
            rows.append((4, 0.62, 0.5))                            # the weaker branches between the whorls
        for count, size, lift in rows:
            m = max(3, int(round(count * (0.65 + 0.35 * (1 - f)))))
            a0 = rng.uniform(0, 2 * np.pi)
            for i in range(m):
                if rng.random() < 0.06 + 0.20 * max(0, 0.20 - f):
                    continue
                a = a0 + 2 * np.pi * i / m + rng.normal(0, 0.18)
                L = r * size * rng.uniform(0.74, 1.10)
                d = np.array([np.cos(a), 0, np.sin(a)])
                s = np.array([-np.sin(a), 0, np.cos(a)])
                e0 = np.radians(-24 + 58 * f ** 0.8 + rng.normal(0, 6))      # down at the foot of the tree, up at its head
                e1 = e0 + np.radians(6 + 4 * (1 - f))
                e2 = e1 + np.radians(14 + 10 * (1 - f))                      # tips turn up
                q = [d * 0.05 + np.array([0, y + lift * gap + rng.uniform(-0.4, 0.4) * gap, 0])]
                for e, g in ((e0, 0.42), (e1, 0.33), (e2, 0.25)):
                    q.append(q[-1] + (d * np.cos(e) + np.array([0, np.sin(e), 0])) * L * g)
                if lod == 2:
                    q = [q[0], q[2], q[3]]
                    st = [0.0, 0.75, 1.0]
                else:
                    st = [0.0, 0.42, 0.75, 1.0]
                w = (0.33 * L + 0.13) * wide * rng.uniform(0.88, 1.12)
                fold = np.radians(rng.normal(34 - 14 * f, 6))                # both sides hang
                roll = rng.normal(0, 0.16)
                cell = 3 if f > 0.86 else int(rng.integers(3))
                if size < 1 and rng.random() < 0.4:
                    cell = 3
                uc = (cell + 0.5) / 4
                for hand in (-1, 1):
                    edge = unit(s * hand * np.cos(fold + hand * roll) - np.array([0, 1, 0]) * np.sin(fold + hand * roll))
                    b = n
                    for j, p in enumerate(q):
                        o = p + edge * w
                        for pt, u in ((p, uc), (o, uc + hand * 0.5 / 4 * 0.985)):
                            V.append(pt)
                            UV.append((u, 1.0 - 0.005 - st[j] * 0.99))
                            rr = np.hypot(pt[0], pt[2]) / max(r, 0.2)
                            face = unit(np.cross(edge, q[-1] - q[0]) * hand * -1)
                            if face[1] < 0:
                                face = -face
                            out = unit(np.array([pt[0], 0.35 * r, pt[2]]))
                            Nn.append(unit(face * 0.45 + out * 0.65))
                            li = float(np.clip(0.18 + 0.86 * rr ** 1.15, 0.16, 1.0)) * (1.0 if u == uc else 0.90)
                            C.append([1, 1, 1, li * (0.82 + 0.18 * f)])
                            n += 1
                    for j in range(len(q) - 1):
                        e = b + 2 * j
                        T += [(e, e + 1, e + 3), (e, e + 3, e + 2)]
        y += gap * rng.uniform(0.85, 1.12) * (1.0 - 0.35 * f)
        k += 1
    # the leader
    for a in (0.3, 1.87):
        d = np.array([np.cos(a), 0, np.sin(a)]) * 0.26 * H / 20 * 1.4
        b = n
        for pt, uvp in ((np.array([0, H * 0.965, 0]) - d, (0.755, 0.45)), (np.array([0, H * 0.965, 0]) + d, (0.995, 0.45)), (np.array([0, H * 1.012, 0]) + d * 0.4, (0.95, 0.01)), (np.array([0, H * 1.012, 0]) - d * 0.4, (0.80, 0.01))):
            V.append(pt)
            UV.append(uvp)
            Nn.append(np.array([0, 1.0, 0]))
            C.append([1, 1, 1, 1])
            n += 1
        T += [(b, b + 1, b + 2), (b, b + 2, b + 3)]
    sides = (8, 6, 4)[lod]
    tv, tn, tu, tt, tc = [], [], [], [], []
    rr = 0.0135 * H
    for j, f in enumerate((0, 0.02, 0.5, 1.0)):
        for i in range(sides + 1):
            a = 2 * np.pi * i / sides
            q = rr * (1.35 if j == 0 else 1.0) * (1 - f) + 0.01
            tv.append((np.cos(a) * q, f * H * 0.985, np.sin(a) * q))
            tn.append((np.cos(a), 0, np.sin(a)))
            tu.append((i / sides * 1.5, f * H / 2.0))
            tc.append((1, 1, 1, 0.35))
    for j in range(3):
        for i in range(sides):
            a = j * (sides + 1) + i
            tt += [(a, a + sides + 1, a + 1), (a + 1, a + sides + 1, a + sides + 2)]
    g = lambda q: np.array(q, float)
    return dict(leaf=dict(V=g(V), N=g(Nn), UV=g(UV), T=np.array(T), COL=g(C)), bark=dict(V=g(tv), N=g(tn), UV=g(tu), T=np.array(tt), COL=g(tc)))


def main():
    sheet()
    out = {}
    for v, (seed, H, R) in enumerate([(1, 20.0, 3.9), (2, 23.0, 4.0), (3, 15.0, 3.4)]):
        for l in range(3):
            t = tree(seed, H, R, l)
            for part, d in t.items():
                for k, a in d.items():
                    out["%d_%d_%s_%s" % (v, l, part, k)] = a
            print("spruce", v, "lod", l, len(t["leaf"]["T"]) + len(t["bark"]["T"]), "triangles")
    np.savez(os.path.join(WORK, "geo", "spruce.npz"), **out)


if __name__ == "__main__":
    main()
