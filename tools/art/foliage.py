"""Trees: the Bistro lime (CC BY 4.0) pruned to an autumn crown, three variants, four levels of detail, set where the level has its stand-ins.

Run with python -I (it reads a downloaded file):  .venv/bin/python -I tools/art/foliage.py
Writes work/art/geo/trees.npz (game meshes + placements) and work/art/geo/extra_trees.npz (occluders for the bake).
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cv2
import numpy as np
from scipy import ndimage as ndi
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree

from glbread import Glb
from world import ROOT, WORK

SRC = os.path.join(ROOT, "assets_src", "models", "bistro_linde_tree", "bistro_linde_tree.glb")
TEX = os.path.join(WORK, "tex")


def weld(V, T, q=2000):
    u, inv = np.unique(np.round(V * q).astype(np.int64), axis=0, return_inverse=True)
    inv = inv.reshape(-1)
    Tw = inv[T]
    e = np.vstack([Tw[:, [0, 1]], Tw[:, [1, 2]]])
    n, lab = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(len(u), len(u))), directed=False)
    return lab[Tw[:, 0]], n


def load():
    g = Glb(SRC)
    trunk, cards = None, []
    for name, mat, V, N, UV, T in g.parts():
        if "Trunk" in mat["name"]:
            trunk = dict(V=V, N=N, UV=UV, T=T)
            continue
        lab, n = weld(V, T)
        order = np.argsort(lab, kind="stable")
        cut = np.flatnonzero(np.diff(lab[order])) + 1
        for tri in np.split(order, cut):
            t = T[tri]
            used, inv = np.unique(t, return_inverse=True)
            cards.append(dict(V=V[used], N=N[used], UV=UV[used], T=inv.reshape(-1, 3), green="Green" in mat["name"]))
    for c in cards:
        e1, e2 = c["V"][c["T"][:, 1]] - c["V"][c["T"][:, 0]], c["V"][c["T"][:, 2]] - c["V"][c["T"][:, 0]]
        x = np.cross(e1, e2)
        c["area"] = np.linalg.norm(x, axis=1).sum() / 2
        c["c"] = c["V"].mean(0)
        # affine map from texture to space, for a plain quad in place of the cut-out
        A = np.column_stack([c["UV"], np.ones(len(c["UV"]))])
        c["map"], *_ = np.linalg.lstsq(A, c["V"], rcond=None)
    cards = [c for c in cards if c["area"] > 0.02]
    return trunk, cards


CLEAR = 5.0                                       # model metres: 2.9 m over the foot of the smallest that stands in the plaza


def strew(V, T, step=0.12):
    """Points on every triangle, its corners among them, and the triangle of each."""
    P, of = [V[T].reshape(-1, 3)], [np.repeat(np.arange(len(T)), 3)]
    q = V[T]
    n = np.ceil(np.linalg.norm(np.diff(q[:, [0, 1, 2, 0]], axis=1), axis=2).max(1) / step).astype(int)
    for k in np.unique(n):
        t = np.flatnonzero(n == k)
        for i in range(k + 1):
            for j in range(k + 1 - i):
                w = np.array([i, j, k - i - j]) / k
                P.append((q[t] * w[None, :, None]).sum(1))
                of.append(t)
    return np.vstack(P), np.concatenate(of)


def prune(trunk, cards, low=CLEAR):
    """Street trees are pruned clear of heads: a bough that hangs lower than `low` goes, with the twigs it carries and its leaves. The great boughs that fork off
    the stem under 2 m stay: they are solid (tools/level/trunk.py)."""
    V, T = trunk["V"], trunk["T"]
    lab, n = weld(V, T)
    q = V[T]
    foot = np.full(n, np.inf)
    np.minimum.at(foot, lab, q[:, :, 1].min(1))
    size = np.bincount(lab, np.linalg.norm(np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]), axis=1), minlength=n)
    P, of = strew(V, T)
    of = lab[of]
    gone = np.zeros(n, bool)
    order = np.argsort(-size)
    for k in order:                                                   # the greater first: what carries a piece is greater than the piece
        if foot[k] < 2.0:
            continue
        gone[k] = foot[k] < low
        if not gone[k]:
            other = (size[of] > size[k])
            d, i = cKDTree(P[other]).query(P[of == k])
            gone[k] = gone[of[other][i[d.argmin()]]]
    m = ~gone[lab]
    used, inv = np.unique(T[m], return_inverse=True)
    tree = {a: trunk[a][used] for a in ("V", "N", "UV")}
    tree["T"] = inv.reshape(-1, 3)
    if not gone.any():
        return tree, cards
    c = np.array([c["c"] for c in cards])
    d0, d1 = cKDTree(P[~gone[of]]).query(c)[0], cKDTree(P[gone[of]]).query(c)[0]
    return tree, [c for c, a, b in zip(cards, d0, d1) if not (b < a and a > 0.5)]


def shape(trunk, cards):
    """A street tree: slimmer stem, crown lifted clear of heads."""
    def lift(y):
        t = np.clip((y - 0.6) / 2.2, 0, 1)
        return y + 1.7 * t * t * (3 - 2 * t)
    V = trunk["V"]
    ax = np.median(V[(V[:, 1] > 0.4) & (V[:, 1] < 1.4)][:, [0, 2]], axis=0)
    d = V[:, [0, 2]] - ax
    r = np.linalg.norm(d, axis=1)
    t = np.clip((r - 0.45) / 0.8, 0, 1)
    f = 0.50 + 0.50 * t * t * (3 - 2 * t)
    V[:, [0, 2]] = d * f[:, None]
    V[:, 1] = lift(V[:, 1])
    for c in cards:
        c["V"] = c["V"].copy()
        dy = lift(c["c"][1]) - c["c"][1]
        c["V"] += [-ax[0], dy, -ax[1]]
        c["c"] = c["V"].mean(0)
        c["map"] = c["map"] + np.array([[0, 0, 0], [0, 0, 0], [-ax[0], dy, -ax[1]]])
    return prune(trunk, [c for c in cards if c["V"][:, 1].min() > 3.9 or np.hypot(*c["c"][[0, 2]]) < 1.2])


def trunk_lod(tr, keep):
    """Keep the biggest pieces of wood."""
    lab, n = weld(tr["V"], tr["T"])
    e1, e2 = tr["V"][tr["T"][:, 1]] - tr["V"][tr["T"][:, 0]], tr["V"][tr["T"][:, 2]] - tr["V"][tr["T"][:, 0]]
    a = np.bincount(lab, np.linalg.norm(np.cross(e1, e2), axis=1) / 2, minlength=n)
    big = np.argsort(-a)
    cum = np.cumsum(a[big]) / a.sum()
    ok = np.zeros(n, bool)
    ok[big[:np.searchsorted(cum, keep) + 1]] = True
    m = ok[lab]
    used, inv = np.unique(tr["T"][m], return_inverse=True)
    return dict(V=tr["V"][used], N=tr["N"][used], UV=tr["UV"][used], T=inv.reshape(-1, 3))


def crown_light(cards):
    """Openness of every card: how little foliage stands between it and the sky, on a half-metre grid."""
    C = np.array([c["c"] for c in cards])
    A = np.array([c["area"] for c in cards])
    lo = C.min(0) - 1
    h = 0.5
    n = np.ceil((C.max(0) + 1 - lo) / h).astype(int)
    D = np.zeros(n)
    ix = ((C - lo) / h).astype(int)
    np.add.at(D, tuple(ix.T), A)
    D = ndi.gaussian_filter(D, 0.7) / h ** 2 * 0.5            # optical depth per cell crossed
    dirs = []
    for el in (12, 35, 60, 85):
        k = max(1, int(round(10 * np.cos(np.radians(el)))))
        for j in range(k):
            az = 2 * np.pi * (j + 0.5 * (el == 35)) / k
            dirs.append((np.cos(az) * np.cos(np.radians(el)), np.sin(np.radians(el)), np.sin(az) * np.cos(np.radians(el))))
    dirs = np.array(dirs)
    T = np.zeros((len(C), len(dirs)))
    for k, d in enumerate(dirs):
        s = np.zeros(len(C))
        for st in np.arange(0.5, 9, 0.5):
            p = ((C + d * st - lo) / h).astype(int)
            ok = np.all((p >= 0) & (p < n), axis=1)
            s[ok] += D[tuple(p[ok].T)]
        T[:, k] = np.exp(-0.75 * s)
    w = 0.35 + 0.65 * dirs[:, 1]
    return (T * w).sum(1) / w.sum()


PALETTE = np.array([                              # linear rgb, yellows to russet, with a little late green
    (0.50, 0.30, 0.045), (0.44, 0.24, 0.035), (0.36, 0.17, 0.03), (0.52, 0.36, 0.07), (0.27, 0.12, 0.03), (0.34, 0.30, 0.06), (0.22, 0.24, 0.055)])
PWEIGHT = np.array([0.30, 0.22, 0.14, 0.16, 0.06, 0.08, 0.04])


CLUSTER = 0.66                                    # half the side of a clump's picture, metres


def clusters(cards, light):
    """Sixteen clumps cut out of the real crown, drawn flat into one sheet: what a crown is made of from eight metres on."""
    from impostor import draw, picture
    leaf = picture(open(os.path.join(TEX, "leaf_lime.png"), "rb").read())
    C = np.array([c["c"] for c in cards])
    rng = np.random.default_rng(77)
    CELL, SS = 512, 3
    M = CELL * SS
    sheet = np.zeros((CELL * 4, CELL * 4, 4), np.float32)
    outer = np.flatnonzero(light > np.percentile(light, 35))
    k, tries = 0, 0
    while k < 16 and tries < 400:
        tries += 1
        c0 = C[rng.choice(outer)] + rng.normal(0, 0.1, 3)
        d = np.linalg.norm(C - c0, axis=1)
        idx = np.flatnonzero(d < CLUSTER * 0.92)
        if len(idx) < 14:
            continue
        idx = idx[np.argsort(-np.clip(1.6 - 1.0 * d[idx] / CLUSTER, 0.02, 1.0) * rng.random(len(idx)))]
        area = np.cumsum([cards[i]["area"] for i in idx])
        idx = idx[:np.searchsorted(area, rng.uniform(3.4, 5.5)) + 1]
        az = rng.uniform(0, 2 * np.pi)
        cs, sn = np.cos(az), np.sin(az)
        Rm = np.array([[cs, 0, sn], [0, 1, 0], [-sn, 0, cs]])
        out, zb = np.zeros((M, M, 8), np.float32), np.full((M, M), -1e9, np.float32)
        for i in idx:
            c = cards[i]
            v = (c["c"] + (c["V"] - c["c"]) * 1.22 - c0) @ Rm.T
            x = np.stack([M / 2 + v[:, 0] * M / 2 / CLUSTER, M / 2 - v[:, 1] * M / 2 / CLUSTER], 1).astype(np.float32)
            tone = rng.uniform(0.55, 1.35) * (1 + np.clip(rng.normal(0, 0.15), -0.35, 0.35) * np.array([1.0, -0.6, -0.3]))
            col = np.column_stack([np.repeat(tone[None] * 2.0, len(v), 0), np.ones(len(v))]).astype(np.float32)
            n = np.repeat(np.array([[0, 0, 1.0]], np.float32), len(v), 0)
            draw(x[c["T"]], v[:, 2][c["T"]].astype(np.float32), c["UV"][c["T"]].astype(np.float32), col[c["T"]], n[c["T"]], leaf, True, out, zb)
        cov = out[..., 3]
        A = cv2.resize(cov, (CELL, CELL), interpolation=cv2.INTER_AREA)
        fill = (A > 0.42).mean()
        if not 0.27 < fill < 0.45:
            continue
        z = np.where(cov > 0, zb, 0)
        deep = np.clip(0.92 + z / CLUSTER * 0.75, 0.22, 1.25)
        yy = np.linspace(1.10, 0.84, M)[:, None]
        col = out[..., :3] * (deep * yy * cov)[..., None]
        c = cv2.resize(col, (CELL, CELL), interpolation=cv2.INTER_AREA) / np.maximum(A, 1e-3)[..., None]
        ok = A > 0.25
        ii = ndi.distance_transform_edt(~ok, return_distances=False, return_indices=True)
        c = c[ii[0], ii[1]]
        yx = (k // 4 * CELL, k % 4 * CELL)
        sheet[yx[0]:yx[0] + CELL, yx[1]:yx[1] + CELL] = np.dstack([c, A])
        k += 1
    m = np.average(sheet[..., :3].reshape(-1, 3), axis=0, weights=sheet[..., 3].reshape(-1))
    rgb = np.clip(sheet[..., :3] / m * 0.5, 0, 1)                      # 0.5 = the vertex colour unchanged
    q = np.where(rgb <= 0.0031308, 12.92 * rgb, 1.055 * np.maximum(rgb, 0) ** (1 / 2.4) - 0.055)
    cv2.imwrite(os.path.join(TEX, "leaf_cluster.png"), (np.clip(np.dstack([q[..., ::-1], sheet[..., 3]]), 0, 1) * 255 + 0.5).astype(np.uint8))
    bg = np.full(q.shape, 0.75)
    cv2.imwrite(os.path.join(WORK, "look", "cluster.jpg"), (np.clip(q * np.array([1.0, .75, .35]) * sheet[..., 3:] + bg * (1 - sheet[..., 3:]), 0, 1)[..., ::-1] * 255).astype(np.uint8))
    p = os.path.join(TEX, "tex.json")
    meta = json.load(open(p))
    meta["leaf_cluster"] = dict(tile=1.0, mean=[0.4, 0.25, 0.04], cutout=True, cut=0.42, **{"from": meta["leaf_lime"]["from"]})
    json.dump(meta, open(p, "w"), indent=1)
    fill = [(sheet[k // 4 * CELL:k // 4 * CELL + CELL, k % 4 * CELL:k % 4 * CELL + CELL, 3] > 0.42).mean() for k in range(16)]
    print("clusters", k, "drawn, cover %.2f to %.2f" % (min(fill), max(fill)), flush=True)
    return np.array(fill)


def variant(trunk, cards, light, seed, mirror, keep, fill):
    rng = np.random.default_rng(seed)
    C = np.array([c["c"] for c in cards])
    top = C[:, 1].max()
    cen = np.array([C[:, 0].mean(), C[:, 1].mean() - 0.6, C[:, 2].mean()])
    # leaves fall first from the outside and the top; gaps come in clumps
    grid = rng.random((9, 9, 9))
    p = (C - C.min(0)) / (np.ptp(C, axis=0)) * 7.99
    clump = ndi.map_coordinates(grid, p.T, order=1)
    out = np.linalg.norm((C - cen) / (np.ptp(C, axis=0) / 2), axis=1)
    score = rng.random(len(C)) * 0.5 + clump * 0.6 - 0.25 * np.clip(out - 0.7, 0, 1)
    order = np.argsort(-score)
    sel = order[:int(len(C) * keep)]
    hue = ndi.map_coordinates(rng.random((6, 6, 6)), (p * 0.62).T, order=1)
    # more green inside and low, more russet at the ends
    cum = np.cumsum(PWEIGHT)
    base = np.clip(rng.random(len(C)) * 0.55 + hue * 0.45, 0, 0.999)
    pal = PALETTE[np.searchsorted(cum, base)]
    pal = pal * (0.8 + 0.4 * rng.random(len(C)))[:, None]
    sx = -1.0 if mirror else 1.0

    def leaves(idx, scale, quads):
        V, N, UV, T, COL, n = [], [], [], [], [], 0
        for i in idx:
            c = cards[i]
            if quads:
                u0, v0 = c["UV"].min(0)
                u1, v1 = c["UV"].max(0)
                uv = np.array([(u0, v0), (u1, v0), (u1, v1), (u0, v1)])
                v = np.column_stack([uv, np.ones(4)]) @ c["map"]
                t = np.array([(0, 1, 2), (0, 2, 3)])
                nn = np.cross(v[1] - v[0], v[3] - v[0])
                nn = np.repeat((nn / max(np.linalg.norm(nn), 1e-9))[None], 4, 0)
            else:
                v, uv, t, nn = c["V"], c["UV"], c["T"], c["N"]
            m = v.mean(0)
            v = m + (v - m) * scale
            radial = (m - cen) / (np.ptp(C, axis=0) / 2)
            radial = radial / max(np.linalg.norm(radial), 1e-6)
            nn = nn * np.sign((nn @ radial) + 1e-9)[:, None]
            nn = nn * 0.5 + radial * 0.5 + np.array([0, 0.12, 0])
            nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
            V.append(v)
            N.append(nn)
            UV.append(uv)
            T.append(t + n)
            COL.append(np.repeat(np.array([[*pal[i], light[i]]]), len(v), 0))
            n += len(v)
        V, N = np.vstack(V), np.vstack(N)
        V[:, 0] *= sx
        N[:, 0] *= sx
        return dict(V=V, N=N, UV=np.vstack(UV), T=np.vstack(T), COL=np.vstack(COL))

    def puffs(want, over=1.0):
        """The same crown in about `want` clump cards, bigger as they are fewer, with the same spread and the same amount of leaf."""
        P, A, L, hues = C[sel], np.array([cards[i]["area"] for i in sel]), light[sel], pal[sel]
        lo, hi = 0.25, 3.0
        for _ in range(18):
            h = (lo + hi) / 2
            key = np.floor(P / h + 0.37).astype(int)
            m = len(np.unique(key, axis=0))
            lo, hi = (h, hi) if m > want else (lo, h)
        key = np.floor(P / hi + 0.37).astype(int)
        u, inv = np.unique(key, axis=0, return_inverse=True)
        inv = inv.reshape(-1)
        w = np.bincount(inv, A)
        cen_ = np.column_stack([np.bincount(inv, A * P[:, j]) / w for j in range(3)])
        li = np.bincount(inv, A * L) / w
        first = np.full(len(u), -1)
        first[inv[::-1]] = np.arange(len(inv))[::-1]
        base = hues[first]
        mean = np.column_stack([np.bincount(inv, A * hues[:, j]) / w for j in range(3)])
        hue_ = base * 0.25 + mean * 0.75
        V, N, UV, T, COL, n = [], [], [], [], [], 0
        ext = np.ptp(C, axis=0) / 2
        for g in range(len(u)):
            cell = int(rng.integers(16))
            # area of leaf in the voxel -> size of the card that shows as much
            side = np.sqrt(np.clip(w[g] * 0.30 * over, 0.05, 3.5) / fill[cell])
            side = np.clip(side, hi * 0.75, hi * 1.75) * rng.uniform(0.92, 1.1)
            rad = (cen_[g] - cen) / ext
            rad /= max(np.linalg.norm(rad), 1e-6)
            q = rng.normal(size=3)
            q /= np.linalg.norm(q)
            nn = rad * 0.55 + q * 0.75
            nn[1] *= 0.6
            nn /= np.linalg.norm(nn)
            up = np.array([0, 1.0, 0]) + rng.normal(0, 0.30, 3)
            right = np.cross(up, nn)
            right /= np.linalg.norm(right)
            up = np.cross(nn, right)
            x0, y0 = (cell % 4) / 4, (cell // 4) / 4
            flip = rng.random() < 0.5
            e = 0.004
            for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                pt = cen_[g] + (right * a + up * b) * side * 0.5
                V.append(pt)
                r2 = (pt - cen) / ext
                r2 /= max(np.linalg.norm(r2), 1e-6)
                m_ = nn * np.sign(nn @ rad + 1e-9) * 0.12 + r2 * 0.85 + np.array([0, 0.12, 0]) + (right * a + up * b) * 0.18
                N.append(m_ / np.linalg.norm(m_))
                uu = (a * (-1 if flip else 1) + 1) / 2
                vv = (1 - b) / 2
                UV.append((x0 + (e + (1 - 2 * e) * uu) / 4, y0 + (e + (1 - 2 * e) * vv) / 4))
                COL.append([*hue_[g], li[g]])
            T += [(n, n + 1, n + 2), (n, n + 2, n + 3)]
            n += 4
        V, N = np.array(V), np.array(N)
        V[:, 0] *= sx
        N[:, 0] *= sx
        return dict(V=V, N=N, UV=np.array(UV), T=np.array(T), COL=np.array(COL))

    def wood(keepw):
        w = trunk_lod(trunk, keepw)
        V, N, T = w["V"].copy(), w["N"].copy(), w["T"]
        V[:, 0] *= sx
        N[:, 0] *= sx
        if mirror:
            T = T[:, [0, 2, 1]]
        r = np.hypot(V[:, 0], V[:, 2])
        col = np.column_stack([np.ones((len(V), 3)), np.clip(1.15 - 0.55 * np.clip(V[:, 1] / top, 0, 1) * (r > 0.5), 0.3, 1)])
        return dict(V=V, N=N, UV=w["UV"], T=T, COL=col)
    n = len(sel)
    lods = [
        dict(bark=wood(0.995), leaf=leaves(sel, 1.0, False)),
        dict(bark=wood(0.95), leaf=puffs(2300)),
        dict(bark=wood(0.80), leaf=puffs(1700, 1.05)),            # leaves keep their size as cards get fewer, or a wood looks like a model of one
        dict(bark=wood(0.60), leaf=puffs(900, 1.12)),
        dict(bark=wood(0.60), leaf=puffs(360, 1.15)),             # for shadows and the bake
    ]
    return lods


def textures():
    g = Glb(SRC)
    im = {}
    for m in g.js["materials"]:
        pb = m["pbrMetallicRoughness"]
        k = "bark" if "Trunk" in m["name"] else ("green" if "Green" in m["name"] else "orange")
        im[k] = cv2.imdecode(np.frombuffer(g.texture(pb["baseColorTexture"]), np.uint8), cv2.IMREAD_UNCHANGED)
        if "normalTexture" in m:
            im[k + "_n"] = cv2.imdecode(np.frombuffer(g.texture(m["normalTexture"]), np.uint8), cv2.IMREAD_UNCHANGED)
    # leaf: light and dark of the photograph kept, colour left to the vertices; browned rims and spots
    a = im["orange"].astype(np.float32) / 255
    a = cv2.resize(a, (1024, 1024), interpolation=cv2.INTER_AREA)
    al = a[..., 3]
    rgb = np.where(a[..., :3] <= 0.04045, a[..., :3] / 12.92, ((a[..., :3] + 0.055) / 1.055) ** 2.4)
    inside = al > 0.5
    lum = rgb @ np.array([0.2, 0.5, 0.3])
    mean = lum[inside].mean()
    d = ndi.distance_transform_edt(inside)
    rng = np.random.default_rng(3)
    nz = ndi.gaussian_filter(rng.random(al.shape), 18)
    nz = (nz - nz.mean()) / nz.std()
    nf = ndi.gaussian_filter(rng.random(al.shape), 3)
    nf = (nf - nf.mean()) / nf.std()
    tone = (lum / mean) ** 1.15
    chroma = rgb[..., ::-1] / np.maximum(lum[..., None], 1e-3)
    chroma = chroma / chroma[inside].mean(0)
    red = chroma[..., 0] / np.maximum(chroma[..., 1], 1e-3)                # twigs are redder than leaves
    twig = np.clip((red - 1.25) * 3, 0, 1) * inside
    out = tone[..., None] * (0.35 + 0.65 * np.clip(chroma, 0.5, 1.6))
    rim = np.exp(-d / 9.0) * np.clip(0.5 + 0.6 * nz, 0, 1.2)
    spot = np.clip((nf - 1.9) * 1.5, 0, 1)
    brown = np.array([0.46, 0.30, 0.30])
    k = np.clip(rim + spot, 0, 1)[..., None] * 0.75
    out = out * (1 - k) + out * brown * k
    out = out * (1 - twig[..., None]) + np.array([0.35, 0.25, 0.4]) * twig[..., None]
    # bleed colour past the edges so mips stay clean
    out = np.where(inside[..., None], out, 0)
    idx = ndi.distance_transform_edt(~inside, return_distances=False, return_indices=True)
    out = out[idx[0], idx[1]]
    out = np.clip(out * 0.5, 0, 1)                                          # 0.5 = the vertex colour unchanged
    s = np.where(out <= 0.0031308, 12.92 * out, 1.055 * np.maximum(out, 0) ** (1 / 2.4) - 0.055)
    rgba = np.dstack([s[..., ::-1], al])
    cv2.imwrite(os.path.join(TEX, "leaf_lime.png"), (np.clip(rgba, 0, 1) * 255 + 0.5).astype(np.uint8))
    # bark in the world's packing
    b = cv2.resize(im["bark"][..., :3], (1024, 1024), interpolation=cv2.INTER_AREA).astype(np.float32) / 255
    n = cv2.resize(im["bark_n"][..., :3], (1024, 1024), interpolation=cv2.INTER_AREA).astype(np.float32) / 255
    g1 = b @ np.array([0.114, 0.587, 0.299], np.float32)
    grey = np.dstack([g1 * 0.96, g1 * 1.0, g1 * 1.04])
    b = b * 0.45 + grey * 0.55
    h = np.clip((g1 - g1.min()) / np.ptp(g1), 0, 1)
    cv2.imwrite(os.path.join(TEX, "bark_a.png"), (np.clip(np.dstack([b, h]), 0, 1) * 255).astype(np.uint8))
    nx, ny = n[..., 2], n[..., 1]
    ao = np.clip(0.45 + h, 0, 1)
    cv2.imwrite(os.path.join(TEX, "bark_n.png"), (np.clip(np.dstack([np.full_like(nx, 0.82), ny, nx, ao]), 0, 1) * 255).astype(np.uint8))
    p = os.path.join(TEX, "tex.json")
    meta = json.load(open(p))
    lin = np.where(b <= 0.04045, b / 12.92, ((b + 0.055) / 1.055) ** 2.4)
    man = json.load(open(os.path.join(os.path.dirname(SRC), "manifest.json")))
    src = [dict(id=man["id"], page=man["page"], author=man["author"], licence=man["licence"])]
    meta["bark"] = dict(tile=1.0, mean=lin.reshape(-1, 3).mean(0)[::-1].tolist(), **{"from": src})
    meta["leaf_lime"] = dict(tile=1.0, mean=[0.4, 0.25, 0.04], cutout=True, cut=0.42, **{"from": src})
    json.dump(meta, open(p, "w"), indent=1)


def yaw(a):
    c, s = np.cos(a), np.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def build():
    textures()
    trunk, cards = shape(*load())
    light = crown_light(cards)
    print(len(cards), "cards, light", light.min().round(2), light.mean().round(2), light.max().round(2))
    H = max(c["V"][:, 1].max() for c in cards)
    print("height", H.round(2))
    fill = clusters(cards, light)
    var = [variant(trunk, cards, light, 11, False, 0.60, fill), variant(trunk, cards, light, 23, True, 0.50, fill), variant(trunk, cards, light, 37, False, 0.42, fill)]
    for v, lods in enumerate(var):
        for l, d in enumerate(lods):
            q = d["leaf"]
            e1, e2 = q["V"][q["T"][:, 1]] - q["V"][q["T"][:, 0]], q["V"][q["T"][:, 2]] - q["V"][q["T"][:, 0]]
            print("  leaf area", v, l, (np.linalg.norm(np.cross(e1, e2), axis=1).sum() / 2).round(1))
    info = json.load(open(os.path.join(WORK, "geo", "world.json")))["info"]
    place = [dict(v=t["v"], p=t["pos"], s=t["s"], a=t["a"], near=True) for t in info["trees"]]           # the level says: their trunks are solid (tools/level/trunk.py)
    wp = os.path.join(WORK, "geo", "woods.json")
    zs = np.load(os.path.join(WORK, "geo", "spruce.npz"))
    woods = json.load(open(wp)) if os.path.exists(wp) else []
    for q in woods:
        tall = H if q["kind"] == "lime" else float(zs["%d_0_bark_V" % q["v"]][:, 1].max())
        place.append(dict(kind=q["kind"], v=q["v"], p=q["p"], s=float(q["h"] / tall), a=q["a"], near=False))
    out = {}
    for v, lods in enumerate(var):
        for l, d in enumerate(lods):
            for part in ("bark", "leaf"):
                for k, a in d[part].items():
                    out["%d_%d_%s_%s" % (v, l, part, k)] = a
            print("variant", v, "lod", l, "bark", len(d["bark"]["T"]), "leaf", len(d["leaf"]["T"]))
    np.savez(os.path.join(WORK, "geo", "trees.npz"), **out)
    json.dump(place, open(os.path.join(WORK, "geo", "trees.json"), "w"))
    # occluders for the bake: plain quads
    V, N, T, S, n = [], [], [], [], 0
    for q in place:
        if q.get("kind") == "spruce":
            d = {part: {k: zs["%d_2_%s_%s" % (q["v"], part, k)] for k in ("V", "N", "T")} for part in ("bark", "leaf")}
        else:
            d = var[q["v"]][2 if q["near"] else 4]
        R = yaw(q["a"])
        for part, sl in (("bark", 0), ("leaf", 2 if q.get("kind") == "spruce" else 1)):
            V.append((d[part]["V"] * q["s"]) @ R.T + np.array(q["p"]))
            N.append(d[part]["N"] @ R.T)
            T.append(d[part]["T"] + n)
            S.append(np.full(len(d[part]["T"]), sl))
            n += len(d[part]["V"])
    V = np.vstack(V)
    np.savez(os.path.join(WORK, "geo", "extra_trees.npz"), V=V, N=np.vstack(N), UV=np.zeros((len(V), 2)), T=np.vstack(T), slot=np.concatenate(S), COL=np.zeros((len(V), 4)),
             slots=np.array(["bark", "foliage", "needles"]), game=False)
    print("bake occluders", sum(len(t) for t in T), "triangles;", len(place), "trees")


if __name__ == "__main__":
    build()
