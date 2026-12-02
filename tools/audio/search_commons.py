#!/usr/bin/env python3
"""Search Wikimedia Commons for audio/video files; write metadata to JSON.

Usage: .venv/bin/python -I tools/audio/search_commons.py OUT.json TERM [TERM ...]
A TERM is passed to the search as given, once with filetype:audio and once with
filetype:video.
"""
import json, re, sys, time
import requests

API = "https://commons.wikimedia.org/w/api.php"
S = requests.Session()
S.headers["User-Agent"] = "sound-library-research/1.0"


def strip(html):
    return re.sub(r"\s+", " ", re.sub(r"<[^>]+>", "", html or "")).strip()


def search(term, ftype):
    out, cont = [], {}
    while True:
        p = dict(action="query", format="json", generator="search",
                 gsrsearch=f"{term} filetype:{ftype}", gsrnamespace=6, gsrlimit=50,
                 prop="imageinfo",
                 iiprop="url|size|mime|extmetadata|timestamp|user|mediatype")
        p.update(cont)
        for attempt in range(6):
            r = S.get(API, params=p, timeout=60)
            if r.status_code == 200:
                break
            time.sleep(5 * (attempt + 1))
        r.raise_for_status()
        d = r.json()
        for pg in d.get("query", {}).get("pages", {}).values():
            ii = (pg.get("imageinfo") or [{}])[0]
            em = ii.get("extmetadata", {})
            g = lambda k: strip(em.get(k, {}).get("value", ""))
            out.append(dict(title=pg["title"], url=ii.get("url"),
                            page=ii.get("descriptionurl"), mime=ii.get("mime"),
                            size=ii.get("size"), duration=ii.get("duration"),
                            width=ii.get("width"), height=ii.get("height"),
                            licence=g("LicenseShortName"), licence_url=g("LicenseUrl"),
                            artist=g("Artist"), credit=g("Credit"),
                            desc=g("ImageDescription")[:400], date=g("DateTimeOriginal"),
                            cats=g("Categories")[:400], term=term))
        if "continue" not in d or len(out) >= 400:
            return out
        cont = d["continue"]
        time.sleep(0.3)


def main():
    out, terms = sys.argv[1], sys.argv[2:]
    try:
        seen = {x["title"]: x for x in json.load(open(out))}
    except FileNotFoundError:
        seen = {}
    for t in terms:
        for ft in ("audio", "video"):
            try:
                res = search(t, ft)
            except Exception as e:
                print("ERR", t, ft, e)
                continue
            n0 = len(seen)
            for x in res:
                seen.setdefault(x["title"], x)
            print(f"{t!r} {ft}: {len(res)} hits, {len(seen)-n0} new", flush=True)
            time.sleep(0.3)
    json.dump(list(seen.values()), open(out, "w"), indent=1, ensure_ascii=False)


if __name__ == "__main__":
    main()
