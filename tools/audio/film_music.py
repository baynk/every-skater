#!/usr/bin/env python3
"""Music for a film of one run: which of the game's tracks that are not share-alike fits, where it should begin and how loud it may be.

  .venv/bin/python -I tools/audio/film_music.py look [--length 120] [--without NAME ...]
      every track: length, beat, how even it is, loudness every ten seconds, its last hit, and the second it has to begin at for that hit to fall
      on the end of a film of --length seconds
  .venv/bin/python -I tools/audio/film_music.py ask DIR NAME@SECOND ... [--length 120] [--without NAME ...] [--levels 7 8 9 10] [--json OUT]
      the listening model: ten seconds of skating (runs rendered by render_sound.py in DIR) with each track at three places of the two minutes,
      at each setting of the music (0 to 10, 7 when nobody changes it), as the game plays it under the skating
  .venv/bin/python -I tools/audio/film_music.py loud DIR NAME ... [--gain 0 3 5 7 9] [--ask NAME@SECOND ...]
      how loud the film may be made when it is put together (the game leaves its hits room: about 24 dB from its loudness to its peaks): loudness,
      peaks, how much the limiter then holds the hits down, and what the listening model says
Nothing here makes a sound; the gain and the limiter of `loud` are ffmpeg's and go into tools/video.
"""
import argparse, json, re, sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib

SR, ROOT = alib.SR, alib.ROOT
PLACES = (10.0, 60.0, 95.0)          # seconds into the film


def under():
    """dB the radio lies under its own level while somebody skates."""
    return float(re.search(r"const UNDER := (-?[\d.]+)", (ROOT / "game/src/audio/radio.gd").read_text()).group(1))


def free(t):
    return "SA" not in t["licence"]


def setting_db(n):
    """What options.gd makes of a setting of 0 to 10."""
    return 20 * np.log10(max((n / 10.0) ** 2, 1e-4))


def start_for(last, length):
    return max(0.0, last - length)


def env(x, hop=0.01, win=0.03):
    n, h = int(win * SR), int(hop * SR)
    c = np.concatenate([[0.0], np.cumsum(np.asarray(x, dtype=np.float64) ** 2)])
    s = np.arange(0, len(x) - n + 1, h)
    return 10 * np.log10((c[s + n] - c[s]) / n + 1e-10)


def last_hit(x):
    """The last time it gets louder by 4 dB or more within 40 ms, to within 14 dB of what it usually is."""
    e = env(x)
    usual = np.median(e[e > e.max() - 40])
    up = e[4:] - e[:-4]
    i = [k for k in range(len(up)) if up[k] > 4.0 and e[k + 4] > usual - 14 and up[k] == up[max(0, k - 5):k + 6].max()]
    return (i[-1] + 2) * 0.01 + 0.015 if i else float("nan")


def profile(x, every=10.0):
    n = int(every * SR)
    return [float(10 * np.log10(np.mean(np.asarray(x[a:a + n], dtype=np.float64) ** 2) + 1e-10)) for a in range(0, len(x) - n + 1, n)]


def beat(x):
    """(beats a minute, how strong the pulse is: 0 none, 1 a click track)"""
    import librosa
    y = librosa.resample(np.asarray(x, dtype=np.float32), orig_sr=SR, target_sr=22050)
    o = librosa.onset.onset_strength(y=librosa.effects.percussive(y), sr=22050, hop_length=256)
    a = librosa.autocorrelate(o - o.mean(), max_size=600)
    a = a / a[0]
    best = max((k for k in range(20, 590) if a[k] > a[k - 1] and a[k] >= a[k + 1] and 60 * 22050 / (256 * k) > 55), key=lambda k: a[k])
    return 60 * 22050 / (256 * best), float(a[best])


def tracks(without=()):
    m = json.load(open(ROOT / "game/audio/music_manifest.json"))["tracks"]
    return [t for t in m if free(t) and not any(w.lower() in (t["file"] + t["title"]).lower() for w in without)]


def song(t):
    return alib.load(ROOT / "game" / t["file"].replace("res://", ""))


def look(a):
    for t in tracks(a.without):
        x = song(t)
        bpm, pulse = beat(x)
        last = last_hit(x)
        s = start_for(last, a.length)
        e = profile(x)
        mid = np.median(e)
        print("%s, %s (%s): %.1f s, beat %.0f a minute, pulse %.2f, last hit at %.2f s" % (t["title"], t["artist"], t["licence"], len(x) / SR, bpm, pulse, last))
        print("   loudness every 10 s against its middle: " + " ".join("%+.0f" % (v - mid) for v in e))
        print("   a film of %.0f s: from %.2f s%s; first half minute of it %+.1f dB against the last (over 0: it goes down)" % (
            a.length, s, "" if last >= a.length else " (the track is shorter)", np.mean(e[int(s / 10):int(s / 10) + 3]) - np.mean(e[int((s + a.length - 40) / 10):int((s + a.length - 10) / 10)])))


