#!/usr/bin/env python3
"""Audition whole archive.org items: fetch the small Ogg/MP3 derivative of every 110-330 s track.
usage: ia_audition.py META.json DIR MAXPER ITEM...     META.json gets {track_id: item__NN, artist, title, album, licence, item, best (original file)}"""
import json, os, re, ssl, sys, time, urllib.parse, urllib.request
import certifi
CTX = ssl.create_default_context(cafile=certifi.where()); UA = {"User-Agent": "asset-scout/1.0"}
mp, d, mx, items = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4:]
meta = json.load(open(mp)) if os.path.exists(mp) else []
have = {e["track_id"] for e in meta}


def get(u, t=120): return urllib.request.urlopen(urllib.request.Request(u, headers=UA), timeout=t, context=CTX).read()


def secs(s):
    if s is None: return 0
    if ":" in str(s):
        v = 0
        for p in str(s).split(":"): v = v * 60 + float(p)
        return v
    return float(s)


for it in items:
    try: j = json.loads(get("https://archive.org/metadata/" + it))
    except Exception as e: print("FAIL", it, e, flush=True); continue
    m = j["metadata"]; fs = j["files"]
    orig = [f for f in fs if f.get("source") == "original" and re.search(r"\.(flac|wav|mp3|ogg|aif+)$", f["name"], re.I)]
    best = {}
    for f in orig:
        k = re.sub(r"\.\w+$", "", f["name"]); r = {"flac": 3, "wav": 3, "aif": 3, "aiff": 3}.get(f["name"].rsplit(".", 1)[1].lower(), 1)
        if k not in best or r > best[k][0]: best[k] = (r, f)
    der = {}
    for f in fs:
        o = f.get("original") or f["name"]
        ext = f["name"].rsplit(".", 1)[-1].lower()
        if ext in ("ogg", "mp3"): der.setdefault(re.sub(r"\.\w+$", "", o if isinstance(o, str) else f["name"]), []).append(f)
    print("##", it, "|", m.get("title"), "|", m.get("creator"), "|", m.get("licenseurl"), "|", m.get("date"), "| originals", len(best), flush=True)
    n = 0
    for i, k in enumerate(sorted(best), 1):
        f = best[k][1]; du = secs(f.get("length"))
        cand = sorted(der.get(k, []), key=lambda g: (not g["name"].lower().endswith(".ogg"), int(g.get("size", 9e9))))
        if not du and cand: du = secs(cand[0].get("length"))
        if not (110 <= du <= 330) or n >= mx: continue
        tid = f"{it}__{i:02d}"; n += 1
        e = dict(track_id=tid, artist=f.get("artist") or (m.get("creator") if isinstance(m.get("creator"), str) else "; ".join(m.get("creator", []))), title=f.get("title") or os.path.basename(k), album=m.get("title"), licence=m.get("licenseurl"), year=str(m.get("date") or m.get("year") or ""), item=it, page="https://archive.org/details/" + it, best=f["name"], best_size=int(f.get("size", 0)))
        if tid not in have: meta.append(e); have.add(tid)
        g = (cand or [f])[0]; out = f"{d}/{tid}"; os.makedirs(out, exist_ok=True); fp = f"{out}/a.{g['name'].rsplit('.', 1)[-1].lower()}"
        if not os.path.exists(fp):
            for a in range(3):
                try:
                    b = get("https://archive.org/download/" + it + "/" + urllib.parse.quote(g["name"]), 300); open(fp, "wb").write(b); break
                except Exception as ex: print("retry", tid, ex, flush=True); time.sleep(4)
            time.sleep(.3)
        print("  ", tid, f"{du:.0f}s", e["title"][:50], os.path.getsize(fp) // 1024 if os.path.exists(fp) else 0, "KB | best", f["name"][-20:], e["best_size"] // 1024, "KB", flush=True)
    json.dump(meta, open(mp + ".tmp", "w"), indent=1); os.replace(mp + ".tmp", mp)
