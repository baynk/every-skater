#!/usr/bin/env python3
"""Labelled sheet of Poly Haven HDRI thumbnails.  usage: hdri_thumbs.py OUT.jpg IDS.txt [cols] [cellw]"""
import concurrent.futures as cf, io, json, os, sys, urllib.request
from PIL import Image, ImageDraw
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
H = json.load(open(f"{ROOT}/assets_src/_catalog/polyhaven/hdris.json"))
out, ids = sys.argv[1], open(sys.argv[2]).read().split()
cols = int(sys.argv[3]) if len(sys.argv) > 3 else 8
cw = int(sys.argv[4]) if len(sys.argv) > 4 else 210
cache = f"{ROOT}/work/assets/thumbs/hdri"; os.makedirs(cache, exist_ok=True)


def th(i):
    p = f"{cache}/{i}.png"
    if not os.path.exists(p):
        u = H[i]["thumbnail_url"].split("?")[0] + "?width=420"
        try:
            d = urllib.request.urlopen(urllib.request.Request(u, headers={"User-Agent": "asset-scout/1.0"}), timeout=40).read()
            open(p, "wb").write(d)
        except Exception as e:
            return i, None
    try:
        return i, Image.open(p).convert("RGB")
    except Exception:
        return i, None


with cf.ThreadPoolExecutor(4) as ex:
    ims = list(ex.map(th, ids))
ch = None
tiles = []
for i, im in ims:
    if im is None:
        im = Image.new("RGB", (cw, cw // 2), (60, 0, 0))
    im = im.resize((cw, int(im.height * cw / im.width)))
    ch = max(ch or 0, im.height)
    tiles.append((i, im))
ch += 14
rows = -(-len(tiles) // cols)
S = Image.new("RGB", (cols * cw, rows * ch), (20, 20, 20))
d = ImageDraw.Draw(S)
for n, (i, im) in enumerate(tiles):
    x, y = (n % cols) * cw, (n // cols) * ch
    S.paste(im, (x, y + 14))
    d.text((x + 2, y + 1), i[:34], fill=(230, 230, 230))
S.save(out, quality=82)
print(out, S.size, os.path.getsize(out) // 1024)
