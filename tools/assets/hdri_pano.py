#!/usr/bin/env python3
"""Tone-mapped strip of equirect HDRIs (upper 60%) with the sun marked.  usage: hdri_pano.py OUT.jpg MEAS.json DIR ID..."""
import json, os, sys
import numpy as np, cv2
from PIL import Image, ImageDraw
out, meas, d, ids = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:]
M = {r["file"].rsplit("_", 1)[0]: r for r in json.load(open(meas))}
cw = 840; tiles = []
for i in ids:
    f = [x for x in os.listdir(f"{d}/{i}") if x.endswith(".hdr")][0]
    im = cv2.imread(f"{d}/{i}/{f}", cv2.IMREAD_ANYDEPTH | cv2.IMREAD_COLOR)[..., ::-1]
    im = cv2.resize(im, (cw, cw // 2), interpolation=cv2.INTER_AREA)
    L = im @ np.array([0.2126, 0.7152, 0.0722], np.float32)
    k = 0.22 / np.exp(np.log(L[: cw // 4] + 1e-3).mean())
    x = np.clip(im * k, 0, None)
    x = (x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14)     # ACES fit
    x = np.clip(x, 0, 1) ** (1 / 2.2)
    t = Image.fromarray((x[: int(cw * .31)] * 255).astype(np.uint8))
    r = M[i]; dr = ImageDraw.Draw(t)
    sx, sy = r["sun_az"] / 360 * cw, (90 - r["sun_elev"]) / 180 * (cw // 2)
    dr.ellipse([sx - 9, sy - 9, sx + 9, sy + 9], outline=(255, 60, 60))
    lab = f'{i}  el {r["sun_elev"]}  sun {r["sun_cct"]}K  sun/sky {r["sun_to_sky_normal"]}'
    dr.rectangle([0, 0, 420, 13], fill=(0, 0, 0)); dr.text((3, 1), lab, fill=(255, 255, 255))
    tiles.append(t)
cols = 2; h = tiles[0].height + 3
S = Image.new("RGB", (cols * cw + 3, -(-len(tiles) // cols) * h), (15, 15, 15))
for n, t in enumerate(tiles): S.paste(t, ((n % cols) * (cw + 3), (n // cols) * h))
S.save(out, quality=84); print(out, S.size, os.path.getsize(out) // 1024)
