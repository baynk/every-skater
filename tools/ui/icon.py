#!/usr/bin/env python3
"""The app's icon, drawn here from nothing: an enamel plate of the Light & Water works, the curve of a wall with the water's lines
under it, and a board over its lip.

  .venv/bin/python -I tools/ui/icon.py [OUT.png]      default game/icon/icon.png, 1024 x 1024
"""
import math, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
S = 4                       # drawn this many times larger
N = 1024 * S
CREAM = (240, 231, 211)
RED = (190, 66, 42)


def px(v):
    return v * S


def plate_mask():
    """The shape icons have on a Mac: 824 in 1024, corners like a superellipse."""
    y, x = np.mgrid[0:N, 0:N].astype(np.float32)
    a = px(412)
    u, v = np.abs(x - N / 2 + 0.5) / a, np.abs(y - N / 2 + 0.5) / a
    d = (u ** 5 + v ** 5) ** 0.2
    return np.clip((1.0 - d) * a / 1.5 + 0.5, 0, 1)


def stroke(draw, pts, width, fill):
    """A line of one width with round ends, as one polygon."""
    r = width / 2
    l, q = [], []
    for i, p in enumerate(pts):
        a, b = pts[max(i - 1, 0)], pts[min(i + 1, len(pts) - 1)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        n = math.hypot(dx, dy) or 1.0
        l.append((p[0] - dy / n * r, p[1] + dx / n * r))
        q.append((p[0] + dy / n * r, p[1] - dx / n * r))
    draw.polygon(l + q[::-1], fill=fill)
    for p in (pts[0], pts[-1]):
        draw.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=fill)


def wall(off, x0=214.0, flat=372.0, floor=736.0, r=408.0, top=80.0):
    """Floor, then a quarter of a circle up: off = so far below it (the same curve, further out)."""
    pts = []
    for i in range(41):
        pts.append((x0 + (flat - x0) * i / 40, floor + off))
    cx, cy = flat, floor - r
    for i in range(1, 161):
        a = math.radians(90 - top * i / 160)
        pts.append((cx + (r + off) * math.cos(a), cy + (r + off) * math.sin(a)))
    return [(px(x), px(y)) for x, y in pts]


def board(size=1.0):
    """A board from the side, its middle at 0,0: deck with both kicks, trucks, wheels."""
    L = 172 * size
    deck = []
    for i in range(-60, 61):
        x = L * i / 60
        k = max(0.0, abs(x) - 0.64 * L) / (0.36 * L)
        deck.append((x, -40 * size * k ** 1.7))
    return deck


