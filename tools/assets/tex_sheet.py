#!/usr/bin/env python3
"""Contact sheets for the downloaded texture sets, true to scale and lit by a low warm sun (software shading).

usage: tex_sheet.py OUT.jpg [--ppm 200] [--cols 5] [--tw 320] [--th 240] [--alpha] SLOT_PREFIX...
Each tile is a TWxTH px crop at PPM pixels per metre, shaded with the set's own normal, roughness, AO and height
(sun 14 deg above the surface, from the left, with height-map self shadowing, plus blue sky fill); the inset is the
whole albedo, unlit.  --alpha lays sets with an opacity map over concrete instead.
"""
import argparse, glob, json, os, sys
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
T = ROOT + "/assets_src/textures"
ap = argparse.ArgumentParser()
ap.add_argument("out"); ap.add_argument("prefixes", nargs="+")
ap.add_argument("--ppm", type=float, default=200); ap.add_argument("--cols", type=int, default=5)
ap.add_argument("--tw", type=int, default=320); ap.add_argument("--th", type=int, default=240)
ap.add_argument("--alpha", action="store_true"); ap.add_argument("--q", type=int, default=84); ap.add_argument("--maxkb", type=int, default=690)
A = ap.parse_args()
F = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 12)
srgb = lambda x: np.where(x <= 0.04045, x / 12.92, ((x + 0.055) / 1.055) ** 2.4)


def rd(p, gray=False):
    im = cv2.imread(p, cv2.IMREAD_ANYDEPTH | (cv2.IMREAD_GRAYSCALE if gray else cv2.IMREAD_COLOR))
    if im is None: return None
    im = im.astype(np.float32) / (65535.0 if im.dtype == np.uint16 else 255.0)
    return im if gray else im[..., ::-1]


