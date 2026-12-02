#!/usr/bin/env python3
"""Read a track's source page and keep the licence text found there.  usage: music_verify.py OUT.json KEY=URL ...
Saves for each key: final URL, page title, every creativecommons.org link, and the words around 'licen'/'Creative Commons'."""
import html, json, os, re, ssl, sys, time, urllib.request
import certifi
CTX = ssl.create_default_context(cafile=certifi.where())
out = sys.argv[1]; R = json.load(open(out)) if os.path.exists(out) else {}
for a in sys.argv[2:]:
    k, u = a.split("=", 1)
    try:
        r = urllib.request.urlopen(urllib.request.Request(u, headers={"User-Agent": "Mozilla/5.0 (compatible; asset-scout/1.0)"}), timeout=60, context=CTX)
        b = r.read().decode("utf-8", "replace"); fu = r.geturl()
    except Exception as e:
        print(k, "ERR", u, e, flush=True); R.setdefault(k, {})["error"] = f"{u}: {e}"; continue
    t = re.search(r"<title>(.*?)</title>", b, re.S | re.I)
    cc = sorted(set(re.findall(r"https?://(?:www\.)?creativecommons\.org/[a-z]+/[a-z0-9./-]+", b)))
    txt = re.sub(r"\s+", " ", html.unescape(re.sub(r"<(script|style)\b.*?</\1>|<[^>]+>", " ", b, flags=re.S | re.I)))
    ctx = [txt[max(0, m.start() - 60):m.end() + 110].strip() for m in re.finditer(r"Creative Commons|[Ll]icen[cs]e[d: ]|CC BY", txt)][:4]
    g = re.search(r"Genres? (.{3,80}?) (?:Instrumental|Bitrate|AI generated|Comments|Sign in)", txt); rel = re.search(r"[Rr]eleased ([A-Z][a-z]+ \d{1,2}, \d{4})", txt); ai = re.search(r"AI generated\? (\w+)", txt); ins = re.search(r"Instrumental (Yes|No)", txt)
    pd = re.search(r"Plays (\S+) Downloads (\S+)", txt)
    R[k] = dict(plays=pd.group(1) if pd else None, downloads=pd.group(2) if pd else None, genres=g.group(1) if g else None, released=rel.group(1) if rel else None, ai_generated=ai.group(1) if ai else None, instrumental=ins.group(1) if ins else None, url=u, final=fu, title=html.unescape(t.group(1)).strip()[:120] if t else None, cc=cc, text=ctx, date=time.strftime("%Y-%m-%d %H:%M"))
    print(k, "|", R[k]["title"], "|", cc[:4], "|", (ctx[0] if ctx else "")[:160], flush=True)
    time.sleep(1.2)
json.dump(R, open(out, "w"), indent=1)
