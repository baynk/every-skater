#!/usr/bin/env python3
"""Convert the Bistro DDS textures we need to glTF-style PNG/JPG (normal green flipped to OpenGL, Specular = ORM).
usage: bistro_tex.py TEXDIR OUTDIR MAXPX MATERIAL..."""
import os, sys
import numpy as np
from PIL import Image
src, out, mx, mats = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4:]
os.makedirs(out, exist_ok=True)
for m in mats:
    info = []
    for kind in ("BaseColor", "Normal", "Specular", "Emissive"):
        p = f"{src}/{m}_{kind}.dds"
        if not os.path.exists(p): continue
        try:
            im = Image.open(p); im.load()
        except Exception as e:
            print("FAIL", p, e); continue
        fmt = im.mode
        if max(im.size) > mx: im = im.resize((im.width * mx // max(im.size), im.height * mx // max(im.size)), Image.LANCZOS)
        a = np.asarray(im)
        if kind == "BaseColor":
            alpha = a.shape[2] == 4 and a[..., 3].min() < 250
            info.append(f"alpha={alpha}")
            if alpha:
                # bleed colour under transparent texels so mips do not fringe
                rgb = a[..., :3].astype(np.float32); w = (a[..., 3:] > 100).astype(np.float32)
                acc, wa = rgb * w, w.copy()
                base = (acc.reshape(-1, 3).sum(0) / max(wa.sum(), 1))
                cur, cw = acc, wa
                fill = np.zeros_like(rgb); got = np.zeros_like(w)
                im_c, im_w = cur, cw
                lv = []
                while min(im_c.shape[:2]) > 2:
                    h, wd = im_c.shape[0] // 2 * 2, im_c.shape[1] // 2 * 2
                    c2 = im_c[:h, :wd].reshape(h // 2, 2, wd // 2, 2, 3).sum((1, 3)); w2 = im_w[:h, :wd].reshape(h // 2, 2, wd // 2, 2, 1).sum((1, 3))
                    lv.append((c2, w2)); im_c, im_w = c2, w2
                for c2, w2 in lv:
                    k = a.shape[0] // c2.shape[0]
                    up = np.repeat(np.repeat(c2 / np.maximum(w2, 1e-6), k, 0), k, 1)[: a.shape[0], : a.shape[1]]
                    uw = np.repeat(np.repeat((w2 > 0).astype(np.float32), k, 0), k, 1)[: a.shape[0], : a.shape[1]]
                    take = (uw > 0) & (got == 0); fill = np.where(take, up, fill); got = np.maximum(got, uw)
                rgb = np.where(w > 0, rgb, np.where(got > 0, fill, base))
                Image.fromarray(np.dstack([rgb.clip(0, 255).astype(np.uint8), a[..., 3]])).save(f"{out}/{m}_albedo.png")
            else:
                Image.fromarray(a[..., :3]).save(f"{out}/{m}_albedo.jpg", quality=92)
        elif kind == "Normal":
            n = a[..., :3].astype(np.float32) / 255 * 2 - 1
            z = np.sqrt(np.clip(1 - n[..., 0] ** 2 - n[..., 1] ** 2, 0, 1))
            n[..., 2] = z; n[..., 1] *= -1
            Image.fromarray(((n * .5 + .5) * 255).round().clip(0, 255).astype(np.uint8)).save(f"{out}/{m}_normal.png")
        elif kind == "Specular":
            Image.fromarray(a[..., :3]).save(f"{out}/{m}_orm.jpg", quality=92)
            info.append("ORM mean %s" % a[..., :3].reshape(-1, 3).mean(0).round(0).tolist())
        elif kind == "Emissive":
            Image.fromarray(a[..., :3]).save(f"{out}/{m}_emissive.jpg", quality=92)
        info.append(f"{kind}:{fmt}{im.size}")
    print(m, *info, flush=True)
