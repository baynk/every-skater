#!/usr/bin/env python3
"""The rooms of the game, out of recorded impulse responses of real places: what is heard of a hit after the hit, and wheels and grinds as the room gives them back.

  .venv/bin/python -I tools/audio/rooms.py look                     how long and how strong every room is
  .venv/bin/python -I tools/audio/rooms.py build [--game DIR]       game/audio/room/*.ogg and game/audio/room_manifest.json out of game/audio/sfx

A hit's recording is run through what the place did to a sweep or a shot (convolution), without the direct sound, which the recording has already. How strong the
tail is against the hit is not chosen: the impulse response says how strong the room was against the direct sound at the distance it was measured from; at the
camera's (3.4 m) the direct sound is stronger by the distance. Nothing here is made up: no synthetic tails.
"""
import json, sys
from pathlib import Path
import numpy as np
from scipy import signal
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib

SR = alib.SR
BASE = alib.ROOT / "assets_src/audio"
CAMERA = 3.4                       # m, where the game's camera rides
FROM = 0.006                       # s after the direct sound from which on it is the room (the ground's own echo is in the recordings)
PLACES = {
    # kind of place in the game -> the place that stands for it, how far the loudspeaker was, how much of it is used
    "hall": dict(src="oa_r1_nuclear_reactor_hall", file="r1_ortf-48k.wav", metres=14.88, secs=3.6, why="a hall as high and as hard as the turbine hall"),
    "tunnel": dict(src="oa_hoffmann_lime_kiln_langcliffeuk", file="ir_p2.wav", metres=6.0, secs=1.0, why="a low brick vault, open at its ends: the undercroft"),
    "pipe": dict(src="oa_gill_heads_mine", file="mine_site2_2way_bformat.wav", metres=5.0, secs=1.0, why="a narrow round gallery: the penstocks"),
    "yard": dict(src="oa_koli_national_park_summer", file="koli_summer_site2_4way_bformat.wav", metres=9.0, secs=0.9, why="open ground with hard faces some way off: the forecourt and the plaza"),
    "bowl": dict(src="oa_trollers_gill", file="dales_site2_4way_bformat.wav", metres=5.5, secs=0.7, why="between faces of rock: the basin's walls"),
    "channel": dict(src="oa_trollers_gill", file="dales_site3_4way_bformat.wav", metres=5.5, secs=0.7, why="a narrow gorge: the tailrace"),
    "open": dict(src="oa_wheldrake_wood", file="S1R1_SF.wav", metres=10.0, secs=0.9, why="trees"),
    "river": dict(src="oa_koli_national_park_summer", file="koli_summer_site3_4way_bformat.wav", metres=9.0, secs=0.7, why="open, with something across the water"),
}


def stereo(x):
    """Two sides: of four channels (W X Y Z) two cardioids 60 degrees to the left and to the right."""
    if x.ndim == 1:
        return np.stack([x, x], axis=1)
    if x.shape[1] == 2:
        return x
    w, f, l = np.sqrt(2.0) * x[:, 0], x[:, 1], x[:, 2]
    c, s = np.cos(np.radians(60.0)), np.sin(np.radians(60.0))
    return np.stack([0.5 * (w + c * f + s * l), 0.5 * (w + c * f - s * l)], axis=1)


def onset(x):
    m = np.abs(x).max(axis=1)
    k = int(np.argmax(m))
    lo = max(0, k - int(0.003 * SR))
    b = np.nonzero(m[lo:k + 1] > 0.3 * m[k])[0]
    return lo + int(b[0])


def tail_of(h, metres):
    """The room alone, for a hit that is heard from the camera: direct sound (0.5 ms before to FROM after its beginning) out, as strong as it is against it there."""
    k = onset(h)
    n = int(FROM * SR)
    direct = np.sum(h[max(0, k - 24):k + n] ** 2) / h.shape[1]
    y = h[k:].copy()
    f = int(0.002 * SR)
    y[:n - f] = 0.0
    y[n - f:n] *= 0.0
    y[n:n + f] *= np.linspace(0.0, 1.0, f)[:, None]
    return y * (CAMERA / metres) / np.sqrt(direct + 1e-20)


