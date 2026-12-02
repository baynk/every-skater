#!/usr/bin/env python3
"""Turn the raw cuts into the game's sound library.

Usage: .venv/bin/python -I tools/audio/build_library.py [--game DIR]      (DIR: the game folder to write to, game/ itself when none is named)
Reads  work/audio/cuts/ (cut.py), work/audio/cuts/listen.json (score_cuts.py), tools/audio/cutlist.py, tools/audio/rejects.py
Writes game/audio/sfx/<category>_<nn>.wav (48 kHz mono 16 bit; loops carry a 'smpl' loop chunk),
       game/audio/amb/<category>_<nn>.ogg (48 kHz stereo Vorbis), game/audio/sfx_manifest.json

Only level, 16-bit dither and file format happen here; everything audible happened in cut.py. Hits are tamed before they are levelled: a sample that
stands far over the loudest 10 ms of its own hit is brought down by 4 dB at the most, within a thousandth of a second around it. (A clean recorder keeps
clicks that a camera's microphone does not; without them a hit can be as loud over the wheels as it is in films and the last limiter has little to do.)
"""
import json, re, struct, sys
from pathlib import Path
import numpy as np
import soundfile as sf
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib
from mix_check import HOP, envelope

SR = alib.SR
CUTS_DIR = alib.ROOT / "work/audio/cuts"
GAME = alib.ROOT / "game"
if "--game" in sys.argv[1:-1]:
    GAME = Path(sys.argv[sys.argv.index("--game") + 1]).resolve()
SFX, AMB = GAME / "audio/sfx", GAME / "audio/amb"
MAN = GAME / "audio/sfx_manifest.json"
CEIL, SPREAD = -3.0, 2.9
CREST, MOST_TAMED, AROUND = 6.5, 4.0, 0.001          # dB a sample may stand over the loudest 10 ms (K-weighted); dB it is brought down at most; s around it
TAMED = {"pop_concrete", "pop_wood", "land_light", "land_heavy", "land_wood", "land_sketchy", "lock_metal", "lock_concrete", "coping_clack", "set_down", "bail", "board_tumble",
         "board_hit_wall"}
# what films of real skating have more of than our recordings, dB (hit_levels.py: bands of the loudest 10 ms of a hit, films beside ours): tone controls, nothing else
TONE = {"land_light": {"low": (4.0, 260.0), "high": (1.0, 4500.0)}, "land_wood": {"low": (2.5, 260.0)}, "land_heavy": {"low": (1.5, 220.0)}, "pop_concrete": {"low": (2.0, 260.0), "high": (1.5, 4500.0)},
        "pop_wood": {"high": (1.5, 4500.0)}, "lock_concrete": {"high": (5.0, 3000.0)}, "lock_metal": {"high": (1.5, 4500.0)}, "coping_clack": {"high": (1.5, 4500.0)}, "catch": {"high": (1.5, 4500.0)},
        # wheels hiss over 6 kHz 6 dB more than wheels in films of real skating do (118 rollings, rounds/04/sound/numbers): 4 dB of it goes, all grounds alike
        **{c: {"high": (-4.0, 6500.0)} for c in ("roll_smooth", "roll_rough", "roll_brick", "roll_slabs", "roll_wood", "roll_metal")}}
SLOWER, BOTTOM = 0.62, 150.0                    # the weight under a landing: a landing played at this speed, what is under this (Hz)
SECOND = {"land_light", "land_heavy"}           # heard together with another: the second one's blow comes LATER seconds after the first one's (skate_sound.gd: LATER)
LATER, ROOM = 0.012, 0.016                      # ... so their files have this much room in front, where nothing begins otherwise
TARGET = {"autumn_birds": -30.0, "tick": -6.0}  # integrated LUFS wanted by the mix; other categories are as loud as their peaks allow


# ---------------------------------------------------------------- level
def k_weight(x):
    import pyloudnorm as pyln
    y = np.array(x, dtype=np.float64, copy=True)
    for f in pyln.Meter(SR)._filters.values():
        y = f.apply_filter(y)
    return y


