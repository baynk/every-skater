"""Sky panorama for the game and for the bakes: clouds from one photograph, the far hills from another, our sun's azimuth and
elevation, the sun disc taken out.

Mapping as in Godot's sky(): direction (sin a cos e, sin e, -cos a cos e), u = a / 360, v = 0.5 - e / 180.
"""
import json
import os
import sys

import numpy as np
from scipy import ndimage as ndi

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from world import LEVEL, ROOT, WORK


def hdri(name):
    """Poly Haven (CC0). The 8K copy is fetched once from https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/8k/<name>_8k.hdr"""
    for d in (WORK, os.path.join(ROOT, "work", "art")):                  # a rehearsal in another work folder has no copy of its own
        p = os.path.join(d, "hdri8k", name, name + "_8k.hdr")
        if os.path.exists(p):
            return p
    return os.path.join(ROOT, "assets_src", "hdri", name, name + "_4k.hdr")


SKY = dict(name="table_mountain_1_puresky", az=229.5, el=12.8, gain=np.array([1.00, 0.93, 0.90], np.float32) * 1.80)
LAND = dict(name="autumn_hill_view", az=216.1, el=14.3)
LAND_TINT = np.array([1.17, 1.00, 0.80], np.float32)
LAND_GAIN = 1.30
STRIP = (-4.0, 41.0)                # this band is stored again at twice the resolution


def load_hdr(path):
    import cv2
    im = cv2.imread(path, cv2.IMREAD_UNCHANGED)
    return im[..., ::-1].astype(np.float32)


def sample(im, u, v):
    h, w = im.shape[:2]
    x = (u % 1.0) * w - 0.5
    y = np.clip(v * h - 0.5, 0, h - 1.001)
    x0 = np.floor(x).astype(int); y0 = np.floor(y).astype(int)
    fx = (x - x0)[..., None].astype(np.float32); fy = (y - y0)[..., None].astype(np.float32)
    x1 = (x0 + 1) % w; x0 = x0 % w; y1 = np.minimum(y0 + 1, h - 1)
    return (im[y0, x0] * (1 - fx) + im[y0, x1] * fx) * (1 - fy) + (im[y1, x0] * (1 - fx) + im[y1, x1] * fx) * fy


sm = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))


