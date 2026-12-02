#!/usr/bin/env python3
"""Textures of the skateboard: grip, underside, ply edge, wheel, metal. All drawn here, nothing borrowed.
usage: .venv/bin/python tools/board/textures.py OUTDIR"""
import sys, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

out = sys.argv[1]
os.makedirs(out, exist_ok=True)
rng = np.random.default_rng(11)
W, H = 2048, 512          # along the board, across it (0.815 m x 0.206 m)
PX = W / 0.815


def noise(h, w, cell, seed):
    r = np.random.default_rng(seed)
    gh, gw = int(np.ceil(h / cell)) + 2, int(np.ceil(w / cell)) + 2
    g = r.random((gh, gw)).astype(np.float32)
    im = Image.fromarray((g * 255).astype(np.uint8)).resize((gw * cell, gh * cell), Image.BICUBIC)
    return np.asarray(im, dtype=np.float32)[:h, :w] / 255.0


def fbm(h, w, cell, seed, octaves=4):
    v = np.zeros((h, w), np.float32)
    a, s = 0.5, 0.0
    for o in range(octaves):
        v += a * noise(h, w, max(2, cell >> o), seed + o * 17)
        s += a
        a *= 0.5
    return v / s


def aniso(h, w, cx, cy, seed):
    """Noise stretched along x (cx) and y (cy)."""
    n = noise(max(4, h * 4 // cy), max(4, w * 4 // cx), 4, seed)
    return np.asarray(Image.fromarray((n * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC), dtype=np.float32) / 255.0


def save(a, name, mode="RGB"):
    Image.fromarray(np.clip(a * 255.0 + 0.5, 0, 255).astype(np.uint8), mode).save(os.path.join(out, name))


yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
z = xx / W * 0.815 - 0.4075          # along: - is the nose
x = yy / H * 0.206 - 0.103


def sstep(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ---- wood -----------------------------------------------------------------------------------
def maple(seed):
    g = aniso(H, W, 1200, 9, seed) * 0.6 + aniso(H, W, 500, 4, seed + 1) * 0.4
    f = aniso(H, W, 40, 3, seed + 2)
    base = np.array([0.79, 0.64, 0.45])
    d = (g - 0.5) * 0.16 + (f - 0.5) * 0.07
    return base[None, None, :] * (1 + d[..., None])


# ---- grip -----------------------------------------------------------------------------------
grit = rng.random((H, W)).astype(np.float32)
grit = 0.55 * grit + 0.45 * np.asarray(Image.fromarray((grit * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8)), dtype=np.float32) / 255
base = 0.145 + (grit - 0.5) * 0.10
col = np.repeat(base[..., None], 3, 2)
cloud = fbm(H, W, 128, 5)
dust = np.zeros((H, W), np.float32)
for cz, cx, sz, sx, k in [(-0.185, 0.0, 0.055, 0.085, 0.75), (-0.145, 0.02, 0.05, 0.07, 0.45), (0.285, 0.0, 0.05, 0.075, 0.9), (0.20, -0.01, 0.06, 0.08, 0.4), (-0.31, 0.0, 0.05, 0.06, 0.35)]:
    dust += k * np.exp(-(((z - cz) / sz) ** 2 + ((x - cx) / sx) ** 2))
dust = np.clip(dust * (0.35 + 1.1 * cloud), 0, 1)
streak = aniso(H, W, 30, 160, 41)
dust *= 0.7 + 0.6 * streak
dustc = np.array([0.50, 0.46, 0.41])
col = col * (1 - 0.62 * dust[..., None]) + dustc * (0.62 * dust[..., None]) * (0.75 + 0.5 * grit[..., None])
# rubber of shoe soles, black shine where feet turn
for cz, cx in [(-0.19, 0.03), (0.275, -0.02)]:
    m = np.exp(-(((z - cz) / 0.03) ** 2 + ((x - cx) / 0.05) ** 2)) * sstep(0.55, 0.8, fbm(H, W, 64, 77))
    col *= (1 - 0.5 * m)[..., None]
# the edge of the sheet is filed: worn grey, wood showing
edge = np.minimum(yy, H - 1 - yy) / PX
fil = sstep(0.0045, 0.0015, edge + (fbm(H, W, 24, 9) - 0.5) * 0.004)
wd = maple(3)
col = col * (1 - fil[..., None]) + (wd * 0.75 + 0.05) * fil[..., None]
# a cut across behind the front bolts, so the nose can be told from the tail
cut = sstep(0.0026, 0.0018, np.abs(z + 0.128 + 0.00 * x))
col = col * (1 - cut[..., None]) + wd * cut[..., None]
save(col, "grip.png")
rough = np.clip(0.93 - 0.14 * dust + (grit - 0.5) * 0.1 - 0.15 * fil, 0.4, 1)
hgt = grit * 0.7 + cloud * 0.3
gy, gx = np.gradient(hgt)
nrm = np.dstack([-gx * 2.2, -gy * 2.2, np.ones_like(gx)])
nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
save(nrm * 0.5 + 0.5, "grip_n.png")
save(np.dstack([np.ones_like(rough), rough, np.zeros_like(rough)]), "grip_orm.png")

# ---- underside --------------------------------------------------------------------------------
S = 2
im = Image.new("RGB", (W * S, H * S), (0, 0, 0))
d = ImageDraw.Draw(im)
green, cream, rust, ink = (38, 84, 74), (226, 214, 188), (176, 78, 44), (24, 30, 32)
d.rectangle([0, 0, W * S, H * S], fill=cream)
# weir lines: water going over steps, read from the side
n = 15
for k in range(n):
    y0 = int((k + 0.5) / n * H * S)
    pts = []
    for i in range(0, W * S + 8, 8):
        u = i / (W * S)
        s = 0.0
        for c, a in [(0.18, 0.9), (0.40, 1.2), (0.63, 1.0), (0.84, 0.8)]:
            s += a * np.tanh((u - c) * 34)
        pts.append((i, y0 + s * H * S * 0.030 - 0.0 * u))
    d.line(pts, fill=green, width=int(H * S / n * 0.56), joint="curve")
d.rectangle([int(0.452 * W * S), 0, int(0.548 * W * S), H * S], fill=green)
d.ellipse([int(W * S * 0.5 - H * S * 0.23), int(H * S * 0.27), int(W * S * 0.5 + H * S * 0.23), int(H * S * 0.73)], fill=rust)
d.ellipse([int(W * S * 0.5 - H * S * 0.15), int(H * S * 0.35), int(W * S * 0.5 + H * S * 0.15), int(H * S * 0.65)], fill=cream)
d.rectangle([int(W * S * 0.5 - H * S * 0.02), int(H * S * 0.25), int(W * S * 0.5 + H * S * 0.02), int(H * S * 0.75)], fill=rust)
gfx = np.asarray(im.resize((W, H), Image.LANCZOS), dtype=np.float32) / 255.0
gfx = gfx * (0.94 + 0.10 * fbm(H, W, 8, 21)[..., None])
wd2 = maple(8)
wear = np.zeros((H, W), np.float32)
# rails and ledges have been crossed under the middle: scrapes run across the board
bandz = np.exp(-((z / 0.115) ** 4))
cross = aniso(H, W, 5, 420, 51)
cross2 = aniso(H, W, 3, 170, 52)
patch = fbm(H, W, 150, 57)
wear += bandz * sstep(0.50, 0.74, cross * 0.45 + cross2 * 0.40 + 0.34 * (patch - 0.42) + 0.12 * np.exp(-((z / 0.05) ** 2)))
# noses and tails dragged along: scrapes run along it there and on the ends
for s in (-1, 1):
    e = sstep(0.30, 0.40, s * z)
    lng = aniso(H, W, 300, 5, 60 + s)
    wear += e * sstep(0.42, 0.66, lng + 0.25 * e)
    sl = np.exp(-(((s * z - 0.295) / 0.028) ** 2))
    wear += sl * sstep(0.5, 0.75, aniso(H, W, 6, 500, 64 + s) + 0.12) * 0.9
ends = np.minimum(np.minimum(yy, H - 1 - yy) / PX, 1)
wear += sstep(0.006, 0.001, ends + (fbm(H, W, 32, 33) - 0.5) * 0.008)
fine = aniso(H, W, 60, 2, 71)
wear = np.clip(wear * (0.75 + 0.5 * fine), 0, 1)
col = gfx * (1 - wear[..., None]) + wd2 * (0.86 + 0.2 * cross2[..., None]) * wear[..., None]
deep = np.clip(wear - 0.8, 0, 1) * 5 * sstep(0.6, 0.8, cross2)
col *= (1 - 0.32 * deep)[..., None]
dirt = fbm(H, W, 96, 90)
col *= (0.82 + 0.26 * dirt)[..., None]
save(col, "under.png")
rough = np.clip(0.36 + 0.34 * wear + 0.12 * dirt, 0, 1)
save(np.dstack([np.ones_like(rough), rough, np.zeros_like(rough)]), "under_orm.png")

# ---- ply edge: seven veneers -----------------------------------------------------------------
PH, PW = 64, 1024
lay = [(0.74, 0.58, 0.40), (0.80, 0.66, 0.48), (0.62, 0.30, 0.20), (0.79, 0.64, 0.46), (0.75, 0.60, 0.42), (0.28, 0.42, 0.38), (0.77, 0.62, 0.44)]
ply = np.zeros((PH, PW, 3), np.float32)
for i in range(PH):
    k = min(6, int(i / PH * 7))
    f = (i / PH * 7) % 1
    ply[i] = np.array(lay[k]) * (0.72 if f < 0.10 else 1.0)
ply *= (0.80 + 0.30 * aniso(PH, PW, 60, 8, 101))[..., None]
ch = sstep(0.62, 0.8, fbm(PH, PW, 32, 103))
ply = ply * (1 - 0.35 * ch[..., None]) + np.array([0.30, 0.26, 0.22]) * 0.35 * ch[..., None]
save(ply, "ply.png")

# ---- wheel: side (u 0..0.5 as a disc) and tread ------------------------------------------------
N = 512
wy, wx = np.mgrid[0:N, 0:N].astype(np.float32)
r = np.hypot(wx - N / 2 + 0.5, wy - N / 2 + 0.5) / (N / 2)
a = np.arctan2(wy - N / 2, wx - N / 2)
uret = np.array([0.86, 0.82, 0.71])
wh = np.ones((N, N, 3), np.float32) * uret
dirt = sstep(0.74, 1.0, r + (fbm(N, N, 48, 120) - 0.5) * 0.25)
wh = wh * (1 - 0.72 * dirt[..., None]) + np.array([0.20, 0.185, 0.165]) * 0.72 * dirt[..., None]
ring = sstep(0.012, 0.004, np.abs(r - 0.62)) * (np.sin(a * 2) > -0.2)
wh = wh * (1 - 0.7 * ring[..., None]) + np.array([0.20, 0.36, 0.33]) * 0.7 * ring[..., None]
for ang in (0.3, 0.3 + np.pi):      # two marks, so one can see it turn
    m = sstep(0.10, 0.07, np.abs((a - ang + np.pi) % (2 * np.pi) - np.pi)) * sstep(0.50, 0.53, r) * sstep(0.74, 0.71, r)
    wh = wh * (1 - 0.8 * m[..., None]) + np.array([0.60, 0.24, 0.14]) * 0.8 * m[..., None]
wh *= (0.9 + 0.2 * fbm(N, N, 64, 130))[..., None]
save(wh, "wheel.png")
tr = np.ones((64, 512, 3), np.float32) * np.array([0.42, 0.39, 0.34])
tr *= (0.72 + 0.5 * fbm(64, 512, 24, 140))[..., None]
save(tr, "tread.png")

# ---- cast metal ---------------------------------------------------------------------------------
M = 512
m1 = fbm(M, M, 64, 150)
m2 = aniso(M, M, 120, 3, 152)
alb = 0.60 + 0.10 * (m1 - 0.5)
met = np.ones_like(alb)
scr = sstep(0.60, 0.75, m2)
ro = np.clip(0.46 + 0.22 * (m1 - 0.5) - 0.16 * scr, 0.2, 0.9)
gr = sstep(0.55, 0.8, fbm(M, M, 90, 155))
alb = alb * (1 - 0.45 * gr)
ro = np.clip(ro + 0.3 * gr, 0, 1)
save(np.repeat(alb[..., None], 3, 2) * np.array([1.0, 0.985, 0.96]), "truck.png")
save(np.dstack([np.ones_like(ro), ro, 1 - 0.6 * gr]), "truck_orm.png")
print("textures in", out)
