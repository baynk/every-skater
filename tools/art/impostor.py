"""Trees far off as single cards: the models are drawn flat-on (colour, cover, normal, openness) into one sheet of sixteen.

Run isolated (it opens downloaded models): .venv/bin/python -I tools/art/iso.py impostor.py
Writes work/art/tex/trees_far_a.png, trees_far_n.png and work/art/geo/trees_far.json (cell, height and width in metres, kind)."""
import json
import os
import sys

import cv2
import numpy as np
from numba import njit
from scipy import ndimage as ndi

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from glbread import Glb
from world import ROOT, WORK

TEX = os.path.join(WORK, "tex")
MOD = os.path.join(ROOT, "assets_src", "models")
CELL, SS = 512, 3


@njit(cache=True)
def draw(tri, z, uv, col, nrm, tex, cut, out, zb):
    H, W = zb.shape
    th, tw = tex.shape[0], tex.shape[1]
    for k in range(tri.shape[0]):
        x0, y0, x1, y1, x2, y2 = tri[k, 0, 0], tri[k, 0, 1], tri[k, 1, 0], tri[k, 1, 1], tri[k, 2, 0], tri[k, 2, 1]
        d = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
        if abs(d) < 1e-9:
            continue
        xa, xb = int(max(0, np.floor(min(x0, x1, x2)))), int(min(W - 1, np.ceil(max(x0, x1, x2))))
        ya, yb = int(max(0, np.floor(min(y0, y1, y2)))), int(min(H - 1, np.ceil(max(y0, y1, y2))))
        for y in range(ya, yb + 1):
            for x in range(xa, xb + 1):
                a = ((y1 - y2) * (x - x2) + (x2 - x1) * (y - y2)) / d
                b = ((y2 - y0) * (x - x2) + (x0 - x2) * (y - y2)) / d
                c = 1 - a - b
                if a < 0 or b < 0 or c < 0:
                    continue
                q = a * z[k, 0] + b * z[k, 1] + c * z[k, 2]
                if q <= zb[y, x]:
                    continue
                u = a * uv[k, 0, 0] + b * uv[k, 1, 0] + c * uv[k, 2, 0]
                v = a * uv[k, 0, 1] + b * uv[k, 1, 1] + c * uv[k, 2, 1]
                tx = int((u - np.floor(u)) * tw) % tw
                ty = int((v - np.floor(v)) * th) % th
                if cut and tex[ty, tx, 3] < 0.40:
                    continue
                zb[y, x] = q
                for j in range(3):
                    out[y, x, j] = tex[ty, tx, j] * (a * col[k, 0, j] + b * col[k, 1, j] + c * col[k, 2, j])
                    out[y, x, 4 + j] = a * nrm[k, 0, j] + b * nrm[k, 1, j] + c * nrm[k, 2, j]
                out[y, x, 3] = 1.0
                out[y, x, 7] = a * col[k, 0, 3] + b * col[k, 1, 3] + c * col[k, 2, 3]


def lin(a):
    return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


def picture(b):
    im = cv2.imdecode(np.frombuffer(b, np.uint8), cv2.IMREAD_UNCHANGED)
    if im.ndim == 2:
        im = cv2.cvtColor(im, cv2.COLOR_GRAY2BGR)
    if im.shape[2] == 3:
        im = np.dstack([im, np.full(im.shape[:2], 255, np.uint8)])
    f = im.astype(np.float32) / 255
    return np.dstack([lin(f[..., 2::-1]), f[..., 3]]).astype(np.float32)


def view(parts, az):
    """parts: dicts V N UV T COL(rgb, openness) tex cut. Returns the cell and its size in metres."""
    allv = np.vstack([p["V"] for p in parts])
    c, s = np.cos(az), np.sin(az)
    R = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    q = allv @ R.T
    y1 = q[:, 1].max()
    half = max(np.abs(q[:, 0]).max(), 1e-3)
    size = max(y1, 2 * half) * 1.02
    M = CELL * SS
    k = M / size
    out = np.zeros((M, M, 8), np.float32)
    zb = np.full((M, M), -1e9, np.float32)
    cen = np.array([0, y1 * 0.6, 0])
    for p in parts:
        v = p["V"] @ R.T
        n = p["N"] @ R.T
        x = np.stack([M / 2 + v[:, 0] * k, M - 2 - v[:, 1] * k], 1)
        col = p["COL"].astype(np.float32).copy()
        draw(x[p["T"]].astype(np.float32), v[:, 2][p["T"]].astype(np.float32), p["UV"][p["T"]].astype(np.float32), col[p["T"]], n[p["T"]].astype(np.float32), p["tex"], p["cut"], out, zb)
    cov = out[..., 3]
    # depth: what stands at the back of the crown is darker
    z = np.where(cov > 0, zb, 0)
    front = ndi.gaussian_filter(np.where(cov > 0, z, 0), 12 * SS) / np.maximum(ndi.gaussian_filter(cov, 12 * SS), 1e-3)
    deep = np.clip(1.0 + (z - front) / (half * 0.9), 0.25, 1.15)
    open_ = out[..., 7] * (0.45 + 0.55 * deep)
    down = lambda a: cv2.resize(a, (CELL, CELL), interpolation=cv2.INTER_AREA)
    A = down(cov)
    rgb = down(out[..., :3] * cov[..., None]) / np.maximum(A, 1e-3)[..., None]
    nn = down(out[..., 4:7])
    nn /= np.maximum(np.linalg.norm(nn, axis=2, keepdims=True), 1e-5)
    op = down(open_ * cov) / np.maximum(A, 1e-3)
    ok = A > 0.25
    idx = ndi.distance_transform_edt(~ok, return_distances=False, return_indices=True)
    rgb, nn, op = rgb[idx[0], idx[1]], nn[idx[0], idx[1]], op[idx[0], idx[1]]
    return rgb, A, nn, op, size


