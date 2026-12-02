"""Acceptance tests for the cut sound library. Written before the library was cut.

Run: .venv/bin/python -m pytest -q tools/audio/tests/test_library.py
  SOUND_GAME=work/snap/NAME SOUND_CREDITS=FILE  in front of it: the library of a frozen copy, with credits written by credits.py --game .. --out FILE
"""
import json, os, re, sys
from pathlib import Path
import numpy as np
import pytest
import soundfile as sf

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/audio"))
import alib
from mix_check import colour

GAME = ROOT / os.environ.get("SOUND_GAME", "game")
CREDITS = ROOT / os.environ.get("SOUND_CREDITS", "research/sources_sound.md")
MAN = GAME / "audio/sfx_manifest.json"
SFX = GAME / "audio/sfx"
AMB = GAME / "audio/amb"
FIELDS = ("file", "category", "kind", "duration", "loop", "surface", "strength", "source_id", "source_span", "author",
          "licence", "licence_url", "source_url", "peak_dbfs", "rms_dbfs", "env_dbfs", "lufs", "lufs_mono", "centroid_hz", "listen", "processing")
# what the brief asks for: one-shots want 5+ takes, loops 10+ s in total
ONESHOTS = ("pop_concrete", "pop_wood", "flick", "catch", "land_light", "land_heavy", "land_wood", "land_sketchy", "push",
            "powerslide", "grind_concrete", "grind_metal", "grind_coping", "slide_metal", "slide_ledge", "lock_concrete",
            "lock_metal", "scrape", "crack", "kerb_bump", "kerb_drop", "coping_clack", "body_fall", "board_shoot",
            "board_tumble", "board_hit_wall", "kick_up", "set_down", "board_tap", "cheer", "ohh")
LOOPS = ("roll_smooth", "roll_rough", "roll_brick", "roll_wood", "roll_metal", "murmur")
AMBS = ("river", "city_hum", "autumn_birds", "wind_trees", "train_viaduct", "hall_tone", "drips", "gulls")
# no share-alike: a film of a run syncs these recordings to pictures, and BY-SA calls that an adaptation
OK_LIC = re.compile(r"^(CC0|CC BY \d|Public Domain|Public domain)")
QUIET = {"autumn_birds": -30.0}  # integrated LUFS asked for, so that the bed sits under the skating
LONG_BEDS = {"autumn_birds": (2, 3), "wind_trees": (2, 3)}  # files wanted; each at least 60 s before it repeats, in real stereo

man = json.load(open(MAN)) if MAN.exists() else {"files": [], "gaps": []}
files = man["files"]
ids = [f["file"] for f in files]
gap = {g["category"] for g in man.get("gaps", [])}


def rd(f):
    return sf.read(GAME / f["file"].replace("res://", ""), always_2d=True)


def cat(c):
    return [f for f in files if f["category"] == c]


def test_manifest_exists():
    assert files


@pytest.mark.parametrize("c", ONESHOTS)
def test_oneshot_count(c):
    n = len(cat(c))
    assert n >= 5 or c in gap, f"{c}: {n} files and not declared as a gap"


@pytest.mark.parametrize("c", LOOPS)
def test_loop_seconds(c):
    s = sum(f["duration"] for f in cat(c))
    assert s >= 10 or c in gap, f"{c}: {s:.1f} s and not declared as a gap"


@pytest.mark.parametrize("c", AMBS)
def test_ambience_present(c):
    assert cat(c) or c in gap


@pytest.mark.parametrize("f", files, ids=ids)
def test_fields(f):
    for k in FIELDS:
        assert k in f, k
    assert f["kind"] in ("oneshot", "loop", "bed")
    assert f["strength"] in ("light", "med", "heavy")


@pytest.mark.parametrize("f", files, ids=ids)
def test_licence(f):
    assert OK_LIC.match(f["licence"]) and not re.search("NC|ND|SA", f["licence"])
    assert not re.search("-(nc|nd|sa)", f["licence_url"] or "", re.I)
    assert re.match(r"^(fs|ia|wc)_", f["source_id"]), "must come from a permitted recording, never refs/clips or a generator"
    assert f["source_url"].startswith("https://")


