#!/usr/bin/env python3
"""Report licence, price and free-download state of Bandcamp album/track pages (read only).

usage: bandcamp_probe.py URL [URL...]   (an artist root lists its albums)
"""
import html, json, re, sys, time, urllib.request
UA = {"User-Agent": "Mozilla/5.0 (compatible; asset-scout/1.0)"}


def get(u):
    with urllib.request.urlopen(urllib.request.Request(u, headers=UA), timeout=40) as r:
        return r.read().decode("utf-8", "replace"), r.geturl()


def probe(u, depth=0):
    try:
        h, final = get(u)
    except Exception as e:
        print("ERR", u, e); return
    m = re.search(r'data-tralbum="([^"]+)"', h)
    if not m or not json.loads(html.unescape(m.group(1))).get("item_type"):
        links = sorted(set(re.findall(r'href="(/(?:album|track)/[^"?#]+)"', h)))
        base = re.match(r"https?://[^/]+", final).group(0)
        print("ROOT", final, len(links), "items:", ", ".join(links[:40]))
        return
    d = json.loads(html.unescape(m.group(1)))
    lic = re.search(r'<div id="license"[^>]*>(.*?)</div>', h, re.S)
    lic_t = re.sub(r"\s+", " ", re.sub(r"<[^>]+>", " ", lic.group(1))).strip() if lic else None
    lic_u = re.search(r'href="(https?://creativecommons[^"]+)"', lic.group(1)) if lic else None
    cur = d.get("current", {})
    print("PAGE", final)
    print("   title:", cur.get("title"), "| artist:", d.get("artist"), "| type:", d.get("item_type"), "| release:", (cur.get("release_date") or "")[:17])
    print("   licence:", lic_t, lic_u.group(1) if lic_u else None)
    print("   min_price:", cur.get("minimum_price"), "| require_email:", cur.get("require_email"), cur.get("require_email_0"), "| download_pref:", cur.get("download_pref"), "| free:", d.get("freeDownloadPage"), "| hasAudio:", d.get("hasAudio"))
    for t in d.get("trackinfo", []):
        print("     %s %s %.0fs lyrics=%s" % (t.get("track_num"), t.get("title"), t.get("duration") or 0, bool(t.get("has_lyrics"))))


for u in sys.argv[1:]:
    probe(u); time.sleep(1.5)
