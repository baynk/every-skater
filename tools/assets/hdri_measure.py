#!/usr/bin/env python3
"""Measure sun position and lighting balance of equirectangular HDRIs.

usage: hdri_measure.py OUT.json FILE.hdr...
Per file: peak luminance, sun elevation/azimuth (deg), sun disc irradiance vs sky irradiance on a horizontal
plane and on a plane facing the sun, sun and sky colour (linear RGB normalised to G), correlated colour temperature.
Azimuth is measured clockwise (seen from above) from the image's left edge = -Z in Godot's PanoramaSky
(sky.glsl: u = atan(x, -z) / 2pi), so Godot sun direction = (sin a cos e, sin e, -cos a cos e) and a
DirectionalLight3D shining from it has rotation_degrees = (-e, 180 - a, 0).
"""
import json, os, sys
import numpy as np
os.environ["OPENCV_IO_ENABLE_OPENEXR"] = "1"
import cv2


def cct(rgb):
    M = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
    X, Y, Z = M @ rgb
    x, y = X / (X + Y + Z), Y / (X + Y + Z)
    n = (x - 0.3320) / (0.1858 - y)
    return float(449 * n**3 + 3525 * n**2 + 6823.3 * n + 5520.33)


def measure(p):
    im = cv2.imread(p, cv2.IMREAD_ANYDEPTH | cv2.IMREAD_COLOR)[..., ::-1].astype(np.float64)
    H, W = im.shape[:2]
    if W > 2048:
        k = W // 2048
        pk_full = float((im @ [0.2126, 0.7152, 0.0722]).max())
        im = im.reshape(H // k, k, W // k, k, 3).mean((1, 3)); H, W = im.shape[:2]
    else:
        pk_full = float((im @ [0.2126, 0.7152, 0.0722]).max())
    L = im @ [0.2126, 0.7152, 0.0722]
    th = (np.arange(H) + .5) / H * np.pi          # 0 = zenith
    ph = (np.arange(W) + .5) / W * 2 * np.pi      # from left edge
    el = np.pi / 2 - th
    dom = np.sin(th)[:, None] * (np.pi / H) * (2 * np.pi / W)
    ce = np.cos(el)[:, None]
    X = np.sin(ph)[None] * ce; Y = np.repeat(np.sin(el)[:, None], W, 1); Z = -np.cos(ph)[None] * ce
    up = Y > 0
    # sun: luminance-weighted centroid of the brightest compact blob near the peak
    Lb = cv2.GaussianBlur(L, (0, 0), W / 1024 * 1.2)
    iy, ix = np.unravel_index(np.argmax(np.where(Y > -0.02, Lb, 0)), L.shape)
    d0 = np.array([X[iy, ix], Y[iy, ix], Z[iy, ix]])
    cosang = X * d0[0] + Y * d0[1] + Z * d0[2]
    near = cosang > np.cos(np.radians(3.0))
    w = L * dom * near * (L > 0.25 * L[iy, ix])
    v = np.array([(X * w).sum(), (Y * w).sum(), (Z * w).sum()]); v /= np.linalg.norm(v)
    e = np.degrees(np.arcsin(v[1])); a = np.degrees(np.arctan2(v[0], -v[2])) % 360
    cosang = X * v[0] + Y * v[1] + Z * v[2]
    disc = cosang > np.cos(np.radians(2.5))
    ring = (cosang > np.cos(np.radians(7))) & (cosang < np.cos(np.radians(4)))
    bg = (im * ring[..., None] * dom[..., None]).sum((0, 1)) / (dom * ring).sum()
    Esun = ((im - bg).clip(0) * disc[..., None] * dom[..., None]).sum((0, 1))     # normal irradiance from the disc
    sky = up & ~disc
    Esky_h = (im * (sky * Y)[..., None] * dom[..., None]).sum((0, 1))
    skycol = (im * sky[..., None] * dom[..., None]).sum((0, 1)) / (dom * sky).sum()
    zen = (im * (Y > np.sin(np.radians(50)))[..., None] * dom[..., None]).sum((0, 1)) / (dom * (Y > np.sin(np.radians(50)))).sum()
    lum = np.array([0.2126, 0.7152, 0.0722])
    s = float(Esun @ lum); sk = float(Esky_h @ lum)
    f1 = lambda c: [round(float(x), 3) for x in c / c[1]]
    return dict(file=os.path.basename(p), size=[W, H], peak=round(pk_full, 1), sun_elev=round(float(e), 1), sun_az=round(float(a), 1),
                E_sun_normal=round(s, 3), E_sky_horizontal=round(sk, 3), sun_to_sky_normal=round(s / sk, 2),
                sun_rgb=f1(Esun) if s > 1e-6 else None, sun_cct=round(cct(Esun)) if s > 1e-6 else None,
                sky_rgb=f1(skycol), zenith_rgb=f1(zen), zenith_cct=round(cct(zen)), mean_sky_lum=round(float(skycol @ lum), 4),
                godot_light_rot=[round(-float(e), 1), round((180 - float(a) + 180) % 360 - 180, 1), 0])


if __name__ == "__main__":
    out, files = sys.argv[1], sys.argv[2:]
    R = []
    for f in files:
        try:
            r = measure(f); R.append(r)
            print("%-40s el %5.1f az %5.1f peak %9.1f Esun %7.2f Esky %6.2f ratio %6.2f sunRGB %s cct %s zen %s" % (
                r["file"][:40], r["sun_elev"], r["sun_az"], r["peak"], r["E_sun_normal"], r["E_sky_horizontal"], r["sun_to_sky_normal"], r["sun_rgb"], r["sun_cct"], r["zenith_rgb"]), flush=True)
        except Exception as ex:
            print("FAIL", f, ex)
    json.dump(R, open(out, "w"), indent=1)