@pytest.mark.parametrize("k", sorted({f["source_id"] for f in files}))
def test_source_record_agrees(k):
    """The licence stored beside the download, not only the manifest's copy of it."""
    r = json.load(open(ROOT / "assets_src/audio" / k / "source.json"))
    assert OK_LIC.match(r["licence"]) and not re.search("NC|ND|SA", r["licence"]) and not re.search("-(nc|nd|sa)", r["licence_url"] or "", re.I)
    assert not r.get("pruned"), "its media was deleted, the cut cannot be made again"


def test_cut_list_has_no_share_alike():
    from cutlist import CUTS
    bad = {c["src"] for c in CUTS if "SA" in json.load(open(ROOT / "assets_src/audio" / c["src"] / "source.json"))["licence"]}
    assert not bad


@pytest.mark.parametrize("c", LONG_BEDS)
def test_long_beds(c):
    a, b = LONG_BEDS[c]
    assert a <= len(cat(c)) <= b or c in gap
    for f in cat(c):
        x, sr = rd(f)
        assert f["duration"] >= 60, f["file"]
        l, r = x[:, 0], x[:, 1]
        side = 10 * np.log10(np.mean((l - r) ** 2) / np.mean((l + r) ** 2))
        assert side > -25, f"{f['file']}: both channels are the same recording ({side:.0f} dB)"


@pytest.mark.parametrize("c", QUIET)
def test_quiet_beds(c):
    for f in cat(c):
        assert abs(f["lufs"] - QUIET[c]) <= 1.0, (f["file"], f["lufs"])


@pytest.mark.parametrize("f", [f for f in files if f["kind"] == "bed" and f["loop"]], ids=[f["file"] for f in files if f["kind"] == "bed" and f["loop"]])
def test_bed_seam(f):
    x, sr = rd(f)
    assert alib.seam_jump(x.mean(axis=1)) <= 3.0


@pytest.mark.parametrize("f", files, ids=ids)
def test_format_and_peak(f):
    x, sr = rd(f)
    assert sr == 48000
    assert x.shape[1] == (2 if f["kind"] == "bed" else 1)
    assert abs(len(x) / sr - f["duration"]) < 0.01
    pk = alib.dbfs_peak(x)
    assert pk <= -2.9 + (0.6 if f["kind"] == "bed" else 0)  # ogg may overshoot a little
    if f["kind"] != "bed":
        assert abs(pk - f["peak_dbfs"]) < 0.1


@pytest.mark.parametrize("f", files, ids=ids)
def test_no_clipping(f):
    x, sr = rd(f)
    assert alib.clip_runs(x) == 0


@pytest.mark.parametrize("f", [f for f in files if f["kind"] == "oneshot"], ids=[f["file"] for f in files if f["kind"] == "oneshot"])
def test_oneshot_edges(f):
    x, sr = rd(f)
    assert abs(x[0]).max() < 0.004 and abs(x[-1]).max() < 0.004
    e = int(0.002 * sr)
    assert np.abs(x[-e:]).max() < 0.1 * np.abs(x).max() + 0.002


@pytest.mark.parametrize("f", [f for f in files if f["kind"] == "loop"], ids=[f["file"] for f in files if f["kind"] == "loop"])
def test_loop_seamless(f):
    x, sr = rd(f)
    m = x.mean(axis=1)
    assert f["loop"] and f["loop"]["begin"] == 0 and f["loop"]["end"] == len(x)
    assert alib.seam_jump(m) <= 3.0
    lim = 0.8 if f["surface"] in ("brick", "pavers", "slabs") else 0.55  # evenly laid bricks really are periodic
    assert alib.periodicity(m)["peak"] <= lim


@pytest.mark.parametrize("f", [f for f in files if f["category"].startswith("roll_") and f["kind"] == "loop" and f["skating"]], ids=lambda f: f["file"].split("/")[-1])
def test_wheels_are_as_bright_as_in_films(f):
    """Colour of rolling wheels in films of real skating (tools/audio/real_events.py, the 0.6 s before 21 pops), dB against their K-weighted level:
    1.2 to 4 kHz -11.2 (nine in ten over -14.4), 4 to 11 kHz -21.3. A place lies over them in the game and fills the top: the wheels by themselves may
    be a little darker there."""
    c = colour(rd(f)[0].mean(axis=1))
    assert -14.4 <= c["high"] <= -7.0, c
    assert c["top"] >= -27.0, c


