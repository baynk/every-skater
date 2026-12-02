#!/usr/bin/env python3
"""The sheets of strip.py (10 by 6) put together, every second picture: half.py PREFIX OUT (PREFIX_0p0.jpg ... PREFIX_100p0.jpg -> OUT_0.jpg, OUT_1.jpg)"""
import sys

from PIL import Image

pre, out = sys.argv[1:3]
ims = [Image.open("%s_%dp0.jpg" % (pre, t)) for t in (0, 20, 40, 60, 80, 100)]
W, H = ims[0].size
w, h = (W - 18) // 10, (H - 10) // 6
for k in range(2):
    P = [im.crop((c * (w + 2), r * (h + 2), c * (w + 2) + w, r * (h + 2) + h)) for im in ims[3 * k:3 * k + 3] for r in range(6) for c in range(0, 10, 2)]
    s = Image.new("RGB", (10 * (w + 2), (len(P) // 10) * (h + 2)))
    for i, p in enumerate(P):
        s.paste(p, ((i % 10) * (w + 2), (i // 10) * (h + 2)))
    s.save("%s_%d.jpg" % (out, k), quality=86)
