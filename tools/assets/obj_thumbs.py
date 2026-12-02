#!/usr/bin/env python3
"""Sheet of Objaverse/Sketchfab thumbnails from objaverse_search.py output.  usage: obj_thumbs.py HITS.json OUT.jpg N label label ..."""
import concurrent.futures as cf, json, os, sys, urllib.request
from PIL import Image, ImageDraw
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
H = json.load(open(sys.argv[1])); out = sys.argv[2]; N = int(sys.argv[3]); labs = sys.argv[4:]
C = ROOT + "/work/assets/thumbs/obj"; os.makedirs(C, exist_ok=True)
cw, ch = 176, 100


def th(h):
    p = f"{C}/{h['uid']}.jpg"
    if not os.path.exists(p) and h.get("thumb"):
        try:
            open(p, "wb").write(urllib.request.urlopen(urllib.request.Request(h["thumb"], headers={"User-Agent": "asset-scout/1.0"}), timeout=30).read())
        except Exception as e:
            return None
    try: return Image.open(p).convert("RGB")
    except Exception: return None


rows = [(l, H[l][:N]) for l in labs]
S = Image.new("RGB", (N * cw, len(rows) * (ch + 26)), (18, 18, 18)); d = ImageDraw.Draw(S)
for r, (l, hs) in enumerate(rows):
    with cf.ThreadPoolExecutor(4) as ex: ims = list(ex.map(th, hs))
    for n, (h, im) in enumerate(zip(hs, ims)):
        x, y = n * cw, r * (ch + 26)
        if im: S.paste(im.resize((cw, ch)), (x, y + 26))
        d.text((x + 2, y), f"{l} {h['uid'][:6]} {h['lic']} {h['faces']//1000}k L{h['likes']}", fill=(255, 210, 140)); d.text((x + 2, y + 12), h["name"][:28].encode("ascii", "replace").decode(), fill=(220, 220, 220))
S.save(out, quality=80); print(out, S.size, os.path.getsize(out) // 1024)