def main():
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "game/icon/icon.png"
    rng = np.random.default_rng(1926)
    m = plate_mask()
    y, x = np.mgrid[0:N, 0:N].astype(np.float32)
    v = (y / N)
    top, bot = np.array([50, 80, 128], np.float32), np.array([20, 36, 66], np.float32)
    base = top[None, None, :] * (1 - v[..., None]) + bot[None, None, :] * v[..., None]
    # light from above and to the left, as on glazed iron
    g = np.exp(-(((x / N - 0.30) / 0.42) ** 2 + ((y / N - 0.17) / 0.24) ** 2))
    base += 26 * g[..., None]
    # the glaze is not quite even
    small = rng.normal(0, 1, (64, 64)).astype(np.float32)
    n = np.asarray(Image.fromarray(small).resize((N, N), Image.BICUBIC))
    base += 1.1 * n[..., None]
    im = Image.fromarray(np.clip(base, 0, 255).astype(np.uint8), "RGB")
    d = ImageDraw.Draw(im)

    # the plate's line
    ring = plate_ring(34, 11)
    im.paste(Image.new("RGB", (N, N), CREAM), (0, 0), Image.fromarray((ring * 255).astype(np.uint8)))

    # the wall with the water's lines under it
    inside = Image.new("L", (N, N), 0)
    di = ImageDraw.Draw(inside)
    stroke(di, wall(0.0), px(40), 255)
    stroke(di, wall(60.0, top=70.0), px(19), 255)
    stroke(di, wall(100.0, top=59.0), px(11), 255)
    im.paste(Image.new("RGB", (N, N), CREAM), (0, 0), inside)

    # the board over the lip
    a = math.radians(-50)
    c, s = math.cos(a), math.sin(a)
    ox, oy = 560.0, 352.0

    def at(p):
        return (px(ox + p[0] * c - p[1] * s), px(oy + p[0] * s + p[1] * c))
    sh = Image.new("L", (N, N), 0)
    dsh = ImageDraw.Draw(sh)
    deck = board(1.0)
    stroke(dsh, [at(p) for p in deck], px(25), 255)
    for e in (-1, 1):
        # truck: plate, axle
        dsh.polygon([at((e * 96 - 17, 8)), at((e * 96 + 17, 8)), at((e * 96 + 8, 40)), at((e * 96 - 8, 40))], fill=255)
    im.paste(Image.new("RGB", (N, N), CREAM), (0, 0), sh)
    d = ImageDraw.Draw(im)
    for e in (-1, 1):
        w = at((e * 96, 46))
        r = px(33)
        d.ellipse([w[0] - r, w[1] - r, w[0] + r, w[1] + r], fill=RED)
        r = px(11)
        d.ellipse([w[0] - r, w[1] - r, w[0] + r, w[1] + r], fill=CREAM)

    # where it has been screwed on and knocked
    arr = np.asarray(im).astype(np.float32)
    for cx, cy in ((190, 190), (834, 190), (190, 834), (834, 834)):
        rr = np.hypot(x - px(cx), y - px(cy)) / S
        arr = mix(arr, (112, 62, 40), np.clip(1 - (rr - 11) / 9, 0, 1) * 0.55)       # rust
        arr = mix(arr, (150, 150, 148), np.clip((11.5 - rr) / 1.2, 0, 1))
        slot = (np.abs((x - px(cx)) * 0.7 + (y - px(cy)) * 0.71) / S < 1.7) & (rr < 9)
        arr = mix(arr, (58, 58, 60), slot.astype(np.float32))
    for cx, cy, r in ((128, 560, 20), (470, 905, 17), (893, 372, 14)):
        ang = np.arctan2(y - px(cy), x - px(cx))
        wob = 1 + 0.22 * np.sin(3 * ang + cx) + 0.12 * np.sin(7 * ang + cy)
        rr = np.hypot(x - px(cx), y - px(cy)) / S / wob
        arr = mix(arr, (96, 52, 36), np.clip((r + 4 - rr) / 5, 0, 1) * 0.8)
        arr = mix(arr, (44, 36, 36), np.clip((r - 3 - rr) / 2, 0, 1))
    # the edge of the plate rolls over: lighter above, darker below
    edge = np.clip(m - np.roll(m, px(5), axis=0), 0, 1)
    low = np.clip(m - np.roll(m, -px(7), axis=0), 0, 1)
    arr = arr + 70 * edge[..., None] - 60 * low[..., None]

    rgba = np.dstack([np.clip(arr, 0, 255), m * 255]).astype(np.uint8)
    big = Image.fromarray(rgba, "RGBA")
    # a soft shadow under it, as icons have
    shadow = Image.fromarray((np.roll(m, px(10), axis=0) * 90).astype(np.uint8)).filter(ImageFilter.GaussianBlur(px(11)))
    under = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    under.putalpha(shadow)
    under.alpha_composite(big)
    out.parent.mkdir(parents=True, exist_ok=True)
    under.resize((1024, 1024), Image.LANCZOS).save(out)
    print(out)


def plate_ring(inset, width):
    y, x = np.mgrid[0:N, 0:N].astype(np.float32)

    def shape(a):
        u, v = np.abs(x - N / 2 + 0.5) / a, np.abs(y - N / 2 + 0.5) / a
        return np.clip((1.0 - (u ** 5 + v ** 5) ** 0.2) * a / 1.5 + 0.5, 0, 1)
    return shape(px(412 - inset)) * (1 - shape(px(412 - inset - width)))


def mix(arr, col, k):
    k = np.asarray(k, np.float32)[..., None]
    return arr * (1 - k) + np.array(col, np.float32)[None, None, :] * k


if __name__ == "__main__":
    main()
