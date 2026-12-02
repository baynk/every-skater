#!/usr/bin/env python3
"""Where the songs of a run open up: the beat on which drums and bass come in or everything gets louder and stays so (a skate video cuts its first trick on it).

  .venv/bin/python -I tools/audio/music_cues.py [--write] [--only NAME,NAME]      all tracks of game/audio/music_manifest.json; --write: into it (drop, intro, tempo)

drop    s in the song of the first beat of the part that is louder (whole bars of four beats; the bar with the most in the bass is taken for the first beat)
intro   s, two or four bars before it: what a run begins with until its first landing
full, gain_db: of the 24 s from there (how much of the spectrogram is there; the gain that makes that part as loud as the others')
rise    dB the eight bars from the drop are over the four before it (loudness 0.6, bass 0.4); no drop if it is under RISE
"""
import json, sys
from pathlib import Path
import numpy as np
from scipy import signal
sys.path.insert(0, str(Path(__file__).resolve().parent))

ROOT = Path(__file__).resolve().parents[2]
RISE, FIRST, LAST = 2.5, 3.0, 100.0
# where it comes in, read off the songs' pictures (spectrograms, Nov 27; research/music.md, "Edit notes"), s; the beat near it is found, within NEAR
NOTED = {"lorenzos-music-we-all-fall-down": 30.95, "yellow-cop-run-run": 14.6, "salmo-kaos-o-moma": 42.75, "broke-for-free-my-always-mood": 27.45, "the-good-lawdz-one-for-brownie": 137.95,
         "angstbreaker-two-thirds-straight-edge": 2.8, "square-people-write-it-down": 6.13}
NEAR = 0.2
PART = -19.5                     # LUFS the part a run is skated to has with its gain


def db(v):
    return 10.0 * np.log10(v + 1e-12)


def period(flux, hop, near):
    """How long a beat is, s, to a thousandth: where the song's rises fall on each other again after one, two ... 32 beats."""
    f = flux - flux.mean()
    n = 1 << int(np.ceil(np.log2(2 * len(f))))
    ac = np.fft.irfft(np.abs(np.fft.rfft(f, n)) ** 2)[:int(34 * near * 1.1 / hop)]
    ac = np.convolve(ac, [0.25, 0.5, 0.25], "same")
    c = np.arange(0.94 * near, 1.06 * near, 0.0004)
    return float(c[int(np.argmax([np.interp(np.arange(1, 33) * p / hop, np.arange(len(ac)), ac).sum() for p in c]))])


