#!/usr/bin/env python3
"""Strips of ledge_film.gd before and after, under each other: ledge_sheet.py OUT.jpg VIEWS FOLDER_BEFORE FOLDER_AFTER NAME...
Every NAME.jpg has a row for each view (VIEWS: their names with commas); the sheet has, for each name and view, the row before and the row after."""
import sys
from PIL import Image, ImageDraw, ImageFont

out, views, a, b = sys.argv[1], sys.argv[2].split(","), sys.argv[3], sys.argv[4]
rows = []
font = ImageFont.truetype("/System/Library/Fonts/Menlo.ttc", 15)
for n in sys.argv[5:]:
    try:
        x, y = Image.open(f"{a}/{n}.jpg"), Image.open(f"{b}/{n}.jpg")
    except FileNotFoundError as e:
        print("missing", e.filename)
        continue
    h = x.height // len(views)
    for k, v in enumerate(views):
        for im, w in ((x, "before"), (y, "after")):
            rows.append((im.crop((0, k * h, im.width, (k + 1) * h)), f"{n}  {v}  {w}", w))
W = max(r[0].width for r in rows)
H = sum(r[0].height for r in rows)
s = Image.new("RGB", (W, H), (20, 20, 20))
d = ImageDraw.Draw(s)
y = 0
for im, label, w in rows:
    s.paste(im, (0, y))
    d.rectangle((0, y, 10 + 9.2 * len(label), y + 19), fill=(90, 20, 20) if w == "before" else (20, 80, 30))
    d.text((4, y + 1), label, fill=(255, 255, 255), font=font)
    y += im.height
s.save(out, quality=88)
print(out, s.size)
