#!/usr/bin/env python3
"""Fetch the Objaverse picks (public Hugging Face mirror, no account).  Raw GLB + credit go to assets_src/models/<name>/raw/.
usage: get_obj_models.py [--size-only] [--max-mb 120] [name ...]"""
import gzip, json, os, ssl, sys, time, urllib.request
import certifi
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, ROOT + "/tools/assets")
from obj_picks import P
CTX = ssl.create_default_context(cafile=certifi.where())
BASE = "https://huggingface.co/datasets/allenai/objaverse/resolve/main/"
META = ROOT + "/assets_src/characters/objaverse_index/meta"
paths = json.load(gzip.open(META + "/object-paths.json.gz", "rt"))
hits = {}
for fn in ("obj_hits.json", "obj_hits2.json"):
    fp = ROOT + "/work/assets/" + fn
    if os.path.exists(fp):
        for hs in json.load(open(fp)).values():
            for h in hs: hits[h["uid"]] = h
args = [a for a in sys.argv[1:] if not a.startswith("--")]
size_only = "--size-only" in sys.argv
mx = 120.0
tot = 0
for name, (uid, ax, m, mt, tx, grp) in P.items():
    if args and name not in args: continue
    d = f"{ROOT}/assets_src/models/{name}"
    if os.path.exists(d + "/manifest.json") or os.path.exists(d + "/raw/model.glb"): continue
    url = BASE + paths[uid]
    try:
        r = urllib.request.urlopen(urllib.request.Request(url, method="HEAD", headers={"User-Agent": "asset-scout/1.0"}), timeout=60, context=CTX)
        mb = int(r.headers.get("Content-Length") or 0) / 1e6
    except Exception as e:
        print("FAIL head", name, e, flush=True); continue
    tot += mb
    h = hits.get(uid, {})
    print(f"{mb:7.1f} MB {name:26s} {h.get('lic')} {h.get('faces')} | {h.get('name','')[:40]} / {h.get('user')}", flush=True)
    if size_only or mb > mx: continue
    assert h.get("lic") in ("by", "cc0"), (name, h.get("lic"))
    os.makedirs(d + "/raw", exist_ok=True)
    for a in range(4):
        try:
            b = urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "asset-scout/1.0"}), timeout=300, context=CTX).read()
            open(d + "/raw/model.glb", "wb").write(b); break
        except Exception as e:
            print("retry", name, e, flush=True); time.sleep(3)
    json.dump(dict(id=uid, name=h.get("name"), group=grp, source="Objaverse 1.0 (Sketchfab)", page=h.get("url"), author=h.get("user"), licence={"by": "CC BY 4.0", "cc0": "CC0 1.0"}[h["lic"]], date=time.strftime("%Y-%m-%d"), faces_source=h.get("faces"), desc=h.get("desc", "")[:300], tags=h.get("tags", "")), open(d + "/raw/credit.json", "w"), indent=1)
    time.sleep(0.3)
print("total MB %.0f" % tot)
