#!/usr/bin/env python3
"""Write assets_src/hdri/<id>/manifest.json (author, licence, page, measurements).  usage: hdri_manifest.py MEAS.json HDRIDIR"""
import json, os, ssl, sys, time, urllib.request
import certifi
CTX = ssl.create_default_context(cafile=certifi.where())
M = {r["file"].rsplit("_", 1)[0]: r for r in json.load(open(sys.argv[1]))}
for i in sorted(os.listdir(sys.argv[2])):
    d = f"{sys.argv[2]}/{i}"
    if not os.path.isdir(d) or i not in M: continue
    j = json.load(urllib.request.urlopen(urllib.request.Request(f"https://api.polyhaven.com/info/{i}", headers={"User-Agent": "asset-scout/1.0"}), context=CTX, timeout=60))
    f = [x for x in os.listdir(d) if x.endswith(".hdr")][0]
    m = dict(id=i, file=f, source="Poly Haven", page=f"https://polyhaven.com/a/{i}", author=", ".join(j.get("authors", {})), licence="CC0 1.0", taken=time.strftime("%Y-%m-%d", time.gmtime(j["date_taken"])) if j.get("date_taken") else "", tags=j.get("tags"), categories=j.get("categories"), whitebalance=j.get("whitebalance"), evs=j.get("evs_cap"), backplates=j.get("backplates"), date=time.strftime("%Y-%m-%d"), **{k: v for k, v in M[i].items() if k != "file"})
    json.dump(m, open(d + "/manifest.json", "w"), indent=1); print(i, m["author"], m["taken"], m["categories"], m["tags"][:8], m["whitebalance"], m["evs"])
    time.sleep(.4)