@pytest.mark.parametrize("c", sorted({f["category"] for f in files if f["kind"] != "bed"}))
def test_category_loudness(c):
    fs = cat(c)
    L = [f["lufs_match"] for f in fs]
    if c == "tick":
        # (24 thousandths of a second: set by their peak, and how big each is is thrown when it is played)
        assert max(abs(f["peak_dbfs"] + 6.0) for f in fs) < 0.3
        return
    assert max(L) - min(L) <= 3.0, f"{c}: spread {max(L)-min(L):.1f} LU"
    assert max(f["peak_dbfs"] for f in fs) >= -3.3, "nothing in the category reaches the -3 dBFS ceiling"


def test_no_stray_files():
    have = {str(p.relative_to(GAME)) for d in (SFX, AMB) if d.exists() for p in d.iterdir() if p.suffix in (".wav", ".ogg")}
    want = {f["file"].replace("res://", "") for f in files}
    assert have == want, sorted(have ^ want)[:10]


def test_every_source_is_credited():
    t = CREDITS.read_text()
    for s in sorted({f["source_id"] for f in files}):
        assert f"`{s}`" in t, s


def test_credits_show_no_share_alike_in_the_library():
    t = CREDITS.read_text()
    a, b = t.index("## In the library: recordings of skateboarding"), t.index("## Taken out of the library: share-alike")
    assert not re.search(r"BY-(NC-)?SA|/by-(nc-)?sa/", t[a:b], re.I)
    from cutlist import SHARE_ALIKE_OUT
    c = t[b:]
    for k in SHARE_ALIKE_OUT:
        assert f"`{k}`" in c, k
        assert k not in {f["source_id"] for f in files}


def test_distinct_takes():
    """No file is a copy of another: the spans cut from one source must not be the same."""
    seen = {}
    for f in files:
        # (the weight under a landing is a landing played slower, and only its bottom: the same span once more)
        k = (f["source_id"], tuple(f["source_span"]), f["category"] if f["category"] in ("thump", "tick") else "")
        assert k not in seen, (f["file"], seen[k])
        seen[k] = f["file"]


def test_there_are_ticks_of_wheels():
    """Short, of several recordings of rolling, of several grounds, and none of them loud for its length (rounds/04/sound/ticks.py counts what is heard of them)."""
    t = cat("tick")
    assert len(t) >= 30 and len({f["source_id"] for f in t}) >= 6 and len({f["surface"] for f in t}) >= 3, len(t)
    for f in t:
        assert 0.010 <= f["duration"] <= 0.040 and f["skating"], f["file"]


def test_every_weight_in_the_library_dies_away():
    """(The same for the files that ship: rounds/04/sound/low_after.py.)"""
    from test_build import dies_away
    for f in cat("thump"):
        x, sr = rd(f)
        at = dies_away(x.mean(axis=1), sr)
        assert at[0] < -9 and at[1] < -16 and at[2] < -25 and at[3] < -35, (f["file"], at)


def test_no_hit_ends_in_a_low_hum():
    """(What is under 300 Hz is gone before a file of a hit is over, so that no hit is a block of low noise cut off: rounds/04/sound/block.py.)"""
    from test_build import low_end
    for c in ("land_light", "land_heavy", "land_wood", "land_sketchy", "lock_metal", "lock_concrete", "coping_clack", "set_down", "kerb_bump", "board_tumble"):
        for f in cat(c):
            x, sr = rd(f)
            if f["duration"] > 0.20:                          # (what is shorter is the blow itself: two files of 0.16 s, land_light_11 and kerb_bump_06, end at -18 and -6 dB of their bottom, under a 40 ms fade)
                assert low_end(x.mean(axis=1), sr) < -20, (f["file"], low_end(x.mean(axis=1), sr))


def test_every_weight_in_the_library_dies_from_its_blow():
    """(Not from its loudest moment, which can be a fifth of a second later: the swell of no. 8, 9 and 10 was the rest of the block that two critics saw.)"""
    from test_build import from_the_blow
    for f in cat("thump"):
        x, sr = rd(f)
        a, b = from_the_blow(x.mean(axis=1), sr)
        assert a < -9 and b < -16, (f["file"], a, b)
