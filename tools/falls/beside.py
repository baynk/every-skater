#!/usr/bin/env python3
"""One of our falls (a strip of tests/t26_strip.gd, the game's own camera) over the fall of a player in THPS 3+4 and a real one, each at the same times after
it began:  .venv/bin/python tools/falls/beside.py OUT.jpg STRIP.jpg [STRIP2.jpg ...] [--step 0.15] [--n 14]
The clips: refs/clips (README.md there says whose they are); for looking, not for the game."""
import io, json, subprocess, sys
from PIL import Image, ImageDraw
REF = [("THPS 3+4 (PC)", "refs/clips/games/thps34-pc-c.mp4", 32.0, "1552:873:640:216"), ("a real slam (Mayhem, 2021)", "refs/clips/real/raw-mayhem-2021.mp4", 32.15, None),
       ("a real fall (Ilosaarirock)", "refs/clips/real/commons-ilosaarirock-best-trick.webm", 34.6, "iw*0.5:ih*0.5:iw*0.5:ih*0.2")]
a = sys.argv[1:]
opt = lambda k, d: float(a[a.index(k) + 1]) if k in a else d
out, strips = a[0], [x for x in a[1:] if x.endswith(".jpg")]
step, n = opt("--step", 0.15), int(opt("--n", 14))
W, H = 270, 203
rows = []


def put(name, pics):
    rows.append((name, [p.convert("RGB").resize((W, H), Image.LANCZOS) if p else Image.new("RGB", (W, H)) for p in pics]))


for s in strips:
    im, d = Image.open(s), json.load(open(s[:-4] + ".txt"))
    cw, ch = d["cell"]
    k0 = next(i for i, t in enumerate(d["times"]) if t >= 0)
    pics = []
    for j in range(n):
        t = j * step
        i = min(range(len(d["times"])), key=lambda i: abs((d["times"][i] if d["times"][i] >= 0 else -0.1 * (k0 - i)) - t))
        if abs(d["times"][i] - t) > step and t > 0.2:
            pics.append(None)
            continue
        x, y = (i % d["cols"]) * cw, (i // d["cols"]) * ch
        # (he is in the middle of the picture: the middle two thirds of it)
        w = cw * 0.62
        h = w * H / W
        pics.append(im.crop((int(x + cw / 2 - w / 2), int(y + ch * 0.53 - h / 2), int(x + cw / 2 + w / 2), int(y + ch * 0.53 + h / 2))))
    put("ours: " + s.split("/")[-1][:-4], pics)
for name, f, at, crop in REF:
    pics = []
    for j in range(n):
        vf = ["-vf", "crop=" + crop] if crop else []
        r = subprocess.run(["ffmpeg", "-v", "error", "-ss", "%.3f" % (at + j * step), "-i", f, "-frames:v", "1", *vf, "-f", "image2pipe", "-vcodec", "png", "-"], capture_output=True)
        if not r.stdout:
            pics.append(None)
            continue
        p = Image.open(io.BytesIO(r.stdout))
        w = min(p.size[0], p.size[1] * W / H)
        h = w * H / W
        x = (p.size[0] - w) / 2
        y = (p.size[1] - h) / 2
        pics.append(p.crop((int(x), int(y), int(x + w), int(y + h))))
    put(name, pics)
cols = 7
blocks = []
hh = (n + cols - 1) // cols
im = Image.new("RGB", (W * cols, sum(22 + H * hh for _ in rows)), (20, 20, 20))
d = ImageDraw.Draw(im)
y = 0
for name, pics in rows:
    d.text((6, y + 5), "%s, every %.2f s" % (name, step), fill=(255, 255, 255))
    y += 22
    for i, p in enumerate(pics):
        im.paste(p, ((i % cols) * W, y + (i // cols) * H))
    y += H * hh
im.save(out, quality=78)
print(out, im.size)
