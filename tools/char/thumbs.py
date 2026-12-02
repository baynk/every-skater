#!/usr/bin/env python3
"""Contact sheet of thumbnails for Objaverse hits.

  .venv/bin/python -I tools/char/thumbs.py OUT.jpg UID [UID ...]
"""
import io, json, os, ssl, sys, urllib.request
from concurrent.futures import ThreadPoolExecutor
import certifi
from PIL import Image, ImageDraw
CTX = ssl.create_default_context(cafile=certifi.where())
IDX = "assets_src/characters/objaverse_index"
H = {}
for l in open(IDX + "/hits.jsonl"):
    h = json.loads(l); H[h["uid"]] = h
out, uids = sys.argv[1], sys.argv[2:]
os.makedirs(IDX + "/thumbs", exist_ok=True)


def load(u):
    p = f"{IDX}/thumbs/{u}.jpg"
    if not os.path.exists(p):
        try:
            b = urllib.request.urlopen(urllib.request.Request(H[u]["thumb"], headers={"User-Agent": "Mozilla/5.0"}), timeout=40, context=CTX).read()
            im = Image.open(io.BytesIO(b)).convert("RGB"); im.thumbnail((640, 640)); im.save(p, quality=85)
        except Exception as e:
            return u, None, str(e)
    return u, Image.open(p).convert("RGB"), ""


with ThreadPoolExecutor(4) as ex:
    R = list(ex.map(load, uids))
W, T = 380, 214
cols = 5
rows = (len(R) + cols - 1) // cols
S = Image.new("RGB", (cols * W, rows * (T + 30)), "white")
d = ImageDraw.Draw(S)
for i, (u, im, err) in enumerate(R):
    x, y = (i % cols) * W, (i // cols) * (T + 30)
    if im is not None:
        im = im.copy(); im.thumbnail((W, T)); S.paste(im, (x + (W - im.width) // 2, y))
    d.text((x + 3, y + T + 1), f"{i} {u[:8]} {H[u]['lic']} f{H[u]['faces']}", fill=(200, 0, 0))
    d.text((x + 3, y + T + 14), f"{(H[u]['name'] or '')[:34]} / {H[u]['user']} {err[:20]}", fill=(0, 0, 0))
S.save(out, quality=82)
print(out, S.size, len(R))
