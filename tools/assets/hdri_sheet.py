#!/usr/bin/env python3
"""Final HDRI sheet: tone-mapped sky strip + Blender ball/brick render per HDRI.  usage: hdri_sheet.py OUT.jpg MEAS.json HDRIDIR RENDERDIR ID..."""
import json, os, sys
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont
out, meas, hd, rd, ids = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5:]
M = {r["file"].rsplit("_", 1)[0]: r for r in json.load(open(meas))}
F = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 14)
W = 800; tiles = []
for i in ids:
    r = M[i]
    f = [x for x in os.listdir(f"{hd}/{i}") if x.endswith(".hdr")][0]
    im = cv2.imread(f"{hd}/{i}/{f}", cv2.IMREAD_ANYDEPTH | cv2.IMREAD_COLOR)[..., ::-1]
    im = cv2.resize(im, (W, W // 2), interpolation=cv2.INTER_AREA)
    L = im @ np.array([0.2126, 0.7152, 0.0722], np.float32)
    x = im * (0.22 / np.exp(np.log(L[: W // 4] + 1e-3).mean()))
    x = (x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14)
    x = (np.clip(x, 0, 1) ** (1 / 2.2) * 255).astype(np.uint8)[int(W * .04): int(W * .30)]
    t = Image.new("RGB", (W, 20 + x.shape[0] + 450), (18, 18, 18))
    t.paste(Image.fromarray(x), (0, 20))
    p = Image.open(f"{rd}/{i}.jpg").resize((W, 450)); t.paste(p, (0, 20 + x.shape[0]))
    d = ImageDraw.Draw(t)
    sx, sy = r["sun_az"] / 360 * W, 20 + (90 - r["sun_elev"]) / 180 * (W // 2) - int(W * .04)
    d.ellipse([sx - 8, sy - 8, sx + 8, sy + 8], outline=(255, 60, 60))
    d.text((4, 2), f"{i}   sun el {r['sun_elev']}  az {r['sun_az']}  peak {r['peak']:.0f}  sun {r['sun_cct']} K  sun:sky {r['sun_to_sky_normal']}", fill=(255, 220, 160), font=F)
    tiles.append(t)
cols = 2; h = tiles[0].height + 6
S = Image.new("RGB", (cols * W + 6, -(-len(tiles) // cols) * h), (10, 10, 10))
for n, t in enumerate(tiles): S.paste(t, ((n % cols) * (W + 6), (n // cols) * h))
q = 86
while True:
    S.save(out, quality=q, optimize=True)
    if os.path.getsize(out) < 690 * 1024 or q < 45: break
    q -= 5
print(out, S.size, os.path.getsize(out) // 1024, q)
