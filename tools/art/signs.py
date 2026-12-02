"""Enamel plates, dials and painted lettering, drawn here in the game's own DIN faces. No real names, no logos.

work/art/tex/signs_a/_n.png   atlas for plates and dials (colour + cavity; normal, rough, metal); work/art/geo/signs.json says where each one is
work/art/tex/decal_*.png      lettering painted on walls (colour + cover)
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as ndi

from textures import hex3, lum, noise, normal_from_height, srgb
from world import ROOT, WORK

TEX = os.path.join(WORK, "tex")
FONTS = os.path.join(ROOT, "game", "fonts")
SIZE = 2048
PPM = 608.0                       # atlas pixels per metre


def font(kind, px):
    return ImageFont.truetype(os.path.join(FONTS, {"r": "DINish-Regular", "m": "DINish-Medium", "c": "DINishCondensed-Regular", "cm": "DINishCondensed-Medium", "cb": "DINishCondensed-Bold"}[kind] + ".ttf"), int(px))


SS = 3                            # drawn larger, then brought down


class Plate:
    def __init__(self, name, w, h, round_=False):
        self.name, self.w, self.h, self.round = name, int(round(w * PPM)), int(round(h * PPM)), round_
        self.size = (w, h)
        self.im = Image.new("RGB", (self.w * SS, self.h * SS))
        self.d = ImageDraw.Draw(self.im)
        self.bolts = []
        self.glass = False

    def fill(self, c):
        self.d.rectangle([0, 0, self.w * SS, self.h * SS], fill=c)

    def text(self, s, x, y, h, c, kind="cm", anchor="mm", track=0.0):
        """x, y, h as shares of the plate; h is the cap height over plate height."""
        W, H = self.w * SS, self.h * SS
        f = font(kind, 100)
        cap = f.getbbox("H")[3] - f.getbbox("H")[1]
        wide = sum(f.getlength(c) for c in s) * h * H / cap + track * h * H * (len(s) - 1)
        if not self.round and wide > 0.86 * W:                     # too long for the plate: smaller
            h *= 0.86 * W / wide
        f = font(kind, 100 * h * H / cap)
        b = f.getbbox("H")
        mid = (b[1] + b[3]) / 2
        wd = [f.getlength(ch) for ch in s]
        tr = track * h * H
        total = sum(wd) + tr * (len(s) - 1)
        px = x * W - (total / 2 if anchor[0] == "m" else total if anchor[0] == "r" else 0)
        for ch, w in zip(s, wd):
            self.d.text((px, y * H - mid), ch, font=f, fill=c)
            px += w + tr
        return total / W

    def frame(self, c, inset, width):
        W, H = self.w * SS, self.h * SS
        m, k = inset * min(W, H), max(1, int(width * min(W, H)))
        self.d.rounded_rectangle([m, m, W - m, H - m], radius=m, outline=c, width=k)

    def array(self):
        return np.asarray(self.im.resize((self.w, self.h), Image.LANCZOS), np.float32) / 255


WHITE, BLACK, BLUE, RED, GREEN, CREAM, AMBER = "#e9e6dc", "#17181a", "#1e3556", "#8c2320", "#1f4034", "#e0d8c2", "#b5822a"


def enamel(p, seed, age=1.0):
    """Wear for a plate: chips from the rim and the fixings, rust runs, dirt; gives colour, height, rough, metal."""
    rng = np.random.default_rng(seed)
    a = p.array()
    a = np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)
    h, w = a.shape[:2]
    y, x = np.mgrid[0:h, 0:w]
    if p.round:
        r = np.hypot((x + 0.5) / w - 0.5, (y + 0.5) / h - 0.5) * 2
        rim = np.clip(1 - r, 0, 1) * min(w, h) / 2
    else:
        rim = np.minimum(np.minimum(x, w - 1 - x), np.minimum(y, h - 1 - y)).astype(np.float32)
    n = noise(max(h, w), 9, seed, 5)[:h, :w]
    n2 = noise(max(h, w), 34, seed + 1, 4)[:h, :w]
    near = np.exp(-rim / (0.022 * PPM))
    for bx, by in p.bolts:
        near = np.maximum(near, 0.95 * np.exp(-np.hypot(x - bx * w, y - by * h) / (0.020 * PPM)))
    chip = np.clip((near * 0.75 + n * 0.55 + n2 * 0.25 - (1.16 - 0.16 * age)) / 0.04, 0, 1)
    halo = np.clip((near * 0.75 + n * 0.55 + n2 * 0.25 - (1.02 - 0.16 * age)) / 0.16, 0, 1) * (1 - chip)
    k = int(0.03 * PPM)
    run = ndi.gaussian_filter1d(np.pad(chip, ((k, 0), (0, 0)))[:h], 0.03 * PPM, axis=0)          # below the chip
    run = np.clip(run * 1.6, 0, 1) * (1 - chip) * (0.5 + n2)
    rust = hex3("3a2114") * (0.6 + 0.9 * n2[..., None])
    dirt = (0.10 + 0.22 * n)[..., None]
    grime = np.clip(1 - rim / (0.02 * PPM), 0, 1)[..., None] * 0.3
    c = a * (1 - dirt * 0.5) + np.array(hex3("6b6252")) * dirt * 0.22
    c = c * (1 - grime * 0.5)
    c = c * (1 - 0.55 * halo[..., None]) + np.array(hex3("7a4a26")) * 0.55 * halo[..., None] * np.clip(lum(a)[..., None] * 1.5, 0.15, 1)
    c = c * (1 - 0.5 * run[..., None]) + np.array(hex3("6b3c1e")) * 0.5 * run[..., None]
    c = c * (1 - chip[..., None]) + rust * chip[..., None]
    ht = 1.0 - 0.6 * ndi.gaussian_filter(chip, 0.7) + 0.3 * np.clip(rim / (0.008 * PPM), 0, 1)
    for bx, by in p.bolts:
        d = np.hypot(x - bx * w, y - by * h)
        head = np.clip((0.0085 * PPM - d) / 1.2, 0, 1)
        c = c * (1 - head[..., None]) + np.array(hex3("2b2623")) * head[..., None]
        ht = ht + head * 1.2 * np.sqrt(np.clip(1 - (d / (0.0085 * PPM)) ** 2, 0, 1))
        chip = np.maximum(chip, head * 0.7)
    rough = np.clip(0.22 + 0.22 * n + 0.6 * chip + 0.3 * run, 0.08, 1)
    return c, ht, rough, np.zeros_like(rough)


def dial(name, d, lo, hi, major, minor, unit, red=None, at=0.5, sweep=270, style="edge"):
    p = Plate(name, d, d, True)
    W = p.w * SS
    p.fill("#ece6d6")
    c = W / 2
    a0 = -90 - sweep / 2
    ang = lambda v: np.radians(a0 + (v - lo) / (hi - lo) * sweep)
    pt = lambda r, t: (c + r * c * np.cos(t), c + r * c * np.sin(t))
    vals = np.arange(lo, hi + 1e-6, minor)
    for v in vals:
        t = ang(v)
        mj = abs(v / major - round(v / major)) < 1e-6
        p.d.line([pt(0.80, t), pt(0.66 if mj else 0.73, t)], fill="#1b1b1b", width=max(2, int(W * (0.011 if mj else 0.006))))
    k = [np.degrees(ang(lo)), np.degrees(ang(hi))]
    m = c * 0.20
    p.d.arc([m, m, W - m, W - m], k[0], k[1], fill="#1b1b1b", width=max(2, int(W * 0.008)))
    if red is not None:
        m = c * 0.16
        p.d.arc([m, m, W - m, W - m], np.degrees(ang(red)), k[1], fill="#9a2a20", width=int(W * 0.022))
    for v in np.arange(lo, hi + 1e-6, major):
        x, y = pt(0.52, ang(v))
        p.text("%g" % v, x / W, y / W, 0.066, "#1b1b1b", "cm")
    p.text(unit, 0.5, 0.385 if sweep > 240 else 0.66, 0.048, "#1b1b1b", "cm", track=0.12)
    p.text("MORROW WEIR", 0.5, 0.80, 0.026, "#2b2b2b", "c", track=0.2)
    t = ang(lo + (hi - lo) * at)
    n = np.array([-np.sin(t), np.cos(t)]) * W * 0.011
    tip, tail = np.array(pt(0.70, t)), np.array(pt(-0.16, t))
    p.d.polygon([tuple(tip), tuple(tail + n * 1.6), tuple(tail - n * 1.6)], fill="#141414")
    p.d.ellipse([c - W * 0.035, c - W * 0.035, c + W * 0.035, c + W * 0.035], fill="#141414")
    p.glass = True
    return p


def clock(name, d):
    p = Plate(name, d, d, True)
    W = p.w * SS
    c = W / 2
    p.fill("#e6dfcd")
    pt = lambda r, t: (c + r * c * np.sin(t), c - r * c * np.cos(t))
    for i in range(60):
        t = i * np.pi / 30
        p.d.line([pt(0.90, t), pt(0.80 if i % 5 == 0 else 0.86, t)], fill="#17181a", width=int(W * (0.018 if i % 5 == 0 else 0.007)))
    for i in range(1, 13):
        x, y = pt(0.66, i * np.pi / 6)
        p.text(str(i), x / W, y / W, 0.085, "#17181a", "cm")
    p.text("MORROW WEIR", 0.5, 0.68, 0.028, "#2b2b2b", "c", track=0.25)
    p.text("LIGHT & WATER", 0.5, 0.725, 0.022, "#2b2b2b", "c", track=0.25)
    for t, r, w in ((np.radians((4 + 21 / 60) * 30), 0.46, 0.030), (np.radians(21 * 6), 0.76, 0.020)):
        n = np.array([np.cos(t), np.sin(t)]) * W * w / 2
        a, b = np.array(pt(r, t)), np.array(pt(-0.14, t))
        p.d.polygon([tuple(a + n * 0.35), tuple(a - n * 0.35), tuple(b - n * 1.2), tuple(b + n * 1.2)], fill="#121212")
    p.d.ellipse([c - W * 0.03, c - W * 0.03, c + W * 0.03, c + W * 0.03], fill="#121212")
    p.glass = True
    return p


def plates():
    out = []

    def sign(name, w, h, bg, fg, lines, frame=True, bolts=True):
        p = Plate(name, w, h)
        p.fill(bg)
        if frame:
            p.frame(fg, 0.05, 0.018)
        for s, y, ht, kind, tr in lines:
            p.text(s, 0.5, y, ht, fg, kind, track=tr)
        if bolts:
            m = 0.028
            p.bolts = [(m / w, m / h), (1 - m / w, m / h), (m / w, 1 - m / h), (1 - m / w, 1 - m / h)]
        out.append(p)
    sign("name", 1.20, 0.42, BLUE, WHITE, [("MORROW WEIR", 0.36, 0.26, "cb", 0.16), ("LIGHT & WATER", 0.71, 0.15, "cm", 0.30)])
    sign("danger", 0.46, 0.34, RED, WHITE, [("DANGER", 0.30, 0.22, "cb", 0.10), ("DEEP WATER", 0.58, 0.12, "cm", 0.10), ("KEEP OFF THE WEIR", 0.80, 0.085, "cm", 0.06)])
    sign("volts", 0.40, 0.30, WHITE, RED, [("DANGER", 0.28, 0.20, "cb", 0.10), ("6600 VOLTS", 0.58, 0.15, "cb", 0.06), ("DO NOT TOUCH", 0.83, 0.085, "cm", 0.10)])
    sign("turbine", 0.95, 0.20, BLUE, WHITE, [("TURBINE HALL", 0.5, 0.44, "cm", 0.22)])
    sign("gatehouse", 0.80, 0.18, BLUE, WHITE, [("GATEHOUSE", 0.5, 0.44, "cm", 0.22)])
    sign("admit", 0.55, 0.26, WHITE, BLACK, [("NO ADMITTANCE", 0.36, 0.22, "cb", 0.10), ("EXCEPT ON DUTY", 0.70, 0.13, "cm", 0.14)])
    sign("undercroft", 0.70, 0.16, WHITE, BLACK, [("UNDERCROFT", 0.5, 0.44, "cm", 0.18)])
    sign("draft", 0.60, 0.16, GREEN, CREAM, [("DRAFT TUBE No. 2", 0.5, 0.40, "cm", 0.08)])
    sign("pump3", 0.60, 0.16, GREEN, CREAM, [("PUMP No. 3", 0.5, 0.42, "cm", 0.14)])
    sign("load", 0.85, 0.22, CREAM, BLACK, [("SAFE WORKING LOAD 30 TONS", 0.5, 0.27, "cb", 0.07)])
    for i in range(1, 7):
        p = Plate("no%d" % i, 0.26, 0.26, True)
        p.fill(WHITE)
        W = p.w * SS
        m = W * 0.04
        p.d.ellipse([m, m, W - m, W - m], fill=BLUE)
        m = W * 0.075
        p.d.ellipse([m, m, W - m, W - m], outline=WHITE, width=int(W * 0.014))
        p.text(str(i), 0.5, 0.5, 0.46, WHITE, "cb")
        p.bolts = [(0.5, 0.10), (0.5, 0.90)]
        out.append(p)
    # what stands about the site: warnings, the names of its parts, marks (plates.py says where)
    sign("siren", 0.74, 0.37, CREAM, RED, [("WHEN THE SIREN SOUNDS", 0.25, 0.125, "cm", 0.07), ("LEAVE THE CHANNEL", 0.51, 0.20, "cb", 0.05), ("THE GATES OPEN WITHOUT DELAY", 0.79, 0.085, "cm", 0.07)])
    sign("gates", 0.50, 0.36, RED, WHITE, [("DANGER", 0.27, 0.21, "cb", 0.10), ("GATES OPEN", 0.55, 0.15, "cb", 0.06), ("WITHOUT WARNING", 0.79, 0.10, "cm", 0.06)])
    sign("bathing", 0.50, 0.28, WHITE, RED, [("NO BATHING", 0.36, 0.25, "cb", 0.08), ("IN THE FOREBAY", 0.71, 0.13, "cm", 0.12)])
    sign("fishing", 0.50, 0.28, GREEN, CREAM, [("NO FISHING", 0.36, 0.25, "cb", 0.08), ("WITHIN 50 YARDS OF THE PASS", 0.71, 0.10, "cm", 0.06)])
    sign("private", 0.64, 0.40, CREAM, BLACK, [("PRIVATE", 0.22, 0.17, "cb", 0.16), ("TRESPASSERS WILL BE", 0.46, 0.10, "cm", 0.08), ("PROSECUTED", 0.63, 0.10, "cm", 0.08), ("MORROW WEIR LIGHT & WATER", 0.84, 0.062, "c", 0.10)])
    sign("speed", 0.40, 0.32, WHITE, BLACK, [("SPEED", 0.25, 0.15, "cb", 0.12), ("5", 0.56, 0.32, "cb", 0.0), ("MILES PER HOUR", 0.86, 0.07, "cm", 0.08)])
    sign("head", 0.76, 0.18, AMBER, BLACK, [("MIND YOUR HEAD", 0.5, 0.42, "cb", 0.10)])
    sign("haul", 0.74, 0.18, BLUE, WHITE, [("HAUL ROAD", 0.5, 0.44, "cm", 0.20)])
    sign("spillway", 0.70, 0.18, BLUE, WHITE, [("SPILLWAY", 0.5, 0.44, "cm", 0.22)])
    sign("tailrace", 0.70, 0.18, BLUE, WHITE, [("TAILRACE", 0.5, 0.44, "cm", 0.22)])
    sign("forebay", 0.62, 0.18, BLUE, WHITE, [("FOREBAY", 0.5, 0.44, "cm", 0.22)])
    sign("outfall", 0.62, 0.18, BLUE, WHITE, [("OUTFALL", 0.5, 0.44, "cm", 0.22)])
    sign("weigh", 0.80, 0.18, BLUE, WHITE, [("WEIGHBRIDGE", 0.5, 0.44, "cm", 0.16)])
    sign("fishpass", 0.66, 0.18, GREEN, CREAM, [("FISH PASS", 0.5, 0.44, "cm", 0.22)])
    sign("steps", 0.48, 0.24, WHITE, BLACK, [("STEEP STEPS", 0.36, 0.25, "cb", 0.08), ("HOLD THE RAIL", 0.71, 0.14, "cm", 0.12)])
    sign("oil", 0.46, 0.27, RED, WHITE, [("OIL STORE", 0.36, 0.25, "cb", 0.10), ("NO NAKED LIGHTS", 0.71, 0.13, "cm", 0.10)])
    sign("hydrant", 0.18, 0.23, AMBER, BLACK, [("H", 0.34, 0.36, "cb", 0.0), ("6 FT", 0.76, 0.16, "cm", 0.06)])
    sign("valve", 0.18, 0.23, BLUE, WHITE, [("S V", 0.34, 0.30, "cb", 0.0), ("4 FT", 0.76, 0.16, "cm", 0.06)])
    sign("firept", 0.44, 0.15, RED, WHITE, [("FIRE POINT", 0.5, 0.42, "cb", 0.12)])
    sign("racks", 0.56, 0.16, BLUE, WHITE, [("SPARE RACKS", 0.5, 0.42, "cm", 0.14)])
    for i, t in ((1, "PENSTOCK No. 1"), (2, "PENSTOCK No. 2")):
        sign("penstock%d" % i, 0.74, 0.16, GREEN, CREAM, [(t, 0.5, 0.42, "cm", 0.10)])
    p = Plate("flood", 0.60, 0.15)
    p.fill(BLUE)
    W, H = p.w * SS, p.h * SS
    p.d.rectangle([0, H * 0.76, W, H * 0.84], fill=WHITE)
    p.text("FLOOD 1928", 0.5, 0.40, 0.40, WHITE, "cm", track=0.18)
    p.bolts = [(0.045, 0.22), (0.955, 0.22)]
    out.append(p)
    # a gauge board: one metre, black staves and figures every 100 mm
    p = Plate("staff", 0.16, 1.0)
    p.fill(WHITE)
    W, H = p.w * SS, p.h * SS
    for i in range(10):
        y0 = H * i / 10
        for k in range(5):
            if k % 2 == 0:
                p.d.rectangle([W * 0.62, y0 + H * 0.02 * k, W * (0.92 if k else 1.0), y0 + H * 0.02 * (k + 1)], fill=BLACK)
        p.text(str((9 - i)), 0.30, (i + 0.5) / 10, 0.060, BLACK, "cb")
        p.d.line([(0, y0), (W, y0)], fill=BLACK, width=int(W * 0.02))
    p.bolts = [(0.5, 0.012), (0.5, 0.988)]
    out.append(p)
    out.append(dial("amps", 0.30, 0, 1500, 300, 100, "AMPERES", at=0.0))
    out.append(dial("volts_d", 0.30, 0, 8000, 2000, 500, "VOLTS", red=6900, at=0.0))
    out.append(dial("kw", 0.30, 0, 4000, 1000, 250, "KILOWATTS", at=0.0))
    out.append(dial("hz", 0.30, 45, 55, 1, 0.5, "CYCLES", at=0.0, sweep=220))
    out.append(dial("feet", 0.46, 0, 30, 5, 1, "FEET HEAD", red=26, at=0.34))
    out.append(dial("lbs", 0.22, 0, 200, 50, 10, "LBS", red=160, at=0.0))
    out.append(dial("rpm", 0.36, 0, 250, 50, 10, "REVS PER MIN", red=214, at=0.0))
    out.append(clock("clock", 0.90))
    # plain marbled slate for the switchboard's panels, and a brass name strip
    p = Plate("brass", 0.40, 0.10)
    p.fill("#8a6f3c")
    p.text("MORROW WEIR No. 2", 0.5, 0.33, 0.28, "#2a2012", "cm", track=0.12)
    p.text("3000 K.V.A.   6600 VOLTS   214 REVS", 0.5, 0.70, 0.17, "#2a2012", "c", track=0.10)
    p.bolts = [(0.04, 0.5), (0.96, 0.5)]
    out.append(p)
    for i, (t, rows) in enumerate((("NOTICE", 9), ("STANDING ORDERS", 14), ("ROSTER", 11))):
        p = Plate("paper%d" % i, 0.21, 0.297)
        p.fill("#d8ccb0")
        W, H = p.w * SS, p.h * SS
        p.text(t, 0.5, 0.13, 0.045, "#2a2620", "cb", track=0.15)
        rng = np.random.default_rng(40 + i)
        for r in range(rows):
            y = H * (0.24 + 0.66 * r / rows)
            x = W * 0.12
            while x < W * rng.uniform(0.75, 0.88):
                wd = W * rng.uniform(0.03, 0.10)
                p.d.rectangle([x, y, x + wd, y + H * 0.012], fill="#574f43")
                x += wd + W * 0.02
        out.append(p)
    return out


def pack(ps):
    """Shelves, tallest first."""
    order = sorted(ps, key=lambda p: -p.h)
    x = y = sh = 0
    gap = 8
    for p in order:
        if x + p.w + gap > SIZE:
            x, y, sh = 0, y + sh + gap, 0
        p.xy = (x, y)
        x += p.w + gap
        sh = max(sh, p.h)
    if y + sh > SIZE:
        raise ValueError("signs atlas is full: %d" % (y + sh))


def atlas():
    ps = plates()
    pack(ps)
    col = np.full((SIZE, SIZE, 3), 0.1, np.float32)
    ht = np.zeros((SIZE, SIZE), np.float32)
    rough = np.full((SIZE, SIZE), 0.6, np.float32)
    info = {}
    for k, p in enumerate(ps):
        paper = p.name.startswith("paper")
        if p.name == "brass":
            c, h, r, m = enamel(p, 100 + k, 0.2)
            r = np.full_like(r, 0.42)
        elif p.glass:
            c, h, r, m = enamel(p, 100 + k, 0.0)
            h = np.ones_like(h)
            r = np.full_like(r, 0.16) + 0.1 * noise(max(p.w, p.h), 6, 7 + k, 4)[:p.h, :p.w]
            c = c * 0.82
        elif paper:
            a = p.array()
            c = np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)
            n = noise(max(p.w, p.h), 5, 60 + k, 5)[:p.h, :p.w][..., None]
            c = c * (0.55 + 0.5 * n)
            c = c * (1 - 0.35 * n ** 4) + np.array(hex3("5a3d22")) * 0.35 * n ** 4
            h, r = np.ones((p.h, p.w), np.float32), np.full((p.h, p.w), 0.9, np.float32)
        else:
            c, h, r, m = enamel(p, 100 + k)
        x, y = p.xy
        # bleed into the gap
        e = 4
        cp, hp, rp = (np.pad(v, ((e, e), (e, e)) + (((0, 0),) if v.ndim == 3 else ()), mode="edge") for v in (c, h, r))
        ys, xs = np.arange(y - e, y + p.h + e), np.arange(x - e, x + p.w + e)
        oy, ox = (ys >= 0) & (ys < SIZE), (xs >= 0) & (xs < SIZE)
        col[np.ix_(ys[oy], xs[ox])] = cp[oy][:, ox]
        ht[np.ix_(ys[oy], xs[ox])] = hp[oy][:, ox]
        rough[np.ix_(ys[oy], xs[ox])] = rp[oy][:, ox]
        info[p.name] = dict(uv=[x / SIZE, y / SIZE, (x + p.w) / SIZE, (y + p.h) / SIZE], size=list(p.size), round=p.round)
    nr = normal_from_height(ht, 1.6)
    u8 = lambda v: (np.clip(v, 0, 1) * 255 + 0.5).astype(np.uint8)
    cv2.imwrite(os.path.join(TEX, "p_signs_a.png"), np.dstack([u8(srgb(np.clip(col, 0, 1))), np.full((SIZE, SIZE), 255, np.uint8)])[..., [2, 1, 0, 3]])
    cv2.imwrite(os.path.join(TEX, "p_signs_n.png"), np.dstack([u8(nr[..., 0] * 0.5 + 0.5), u8(nr[..., 1] * 0.5 + 0.5), u8(rough), np.zeros((SIZE, SIZE), np.uint8)])[..., [2, 1, 0, 3]])
    json.dump(info, open(os.path.join(WORK, "geo", "signs.json"), "w"), indent=1)
    p = os.path.join(TEX, "tex.json")
    t = json.load(open(p))
    own = [dict(id="signs", author="this project", licence="own work; lettering set in DINish (SIL OFL 1.1), game/fonts")]
    t["p_signs"] = dict(tile=1.0, mean=[0.3, 0.3, 0.28], prop=True, **{"from": own})
    json.dump(t, open(p, "w"), indent=1)
    print(len(ps), "plates and dials")


def painted(name, lines, w, h, color, seed, wear=0.5, px=2048):
    """Lettering painted straight on a wall long ago: what is left of it, as colour and cover. Sizes in metres."""
    W = px
    H = int(round(px * h / w / 4)) * 4
    im = Image.new("L", (W * 2, H * 2), 0)
    d = ImageDraw.Draw(im)
    for s, cx, cy, cap, kind, tr in lines:                         # metres from the left and the top
        f = font(kind, 400)
        b = f.getbbox("H")
        f = font(kind, 400 * cap / h * 2 * H / (b[3] - b[1]))
        b = f.getbbox("H")
        wd = [f.getlength(c) for c in s]
        t = tr * cap / h * 2 * H
        x = cx / w * 2 * W - (sum(wd) + t * (len(s) - 1)) / 2
        for c, cw in zip(s, wd):
            d.text((x, cy / h * 2 * H - (b[1] + b[3]) / 2), c, font=f, fill=255)
            x += cw + t
    a = np.asarray(im.resize((W, H), Image.LANCZOS), np.float32) / 255
    a = ndi.gaussian_filter(a, 0.8)
    n1 = noise(W, 7, seed, 6)[:H, :W]
    n2 = noise(W, 60, seed + 1, 4)[:H, :W]
    n3 = noise(W, 180, seed + 2, 3)[:H, :W]
    streak = ndi.gaussian_filter(np.random.default_rng(seed).random((H, W)).astype(np.float32), (H * 0.06, 1.2))
    streak = (streak - streak.mean()) / streak.std()
    left = 0.50 * n1 + 0.28 * n2 + 0.22 * n3 + 0.07 * streak
    keep = np.clip((left - np.quantile(left, wear)) / 0.10 + 0.5, 0, 1)
    cover = a * (0.18 + 0.82 * keep) * (0.86 + 0.10 * n2)
    c = hex3(color) * (0.86 + 0.22 * n1)[..., None]
    u8 = lambda v: (np.clip(v, 0, 1) * 255 + 0.5).astype(np.uint8)
    cv2.imwrite(os.path.join(TEX, name + ".png"), np.dstack([u8(srgb(np.clip(c, 0, 1))), u8(cover)])[..., [2, 1, 0, 3]])
    p = os.path.join(TEX, "tex.json")
    t = json.load(open(p))
    t[name] = dict(tile=1.0, size=[w, h], mean=[float(x) for x in hex3(color)], **{"from": [dict(id=name, author="this project", licence="own work; lettering set in DINish (SIL OFL 1.1), game/fonts")]})
    json.dump(t, open(p, "w"), indent=1)
    print(name, (W, H))


def letters():
    painted("decal_gable", [("MORROW WEIR", 7.0, 0.95, 1.15, "cb", 0.16), ("LIGHT & WATER", 7.0, 2.62, 0.86, "cm", 0.30)], 14.0, 3.5, "d9d2c2", 11, 0.44)
    painted("decal_frieze", [("MORROW WEIR LIGHT & WATER", 9.0, 0.5, 0.52, "cm", 0.42)], 18.0, 1.0, "2a2724", 12, 0.30, 4096)
    painted("decal_no", [("No. 2", 1.0, 0.55, 0.62, "cb", 0.10)], 2.0, 1.1, "d6cfbf", 13, 0.42, 1024)


if __name__ == "__main__":
    for k in sys.argv[1:] or ["atlas", "letters"]:
        globals()[k]()
