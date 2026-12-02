#!/usr/bin/env python3
"""Rough lyric transcription with whisper.cpp (local), to see whether a track has words and whether any are explicit.
usage: music_lyrics.py META.json DIR OUT.json MODEL.bin [id,id,...]     Words are for screening only; they are not quoted in reports."""
import glob, json, os, re, subprocess, sys, tempfile, time
meta = {str(e["track_id"]): e for e in json.load(open(sys.argv[1]))}
d, out, model = sys.argv[2:5]
ids = sys.argv[5].split(",") if len(sys.argv) > 5 else list(meta)
res = json.load(open(out)) if os.path.exists(out) else {}
BAD = r"\b(fuck\w*|motherf\w*|shit\w*|bullshit|bitch\w*|cunt\w*|nigg\w*|faggot\w*|asshole\w*|goddamn\w*|whore\w*|dick(?:s|head)?|pussy|cock(?:s)?|slut\w*|damn|hell|ass)\b"
for t in ids:
    g = [p for p in glob.glob(f"{d}/{t}/a.*") if not p.endswith(".part")]
    if not g or t in res: continue
    t0 = time.time()
    with tempfile.TemporaryDirectory(dir=os.path.dirname(out)) as td:
        wav = td + "/a.wav"
        subprocess.run(["/opt/homebrew/bin/ffmpeg", "-v", "error", "-y", "-i", g[0], "-vn", "-ac", "1", "-ar", "16000", "-af", "highpass=f=120,loudnorm=I=-18", wav], check=True)
        r = subprocess.run(["/opt/homebrew/bin/whisper-cli", "-m", model, "-f", wav, "-l", "auto", "-np", "-t", "3", "-bs", "3", "-bo", "3", "-oj", "-of", td + "/o"], capture_output=True, text=True)
        try:
            j = json.load(open(td + "/o.json", errors="replace")); segs = [(s["offsets"]["from"] / 1000, s["offsets"]["to"] / 1000, s["text"].strip()) for s in j["transcription"]]; lang = j.get("result", {}).get("language")
        except Exception as e:
            print("FAIL", t, repr(e)[:100], r.stderr[-200:], flush=True); continue
    segs = [s for s in segs if s[2] and not re.fullmatch(r"[\[(♪*].*[\])♪*]|♪+|\W*", s[2])]
    uniq = len(set(s[2].lower() for s in segs)); words = sum(len(s[2].split()) for s in segs)
    txt = " / ".join(s[2] for s in segs)
    ex = sorted(set(m.lower() for m in re.findall(BAD, txt, flags=re.I)))
    cover = sum(b - a for a, b, _ in segs)
    res[t] = dict(artist=meta[t].get("artist"), title=meta[t].get("title"), lang=lang, words=words, uniq=uniq, cover_s=round(cover), explicit=ex, text=txt[:3000])
    json.dump(res, open(out + ".tmp", "w")); os.replace(out + ".tmp", out)
    print(t, res[t]["artist"], "-", res[t]["title"], "|", lang, words, "words", uniq, "lines, covers", round(cover), "s | flags:", ex, "| %.0fs |" % (time.time() - t0), txt[:150], flush=True)
