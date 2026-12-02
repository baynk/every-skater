#!/usr/bin/env python3
"""AudioSet tags (local AST model) for auditioned tracks: vocals, instruments, genre.
usage: music_tags.py META.json DIR OUT.json [cpu|mps] [id,id,...]
10.24 s windows every 15 s; keeps the mean and the share of windows above 0.10 for each label of interest."""
import glob, json, os, subprocess, sys
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, ROOT + "/tools/audio")
KEEP = ["Singing", "Male singing", "Female singing", "Vocal music", "Rapping", "Speech", "Male speech, man speaking", "Screaming", "Shout", "Yell", "Choir", "A capella", "Humming", "Chant",
        "Drum kit", "Drum", "Snare drum", "Cymbal", "Hi-hat", "Drum machine", "Bass guitar", "Electric guitar", "Acoustic guitar", "Guitar", "Distortion", "Piano", "Electric piano", "Organ", "Hammond organ", "Synthesizer", "Sampler", "Scratching (performance technique)",
        "Saxophone", "Trumpet", "Trombone", "Brass instrument", "Flute", "Harmonica", "Violin, fiddle", "Cello", "Double bass", "Vibraphone", "Marimba, xylophone", "Accordion", "Banjo", "Mandolin",
        "Rock music", "Punk rock", "Grunge", "Progressive rock", "Rock and roll", "Psychedelic rock", "Heavy metal", "Independent music", "Hip hop music", "Funk", "Soul music", "Rhythm and blues", "Jazz", "Swing music", "Blues", "Disco", "Reggae", "Ska", "Country", "Electronic music", "House music", "Techno", "Ambient music", "Trip hop"if False else "Trance music", "Pop music", "Folk music", "Bluegrass", "Latin America", "Salsa music", "Bossa nova"if False else "Flamenco", "Crowd", "Applause", "Cheering", "Sad music", "Happy music", "Angry music", "Exciting music", "Tender music", "Scary music", "Background music", "Theme music", "Jingle (music)", "Video game music", "Christmas music", "Noise", "Static"]


def main():
    meta = {str(e["track_id"]): e for e in json.load(open(sys.argv[1]))}
    d, out = sys.argv[2], sys.argv[3]
    dev = sys.argv[4] if len(sys.argv) > 4 else "mps"
    ids = sys.argv[5].split(",") if len(sys.argv) > 5 else list(meta)
    from models import Tagger
    T = Tagger(dev); ix = {k: T.ix[k] for k in KEEP if k in T.ix}
    res = json.load(open(out)) if os.path.exists(out) else {}
    for t in ids:
        g = [p for p in glob.glob(f"{d}/{t}/a.*") if not p.endswith(".part")]
        if not g or t in res: continue
        r = subprocess.run(["/opt/homebrew/bin/ffmpeg", "-v", "error", "-i", g[0], "-vn", "-ac", "1", "-ar", "16000", "-f", "f32le", "-"], capture_output=True)
        x = np.frombuffer(r.stdout, np.float32)
        n = int(16000 * 10.24)
        w = [x[i:i + n] for i in range(0, max(1, len(x) - n + 1), 16000 * 15)][:20]
        w = [y / max(np.abs(y).max(), 1e-4) * .7 for y in w]
        try: P, _ = T(w, sr=16000, bs=4)
        except Exception as e: print("FAIL", t, repr(e)[:150], flush=True); continue
        m = P.mean(0)
        res[t] = dict(artist=meta.get(t, {}).get("artist"), title=meta.get(t, {}).get("title"), n=len(w), mean={k: round(float(m[i]), 3) for k, i in ix.items()}, share={k: round(float((P[:, i] > .10).mean()), 2) for k, i in ix.items()})
        json.dump(res, open(out + ".tmp", "w")); os.replace(out + ".tmp", out)
        top = sorted(ix, key=lambda k: -m[ix[k]])[:9]
        print(t, res[t]["artist"], "-", res[t]["title"], "|", ", ".join(f"{k} {m[ix[k]]:.2f}" for k in top), flush=True)


main()