def fit(im, ppm_src, tw, th, ppm):
    """tile-repeat crop of tw x th px at ppm from a texture with ppm_src px/m"""
    k = ppm / ppm_src
    h, w = im.shape[:2]
    nw, nh = max(1, round(w * k)), max(1, round(h * k))
    r = cv2.resize(im, (nw, nh), interpolation=cv2.INTER_AREA if k < 1 else cv2.INTER_CUBIC)
    ry, rx = -(-th // nh), -(-tw // nw)
    if ry > 1 or rx > 1: r = np.tile(r, (ry, rx) + ((1,) if r.ndim == 3 else ()))
    return r[:th, :tw]


def shade(m, d, tw, th, ppm):
    mp = m["maps"]; size = (m.get("size_m") or [2.0, 2.0])
    a = rd(f"{d}/{mp['albedo']}"); W = a.shape[1]; src = W / size[0]
    g = lambda k, gray: fit(rd(f"{d}/{mp[k]}", gray), src, tw, th, ppm) if k in mp and rd(f"{d}/{mp[k]}", gray) is not None else None
    A_ = srgb(np.clip(fit(a, src, tw, th, ppm), 0, 1))
    N = g("normal", False); R = g("roughness", True); O = g("ao", True); H = g("height", True); M = g("metalness", True)
    if N is None: N = np.dstack([np.full((th, tw), .5), np.full((th, tw), .5), np.ones((th, tw))]).astype(np.float32)
    n = N * 2 - 1; n /= np.linalg.norm(n, axis=2, keepdims=True) + 1e-6
    R = np.full((th, tw), .8, np.float32) if R is None else R
    O = np.ones((th, tw), np.float32) if O is None else O
    M = np.zeros((th, tw), np.float32) if M is None else M
    e = np.radians(14); az = np.radians(200)     # light from the left, slightly above in image space
    l = np.array([np.cos(e) * np.cos(az), -np.cos(e) * np.sin(az) * 1.0, np.sin(e)], np.float32)
    l[1] = abs(l[1])
    v = np.array([0, -0.35, 0.94], np.float32); v /= np.linalg.norm(v)
    sh = np.ones((th, tw), np.float32)
    if H is not None:
        amp = 0.02 * ppm                           # assume 2 cm full height range
        hp = H * amp
        for s in range(1, 15):
            dx, dy = -l[0] * s, l[1] * s           # step towards the sun in pixels
            Mx = np.float32([[1, 0, dx], [0, 1, dy]])
            occ = cv2.warpAffine(hp, Mx, (tw, th), borderMode=cv2.BORDER_WRAP) - hp - s * np.tan(e)
            sh = np.minimum(sh, np.clip(1 - occ / 0.8, 0, 1))
    nl = np.clip(n @ l, 0, 1)
    sun = np.array([1.0, .80, .58], np.float32) * 9.0
    sky = np.array([.42, .52, .70], np.float32) * 0.95
    h = l + v; h /= np.linalg.norm(h)
    nh = np.clip(n @ h, 0, 1); nv = np.clip(n @ v, .05, 1); a2 = np.clip(R, .05, 1) ** 4
    D = a2 / (np.pi * ((nh * nh * (a2 - 1) + 1) ** 2)); k = (R + 1) ** 2 / 8
    G = (nl / (nl * (1 - k) + k + 1e-4)) * (nv / (nv * (1 - k) + k))
    F0 = 0.04 * (1 - M)[..., None] + A_ * M[..., None]
    fr = F0 + (1 - F0) * (1 - float(v @ h)) ** 5
    spec = (D * G / (4 * np.maximum(nl, .05) * nv))[..., None] * fr
    dif = A_ * (1 - M)[..., None] / np.pi
    c = (dif * np.pi * 0.32 + spec) * (nl * sh)[..., None] * sun + (A_ * (1 - M)[..., None] * 0.9 + F0 * 0.5 * (1 - R)[..., None] + A_ * M[..., None] * .6) * sky * (O * (0.5 + .5 * n[..., 2]))[..., None]
    c = c * 0.9
    c = (c * (2.51 * c + 0.03)) / (c * (2.43 * c + 0.59) + 0.14)
    return (np.clip(c, 0, 1) ** (1 / 2.2) * 255).astype(np.uint8), a


def alpha_tile(m, d, tw, th):
    mp = m["maps"]
    a = rd(f"{d}/{mp['albedo']}") if "albedo" in mp else None
    o = rd(f"{d}/{mp['opacity']}", True) if "opacity" in mp else None
    if a is None and o is None: return None, None
    if a is None: a = np.zeros(o.shape + (3,), np.float32)
    h, w = a.shape[:2]; k = min(tw / w, th / h); nw, nh = int(w * k), int(h * k)
    a2 = cv2.resize(a, (nw, nh), interpolation=cv2.INTER_AREA)
    o2 = cv2.resize(o, (nw, nh), interpolation=cv2.INTER_AREA)[..., None] if o is not None else np.ones((nh, nw, 1), np.float32)
    bg = np.full((th, tw, 3), .62, np.float32) * np.array([1, .98, .95])
    y, x = (th - nh) // 2, (tw - nw) // 2
    bg[y:y + nh, x:x + nw] = bg[y:y + nh, x:x + nw] * (1 - o2) + a2 * o2
    return (np.clip(bg, 0, 1) * 255).astype(np.uint8), a


dirs = []
for p in A.prefixes:
    dirs += sorted(glob.glob(f"{T}/{p}*/manifest.json"), key=lambda x: (os.path.basename(os.path.dirname(x)).split("__")[0], json.load(open(x)).get("order", 9), json.load(open(x))["role"]))
tiles = []
for mf in dirs:
    d = os.path.dirname(mf); m = json.load(open(mf))
    use_alpha = A.alpha or "opacity" in m["maps"] and m["slot"].startswith(("leaf", "decal", "grass_blades", "fence", "cardboard", "metal_walkway"))
    try:
        if use_alpha: img, a = alpha_tile(m, d, A.tw, A.th)
        else: img, a = shade(m, d, A.tw, A.th, A.ppm)
    except Exception as ex:
        print("fail", d, ex); continue
    if img is None: continue
    t = Image.new("RGB", (A.tw, A.th + 30), (22, 22, 22)); t.paste(Image.fromarray(img), (0, 30))
    if not use_alpha and a is not None:
        ins = cv2.resize(a, (64, 64), interpolation=cv2.INTER_AREA); t.paste(Image.fromarray((np.clip(ins, 0, 1) * 255).astype(np.uint8)), (A.tw - 66, A.th + 30 - 66))
    dr = ImageDraw.Draw(t)
    sz = m.get("size_m"); tag = "%.1fm" % sz[0] if sz else "size n/a"
    px = cv2.imread(f"{d}/{m['maps']['albedo']}").shape[1] if "albedo" in m["maps"] else 0
    dr.text((3, 1), f"{m['slot']}  [{m.get('rank') or m['role']}]", fill=(255, 214, 140), font=F)
    meth = m.get("method", "") or ""
    dr.text((3, 15), f"{'ph' if m['source'].startswith('Poly') else 'acg'} {m['id']}  {tag} {px}px {'proc' if 'Procedural' in meth else ''}", fill=(220, 220, 220), font=F)
    tiles.append(t)
cols = A.cols; rows = -(-len(tiles) // cols)
S = Image.new("RGB", (cols * (A.tw + 4), rows * (A.th + 34)), (12, 12, 12))
for n, t in enumerate(tiles): S.paste(t, ((n % cols) * (A.tw + 4), (n // cols) * (A.th + 34)))
q = A.q
while True:
    S.save(A.out, quality=q, optimize=True)
    if os.path.getsize(A.out) < A.maxkb * 1024 or q < 40: break
    q -= 6
print(A.out, S.size, os.path.getsize(A.out) // 1024, "KB q", q, len(tiles), "tiles")
