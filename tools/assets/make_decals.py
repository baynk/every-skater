#!/usr/bin/env python3
"""Alpha decals that no CC0 library offers ready made, cut out of CC0 scans already in assets_src/textures.

usage: make_decals.py [name ...]
  cracks_a, cracks_b   crack network of asphalt_02 and cracked_concrete_02, dark, with the scan's own normals
  tar_lines            the same cracks widened into poured sealant, smooth and black
  paint_chips          holes and lifted edges of peeling_painted_wall (bare concrete shows)
  rust_streaks         Leaking003 and Leaking006 run-downs recoloured to iron stain
  scuffs               Scratches002 and Smear007 as dark rubber and wood-dust marks
Each folder gets albedo (RGBA), normal, roughness and a manifest naming the CC0 source.
"""
import glob, json, os, sys, time
import numpy as np, cv2
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); T = ROOT + "/assets_src/textures/"
RNG = np.random.default_rng(7)
PX = 2048


def load(setname, kind, gray=False):
    f = [p for p in glob.glob(f"{T}{setname}/*_{kind}_*") if not p.endswith(".json")][0]
    im = cv2.imread(f, 0 if gray else cv2.IMREAD_UNCHANGED)
    if im.dtype == np.uint16: im = (im / 257).astype(np.uint8)
    if im.ndim == 3 and im.shape[2] == 4: im = im[..., :3]
    if gray and im.ndim == 3: im = im.mean(2).astype(np.uint8)
    return cv2.resize(im, (PX, PX), interpolation=cv2.INTER_AREA)


