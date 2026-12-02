#!/usr/bin/env python3
"""A strip of tests/t26_strip.gd, small: every NTH picture, the time of the fall on each.  .venv/bin/python tools/falls/compact.py OUT.jpg STRIP.jpg [--nth 2] [--w 240] [--cols 9]"""
import json, sys
from PIL import Image, ImageDraw
a = sys.argv[1:]
opt = lambda k, d: int(a[a.index(k) + 1]) if k in a else d
im, d = Image.open(a[1]), json.load(open(a[1][:-4] + ".txt"))
cw, ch = d["cell"]
w = opt("--w", 240)
h, cols = w * ch // cw, opt("--cols", 9)
ids = list(range(0, len(d["times"]), opt("--nth", 2)))
out = Image.new("RGB", (w * cols, h * ((len(ids) + cols - 1) // cols)))
for n, i in enumerate(ids):
    x, y = i % d["cols"] * cw, i // d["cols"] * ch
    p = im.crop((x, y, x + cw, y + ch)).resize((w, h), Image.LANCZOS)
    ImageDraw.Draw(p).text((4, 2), "before" if d["times"][i] < 0 else "%.2f s" % d["times"][i], fill=(255, 255, 255))
    out.paste(p, (n % cols * w, n // cols * h))
out.save(a[0], quality=78)
print(a[0], out.size)
