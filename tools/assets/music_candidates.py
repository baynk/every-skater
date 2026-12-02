#!/usr/bin/env python3
"""Map FMA track ids to the archive.org FMA mirror and fetch candidate audio for auditioning.

usage: music_candidates.py map IDS.txt OUT.json      -> find item + file for each track id
       music_candidates.py get OUT.json DIR          -> download the audio (one directory per track)
"""
import csv, json, os, re, sys, time, urllib.parse, urllib.request
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
UA = {"User-Agent": "asset-scout/1.0"}
csv.field_size_limit(10**9)


def jget(u, tries=4):
    for i in range(tries):
        try:
            with urllib.request.urlopen(urllib.request.Request(u, headers=UA), timeout=60) as r:
                return json.load(r)
        except Exception as e:
            err = e; time.sleep(3)
    print("fail", u, err, file=sys.stderr)
    return None


def norm(s):
    return re.sub(r"[^a-z0-9]+", "", (s or "").lower())


def cmd_map(idf, out):
    ids = [l.split()[0] for l in open(idf) if l.strip() and not l.startswith("#")]
    meta = {}
    with open(os.path.join(ROOT, "assets_src/_catalog/fma/x/fma_metadata/raw_tracks.csv"), newline="", encoding="utf-8") as f:
        for r in csv.DictReader(f):
            if r["track_id"] in ids:
                meta[r["track_id"]] = r
    items = json.load(open(os.path.join(ROOT, "assets_src/_catalog/fma/ia_fma_all_items.json")))
    by_alb = {}
    for it in items:
        m = re.search(r"-(\d+)$", it["identifier"])
        if m: by_alb.setdefault(m.group(1), []).append(it["identifier"])
    cache, res = {}, []
    for tid in ids:
        r = meta.get(tid)
        if not r:
            print("no meta", tid); continue
        e = dict(track_id=tid, artist=r["artist_name"], title=r["track_title"], album=r["album_title"], album_id=r["album_id"], licence=r["license_title"], licence_url=r["license_url"],
                 page=r["track_url"], dur=r["track_duration"], listens=r["track_listens"], inst=r["track_instrumental"], expl=r["track_explicit"], site=r["artist_website"], track_file=r["track_file"], composer=r["track_composer"], publisher=r["track_publisher"], item=None, file=None)
        for ident in by_alb.get(r["album_id"], []):
            if ident not in cache:
                cache[ident] = jget("https://archive.org/metadata/" + ident); time.sleep(0.4)
            md = cache[ident]
            if not md: continue
            best = None
            for f in md.get("files", []):
                if f.get("source") != "original" or not f["name"].lower().endswith((".mp3", ".flac", ".wav", ".ogg")): continue
                t = norm(f.get("title") or "")
                if t == norm(r["track_title"]) or norm(r["track_title"]) in norm(f["name"]):
                    best = f; break
            if best:
                lic = md.get("metadata", {}).get("licenseurl")
                e.update(item=ident, file=best["name"], size=best.get("size"), ia_licence=lic, fmt=best.get("format"), bitrate=best.get("bitrate"), length=best.get("length"))
                break
            else:
                e.update(item=ident, file=None, note="no file match of %d" % len(md.get("files", [])))
        print(tid, e["artist"][:22], "|", e["title"][:34], "|", e["item"], "|", e["file"], e.get("bitrate"), e.get("note", ""))
        res.append(e)
    json.dump(res, open(out, "w"), indent=1, ensure_ascii=False)


def cmd_get(inp, dst):
    for e in json.load(open(inp)):
        if not e.get("file"): continue
        d = os.path.join(dst, e["track_id"]); os.makedirs(d, exist_ok=True)
        p = os.path.join(d, "a." + e["file"].rsplit(".", 1)[1].lower())
        if os.path.exists(p) and os.path.getsize(p) > 100000: continue
        u = "https://archive.org/download/%s/%s" % (e["item"], urllib.parse.quote(e["file"]))
        for i in range(4):
            try:
                with urllib.request.urlopen(urllib.request.Request(u, headers=UA), timeout=180) as r:
                    data = r.read()
                open(p, "wb").write(data); print("got", e["track_id"], e["artist"], e["title"], len(data), flush=True); break
            except Exception as ex:
                print("retry", e["track_id"], ex, flush=True); time.sleep(4)
        time.sleep(0.5)


if sys.argv[1] == "map": cmd_map(sys.argv[2], sys.argv[3])
else: cmd_get(sys.argv[2], sys.argv[3])
