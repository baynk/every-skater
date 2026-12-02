#!/usr/bin/env python3
"""Labelled candidate sheet from library thumbnails (Poly Haven / ambientCG).

usage: cand_sheet.py OUT.jpg [--cell 200] [--cols 8] [--flat] ph:brick_floor acg:Bricks097 ...
--flat uses the flat albedo preview instead of the rendered sphere/plane thumbnail.
Thumbnails are cached under work/assets/thumbs (untrusted data, only opened with Pillow).
"""
import argparse, io, json, os, sys, time, urllib.request
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CACHE = os.path.join(ROOT, "work/assets/thumbs")
UA = {"User-Agent": "asset-scout/1.0"}
PH = {}
for t in ("textures", "hdris", "models"):
    PH.update(json.load(open(os.path.join(ROOT, "assets_src/_catalog/polyhaven/%s.json" % t))))
ACG = {a["id"]: a for a in json.load(open(os.path.join(ROOT, "assets_src/_catalog/ambientcg/all.json")))}


def fetch(url, path):
    if os.path.exists(path) and os.path.getsize(path) > 200:
        return True
    os.makedirs(os.path.dirname(path), exist_ok=True)
    for i in range(3):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=40) as r:
                data = r.read()
            open(path, "wb").write(data)
            time.sleep(0.12)
            return True
        except Exception as e:
            err = e
            time.sleep(1.0)
    print("fail", url, err, file=sys.stderr)
    return False


def thumb(ref, flat):
    src, aid = ref.split(":", 1)
    if src == "ph":
        a = PH.get(aid)
        if flat and a and a.get("type") == 1:
            f = fetch_files(aid)
            m = None
            for k in ("Diffuse", "diffuse", "col", "Color", "col_01", "col_1", "coll1"):
                if k in f:
                    m = f[k]["1k"]["jpg"]["url"]; break
            if m:
                p = os.path.join(CACHE, "ph_flat", aid + ".jpg")
                if fetch(m, p): return p
        u = a["thumbnail_url"].replace("width=256&height=256", "width=384&height=384") if a else None
        p = os.path.join(CACHE, "ph", aid + ".webp")
        return p if u and fetch(u, p) else None
    if src == "acg":
        a = ACG.get(aid)
        if flat:
            u = "https://f003.backblazeb2.com/file/ambientCG-Web/media/surface-preview/%s/%s_SQ_Color.jpg" % (aid, aid)
            p = os.path.join(CACHE, "acg_flat", aid + ".jpg")
            if fetch(u, p): return p
        u = a["img"].get("256-JPG-FFFFFF") if a else None
        p = os.path.join(CACHE, "acg", aid + ".jpg")
        return p if u and fetch(u, p) else None
    if src == "file":
        return aid


def fetch_files(aid):
    p = os.path.join(ROOT, "assets_src/_catalog/polyhaven/files", aid + ".json")
    if not os.path.exists(p):
        fetch("https://api.polyhaven.com/files/" + aid, p)
    return json.load(open(p))


def font(size):
    for p in ("/System/Library/Fonts/Helvetica.ttc", "/System/Library/Fonts/Menlo.ttc"):
        try:
            return ImageFont.truetype(p, size)
        except OSError:
            pass
    return ImageFont.load_default()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out"); ap.add_argument("refs", nargs="+")
    ap.add_argument("--cell", type=int, default=200); ap.add_argument("--cols", type=int, default=8)
    ap.add_argument("--flat", action="store_true"); ap.add_argument("--q", type=int, default=82)
    a = ap.parse_args()
    f = font(max(11, a.cell // 15))
    lab = f.size + 8
    n = len(a.refs); rows = (n + a.cols - 1) // a.cols
    sheet = Image.new("RGB", (a.cols * a.cell, rows * (a.cell + lab)), (24, 24, 24))
    d = ImageDraw.Draw(sheet)
    for i, ref in enumerate(a.refs):
        x, y = (i % a.cols) * a.cell, (i // a.cols) * (a.cell + lab)
        p = thumb(ref, a.flat)
        if p:
            try:
                im = Image.open(p).convert("RGBA")
                bg = Image.new("RGBA", im.size, (200, 200, 200, 255)); bg.alpha_composite(im); im = bg.convert("RGB")
                s = min(a.cell / im.width, a.cell / im.height) if not a.flat else max(a.cell / im.width, a.cell / im.height)
                im = im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS)
                im = im.crop((0, 0, min(im.width, a.cell), min(im.height, a.cell)))
                sheet.paste(im, (x + (a.cell - im.width) // 2, y + lab))
            except Exception as e:
                d.text((x + 4, y + 40), "bad image", fill=(255, 80, 80), font=f); print(ref, e, file=sys.stderr)
        else:
            d.text((x + 4, y + 40), "no thumb", fill=(255, 80, 80), font=f)
        name = ref.split(":", 1)[1].split("/")[-1]
        extra = ""
        if ref.startswith("ph:") and PH.get(name, {}).get("dimensions"):
            extra = " %.1fm" % (PH[name]["dimensions"][0] / 1000)
        if ref.startswith("acg:") and ACG.get(name):
            mm = ACG[name]["method"]; dm = ACG[name]["dim"][0]
            extra = {"PBRPhotogrammetry": " P", "PBRProcedural": " proc", "PBRApproximated": " A"}.get(mm, "") + (" %.1fm" % (dm / 100) if dm else "")
        d.text((x + 3, y + 3), (name + extra)[:int(a.cell / (f.size * 0.52))], fill=(255, 255, 255), font=f)
    sheet.save(a.out, quality=a.q)
    print(a.out, sheet.size, n)


main()