def ask(a):
    from listening_round2 import SET, Judge, mix
    clips = []
    for q in a.at:
        n, s = q.split("@")
        dry = mix(a.dir, n, {k: SET[k] for k in ("skate", "place")})[int(float(s) * SR):int((float(s) + 10) * SR)]
        rest = float(alib.lufs(dry))
        clips.append({"track": "", "level": 0, "at": q, "x": dry, "without": [], "music": None, "rest": rest})
        for t in tracks(a.without):
            x = song(t)
            s0 = start_for(last_hit(x), a.length)
            for p in PLACES:
                i = int((s0 + p) * SR)
                y = x[i:i + len(dry)]
                for lev in a.levels:
                    g = 10 ** ((float(t.get("gain_db", 0.0)) + under() + setting_db(lev)) / 20)
                    clips.append({"track": t["title"], "level": lev, "at": q, "x": np.clip(dry[:len(y)] + y * g, -0.89, 0.89), "without": [], "music": float(alib.lufs(y * g)), "rest": rest})
    got = [p for p, _ in Judge().ask(clips)]
    rows = [{k: c[k] for k in ("track", "level", "at", "music", "rest")} | {"p": p} for c, p in zip(clips, got)]
    print("\n".join(table(rows)))
    if a.json:
        Path(a.json).write_text(json.dumps(rows, indent=1) + "\n")


def table(rows):
    out = ["| track | setting of the music | dB under the skating and the place | clips | p real, middle | lowest | under 0.5 | p game, middle |", "|---|---|---|---|---|---|---|---|"]
    for t in dict.fromkeys(r["track"] for r in rows):
        for lev in sorted({r["level"] for r in rows if r["track"] == t}):
            v = [r for r in rows if r["track"] == t and r["level"] == lev]
            p = [r["p"][0] for r in v]
            out.append("| %s | %s | %s | %d | %.2f | %.2f | %d | %.2f |" % (t or "no music", lev if t else "-", "%.1f" % np.median([r["rest"] - r["music"] for r in v]) if t else "-", len(v),
                                                                        np.median(p), min(p), sum(q < 0.5 for q in p), np.median([r["p"][3] for r in v])))
    return out


LIMIT = "alimiter=limit=0.87:attack=2:release=60:level=false:latency=true"          # (its attack is how far it looks ahead)


def louder(x, db):
    """What ffmpeg makes of it when the film is put together: so many dB more, the peaks held at -1.2 dBFS."""
    import subprocess
    r = subprocess.run(["ffmpeg", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-af", "volume=%.2fdB,%s" % (db, LIMIT), "-f", "f32le", "-"],
                       input=np.asarray(x, dtype=np.float32).tobytes(), capture_output=True, check=True)
    y = np.frombuffer(r.stdout, dtype=np.float32).astype(np.float64)
    return y[:len(x)] if len(y) >= len(x) else np.concatenate([y, np.zeros(len(x) - len(y))])


def lowered(x, y, at, db):
    """dB by which the peak of every hit is lower in y than db more than in x."""
    out = []
    for t in at:
        a, b = max(0, int((t - 0.03) * SR)), int((t + 0.15) * SR)
        if b > len(x) or not len(x[a:b]):
            continue
        out.append(float(20 * np.log10(np.max(np.abs(x[a:b])) + 1e-9) + db - 20 * np.log10(np.max(np.abs(y[a:b])) + 1e-9)))
    return out


HITS = ("pop", "land", "lock", "bail", "bump", "flip")


def loud(a):
    print("| gain | LUFS | peak, dBFS | peak over loudness in ten seconds, middle | hits | lowered, middle | nine in ten by less than | by more than 3 dB |")
    print("|---|---|---|---|---|---|---|---|")
    for g in a.gain:
        L, P, over, low = [], [], [], []
        for n in a.names:
            x = alib.load(Path(a.dir) / (n + ".flac"))
            y = louder(x, g)
            ev = json.load(open(Path(a.dir) / (n + ".json")))["events"]
            low += lowered(x, y, [e["frame"] / 60.0 for e in ev if e["e"] in HITS], g)
            L.append(float(alib.lufs(y)))
            P.append(20 * np.log10(np.max(np.abs(y))))
            for t in range(0, int(len(y) / SR) - 9, 10):
                z = y[t * SR:(t + 10) * SR]
                over.append(20 * np.log10(np.max(np.abs(z)) + 1e-9) - float(alib.lufs(z)))
        print("| %+.0f dB | %.1f | %.1f | %.1f | %d | %.1f | %.1f | %d%% |" % (g, np.median(L), np.max(P), np.median(over), len(low), np.median(low), np.percentile(low, 90), round(100 * np.mean(np.array(low) > 3.0))))
    if a.ask:
        from listening_round2 import Judge
        clips = []
        for q in a.ask:
            n, s = q.split("@")
            x = alib.load(Path(a.dir) / (n + ".flac"))
            for g in a.gain:
                y = louder(x, g)[int(float(s) * SR):int((float(s) + 10) * SR)]
                clips.append({"gain": g, "at": q, "x": y, "without": []})
        got = [p for p, _ in Judge().ask(clips)]
        for g in a.gain:
            p = [v[0] for c, v in zip(clips, got) if c["gain"] == g]
            print("%+.0f dB: p real middle %.2f, lowest %.2f (%d clips)" % (g, np.median(p), min(p), len(p)))


def main():
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="what", required=True)
    for name in ("look", "ask"):
        s = sub.add_parser(name)
        if name == "ask":
            s.add_argument("dir")
            s.add_argument("at", nargs="+")
            s.add_argument("--levels", type=int, nargs="+", default=[7, 8, 9, 10])
            s.add_argument("--json", default="")
        s.add_argument("--length", type=float, default=120.0)
        s.add_argument("--without", nargs="*", default=["kaos", "always mood"])
    s = sub.add_parser("loud")
    s.add_argument("dir")
    s.add_argument("names", nargs="+")
    s.add_argument("--gain", type=float, nargs="+", default=[0, 3, 5, 7, 9])
    s.add_argument("--ask", nargs="*", default=[])
    a = ap.parse_args()
    {"look": look, "ask": ask, "loud": loud}[a.what](a)


if __name__ == "__main__":
    main()