def lime(z, v, lod, bark, leaf, only_bark=False, few=1.0):
    g = lambda p: {k: z["%d_%d_%s_%s" % (v, lod, p, k)] for k in ("V", "N", "UV", "T", "COL")}
    b, l = g("bark"), g("leaf")
    b["COL"] = np.column_stack([np.ones((len(b["V"]), 3)) * np.array([0.50, 0.48, 0.46]), b["COL"][:, 3] * 0.7])
    b.update(tex=bark, cut=False)
    out = [b]
    if not only_bark:
        l = dict(l)
        if few < 1:
            n = len(l["T"])
            l["T"] = l["T"][: int(n * few)]
        l["COL"] = l["COL"] * np.array([2, 2, 2, 1.0])
        l.update(tex=leaf, cut=True)
        out.append(l)
    return out


def from_glb(name, tint_leaf, sat=1.0, height=None):
    """Leaves recoloured: their own light and dark, our hue."""
    g = Glb(os.path.join(MOD, name, name + ".glb"))
    out = []
    parts = list(g.parts())
    allv = np.vstack([p[2] for p in parts])
    y0 = allv[:, 1].min()
    cx = (allv[:, 0].min() + allv[:, 0].max()) / 2
    cz = (allv[:, 2].min() + allv[:, 2].max()) / 2
    H = np.ptp(allv[:, 1])
    f = (height or H) / H
    cen = np.array([0, H * f * 0.62, 0])
    half = np.abs((allv - [cx, 0, cz])[:, [0, 2]]).max() * f
    cache = {}
    for _, mat, V, N, UV, T in parts:
        pb = mat.get("pbrMetallicRoughness", {})
        if "baseColorTexture" not in pb:
            continue
        ti = pb["baseColorTexture"]["index"]
        if ti not in cache:
            cache[ti] = picture(g.texture(pb["baseColorTexture"]))
        tex = cache[ti]
        leafy = mat.get("alphaMode", "OPAQUE") != "OPAQUE" or (tex[..., 3] < 0.5).mean() > 0.1
        V = (V - [cx, y0, cz]) * f
        if leafy:
            if (ti, "l") not in cache:
                l = tex[..., :3] @ np.array([0.25, 0.6, 0.15], np.float32)
                m = l[tex[..., 3] > 0.5].mean()
                t = np.dstack([(l / m)[..., None] * np.ones(3, np.float32), tex[..., 3]])
                cache[(ti, "l")] = t.astype(np.float32)
            tex2 = cache[(ti, "l")]
            rng = np.random.default_rng(len(V))
            rad = (V - cen) / np.array([half, H * f * 0.45, half])
            rn = np.linalg.norm(rad, axis=1)
            op = np.clip(0.25 + 0.75 * rn ** 1.5, 0.2, 1.0) * np.clip(0.7 + 0.3 * rad[:, 1], 0.5, 1)
            nn = N * np.sign((N * rad).sum(1) + 1e-9)[:, None] * 0.45 + rad / np.maximum(rn, 1e-6)[:, None] * 0.6 + [0, 0.12, 0]
            nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
            # hue drifts through the crown
            h = 0.5 + 0.5 * np.sin(V[:, 0] * 0.9 + 1.7 * V[:, 1] + 2.3 * V[:, 2])
            a, b = np.array(tint_leaf[0]), np.array(tint_leaf[1])
            col = a + (b - a) * h[:, None]
            out.append(dict(V=V, N=nn, UV=UV, T=T, COL=np.column_stack([col, op]), tex=tex2, cut=True))
        else:
            out.append(dict(V=V, N=N, UV=UV, T=T, COL=np.column_stack([np.ones((len(V), 3)) * 0.6, np.full(len(V), 0.5)]), tex=tex, cut=False))
    return out


def spruces(z, v, bark, leaf):
    g = lambda p: {k: z["%d_0_%s_%s" % (v, p, k)] for k in ("V", "N", "UV", "T", "COL")}
    b, l = g("bark"), g("leaf")
    b["COL"] = np.column_stack([np.ones((len(b["V"]), 3)) * np.array([0.5, 0.45, 0.42]), np.full(len(b["V"]), 0.4)])
    b.update(tex=bark, cut=False)
    l["COL"] = np.column_stack([np.ones((len(l["V"]), 3)) * 0.25 * np.array([1.1, 1.0, 0.85]), l["COL"][:, 3]])
    l.update(tex=leaf, cut=True)
    return [b, l]


