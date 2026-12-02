#!/usr/bin/env python3
"""Getting up, over the real one (raw-mayhem-2021, 33.10 s: forearms down, to 34.6 s: he goes on), ten pictures a second:
   .venv/bin/python tools/falls/getup_sheet.py OUT.jpg STRIP.jpg:T0 [STRIP.jpg:T0 ...] [--n 17] [--w 210]
STRIP.jpg with its STRIP.txt (t26_strip.gd, t26_film.gd's sheets have none: ten columns, a picture every tenth from -0.29 s); T0: when he begins to get up."""
import io, json, os, subprocess, sys
from PIL import Image, ImageDraw
a = sys.argv[1:]
opt = lambda k, d: int(a[a.index(k) + 1]) if k in a else d
out = a[0]
n, W = opt("--n", 17), opt("--w", 210)
rows = []
for s in [x for x in a[1:] if ".jpg" in x]:
    f, t0 = s.rsplit(":", 1); t0 = -1.0 if t0 == "rise" else float(t0)
    im = Image.open(f); txt = f[:-4] + ".txt"
    if os.path.exists(txt):
        d = json.load(open(txt)); cw, ch = d["cell"]; cols = d["cols"]; T = d["times"]; t0 = d["rises"] - 0.1 if t0 < 0 else t0
    else:
        cols = 10; cw = im.width // cols; ch = cw * 195 // 260; T = [-0.29 + 0.1 * i for i in range(cols * (im.height // ch))]
    H = W * ch // cw
    pics = []
    for j in range(n):
        t = t0 + j * 0.1
        i = min(range(len(T)), key=lambda i: abs(T[i] - t))
        p = im.crop((i % cols * cw, i // cols * ch, i % cols * cw + cw, i // cols * ch + ch)).resize((W, H), Image.LANCZOS)
        pics.append(p)
    rows.append(("ours: %s, from %.2f s after the fall" % (os.path.basename(f)[:-4], t0), pics))
pics = []
for j in range(n):
    r = subprocess.run(["ffmpeg", "-v", "error", "-ss", "%.3f" % (33.10 + j * 0.1), "-i", "refs/clips/real/raw-mayhem-2021.mp4", "-frames:v", "1", "-vf", "crop=iw*0.52:ih*0.72:iw*0.16:ih*0.26,scale=420:-1", "-f", "image2pipe", "-vcodec", "mjpeg", "-"], capture_output=True)
    p = Image.open(io.BytesIO(r.stdout)).convert("RGB"); pics.append(p.resize((W, W * p.height // p.width), Image.LANCZOS))
rows.append(("a real one (raw-mayhem-2021)", pics))
cols = (n + 1) // 2 if n > 12 else n
hh = [sum(((len(p) + cols - 1) // cols) * p[0].height for _ in [0]) + 18 for _, p in rows]
im = Image.new("RGB", (W * cols, sum(hh)), (20, 20, 20)); d = ImageDraw.Draw(im); y = 0
for (name, p), h in zip(rows, hh):
    d.text((4, y + 3), name, fill=(255, 255, 255)); y0 = y + 18
    for k, q in enumerate(p): im.paste(q, (k % cols * W, y0 + k // cols * q.height))
    y += h
im.save(out, quality=82); print(out, im.size)
