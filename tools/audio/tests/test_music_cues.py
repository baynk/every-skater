"""Where a song opens up (tools/audio/music_cues.py). Written before it."""
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import music_cues as M

SR = 22050


def a_song(bpm=120.0, quiet_bars=8, loud_bars=24, at=0.3, seed=4):
    """Hats all the time; from the drop on a drum on every beat and a bass."""
    r = np.random.default_rng(seed)
    beat = 60.0 / bpm
    n = int((at + (quiet_bars + loud_bars) * 4 * beat + 1.0) * SR)
    x = 0.002 * r.standard_normal(n)
    for b in range((quiet_bars + loud_bars) * 4):
        k = int((at + b * beat) * SR)
        m = int(0.05 * SR)
        x[k:k + m] += 0.05 * r.standard_normal(m) * np.exp(-np.arange(m) / (0.008 * SR))
        if b >= quiet_bars * 4:
            m = int(0.25 * SR)
            t = np.arange(m) / SR
            loud = 0.5 if b % 4 == 0 else 0.3
            x[k:k + m] += loud * np.sin(2 * np.pi * 60 * t) * np.exp(-t / 0.09)
    return x, at + quiet_bars * 4 * beat


def test_the_drop_is_found_on_its_beat():
    for bpm, bars in ((120.0, 8), (96.0, 6), (140.0, 12)):
        x, want = a_song(bpm, bars)
        c = M.cues(x, SR)
        assert c["drop"] is not None and abs(c["drop"] - want) < 0.06, (bpm, c["drop"], want)
        assert c["rise"] > 3.0
        # what comes before it: whole bars, up to it
        assert abs((c["drop"] - c["intro"]) / (240.0 / bpm) - round((c["drop"] - c["intro"]) / (240.0 / bpm))) < 0.05 and 2.0 < c["drop"] - c["intro"] < 12.0


def test_a_song_that_is_the_same_all_the_way_has_none():
    x, _ = a_song(quiet_bars=0, loud_bars=30)
    assert M.cues(x, SR)["drop"] is None


def test_a_noted_place_is_taken_to_its_beat():
    x, want = a_song(120.0, 8)
    # (0.4 s off until 0a2af742: at 120 beats a minute that is 0.1 s before the next beat, and "its beat" is that one: 16.797 for 16.3. music_cues.py took a place to its bar until then and to the beat since, within NEAR, which went 0.7 -> 0.2 in the same commit)
    c = M.cues(x, SR, near=want + 0.15)
    assert abs(c["drop"] - want) < 0.02 and abs((c["drop"] - c["intro"]) / 2.0 - round((c["drop"] - c["intro"]) / 2.0)) < 0.03
