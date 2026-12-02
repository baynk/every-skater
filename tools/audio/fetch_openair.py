#!/usr/bin/env python3
"""Fetch recorded impulse responses of real rooms and places from OpenAIR (University of York, CC BY 4.0) into assets_src/audio/oa_<slug>/ with source.json.

  .venv/bin/python -I tools/audio/fetch_openair.py LIST.txt        (a line: SLUG PAGE_ID FILE [FILE ...], FILE as it lies under webfiles.york.ac.uk/OPENAIR/IRs/SLUG/)

The licence is read on the page of each place (the site's own server does not answer every client; then the Internet Archive's copy of that page is read, and
which one it was is kept). A place whose page does not say CC BY or CC0 is not fetched.
"""
import datetime, hashlib, html, json, re, subprocess, sys, time
from pathlib import Path
import requests

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets_src/audio"
FILES = "https://webfiles.york.ac.uk/OPENAIR/IRs/%s/%s"
PAGE = "https://www.openair.hosted.york.ac.uk/?page_id=%s"
S = requests.Session()
S.headers["User-Agent"] = "Mozilla/5.0 (sound-library-research)"


def lines_of(page):
    s = re.sub(r"<(script|style).*?</\1>", "", page, flags=re.S)
    return [x.strip() for x in html.unescape(re.sub(r"<[^>]+>", "\n", s)).split("\n") if x.strip()]


def facts(page):
    """(title, who it is to be credited to, licence, its address) as the page says."""
    t = re.search(r"<title>(.*?)</title>", page, re.S)
    L = lines_of(page)
    k = max([i for i, x in enumerate(L) if x == "Attribute this work to:"], default=-1)
    who = []
    for x in L[k + 1:] if k >= 0 else []:
        if x.startswith("This work is licensed"):
            break
        who.append(x)
    lic = next((x for x in L if x.startswith("Creative Commons") and "License" in x), "")
    name = {"Creative Commons Attribution 4.0 International License": "CC BY 4.0"}.get(lic, lic)
    url = re.search(r'href="(https?://creativecommons\.org/[^"]+)"', page)
    return html.unescape(t.group(1)).replace(" – OpenAIR", "").strip() if t else "", ", ".join(who), name, url.group(1) if url else ""


def read_page(pid):
    for u in (PAGE % pid, "https://web.archive.org/web/2024id_/" + PAGE % pid):
        try:
            r = S.get(u, timeout=60)
            if r.status_code == 200 and "Attribut" in r.text:
                return u, r.text
        except requests.RequestException:
            pass
    return "", ""


def main():
    for line in open(sys.argv[1]):
        w = line.split()
        if not w or w[0].startswith("#"):
            continue
        slug, pid, names = w[0], w[1], w[2:]
        d = OUT / ("oa_" + re.sub(r"[^a-z0-9]+", "_", slug.lower()).strip("_"))
        if (d / "source.json").exists():
            continue
        u, page = read_page(pid)
        title, who, lic, licurl = facts(page)
        if not re.match(r"CC0|CC BY \d", lic):
            print("NOT TAKEN", slug, repr(lic))
            continue
        d.mkdir(parents=True, exist_ok=True)
        rec = dict(source_id=d.name, site="openair.hosted.york.ac.uk", page=PAGE % pid, page_read=u, title=title + " (impulse responses)", author=who, licence=lic, licence_url=licurl,
                   description="Recorded impulse responses of a real place", retrieved=datetime.date.today().isoformat(), files=[])
        for n in names:
            url = FILES % (slug, n)
            r = S.get(url, timeout=180)
            r.raise_for_status()
            p = d / n.split("/")[-1]
            p.write_bytes(r.content)
            q = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "a:0", "-show_entries", "stream=codec_name,sample_rate,channels:format=duration", "-of", "json", str(p)], capture_output=True, text=True)
            j = json.loads(q.stdout)
            rec["files"].append(dict(file=p.name, url=url, sha256=hashlib.sha256(r.content).hexdigest(), kind="original", probe=dict(j["streams"][0], duration=float(j["format"]["duration"]))))
            time.sleep(1.0)
        json.dump(rec, open(d / "source.json", "w"), indent=1, ensure_ascii=False)
        print(slug, "|", lic, "|", who, "|", [f["file"] for f in rec["files"]], flush=True)


if __name__ == "__main__":
    main()
