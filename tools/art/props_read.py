"""Downloaded models -> plain arrays and packed textures. Run isolated: python -I tools/art/iso.py props_read.py [names]
Writes work/art/geo/raw/<name>.npz and work/art/tex/p_<name>[k]_a.png / _n.png (colour + AO; normal xy, rough, metal)."""
import io
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cv2
import numpy as np
from PIL import Image

from glbread import Glb
from world import ROOT, WORK

SRC = os.path.join(ROOT, "assets_src", "models")
RAW = os.path.join(WORK, "geo", "raw")
TEX = os.path.join(WORK, "tex")

# name -> options. size: texture side. drop: materials left out. tint: colour factor. cut: leaf or blade cards. tris: triangles of the first level.
MODELS = {
    "street_lamp_iron": dict(size=1024, drop=["light"], tint=(0.55, 0.55, 0.55)),
    "hanging_industrial_lamp": dict(size=1024, tint=(0.8, 0.8, 0.78)),
    "crane_hook_scan": dict(size=1024, tris=4000, tint=(0.72, 0.66, 0.55)),
    "grass_tufts_dry": dict(size=1024, cut=True),
    "grass_dry_patches": dict(size=1024, cut=True),
    "weed_plant_02": dict(size=1024, cut=True, tris=4000),
    "dandelion_01": dict(size=1024, cut=True, tris=6000),
    "nettle_plant": dict(size=1024, cut=True, tris=6000),
    "fern_02": dict(size=1024, cut=True),
    "shrub_02": dict(size=1024, cut=True, tris=12000),
    "grass_medium_02": dict(size=1024, cut=True),
}


def im(g, tex, size, gray=False):
    a = Image.open(io.BytesIO(g.texture(tex)))
    a = a.convert("RGBA")
    a = np.asarray(a, np.float32) / 255
    if max(a.shape[:2]) != size:
        a = cv2.resize(a, (size, size), interpolation=cv2.INTER_AREA if a.shape[0] > size else cv2.INTER_CUBIC)
    return np.clip(a, 0, 1)


def lin(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def srgb(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


def read(name, o, info):
    d = os.path.join(SRC, name)
    man = json.load(open(os.path.join(d, "manifest.json")))
    g = Glb(os.path.join(d, man["file"]))
    by = {}
    for node, mat, V, N, UV, T in g.parts():
        if any(x in mat.get("name", "") for x in o.get("drop", [])):
            continue
        by.setdefault(mat.get("name", "") + "|" + json.dumps(mat.get("pbrMetallicRoughness", {}), sort_keys=True), []).append((mat, V, N, UV, T, node))
    os.makedirs(RAW, exist_ok=True)
    out, slots = {}, []
    for k, (key, parts) in enumerate(by.items()):
        mat = parts[0][0]
        slot = "p_" + name + ("" if k == 0 else str(k))
        V = np.vstack([p[1] for p in parts]); N = np.vstack([p[2] for p in parts]); UV = np.vstack([p[3] for p in parts])
        off = np.cumsum([0] + [len(p[1]) for p in parts])
        T = np.vstack([p[4] + o_ for p, o_ in zip(parts, off)])
        B = np.concatenate([np.full(len(p[1]), i) for i, p in enumerate(parts)])
        e = T.astype(int)
        bad = np.linalg.norm(N, axis=1) < 0.5
        if bad.any():
            fn = np.cross(V[e[:, 1]] - V[e[:, 0]], V[e[:, 2]] - V[e[:, 0]])
            acc = np.zeros_like(V)
            for j in range(3):
                np.add.at(acc, e[:, j], fn)
            acc /= np.maximum(np.linalg.norm(acc, axis=1, keepdims=True), 1e-9)
            N[bad] = acc[bad]
        for n_, a in (("V", V), ("N", N), ("UV", UV), ("T", e), ("B", B)):
            out["%d_%s" % (k, n_)] = a
        out["%d_nodes" % k] = np.array([p[5] for p in parts])
        slots.append(slot)
        size = o.get("size", 1024)
        p = mat.get("pbrMetallicRoughness", {})
        f = np.array(p.get("baseColorFactor", [1, 1, 1, 1]), np.float32)
        if "baseColorTexture" in p:
            c = im(g, p["baseColorTexture"], size)
            rgb, al = lin(c[..., :3]) * f[:3], c[..., 3] * f[3]
        else:
            rgb, al = np.ones((size, size, 3), np.float32) * f[:3], np.full((size, size), f[3], np.float32)
        rgb = rgb * np.array(o.get("tint", (1, 1, 1)), np.float32)
        ao = im(g, mat["occlusionTexture"], size)[..., 0] if "occlusionTexture" in mat else np.ones((size, size), np.float32)
        mr = im(g, p["metallicRoughnessTexture"], size) if "metallicRoughnessTexture" in p else np.ones((size, size, 4), np.float32)
        rough = mr[..., 1] * p.get("roughnessFactor", 1.0)
        metal = mr[..., 2] * p.get("metallicFactor", 1.0)
        nr = im(g, mat["normalTexture"], size)[..., :2] if "normalTexture" in mat else np.full((size, size, 2), 0.5, np.float32)
        cut = o.get("cut") and mat.get("alphaMode") in ("MASK", "BLEND")
        u8 = lambda x: (np.clip(x, 0, 1) * 255 + 0.5).astype(np.uint8)
        if cut or o.get("cut"):
            from scipy import ndimage as ndi
            solid = al > 0.35                                                 # colour carried past the outline
            if 0 < solid.mean() < 1:
                ix = ndi.distance_transform_edt(~solid, return_distances=False, return_indices=True)
                rgb = np.where(solid[..., None], rgb, rgb[ix[0], ix[1]])
            a4 = np.dstack([u8(srgb(rgb)), u8(al)])
        else:
            a4 = np.dstack([u8(srgb(rgb)), u8(ao)])
        cv2.imwrite(os.path.join(TEX, slot + "_a.png"), a4[..., [2, 1, 0, 3]])
        n4 = np.dstack([u8(nr[..., 0]), u8(nr[..., 1]), u8(rough), u8(metal)])
        cv2.imwrite(os.path.join(TEX, slot + "_n.png"), n4[..., [2, 1, 0, 3]])
        w = al > 0.35 if o.get("cut") else np.ones_like(al, bool)
        mean = rgb[w].mean(0)
        info[slot] = dict(tile=1.0, mean=[round(float(x), 4) for x in mean], prop=True, **({"cutout": True, "cut": 0.40, "file": slot + "_a"} if o.get("cut") else {}),
                          **{"from": [dict(id=name, page=man.get("page"), author=man.get("author"), licence=man.get("licence"), name=man.get("name"))]})
    np.savez(os.path.join(RAW, name + ".npz"), slots=np.array(slots), tris=o.get("tris", 0), cut=bool(o.get("cut")), **out)
    print(name, slots, sum(len(out[k]) for k in out if k.endswith("_T")), "triangles")


if __name__ == "__main__":
    p = os.path.join(TEX, "tex.json")
    info = json.load(open(p))
    for n in sys.argv[1:] or MODELS:
        read(n, MODELS[n], info)
    json.dump(info, open(p, "w"), indent=1)
