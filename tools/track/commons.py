"""Wikimedia Commons, read politely: one request every few seconds, replies kept on disk, Retry-After obeyed.

  commons.py search "kickflip filetype:video" [limit]     file titles
  commons.py cat "Category:Videos of skateboarding" [depth]
  commons.py info FILE:TITLE ...                          licence, author, size, as the file page states them
  commons.py page FILE:TITLE                              the page's wiki text
  commons.py get FILE:TITLE DIR                           the original file into its own new directory (refuses other licences)
No account and no contact details are sent."""
import hashlib
import html
import json
import os
import re
import subprocess
import sys
import time
import urllib.parse

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
CACHE = os.path.join(ROOT, "work", "track", "commons")
API = "https://commons.wikimedia.org/w/api.php"
UA = "open-footage-research/1.0"
GAP = 4.0
VIDEO = (".webm", ".ogv", ".mpg", ".mpeg", ".mp4", ".gif", ".ogg")


def fetch(url, out=None, tries=8):
    """GET with curl. With `out`, saves there and returns the byte count."""
    for k in range(tries):
        hdr = os.path.join(CACHE, f"hdr{os.getpid()}")
        cmd = ["curl", "-sS", "-L", "--max-time", "1800" if out else "90", "-A", UA, "-D", hdr]
        cmd += ["-o", out + ".part"] if out else []
        r = subprocess.run(cmd + [url], capture_output=True)
        h = open(hdr, errors="replace").read() if os.path.exists(hdr) else ""
        code = ([m for m in re.findall(r"HTTP/[\d.]+ (\d+)", h)] or ["0"])[-1]
        if os.path.exists(hdr):
            os.remove(hdr)
        if code == "200" and r.returncode == 0:
            if out:
                os.replace(out + ".part", out)
                return os.path.getsize(out)
            return r.stdout
        w = re.findall(r"retry-after: (\d+)", h, re.I)
        wait = max(float(w[-1]) if w else 0, GAP * 2 ** min(k, 5))
        print(f"  {code}, waiting {wait:.0f} s", file=sys.stderr, flush=True)
        time.sleep(wait + 1)
    raise RuntimeError(f"gave up on {url}: {code}")


def api(**p):
    os.makedirs(CACHE, exist_ok=True)
    p = dict(p, format="json", formatversion="2")
    u = API + "?" + urllib.parse.urlencode(sorted(p.items()))
    c = os.path.join(CACHE, hashlib.sha1(u.encode()).hexdigest() + ".json")
    if os.path.exists(c):
        return json.load(open(c))
    b = fetch(u)
    time.sleep(GAP)
    j = json.loads(b)
    if "error" in j:
        raise RuntimeError(str(j["error"])[:300])
    open(c, "wb").write(b)
    return j


def search(q, limit=200):
    out, off = [], 0
    while len(out) < limit:
        r = api(action="query", list="search", srsearch=q, srnamespace=6, srlimit=min(50, limit), sroffset=off)
        out += [x["title"] for x in r.get("query", {}).get("search", [])]
        if "continue" not in r:
            break
        off = r["continue"]["sroffset"]
    return out


def cat(title, depth=0, seen=None):
    seen = set() if seen is None else seen
    files, subs, c = [], [], {}
    while True:
        r = api(action="query", list="categorymembers", cmtitle=title, cmlimit=500, cmtype="file|subcat", **c)
        for x in r["query"]["categorymembers"]:
            (files if x["ns"] == 6 else subs).append(x["title"])
        if "continue" not in r:
            break
        c = {"cmcontinue": r["continue"]["cmcontinue"]}
    if depth > 0:
        for s in subs:
            if s not in seen:
                seen.add(s)
                files += cat(s, depth - 1, seen)[0]
    return files, subs


def strip(h):
    return re.sub(r"\s+", " ", html.unescape(re.sub(r"<[^>]+>", " ", h or ""))).strip()


def info(titles):
    out = {}
    titles = list(titles)
    for i in range(0, len(titles), 40):
        r = api(action="query", titles="|".join(titles[i:i + 40]), prop="imageinfo",
                iiprop="url|size|mime|extmetadata|sha1|user",
                iiextmetadatafilter="LicenseShortName|LicenseUrl|Artist|Credit|ImageDescription|DateTimeOriginal|Permission|Restrictions")
        for p in r["query"]["pages"]:
            if "imageinfo" not in p:
                continue
            ii = p["imageinfo"][0]
            e = {k: strip(v.get("value", "")) for k, v in ii.get("extmetadata", {}).items()}
            out[p["title"]] = dict(page=ii["descriptionurl"], url=ii["url"].split("?")[0], size=ii["size"], w=ii["width"], h=ii["height"],
                                   dur=ii.get("duration"), mime=ii["mime"], sha1=ii["sha1"], user=ii["user"], licence=e.get("LicenseShortName", ""),
                                   licence_url=e.get("LicenseUrl", ""), author=e.get("Artist", ""), credit=e.get("Credit", ""),
                                   about=e.get("ImageDescription", "")[:500], date=e.get("DateTimeOriginal", ""))
    return out


def wikitext(title):
    r = api(action="query", titles=title, prop="revisions|categories", rvprop="content", rvslots="main", cllimit=100)
    p = r["query"]["pages"][0]
    return p["revisions"][0]["slots"]["main"]["content"], [c["title"] for c in p.get("categories", [])]


def allowed(lic):
    """CC0, public domain, CC BY and CC BY-SA. Nothing with NC or ND, nothing else."""
    lic = (lic or "").strip()
    return bool(re.match(r"^(CC0|CC BY(-SA)?( |$)|Public domain|PDM|CC-PD)", lic)) and not re.search(r"\b(NC|ND)\b", lic)


def get(title, d):
    i = info([title])[title]
    if not allowed(i["licence"]):
        raise SystemExit(f"refused: {title} is {i['licence']!r}")
    os.makedirs(d, exist_ok=True)
    out = os.path.join(d, os.path.basename(urllib.parse.unquote(i["url"])))
    if not os.path.exists(out):
        fetch(i["url"], out)
        time.sleep(GAP)
    sha = hashlib.sha1(open(out, "rb").read()).hexdigest()
    if sha != i["sha1"]:
        raise SystemExit(f"{out}: checksum differs from the file page's")
    json.dump(dict(i, title=title), open(os.path.join(d, "source.json"), "w"), indent=1, ensure_ascii=False)
    return out


if __name__ == "__main__":
    a = sys.argv[1:]
    if a[0] == "search":
        print("\n".join(search(a[1], int(a[2]) if len(a) > 2 else 200)))
    elif a[0] == "cat":
        f, s = cat(a[1], int(a[2]) if len(a) > 2 else 0)
        print("\n".join(f), "\n--", *s, sep="\n")
    elif a[0] == "info":
        for t, i in info(a[1:]).items():
            print(t, json.dumps(i, indent=1, ensure_ascii=False))
    elif a[0] == "page":
        print(*wikitext(a[1]), sep="\n")
    elif a[0] == "get":
        print(get(a[1], a[2]))