def shrub(i):
    z = np.load(os.path.join(WORK, "geo", "lod", "shrub_02.npz"))
    out = []
    for k in z.files:
        q = k.split("|")
        if len(q) == 4 and q[0] == "shrub_02_%d" % i and q[1] == "0" and q[3] == "V":
            b = "|".join(q[:3])
            im = picture(open(os.path.join(TEX, q[2] + "_a.png"), "rb").read())
            V = z[b + "|V"]
            out.append(dict(V=V, N=z[b + "|N"], UV=z[b + "|UV"], T=z[b + "|T"], COL=np.column_stack([np.ones((len(V), 3)) * np.array([1.0, 0.85, 0.55]), np.full(len(V), 0.8)]), tex=im, cut=True))
    return out


def main():
    rd = lambda n: picture(open(os.path.join(TEX, n), "rb").read())
    bark, leaf, sp = rd("bark_a.png"), rd("leaf_lime.png"), rd("spruce.png")
    z = np.load(os.path.join(WORK, "geo", "trees.npz"))
    zs = np.load(os.path.join(WORK, "geo", "spruce.npz"))
    ochre, russet, gold, olive = (0.34, 0.19, 0.035), (0.24, 0.085, 0.025), (0.44, 0.29, 0.045), (0.13, 0.135, 0.035)
    cells = [
        ("lime", lime(z, 0, 0, bark, leaf), 0.3), ("lime", lime(z, 1, 0, bark, leaf), 1.4), ("lime", lime(z, 2, 0, bark, leaf), 2.5), ("lime", lime(z, 0, 0, bark, leaf), 3.6),
        ("oak", from_glb("oak_tree_full", (ochre, russet), height=14), 0.0), ("oak", from_glb("oak_tree_full", (gold, ochre), height=12), 1.9), ("oak", from_glb("oak_tree_full", (olive, ochre), height=15), 4.0),
        ("grove", from_glb("oak_trees", (gold, olive), height=10), 0.4), ("grove", from_glb("oak_trees", (ochre, gold), height=11), 2.6),
        ("poplar", from_glb("poplar_tree", (gold, olive), height=19), 0.0),
        ("spruce", spruces(zs, 0, bark, sp), 0.2), ("spruce", spruces(zs, 1, bark, sp), 1.1), ("spruce", spruces(zs, 2, bark, sp), 2.2),
        ("bare", lime(z, 1, 0, bark, leaf, few=0.10), 0.8),
        ("shrub", shrub(0), 0.0), ("shrub", shrub(2), 1.0)]
    S = CELL * 4
    A4, N4 = np.zeros((S, S, 4), np.float32), np.zeros((S, S, 4), np.float32)
    info = []
    for i, (kind, parts, az) in enumerate(cells):
        rgb, a, nn, op, size = view(parts, az)
        y, x = i // 4 * CELL, i % 4 * CELL
        s = np.clip(rgb * 1.0, 0, 1)
        s = np.where(s <= 0.0031308, 12.92 * s, 1.055 * np.maximum(s, 0) ** (1 / 2.4) - 0.055)
        A4[y:y + CELL, x:x + CELL] = np.dstack([s, a])
        N4[y:y + CELL, x:x + CELL] = np.dstack([nn * 0.5 + 0.5, np.clip(op, 0, 1)])
        info.append(dict(kind=kind, cell=i, size=float(size)))
        print(i, kind, "size %.1f" % size, "cover %.2f" % a.mean(), "mean", rgb[a > 0.5].mean(0).round(3), "open %.2f" % op[a > 0.5].mean(), flush=True)
    to8 = lambda q: (np.clip(q, 0, 1) * 255 + 0.5).astype(np.uint8)
    cv2.imwrite(os.path.join(TEX, "trees_far_a.png"), to8(A4[..., [2, 1, 0, 3]]))
    cv2.imwrite(os.path.join(TEX, "trees_far_n.png"), to8(N4[..., [2, 1, 0, 3]]))
    p = os.path.join(TEX, "tex.json")
    m = json.load(open(p))
    src = []
    for n in ("bistro_linde_tree", "oak_tree_full", "oak_trees", "poplar_tree"):
        q = json.load(open(os.path.join(MOD, n, "manifest.json")))
        src.append(dict(id=q["id"], page=q["page"], author=q["author"], licence=q["licence"]))
    m["trees_far"] = dict(tile=1.0, mean=[0.2, 0.13, 0.04], cutout=True, cut=0.40, file="trees_far_a", **{"from": src})
    json.dump(m, open(p, "w"), indent=1)
    json.dump(info, open(os.path.join(WORK, "geo", "trees_far.json"), "w"))
    bg = np.full(A4.shape[:2] + (3,), 0.75)
    cv2.imwrite(os.path.join(WORK, "look", "trees_far.jpg"), to8((A4[..., :3] * A4[..., 3:] + bg * (1 - A4[..., 3:]))[..., ::-1]))


if __name__ == "__main__":
    main()
