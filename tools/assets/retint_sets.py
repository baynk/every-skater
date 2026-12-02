#!/usr/bin/env python3
"""Colour-corrected copies of CC0 sets whose structure is right but colour is not.  usage: retint_sets.py
Only the albedo changes; other maps are copied.  New folder keeps the source id plus a suffix; manifest says what was done."""
import json, os, shutil, time
import numpy as np, cv2
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); T = ROOT + "/assets_src/textures/"


def link(a, b):
    """Same file, no extra disk (hard link); falls back to a copy."""
    if os.path.exists(b): os.remove(b)
    try: os.link(a, b)
    except OSError: shutil.copy(a, b)


def lab(A): return cv2.cvtColor((A / 255).astype(np.float32), cv2.COLOR_BGR2LAB)
def bgr(L): return (cv2.cvtColor(L.astype(np.float32), cv2.COLOR_LAB2BGR).clip(0, 1) * 255).round().astype(np.uint8)


def yellow_to_red(A):
    """Buff/yellow bricks -> the red-brown of the others (keeps each brick's own light and dark)."""
    L = lab(A); a, b = L[..., 1], L[..., 2]
    hue = np.degrees(np.arctan2(b, a)); chroma = np.hypot(a, b)
    m = np.clip((hue - 58) / 14, 0, 1) * np.clip((chroma - 12) / 8, 0, 1)
    m = cv2.GaussianBlur(m, (0, 0), 2.0)
    red = (hue < 50) & (chroma > 10) & (L[..., 0] > 20)
    ta, tb, tl = np.median(a[red]), np.median(b[red]), np.median(L[..., 0][red])
    yl = np.median(L[..., 0][m > .6])
    L[..., 1] = a * (1 - m) + (ta * .95 + (a - np.median(a[m > .6])) * .5) * m
    L[..., 2] = b * (1 - m) + (tb * 1.05 + (b - np.median(b[m > .6])) * .5) * m
    L[..., 0] = L[..., 0] + m * (tl + 4 - yl)
    return bgr(L)


def level(A, meanL, con=1.0, ab=None, sat=1.0):
    L = lab(A); m = L[..., 0].mean()
    L[..., 0] = (L[..., 0] - m) * con + meanL
    for k in (1, 2):
        L[..., k] = (L[..., k] - L[..., k].mean()) * sat + (L[..., k].mean() * sat if ab is None else ab[k - 1])
    return bgr(L)


def paint_to_white(A, white=83, ab=(-.3, 3.5)):
    """Reddish lifting paint -> dirty white; the bare concrete in the chips is kept."""
    L = lab(A); a, b = L[..., 1], L[..., 2]; chroma = np.hypot(a, b); hue = np.degrees(np.arctan2(b, a))
    m = np.clip((chroma - 13) / 7, 0, 1) * (np.abs(hue - 35) < 32)
    m = cv2.GaussianBlur(m.astype(np.float32), (0, 0), 1.6)
    ml = np.median(L[..., 0][m > .6])
    L[..., 0] = L[..., 0] * (1 - m) + (white + (L[..., 0] - ml) * 1.05) * m
    L[..., 1] = a * (1 - m) * .7 + (ab[0] + (a - np.median(a[m > .6])) * .18) * m
    L[..., 2] = b * (1 - m) * .8 + (ab[1] + (b - np.median(b[m > .6])) * .25) * m
    return bgr(L)


J = [("brick_paving_running__PavingStones152", "brick_paving_running", "red", yellow_to_red, "A", "buff bricks turned red-brown; best match to refs 01/02/07"),
     ("brick_paving_running__PavingStones123", "brick_paving_running", "muted", lambda A: level(A, 46, 1.05, (9.5, 10.0), .75), "A", "orange taken down to the muted red-brown of the refs"),
     ("granite_slab_kerb__Granite002B", "granite_slab_kerb", "grey", lambda A: level(A, 47, .62, (0.3, 1.2), .5), "A", "darkened to mid-grey flamed granite (refs 02, 07)"),
     ("concrete_white_painted__peeling_painted_wall", "concrete_white_painted", "white", paint_to_white, "A", "lifting paint turned dirty white, chips show bare concrete (ref 02's plinths)"),
     ("brick_paving_herringbone__PavingStones114", "brick_paving_herringbone", "muted", lambda A: level(A, 45, 1.0, (10.0, 9.5), .75), "A", "orange taken down to the muted red-brown of the refs"),
     ("hex_pavers__PavingStones130", "hex_pavers", "grey", lambda A: level(A, 53, 1.0, (2.2, 5.5), .7), "A", "pink taken to the grey-buff of ref 01's hex path"),
     ("concrete_trowelled__concrete_floor_worn_001", "concrete_trowelled", "light", lambda A: level(A, 60, 1.25, (0.2, 2.0), .6), "A", "scuffed smooth floor lifted to skatepark grey (refs 04, 08)"),
     ("concrete_trowelled__brushed_concrete", "concrete_trowelled", "grey", lambda A: level(A, 57, 1.0, (0.3, 2.8), .5), "A", "trowel marks, lifted and neutralised; use normal strength about 0.5"),
     ("concrete_cracked_slab__cracked_concrete_02", "concrete_cracked_slab", "grey", lambda A: level(A, 54, 1.0, (.4, 4.0), .6), "A", "lifted and greyed old slab with hairline cracks"),
     ("stone_rusticated__large_sandstone_blocks_01", "stone_rusticated", "grey", lambda A: level(A, 50, 1.0, (1.2, 6.5), .55), "A", "orange sandstone taken to the grey-buff of ref 01's arches")]
for src, slot, tag, fn, role, note in J:
    d = T + src
    if not os.path.isdir(d): print("missing", src); continue
    if os.path.exists(f"{T}{slot}__{src.split('__')[1]}_{tag}/manifest.json"): print("have", src, tag); continue
    man = json.load(open(d + "/manifest.json")); nid = f"{man['id']}_{tag}"; nd = f"{T}{slot}__{nid}"; os.makedirs(nd, exist_ok=True)
    maps = {}
    for k, f in man["maps"].items():
        ext = os.path.splitext(f)[1]; nf = f.replace(man["id"], nid, 1); maps[k] = nf
        if k == "albedo":
            A = cv2.imread(d + "/" + f); cv2.imwrite(nd + "/" + nf, fn(A), [cv2.IMWRITE_JPEG_QUALITY, 93] if ext != ".png" else [])
        else: link(d + "/" + f, nd + "/" + nf)
    man.update(id=nid, slot=slot, role=role, note=note + " (tools/assets/retint_sets.py)", maps=maps, made_by="tools/assets/retint_sets.py", date=time.strftime("%Y-%m-%d"))
    json.dump(man, open(nd + "/manifest.json", "w"), indent=1); print("ok", nd.rsplit("/", 1)[1])
