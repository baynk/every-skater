"""Textures for thin overlays and leaf cards, cut from the CC0 scans. Run through iso.py (opens downloaded files).

stains     2048: rows of dark runs, rust runs and a foot band; rgb is what the wall is multiplied by, a how much
cracks     2048: cracks and tar, the same way
p_covers   2048: four iron covers and gratings (colour + cover; normal, rough, metal), geo/covers.json says where
ivy        1024: sixteen leaf cells, ivy and Virginia creeper
tread, moss, clay   tiling sets
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cv2
import numpy as np
from scipy import ndimage as ndi

import textures as tx
from textures import SRC, Set, hex3, lin, lum, noise, normal_from_height, srgb
from world import WORK

TEX = os.path.join(WORK, "tex")
u8 = lambda v: (np.clip(v, 0, 1) * 255 + 0.5).astype(np.uint8)


def meta(name, folders, **kw):
    p = os.path.join(TEX, "tex.json")
    t = json.load(open(p))
    t[name] = dict(tile=1.0, mean=[0.3, 0.3, 0.3], **tx.src(*folders), **kw)
    json.dump(t, open(p, "w"), indent=1, sort_keys=True)


def op(folder, size):
    m = json.load(open(os.path.join(SRC, folder, "manifest.json")))["maps"]
    return cv2.resize(cv2.imread(os.path.join(SRC, folder, m["opacity"]), 0), (size, size), interpolation=cv2.INTER_AREA).astype(np.float32) / 255


def stains():
    """Row 0 grey-green runs, row 1 grey runs, row 2 rust runs (all repeat sideways), row 3 six single marks of 1/4, 1/4, 1/8, 1/8, 1/4."""
    S = 2048
    R = 512
    out = np.zeros((S, S, 4), np.float32)
    out[..., :3] = 1.0

    def row(k, folder, dark, y0, y1, gain=1.0, fade=True):
        o = op(folder, S)
        ys = np.flatnonzero(o.mean(1) > 0.004)
        a = o[ys[0]:ys[-1] + 1]
        a = cv2.resize(a, (S, R - 16), interpolation=cv2.INTER_AREA)
        a = np.clip(a * gain, 0, 1)
        t = np.linspace(0, 1, R - 16)[:, None]
        if fade:
            a = a * np.clip((1 - t) / 0.35, 0, 1) * np.clip(t / 0.015 + 0.3, 0, 1)
        out[k * R + 8:(k + 1) * R - 8, :, 3] = a
        out[k * R:(k + 1) * R, :, :3] = np.array(dark)
    row(0, "decal_leaks__Leaking003", (0.50, 0.52, 0.44), 0, 1, 1.3)
    row(1, "decal_leaks__Leaking001", (0.46, 0.45, 0.43), 0, 1, 1.3)
    row(2, "decal_rust_streaks__rust_streaks_a", (0.74, 0.50, 0.36), 0, 1, 1.0)
    y = 3 * R

    def mark(x0, w, a, dark):
        a = cv2.resize(a, (w - 16, R - 16), interpolation=cv2.INTER_AREA)
        out[y + 8:y + R - 8, x0 + 8:x0 + w - 8, 3] = np.clip(a, 0, 1)
        out[y:y + R, x0:x0 + w, :3] = np.array(dark)

    def crop(o, pad=0.03):
        ys, xs = np.nonzero(o > 0.03)
        return o[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    mark(0, 512, crop(op("decal_rust_streaks__rust_streaks_b", 1024)), (0.70, 0.45, 0.31))
    mark(512, 256, crop(op("decal_leaks__Leaking006", 512)), (0.66, 0.50, 0.33))
    o = op("decal_leaks__Leaking010A", 2048)
    ys, xs = np.nonzero(o > 0.03)
    cx = int(xs.mean())
    c = o[ys.min() + 110:, max(0, cx - 160):cx + 160]
    mark(768, 256, np.clip(c * 2.2, 0, 1), (0.40, 0.38, 0.36))
    # a broad soft run made of noise, for pipes' ends and joints
    h, w = R, 512
    n = ndi.gaussian_filter1d(np.random.default_rng(3).random((h, w)).astype(np.float32), h * 0.20, axis=0)
    n = ndi.gaussian_filter1d(n, 1.6, axis=1)
    n = (n - n.min()) / np.ptp(n)
    t = np.linspace(0, 1, h)[:, None]
    x = np.abs(np.linspace(-1, 1, w))[None]
    a = np.clip(n * 1.8 - 0.35, 0, 1) * np.clip((0.35 + 0.65 * t ** 0.5 - x) / 0.35, 0, 1) * (1 - t) ** 0.8
    mark(1024, 512, a, (0.42, 0.40, 0.36))
    # white bloom of salts (multiplied: more than 1 is brought out by the shader)
    mark(1536, 512, a[:, ::-1] ** 1.2, (0.62, 0.60, 0.52))
    cv2.imwrite(os.path.join(TEX, "stains.png"), np.dstack([u8(out[..., 2]), u8(out[..., 1]), u8(out[..., 0]), u8(out[..., 3])]))
    meta("stains", ["decal_leaks__Leaking003", "decal_leaks__Leaking001", "decal_leaks__Leaking006", "decal_leaks__Leaking010A", "decal_rust_streaks__rust_streaks_a", "decal_rust_streaks__rust_streaks_b"])


def tar_line(h, w, seed, width, aspect):
    """A crack poured with bitumen, running down the picture: a squeegeed band that wanders, uneven in width, worn thin where wheels cross it.
    width: share of w; aspect: how many times longer than wide one pixel is."""
    rng = np.random.default_rng(seed)

    def soft(n, s):
        q = int(4 * s) + 1
        return ndi.gaussian_filter1d(rng.normal(size=n + 2 * q), s)[q:q + n] * np.sqrt(2 * s * np.sqrt(np.pi))

    def speck(s):                                                              # unit noise of one size in metres
        v = ndi.gaussian_filter(rng.normal(size=(h, w)), (s / aspect, s))
        return v / v.std()
    t = np.linspace(0, 1, h)
    mid = w / 2 + w * np.clip(0.075 * soft(h, h / 8) + 0.02 * soft(h, h / 34), -0.22, 0.22)
    half = w * width / 2 * np.clip(1 + 0.20 * soft(h, h / 15) + 0.10 * soft(h, h / 70), 0.5, 1.5)
    half = half * np.clip(np.minimum(t, 1 - t) / 0.02, 0, 1) ** 0.5
    d = np.abs(np.arange(w)[None] - mid[:, None]) - half[:, None]
    d += 1.6 * speck(7) + 1.0 * speck(2.5)                                     # the edge follows the stones of the concrete
    a = np.clip(0.5 - d / 3.0, 0, 1)
    a *= 1 - 0.75 * np.clip((speck(3.0) - 1.1) / 0.8, 0, 1)                     # stones that stand through
    a *= 1 - 0.55 * np.clip((speck(26) - 0.2) / 1.2, 0, 1)                      # worn by wheels
    a *= np.where(d > -0.35 * half[:, None], 0.82, 1.0)                          # thin along its edges
    a *= np.clip(np.minimum(t, 1 - t)[:, None] / 0.004, 0, 1)
    a[:, :2] = a[:, -2:] = 0
    return np.clip(a, 0, 1).astype(np.float32)


def cracks():
    """Left half cracks of asphalt and concrete (runs along v), right half tar."""
    S = 2048
    a = op("decal_cracks__cracks_asphalt", S)
    b = op("decal_cracks__cracks_concrete", S)
    out = np.zeros((S, S, 4), np.float32)
    out[..., :3] = 1
    # cracks: full tile in the upper left quarter at half size, concrete beside it, tar below
    h = S // 2
    q = lambda o: cv2.resize(o, (h, h), interpolation=cv2.INTER_AREA)
    for (y, x), o, d, g in (((0, 0), a, (0.30, 0.29, 0.28), 1.6), ((0, 1), b, (0.34, 0.33, 0.32), 1.8)):
        out[y * h:(y + 1) * h, x * h:(x + 1) * h, 3] = np.clip(q(o) * g, 0, 1)
        out[y * h:(y + 1) * h, x * h:(x + 1) * h, :3] = d
    out[h:, :h, :3] = (0.10, 0.10, 0.105)
    out[h:, :164, 3] = tar_line(h, 164, 3, 0.21, 2.3)                            # the two cells dress.py lays: 0.26 x 3.8 m and 0.18 x 2.4 m
    out[1188:1700, 584:676, 3] = tar_line(512, 92, 8, 0.24, 2.4)
    # stains on floors: rings and drips of oil, made from noise
    n1, n2 = noise(h, 5, 91, 6), noise(h, 22, 92, 4)
    yy, xx = np.mgrid[0:h, 0:h] / h - 0.5
    r = np.hypot(xx, yy) * 2
    blot = np.clip((0.75 - r + (n1 - 0.5) * 0.9) / 0.35, 0, 1) * (0.45 + 0.55 * n2)
    drips = np.zeros((h, h), np.float32)
    rng = np.random.default_rng(9)
    for _ in range(140):
        x0, y0, rr = rng.normal(0, 0.22), rng.normal(0, 0.22), rng.uniform(0.003, 0.014)
        drips = np.maximum(drips, np.clip((rr - np.hypot(xx - x0, yy - y0)) / 0.003, 0, 1) * rng.uniform(0.4, 1))
    out[h:, h:, 3] = np.clip(blot * 0.6 + drips * 0.7, 0, 1) * np.clip((1 - r) / 0.1, 0, 1)
    out[h:, h:, :3] = (0.40, 0.37, 0.34)
    cv2.imwrite(os.path.join(TEX, "cracks.png"), np.dstack([u8(out[..., 2]), u8(out[..., 1]), u8(out[..., 0]), u8(out[..., 3])]))
    meta("cracks", ["decal_cracks__cracks_asphalt", "decal_cracks__cracks_concrete"])


GRATE = 0.80                                    # half the side of a tree grating, metres


def covers():
    """2 x 2: a round pierced cover, a square inset cover, a quarter of a tree grating, a hinged iron plate."""
    S, h = 2048, 1024
    col = np.full((S, S, 3), 0.1, np.float32)
    al = np.zeros((S, S), np.float32)
    nr = np.zeros((S, S, 3), np.float32)
    nr[..., 2] = 1
    rough, metal = np.full((S, S), 0.6, np.float32), np.zeros((S, S), np.float32)
    info = {}

    def put(k, name, c, a, n, r, m, size, round_):
        y, x = divmod(k, 2)
        s = (slice(y * h, (y + 1) * h), slice(x * h, (x + 1) * h))
        col[s], al[s], nr[s], rough[s], metal[s] = c, a, n, r, m
        info[name] = dict(uv=[x / 2, y / 2, (x + 1) / 2, (y + 1) / 2], size=size, round=round_)
    for k, (name, f, size) in enumerate((("round", "decal_manhole__ManholeCover005", 0.80), ("square", "decal_manhole__ManholeCover011", 0.90))):
        s = Set(f, h)
        o = op(f, h)
        c = s.albedo.copy()
        L = lum(c)[..., None]
        c = L + (c - L) * 0.45                                      # the lens's red spot goes with most of the colour
        c = c * np.array([1.02, 0.97, 0.92])
        c *= 0.60 if k == 0 else 0.72
        put(k, name, c, np.clip((o - 0.3) / 0.4, 0, 1), s.normal, np.clip(s.rough * 0.9, 0.2, 1), s.metal * 0.6, [size, size], k == 0)
    # tree grating: one quarter of it, its middle at the cell's upper left; slots in rings, a rim of earth round the stem
    yy, xx = np.mgrid[0:h, 0:h] / h
    n1, n2 = noise(h, 6, 31, 5), noise(h, 60, 32, 3)
    frame = np.minimum(np.minimum(xx, 1 - xx), np.minimum(yy, 1 - yy))
    gx, gy = (xx + 0.5 / h) * GRATE, (yy + 0.5 / h) * GRATE
    rr, th = np.hypot(gx, gy), np.arctan2(gy, gx)
    side = GRATE - np.maximum(gx, gy)
    solid = np.ones((h, h), np.float32)
    for r0, r1, n in ((0.375, 0.500, 9), (0.530, 0.655, 13), (0.685, 0.800, 16), (0.830, 0.940, 18)):
        u = th / (np.pi / 2) * n
        f = np.abs(u - np.floor(u) - 0.5) * (np.pi / 2 / n) * rr              # metres from the slot's middle line
        e = np.maximum(f - 0.011, np.maximum(r0 + 0.011 - rr, rr - r1 + 0.011))
        rd = np.hypot(np.maximum(f, 0), np.maximum(np.maximum(r0 + 0.011 - rr, rr - r1 + 0.011), 0)) - 0.011
        solid = np.minimum(solid, np.clip(np.minimum(np.maximum(e, 0) * 600, 1) if False else np.clip(rd * 500 + 0.5, 0, 1), 0, 1))
    solid = np.where(side < 0.055, 1.0, solid)
    lip = np.exp(-((side - 0.052) / 0.0035) ** 2) + np.exp(-(np.minimum(gx, gy) / 0.0035) ** 2)
    earth = np.clip((0.335 - rr + 0.02 * (n2 - 0.5)) * 220 + 0.5, 0, 1).astype(np.float32)
    ring = np.exp(-((rr - 0.350) / 0.014) ** 2)
    ht = ndi.gaussian_filter(solid, 2.0) + 0.35 * ring - 0.4 * np.clip(lip, 0, 1)
    iron = hex3("4a4441") * (0.65 + 0.7 * n1)[..., None]
    rst = hex3("6a4128") * (0.6 + 0.8 * n2)[..., None]
    q = np.clip((n1 * 0.6 + n2 * 0.5 - 0.64) / 0.2, 0, 1)[..., None] * 0.8
    c = iron * (1 - q) + rst * q
    c = c * (1 - 0.7 * np.clip(lip, 0, 1)[..., None])
    s3 = ndi.gaussian_filter(solid, 1.0)[..., None]
    c = c * s3 + hex3("2c241b") * 0.35 * (1 - s3)
    soil = Set("ground_leaf_litter__dry_decay_leaves", h)
    c = c * (1 - earth[..., None]) + soil.albedo * 0.8 * earth[..., None]
    nrm = normal_from_height(ht, 5.0) * (1 - earth[..., None]) + soil.normal * earth[..., None]
    put(2, "grate", c, np.ones((h, h)), nrm, np.clip(0.45 + 0.3 * n2 + 0.2 * q[..., 0] + 0.4 * earth, 0, 1), np.where((solid > 0.5) & (earth < 0.5), 0.35, 0.0), [GRATE, GRATE], False)
    # plate: diamond plate in a rim
    s = Set("metal_diamond_plate__DiamondPlate009", h // 2).norm_height().tileup(2)
    rim = frame < 0.045
    groove = np.abs(frame - 0.045) < 0.005
    ht = s.height * 0.6 + 0.4
    ht = np.where(rim, 0.8 + 0.1 * n2, ht)
    ht = np.where(groove, 0.0, ht)
    worn = np.clip(s.height * 1.2 - 0.2 + (n1 - 0.5), 0, 1)
    base = hex3("4b443f") * (0.7 + 0.6 * n1)[..., None]
    c = base * (1 - 0.55 * worn[..., None]) + hex3("7d7771") * 0.55 * worn[..., None]
    q = np.clip((n1 * 0.7 + n2 * 0.4 - 0.62) / 0.2, 0, 1)[..., None] * (1 - worn[..., None])
    c = c * (1 - q) + rst * q
    c[groove] *= 0.2
    n = s.normal.copy()
    e = normal_from_height(ndi.gaussian_filter(np.where(rim, 1.0, 0.6) - 0.6 * groove, 1.2), 4.0)
    n = np.where((frame < 0.06)[..., None], e, n)
    put(3, "plate", c, np.ones((h, h)), n, np.clip(0.42 + 0.35 * (1 - worn) + 0.2 * q[..., 0], 0, 1), np.clip(0.35 + 0.4 * worn, 0, 1) * (1 - q[..., 0]), [0.9, 0.9], False)
    cv2.imwrite(os.path.join(TEX, "p_covers_a.png"), np.dstack([u8(srgb(np.clip(col, 0, 1))), u8(al)])[..., [2, 1, 0, 3]])
    cv2.imwrite(os.path.join(TEX, "p_covers_n.png"), np.dstack([u8(nr[..., 0] * 0.5 + 0.5), u8(nr[..., 1] * 0.5 + 0.5), u8(rough), u8(metal)])[..., [2, 1, 0, 3]])
    json.dump(info, open(os.path.join(WORK, "geo", "covers.json"), "w"))
    meta("p_covers", ["decal_manhole__ManholeCover005", "decal_manhole__ManholeCover011", "metal_diamond_plate__DiamondPlate009"], prop=True)


def leaves_of(folder, stem, n, up, trim=0):
    """The n largest leaves of a scan, each as a premultiplied-free cell, stem end down. up: where the tip points in the scan."""
    a = cv2.imread(os.path.join(SRC, folder, stem + "_albedo_2k.jpg")).astype(np.float32)[..., ::-1] / 255
    o = cv2.imread(os.path.join(SRC, folder, stem + "_opacity_2k.jpg"), 0).astype(np.float32) / 255
    lab, m = ndi.label(ndi.binary_closing(o > 0.4, iterations=2))
    ar = ndi.sum(o > 0.4, lab, np.arange(1, m + 1))
    pick = [p + 1 for p in np.argsort(-ar)[:n]]
    out = []
    for p in pick:
        one = lab == p
        ys, xs = np.nonzero(one)
        y0, y1, x0, x1 = max(ys.min() - 8, 0), ys.max() + 9, max(xs.min() - 8, 0), xs.max() + 9
        if trim:                                                  # the stalk is thinner than the opening and goes
            cut = ndi.binary_dilation(ndi.binary_erosion(one[y0:y1, x0:x1], iterations=trim), iterations=trim + 3) & one[y0:y1, x0:x1]
            ys, xs = np.nonzero(cut)
            ys, xs = ys + y0, xs + x0
            full = np.zeros_like(one)
            full[y0:y1, x0:x1] = cut
            lab = np.where(one & ~full, 0, lab)
            y0, y1, x0, x1 = max(ys.min() - 8, 0), ys.max() + 9, max(xs.min() - 8, 0), xs.max() + 9
        solid = (lab[y0:y1, x0:x1] == p)
        idx = ndi.distance_transform_edt(~solid, return_distances=False, return_indices=True)
        c = a[y0:y1, x0:x1][idx[0], idx[1]]
        al = o[y0:y1, x0:x1] * solid
        im = np.dstack([c, al])
        k = {"up": 0, "right": 1, "down": 2, "left": 3}[up]
        im = np.rot90(im, k).copy()                                # tip upwards
        out.append(im)
    return out


def ivy():
    """4 x 4 cells, tips down (as they hang): two rows of ivy, two of creeper."""
    C = 256
    out = np.zeros((4 * C, 4 * C, 4), np.float32)
    cells = []
    a = leaves_of("leaf_ivy__LeafSet017", "LeafSet017", 6, "up")
    b = leaves_of("leaf_ivy__LeafSet029", "LeafSet029", 9, "right")
    cells += [(x, (0.80, 0.86, 0.72)) for x in a[:5]] + [(x, (0.45, 0.52, 0.40)) for x in b[:3]]
    r = leaves_of("leaf_atlas_autumn__LeafSet028", "LeafSet028", 16, "right", 7)
    # the red and dark ones of the maple scan stand in for creeper; green ones are left out
    score = []
    for x in r:
        w = x[..., 3] > 0.5
        m = x[..., :3][w].mean(0)
        score.append((m[0] - m[1]) / max(m.sum(), 1e-3))
    r = [r[i] for i in np.argsort(score)[::-1]]
    d = leaves_of("leaf_atlas_autumn__LeafSet027", "LeafSet027", 9, "up", 9)
    cells += [(x, (1.0, 0.80, 0.75)) for x in r[:6]] + [(x, (0.85, 0.75, 0.7)) for x in d[1:3]]
    for k, (im, t) in enumerate(cells[:16]):
        h, w = im.shape[:2]
        s = (C - 14) / max(h, w)
        sz = (max(1, int(w * s)), max(1, int(h * s)))
        q = cv2.resize(im, sz, interpolation=cv2.INTER_AREA if s < 1 else cv2.INTER_CUBIC)
        q = q[::-1]                                               # tip down
        y, x = divmod(k, 4)
        yy, xx = y * C + (C - sz[1]) // 2, x * C + (C - sz[0]) // 2
        cell = np.zeros((C, C, 4), np.float32)
        oy, ox = (C - sz[1]) // 2, (C - sz[0]) // 2
        cell[oy:oy + sz[1], ox:ox + sz[0]] = q
        w_ = cell[..., 3] > 0.35
        idx = ndi.distance_transform_edt(~w_, return_distances=False, return_indices=True)
        cell[..., :3] = cell[idx[0], idx[1], :3]
        c = lin(np.clip(cell[..., :3], 0, 1)) * np.array(t)
        if k >= 8:
            # pull towards crimson, keep the veins' light and dark
            L = lum(c)[..., None]
            red = np.array([0.36, 0.045, 0.020]) * (L / max(float(L[w_].mean()), 1e-3)) ** 0.8
            c = c * 0.45 + red * 0.55
        cell[..., :3] = srgb(np.clip(c, 0, 1))
        out[y * C:(y + 1) * C, x * C:(x + 1) * C] = cell
    cv2.imwrite(os.path.join(TEX, "ivy.png"), u8(out)[..., [2, 1, 0, 3]])
    bg = np.full(out.shape[:2] + (3,), 0.5, np.float32)
    cv2.imwrite(os.path.join(WORK, "look", "ivy.jpg"), u8(bg * (1 - out[..., 3:]) + out[..., :3] * out[..., 3:])[..., ::-1])
    meta("ivy", ["leaf_ivy__LeafSet017", "leaf_ivy__LeafSet029", "leaf_atlas_autumn__LeafSet028", "leaf_atlas_autumn__LeafSet027"], cutout=True, cut=0.42)


def sets():
    tx.simple("moss", "moss__Moss002", 1024, "5a5a34", tile=0.55, sat=0.8, flat=0.6)
    tx.simple("tread", "metal_diamond_plate__DiamondPlate009", 1024, "6a625b", tile=0.5, sat=0.6, metal=True)
    tx.simple("verdigris", "metal_verdigris__Metal058B", 1024, "5f7a68", tile=1.2, sat=0.8, metal=False)
    tx.simple("corrugated", "metal_corrugated__worn_corrugated_iron", 2048, "77716a", tile=2.0, sat=0.8, metal=False)


JOBS = dict(stains=stains, cracks=cracks, covers=covers, ivy=ivy, sets=sets)
if __name__ == "__main__":
    for k in sys.argv[1:] or list(JOBS):
        JOBS[k]()
