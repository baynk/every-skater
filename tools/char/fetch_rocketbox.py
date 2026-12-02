#!/usr/bin/env python3
"""Fetch chosen Microsoft Rocketbox avatars (MIT) file by file from GitHub raw.

  .venv/bin/python -I tools/char/fetch_rocketbox.py OUTROOT NAME [NAME ...]
"""
import json, os, ssl, sys, urllib.request
try:
    import certifi
    CTX = ssl.create_default_context(cafile=certifi.where())
except ImportError:
    CTX = ssl.create_default_context(cafile="/etc/ssl/cert.pem")
TREE = "https://api.github.com/repos/microsoft/Microsoft-Rocketbox/git/trees/master?recursive=1"
RAW = "https://raw.githubusercontent.com/microsoft/Microsoft-Rocketbox/master/"


def get(u, t=180):
    return urllib.request.urlopen(urllib.request.Request(u, headers={"User-Agent": "asset-fetch/1.0"}), timeout=t, context=CTX).read()


root, names = sys.argv[1], sys.argv[2:]
tree = json.loads(get(TREE))["tree"]
for n in names:
    for t in tree:
        p = t["path"]
        if t["type"] != "blob" or not p.startswith("Assets/Avatars/") or ("/" + n + "/") not in p or p.endswith(".png.meta"):
            continue
        if p.endswith(".meta"):
            continue
        rel = p.split("/" + n + "/", 1)[1]
        out = os.path.join(root, n, rel)
        if os.path.exists(out) and os.path.getsize(out) == t["size"]:
            continue
        os.makedirs(os.path.dirname(out), exist_ok=True)
        for a in range(4):
            try:
                b = get(RAW + p); break
            except Exception as e:
                print("retry", p, e, flush=True)
        open(out, "wb").write(b)
    print("done", n, flush=True)
