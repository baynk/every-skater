#!/usr/bin/env python3
"""Recolour the paint (not the rust) of a CC0 PaintedMetal set.  usage: retint_paint.py  (writes the variants listed in V)
Mask: rust is rough and warm in these sets, paint is smooth, so paint = roughness below a threshold, softened by hue."""
import json, os, shutil, sys, time
import numpy as np, cv2
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); T = ROOT + "/assets_src/textures/"
V = [("metal_painted_donor__PaintedMetal010", "metal_painted_brown", "brown", (92, 68, 54), .80),
     ("metal_painted_donor__PaintedMetal010", "metal_painted_green", "green", (44, 66, 54), .80),
     ("metal_painted_donor__PaintedMetal010", "metal_painted_black", "black", (34, 34, 35), .80),
     ("metal_painted_donor__PaintedMetal014", "metal_painted_black", "black", (40, 40, 41), .90),
     ("metal_painted_donor__PaintedMetal014", "metal_painted_brown", "brown", (88, 66, 54), .90)]


def lin(x): x = x / 255.0; return np.where(x <= .04045, x / 12.92, ((x + .055) / 1.055) ** 2.4)
def srgb(x): x = np.clip(x, 0, 1); return np.where(x <= .0031308, x * 12.92, 1.055 * x ** (1 / 2.4) - .055) * 255


for src, slot, tag, col, keep in V:
    d = T + src; man = json.load(open(d + "/manifest.json")); fs = [f for f in os.listdir(d) if not f.endswith(".json")]
    f = lambda k: [x for x in fs if f"_{k}_" in x][0]
    A = cv2.imread(d + "/" + f("albedo"))[..., ::-1].astype(np.float32); R = cv2.imread(d + "/" + f("roughness"), 0).astype(np.float32) / 255
    if R.shape != A.shape[:2]: R = cv2.resize(R, (A.shape[1], A.shape[0]))
    warm = (A[..., 0] - A[..., 2]) / (A.max(2) + 1)
    rust = np.clip((R - .48) / .14, 0, 1) * np.clip((warm - .18) / .25, 0, 1)
    rust = np.maximum(rust, np.clip((warm - .45) / .2, 0, 1))
    rust = cv2.GaussianBlur(rust, (0, 0), .8)[..., None]
    L = lin(A) @ np.array([.2126, .7152, .0722]); pm = np.median(L[rust[..., 0] < .1])
    rel = np.clip(L / pm, .25, 1.6) ** keep                    # cracks, dirt and streaks stay
    tint = lin(A) / (L[..., None] + 1e-4); tint = 1 + (tint / tint[rust[..., 0] < .1].mean(0) - 1) * .5   # keep half of the dirt colour
    paint = lin(np.array(col, np.float32))[None, None] * rel[..., None] * np.clip(tint, .6, 1.6)
    rc = lin(A); g = rc @ np.array([.2126, .7152, .0722]); rc = (g[..., None] + (rc - g[..., None]) * .62) * .80   # rust less orange
    out = srgb(paint * (1 - rust) + rc * rust).round().clip(0, 255).astype(np.uint8)
    nid = man["id"] + "_" + tag; nd = f"{T}{slot}__{nid}"; os.makedirs(nd, exist_ok=True)
    cv2.imwrite(f"{nd}/{nid}_albedo_2k.jpg", out[..., ::-1], [cv2.IMWRITE_JPEG_QUALITY, 93])
    for k in ("normal", "roughness", "ao", "height", "metalness"):
        g = [x for x in fs if f"_{k}_" in x]
        if g:
            b = f"{nd}/{nid}_{k}_2k{os.path.splitext(g[0])[1]}"
            if os.path.exists(b): os.remove(b)
            try: os.link(d + "/" + g[0], b)          # same bytes, no extra disk
            except OSError: shutil.copy(d + "/" + g[0], b)
    man["maps"] = {k: f"{nid}_{k}_2k{os.path.splitext(v)[1]}" for k, v in man["maps"].items()}
    man.update(id=nid, slot=slot, role="A" if tag != "brown" or "014" not in nid else "B", note=f"paint of {man['id']} recoloured to {col} by tools/assets/retint_paint.py; rust desaturated", made_by="tools/assets/retint_paint.py", date=time.strftime("%Y-%m-%d"))
    json.dump(man, open(nd + "/manifest.json", "w"), indent=1)
    print("ok", nd.rsplit("/", 1)[1], "rust %.1f%%" % (100 * rust.mean()))