def impulse(kind):
    q = PLACES[kind]
    import soundfile as sf
    import soxr
    x, sr = sf.read(BASE / q["src"] / q["file"], always_2d=True)
    if sr != SR:
        x = soxr.resample(x, sr, SR, quality="VHQ")
    h = stereo(x)
    y = tail_of(h, q["metres"])[:int(q["secs"] * SR)]
    y = np.stack([alib.highpass(y[:, c], 60) for c in range(2)], axis=1)
    y[:int((FROM - 0.0005) * SR)] = 0.0
    # (it goes to nothing where it is cut off)
    f = int(0.4 * len(y))
    y[-f:] *= (0.5 + 0.5 * np.cos(np.pi * np.arange(f) / f))[:, None]
    return y


def level(y):
    """dB of the room against the direct sound."""
    return float(10.0 * np.log10(np.sum(y ** 2) / y.shape[1] + 1e-20))


def ring(y):
    """Reverberation time, s (from -5 to -25 dB, the middle of the band)."""
    z = signal.sosfilt(signal.butter(3, [700, 1400], "band", fs=SR, output="sos"), y.mean(axis=1))
    e = np.cumsum(z[::-1] ** 2)[::-1]
    e = 10 * np.log10(e / e[0] + 1e-12)
    a, b = int(np.argmax(e <= -5)), int(np.argmax(e <= -25))
    return (b - a) / SR * 3.0 if b > a else 0.0


