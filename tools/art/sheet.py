"""Contact sheets of a shots folder: sheet.py DIR OUT.jpg [--cols 2] [--width 960] NAME..."""
import os
import sys

from PIL import Image, ImageDraw

a = sys.argv[1:]
d, out = a[0], a[1]
cols = int(a[a.index("--cols") + 1]) if "--cols" in a else 2
w = int(a[a.index("--width") + 1]) if "--width" in a else 960
names = [x for x in a[2:] if not x.startswith("--") and not (a[a.index(x) - 1] in ("--cols", "--width"))]
fs = [f for f in sorted(os.listdir(d)) if f.endswith(".jpg") and (not names or any(n in f for n in names))]
h = w * 9 // 16
rows = (len(fs) + cols - 1) // cols
im = Image.new("RGB", (cols * w, rows * h))
for i, f in enumerate(fs):
    t = Image.open(os.path.join(d, f)).convert("RGB").resize((w, h), Image.LANCZOS)
    ImageDraw.Draw(t).text((8, 6), f[:-4], fill=(255, 255, 255))
    im.paste(t, ((i % cols) * w, (i // cols) * h))
im.save(out, quality=90)
