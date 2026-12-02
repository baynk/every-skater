#!/usr/bin/env python3
"""Download Poly Haven HDRIs.  usage: hdri_get.py RES OUTDIR ID...   (RES 1k/2k/4k, .hdr)"""
import json, os, sys, time, urllib.request
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
UA = {"User-Agent": "asset-scout/1.0"}


def get(u):
    for i in range(4):
        try:
            return urllib.request.urlopen(urllib.request.Request(u, headers=UA), timeout=180).read()
        except Exception as e:
            err = e; time.sleep(2 + 2 * i)
    raise err


res, out, ids = sys.argv[1], sys.argv[2], sys.argv[3:]
for i in ids:
    d = os.path.join(out, i); os.makedirs(d, exist_ok=True)
    p = os.path.join(d, f"{i}_{res}.hdr")
    if os.path.exists(p) and os.path.getsize(p) > 100000:
        continue
    fp = f"{ROOT}/assets_src/_catalog/polyhaven/files/{i}.json"
    try:
        if not os.path.exists(fp):
            os.makedirs(os.path.dirname(fp), exist_ok=True)
            open(fp, "wb").write(get(f"https://api.polyhaven.com/files/{i}"))
        f = json.load(open(fp))["hdri"][res]["hdr"]
        open(p, "wb").write(get(f["url"]))
        print(i, os.path.getsize(p) // 1024, "KB", flush=True)
    except Exception as e:
        print("FAIL", i, e, flush=True)
    time.sleep(0.3)