def after(hit, h, floor=-58.0):
    """What the room gives back of a hit, to where it is `floor` dB under its loudest."""
    y = np.stack([signal.fftconvolve(hit, h[:, c]) for c in range(2)], axis=1)
    e = np.sqrt(np.convolve(np.sum(y ** 2, axis=1), np.ones(960) / 960, "same"))
    k = np.nonzero(e > e.max() * 10 ** (floor / 20))[0]
    y = y[:min(len(y), int(k[-1]) + 1 if len(k) else len(y))]
    f = min(len(y) // 3, int(0.15 * SR))
    y[-f:] *= (0.5 + 0.5 * np.cos(np.pi * np.arange(f) / f))[:, None]
    return y


def round_and_round(loop, h):
    """A loop as the room gives it back when it has been going for ever: as long as the loop."""
    n = len(loop)
    out = np.zeros((n, 2))
    for c in range(2):
        w = np.zeros(n)
        for i in range(0, len(h), n):
            p = h[i:i + n, c]
            w[:len(p)] += p
        out[:, c] = np.fft.irfft(np.fft.rfft(loop, n) * np.fft.rfft(w, n), n)
    return out


# dB a room may give back of a hit at the most (K-weighted energy of what comes back against the hit's own): more, and one landing lies over the next. (Low vaults and halls are
# stronger than that below 1 kHz; the recordings carry the ground and the walls they were made at, too.)
MOST = {"hall": -2.5, "tunnel": -4.0, "pipe": -4.5, "bowl": -7.0, "yard": -10.0, "channel": -10.0, "open": -14.0, "river": -15.0}


def against(h, hits):
    """What the room gives back of these hits, dB against themselves (the middle of them)."""
    from build_library import k_weight
    e = lambda x: np.sum(k_weight(x) ** 2)
    return float(np.median([10 * np.log10(np.mean([e(signal.fftconvolve(x, h[:, c])) for c in range(2)]) / e(x)) for x in hits]))


def held(h, hits, kind):
    """(dB the room is turned down by, what it gave back before)."""
    was = against(h, hits)
    return min(0.0, MOST.get(kind, -14.0) - was), was


# what is heard again of the room: how many recordings of a kind of hit are run through it
HITS = {"pop_concrete": 3, "pop_wood": 2, "land_light": 3, "land_heavy": 3, "land_wood": 2, "land_sketchy": 2, "lock_metal": 3, "lock_concrete": 2, "coping_clack": 2, "board_tumble": 3,
        "board_hit_wall": 2, "bail": 3, "catch": 2, "set_down": 2, "kerb_bump": 2, "crack_one": 2, "push": 2, "board_tap": 1, "flick": 1}
# what lasts, and where that has a room
LAST = {"roll_smooth": 1, "roll_rough": 1, "roll_brick": 1, "roll_slabs": 1, "roll_wood": 1, "roll_metal": 1, "grind_metal": 1, "grind_concrete": 1, "slide_metal": 1, "slide_ledge": 1, "powerslide": 1,
        "scrape": 1}
LASTING = ("hall", "tunnel", "pipe", "bowl")
LOOP = 5.0                         # s of what is joined together for something that lasts


def joined(takes, secs=LOOP, over=0.12):
    """Takes of something that lasts, one after another with equal-power crossings, again and again, so that its end goes into its beginning."""
    n, f = int(secs * SR), int(over * SR)
    out = np.zeros(n + f)
    at, i = 0, 0
    up = np.sin(0.5 * np.pi * np.arange(f) / f)
    while at < n:
        x = takes[i % len(takes)]
        i += 1
        g = np.ones(len(x))
        k = min(f, len(x) // 2)
        g[:k] *= up[:k] if at else 1.0
        g[-k:] *= up[:k][::-1]
        m = min(len(x), n + f - at)
        out[at:at + m] += (x * g)[:m]
        at += len(x) - k
    y = out[:n].copy()
    y[:f] = y[:f] * up + out[n:n + f] * up[::-1]
    return y


def build(game, kinds=tuple(PLACES)):
    import soundfile as sf
    from build_library import write_ogg
    game = Path(game)
    man = json.load(open(game / "audio/sfx_manifest.json"))
    out = game / "audio/room"
    out.mkdir(parents=True, exist_ok=True)
    for f in out.glob("*.ogg"):                # only what an earlier run of this script wrote
        f.unlink()
    by = {}
    for f in man["files"]:
        if f.get("skating") and f["kind"] in ("oneshot", "loop"):
            by.setdefault(f["category"], []).append(f)
    read = lambda f: sf.read(game / f["file"].replace("res://", ""))[0]
    files, places = [], []

    def put(room, cat, kind, n, y, **more):
        name = "audio/room/%s_%s_%02d.ogg" % (room, cat, n)
        write_ogg(game / name, y, q=0.5)
        files.append(dict(file="res://" + name, room=room, category=cat, kind=kind, duration=round(len(y) / SR, 4), peak_dbfs=round(alib.dbfs_peak(y), 2), **more))

    some = [read(by[c][i]) for c in ("pop_concrete", "land_light", "land_heavy", "lock_metal", "lock_concrete") if c in by for i in range(min(3, len(by[c])))]
    for room in kinds:
        h = impulse(room)
        down, was = held(h, some, room)
        h = h * 10 ** (down / 20)
        q = PLACES[room]
        s = json.load(open(BASE / q["src"] / "source.json"))
        places.append(dict(kind=room, source_id=q["src"], file=q["file"], metres=q["metres"], why=q["why"], level_db=round(level(h), 1), gives_back_db=round(was + down, 1), turned_down_db=round(-down, 1), rings_s=round(ring(h), 2), title=s["title"], author=s["author"],
                           licence=s["licence"], licence_url=s["licence_url"], page=s["page"], taken=s["retrieved"]))
        for cat, n in HITS.items():
            of = by.get(cat, [])
            # (spread over the recordings there are)
            for i in range(min(n, len(of))):
                f = of[i * len(of) // min(n, len(of))]
                put(room, cat, "tail", i + 1, after(read(f), h), of=[f["file"]])
        if room in LASTING:
            for cat in LAST:
                of = by.get(cat, [])
                if not of:
                    continue
                # (every take as loud as the kind is meant to be: what is put on top in the game starts from there)
                takes = [read(f) * 10 ** ((-23.0 - f["lufs"]) / 20) for f in of]
                x = takes[0] if of[0]["kind"] == "loop" else joined(takes)
                put(room, cat, "loop", 1, round_and_round(x, h), lufs=-23.0, of=[f["file"] for f in (of[:1] if of[0]["kind"] == "loop" else of)])
    json.dump(dict(about="Rooms out of recorded impulse responses of real places (tools/audio/rooms.py): what they give back of the game's own recordings of skateboarding. A tail is played as loud as "
                   "its hit; a loop stands for wheels or a grind at `lufs`.", places=places, files=files), open(game / "audio/room_manifest.json", "w"), indent=1, ensure_ascii=False)
    return len(files)


if __name__ == "__main__":
    if sys.argv[1:2] == ["build"]:
        g = alib.ROOT / "game"
        if "--game" in sys.argv[2:-1]:
            g = Path(sys.argv[sys.argv.index("--game") + 1]).resolve()
        print(build(g), "files")
    if sys.argv[1:2] == ["look"]:
        for k in PLACES:
            y = impulse(k)
            print("%-8s rings %.2f s, %5.1f dB against the direct sound at %.1f m   (%s, %s)" % (k, ring(y), level(y), CAMERA, PLACES[k]["src"], PLACES[k]["file"]))
