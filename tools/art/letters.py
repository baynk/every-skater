"""What stencils and brushes put on concrete: letters, figures and a few shapes as distance fields, so that an edge stays sharp from any distance and can be eaten by wear.

work/art/tex/letters.png        2048 x 1024; red: distance to the outline (0.5 on it, more inside, SPREAD texels to either end), green the same with stencil bridges
work/art/geo/letters.json       for every glyph: its cell, its box and its advance in cap heights, and where its ink is (x0, x1, y0, y1 from the cell's middle, y up)
Drawn in the game's own DIN faces (SIL OFL 1.1, game/fonts).   .venv/bin/python -I tools/art/iso.py letters.py
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as ndi

from world import ROOT, WORK

W, H = 2048, 1024
CW, CH = 128, 160                  # a cell
CAP = 100                         # texels to a capital's height (room below for the tail of a Q)
SPREAD = 14                        # texels from the outline to 0 or 1
SS = 4
CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-/&+·°"
SHAPES = ["bar", "disc", "ring", "arrow", "drop", "hook", "cross", "tri", "solid"]
FONT = os.path.join(ROOT, "game", "fonts", "DINishCondensed-Bold.ttf")


def sdf(ink, spread=SPREAD):
    """ink: bool, SS times too large. Distance field at texel size, 0.5 on the outline."""
    d = ndi.distance_transform_edt(ink) - ndi.distance_transform_edt(~ink)
    d = d - np.where(ink, 0.5, -0.5)
    h, w = ink.shape
    d = d.reshape(h // SS, SS, w // SS, SS).mean((1, 3)) / SS
    return np.clip(0.5 + 0.5 * d / spread, 0, 1)


def bridges(ink):
    """The same letter cut for a stencil: two bridges wherever a counter would fall out."""
    lab, n = ndi.label(~ink)
    out = ink.copy()
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]])))
    t = int(0.085 * CAP * SS)
    for k in range(1, n + 1):
        if k in border:
            continue
        ys, xs = np.nonzero(lab == k)
        if len(ys) < (0.05 * CAP * SS) ** 2:
            continue
        c = int((xs.min() + xs.max()) / 2)
        out[:, c - t // 2:c + t - t // 2] &= (lab[:, c - t // 2:c + t - t // 2] == k) | False
    return out


def glyph(ch, f):
    im = Image.new("L", (CW * SS, CH * SS))
    d = ImageDraw.Draw(im)
    b = f.getbbox("H")
    cap = b[3] - b[1]
    w = f.getlength(ch)
    x = (CW * SS - w) / 2
    y = (CH * SS - cap) / 2 - b[1]
    d.text((x, y), ch, font=f, fill=255)
    return np.asarray(im) > 127, w / cap


def shape(name):
    h, w = CH * SS, CW * SS
    y, x = np.mgrid[0:h, 0:w].astype(float)
    cx, cy = w / 2, h / 2
    r = np.hypot(x - cx, y - cy) / (CAP * SS / 2)
    X, Y = (x - cx) / (CAP * SS), (cy - y) / (CAP * SS)              # in cap heights, up is up
    if name == "bar":
        return np.abs(X) < 0.46
    if name == "disc":
        return r < 1
    if name == "ring":
        return (r < 1) & (r > 0.80)
    if name == "arrow":                                              # points up
        return ((np.abs(X) < 0.075) & (Y > -0.5) & (Y < 0.28)) | ((Y > 0.06) & (Y < 0.5 - 1.32 * np.abs(X)) & (Y > 0.5 - 1.32 * np.abs(X) - 0.30))
    if name == "drop":
        q = np.hypot(X, (Y + 0.14)) < 0.30
        return q | ((Y > -0.14) & (np.abs(X) < 0.30 * np.clip((0.5 - Y) / 0.64, 0, 1) ** 0.75))
    if name == "hook":
        return ((np.abs(X) < 0.06) & (Y > 0) & (Y < 0.5)) | ((np.hypot(X - 0.14, Y) < 0.20) & (np.hypot(X - 0.14, Y) > 0.09) & (Y < 0.02))
    if name == "cross":
        return (np.abs(X) < 0.07) & (np.abs(Y) < 0.5) | (np.abs(Y) < 0.07) & (np.abs(X) < 0.5)
    if name == "tri":
        return (Y > -0.43) & (Y < 0.43 - 1.732 * np.abs(X))
    return np.ones((h, w), bool)


def main():
    f = ImageFont.truetype(FONT, 400)
    b = f.getbbox("H")
    f = ImageFont.truetype(FONT, int(round(400 * CAP * SS / (b[3] - b[1]))))
    out = np.zeros((H, W, 4), np.float32)
    out[..., 3] = 1
    meta = {}
    n = 0
    for ch in list(CHARS) + SHAPES:
        col, row = n % (W // CW), n // (W // CW)
        y0, x0 = row * CH, col * CW
        if len(ch) == 1 and ch in CHARS:
            ink, adv = glyph(ch, f)
            a, s = sdf(ink), sdf(bridges(ink))
        else:
            ink = shape(ch)
            a = sdf(ink) if not ink.all() else np.ones((CH, CW))
            s, adv = a, CW / CAP
        out[y0:y0 + CH, x0:x0 + CW, 0] = a
        out[y0:y0 + CH, x0:x0 + CW, 1] = s
        ys, xs = np.nonzero(ink)
        # half a texel in, so that nothing bleeds over from the next cell
        meta[ch] = dict(uv=[(x0 + 0.5) / W, (y0 + 0.5) / H, (x0 + CW - 0.5) / W, (y0 + CH - 0.5) / H], box=[CW / CAP, CH / CAP], adv=round(float(adv), 4),
                        ink=[round(float(v), 4) for v in ((xs.min() / SS - CW / 2) / CAP, ((xs.max() + 1) / SS - CW / 2) / CAP, (CH / 2 - (ys.max() + 1) / SS) / CAP, (CH / 2 - ys.min() / SS) / CAP)])
        n += 1
    assert n <= (W // CW) * (H // CH), n
    cv2.imwrite(os.path.join(WORK, "tex", "letters.png"), (np.clip(out[..., [2, 1, 0, 3]], 0, 1) * 255 + 0.5).astype(np.uint8))
    json.dump(meta, open(os.path.join(WORK, "geo", "letters.json"), "w"), indent=1)
    p = os.path.join(WORK, "tex", "tex.json")
    t = json.load(open(p))
    t["letters"] = {"from": [dict(id="letters", author="this project", licence="own work (DINish, SIL OFL 1.1)")]}
    json.dump(t, open(p, "w"), indent=1)
    print(n, "cells")


if __name__ == "__main__":
    main()
