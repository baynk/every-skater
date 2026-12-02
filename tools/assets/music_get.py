#!/usr/bin/env python3
"""Fetch one original file from an archive.org item into its own folder.  usage: music_get.py SLUG ITEM "exact file name" ...triples"""
import os, ssl, sys, time, urllib.parse, urllib.request
import certifi
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); CTX = ssl.create_default_context(cafile=certifi.where())
a = sys.argv[1:]
for slug, item, name in zip(a[0::3], a[1::3], a[2::3]):
    d = f"{ROOT}/assets_src/music/{slug}"; os.makedirs(d, exist_ok=True); out = f"{d}/{slug}{os.path.splitext(name)[1].lower()}"
    if os.path.exists(out): print("have", out); continue
    u = f"https://archive.org/download/{item}/{urllib.parse.quote(name)}"; t = time.time()
    try:
        with urllib.request.urlopen(urllib.request.Request(u, headers={"User-Agent": "asset-scout/1.0"}), timeout=120, context=CTX) as r, open(out + ".part", "wb") as f:
            while b := r.read(1 << 20): f.write(b)
        os.replace(out + ".part", out); print("ok", slug, round(os.path.getsize(out) / 1e6, 1), "MB", round(time.time() - t), "s", flush=True)
    except Exception as e: print("FAIL", slug, u, e, flush=True)
    time.sleep(1)
