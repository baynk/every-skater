"""Before and after side by side: pairs.py DIR_A DIR_B OUT.jpg [--width 720] [--cols 2] NAME...   (names: parts of file names; all that both have if none)
With more than two folders (A B C ...) every row holds one place. --cols: how many places side by side."""
import os
import sys

from PIL import Image, ImageDraw

a = sys.argv[1:]
w, cols = 720, 1
for k in ("--width", "--cols"):
    if k in a:
        i = a.index(k)
        if k == "--width":
            w = int(a[i + 1])
        else:
            cols = int(a[i + 1])
        del a[i:i + 2]
dirs = [x for x in a if os.path.isdir(x)]
out = next(x for x in a if x.endswith(".jpg"))
names = [x for x in a if x not in dirs and x != out]
common = sorted(set.intersection(*[{f for f in os.listdir(d) if f.endswith(".jpg")} for d in dirs]))
fs = [f for f in common if not names or any(n in f for n in names)]
h = w * 9 // 16
rows = (len(fs) + cols - 1) // cols
im = Image.new("RGB", (cols * len(dirs) * w, rows * h))
for i, f in enumerate(fs):
    for j, d in enumerate(dirs):
        t = Image.open(os.path.join(d, f)).convert("RGB").resize((w, h), Image.LANCZOS)
        ImageDraw.Draw(t).text((8, 6), "%s  %s" % (os.path.basename(d.rstrip("/")), f[:-4]), fill=(255, 255, 255))
        im.paste(t, (((i % cols) * len(dirs) + j) * w, (i // cols) * h))
im.save(out, quality=90)
print(out, len(fs))