def match_loudness(x, win=0.1):
    """Loudness of the loudest 100 ms (K-weighted). Clips shorter than that are padded: a shorter sound is a quieter sound."""
    n, h = int(win * SR), int(0.01 * SR)
    k = k_weight(np.concatenate([np.zeros(n), x, np.zeros(n)])) ** 2
    c = np.cumsum(np.concatenate([[0], k]))
    i = np.arange(0, len(k) - n + 1, h)
    return float(-0.691 + 10 * np.log10(((c[i + n] - c[i]) / n).max() + 1e-14))


def match_gains(L, P, ceil=CEIL, spread=SPREAD, target=None):
    """Gains (dB) that bring a category to one loudness without any file passing the peak ceiling.
    Unless a target is given, it is set so that the peakiest file, held at the ceiling, is at most `spread` below the rest."""
    L, P = np.asarray(L, float), np.asarray(P, float)
    cap = ceil - P + L  # loudness of each file when its peak is at the ceiling
    T = min(cap.min() + spread, cap.max()) if target is None else target
    return np.minimum(T, cap) - L


def tame(x, crest=CREST, most=MOST_TAMED, around=AROUND):
    """A hit without the samples that stand far over it: (the hit, dB its highest sample was brought down)."""
    from scipy.ndimage import minimum_filter1d
    p = alib.dbfs_peak(x)
    top = max(hit_level(x) + crest, p - most)
    if p <= top + 0.1:
        return x, 0.0
    w = int(around * SR)
    g = np.minimum(1.0, 10 ** (top / 20) / np.maximum(np.abs(x), 1e-9))
    h = np.hanning(2 * w + 3)[1:-1]
    g = np.convolve(np.pad(minimum_filter1d(g, 2 * w + 1), w, "edge"), h / h.sum(), "valid")
    y = x * np.minimum(g, 1.0)
    return y, float(p - alib.dbfs_peak(y))


def tone(x, cat, loop=False):
    t = TONE.get(cat, {})
    if "low" in t:
        x = alib.shelf(x, t["low"][1], -t["low"][0], loop=loop) * 10 ** (t["low"][0] / 20)
    if "high" in t:
        x = alib.shelf(x, t["high"][1], t["high"][0], loop=loop)
    return x


# what may be left of a hit so many ms after its blow, dB of the loudest 5 ms: 2 dB over the middle of films of real skating (pop: 28 in 11 films; landings: the louder of flat, 10, and off a ledge, 18;
# tools/audio/events_beside.py says where ours was off, Nov 27: second blows at 25 to 45 ms, 3 to 8 dB over the films')
AFTER = {"pop_concrete": [(18, -8.0), (25, -11.0), (30, -13.0), (50, -15.0), (100, -17.0)],
         "land_light": [(18, -3.0), (30, -4.0), (36, -8.0), (45, -10.0), (60, -9.0), (80, -11.0), (100, -12.0)],
         "land_heavy": [(18, -3.0), (25, -5.0), (36, -8.0), (45, -10.0), (60, -10.0), (100, -12.0)]}
MOST_AFTER = 8.0                                # dB that what comes after a blow is brought down at most


