#!/usr/bin/env python3
"""List (and optionally fetch) an album or track the artist offers as a plain free download on Bandcamp (no email, no account).
usage: bandcamp_free.py PAGE_URL [--get FORMAT OUTDIR]      Refuses unless the page itself carries a freeDownloadPage link and a CC licence."""
import html, json, os, re, ssl, sys, time, urllib.request
import certifi
CTX = ssl.create_default_context(cafile=certifi.where())
UA = {"User-Agent": "Mozilla/5.0 (compatible; asset-scout/1.0)"}


def get(u):
    return urllib.request.urlopen(urllib.request.Request(u, headers=UA), timeout=120, context=CTX).read().decode("utf8", "replace")


url = sys.argv[1]
p = get(url)
m = re.search(r'data-tralbum="([^"]+)"', p)
T = json.loads(html.unescape(m.group(1)))
lic = re.findall(r'href="(https?://creativecommons\.org/[^"]+)"', p)
print("title:", T.get("current", {}).get("title"), "| artist:", T.get("artist"), "| licence links:", sorted(set(lic)))
print("free page:", T.get("freeDownloadPage"), "| require_email:", T.get("current", {}).get("require_email"), "| min price:", T.get("current", {}).get("minimum_price"), "| download_pref:", T.get("current", {}).get("download_pref"))
for t in T.get("trackinfo", []): print("   ", t.get("track_num"), t.get("title"), t.get("duration"))
if not T.get("freeDownloadPage") or not lic: sys.exit("not a plain free CC download; stopping")
d = get(T["freeDownloadPage"])
m = re.search(r'data-blob="([^"]+)"', d)
B = json.loads(html.unescape(m.group(1)))
for it in B.get("digital_items", []):
    print("item:", it.get("title"), it.get("artist"), {k: v.get("size_mb") for k, v in it.get("downloads", {}).items()})
if "--get" in sys.argv:
    fmt, out = sys.argv[sys.argv.index("--get") + 1:][:2]
    os.makedirs(out, exist_ok=True)
    it = B["digital_items"][0]; u = it["downloads"][fmt]["url"]
    s = get(u.replace("/download/", "/statdownload/") + "&.rand=%d" % int(time.time() * 1000) + "&.vrs=1")
    m = re.search(r"\(\s*(\{.*\})\s*\)", s, re.S); j = json.loads(m.group(1) if m else re.search(r"\{.*\}", s, re.S).group(0))
    du = j.get("download_url") or j.get("retry_url") or u
    if du.startswith("//"): du = "https:" + du
    r = urllib.request.urlopen(urllib.request.Request(du, headers=UA), timeout=600, context=CTX)
    cd = r.headers.get("Content-Disposition", ""); ext = ".zip" if "zip" in (r.headers.get("Content-Type", "") + cd) else os.path.splitext(re.findall(r'filename="?([^";]+)', cd)[0])[1] if "filename" in cd else ".bin"
    fp = f"{out}/download{ext}"; n = 0
    with open(fp, "wb") as f:
        while True:
            b = r.read(1 << 20)
            if not b: break
            f.write(b); n += len(b)
    print("saved", fp, n / 1e6, "MB", r.headers.get("Content-Type"), cd[:120])
