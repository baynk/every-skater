#!/usr/bin/env python3
"""Fetch chosen CC0/CC-BY Objaverse 1.0 objects (public mirror, no account), each in
its own directory with a small credit file.

  .venv/bin/python -I tools/char/fetch_objaverse.py [--size-only] UID=name [UID=name ...]
"""
import gzip, json, os, ssl, sys, urllib.request
import certifi
CTX = ssl.create_default_context(cafile=certifi.where())
BASE = "https://huggingface.co/datasets/allenai/objaverse/resolve/main/"
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
IDX = os.path.join(ROOT, "assets_src/characters/objaverse_index")
paths = json.load(gzip.open(IDX + "/meta/object-paths.json.gz", "rt"))
args = [a for a in sys.argv[1:] if not a.startswith("--")]
only = "--size-only" in sys.argv


def meta(uid):
    for l in open(IDX + "/hits.jsonl"):
        h = json.loads(l)
        if h["uid"] == uid:
            return h
    d = paths[uid].split("/")[1]
    p = f"{IDX}/meta/{d}.json.gz"
    m = json.load(gzip.open(p, "rt"))[uid]
    return dict(uid=uid, name=m["name"], lic=m["license"], user=m["user"]["username"], disp=m["user"]["displayName"], prof=m["user"]["profileUrl"],
                url=m["viewerUrl"], faces=m["faceCount"], desc=m.get("description", "")[:600], pub=m.get("publishedAt", "")[:10])


tot = 0
for a in args:
    uid, name = a.split("=")
    url = BASE + paths[uid]
    r = urllib.request.urlopen(urllib.request.Request(url, method="HEAD", headers={"User-Agent": "asset-fetch/1.0"}), timeout=60, context=CTX)
    n = int(r.headers.get("Content-Length") or 0); tot += n
    h = meta(uid)
    print(f"{n/1e6:8.1f} MB {name:28s} {h['lic']:4s} {h['name']} / {h['user']}", flush=True)
    if only:
        continue
    assert h["lic"] in ("by", "cc0"), h["lic"]
    d = os.path.join(ROOT, "assets_src/characters/objaverse", name)
    os.makedirs(d, exist_ok=True)
    p = os.path.join(d, name + ".glb")
    if not (os.path.exists(p) and os.path.getsize(p) == n):
        b = urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "asset-fetch/1.0"}), timeout=600, context=CTX).read()
        open(p, "wb").write(b)
    json.dump(h, open(os.path.join(d, "credit.json"), "w"), indent=1)
print(f"total {tot/1e6:.1f} MB")
