#!/usr/bin/env python3
"""Page through the ambientCG v2 API (CC0 library) and save a compact catalogue.

usage: fetch_acg_catalog.py OUT.json
"""
import json, sys, time, urllib.request

out = sys.argv[1]
UA = {"User-Agent": "asset-scout/1.0"}
rows = []
offset = 0
while True:
    u = ("https://ambientcg.com/api/v2/full_json?limit=100&offset=%d"
         "&include=downloadData,tagData,displayData,dimensionsData,imageData" % offset)
    for attempt in range(4):
        try:
            with urllib.request.urlopen(urllib.request.Request(u, headers=UA), timeout=60) as r:
                d = json.load(r)
            break
        except Exception as e:
            print("retry", offset, e, file=sys.stderr); time.sleep(5)
    else:
        sys.exit("failed")
    for a in d["foundAssets"]:
        dl = {}
        for f in (a.get("downloadFolders") or {}).values():
            for c in (f.get("downloadFiletypeCategories") or {}).values():
                for x in c.get("downloads", []):
                    dl[x["attribute"] + ":" + x["filetype"]] = [x["fileName"], x["size"]]
        rows.append({"id": a["assetId"], "type": a["dataType"], "method": a["creationMethod"],
                     "tags": a.get("tags", []), "cat": a.get("displayCategory"), "rel": a.get("releaseDate"),
                     "dl_count": a.get("downloadCount"), "dim": [a.get("dimensionX"), a.get("dimensionY"), a.get("dimensionZ")],
                     "downloads": dl, "img": (a.get("previewImage") or {})})
    print(offset, len(d["foundAssets"]), d["numberOfResults"], flush=True)
    if len(d["foundAssets"]) == 0 or offset + len(d["foundAssets"]) >= d["numberOfResults"]:
        break
    offset += len(d["foundAssets"])
    time.sleep(1.2)
json.dump(rows, open(out, "w"))
print(len(rows), "assets")
