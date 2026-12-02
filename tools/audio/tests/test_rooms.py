"""Rooms of real places: what is heard of a hit after the hit (tools/audio/rooms.py). Written before it."""
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import alib
import rooms as R

SR = alib.SR


def noise(n, seed=1):
    return np.random.default_rng(seed).standard_normal(n)


def a_room(direct=1.0, secs=1.2, rt=0.8, at=0.02, level=0.02, seed=2):
    """An impulse response: a direct sound, then a tail of noise (stereo)."""
    n = int(secs * SR)
    x = np.zeros((n, 2))
    k = int(at * SR)
    t = np.arange(n - k) / SR
    for c in range(2):
        y = noise(n - k, seed + c) * level * 10 ** (-3 * t / rt)
        y[:int(0.012 * SR)] = 0.0
        x[k:, c] = y
        x[k, c] += direct
    return x


def test_the_direct_sound_is_not_in_the_tail_and_the_tail_is_as_strong_as_the_distance_says():
    h = a_room()
    for r0, want in ((3.4, 0.0), (6.8, -6.02), (13.6, -12.04)):
        y = R.tail_of(h, r0)
        assert np.abs(y[:int(R.FROM * SR) - 1]).max() < 1e-9
        e = 10 * np.log10(np.sum(y ** 2) / 2)
        tail = h.copy()
        tail[:int(0.02 * SR) + 40] = 0.0
        assert abs(e - (10 * np.log10(np.sum(tail ** 2) / 2) + want)) < 0.4        # (a direct sound of 1 is as strong as the hit itself)
    # a louder loudspeaker is not a louder room
    a, b = R.tail_of(a_room(direct=1.0, level=0.02), 5.0), R.tail_of(a_room(direct=0.25, level=0.005), 5.0)
    assert abs(10 * np.log10(np.sum(a ** 2) / np.sum(b ** 2))) < 0.2


def test_b_format_has_a_left_and_a_right():
    n = 4800
    s = noise(n)
    for deg, left in ((60.0, True), (-60.0, False)):
        a = np.radians(deg)
        b = np.stack([s / np.sqrt(2), s * np.cos(a), s * np.sin(a), 0 * s], axis=1)
        y = R.stereo(b)
        l, r = np.sum(y[:, 0] ** 2), np.sum(y[:, 1] ** 2)
        assert (l > 1.5 * r) == left and (r > 1.5 * l) == (not left)
    x = np.stack([s, 0.5 * s], axis=1)
    assert R.stereo(x) is x                       # two sides are two sides


def test_what_is_left_of_a_hit_in_a_room():
    hit = np.zeros(int(0.3 * SR))
    hit[200:3000] = noise(2800) * np.exp(-np.arange(2800) / 600)
    y = R.after(hit, R.tail_of(a_room(), 3.4))
    assert y.ndim == 2 and y.shape[1] == 2
    assert len(y) > 0.4 * SR
    assert np.abs(y[-100:]).max() < 1e-3 * np.abs(y).max() + 1e-6
    # it begins with the hit, not before and not long after
    e = np.convolve(np.sum(y ** 2, axis=1), np.ones(240), "same")
    k = int(np.argmax(e > 0.01 * e.max()))
    assert 200 / SR <= k / SR <= 0.05


def test_wheels_in_a_room_go_round_without_a_seam():
    t = np.arange(4 * SR) / SR
    loop = noise(len(t)) * 0.1
    y = R.round_and_round(loop, R.tail_of(a_room(secs=6.0, rt=3.0), 3.4))
    assert y.shape == (len(loop), 2)
    # the same as wheels that have been rolling for a long time
    long = np.concatenate([loop] * 4)
    from scipy.signal import fftconvolve
    z = fftconvolve(long, R.tail_of(a_room(secs=6.0, rt=3.0), 3.4)[:, 0])[2 * len(loop):3 * len(loop)]
    assert np.sqrt(np.mean((y[:, 0] - z) ** 2)) < 0.02 * np.sqrt(np.mean(z ** 2))


