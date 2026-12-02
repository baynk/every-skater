"""Stage 1: photo-scanned PBR sets -> the packed textures the world shaders read.

<name>_a.png  rgb albedo (sRGB), a height
<name>_n.png  rg normal (OpenGL), b roughness, a ambient occlusion (or metalness for metals)
Also writes work/art/tex/tex.json: metres per tile, mean albedo (linear) for the bakes, source and licence.
Run one set: textures.py NAME ...    Run all: textures.py
Source files are untrusted: run with python -I is not possible here because of the local imports, so images are only ever
opened through OpenCV, never executed.
"""
import json
import os
import sys

import cv2
import numpy as np
from scipy import ndimage as ndi

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from world import ROOT, WORK

SRC = os.path.join(ROOT, "assets_src", "textures")
OUT = os.path.join(WORK, "tex")


def lin(c):
    c = np.asarray(c, np.float32)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def srgb(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1 / 2.4) - 0.055)


def hex3(s):
    return lin(np.array([int(s[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]))


def lum(c):
    return c[..., 0] * 0.2126 + c[..., 1] * 0.7152 + c[..., 2] * 0.0722


def read(path, size, gray=False):
    im = cv2.imread(path, cv2.IMREAD_GRAYSCALE if gray else cv2.IMREAD_COLOR)
    if im is None:
        raise IOError(path)
    if im.shape[0] != size or im.shape[1] != size:
        w = size
        h = size if im.shape[0] == im.shape[1] else int(round(size * im.shape[0] / im.shape[1]))
        im = cv2.resize(im, (w, h), interpolation=cv2.INTER_AREA if im.shape[1] > w else cv2.INTER_CUBIC)
    im = im.astype(np.float32) / 255.0
    return im if gray else im[..., ::-1]


class Set:
    """albedo is linear; height, rough, ao, metal in 0..1; normal xyz in -1..1"""

    def __init__(self, folder, size):
        self.dir = os.path.join(SRC, folder)
        self.m = json.load(open(os.path.join(self.dir, "manifest.json")))
        mp = self.m["maps"]
        g = lambda k, d: read(os.path.join(self.dir, mp[k]), size, True) if k in mp else d
        self.albedo = lin(read(os.path.join(self.dir, mp["albedo"]), size))
        sh = self.albedo.shape[:2]
        self.height = g("height", np.full(sh, 0.5, np.float32))
        self.rough = g("roughness", np.full(sh, 0.7, np.float32))
        self.ao = g("ao", np.ones(sh, np.float32))
        self.metal = g("metalness", np.zeros(sh, np.float32))
        self.opacity = g("opacity", np.ones(sh, np.float32))
        n = read(os.path.join(self.dir, mp["normal"]), size) * 2 - 1 if "normal" in mp else np.dstack([np.zeros(sh), np.zeros(sh), np.ones(sh)])
        self.normal = n / np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-6)
        t = self.m.get("tile_m") or self.m.get("size_m")
        self.tile = float(t[0] if isinstance(t, list) else t) if t else None

    def norm_height(self):
        a, b = np.percentile(self.height, [0.5, 99.5])
        self.height = np.clip((self.height - a) / max(b - a, 1e-3), 0, 1)
        return self

    def tileup(self, n):
        for k in ("albedo", "normal"):
            setattr(self, k, np.tile(getattr(self, k), (n, n, 1)))
        for k in ("height", "rough", "ao", "metal", "opacity"):
            setattr(self, k, np.tile(getattr(self, k), (n, n)))
        return self


def target(a, rgb, keep_sat=1.0, contrast=1.0):
    """Move the mean of a linear albedo to rgb (linear); saturation round the mean and contrast are scaled."""
    m = a.reshape(-1, 3).mean(0)
    b = a / np.maximum(m, 1e-4)
    L = lum(b)[..., None]
    b = L + (b - L) * keep_sat
    b = np.maximum(b, 0.0) ** contrast
    b = b / np.maximum(b.reshape(-1, 3).mean(0), 1e-4)
    return np.clip(b * np.asarray(rgb, np.float32), 0.004, 0.92)


def flatten(a, sigma_frac=0.12, amount=0.7):
    """Take the largest blotches out so the tile does not show at a distance."""
    lo = soft(a, sigma_frac)
    m = lo.reshape(-1, lo.shape[2]).mean(0) if a.ndim == 3 else lo.mean()
    return a * (1 + amount * (m / np.maximum(lo, 1e-4) - 1))


def soft(a, sigma_frac):
    """Wide tileable blur, done small."""
    h, w = a.shape[:2]
    n = 192
    sm = cv2.resize(a.astype(np.float32), (n, n), interpolation=cv2.INTER_AREA)
    sg = (n * sigma_frac, n * sigma_frac) + ((0,) if a.ndim == 3 else ())
    sm = ndi.gaussian_filter(sm, sg, mode="wrap")
    pad = 4
    p = np.pad(sm, ((pad, pad), (pad, pad)) + (((0, 0),) if a.ndim == 3 else ()), mode="wrap")
    k = h // n + 1
    up = cv2.resize(p, (p.shape[1] * h // n if h % n == 0 else int(round(p.shape[1] * h / n)), int(round(p.shape[0] * h / n))), interpolation=cv2.INTER_LINEAR)
    o = int(round(pad * h / n))
    return up[o:o + h, o:o + w]


def noise(size, freq, seed, octaves=4, gain=0.5):
    """Tileable fBm in 0..1."""
    rng = np.random.default_rng(seed)
    out = np.zeros((size, size), np.float32)
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        f = freq * 2 ** o
        g = rng.random((f, f)).astype(np.float32)
        g = np.pad(g, 3, mode="wrap")
        z = cv2.resize(g, None, fx=size / f, fy=size / f, interpolation=cv2.INTER_CUBIC)
        p = int(round(3 * size / f))
        z = z[p:p + size, p:p + size]
        if z.shape != (size, size):
            z = cv2.resize(z, (size, size))
        out += amp * z
        tot += amp
        amp *= gain
    out /= tot
    lo, hi = np.percentile(out, [0.2, 99.8])
    return np.clip((out - lo) / (hi - lo), 0, 1)


def normal_from_height(h, strength, wrap="wrap"):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
    n = np.dstack([-dx * strength, dy * strength, np.ones_like(h)])
    return n / np.linalg.norm(n, axis=2, keepdims=True)


def blend_normals(a, b):
    n = np.dstack([a[..., 0] + b[..., 0], a[..., 1] + b[..., 1], a[..., 2] * b[..., 2]])
    return n / np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-6)


def save(name, s, tile, metal=False, extra=None):
    os.makedirs(OUT, exist_ok=True)
    u8 = lambda x: (np.clip(x, 0, 1) * 255 + 0.5).astype(np.uint8)
    a = np.dstack([u8(srgb(s.albedo)), u8(s.height)])
    n = np.dstack([u8(s.normal[..., 0] * 0.5 + 0.5), u8(s.normal[..., 1] * 0.5 + 0.5), u8(s.rough), u8(s.metal if metal else s.ao)])
    cv2.imwrite(os.path.join(OUT, name + "_a.png"), a[..., [2, 1, 0, 3]], [cv2.IMWRITE_PNG_COMPRESSION, 3])
    cv2.imwrite(os.path.join(OUT, name + "_n.png"), n[..., [2, 1, 0, 3]], [cv2.IMWRITE_PNG_COMPRESSION, 3])
    j = os.path.join(OUT, "tex.json")
    d = json.load(open(j)) if os.path.exists(j) else {}
    d[name] = dict(tile=tile, mean=s.albedo.reshape(-1, 3).mean(0).round(4).tolist(), rough=float(s.rough.mean()), size=int(s.albedo.shape[0]), metal=bool(metal),
                   **(extra or {}))
    json.dump(d, open(j, "w"), indent=1, sort_keys=True)
    print("%-14s %d px, %.2f m, albedo %s rough %.2f" % (name, s.albedo.shape[0], tile, np.round(srgb(s.albedo.reshape(-1, 3).mean(0)) * 255), s.rough.mean()), flush=True)


def src(*folders):
    out = []
    for f in folders:
        m = json.load(open(os.path.join(SRC, f, "manifest.json")))
        out.append({"id": m.get("id") or m.get("name"), "page": m.get("page"), "author": m.get("author"), "licence": m.get("licence")})
    return {"from": out}


# ---- builders -----------------------------------------------------------------------------------------

def simple(name, folder, size, rgb=None, tile=None, sat=1.0, contrast=1.0, flat=0.6, rough=(1.0, 0.0), nscale=1.0, metal=False, hexs=None):
    s = Set(folder, size).norm_height()
    s.albedo = flatten(s.albedo, amount=flat)
    if rgb is not None:
        s.albedo = target(s.albedo, hex3(rgb), sat, contrast)
    s.rough = np.clip(s.rough * rough[0] + rough[1], 0.04, 1)
    n = s.normal.copy()
    n[..., :2] *= nscale
    s.normal = n / np.linalg.norm(n, axis=2, keepdims=True)
    save(name, s, tile or s.tile or 2.0, metal, src(folder))


def bricks(height, sigma_frac=0.06, thr=-0.02, min_frac=0.0012):
    """Label the separate bricks of a scanned tile (labels wrap round the tile's edges). 0 = joint."""
    d = height - soft(height, sigma_frac)
    m = ndi.gaussian_filter(d, height.shape[0] * 0.0015, mode="wrap") > thr
    m = ndi.binary_opening(m, iterations=max(1, int(height.shape[0] * 0.004)))
    lab, n = ndi.label(m)
    # join across the wrap
    parent = np.arange(n + 1)

    def root(x):
        while parent[x] != x:
            x = parent[x]
        return x
    for a, b in list(zip(lab[0], lab[-1])) + list(zip(lab[:, 0], lab[:, -1])):
        if a and b:
            parent[max(root(a), root(b))] = min(root(a), root(b))
    lab = np.array([root(i) for i in range(n + 1)])[lab]
    cnt = np.bincount(lab.ravel(), minlength=n + 1)
    lab[cnt[lab] < min_frac * lab.size] = 0
    # close the labels outwards by a hair so the recolouring reaches the arris
    _, (iy, ix) = ndi.distance_transform_edt(lab == 0, return_indices=True)
    dist = ndi.distance_transform_edt(lab == 0)
    near = dist < height.shape[0] * 0.005
    return np.where(near, lab[iy, ix], lab)


def brick_pave(size=2048, name="brick_pave", red="846b62", dark="6d6560"):
    """Tight-jointed worn paving (24 courses of 100 mm). Two courses of red and two of grey-brown by turns, as in refs 01 and 02."""
    f = "brick_paving_running__PavingStones123_muted"
    s = Set(f, size).norm_height()
    n = 24
    d = s.height - soft(s.height, 0.03)
    prof = d.mean(1)
    fold = np.array([prof[(np.arange(n) * size / n + k).astype(int) % size].mean() for k in range(size // n)])
    phase = np.argmin(ndi.gaussian_filter1d(fold, 2, mode="wrap")) / (size / n)
    row = np.arange(size) / size * n - phase
    r = np.floor(row).astype(int)
    isred = ((r // 2) % 2 == 0).astype(np.float32)
    isred = ndi.gaussian_filter1d(isred, 1.2, mode="wrap")[:, None, None]
    flat = flatten(s.albedo, 0.06, 0.6)
    A = target(flat, hex3(red), 0.80, 0.95)
    B = target(flat, hex3(dark), 0.42, 0.95)
    out = A * isred + B * (1 - isred)
    joint = np.clip((-d - 0.035) / 0.05, 0, 1)
    joint = ndi.gaussian_filter(joint, 0.8, mode="wrap")[..., None]
    out = out * (1 - 0.6 * joint) + hex3("574d44") * (lum(flat)[..., None] / lum(flat).mean()) * 0.6 * joint
    dust = noise(size, 6, 81, 5)[..., None]
    out = out * (1 - 0.16 * dust) + hex3("a0958a") * 0.16 * dust
    s.albedo = np.clip(out, 0.01, 0.9)
    s.rough = np.clip(0.56 + (s.rough - s.rough.mean()) * 1.0 + 0.2 * joint[..., 0] + 0.10 * (dust[..., 0] - 0.5), 0.3, 1.0)
    save(name, s, 2.4, extra=src(f))


def marks(size=2048):
    """What boards leave: R wheel bands and scrapes, G long faint lines along v, B smears, A gum and paint spots. 2.4 m a tile."""
    rng = np.random.default_rng(71)
    out = np.zeros((size, size, 4), np.float32)

    def stroke(img, pts, w, v):
        for dx in (-size, 0, size):
            for dy in (-size, 0, size):
                q = pts + [dx, dy]
                if q.max() < -60 or q.min() > size + 60:
                    continue
                cv2.polylines(img, [np.round(q * 16).astype(np.int32)], False, float(v), max(1, int(round(w))), cv2.LINE_AA, 4)
    px = size / 2.4
    # urethane: soft bands 12 to 22 mm wide, darker at their sides, in pairs; long carves and short slides
    layer = np.zeros((size, size), np.float32)

    def band(p, width, v):
        one = np.zeros((size, size), np.float32)
        stroke(one, p, width, v)
        core = np.zeros((size, size), np.float32)
        stroke(core, p, max(1, width * 0.45), v * 0.55)
        np.maximum(layer, np.clip(one - core, 0, 1), out=layer)

    def curve(L, a0, k0, k1, n=40):
        t = np.linspace(0, 1, n)
        ang = a0 + L * (k0 * t + 0.5 * (k1 - k0) * t * t)
        return np.cumsum(np.column_stack([np.cos(ang), np.sin(ang)]) * (L * px / n), 0) + rng.uniform(0, size, 2), ang
    for _ in range(46):                                          # carves
        L = rng.uniform(0.45, 1.9)
        p, ang = curve(L, rng.normal(np.pi / 2, 0.55), rng.normal(0, 0.7), rng.normal(0, 0.7))
        w, v = rng.uniform(9, 17), rng.uniform(0.10, 0.42)
        band(p, w, v)
        if rng.random() < 0.6:
            off = np.column_stack([-np.sin(ang), np.cos(ang)]) * rng.uniform(0.03, 0.16) * px
            band(p + off, w * rng.uniform(0.7, 1.0), v * rng.uniform(0.4, 0.9))
    for _ in range(26):                                          # slides: two to four bands side by side
        L = rng.uniform(0.10, 0.45)
        p, ang = curve(L, rng.normal(np.pi / 2, 1.0), rng.normal(0, 1.8), rng.normal(0, 1.8), 24)
        for j in range(int(rng.integers(2, 5))):
            band(p + np.array([rng.normal(0, 0.09), rng.normal(0, 0.05)]) * px, rng.uniform(10, 19), rng.uniform(0.2, 0.75))
    streak = ndi.gaussian_filter(rng.random((size, size)).astype(np.float32), (14, 1.0), mode="wrap")
    streak = np.clip((streak - streak.mean()) / streak.std() * 0.22 + 0.75, 0.2, 1.2)
    band_map = ndi.gaussian_filter(layer, 1.6, mode="wrap") * streak * (0.35 + 0.85 * noise(size, 10, 72, 4))
    thin = np.zeros((size, size), np.float32)
    for _ in range(190):                                         # grit under a wheel, a tail's scrape
        L = rng.gamma(2.2, 0.05) * px
        a0, k = rng.normal(np.pi / 2, 0.8), rng.normal(0, 1.4) / px
        t = np.linspace(0, L, 24)
        ang = a0 + k * t
        p = np.cumsum(np.column_stack([np.cos(ang), np.sin(ang)]) * (L / 24), 0) + rng.uniform(0, size, 2)
        stroke(thin, p, rng.choice([1, 1, 2]), rng.uniform(0.05, 0.4))
    out[..., 0] = np.maximum(band_map, ndi.gaussian_filter(thin, 0.8, mode="wrap") * (0.3 + 0.6 * noise(size, 24, 74, 4)))
    layer = np.zeros((size, size), np.float32)
    for _ in range(150):
        x = rng.uniform(0, size)
        y0, L = rng.uniform(0, size), rng.uniform(0.3, 2.2) * px
        t = np.linspace(0, 1, 40)
        xx = x + np.cumsum(rng.normal(0, 0.35, 40)) + rng.normal(0, 0.05) * L * t
        stroke(layer, np.column_stack([xx, y0 + L * t]), rng.choice([1, 2, 2, 4]), rng.uniform(0.06, 0.4))
    out[..., 1] = ndi.gaussian_filter(layer, (3, 1.0), mode="wrap")
    layer = np.zeros((size, size), np.float32)
    for _ in range(70):
        c = rng.uniform(0, size, 2)
        a, l, w = rng.normal(np.pi / 2, 0.7), rng.uniform(0.06, 0.35) * px, rng.uniform(0.01, 0.05) * px
        d = np.array([np.cos(a), np.sin(a)])
        stroke(layer, np.array([c, c + d * l]), w, rng.uniform(0.1, 0.5))
    out[..., 2] = ndi.gaussian_filter(layer, 6, mode="wrap") * (0.3 + noise(size, 48, 73, 4))
    layer = np.zeros((size, size), np.float32)
    for _ in range(46):
        c = rng.uniform(0, size, 2)
        r = rng.uniform(0.006, 0.016) * px
        t = np.linspace(0, 2 * np.pi, 14)[:-1]
        q = c + np.column_stack([np.cos(t), np.sin(t)]) * (r * rng.uniform(0.75, 1.15, (13, 1)))
        for dx in (-size, 0, size):
            for dy in (-size, 0, size):
                cv2.fillPoly(layer, [np.round((q + [dx, dy]) * 16).astype(np.int32)], float(rng.uniform(0.5, 1)), cv2.LINE_AA, 4)
    out[..., 3] = ndi.gaussian_filter(layer, 1.0, mode="wrap")
    out = np.clip(out, 0, 1)
    cv2.imwrite(os.path.join(OUT, "marks.png"), (out[..., [2, 1, 0, 3]] * 255 + 0.5).astype(np.uint8))
    print("marks", out.reshape(-1, 4).mean(0).round(3))


def wear_edge(w=2048, h=256):
    """Ledge edges: u along (2.4 m), v from the edge inwards. R wax and black, G scratches along it, B pale chips, A grey aluminium."""
    rng = np.random.default_rng(83)
    v = (np.arange(h) + 0.5)[:, None] / h

    def streaks(sx, sy, seed):
        r = np.random.default_rng(seed).random((h, w)).astype(np.float32)
        f = ndi.gaussian_filter(r, (sy, sx), mode=("nearest", "wrap"))
        f = (f - f.mean()) / f.std()
        return f
    broad = streaks(220, 10, 1) * 0.5 + streaks(60, 4, 2) * 0.5
    fine = streaks(26, 1.1, 3)
    fall = np.exp(-(v / 0.55) ** 1.5)
    wax = np.clip(fall * (0.80 + 0.34 * broad + 0.22 * fine), 0, 1)
    wax = np.maximum(wax, np.exp(-(v / 0.18) ** 2) * 0.95)
    sc = np.zeros((h, w), np.float32)
    for _ in range(330):
        x0, L = rng.uniform(0, w), rng.gamma(2.0, 0.16) * w / 2.4
        y0 = np.clip(abs(rng.normal(0, 0.28)), 0, 0.98) * h
        y1 = np.clip(y0 + rng.normal(0, 0.035) * h, 0, h - 1)
        val = rng.uniform(0.2, 1.0)
        for dx in (-w, 0, w):
            cv2.line(sc, (int((x0 + dx) * 8), int(y0 * 8)), (int((x0 + L + dx) * 8), int(y1 * 8)), float(val), 1, cv2.LINE_AA, 3)
    sc = np.clip(sc, 0, 1)
    chips = np.zeros((h, w), np.float32)
    for _ in range(220):
        x0, y0 = rng.uniform(0, w), abs(rng.normal(0, 0.07)) * h
        r = rng.uniform(1.5, 7)
        t = np.linspace(0, 2 * np.pi, 9)[:-1]
        q = np.column_stack([x0 + np.cos(t) * r * rng.uniform(0.9, 2.2), y0 + np.sin(t) * r * 0.7]) + rng.normal(0, r * 0.25, (8, 2))
        for dx in (-w, 0, w):
            cv2.fillPoly(chips, [np.round((q + [dx, 0]) * 8).astype(np.int32)], float(rng.uniform(0.4, 1)), cv2.LINE_AA, 3)
    alu = np.clip(np.exp(-(v / 0.22) ** 2) * (0.35 + 0.5 * streaks(90, 2.0, 5)), 0, 1)
    out = np.clip(np.dstack([wax, sc, chips, alu]), 0, 1)
    cv2.imwrite(os.path.join(OUT, "wear_edge.png"), (out[..., [2, 1, 0, 3]] * 255 + 0.5).astype(np.uint8))
    print("wear_edge", out.reshape(-1, 4).mean(0).round(3))


def brick_wall(size=2048):
    f = "brick_wall_red__red_brick_03"
    half = size // 2
    s = Set(f, half).norm_height()
    tile = s.tile * 2
    lab1 = bricks(s.height, 0.08, -0.03)
    s.tileup(2)
    n1 = int(lab1.max()) + 1
    lab = np.zeros((size, size), int)
    for j in range(2):
        for i in range(2):
            lab[j * half:(j + 1) * half, i * half:(i + 1) * half] = lab1 + n1 * (2 * j + i) * (lab1 > 0)
    n = int(lab.max()) + 1
    cnt = np.maximum(np.bincount(lab.ravel(), minlength=n), 1)
    rng = np.random.default_rng(9)
    L = np.bincount(lab.ravel(), lum(s.albedo).ravel(), n) / cnt
    flat = flatten(s.albedo, 0.08, 0.4)
    base = flat / np.maximum(np.where(lab > 0, L[lab], lum(flat).mean())[..., None], 1e-3)
    g = lum(base)[..., None]
    base = g + (base - g) * 0.5
    tones = [hex3("744a3e"), hex3("66443a"), hex3("7e5747"), hex3("54423d")]
    p = [0.45, 0.3, 0.15, 0.1]
    tone = np.array([tones[rng.choice(4, p=p)] * np.exp(rng.normal(0, 0.09)) for _ in range(n)], np.float32)
    joint = ndi.gaussian_filter((lab == 0).astype(np.float32), 1.2, mode="wrap")[..., None]
    mort = target(flat, hex3("7c7366"), 0.3)
    s.albedo = np.clip(np.where(lab[..., None] > 0, base * tone[lab], 0) * (1 - joint) + mort * joint, 0.01, 0.9)
    save("brick_wall", s, tile, extra=src(f))


def painted_brick(size=2048):
    """Oxide-red paint over brickwork, weathered thin, and the brown brick under it (ref 01's infill). The shader flakes one off the other, so that no
    patch comes twice."""
    f = "brick_wall_red__red_brick_03"
    half = size // 2
    s = Set(f, half).norm_height()
    tile = s.tile * 2
    s.tileup(2)
    for k in ("albedo", "normal", "height", "rough", "ao"):              # half a brick sideways so it does not line up with the plain walls
        setattr(s, k, np.roll(getattr(s, k), (37, 211), axis=(0, 1)))
    d = s.height - soft(s.height, 0.02)
    joint = ndi.gaussian_filter(np.clip((-d - 0.02) / 0.10, 0, 1), 1.0, mode="wrap")[..., None]
    flat = flatten(s.albedo, 0.06, 0.85)
    g = lum(flat)[..., None]
    rel = np.clip(g / g.mean(), 0.3, 2.2)
    n1, n2 = noise(size, 4, 91, 6)[..., None], noise(size, 14, 92, 5)[..., None]
    run = ndi.gaussian_filter(np.random.default_rng(93).random((size, size)).astype(np.float32), (170, 2.2), mode="wrap")
    run = ((run - run.mean()) / run.std())[..., None]
    paint = hex3("7c4130") * rel ** 0.55 * (1 + 0.10 * run)
    thin = np.clip(0.55 * n1 + 0.45 * n2 - 0.42, 0, 1) * 1.5                      # chalky, sun-bleached
    paint = paint * (1 - 0.40 * thin) + hex3("a1725a") * 0.40 * thin
    paint = paint * (1 - 0.38 * joint)                                             # shade lies in the joints
    bare = target(flat, hex3("6f5a4e"), 0.5, 1.0) * (1 - joint) + hex3("8d8476") * joint
    rough = s.rough - s.rough.mean()
    s.albedo, s.rough = np.clip(bare, 0.008, 0.9), np.clip(0.80 + rough * 0.5, 0.3, 1)
    save("brick_bare", s, tile, extra=src(f))
    s.albedo, s.rough = np.clip(paint, 0.008, 0.9), np.clip(0.60 + rough * 0.5 + 0.1 * thin[..., 0], 0.3, 1)
    s.normal[..., :2] *= 0.75
    s.normal /= np.linalg.norm(s.normal, axis=2, keepdims=True)
    save("brick_infill", s, tile, extra=src(f))


def metro(name, rgb, size=1024, var=0.10, rough=0.16, seed=3):
    """Glazed wall tiles, 200 x 67 mm, from one scanned layout: glaze colour, per-tile tone, craze and grime of our own."""
    f = "tile_glazed_wall__Tiles032"
    s = Set(f, size).norm_height()
    L = lum(s.albedo)
    grout = (L > np.percentile(L, 50) * 2.6).astype(np.float32)
    grout = ndi.gaussian_filter(grout, 0.8, mode="wrap")
    lab, n = ndi.label(grout < 0.4)
    rng = np.random.default_rng(seed)
    tone = np.exp(rng.normal(0, var, n + 1)).astype(np.float32)
    hue = rng.normal(0, var * 0.35, (n + 1, 3)).astype(np.float32)
    # glaze pools at the arris: darker rim
    d = ndi.distance_transform_edt(grout < 0.4)
    rim = np.exp(-d / (size * 0.006))
    c = hex3(rgb)
    a = c[None, None] * (tone[lab][..., None] * (1 + hue[lab]))
    a = a * (1 - 0.25 * rim[..., None])
    mott = noise(size, 16, 5, 5)
    a = a * (0.94 + 0.12 * mott[..., None])
    g = hex3("8d8577")[None, None] * (0.75 + 0.5 * noise(size, 64, 6, 3)[..., None])
    grout3 = grout[..., None]
    s.albedo = np.clip(a * (1 - grout3) + g * grout3, 0.01, 0.9)
    s.rough = np.clip(rough + 0.14 * (mott - 0.5) + grout * 0.6, 0.05, 1)
    # each tile sits at its own slight angle, so reflections break up
    tilt = rng.normal(0, 0.022, (n + 1, 2)).astype(np.float32)
    nrm = s.normal.copy()
    nrm[..., :2] += tilt[lab] * (1 - grout3)
    s.normal = nrm / np.linalg.norm(nrm, axis=2, keepdims=True)
    s.ao = 1 - grout * 0.35
    save(name, s, 0.8, extra=src(f))


def checker(size=2048, tile=1.2, n=8):
    """Quarry-tile checker of the 1930s, 150 mm, dark oxblood and buff, with lost corners, dull from grit."""
    base = Set("concrete_trowelled__concrete_floor_worn_001_light", size)
    px = size / n
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    wob = (noise(size, 8, 21, 3) - 0.5) * 2.0
    cx, cy = np.floor(x / px).astype(int), np.floor(y / px).astype(int)
    fx, fy = x / px - cx, y / px - cy
    rng = np.random.default_rng(31)
    rot = rng.normal(0, 0.006, (n, n))[cy, cx]
    gx = np.minimum(fx, 1 - fx) * tile / n * 1000 + rot * 40
    gy = np.minimum(fy, 1 - fy) * tile / n * 1000 - rot * 40
    d = np.minimum(gx, gy) + wob * 0.4
    corner = np.hypot(np.minimum(fx, 1 - fx), np.minimum(fy, 1 - fy))
    chipn = noise(size, 48, 22, 4)
    chip = (corner < 0.10 * (rng.random((n, n))[cy, cx] < 0.3) * (0.5 + chipn)) | (d < 1.0 + 1.6 * (chipn > 0.72))
    grout = np.clip(1.0 - (d - 1.2) / 1.0, 0, 1)
    grout = np.maximum(grout, ndi.gaussian_filter(chip.astype(np.float32), 1.0))
    dark = ((cx + cy) % 2) == 0
    ca, cb = hex3("56362e"), hex3("93836b")
    tone = np.exp(rng.normal(0, 0.12, (n, n, 1)))[cy, cx] * (1 + rng.normal(0, 0.03, (n, n, 3))[cy, cx])
    body = np.where(dark[..., None], ca, cb) * tone
    spk = noise(size, 256, 23, 2)
    body = body * (0.88 + 0.24 * spk[..., None]) * (0.9 + 0.2 * noise(size, 24, 24, 4)[..., None])
    scratch = lum(base.albedo) / lum(base.albedo).mean()
    body = body * np.clip(scratch, 0.7, 1.4)[..., None]
    g = hex3("4d463c") * (0.7 + 0.6 * noise(size, 128, 25, 3)[..., None])
    class S: pass
    s = S()
    s.albedo = np.clip(body * (1 - grout[..., None]) + g * grout[..., None], 0.01, 0.9).astype(np.float32)
    h = np.clip(d / 4.0, 0, 1) * (1 - grout * 0.6) + 0.05 * spk
    s.height = np.clip(h, 0, 1)
    nn = normal_from_height(ndi.gaussian_filter(s.height, 1.0, mode="wrap"), 3.0)
    tilt = rng.normal(0, 0.012, (n, n, 2))[cy, cx] * (1 - grout[..., None])
    nn[..., :2] += tilt
    s.normal = blend_normals(nn / np.linalg.norm(nn, axis=2, keepdims=True), base.normal)
    s.rough = np.clip(0.34 + 0.22 * noise(size, 12, 26, 5) + grout * 0.4 + (scratch - 1) * 0.3, 0.15, 1)
    s.ao = 1 - 0.5 * grout
    s.metal = np.zeros_like(grout)
    save("tile_floor", s, tile, extra=src("concrete_trowelled__concrete_floor_worn_001_light"))


def mosaic(size=2048, tile=1.5, n=60):
    """25 mm glass and clay squares in bands of blue-grey, cream and oxblood (ref 08's base)."""
    px = size / n
    rng = np.random.default_rng(41)
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    y += (noise(size, 6, 42, 2) - 0.5) * px * 0.25
    x += (noise(size, 6, 43, 2) - 0.5) * px * 0.25
    cx, cy = np.floor(x / px).astype(int) % n, np.floor(y / px).astype(int) % n
    fx, fy = x / px - np.floor(x / px), y / px - np.floor(y / px)
    d = np.minimum(np.minimum(fx, 1 - fx), np.minimum(fy, 1 - fy)) * px
    r = np.hypot(np.maximum(0.38 - np.minimum(fx, 1 - fx), 0), np.maximum(0.38 - np.minimum(fy, 1 - fy), 0))
    grout = np.clip(1 - (d - size * 0.0011) / (size * 0.0008), 0, 1)
    grout = np.maximum(grout, np.clip((r - 0.44) / 0.03, 0, 1))
    missing = rng.random((n, n)) < 0.018
    grout = np.maximum(grout, missing[cy, cx].astype(np.float32))
    pal = np.array([hex3(c) for c in ("c9c2b0", "b9b3a5", "4f6477", "3d5063", "6b8090", "6a332c")])
    grid = rng.choice(6, (n, n), p=[0.40, 0.30, 0.10, 0.08, 0.08, 0.04])
    k = np.arange(n)
    for b in range(0, n, 30):                 # a Greek-key band would be fussy: two plain blue courses and a dentil
        grid[b:b + 2] = rng.choice([2, 3, 4], (2, n))
        grid[b + 3, ::2] = 5
        grid[b + 5] = rng.choice([2, 3], n)
    c = pal[grid] * np.exp(rng.normal(0, 0.12, (n, n, 1)))
    a = c[cy, cx] * (0.93 + 0.14 * noise(size, 256, 44, 2)[..., None])
    g = hex3("6f675b") * (0.7 + 0.6 * noise(size, 128, 45, 3)[..., None])
    class S: pass
    s = S()
    s.albedo = np.clip(a * (1 - grout[..., None]) + g * grout[..., None], 0.01, 0.9).astype(np.float32)
    s.height = np.clip(1 - grout, 0, 1)
    nn = normal_from_height(ndi.gaussian_filter(s.height, 1.2, mode="wrap"), 2.2)
    nn[..., :2] += rng.normal(0, 0.05, (n, n, 2))[cy, cx] * (1 - grout[..., None])
    s.normal = nn / np.linalg.norm(nn, axis=2, keepdims=True)
    s.rough = np.clip(0.22 + rng.random((n, n))[cy, cx] * 0.2 + grout * 0.5, 0.1, 1).astype(np.float32)
    s.ao = 1 - 0.4 * grout
    s.metal = np.zeros_like(grout)
    save("mosaic", s, tile)


def pool_tiles(name, rgb, size=1024, tile=1.0, n=8, var=0.12, seed=11):
    """Glazed squares of 125 mm as below the coping of an old pool: pale joints, the glaze darker where it ran to the rim, some crazed, some chipped to the
    biscuit, one in thirty gone to the bed. Drawn."""
    px = size // n
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:size, 0:size].astype(np.float32) + 0.5
    cx, cy = (x // px).astype(int) % n, (y // px).astype(int) % n
    jx, jy = rng.normal(0, px * 0.006, (n, n)), rng.normal(0, px * 0.006, (n, n))
    fx, fy = x % px - px / 2 - jx[cy, cx], y % px - px / 2 - jy[cy, cx]
    mm = px / (1000 * SIDE_TILE)
    half = px / 2 - 2.0 * mm
    r = 3.0 * mm                                                                                # rounded corners
    qx, qy = np.maximum(np.abs(fx) - (half - r), 0), np.maximum(np.abs(fy) - (half - r), 0)
    d = r - np.hypot(qx, qy) + np.minimum(half - r - np.maximum(np.abs(fx), np.abs(fy)), 0) * 0      # inside distance near the rim
    d = np.where((qx > 0) | (qy > 0), d, half - np.maximum(np.abs(fx), np.abs(fy)))
    body = np.clip(d / (0.6 * mm) + 0.5, 0, 1)
    state = rng.choice(4, (n, n), p=[0.76, 0.13, 0.08, 0.03])                                   # whole, chipped, cracked, gone
    while not (state == 3).any():
        state[rng.integers(0, n), rng.integers(0, n)] = 3
    gone = (state == 3)[cy, cx]
    n1, n2, n3 = noise(size, 16, seed + 1, 5), noise(size, 48, seed + 2, 4), noise(size, 140, seed + 3, 3)
    # chips: from one corner or one side of a tile, with a ragged edge
    ca = rng.uniform(0, 2 * np.pi, (n, n))
    reach = rng.uniform(0.50, 0.80, (n, n)) * px
    far = (fx * np.cos(ca[cy, cx]) + fy * np.sin(ca[cy, cx])) + 0.40 * px * (n2 - 0.5) + 0.12 * px * (n3 - 0.5)
    chip = ((state == 1)[cy, cx] & (far > reach[cy, cx] * 0.62)).astype(np.float32)
    rim = np.clip(((n2 * 0.6 + n3 * 0.4) - 0.74) / 0.05, 0, 1) * np.clip(1 - d / (3.5 * mm), 0, 1)       # nibbled rims, on any of them
    chip = np.maximum(ndi.gaussian_filter(chip, 0.6, mode="wrap"), rim) * body
    # a crack right across
    a = rng.uniform(0, np.pi, (n, n))
    o = rng.uniform(-0.2, 0.2, (n, n)) * px
    line = np.abs(fx * np.cos(a[cy, cx]) + fy * np.sin(a[cy, cx]) - o[cy, cx] + 0.10 * px * (n1 - 0.5))
    crack = (state == 2)[cy, cx] * np.clip(1.2 - line / (0.7 * mm), 0, 1) * body
    # hair cracks in the glaze, full of dirt
    e = np.abs(n3 - 0.5)
    craze = np.clip(1 - e / 0.018, 0, 1) * np.clip((n1 - 0.45) / 0.2, 0, 1) * body * 0.5
    tone = np.exp(rng.normal(0, var, (n, n))).astype(np.float32)
    tone[rng.random((n, n)) < 0.06] *= 1.35                                                     # put in later, from another kiln
    hue = rng.normal(0, var * 0.45, (n, n, 3)).astype(np.float32)
    c = hex3(rgb)[None, None] * tone[cy, cx][..., None] * (1 + hue[cy, cx])
    c = c * (0.90 + 0.20 * n1[..., None])
    c = c * (1 - 0.35 * np.exp(-np.maximum(d, 0) / (3.0 * mm))[..., None])
    c = c * (1 - 0.35 * craze[..., None])
    biscuit = hex3("9c8468") * (0.7 + 0.5 * n3[..., None])
    c = c * (1 - chip[..., None]) + biscuit * chip[..., None]
    c = c * (1 - 0.85 * crack[..., None])
    joint = hex3("a59d8c") * (0.45 + 0.75 * n2[..., None])
    c = joint * (1 - body[..., None]) + c * body[..., None]
    comb = 0.5 + 0.5 * np.sin(y / px * 2 * np.pi * 9 + 3 * n1)
    bed = hex3("7f7a6f") * (0.55 + 0.35 * comb + 0.4 * n3)[..., None]
    c = np.where(gone[..., None], bed, c)
    class S: pass
    s = S()
    s.albedo = np.clip(c, 0.008, 0.9).astype(np.float32)
    h = body * (0.72 + 0.28 * np.clip(d / (5.0 * mm), 0, 1)) - 0.35 * chip - 0.3 * crack
    h = np.where(gone, 0.10 * comb - 0.15, h)
    s.height = np.clip(h * 0.8 + 0.2, 0, 1).astype(np.float32)
    nn = normal_from_height(ndi.gaussian_filter(h, 0.9, mode="wrap"), 2.4)
    tilt = rng.normal(0, 0.030, (n, n, 2))
    live = (body * (1 - chip) * ~gone)[..., None]
    nn[..., :2] += tilt[cy, cx] * live + (np.dstack([fx, -fy]) / px) * 0.05 * live               # each sits a little askew and is a little round: reflections break up
    s.normal = nn / np.linalg.norm(nn, axis=2, keepdims=True)
    rough = 0.13 + 0.10 * n1 + 0.10 * np.clip(n2 - 0.6, 0, 1)
    rough = rough * live[..., 0] + 0.86 * (1 - live[..., 0])
    s.rough = np.clip(np.maximum(rough, crack * 0.8), 0.06, 1).astype(np.float32)
    s.ao = np.clip(1 - 0.45 * (1 - body) - 0.3 * gone, 0, 1)
    s.metal = np.zeros_like(body)
    save(name, s, tile, extra={"from": [dict(id=name, author="this project", licence="own work")]})


SIDE_TILE = 0.125


def marble(size=2048, tile=2.4):
    """Grey-white statuary marble, honed and dirty: smoky bands and broken veins along one bed. Drawn: no CC0 scan of it was in the catalogue."""
    y, x = np.mgrid[0:size, 0:size].astype(np.float32) / size
    n1, n2, n3, n4 = (noise(size, f, sd, o) for f, sd, o in ((2, 51, 7), (3, 52, 7), (5, 56, 6), (9, 57, 5)))
    bed = 3 * x + 2 * y                                        # whole numbers, so it tiles
    w1 = bed + (n1 - 0.5) * 1.1 + (n3 - 0.5) * 0.35
    smoke = 0.5 + 0.5 * np.sin(2 * np.pi * (w1 + 0.4 * (n2 - 0.5)))
    smoke = smoke ** 1.6 * np.clip((n2 - 0.36) * 3.0, 0, 1)
    vein = np.zeros((size, size), np.float32)
    for k, (f, q, wob, wd, st) in enumerate(((2, 0.13, 0.9, 0.010, 0.9), (3, 0.57, 1.2, 0.006, 0.8), (5, 0.31, 1.5, 0.004, 0.6))):
        r = np.abs(((bed * f / 2 if f % 2 == 0 else x * f + y) + q + (n1 - 0.5) * wob + (n3 - 0.5) * 0.4 * wob + (n4 - 0.5) * 0.12 + 0.5) % 1 - 0.5)
        gate = np.clip((noise(size, 4, 60 + k, 3) - 0.42) * 5, 0, 1)
        vein = np.maximum(vein, st * gate * (np.exp(-(r / wd) ** 2) + 0.28 * np.exp(-r / (wd * 5))))
    cloud = noise(size, 3, 53, 6)
    base = hex3("aaa59b") * (0.86 + 0.24 * cloud[..., None])
    col = base * (1 - 0.30 * smoke[..., None] * np.array([1.0, 0.97, 0.92]))
    col = col * (1 - vein[..., None] * np.array([0.52, 0.50, 0.46]))
    rust = np.clip((noise(size, 6, 58, 5) - 0.60) * 4, 0, 1) * 0.35
    col = col * (1 - rust[..., None] * np.array([0.06, 0.20, 0.42]))
    grit = noise(size, 200, 59, 2)
    col = col * (0.94 + 0.12 * grit[..., None])
    class S: pass
    s = S()
    s.albedo = np.clip(col, 0.02, 0.9).astype(np.float32)
    s.height = np.full((size, size), 0.5, np.float32) + 0.1 * (cloud - 0.5)
    fine = noise(size, 96, 54, 4)
    s.normal = normal_from_height(fine, 0.7)
    s.rough = np.clip(0.27 + 0.22 * noise(size, 10, 55, 5) + 0.12 * vein, 0.08, 1)
    s.ao = np.ones((size, size), np.float32)
    s.metal = np.zeros((size, size), np.float32)
    save("marble", s, tile)


def painted(name, rgb, folder="metal_painted_green__green_metal_rust", size=1024, rust=1.0, rough=(0.38, 0.5), tile=None):
    """Oil paint on steel: the scan's scratches, nail rust and runs kept, the coat recoloured."""
    s = Set(folder, size).norm_height()
    a = flatten(s.albedo, 0.15, 0.6)
    m = np.median(a.reshape(-1, 3), axis=0)
    # rust: redder than the paint
    q = np.clip((a[..., 0] / np.maximum(a[..., 1], 1e-3) - m[0] / m[1] - 0.12) * 2.2, 0, 1)
    q = ndi.gaussian_filter(q, 0.8, mode="wrap")[..., None] * rust
    g = lum(a) / max(lum(m[None])[0], 1e-4)
    paint = hex3(rgb) * np.clip(g, 0.5, 1.8)[..., None]
    L = lum(a)
    k = L / max(float(np.median(L[q[..., 0] > 0.5])) if (q > 0.5).any() else 0.2, 1e-3)
    rst = hex3("56351f") * np.clip(k, 0.45, 1.6)[..., None] * np.stack([np.ones_like(k), np.clip(k, 0.8, 1.15), np.clip(k, 0.7, 1.1)], 2)        # old rust: brown, not orange
    s.albedo = np.clip(paint * (1 - q) + rst * q, 0.008, 0.9)
    s.rough = np.clip(rough[0] + (s.rough - s.rough.mean()) * 0.8 + q[..., 0] * rough[1], 0.1, 1)
    s.metal = np.zeros(s.rough.shape, np.float32)
    save(name, s, tile or 1.6, metal=False, extra=src(folder))


def grunge(size=1024):
    """Four greys for large-scale variation: R stains with edges, G soft cloud, B vertical streaks, A fine grit."""
    y = np.arange(size) / size
    cloud = noise(size, 4, 61, 6)
    warp = noise(size, 4, 62, 5)
    iy, ix = np.mgrid[0:size, 0:size]
    w = lambda im, a: ndi.map_coordinates(im, [iy + (warp - 0.5) * a, ix + (cloud - 0.5) * a], order=1, mode="wrap")
    st = w(noise(size, 5, 63, 6, 0.55), size * 0.18)
    edge = np.clip((st - 0.42) / 0.10, 0, 1) * 0.55 + 0.45 * st
    sub = noise(size, 12, 64, 5)
    stain = np.clip(edge * 0.75 + 0.25 * sub, 0, 1)
    rng = np.random.default_rng(65)
    col = np.zeros((size, size), np.float32)
    for _ in range(260):                           # runs: start anywhere, go down, fade
        x0, y0, L, wd, s = rng.integers(size), rng.integers(size), rng.uniform(0.12, 0.7) * size, rng.uniform(1.0, 7.0), rng.uniform(0.2, 1.0)
        yy = np.arange(int(L))
        path = x0 + np.cumsum(rng.normal(0, 0.10, len(yy)))
        fade = s * np.minimum(1, yy / (0.04 * L)) * (1 - yy / L) ** 1.3
        for k in range(-int(wd * 3), int(wd * 3) + 1):
            col[(y0 + yy) % size, (path + k).astype(int) % size] += fade * np.exp(-0.5 * (k / wd) ** 2) * 0.5
    fine = ndi.gaussian_filter(rng.random((size, size)), (size * 0.05, 0.8), mode="wrap")
    fine = (fine - fine.min()) / np.ptp(fine)
    streak = np.clip(col / np.percentile(col, 99.3), 0, 1) * 0.75 + 0.25 * fine
    grit = noise(size, 128, 66, 3, 0.7)
    out = np.dstack([stain, cloud, streak, grit])
    for k in range(4):
        lo, hi = np.percentile(out[..., k], [0.5, 99.5])
        out[..., k] = np.clip((out[..., k] - lo) / (hi - lo), 0, 1)
    os.makedirs(OUT, exist_ok=True)
    cv2.imwrite(os.path.join(OUT, "grunge.png"), (out[..., [2, 1, 0, 3]] * 255 + 0.5).astype(np.uint8))
    print("grunge", out.reshape(-1, 4).mean(0).round(3))


JOBS = {
    "brick_pave": brick_pave,
    "brick_wall": brick_wall,
    "brick_infill": painted_brick,
    "brick_sett": lambda: simple("brick_sett", "brick_paving_herringbone__PavingStones114_muted", 2048, "655349", sat=0.62, flat=0.45, contrast=1.1),
    "granite": lambda: simple("granite", "granite_slab_kerb__Granite002B_grey", 1024, "8d8983", sat=0.6, contrast=0.8, flat=0.9, rough=(1.0, 0.0)),
    "conc_smooth": lambda: simple("conc_smooth", "concrete_trowelled__concrete_floor_worn_001_light", 2048, "98948c", sat=0.7, contrast=1.25, flat=0.7),
    "conc_brushed": lambda: simple("conc_brushed", "concrete_trowelled__brushed_concrete_grey", 2048, "928c82", sat=0.9, flat=0.5),
    "conc_cracked": lambda: simple("conc_cracked", "concrete_cracked_slab__cracked_concrete_02_grey", 2048, "8b857b", sat=0.9, flat=0.5),
    "conc_board": lambda: simple("conc_board", "concrete_board_marked__concrete_layers_02", 2048, "7f7a70", sat=0.8, contrast=1.1, flat=0.6),
    "conc_rough": lambda: simple("conc_rough", "concrete_rough_stained__concrete_layers", 2048, "7e766c", sat=0.8, flat=0.6),
    "white_paint": lambda: simple("white_paint", "concrete_white_painted__peeling_painted_wall_white", 2048, "bdb8ab", sat=0.9, flat=0.3),
    "plaster": lambda: simple("plaster", "concrete_white_painted__PaintedPlaster006", 2048, "b3aa94", tile=3.0, sat=0.35, contrast=0.8, flat=0.6),
    "stone_rust": lambda: simple("stone_rust", "stone_rusticated__large_sandstone_blocks_01_grey", 2048, "8a857a", sat=0.5, contrast=0.8, flat=0.5),
    "stone_wall": lambda: simple("stone_wall", "stone_rusticated__medieval_blocks_03", 2048, "7a7264", sat=0.6, flat=0.4),
    "slate": lambda: simple("slate", "roof_slate__grey_roof_tiles_02", 2048, "565a5e", sat=0.7, flat=0.4),
    "timber": lambda: simple("timber", "wood_weathered__weathered_planks", 2048, "6b5a47", sat=0.8, flat=0.4),
    "leaf_bed": lambda: simple("leaf_bed", "ground_leaf_litter__leaves_forest_ground", 2048, None, flat=0.3),
    "leaf_dry": lambda: simple("leaf_dry", "ground_leaf_litter__dry_decay_leaves", 2048, None, flat=0.3),
    "gravel": lambda: simple("gravel", "ground_gravel__gravel_floor_02", 2048, None, flat=0.4),
    "grass": lambda: simple("grass", "ground_grass__withered_grass", 2048, None, flat=0.4),
    "tile_green": lambda: metro("tile_green", "24453a", var=0.16, rough=0.14, seed=3),
    "tile_cream": lambda: metro("tile_cream", "c4b48c", var=0.06, rough=0.18, seed=8),
    "tile_pool": lambda: pool_tiles("tile_pool", "22394c", seed=11),
    "tile_ox": lambda: pool_tiles("tile_ox", "562a23", var=0.10, seed=23),
    "tile_floor": checker,
    "mosaic": mosaic,
    "marble": marble,
    "paint_brown": lambda: painted("paint_brown", "5a4136"),
    "paint_works": lambda: painted("paint_works", "557476"),
    "paint_red": lambda: painted("paint_red", "7c3228"),
    "paint_yellow": lambda: painted("paint_yellow", "a37c33"),
    "paint_black": lambda: painted("paint_black", "26272a", rough=(0.32, 0.45)),
    "paint_green": lambda: painted("paint_green", "3c5243", rough=(0.36, 0.45)),
    "paint_cream": lambda: painted("paint_cream", "a89a7c", rust=0.7),
    "rivet_plate": lambda: simple("rivet_plate", "metal_riveted_plate__MetalPlates013", 2048, "5d524a", sat=0.7, metal=True),
    "galv": lambda: simple("galv", "metal_galvanised__Metal062C", 1024, None, tile=1.2, metal=True, flat=0.6),
    "iron": lambda: simple("iron", "metal_wrought_iron__Metal046B", 1024, "3a3836", tile=1.0, metal=True),
    "rust": lambda: simple("rust", "metal_rusty__rusty_metal_05", 1024, "6b4630", metal=False),
    "grunge": grunge,
    "marks": marks,
    "wear_edge": wear_edge,
    "paint_wall": lambda: simple("paint_wall", "concrete_white_painted__PaintedPlaster006", 1024, "cbc8c0", tile=2.0, sat=0.25, contrast=0.7, flat=0.8),
}


def waves(n=512, seed=5):
    """Small river waves that tile: a sum of random waves, most of them running across the wind; only the slope is kept."""
    rng = np.random.default_rng(seed)
    f = np.fft.fftfreq(n) * n
    fx, fy = np.meshgrid(f, f)
    k = np.hypot(fx, fy)
    th = np.arctan2(fy, fx)
    amp = np.where(k > 0, np.maximum(k, 1.0) ** -1.9 * np.exp(-(k / 70.0) ** 2) * (1 - np.exp(-(k / 4.0) ** 2)), 0) * (0.35 + 0.65 * np.cos(th - 0.6) ** 2)
    h = np.fft.ifft2(amp * np.exp(2j * np.pi * rng.random((n, n)))).real
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1))
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0))
    s = np.sqrt((gx ** 2 + gy ** 2).mean()) * 2.2
    nz = np.dstack([np.zeros((n, n)) + 0.5 + 0.5 * np.clip(h / (3 * h.std()), -1, 1), 0.5 + 0.5 * np.clip(gy / s, -1, 1), 0.5 + 0.5 * np.clip(gx / s, -1, 1)])
    cv2.imwrite(os.path.join(OUT, "waves_n.png"), (np.clip(nz, 0, 1) * 255 + 0.5).astype(np.uint8))


JOBS["waves"] = waves


if __name__ == "__main__":
    want = sys.argv[1:] or list(JOBS)
    for k in want:
        JOBS[k]()