def cues(x, sr, first=FIRST, last=LAST, near=None):
    import librosa
    x = np.asarray(x, dtype=np.float32)
    tempo, beats = librosa.beat.beat_track(y=x, sr=sr, units="time", tightness=200)
    tempo = float(np.atleast_1d(tempo)[0])
    out = dict(tempo=round(tempo, 2), drop=None, intro=None, rise=0.0)
    if len(beats) < 24:
        return out
    # (the tracker is some hundredths late: the beats are where the sound rises)
    h = int(0.005 * sr)
    e = np.sqrt((x[:len(x) // h * h].astype(float).reshape(-1, h) ** 2).mean(axis=1))
    flux = np.maximum(np.diff(np.log(e + 1e-4), prepend=0.0), 0.0)
    at = lambda s: flux[np.clip(np.round((beats + s) * sr / h).astype(int), 0, len(flux) - 1)].sum()
    shifts = np.arange(-0.07, 0.071, 0.005)
    beats = np.maximum(beats + shifts[int(np.argmax([at(s) for s in shifts]))], 0.0)
    if near is not None:
        # (read off the picture: there, where the sound rises most within NEAR; what comes before it is whole bars of the song's own tempo)
        i0, i1 = max(4, int((near - NEAR) * sr / h)), min(len(e) - 5, int((near + NEAR) * sr / h))
        rise = [np.log(e[i:i + 4].mean() + 1e-4) - np.log(e[i - 4:i].mean() + 1e-4) for i in range(i0, i1)]
        drop = (i0 + int(np.argmax(rise))) * h / sr
        per = period(flux, h / sr, float(np.median(np.diff(beats))))
        n = next((n for n in (4, 3, 2, 1) if 4 * n * per < 11.0 and drop - 4 * n * per > 0.0), 1)
        out.update(drop=round(drop, 3), intro=round(max(drop - 4 * n * per, 0.0), 3), rise=round(float(max(rise)) * 8.69, 1))
        return out
    low = signal.sosfilt(signal.butter(4, [30, 150], "band", fs=sr, output="sos"), x)
    wide = signal.sosfilt(signal.butter(2, [100, 9000], "band", fs=sr, output="sos"), x)
    c_low, c_wide = np.cumsum(np.concatenate([[0], low.astype(float) ** 2])), np.cumsum(np.concatenate([[0], wide.astype(float) ** 2]))

    def level(c, a, b):
        i, j = int(max(a, 0) * sr), int(min(b * sr, len(c) - 1))
        return (c[j] - c[i]) / max(j - i, 1) if j > i else 0.0

    per = float(np.median(np.diff(beats)))
    # a beat more at the beginning, where the tracker had nothing to hold on to
    b0 = beats[0]
    while b0 - per > -0.02:
        b0 -= per
        beats = np.concatenate([[max(b0, 0.0)], beats])
    best, at = -99.0, None
    for phase in range(4):
        bars = beats[phase::4]
        if len(bars) < 10:
            continue
        L = np.array([db(level(c_wide, bars[i], bars[i + 1])) for i in range(len(bars) - 1)])
        B = np.array([db(level(c_low, bars[i], bars[i + 1])) for i in range(len(bars) - 1)])
        mid, low_mid = np.median(L), np.median(B)
        for k in range(1, len(L) - 8):
            if (abs(bars[k] - near) > NEAR) if near is not None else (not first <= bars[k] <= last):
                continue
            j = max(0, k - 4)
            if near is None and L[k:k + 8].mean() < mid - 1.5:
                continue
            p = lambda v, a, b: db(np.mean(10 ** (v[a:b] / 10)))
            # (what is under 25 dB down is nothing, however far down)
            rise = 0.6 * (p(L, k, k + 8) - max(p(L, j, k), mid - 12)) + 0.4 * (p(B, k, k + 8) - max(p(B, j, k), low_mid - 15))
            # the bar right at the change, not the one a beat off it
            edge = 0.1 * (db(level(c_low, bars[k], bars[k] + per)) - db(level(c_low, bars[k] - per, bars[k])))
            if rise + min(edge, 2.0) > best:
                best, at = rise + min(edge, 2.0), (phase, k, rise)
    if at is None or (near is None and at[2] < RISE):
        return out
    phase, k, rise = at
    bars = beats[phase::4]
    n = 4 if 16.0 * per < 11.0 and k >= 4 else 2 if k >= 2 else 1
    out.update(drop=round(float(bars[k]), 3), intro=round(float(bars[k - n]), 3), rise=round(float(rise), 1))
    return out


def main():
    import alib
    from fullness import measure
    f = ROOT / "game/audio/music_manifest.json"
    m = json.load(open(f))
    for t in m["tracks"]:
        if t.get("role") != "run" or ("--only" in sys.argv and not any(q in t["file"] for q in sys.argv[sys.argv.index("--only") + 1].split(","))):
            continue
        x = alib.load(ROOT / "game" / t["file"].replace("res://", ""), sr=22050, dur=200.0)
        c = cues(x, 22050, near=NOTED.get(Path(t["file"]).stem))
        print("%-55s %-6s from %5.1f  %6.1f bpm  drop %s  intro %s  rise %.1f" % (Path(t["file"]).stem, t.get("role"), t.get("from", 0), c["tempo"], c["drop"], c["intro"], c["rise"]), flush=True)
        # from there on: how full it is (tools/audio/fullness.py: what drives comes first in a run), and as loud as the others
        y = alib.load(ROOT / "game" / t["file"].replace("res://", ""), start=c["drop"] if c["drop"] is not None else (t.get("from") or 5.0), dur=24.0)
        q = measure(y)
        whole = t.setdefault("gain_whole_db", t["gain_db"])
        gain = round(whole + float(np.clip(PART - (q["lufs"] + whole), -1.5, 3.0)), 1)
        print("    the 24 s from there: %.1f LUFS with its gain %.1f (now %.1f), full %.2f" % (q["lufs"] + whole, whole, gain, q["fill"]), flush=True)
        if "--write" in sys.argv:
            t.update(tempo=c["tempo"], drop=c["drop"], intro=c["intro"], full=round(q["fill"], 2), gain_db=gain)
    if "--write" in sys.argv:
        json.dump(m, open(f, "w"), indent=1, ensure_ascii=False)


if __name__ == "__main__":
    main()
