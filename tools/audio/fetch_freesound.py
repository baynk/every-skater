#!/usr/bin/env python3
"""Fetch Freesound sounds politely: read the sound page for the licence, then download
the lossless FSD50K copy if there is one, else the public HQ preview (ogg).

Usage: .venv/bin/python -I tools/audio/fetch_freesound.py IDS.txt [--again]
--again also fetches ids whose media prune.py deleted.
IDS.txt: one Freesound id per line (text after # ignored).
Each sound goes to assets_src/audio/fs_<id>/ with source.json. Only CC0, CC BY,
CC BY-SA and public domain are downloaded; others are recorded as refused.
Search/browse paths are never requested (robots.txt disallows them).
"""
import csv, datetime, hashlib, html, json, re, subprocess, sys, time
from pathlib import Path
import requests

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets_src/audio"
S = requests.Session()
S.headers["User-Agent"] = "sound-library-research/1.0"
OK = (("publicdomain/zero", "CC0 1.0"), ("licenses/by/4.0", "CC BY 4.0"),
      ("licenses/by/3.0", "CC BY 3.0"), ("licenses/by-sa/4.0", "CC BY-SA 4.0"),
      ("licenses/by-sa/3.0", "CC BY-SA 3.0"), ("publicdomain/mark", "Public domain"))


def fsd_split():
    d = {}
    for n in ("dev", "eval"):
        for k in json.load(open(OUT / f"_index_fsd50k/{n}_clips_info_FSD50K.json")):
            d[k] = n
    return d


def get(url, stream=False, tries=4):
    for a in range(tries):
        try:
            r = S.get(url, timeout=90, stream=stream)
            if r.status_code == 200:
                return r
            if r.status_code in (403, 404, 410):
                return r
        except requests.RequestException as e:
            print("  retry", e)
        time.sleep(4 * (a + 1))
    return r


def meta(page):
    def og(p):
        m = re.search(r'<meta property="og:%s" content="([^"]*)"' % re.escape(p), page)
        return html.unescape(m.group(1)) if m else None
    lic = None
    m = re.search(r'href="(https?://creativecommons\.org/[^"]+)"', page)
    if m:
        lic = m.group(1)
    prev = sorted(set(re.findall(r'https://cdn\.freesound\.org/previews/[^"\']+', page)))
    dur = re.search(r'data-duration="([\d.]+)"', page)
    sr = re.search(r'data-samplerate="([\d.]+)"', page)
    # description block
    d = re.search(r'<div id="soundDescriptionSection"[^>]*>(.*?)</div>', page, re.S)
    desc = og("description")
    return dict(title=og("title"), desc=desc, lic=lic, prev=prev,
                duration=float(dur.group(1)) if dur else None,
                samplerate=float(sr.group(1)) if sr else None)


def main():
    split = fsd_split()
    again = "--again" in sys.argv
    ids = [l.split("#")[0].strip() for l in open(sys.argv[1])]
    ids = [i for i in ids if i]
    for n, i in enumerate(ids):
        d = OUT / f"fs_{i}"
        if (d / "source.json").exists() and not (again and json.load(open(d / "source.json")).get("pruned")):
            continue
        r = get(f"https://freesound.org/s/{i}/")
        if r.status_code != 200:
            print(i, "page", r.status_code, flush=True)
            continue
        m = meta(r.text)
        user = re.search(r"/people/([^/]+)/sounds/", r.url)
        name = None
        for k, v in OK:
            if m["lic"] and k in m["lic"]:
                name = v
        rec = dict(source_id=f"fs_{i}", site="freesound.org", page=r.url,
                   author=user.group(1) if user else None, title=m["title"],
                   description=m["desc"], licence=name, licence_url=m["lic"],
                   retrieved=datetime.date.today().isoformat(),
                   page_duration=m["duration"], page_samplerate=m["samplerate"])
        d.mkdir(parents=True, exist_ok=True)
        if not name:
            rec["refused"] = "licence not permitted"
            json.dump(rec, open(d / "source.json", "w"), indent=1, ensure_ascii=False)
            print(i, "REFUSED", m["lic"], m["title"], flush=True)
            time.sleep(1.2)
            continue
        files = []
        if i in split:
            u = f"https://huggingface.co/datasets/Fhrozen/FSD50k/resolve/main/clips/{split[i]}/{i}.wav"
            a = get(u)
            if a.status_code == 200 and len(a.content) > 1000:
                p = d / f"{i}_fsd50k.wav"
                p.write_bytes(a.content)
                files.append(dict(file=p.name, url=u, sha256=hashlib.sha256(a.content).hexdigest(),
                                  kind="lossless 44.1k/16 mono copy (FSD50K)"))
        if m["prev"]:
            base = [x for x in m["prev"] if x.endswith("-hq.mp3")] or m["prev"]
            for u, kind in ((base[0].replace("-hq.mp3", "-hq.ogg"), "HQ ogg preview"),
                            (base[0], "HQ mp3 preview")):
                a = get(u)
                if a.status_code == 200 and len(a.content) > 500:
                    p = d / Path(u).name
                    p.write_bytes(a.content)
                    files.append(dict(file=p.name, url=u,
                                      sha256=hashlib.sha256(a.content).hexdigest(), kind=kind))
                    break
        rec["files"] = files
        for f in files:
            q = subprocess.run(["ffprobe", "-v", "error", "-show_entries",
                                "stream=codec_name,sample_rate,channels:format=duration",
                                "-of", "json", str(d / f["file"])], capture_output=True, text=True)
            try:
                j = json.loads(q.stdout)
                f["probe"] = dict(j["streams"][0], duration=float(j["format"]["duration"]))
            except Exception:
                f["probe"] = q.stderr[-200:]
        json.dump(rec, open(d / "source.json", "w"), indent=1, ensure_ascii=False)
        print(f"[{n+1}/{len(ids)}]", i, name, user.group(1) if user else "", "|", m["title"], "|",
              [(f["kind"][:8], round(f["probe"]["duration"], 2) if isinstance(f["probe"], dict) else "?") for f in files], flush=True)
        time.sleep(1.2)


if __name__ == "__main__":
    main()
