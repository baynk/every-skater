#!/usr/bin/env python3
"""Put the shortlist of music_picks.py into assets_src/music/<slug>/ and write each manifest.

usage: music_finalise.py copy | measure | width | manifest        (run in that order; each is safe to repeat)
  copy      takes the original from the audition folder (FMA mirror, Bandcamp) or leaves what music_get.py fetched from archive.org
  measure   runs music_measure.py (loudness, dynamics, tempo) on the exact files kept, into work/assets/mus_final.json
  width     left/right correlation and side level of the exact files kept (1.000 and -120 dB mean mono), into work/assets/mus_width.json
  manifest  writes assets_src/music/<slug>/manifest.json with the licence checks found by music_verify.py, the tagger's instruments and the word screen
"""
import glob, hashlib, json, os, shutil, subprocess, sys, time, urllib.parse
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); M = ROOT + "/assets_src/music/"; W = ROOT + "/work/assets/"
ns = {}; exec(compile(open(ROOT + "/tools/assets/music_picks.py").read(), "music_picks.py", "exec"), ns); PICKS = ns["PICKS"]
cmd = sys.argv[1]


def the_file(p):
    g = [f for f in glob.glob(M + p["slug"] + "/" + p["slug"] + ".*") if not f.endswith((".part", ".json"))]
    return g[0] if g else None


def short(l): return l.replace("CC ", "").split(" (")[0]


def origin(p):
    """Where the kept file itself was downloaded, so it can be fetched again after assets_src is deleted."""
    q = lambda s: urllib.parse.quote(s)
    if p["src"][0] == "ia": return f"https://archive.org/download/{p['src'][1]}/{q(p['src'][2])}"
    if p["src"][0] == "bandcamp": return f"lossless free download from {p['page']} (bandcamp_free.py)"
    e = {str(x["track_id"]): x for x in json.load(open(W + "mus1.json"))}[p["src"][1]]
    return f"https://archive.org/download/{e['item']}/{q(e['file'])} (archive.org mirror of the Free Music Archive, track {p['src'][1]})"


if cmd == "copy":
    for p in PICKS:
        d = M + p["slug"]; os.makedirs(d, exist_ok=True)
        if the_file(p): print("have", p["slug"]); continue
        k = p["src"][0]
        if k == "audition": s = [f for f in glob.glob(f"{ROOT}/assets_src/_audition/{p['src'][1]}/a.*") if not f.endswith(".part")][0]
        elif k == "bandcamp": s = ROOT + "/" + p["src"][1]
        else: print("MISSING (run music_get.py)", p["slug"], p["src"]); continue
        if not os.path.exists(s): print("MISSING", s); continue
        shutil.copyfile(s, f"{d}/{p['slug']}{os.path.splitext(s)[1].lower()}"); print("copied", p["slug"])

elif cmd == "measure":
    tmp = W + "mus_final_dir"; os.makedirs(tmp, exist_ok=True); meta = []
    for p in PICKS:
        f = the_file(p)
        if not f: print("MISSING", p["slug"]); continue
        os.makedirs(f"{tmp}/{p['slug']}", exist_ok=True); ln = f"{tmp}/{p['slug']}/a{os.path.splitext(f)[1]}"
        if not os.path.islink(ln): os.symlink(f, ln)
        meta.append(dict(track_id=p["slug"], artist=p["artist"], title=p["title"], licence=p["licence"]))
    json.dump(meta, open(W + "mus_final_meta.json", "w"))
    subprocess.run([sys.executable, "-I", ROOT + "/tools/assets/music_measure.py", W + "mus_final_meta.json", tmp, W + "mus_final.json", "--noclap"])

