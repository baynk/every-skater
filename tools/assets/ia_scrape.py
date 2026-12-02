#!/usr/bin/env python3
"""Scrape API wrapper (no 10k limit). usage: ia_scrape.py "QUERY" OUT.json [fields,comma]"""
import json, sys, time, urllib.parse, urllib.request
q, out = sys.argv[1], sys.argv[2]
fields = sys.argv[3] if len(sys.argv) > 3 else "identifier,title,creator,date,licenseurl,downloads,subject"
rows, cursor = [], None
while True:
    p = {"q": q, "fields": fields, "count": 5000}
    if cursor: p["cursor"] = cursor
    u = "https://archive.org/services/search/v1/scrape?" + urllib.parse.urlencode(p)
    for i in range(4):
        try:
            with urllib.request.urlopen(urllib.request.Request(u, headers={"User-Agent": "asset-scout/1.0"}), timeout=120) as r:
                d = json.load(r)
            break
        except Exception as e:
            err = e; time.sleep(5)
    else:
        sys.exit("failed %s" % err)
    rows += d["items"]; cursor = d.get("cursor")
    print(len(rows), d.get("total"), flush=True)
    if not cursor: break
    time.sleep(1)
json.dump(rows, open(out, "w"))