def test_every_room_of_the_game_has_a_place():
    import re
    src = (alib.ROOT / "game/src/audio/place_sound.gd").read_text()
    kinds = set(re.findall(r'^\t"(\w+)": \{"', src[src.index("const MIX"):src.index("const WEIR")], re.M))
    assert kinds and kinds <= set(R.PLACES), kinds - set(R.PLACES)
    for k, q in R.PLACES.items():
        assert (alib.ROOT / "assets_src/audio" / q["src"] / "source.json").exists(), k
        assert (alib.ROOT / "assets_src/audio" / q["src"] / q["file"]).exists(), k


def test_big_rooms_ring_longer_than_small_ones_and_out_of_doors_hardly_at_all():
    e = {k: R.ring(R.impulse(k)) for k in R.PLACES}
    assert e["hall"] > 2.0 and e["hall"] > e["tunnel"] > e["bowl"]          # (trees ring long too, but 18 dB down: below)
    assert e["tunnel"] > 0.4
    lv = {k: R.level(R.impulse(k)) for k in R.PLACES}
    assert lv["hall"] > -9.0 and lv["tunnel"] > -9.0 and lv["pipe"] > -9.0
    for k in ("open", "yard", "river", "channel", "bowl"):
        assert lv[k] < lv["tunnel"] - 3.0, (k, lv)


def test_a_room_is_not_stronger_than_its_hits():
    r = np.random.default_rng(6)
    hits = []
    for k in range(4):
        n = int(0.25 * SR)
        hits.append(0.2 * r.standard_normal(n) * np.exp(-np.arange(n) / (0.03 * SR)))
    strong, weak = R.tail_of(a_room(level=0.2), 3.4), R.tail_of(a_room(level=0.001), 3.4)
    for h, kind in ((strong, "tunnel"), (weak, "tunnel"), (strong, "open")):
        db, was = R.held(h, hits, kind)
        assert abs(R.against(h * 10 ** (db / 20), hits) - min(was, R.MOST[kind])) < 0.1
        assert db <= 0.0
    assert R.held(weak, hits, "tunnel")[0] == 0.0
    assert R.MOST["hall"] > R.MOST["bowl"] > R.MOST["open"]


def test_the_rooms_are_built_out_of_the_library(tmp_path):
    import json
    import soundfile as sf
    (tmp_path / "audio/sfx").mkdir(parents=True)
    files = []
    for cat, kind, secs in (("pop_concrete", "oneshot", 0.3), ("land_light", "oneshot", 0.4), ("roll_smooth", "loop", 3.0), ("grind_metal", "oneshot", 1.2)):
        n = int(secs * SR)
        x = 0.1 * noise(n)
        if kind == "oneshot":
            x *= np.exp(-np.arange(n) / (0.1 * SR))
        for i in (1, 2):
            f = "audio/sfx/%s_%02d.wav" % (cat, i)
            sf.write(tmp_path / f, x, SR)
            files.append(dict(file="res://" + f, category=cat, kind=kind, skating=True, duration=secs, lufs=-20.0, strength="med", source_id="x"))
    json.dump(dict(files=files), open(tmp_path / "audio/sfx_manifest.json", "w"))
    n = R.build(tmp_path, kinds=("hall", "open"))
    m = json.load(open(tmp_path / "audio/room_manifest.json"))
    assert n == len(m["files"]) > 0
    tails = [f for f in m["files"] if f["kind"] == "tail"]
    loops = [f for f in m["files"] if f["kind"] == "loop"]
    assert {(f["room"], f["category"]) for f in tails} == {(r, c) for r in ("hall", "open") for c in ("pop_concrete", "land_light")}
    assert {(f["room"], f["category"]) for f in loops} == {("hall", "roll_smooth"), ("hall", "grind_metal")}         # (out of doors wheels have no room)
    for f in m["files"]:
        y, sr = sf.read(tmp_path / f["file"].replace("res://", ""), always_2d=True)
        assert sr == SR and y.shape[1] == 2 and np.abs(y).max() < 0.99 and np.abs(y).max() > 1e-4
        assert abs(len(y) / SR - f["duration"]) < 0.05
    assert all(f["of"] and all(g.startswith("res://audio/sfx/" + f["category"]) for g in f["of"]) for f in m["files"])      # (whose recordings: for the list of sources)
    assert all("lufs" in f for f in loops) and {q["kind"] for q in m["places"]} == {"hall", "open"}
    for q in m["places"]:
        assert q["licence"].startswith("CC BY") and q["author"] and q["page"].startswith("https://")
