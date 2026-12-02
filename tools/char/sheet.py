#!/usr/bin/env python3
"""Tile images into one JPEG under a size limit.
  .venv/bin/python -I tools/char/sheet.py OUT.jpg COLS CELLW [--label] IMG...
"""
import io, os, sys
from PIL import Image, ImageDraw
out, cols, cw = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
lab = "--label" in sys.argv
fs = [f for f in sys.argv[4:] if not f.startswith("--")]
ims = [Image.open(f).convert("RGB") for f in fs]
cells = []
for f, i in zip(fs, ims):
    h = round(i.height * cw / i.width); j = i.resize((cw, h), Image.LANCZOS)
    if lab:
        ImageDraw.Draw(j).text((6, 4), os.path.splitext(os.path.basename(f))[0], fill=(255, 235, 60))
    cells.append(j)
rows = [cells[k:k + cols] for k in range(0, len(cells), cols)]
W = cols * cw; H = sum(max(c.height for c in r) for r in rows)
o = Image.new("RGB", (W, H), (30, 30, 30)); y = 0
for r in rows:
    x = 0
    for c in r:
        o.paste(c, (x, y)); x += cw
    y += max(c.height for c in r)
q = 92
while True:
    b = io.BytesIO(); o.save(b, "JPEG", quality=q, optimize=True, progressive=True)
    if b.tell() < 490_000 or q < 45:
        break
    q -= 5
os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
open(out, "wb").write(b.getvalue()); print(out, o.size, b.tell(), "q", q)
