#!/usr/bin/env python3
"""Fetch Wikimedia Commons files (originals) into assets_src/audio/wc_<slug>/ with source.json.

Usage: .venv/bin/python -I tools/audio/fetch_commons.py TITLES.txt   (one 'File:...' title per line)
"""
import datetime, hashlib, json, re, subprocess, sys, time
from pathlib import Path
import requests
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets_src/audio"
S = requests.Session()
S.headers["User-Agent"] = "sound-library-research/1.0"


def strip(h):
    return re.sub(r"\s+", " ", re.sub(r"<[^>]+>", "", h or "")).strip()


def ok(l):
    l = l or ""
    return bool(re.match(r"(CC0|CC BY(-SA)? \d|Public domain|PDM)", l)) and "NC" not in l and "ND" not in l


for t in [x.strip() for x in open(sys.argv[1]) if x.strip() and not x.startswith("#")]:
    slug = re.sub(r"[^A-Za-z0-9]+", "_", t[5:].rsplit(".", 1)[0]).strip("_")[:60]
    d = OUT / f"wc_{slug}"
    if (d / "source.json").exists():
        continue
    for a in range(5):
        r = S.get("https://commons.wikimedia.org/w/api.php", params=dict(
            action="query", format="json", titles=t, prop="imageinfo",
            iiprop="url|size|mime|extmetadata|sha1"), timeout=60)
        if r.status_code == 200:
            break
        time.sleep(6 * (a + 1))
    pg = list(r.json()["query"]["pages"].values())[0]
    if "imageinfo" not in pg:
        print("MISSING", t, flush=True)
        continue
    ii = pg["imageinfo"][0]
    em = ii["extmetadata"]
    g = lambda k: strip(em.get(k, {}).get("value", ""))
    rec = dict(source_id=f"wc_{slug}", site="commons.wikimedia.org", page=ii["descriptionurl"], title=t,
               author=g("Artist"), credit=g("Credit"), description=g("ImageDescription")[:600],
               licence=g("LicenseShortName"), licence_url=g("LicenseUrl"),
               retrieved=datetime.date.today().isoformat(), commons_sha1=ii["sha1"])
    d.mkdir(parents=True, exist_ok=True)
    if not ok(rec["licence"]):
        rec["refused"] = "licence not permitted"
        json.dump(rec, open(d / "source.json", "w"), indent=1, ensure_ascii=False)
        print("REFUSED", t, rec["licence"], flush=True)
        continue
    url = ii["url"].split("?")[0]
    name = slug + "." + url.rsplit(".", 1)[-1]
    for a in range(3):
        try:
            with S.get(url, stream=True, timeout=180) as r:
                if r.status_code == 429:  # slow down, as the server asks
                    w = int(r.headers.get("Retry-After") or 0) or 120 * (a + 1)
                    print("  429, waiting", min(w, 600), t, flush=True)
                    time.sleep(min(w, 600))
                    continue
                r.raise_for_status()
                h = hashlib.sha256()
                with open(d / name, "wb") as fo:
                    for b in r.iter_content(1 << 20):
                        fo.write(b)
                        h.update(b)
            break
        except Exception as e:
            print("  retry", t, e, flush=True)
            time.sleep(15 * (a + 1))
    else:
        continue
    q = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "a:0", "-show_entries",
                        "stream=codec_name,sample_rate,channels:format=duration", "-of", "json", str(d / name)],
                       capture_output=True, text=True)
    try:
        j = json.loads(q.stdout)
        pr = dict(j["streams"][0], duration=float(j["format"]["duration"]))
    except Exception:
        pr = "no audio stream"
    rec["files"] = [dict(file=name, url=url, sha256=h.hexdigest(), kind="original", probe=pr)]
    json.dump(rec, open(d / "source.json", "w"), indent=1, ensure_ascii=False)
    print(t, "|", rec["licence"], "|", rec["author"][:40], "|", pr, flush=True)
    time.sleep(25)
