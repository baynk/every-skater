#!/usr/bin/env python3
"""Label and tile the Blender thumbnails.  usage: model_sheet.py OUTPREFIX MODELSDIR RENDERDIR [per_sheet] ; groups are read from each manifest."""
import json, os, sys
from PIL import Image, ImageDraw, ImageFont
pre, mdir, rdir = sys.argv[1:4]; per = int(sys.argv[4]) if len(sys.argv) > 4 else 36
F = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 13); C = 300; COLS = 6
order = ["waterworks", "railway", "street", "light", "crates", "skaters", "litter", "trees", "plants", "rocks", "backdrop"]
it = []
for n in sorted(os.listdir(mdir)):
    p = f"{mdir}/{n}/manifest.json"
    if not os.path.exists(p): continue
    m = json.load(open(p)); j = f"{rdir}/{n}.json"
    s = json.load(open(j)) if os.path.exists(j) else {}
    it.append((order.index(m["group"]) if m.get("group") in order else 99, n, m, s))
it.sort(key=lambda x: (x[0], x[1]))
pages = [it[i:i + per] for i in range(0, len(it), per)]
for k, pg in enumerate(pages, 1):
    rows = -(-len(pg) // COLS)
    S = Image.new("RGB", (COLS * C, rows * (C + 34)), (14, 14, 14)); d = ImageDraw.Draw(S)
    for i, (_, n, m, s) in enumerate(pg):
        x, y = (i % COLS) * C, (i // COLS) * (C + 34)
        fp = f"{rdir}/{n}.jpg"
        if os.path.exists(fp): S.paste(Image.open(fp).resize((C - 2, C - 2)), (x, y + 34))
        t = s.get("tris") or m.get("tris") or m.get("tris_placed") or 0
        dim = s.get("dims") or m.get("dims_m") or []
        lic = "CC0" if "CC0" in m.get("licence", "") else m.get("licence", "").replace("CC ", "").replace(" 4.0", "")
        d.text((x + 3, y + 2), f"{n}  [{m.get('group')}]"[:44], fill=(255, 220, 160), font=F)
        d.text((x + 3, y + 17), f"{t/1000:.1f}k tris  {s.get('tex_max') or m.get('tex_max')}px  {lic}  " + "x".join(f"{v:.2g}" for v in dim) + " m", fill=(200, 200, 200), font=F)
    out = f"{pre}_{k}.jpg"; q = 84
    while True:
        S.save(out, quality=q, optimize=True)
        if os.path.getsize(out) < 690 * 1024 or q < 40: break
        q -= 5
    print(out, S.size, os.path.getsize(out) // 1024, "KB q", q, len(pg))
