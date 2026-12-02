#!/usr/bin/env python3
"""Search archive.org audio items by open licence (CC BY, CC BY-SA, CC0/PD) and subject.

usage: ia_search.py "EXTRA QUERY" [--rows 60] [--sort downloads|date|avg_rating] [--lic by,bysa,cc0] [--json OUT]
"""
import argparse, json, sys, time, urllib.parse, urllib.request
UA = {"User-Agent": "asset-scout/1.0"}
LIC = {
    "by": 'licenseurl:(*creativecommons.org\\/licenses\\/by\\/*)',
    "bysa": 'licenseurl:(*creativecommons.org\\/licenses\\/by-sa\\/*)',
    "cc0": 'licenseurl:(*creativecommons.org\\/publicdomain\\/zero\\/*)',
    "pd": 'licenseurl:(*creativecommons.org\\/publicdomain\\/mark\\/* OR *creativecommons.org\\/licenses\\/publicdomain*)',
}


def search(q, rows=60, sort="downloads", page=1):
    p = [("q", q), ("rows", rows), ("page", page), ("output", "json"), ("sort[]", sort + " desc")]
    for f in ("identifier", "title", "creator", "date", "licenseurl", "downloads", "subject", "avg_rating", "collection", "item_size"):
        p.append(("fl[]", f))
    u = "https://archive.org/advancedsearch.php?" + urllib.parse.urlencode(p)
    for i in range(4):
        try:
            with urllib.request.urlopen(urllib.request.Request(u, headers=UA), timeout=90) as r:
                return json.load(r)["response"]
        except Exception as e:
            err = e; time.sleep(4)
    raise SystemExit("search failed: %s" % err)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("q"); ap.add_argument("--rows", type=int, default=60); ap.add_argument("--sort", default="downloads")
    ap.add_argument("--lic", default="by,bysa,cc0"); ap.add_argument("--json"); ap.add_argument("--page", type=int, default=1)
    a = ap.parse_args()
    lic = " OR ".join(LIC[x] for x in a.lic.split(","))
    r = search("mediatype:audio AND (%s) AND (%s)" % (lic, a.q), a.rows, a.sort, a.page)
    print("found", r["numFound"])
    for d in r["docs"]:
        l = d.get("licenseurl", ""); l = l if isinstance(l, str) else l[0]
        l = l.replace("http://", "").replace("https://", "").replace("creativecommons.org/licenses/", "").replace("creativecommons.org/publicdomain/", "").strip("/")
        s = d.get("subject", ""); s = s if isinstance(s, str) else "; ".join(s)
        c = d.get("creator", ""); c = c if isinstance(c, str) else "; ".join(c)
        col = d.get("collection", []); col = [col] if isinstance(col, str) else col
        t = d.get("title", ""); t = t if isinstance(t, str) else t[0]
        print("%7s %-8s %s | %s | %s | %s | %s | %s" % (d.get("downloads"), l[:10], d["identifier"], t[:70], c[:40], (d.get("date") or "")[:4], s[:110], ",".join(x for x in col if x not in ("audio", "opensource_audio", "community"))[:40]))
    if a.json:
        json.dump(r["docs"], open(a.json, "w"))


if __name__ == "__main__":
    main()