elif cmd == "width":
    import numpy as np
    out = {}
    for p in PICKS:
        f = the_file(p); x = np.frombuffer(subprocess.run(["/opt/homebrew/bin/ffmpeg", "-v", "error", "-i", f, "-vn", "-ac", "2", "-ar", "22050", "-f", "f32le", "-"], capture_output=True).stdout, np.float32).reshape(-1, 2)
        l, r = x[:, 0], x[:, 1]; mid, side = (l + r) / 2, (l - r) / 2
        out[p["slug"]] = dict(lr_corr=round(float(np.corrcoef(l, r)[0, 1]), 3), side_db=round(float(10 * np.log10((side ** 2).mean() / (mid ** 2).mean() + 1e-12)), 1)); print(p["slug"], out[p["slug"]], flush=True)
    json.dump(out, open(W + "mus_width.json", "w"), indent=1)

elif cmd == "manifest":
    wid = json.load(open(W + "mus_width.json"))
    meas = json.load(open(W + "mus_final.json")); ver = json.load(open(W + "mus_verify.json")); tags, lyr = {}, {}
    for f in sorted(glob.glob(W + "mus*_tags*.json")): tags.update(json.load(open(f)))
    for f in sorted(glob.glob(W + "mus*_lyrics*.json")): lyr.update(json.load(open(f)))
    for n, p in enumerate(PICKS, 1):
        f = the_file(p)
        if not f: print("MISSING", p["slug"]); continue
        a = dict(meas[p["slug"]]); a.pop("done", None)
        a = {k: (round(v, 3) if isinstance(v, float) else v) for k, v in a.items()}
        t = tags.get(p["tag_id"], {}).get("mean", {}); top = {k: round(v, 2) for v, k in sorted(((v, k) for k, v in t.items() if k != "Music"), reverse=True)[:8]}
        L = lyr.get(p.get("lyr_id") or "", {})
        ck = []; gen = None; ai = None; rel = None; pl = None; dn = None
        for c in p["checks"]:
            v = ver.get(c, {})
            if v.get("cc"): ck.append(f"{v['url']} carries {', '.join(v['cc'])} ({v['date']})")
            gen = gen or v.get("genres"); ai = ai or v.get("ai_generated"); rel = rel or v.get("released"); pl = pl or v.get("plays"); dn = dn or v.get("downloads")
        codec = {"mp3": "MP3 %d kbit/s" % a.get("kbps", 0), "flac": "FLAC %.1f kHz" % (a.get("sr", 0) / 1000)}.get(a.get("codec"), a.get("codec"))
        vn = p["voice_note"]
        if L and not vn: vn = f"word screen: language {L.get('lang')}, {L.get('words')} words over {L.get('cover_s')} s, explicit words flagged: {', '.join(L['explicit']) or 'none'}"
        credit = f"\"{p['title']}\" by {p['artist']}, from {p['album']} ({p['year']}), {p['licence'].split(' (')[0]}, {p['page']}"
        m = dict(slug=p["slug"], order=n, feel=p["feel"], artist=p["artist"], title=p["title"], album=p["album"], year=p["year"], licence=p["licence"], licence_short=short(p["licence"]), licence_grade=p["grade"], licence_url=p["licence_url"], page=p["page"], more_pages=p["more"],
                 checked="; ".join(ck), source_genres=gen, source_released=rel, source_says_ai_generated=ai, fma_plays=pl, fma_downloads=dn, file=os.path.basename(f), format=codec, mb=round(os.path.getsize(f) / 1e6, 1), sha256=hashlib.sha256(open(f, "rb").read()).hexdigest(), original=origin(p),
                 players=p["players"], stereo=wid.get(p["slug"]), voice=p["voice"], voice_note=vn, verdict=p["verdict"], edit=p.get("edit", ""), caution=p["caution"], credit=credit, analysis=a, tagger_top=top, date=time.strftime("%Y-%m-%d"))
        old = M + p["slug"] + "/manifest.json"
        if os.path.exists(old): m["date"] = json.load(open(old)).get("date", m["date"])
        json.dump(m, open(old, "w"), indent=1, ensure_ascii=False); print(n, p["slug"], codec, a["lufs"], a["tempo"], top, flush=True)
