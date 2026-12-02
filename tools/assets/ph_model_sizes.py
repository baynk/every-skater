#!/usr/bin/env python3
"""Print glTF download sizes for the Poly Haven model picks (from the files API, cached)."""
import json, os, sys, time, urllib.request
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, ROOT + "/tools/assets")
from model_picks import PICKS
M = json.load(open(ROOT + "/assets_src/_catalog/polyhaven/models.json"))
tot = 0
for g, i, res in PICKS:
    if i not in M: print("MISSING", i); continue
    fp = f"{ROOT}/assets_src/_catalog/polyhaven/files/{i}.json"
    if not os.path.exists(fp):
        b = urllib.request.urlopen(urllib.request.Request(f"https://api.polyhaven.com/files/{i}", headers={"User-Agent": "asset-scout/1.0"}), timeout=60).read()
        open(fp, "wb").write(b); time.sleep(0.2)
    f = json.load(open(fp))
    e = f["gltf"].get(res) or f["gltf"][sorted(f["gltf"])[0]]
    e = e["gltf"]; n = e["size"] + sum(x["size"] for x in e["include"].values())
    tot += n
    print(f"{g:10s} {i:30s} {res} {M[i].get('polycount')} tris  {n/1e6:6.1f} MB")
print("total %.0f MB" % (tot / 1e6))