def wrap_blur(x, s):
    if s > 8:        # large blurs at quarter size
        y = cv2.resize(x.astype(np.float32), (x.shape[1] // 4, x.shape[0] // 4), interpolation=cv2.INTER_AREA); p = int(s / 4 * 3) + 2
        y = cv2.GaussianBlur(cv2.copyMakeBorder(y, p, p, p, p, cv2.BORDER_WRAP), (0, 0), s / 4)[p:-p, p:-p]
        return cv2.resize(y, (x.shape[1], x.shape[0]), interpolation=cv2.INTER_CUBIC)
    p = int(s * 3) + 2
    y = cv2.copyMakeBorder(x, p, p, p, p, cv2.BORDER_WRAP)
    return cv2.GaussianBlur(y, (0, 0), s)[p:-p, p:-p]


def noise(s, amp=1.0):
    k = max(1, int(s // 4)); m = PX // k if PX % k == 0 else 2 ** int(np.log2(PX // k))
    x = RNG.normal(size=(m, m)).astype(np.float32); q = s * m / PX; p = int(q * 3) + 2
    y = cv2.GaussianBlur(cv2.copyMakeBorder(x, p, p, p, p, cv2.BORDER_WRAP), (0, 0), q)[p:-p, p:-p]
    if m != PX:      # wrap-safe enlargement
        y = cv2.copyMakeBorder(y, 2, 2, 2, 2, cv2.BORDER_WRAP); f = PX / m
        y = cv2.resize(y, None, fx=f, fy=f, interpolation=cv2.INTER_CUBIC)[int(2 * f):int(2 * f) + PX, int(2 * f):int(2 * f) + PX]
    return y / y.std() * amp


def crack_mask(setname, hp=22, thr=2.2, min_len=160, use=("height", "ao", "albedo")):
    """Thin dark valleys: local background minus value in several maps, then keep only long connected pieces."""
    acc = 0
    for k in use:
        try: g = load(setname, k, True).astype(np.float32)
        except IndexError: continue
        d = wrap_blur(g, hp) - wrap_blur(g, 1.2); acc = acc + d / d.std()
    m = (acc / acc.std())
    hard = (m > thr).astype(np.uint8)
    hard = cv2.morphologyEx(hard, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
    n, lab, st, _ = cv2.connectedComponentsWithStats(hard, connectivity=8)
    keep = np.zeros(n, np.float32)
    for i in range(1, n):
        ext = max(st[i, cv2.CC_STAT_WIDTH], st[i, cv2.CC_STAT_HEIGHT]); fill = st[i, cv2.CC_STAT_AREA] / (st[i, cv2.CC_STAT_WIDTH] * st[i, cv2.CC_STAT_HEIGHT])
        if ext > min_len and fill < .45: keep[i] = 1
    K = keep[lab]
    soft = np.clip((m - thr * .55) / (thr * .6), 0, 1) * cv2.dilate(K, np.ones((9, 9), np.uint8))
    return wrap_blur(soft.astype(np.float32), .8).clip(0, 1), K


def save(slot, name, rgb, a, normal, rough, size_m, src, note):
    nid = name; d = f"{T}{slot}__{nid}"; os.makedirs(d, exist_ok=True)
    rgba = np.dstack([rgb[..., ::-1], a * 255]).round().clip(0, 255).astype(np.uint8)
    cv2.imwrite(f"{d}/{nid}_albedo_2k.png", rgba, [cv2.IMWRITE_PNG_COMPRESSION, 9]); maps = {"albedo": f"{nid}_albedo_2k.png"}
    cv2.imwrite(f"{d}/{nid}_opacity_2k.jpg", (a * 255).round().astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 92]); maps["opacity"] = f"{nid}_opacity_2k.jpg"
    if normal is not None:
        cv2.imwrite(f"{d}/{nid}_normal_2k.jpg", normal, [cv2.IMWRITE_JPEG_QUALITY, 94]); maps["normal"] = f"{nid}_normal_2k.jpg"
    cv2.imwrite(f"{d}/{nid}_roughness_2k.jpg", (rough * 255).round().clip(0, 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 92]); maps["roughness"] = f"{nid}_roughness_2k.jpg"
    srcs = [json.load(open(f"{T}{s}/manifest.json")) for s in src]
    json.dump(dict(id=nid, slot=slot, role="A", res="2k", size_m=[size_m, size_m], maps=maps, source=" + ".join(s["source"] for s in srcs), page=" ; ".join(s["page"] for s in srcs), author=" ; ".join(str(s["author"]) for s in srcs), licence="CC0 1.0", note=note + " (cut by tools/assets/make_decals.py)", made_by="tools/assets/make_decals.py", made_from=src, date=time.strftime("%Y-%m-%d")), open(d + "/manifest.json", "w"), indent=1)
    print("ok", slot, nid, "cover %.1f%%" % (100 * a.mean()), flush=True)


def flat(c): return np.ones((PX, PX, 3), np.float32) * np.array(c, np.float32)


def cracks():
    for s, nm, thr, ml, sz in (("asphalt_worn__asphalt_02", "cracks_asphalt", 1.7, 150, 3.0), ("concrete_cracked_slab__cracked_concrete_02", "cracks_concrete", 2.0, 170, 2.2)):
        if only and nm not in only: continue
        a, K = crack_mask(s, thr=thr, min_len=ml)
        al = load(s, "albedo").astype(np.float32)[..., ::-1]
        rgb = flat((26, 24, 22)) * .8 + al * .12
        save("decal_cracks", nm, rgb, a * .92, load(s, "normal"), np.full((PX, PX), .95), sz, [s], "cracks with alpha")


def tar():
    s = "asphalt_worn__asphalt_02"
    a, K = crack_mask(s, thr=1.9, min_len=300)
    d = cv2.distanceTransform((1 - (K > 0)).astype(np.uint8), cv2.DIST_L2, 5)
    w = 17 + noise(60, 5) + noise(14, 2.0)
    body = np.clip((w - d) / 3.0, 0, 1)
    body = wrap_blur(body.astype(np.float32), 1.0)
    hgt = np.clip((w - d) / 14, 0, 1) ** .6 * 2.2 + noise(5, .06) * body
    gx = cv2.Sobel(hgt.astype(np.float32), cv2.CV_32F, 1, 0, ksize=3); gy = cv2.Sobel(hgt.astype(np.float32), cv2.CV_32F, 0, 1, ksize=3)
    n = np.dstack([-gx * .5, gy * .5, np.ones_like(gx) * 2]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    nrm = ((n * .5 + .5) * 255).round().astype(np.uint8)[..., ::-1]
    rgb = flat((21, 21, 22)) * (1 + noise(9, .05)[..., None]) + noise(40, 1.2)[..., None]
    save("decal_tar", "tar_lines", rgb, body, nrm, np.clip(.46 + noise(12, .05), .2, .9), 3.0, [s], "poured joint sealant following real cracks")


def chips():
    s = "concrete_white_painted__peeling_painted_wall"
    A = load(s, "albedo"); L = cv2.cvtColor((A / 255).astype(np.float32), cv2.COLOR_BGR2LAB)
    chroma = np.hypot(L[..., 1], L[..., 2]); red = np.clip((chroma - 11) / 6, 0, 1)
    h = load(s, "height", True).astype(np.float32); low = wrap_blur(h, 40) - wrap_blur(h, 1.5)
    m = np.clip(1 - wrap_blur(red.astype(np.float32), 2), 0, 1)
    m = np.maximum(m, np.clip(low / (2.2 * low.std()) - .5, 0, 1) * .85)
    m = wrap_blur((np.clip((m - .45) / .25, 0, 1)).astype(np.float32), .9)
    bare = A.astype(np.float32)[..., ::-1]; g = bare.mean(2, keepdims=True)
    rgb = np.where(red[..., None] > .5, flat((92, 86, 78)), g + (bare - g) * .7)
    save("decal_paint_chips", "paint_chips", rgb, m, load(s, "normal"), np.full((PX, PX), .92), 1.8, [s], "missing paint: lay over any painted wall")


def rust():
    for s, nm in (("decal_leaks__Leaking003", "rust_streaks_a"), ("decal_leaks__Leaking006", "rust_streaks_b")):
        if only and nm not in only and "rust_streaks" not in only: continue
        o = load(s, "opacity", True).astype(np.float32) / 255
        o = np.clip(o / max(np.percentile(o, 99.7), .05), 0, 1) ** .9
        t = np.clip(o + noise(6, .05), 0, 1)[..., None]
        rgb = flat((148, 88, 48)) * (1 - t) + flat((82, 42, 24)) * t
        rgb = rgb * (1 + noise(24, .06)[..., None])
        save("decal_rust_streaks", nm, rgb, o * .85, None, np.full((PX, PX), .88), 1.0, [s], "iron stain running down; put the top edge at a bolt, pipe or rail foot")


def scuffs():
    s1, s2 = "imperfection_scratches__Scratches002", "imperfection_smear__Smear007"
    o = load(s1, "opacity", True).astype(np.float32) / 255; o = np.clip((o - np.percentile(o, 60)) / max(np.percentile(o, 99.5) - np.percentile(o, 60), .05), 0, 1)
    sm = load(s2, "opacity", True).astype(np.float32) / 255; sm = np.clip((sm - np.percentile(sm, 50)) / max(np.percentile(sm, 99.5) - np.percentile(sm, 50), .05), 0, 1)
    a = np.clip(o * (.35 + .65 * np.clip(noise(90, .6) + .5, 0, 1)) + sm * .35 * np.clip(noise(120, .6) + .3, 0, 1), 0, 1)
    c = np.clip(noise(150, .5) + .45, 0, 1)[..., None]
    rgb = flat((34, 33, 33)) * (1 - c) + flat((70, 64, 58)) * c
    save("decal_scuffs", "scuffs_wheel", rgb, a * .7, None, np.full((PX, PX), .7), 1.5, [s1, s2], "wheel and board scuffs, dark; invert the colour for wood-dust marks on black paint")


only = sys.argv[1:]
for n, f in (("cracks", cracks), ("tar_lines", tar), ("paint_chips", chips), ("rust_streaks", rust), ("scuffs", scuffs)):
    if not only or any(o.startswith(n[:4]) for o in only): f()
