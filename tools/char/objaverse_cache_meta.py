#!/usr/bin/env python3
"""Cache Objaverse 1.0 metadata (160 gz files, about 0.6 GB, open, no account) so
later searches run locally.   .venv/bin/python -I tools/char/objaverse_cache_meta.py OUTDIR"""
import os, ssl, sys, time, urllib.request
import certifi
CTX = ssl.create_default_context(cafile=certifi.where())
BASE = "https://huggingface.co/datasets/allenai/objaverse/resolve/main/"
out = sys.argv[1]
os.makedirs(out, exist_ok=True)
for name in ["object-paths.json.gz"] + ["metadata/000-%03d.json.gz" % i for i in range(160)]:
    p = os.path.join(out, os.path.basename(name))
    if os.path.exists(p):
        continue
    for a in range(5):
        try:
            b = urllib.request.urlopen(urllib.request.Request(BASE + name, headers={"User-Agent": "asset-scan/1.0"}), timeout=120, context=CTX).read()
            open(p + ".part", "wb").write(b); os.rename(p + ".part", p); break
        except Exception as e:
            print("retry", name, e, flush=True); time.sleep(4)
print("done")