def shape(im, az, el, mid=0.90, fine=0.50):
    """Clouds away from the sun with more body: what is between 1.2 and 9 degrees wide and what is smaller stands out more, in light only (the hue stays),
    nothing near the sun or overhead changes, nor how much light comes from any part of the sky."""
    import cv2
    h, w = im.shape[:2]
    f = max(1, w // 2048)
    s = cv2.resize(im, (w // f, h // f), interpolation=cv2.INTER_AREA)
    k = s.shape[1] / 360.0
    L = np.log(np.maximum(s @ np.array([0.3, 0.5, 0.2], np.float32), 1e-4))
    pad = int(27 * k)
    P = np.concatenate([L[:, -pad:], L, L[:, :pad]], 1)
    b9, b1, b0 = (cv2.GaussianBlur(P, (0, 0), d * k)[:, pad:-pad] for d in (9.0, 1.2, 0.35))
    A, E = np.meshgrid((np.arange(s.shape[1]) + 0.5) * 360.0 / s.shape[1], 90 - (np.arange(s.shape[0]) + 0.5) * 180.0 / s.shape[0])
    a, e, sa, se = np.radians(A), np.radians(E), np.radians(az), np.radians(el)
    ang = np.degrees(np.arccos(np.clip(np.cos(e) * np.cos(se) * np.cos(a - sa) + np.sin(e) * np.sin(se), -1, 1)))
    k_ = sm((ang - 30.0) / 35.0) * sm((62.0 - E) / 30.0)
    d = ((b1 - b9) * mid + (b0 - b1) * fine) * k_
    d = np.clip(d, -0.7, 0.55)
    g = np.exp(d)
    # as much light as before from every patch of it
    pg = np.concatenate([(np.exp(L) * g)[:, -pad:], np.exp(L) * g, (np.exp(L) * g)[:, :pad]], 1)
    pl = np.concatenate([np.exp(L)[:, -pad:], np.exp(L), np.exp(L)[:, :pad]], 1)
    g *= (cv2.GaussianBlur(pl, (0, 0), 12 * k) / cv2.GaussianBlur(pg, (0, 0), 12 * k))[:, pad:-pad]
    return im * cv2.resize(g.astype(np.float32), (w, h), interpolation=cv2.INTER_LINEAR)[..., None]


def skyline(im, top=15.0, bottom=-1.5):
    """Row of the land's upper edge in every column of a panorama: the strongest fall of brightness, followed smoothly round."""
    h, w = im.shape[:2]
    r0, r1 = int(h * (0.5 - top / 180)), int(h * (0.5 - bottom / 180))
    L = np.log(np.maximum(im[r0:r1] @ np.array([0.2, 0.4, 0.4], np.float32), 1e-4))
    f = max(1, w // 4096)
    L = L.reshape(L.shape[0], w // f, f).mean(2)
    k = max(2, h // 1400)
    above = ndi.uniform_filter1d(L, 3 * k, axis=0, origin=k)
    below = ndi.uniform_filter1d(L, 3 * k, axis=0, origin=-k)
    g = ndi.uniform_filter1d(above - below, 3, axis=1, mode="wrap")
    # the land below is dark against the plain sky well above it
    ref = np.median(L[: max(4, L.shape[0] // 12)], axis=0)
    ref = ndi.gaussian_filter1d(ref, 40, mode="wrap")
    dark = np.clip(ref[None] - below, 0, 1.6)
    cost = -(np.clip(g, 0, 1.2) * 1.6 + 0.35 * dark * (g > 0.10))
    H, W = cost.shape
    # dynamic programming round the panorama, twice, so the seam closes
    c2 = np.concatenate([cost, cost], 1)
    best = np.zeros_like(c2)
    back = np.zeros(c2.shape, np.int16)
    best[:, 0] = c2[:, 0]
    step = 5
    pen = 0.02
    for x in range(1, 2 * W):
        prev = best[:, x - 1]
        m, a = prev.copy(), np.zeros(H, np.int16)
        for d in range(1, step + 1):
            for s in (-d, d):
                sh = np.full(H, np.inf, np.float32)
                if s > 0:
                    sh[:-s] = prev[s:] + pen * d
                else:
                    sh[-s:] = prev[:s] + pen * d
                b = sh < m
                m = np.where(b, sh, m)
                a = np.where(b, s, a)
        best[:, x] = m + c2[:, x]
        back[:, x] = a
    row = np.zeros(2 * W, int)
    row[-1] = int(np.argmin(best[:, -1]))
    for x in range(2 * W - 1, 0, -1):
        row[x - 1] = row[x] + back[row[x], x]
    row = row[W // 2: W // 2 + W]
    row = np.roll(row, W // 2)
    return np.repeat(row, f) + r0


def land_matte(im):
    """Cover of the land (0..1) for every pixel, and the land's colour carried past its edge so no sky fringe is left."""
    h, w = im.shape[:2]
    top = ndi.median_filter(skyline(im), 5, mode="wrap")
    y = np.arange(h)[:, None]
    deg = h / 180.0
    ref = np.zeros((w, 3), np.float32)
    for k in range(3):                                            # plain sky a degree above the edge
        ref[:, k] = im[np.clip(top - int(1.2 * deg), 0, h - 1), np.arange(w), k]
    ref = ndi.gaussian_filter1d(ndi.median_filter(ref, (41, 1), mode="wrap"), 20, axis=0, mode="wrap")
    lref = np.maximum(ref @ np.array([0.2, 0.4, 0.4]), 1e-4)
    L = im @ np.array([0.2, 0.4, 0.4], np.float32)
    ratio = L / lref[None]
    near = np.clip(1 - np.abs(y - top[None]) / (0.42 * deg), 0, 1)
    body = (y > top[None]).astype(np.float32)
    inner = np.clip((y - top[None]) / (0.30 * deg), 0, 1)          # well below the edge it is land whatever its brightness
    soft = sm((0.76 - ratio) / 0.30)
    cover = np.where(near > 0, np.maximum(np.where(y > top[None] - 0.42 * deg, soft, 0), inner), body)
    cover = ndi.gaussian_filter(cover.astype(np.float32), 0.6, mode="nearest")
    # colour: where cover is partial take the land just below
    d = int(0.22 * deg)
    below = np.minimum(np.roll(im, -d, axis=0), np.roll(im, -d // 2, axis=0))
    k = (sm((cover - 0.5) / 0.5) * sm((y - top[None]) / (0.16 * deg)))[..., None].astype(np.float32)
    col = im * k + np.minimum(below, im) * (1 - k)
    return cover, col


def warp_sky(el):
    from scipy.interpolate import PchipInterpolator
    e0 = SKY["el"]
    return PchipInterpolator([-90, 0, el, el * 1.9, 90], [-90, 0, e0, e0 + (el * 1.9 - el) * 1.02, 90])


def grid(w, h, e0=-90.0, e1=90.0):
    e = e1 - (np.arange(h) + 0.5) * (e1 - e0) / h
    a = (np.arange(w) + 0.5) * 360.0 / w
    return a, e


class Source:
    def __init__(self, az, el):
        self.az, self.el = az, el
        self.sky = shape(load_hdr(hdri(SKY["name"])), SKY["az"], SKY["el"])
        land = load_hdr(hdri(LAND["name"]))
        self.cover, self.land = land_matte(land)


def open_up(out, a, e, az, el):
    """The half away from the sun was a grey lid: its thin dark veils open to the deep blue that is behind them, its clouds stand out a little more. What is bright
    stays, and so do the sun's side and the land."""
    import cv2
    A, EE = np.meshgrid(np.radians(a), np.radians(e))
    d = np.stack([np.sin(A) * np.cos(EE), np.sin(EE), -np.cos(A) * np.cos(EE)], -1).astype(np.float32)
    sa, se = np.radians(az), np.radians(el)
    sd = np.array([np.sin(sa) * np.cos(se), np.sin(se), -np.cos(sa) * np.cos(se)])
    ang = np.degrees(np.arccos(np.clip(d @ sd, -1, 1)))
    deg = np.degrees(EE)
    away = sm((ang - 45.0) / 40.0) * sm((deg - 5.0) / 8.0)
    L = out @ np.array([0.3, 0.5, 0.2], np.float32)
    k = out.shape[1] / 360.0
    pad = int(40 * k)
    wide = cv2.GaussianBlur(np.concatenate([L[:, -pad:], L, L[:, :pad]], 1), (0, 0), 14 * k)[:, pad:-pad]
    rel = L / np.maximum(wide, 1e-3)
    thin = sm((1.02 - rel) / 0.36) * away                               # what is darker than what lies round it: veil, or the gap between
    blue = np.array([0.70, 0.88, 1.12], np.float32)                     # the sky's own colour through it
    y = L[..., None]
    q = out * blue
    q = q * (y / np.maximum(q @ np.array([0.3, 0.5, 0.2], np.float32), 1e-4)[..., None]) * 0.92
    out = out * (1 - thin[..., None]) + q * thin[..., None]
    lit = sm((rel - 1.0) / 0.5) * away
    return (out * (1 + 0.16 * lit)[..., None]).astype(np.float32)


def render(S, a, e):
    """The panorama on a grid of azimuths and elevations."""
    az, el = S.az, S.el
    # the sky is drawn up towards our higher sun only on the sun's side; elsewhere the clouds keep their shapes
    AA, E0 = np.meshgrid(a, e)
    side = sm((120.0 - np.abs((AA - az + 180) % 360 - 180)) / 70.0)
    E = np.maximum(warp_sky(el)(e)[:, None] * side + (E0 * 0.96) * (1 - side), 0.25)
    out = sample(S.sky, (AA - az + SKY["az"]) / 360.0, 0.5 - E / 180.0) * SKY["gain"]
    A, EE = np.meshgrid(np.radians(a), np.radians(e))
    d = np.stack([np.sin(A) * np.cos(EE), np.sin(EE), -np.cos(A) * np.cos(EE)], -1)
    sa, se = np.radians(az), np.radians(el)
    sd = np.array([np.sin(sa) * np.cos(se), np.sin(se), -np.cos(sa) * np.cos(se)])
    ang = np.degrees(np.arccos(np.clip(d @ sd, -1, 1)))
    if (ang < 9).any():
        ring = out[(ang > 8.0) & (ang < 10.5)]
        med = np.median(ring, axis=0) if len(ring) else np.median(out, axis=(0, 1))
        cap = med * (1.0 + 1.5 * np.exp(-(ang / 3.2) ** 2))[..., None]
        k = sm((11.0 - ang) / 5.0)[..., None]
        out = out * (1 - k) + np.minimum(out, cap) * k
    # a warm breath round the sun and low down on its side; the shadow side stays blue
    glow = np.exp(-(ang / 38.0) ** 2)[..., None] * np.exp(-np.clip(e, 0, 90) / 40.0)[:, None, None]
    out = out * (1 + glow * (np.array([1.16, 1.0, 0.80], np.float32) - 1))
    low = np.exp(-np.clip(e, 0, 90) / 7.0)[:, None, None] * (0.35 + 0.65 * sm((150 - ang) / 110.0))[..., None]
    L = (out @ np.array([0.3, 0.5, 0.2], np.float32))[..., None]
    haze = L * np.array([1.10, 1.0, 0.86], np.float32)
    out = out * (1 - 0.45 * low) + haze * 0.45 * low
    # clouds take the warm light, the blue between them stays clean
    s_ = (out[..., 2] - out[..., 0]) / np.maximum(out[..., 2] + out[..., 0], 1e-4)
    c = (1 - sm((s_ - 0.05) / 0.22))[..., None] * (0.55 + 0.45 * sm((150 - ang) / 120.0))[..., None] * sm((70 - e) / 40.0)[:, None, None]
    out = out * (1 + c * (np.array([1.10, 1.0, 0.87], np.float32) - 1))
    out = np.minimum(out, np.percentile(out[EE > 0], 99.9) * 1.4)
    out = open_up(out, a, e, az, el)
    # land
    AL, EL = np.meshgrid(a, e)
    u, v = (AL - az + LAND["az"]) / 360.0, 0.5 - EL / 180.0
    cov = sample(S.cover[..., None], u, v)[..., 0]
    cov = np.where(e[:, None] < -1.2, 1.0, cov)
    land = sample(S.land, u, np.minimum(v, 0.5 + 4.6 / 180.0))
    l = (land @ np.array([0.3, 0.5, 0.2], np.float32))[..., None]
    land = l + (land - l) * 1.15
    land = np.clip(land, 0.004, None)
    piv = 0.16
    land = piv * (land / piv) ** 1.12 * LAND_TINT * LAND_GAIN
    # distance: the air between, gold towards the sun and grey-blue away from it
    horizon = np.median(out[(e > 1.0) & (e < 6.0)], axis=0) if ((e > 1.0) & (e < 6.0)).any() else np.array([0.4, 0.42, 0.45])
    air = np.exp(-(ang / 46.0) ** 2)[..., None]
    veil = np.array([0.62, 0.50, 0.36], np.float32) * air + np.array([0.20, 0.23, 0.28], np.float32) * (1 - air)
    amt = (0.06 + 0.16 * sm((e - 1.0) / 7.0))[:, None, None] + 0.14 * air
    land = land * (1 - amt) + veil * amt
    # the meadow in front of the camera is not ours: below the horizon the woods go on and sink into shade
    under = sm((-e - 1.6) / 2.6)[:, None, None]
    woods = np.array([0.085, 0.068, 0.045], np.float32) * (0.7 + 0.9 * air)
    land = land * (1 - under) + woods * under
    out = out * (1 - cov[..., None]) + land * cov[..., None]
    return out.astype(np.float32), sd


def build(w=4096):
    sun = json.load(open(os.path.join(LEVEL, "meta.json")))["sun"]
    az, el = sun["azimuth"], sun["elevation"]
    S = Source(az, el)
    a, e = grid(w, w // 2)
    out, sd = render(S, a, e)
    sw = w * 2
    a2, e2 = grid(sw, int(round(sw * (STRIP[1] - STRIP[0]) / 360)) // 4 * 4, *STRIP)
    strip, _ = render(S, a2, e2)
    return out, strip, dict(azimuth=az, elevation=el, dir=sd.tolist())


def irradiance_up(im):
    h, w = im.shape[:2]
    e = np.pi / 2 - (np.arange(h) + 0.5) * np.pi / h
    wt = (np.clip(np.sin(e), 0, None) * np.cos(e) * (np.pi / h) * (2 * np.pi / w))[:, None, None]
    return (im * wt).sum((0, 1))


def show(x, k=0.75):
    """Rough filmic view for looking at."""
    v = x * k
    v = np.clip(v * (2.51 * v + 0.03) / (v * (2.43 * v + 0.59) + 0.14), 0, 1)
    return (v ** (1 / 2.2) * 255).astype(np.uint8)


if __name__ == "__main__":
    out, strip, info = build()
    d = os.path.join(WORK, "sky")
    os.makedirs(d, exist_ok=True)
    np.save(os.path.join(d, "sky.npy"), out)
    np.save(os.path.join(d, "strip.npy"), strip)
    e = irradiance_up(out)
    info["E_up"] = e.tolist()
    json.dump(info, open(os.path.join(d, "sky.json"), "w"))
    from PIL import Image
    Image.fromarray(show(out[:1150:2, ::2])).save(os.path.join(d, "sky.jpg"), quality=90)
    q = strip.shape[1] // 4
    Image.fromarray(show(np.vstack([strip[520:, i * q:(i + 1) * q] for i in range(4)]))).save(os.path.join(d, "strip.jpg"), quality=90)
    print("irradiance on level ground", e, "/pi", e / np.pi, "max", out.max())