def single(x, after):
    """A hit whose second blow (the other truck, the board that rings on) is louder than films of real skating have it, with that brought down: after: [(ms after the blow, dB of its loudest 5 ms)],
    nothing before the first or after the last of them is touched."""
    i, n = int(hit_at(x) * SR), int(0.0025 * SR)
    e = np.convolve(k_weight(x) ** 2, np.ones(2 * n) / (2 * n), "same") + 1e-14
    ref = e[i:i + int(0.02 * SR)].max()
    t = (np.arange(len(x)) - i) / SR * 1000.0
    top = np.interp(t, [a for a, _ in after], [b for _, b in after])
    g = np.where((t >= after[0][0]) & (t <= after[-1][0]), np.clip(top - 10 * np.log10(e / ref), -MOST_AFTER, 0.0), 0.0)
    from scipy.ndimage import minimum_filter1d
    g = minimum_filter1d(g, 2 * n)
    h = np.hanning(2 * int(0.004 * SR) + 1)
    g = np.convolve(np.pad(g, len(h) // 2, "edge"), h / h.sum(), "valid")
    # (the blow stays as it is: the smoothing does not reach back into it)
    g *= np.clip((t - (after[0][0] - 5.0)) / 5.0, 0.0, 1.0)
    return x * 10 ** (g / 20)


DIES = 0.042                                     # s: the weight is down to 1/e of its loudest so long after it (its recording may stand on: what is rolled or hummed there is not its weight)


def thump(x):
    """The weight of a landing: the same recording slower, and of that only the bottom (a camera's microphone and small loudspeakers hear a landing in it), gone in a fifth of a second: whatever the recording does after its blow is the ground's and the wheels', which are heard already."""
    import soxr
    y = soxr.resample(x, SLOWER, 1.0, quality="VHQ") if SLOWER != 1.0 else x
    y = alib.lowpass(y, BOTTOM)
    y = alib.highpass(y, 36.0)
    e = np.sqrt(np.convolve(y ** 2, np.ones(480) / 480, "same"))
    k = np.nonzero(e > 0.06 * e.max())[0]
    a, b = max(0, int(k[0]) - 240), min(len(y), int(k[-1]) + 1)
    b = min(b, a + int(0.42 * SR))
    y = y[a:b].copy()
    # (from its blow, not from its loudest moment: what swells up later is the ground or the wheels, and dying from there would leave all of it as a plateau)
    w = int(0.06 * SR)
    first = e[a:b][:w]
    blow = int(np.nonzero(first > 0.5 * first.max())[0][0]) if len(first) else 0
    n = np.arange(len(y))
    y *= np.where(n > blow + int(0.02 * SR), np.exp(-(n - blow - int(0.02 * SR)) / (DIES * SR)), 1.0)
    return alib.fade(y, 0.004, min(0.12, 0.4 * len(y) / SR))


TICK_HP, TICK_OVER, TICK_APART, TICK_LONG = 2500.0, 9.0, 0.030, 0.024          # Hz under which a tick has nothing; dB it stands over the hiss around it; s to the next; s
TICKS_OF = 7                                    # ticks of one recording of rolling, the clearest


def ticks(x, most=TICKS_OF):
    """Pebbles, joints and cracks under the wheels of a recording of rolling: [(where it begins, s; what is heard, high-passed and faded)], the clearest `most`, in the order of time."""
    from scipy.ndimage import median_filter
    from scipy.signal import find_peaks
    h = SR // 1000
    y = alib.highpass(alib.highpass(x, TICK_HP), TICK_HP)
    z = alib.highpass(x, 4000.0)
    n = len(z) // h
    d = 10 * np.log10((z[:n * h].reshape(n, h) ** 2).mean(axis=1) + 1e-14)
    e = d - median_filter(d, size=91)
    k, _ = find_peaks(e, height=TICK_OVER, distance=int(TICK_APART * 1000))
    # (one that stands alone: what comes before and after it is not nearly as loud)
    k = [i for i in k if 20 < i < n - 60 and e[i] > max(e[i - 20:i - 4].max(), e[i + 14:i + 45].max()) + 3.0]
    best = sorted(sorted(k, key=lambda i: -e[i])[:most])
    out = []
    for i in best:
        j = i * h - h + int(np.argmax(np.abs(z[i * h - h:i * h + 2 * h])))
        lo = max(0, j - 4 * h)
        before = np.nonzero(np.abs(y[lo:j + 1]) > 0.25 * abs(y[j]))[0]
        a = max(0, lo + (int(before[0]) if len(before) else 0) - h)
        out.append((a / SR, alib.fade(y[a:a + int(TICK_LONG * SR)], 0.0008, 0.014)))
    return out


UNPLAYED = {"body_fall", "push_shoe", "flick_rub", "board_shoot", "kick_up", "roll_up", "skatepark_hall"}      # cut, but the game plays none of them: they are not in it (nor thanked for)
LINES = 2.0                                      # dB a thin line may stand over what is beside it in free wheels and stays as it is


def recordist(a):
    """A name as it is written, without web escapes, and without the rest of a mail address (archives name the person who put a recording there by their address)."""
    from urllib.parse import unquote
    return re.sub(r"@[^ ]*$", "", unquote(a or "").strip())


def unlined(x, lo=350.0, hi=1100.0, q=12.0, most=14.0):
    """The same without the thin steady lines between lo and hi that stand out of it (the whistle of one bearing): a narrow dip where each of them is, nothing else is touched. It goes round: what comes out of a loop loops."""
    from scipy import signal
    from scipy.ndimage import median_filter
    for _ in range(3):
        f, p = signal.welch(x if x.ndim == 1 else x.mean(axis=1), SR, nperseg=16384)
        ex = 10 * np.log10(p + 1e-18)
        ex = ex - median_filter(ex, size=137)
        ks = [k for k in np.nonzero((f > lo) & (f < hi))[0] if ex[k] > LINES + 2.0 and ex[k] == ex[max(0, k - 12):k + 13].max()]
        if not ks:
            return x
        for k in ks:
            g = -min(ex[k] - LINES, most)
            A, w = 10 ** (g / 40), 2 * np.pi * f[k] / SR
            al, c = np.sin(w) / (2 * q), np.cos(w)
            b = np.array([1 + al * A, -2 * c, 1 - al * A])
            a = np.array([1 + al / A, -2 * c, 1 - al / A])
            y = np.tile(x, (3,) + (1,) * (x.ndim - 1))
            x = signal.lfilter(b / a[0], a / a[0], y, axis=0)[len(x):2 * len(x)]
    return x


LOW_DIES = {"land_light", "land_heavy", "land_wood", "land_sketchy", "lock_concrete", "lock_metal", "coping_clack", "kerb_bump", "set_down", "board_tumble"}


def low_dies(x, at, fc=300.0, hold=0.10, down=-50.0, reach=0.55):
    """What is under fc goes down from `hold` seconds after the blow (at `at`) to `down` dB at the end of the file, smoothly; the blow and all that is over fc stay as they are. A recording of a landing goes on with
    the ground and the wheels and is cut somewhere: the wheels and the ground are heard by themselves."""
    T = len(x) / SR
    t0 = at + hold
    if T - t0 < 0.05:
        return x
    low = alib.lowpass(x, fc, order=8)
    t = np.arange(len(x)) / SR
    g = np.where(t < t0, 1.0, 10 ** (down / 20 * np.clip((t - t0) / (reach * (T - t0)), 0.0, 1.0)))
    g = np.convolve(np.pad(g, 240, "edge"), np.hanning(481) / np.hanning(481).sum(), "valid")
    return x + low * (g - 1.0)


def check_licences(cuts, S):
    """Stop before anything is written if a cut comes from a recording that may not be in the game."""
    from sources import for_game
    bad = sorted({(c["src"], S[c["src"]]["licence"]) for c in cuts if not for_game(S[c["src"]]["licence"])})
    if bad:
        raise SystemExit("not allowed in the game: " + "; ".join(f"{k} ({l})" for k, l in bad))


def hit_level(x):
    """The loudest 10 ms (K-weighted), which is how hits are set against the wheels (mix_check.py)."""
    return round(float(envelope(np.concatenate([np.zeros(960), x, np.zeros(960)])).max()), 2)


def hit_at(x):
    """Where its blow begins, s: in the first 10 ms that are nearly as loud as its loudest."""
    pad = 960
    e = envelope(np.concatenate([np.zeros(pad), x, np.zeros(pad)]))
    a = int(round(np.argmax(e >= e.max() - 3.0) * HOP * SR)) - pad
    a, b = max(0, a), min(len(x), max(0, a) + 480)
    if b <= a:
        return 0.0
    k = a + int(np.argmax(np.abs(x[a:b])))
    lo = max(0, k - int(0.004 * SR))
    before = np.nonzero(np.abs(x[lo:k + 1]) > 0.25 * abs(x[k]))[0]
    return round(float(lo + (before[0] if len(before) else 0)) / SR, 4)


SOON, SHARP = 0.028, 0.005       # s before its blow that a hit is begun at the earliest, and when the blow itself is wanted


def with_room(x, room=ROOM):
    return np.concatenate([np.zeros(int(room * SR)), x])


def starts(x, blow, first=0.0):
    """Where a player may begin a hit, s: so that its blow is soon heard, and so that it is heard nearly at once. Where the recording crosses nothing, within 2 ms, and not before `first`."""
    out = []
    for lead in (SOON, SHARP):
        k = int((blow - lead) * SR)
        lo = max(int(round(first * SR)), k - int(0.002 * SR))
        if k <= int(round(first * SR)):
            out.append(first)
            continue
        y = x[lo:k + 1]
        over = np.nonzero(y[:-1] * y[1:] <= 0)[0]
        # (of two neighbours the one nearer to nothing)
        i = int(over[-1]) + int(abs(y[over[-1] + 1]) < abs(y[over[-1]])) if len(over) else int(np.argmin(np.abs(y)))
        out.append(round((lo + i) / SR, 5))
    return tuple(out)


# ---------------------------------------------------------------- files
def write_wav(path, x, sr=SR, loop=False):
    """16-bit mono PCM with TPDF dither (fixed seed), and a forward loop over the whole file if asked."""
    r = np.random.default_rng(len(x))
    q = np.clip(np.round(np.asarray(x) * 32767 + r.random(len(x)) - r.random(len(x))), -32768, 32767).astype("<i2").tobytes()
    ck = lambda k, b: k + struct.pack("<I", len(b)) + b + (b"\0" if len(b) & 1 else b"")
    body = b"WAVE" + ck(b"fmt ", struct.pack("<HHIIHH", 1, 1, sr, sr * 2, 2, 16)) + ck(b"data", q)
    if loop:
        body += ck(b"smpl", struct.pack("<9I", 0, 0, int(round(1e9 / sr)), 60, 0, 0, 0, 1, 0) + struct.pack("<6I", 0, 0, 0, len(x) - 1, 0, 0))
    Path(path).write_bytes(b"RIFF" + struct.pack("<I", len(body)) + body)


def write_ogg(path, x, sr=SR, q=0.6):
    with sf.SoundFile(path, "w", sr, x.shape[1], format="OGG", subtype="VORBIS", compression_level=1 - q) as f:
        for i in range(0, len(x), 16384):  # libsndfile wants Vorbis in small blocks
            f.write(x[i:i + 16384].astype(np.float32))


def auto_strength(rows):
    """Takes by one recordist in one category, recorded in one go: louder than their middle by 2.5 dB = heavy, softer = light."""
    from collections import defaultdict
    gr = defaultdict(list)
    for r in rows:
        if r["cut"]["strength"] == "med" and r["cut"]["kind"] == "oneshot":
            gr[(r["cut"]["cat"], r["src"]["author"])].append(r)
    for g in gr.values():
        if len(g) < 3:
            continue
        m = np.median([r["L"] for r in g])
        for r in g:
            r["strength"] = "heavy" if r["L"] > m + 2.5 else "light" if r["L"] < m - 2.5 else "med"


def main():
    from cutlist import CUTS
    from gaps import gap_list
    from rejects import REJECT, REJECT_SOURCE
    from sources import all_sources
    S = all_sources()
    check_licences(CUTS, S)
    idx = json.load(open(CUTS_DIR / "index.json"))
    lis = json.load(open(CUTS_DIR / "listen.json"))
    rows, dropped = [], []
    for c in CUTS:
        if c["cat"] in UNPLAYED:
            continue
        k = c["id"]
        why = REJECT.get(k) or REJECT_SOURCE.get(c["src"])
        if why:
            dropped.append((k, why))
            continue
        x, sr = sf.read(CUTS_DIR / f"{k}.wav")
        assert sr == SR
        c = {**idx[k], **{q: c.get(q) for q in ("skating", "sure", "sub", "note", "surface", "strength")}}  # facts come from the cut list
        if c["clip"]:
            dropped.append((k, f"clipped in the original ({c['clip']} runs)"))
            continue
        kind = c["kind"]
        tamed = 0.0
        if c["cat"] == "wheel_spin":
            x = unlined(x)
        if c["cat"] in TONE:
            x = tone(x, c["cat"], kind == "loop")
        if c["cat"] in TAMED:
            x, tamed = tame(x)
        after = 0.0
        if c["cat"] in LOW_DIES:
            x = low_dies(x, hit_at(x))
        if c["cat"] in AFTER:
            y = single(x, AFTER[c["cat"]])
            m4 = int(0.004 * SR)
            p4 = lambda z: np.convolve(z ** 2, np.ones(m4) / m4, "same") + 1e-12
            after = float(np.max(-10 * np.log10(p4(y) / p4(x)))) if len(x) > m4 else 0.0
            x = y
        L = match_loudness(x) if kind == "oneshot" else alib.lufs(x)
        if c.get("once"):  # a passing train: the loudest 3 s, not the fades
            m = x.mean(axis=1)
            L = max(alib.lufs(x[i:i + 3 * SR]) for i in range(0, len(x) - 3 * SR, SR // 2))
        rows.append(dict(id=k, cut=c, src=S[c["src"]], x=x, L=L, P=alib.dbfs_peak(x), strength=c["strength"], tamed=tamed, after=after))
    for q in [q for q in rows if q["cut"]["cat"] == "land_heavy"]:
        x = thump(sf.read(CUTS_DIR / f"{q['id']}.wav")[0])
        rows.append(dict(id=q["id"], cut={**q["cut"], "cat": "thump"}, src=q["src"], x=x, L=match_loudness(x), P=alib.dbfs_peak(x),
                         strength=q["strength"], tamed=0.0, after=0.0))
    for q in [q for q in rows if q["cut"]["cat"].startswith("roll_") and q["cut"]["skating"]]:
        for at, x in ticks(sf.read(CUTS_DIR / f"{q['id']}.wav")[0]):
            c = {**q["cut"], "cat": "tick", "kind": "oneshot", "strength": "light", "fin": 0.0008, "fout": 0.014, "hp": TICK_HP, "lift": 0.0, "dn": None, "note": "a pebble, a joint or a crack under the wheels",
                 "span": [round(q["cut"]["span"][0] + at, 3), round(q["cut"]["span"][0] + at + len(x) / SR, 3)]}
            rows.append(dict(id=q["id"], cut=c, src=q["src"], x=x, L=alib.dbfs_peak(x), P=alib.dbfs_peak(x), strength="light", tamed=0.0, after=0.0))
    auto_strength(rows)
    for d, ext in ((SFX, ".wav"), (AMB, ".ogg")):
        d.mkdir(parents=True, exist_ok=True)
        for f in d.iterdir():  # only what an earlier run of this script wrote
            if f.suffix == ext:
                f.unlink()
    files = []
    for cat in dict.fromkeys(r["cut"]["cat"] for r in rows):
        g = [r for r in rows if r["cut"]["cat"] == cat]
        bedk = g[0]["cut"]["kind"] == "bed"
        gains = match_gains([r["L"] for r in g], [r["P"] for r in g], ceil=CEIL - (0.4 if bedk else 0.02), target=TARGET.get(cat))
        for n, (r, dB) in enumerate(zip(g, gains), 1):
            c, s = r["cut"], r["src"]
            y = r["x"] * 10 ** (dB / 20)
            kind = c["kind"]
            room = ROOM if cat in SECOND else 0.0
            if room:
                y = with_room(y)
            if bedk:
                name = f"audio/amb/{cat}_{n:02d}.ogg"
                write_ogg(GAME / name, y)
                y, _ = sf.read(GAME / name, always_2d=True)
            else:
                name = f"audio/sfx/{cat}_{n:02d}.wav"
                write_wav(GAME / name, y, loop=kind == "loop")
                y, _ = sf.read(GAME / name)
            mono = y if y.ndim == 1 else y.mean(axis=1)
            l = lis[r["id"]]
            looped = kind == "loop" or (bedk and not c.get("once"))
            pr = [f"high-pass {c['hp']} Hz (zero phase)", f"channel: {c['mono']}"]
            if kind == "loop" or (bedk and not c.get("once")):
                pr.append(f"looped with a {c['xfade']} s equal-power cross-fade into itself" + (", slow swells evened out (max 6 dB)" if c.get("flat") else ""))
            if c.get("lift"):
                pr.append(f"{c['lift']:+.0f} dB over 1.5 kHz (what the recorder lost: the colour of wheels in films of real skating)")
            if not looped and c.get("fin") is not None:
                pr.append(f"fades {c['fin'] * 1000:.0f}/{c['fout'] * 1000:.0f} ms")
            if cat == "thump":
                pr.append(f"played at {SLOWER} of its speed, and of that what is under {BOTTOM:.0f} Hz: the weight under a landing")
            if cat == "wheel_spin":
                pr.append("thin steady lines between 350 and 1100 Hz brought down to 2 dB over what is beside them (narrow dips, nothing else)")
            for k, (a, fc) in TONE.get(cat, {}).items():
                pr.append(f"{a:+.1f} dB {'under' if k == 'low' else 'over'} {fc:.0f} Hz (as films of real skating have it)")
            if c.get("dn"):
                pr.append("gentle noise reduction from the same recording's noise")
            if r["tamed"]:
                pr.append(f"its highest samples brought down {r['tamed']:.1f} dB within 1 ms around them")
            if cat in LOW_DIES:
                pr.append("what is under 300 Hz dies away from 100 ms after its blow of the file (a recording of a landing is cut where wheels and ground go on)")
            if r["after"] > 0.3:
                pr.append(f"what comes 18 to 100 ms after its blow brought down by at most {r['after']:.1f} dB (as films of real skating have it)")
            pr.append(f"gain {dB:+.1f} dB")
            if room:
                pr.append(f"{room * 1000:.0f} ms of nothing in front")
            files.append(dict(
                file="res://" + name, category=cat, kind=kind, duration=round(len(y) / SR, 4), loop=dict(begin=0, end=len(y)) if looped else None, surface=c["surface"], strength=r["strength"],
                skating=c["skating"], action_named_by_recordist=c["sure"], stands_in_for=c.get("sub"), note=c.get("note"),
                source_id=c["src"], source_span=c["span"], source_title=s["title"], author=recordist(s["author"]), licence=s["licence"], licence_url=s["licence_url"], source_url=s["page"], source_lossless=bool(s["lossless"]),
                peak_dbfs=round(alib.dbfs_peak(y), 2), rms_dbfs=round(alib.rms_db(y), 2), env_dbfs=hit_level(mono), **(dict(zip(("hit_at", "soon_at", "sharp_at"), (hit_at(mono), *starts(mono, hit_at(mono), room)))) if kind == "oneshot" else {}), lufs=round(alib.lufs(y), 2), lufs_mono=round(alib.lufs(mono), 2), lufs_match=round(match_loudness(y) if kind == "oneshot" else alib.lufs(y), 2), centroid_hz=round(alib.centroid(mono)),
                above_background_db=c.get("snr"), periodicity=round(alib.periodicity(mono)["peak"], 3) if looped else None,
                listen=dict(p_real_skate=l["p"][0], p_real_skate_in_context=l["p_context"][0], p_other=l["p"][1], p_synth=l["p"][2], p_game=l["p"][3], held_out=l["held_out"], tag_skateboard=l["tag_skateboard"],
                            speech=l["speech"], music=l["music"], sounds_like=l["sounds_like"][0][0], tags=l["tags"][:3]),
                processing="; ".join(pr), cut_id=r["id"]))
    for d, ext in ((SFX, ".wav"), (AMB, ".ogg")):  # Godot's import settings of files that are gone
        for f in d.glob(f"*{ext}.import"):
            if not f.with_suffix("").exists():
                f.unlink()
    man = dict(about="Real recordings only, under CC0, CC BY or a public-domain mark (no share-alike); see research/sources_sound.md for credits and tools/audio/build_library.py for how the files were made.",
               level="One-shots: the loudest 100 ms of every file in a category is within 3 LU (lufs_match); no peak above -3 dBFS. Loops and beds: integrated LUFS. " + "; ".join(f"{c} is held at {t:.0f} LUFS" for c, t in TARGET.items()) + ".",
               files=files, gaps=gap_list(files), left_out=[dict(cut=k, why=w) for k, w in dropped])
    json.dump(man, open(MAN, "w"), indent=1, ensure_ascii=False)
    print(len(files), "files,", len(dropped), "dropped,", len(man["gaps"]), "gaps")


if __name__ == "__main__":
    main()
