#!/usr/bin/env python3
"""Search Internet Archive with a permitted-licence filter.

Usage: .venv/bin/python -I tools/audio/search_ia.py OUT.json 'query' ['query' ...]
Keeps only items whose licenseurl is CC0 / CC BY / CC BY-SA / public-domain mark.
"""
import json, sys, time
import requests
S = requests.Session()
S.headers["User-Agent"] = "sound-library-research/1.0"


def ok(u):
    u = u or ""
    if "-nc" in u or "-nd" in u:
        return False
    return any(k in u for k in ("publicdomain", "licenses/by/", "licenses/by-sa/"))


def main():
    out, qs = sys.argv[1], sys.argv[2:]
    try:
        db = {x["identifier"]: x for x in json.load(open(out))}
    except FileNotFoundError:
        db = {}
    for q in qs:
        page, n, new = 1, 0, 0
        while True:
            for a in range(4):
                try:
                    r = S.get("https://archive.org/advancedsearch.php", params={
                        "q": q, "fl[]": ["identifier", "title", "licenseurl", "creator", "mediatype",
                                         "description", "date", "collection", "item_size"],
                        "rows": 500, "page": page, "output": "json"}, timeout=90)
                    r.raise_for_status()
                    d = r.json()["response"]
                    break
                except Exception as e:
                    print("retry", e)
                    time.sleep(6)
            else:
                break
            for x in d["docs"]:
                n += 1
                if ok(x.get("licenseurl")):
                    if x["identifier"] not in db:
                        new += 1
                        x["query"] = q
                        db[x["identifier"]] = x
            if page * 500 >= d["numFound"] or page >= 6:
                break
            page += 1
            time.sleep(0.7)
        print(f"{q!r}: {n} seen, {new} new permitted", flush=True)
        time.sleep(0.7)
    json.dump(list(db.values()), open(out, "w"), indent=1, ensure_ascii=False)


if __name__ == "__main__":
    main()
