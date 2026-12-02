"""Tests for the pieces of the library builder. Written before build_library.py and alib.to_mono.

Run: .venv/bin/python -m pytest -q tools/audio/tests/test_build.py
"""
import struct, sys
from pathlib import Path
import numpy as np
import pytest
import soundfile as sf

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/audio"))
import alib
import build_library as B

R = np.random.default_rng(1)
SR = alib.SR


def chunks(path):
    b = Path(path).read_bytes()
    assert b[:4] == b"RIFF" and b[8:12] == b"WAVE" and struct.unpack("<I", b[4:8])[0] == len(b) - 8
    i, out = 12, {}
    while i < len(b):
        n = struct.unpack("<I", b[i + 4:i + 8])[0]
        out[b[i:i + 4]] = b[i + 8:i + 8 + n]
        i += 8 + n + (n & 1)
    return out


def test_match_gains_meets_ceiling_and_spread():
    L = R.uniform(-40, -10, 9)
    P = L + R.uniform(6, 20, 9)
    g = B.match_gains(L, P)
    assert (P + g <= -3 + 1e-6).all()
    assert (L + g).max() - (L + g).min() <= 2.9 + 1e-6
    assert abs((P + g).max() + 3) < 1e-6, "at least one file must reach the ceiling"


def test_match_gains_single_file():
    assert abs(B.match_gains(np.array([-20.0]), np.array([-8.0]))[0] - 5.0) < 1e-6


def test_match_gains_equal_crest_gives_equal_peaks():
    g = B.match_gains(np.array([-20.0, -30.0]), np.array([-8.0, -18.0]))
    assert np.allclose(g, [5.0, 15.0])


def test_match_gains_to_a_wanted_level():
    g = B.match_gains(np.array([-20.0, -41.0]), np.array([-8.0, -12.0]), target=-30.0)
    assert np.allclose(np.array([-20.0, -41.0]) + g, [-30.0, -32.0]), "the second one meets the peak ceiling first"
    assert (np.array([-8.0, -12.0]) + g <= -3 + 1e-6).all()


def a_hit(click=0.9, ring=0.12, seed=3):
    """A board coming down: a ring of noise that dies away, and a click of a fraction of a millisecond far over it at its beginning."""
    r = np.random.default_rng(seed)
    n = int(0.3 * alib.SR)
    x = r.standard_normal(n) * ring * np.exp(-np.arange(n) / (0.05 * alib.SR))
    k = int(0.02 * alib.SR)
    x[k:k + 14] += click * np.hanning(14)
    return alib.fade(x, 0.002, 0.04)


def test_a_click_far_over_its_own_hit_is_tamed_by_a_few_db_and_no_more():
    x = a_hit()
    crest = alib.dbfs_peak(x) - B.hit_level(x)
    assert crest > B.CREST + 2.0
    y, took = B.tame(x)
    assert len(y) == len(x)
    assert 1.0 < took <= B.MOST_TAMED + 1e-6
    assert abs((alib.dbfs_peak(x) - alib.dbfs_peak(y)) - took) < 0.15
    assert B.hit_level(x) - B.hit_level(y) < 0.5 * took          # it is as loud as it was, nearly: that is what it is for
    far = np.r_[0:int(0.015 * alib.SR), int(0.03 * alib.SR):len(x)]
    assert np.allclose(x[far], y[far])                            # only around the click
    assert (np.abs(y) <= np.abs(x) + 1e-9).all()
    assert alib.clip_runs(y) == 0                                 # nothing is cut flat


def test_a_hit_that_is_not_peaky_is_left_as_it_is():
    x = a_hit(click=0.0)
    y, took = B.tame(x)
    assert took == 0.0 and np.array_equal(x, y)


def test_where_the_blow_of_a_hit_is():
    for at in (0.0, 0.02, 0.06):
        x = np.concatenate([np.zeros(int(at * alib.SR)), a_hit(click=0.0)])          # (it is loudest at its beginning)
        assert at - 0.001 <= B.hit_at(x) <= at + 0.006
    # one truck, then both: it is the louder one
    r = np.random.default_rng(5)
    n = int(0.25 * alib.SR)
    x = r.standard_normal(n) * 0.02 * np.exp(-np.arange(n) / (0.03 * alib.SR))
    k = int(0.055 * alib.SR)
    x[k:] += r.standard_normal(n - k) * 0.2 * np.exp(-np.arange(n - k) / (0.03 * alib.SR))
    assert abs(B.hit_at(x) - 0.055) < 0.004


def test_a_hit_may_be_begun_late_without_a_click():
    for at in (0.0, 0.01, 0.04, 0.09):
        r = np.random.default_rng(int(at * 1000))
        n = int((at + 0.2) * alib.SR)
        t = np.arange(n) / alib.SR
        x = 0.05 * np.sin(2 * np.pi * 90 * t) + 0.02 * np.sin(2 * np.pi * 700 * t + 1.0) + 0.002 * r.standard_normal(n)
        k = int(at * alib.SR)
        x[k:] += 0.5 * r.standard_normal(n - k) * np.exp(-np.arange(n - k) / (0.02 * alib.SR))
        blow = B.hit_at(x)
        soon, sharp = B.starts(x, blow)
        assert 0.0 <= soon <= sharp <= blow
        assert blow - soon <= 0.031 and blow - sharp <= 0.008
        for s in (soon, sharp):
            # (it begins where the recording is nearly nothing, unless that is its own beginning)
            assert s == 0.0 or abs(x[int(round(s * alib.SR))]) < 0.25 * np.abs(x[max(0, k - 2400):max(1, k)]).max() + 1e-3


def test_what_is_heard_second_can_be_begun_later_to_the_sample():
    """Two recordings of one landing are two trucks: the second blow comes a moment after the first. Its file has room in front for that, and begun as usual nothing of the room is heard."""
    r = np.random.default_rng(11)
    for at in (0.003, 0.02, 0.05):
        n = int((at + 0.2) * alib.SR)
        x = 0.01 * r.standard_normal(n)
        k = int(at * alib.SR)
        x[k:] += 0.5 * r.standard_normal(n - k) * np.exp(-np.arange(n - k) / (0.02 * alib.SR))
        y = B.with_room(x)
        room = len(y) - len(x)
        assert room == int(B.ROOM * alib.SR) and np.array_equal(y[room:], x) and not y[:room].any()
        blow = B.hit_at(y)
        soon, sharp = B.starts(y, blow, B.ROOM)
        assert B.ROOM <= soon <= sharp <= blow                        # as usual: never in the room
        assert blow - soon <= 0.031 and blow - sharp <= 0.009
        assert sharp - B.LATER >= 0.0                                 # and late: the blow comes LATER after one begun at its own `sharp`
    assert "land_light" in B.SECOND and "land_heavy" in B.SECOND


def band(x, lo, hi):
    f = np.fft.rfftfreq(len(x), 1 / alib.SR)
    p = np.abs(np.fft.rfft(x)) ** 2
    return 10 * np.log10(p[(f >= lo) & (f < hi)].sum() / p.sum())


def test_a_kind_that_films_have_heavier_or_brighter_gets_so_many_dB():
    r = np.random.default_rng(8)
    x = r.standard_normal(24000) * np.exp(-np.arange(24000) / 4000)
    assert np.array_equal(B.tone(x, "push"), x)
    low, fc = B.TONE["land_light"]["low"]
    y = B.tone(x, "land_light")
    a, b = band(x, 60, 0.5 * fc) - band(x, 4 * fc, 8000), band(y, 60, 0.5 * fc) - band(y, 4 * fc, 8000)
    assert abs((b - a) - low) < 0.8
    high, fc = B.TONE["lock_concrete"]["high"]
    y = B.tone(x, "lock_concrete")
    a, b = band(x, 2 * fc, 16000) - band(x, 60, 0.4 * fc), band(y, 2 * fc, 16000) - band(y, 60, 0.4 * fc)
    assert abs((b - a) - high) < 0.8


def test_the_weight_of_a_landing_is_a_landing_played_slower_and_only_its_bottom():
    r = np.random.default_rng(9)
    n = int(0.5 * alib.SR)
    x = 0.3 * r.standard_normal(n) * np.exp(-np.arange(n) / (0.05 * alib.SR))
    x[:int(0.004 * alib.SR)] *= 0.02
    y = B.thump(x)
    assert band(y, 25, 220) > -1.0                             # nearly all of it
    assert band(y, 400, 24000) < -18.0
    assert 0.15 < len(y) / alib.SR < 0.6
    assert B.hit_at(y) < 0.05
    assert np.abs(y[:24]).max() < 0.02 * np.abs(y).max() and np.abs(y[-24:]).max() < 0.02 * np.abs(y).max()


def dies_away(y, sr=alib.SR):
    """dB of the 20 ms at 120, 200 and 300 ms after the loudest, and of the last 20 ms, all against the loudest 20 ms."""
    h = int(0.02 * sr)
    n = len(y) // h
    e = 10 * np.log10(np.mean(y[:n * h].reshape(n, h) ** 2, axis=1) + 1e-14)
    k = int(np.argmax(e))
    at = lambda ms: float(e[min(n - 1, k + ms // 20)] - e[k]) if k + ms // 20 < n else -99.0
    return at(120), at(200), at(300), float(e[-1] - e[k])


def test_the_weight_dies_away_whatever_the_recording_does_after_it():
    """Two critics saw a block of low noise 0.4 s long with hard edges after landings: it was a landing (no. 8, 9, 10 of ten) of which the bottom stands on at -3 to -13 dB and is cut off at 0.42 s. Real landings are
    followed by wheels, which are another sound; the weight alone is over in a fifth of a second."""
    r = np.random.default_rng(5)
    n = int(0.9 * alib.SR)
    for tail in (0.05, 0.4, 5.0):                        # (what dies at once, what rings, what stands on as the worst three did)
        x = 0.3 * r.standard_normal(n) * np.exp(-np.arange(n) / (tail * alib.SR))
        x[:int(0.004 * alib.SR)] *= 0.02
        at = dies_away(B.thump(x))
        assert at[0] < -9 and at[1] < -16 and at[2] < -25 and at[3] < -35, (tail, at)


def test_hits_are_tamed_and_wheels_are_not():
    for c in ("land_light", "land_heavy", "pop_concrete", "lock_metal", "bail", "set_down"):
        assert c in B.TAMED
    for c in ("roll_smooth", "grind_metal", "powerslide", "push", "flick", "wheel_spin"):
        assert c not in B.TAMED


def test_share_alike_is_not_for_the_game():
    from sources import for_game
    for ok in ("CC0 1.0", "CC BY 3.0", "CC BY 4.0", "CC BY 2.5", "Public Domain Mark 1.0", "Public domain (CC dedication)"):
        assert for_game(ok), ok
    for no in ("CC BY-SA 3.0", "CC BY-SA 4.0", "CC BY-SA", "CC BY-NC 4.0", "CC BY-ND 4.0", "", None):
        assert not for_game(no), no


def test_build_stops_at_a_share_alike_cut():
    S = dict(a=dict(licence="CC BY 4.0"), b=dict(licence="CC BY-SA 3.0"))
    B.check_licences([dict(id="x", src="a")], S)
    with pytest.raises(SystemExit):
        B.check_licences([dict(id="x", src="a"), dict(id="y", src="b")], S)


def test_wav_round_trip_and_loop_chunk(tmp_path):
    x = 0.4 * np.sin(2 * np.pi * 300 * np.arange(48001) / 48000)
    B.write_wav(tmp_path / "a.wav", x, loop=True)
    y, sr = sf.read(tmp_path / "a.wav")
    assert sr == 48000 and len(y) == len(x) and np.abs(y - x).max() < 2.5 / 32768
    c = chunks(tmp_path / "a.wav")
    s = c[b"smpl"]
    assert struct.unpack("<I", s[28:32])[0] == 1
    kind, a, b, frac, n = struct.unpack("<5I", s[40:60])
    assert kind == 0 and a == 0 and b == len(x) - 1 and n == 0
    B.write_wav(tmp_path / "b.wav", x, loop=False)
    assert b"smpl" not in chunks(tmp_path / "b.wav")


def test_wav_dither_is_reproducible_and_small(tmp_path):
    x = np.zeros(4800)
    B.write_wav(tmp_path / "a.wav", x, loop=False)
    B.write_wav(tmp_path / "b.wav", x, loop=False)
    assert (tmp_path / "a.wav").read_bytes() == (tmp_path / "b.wav").read_bytes()
    y, _ = sf.read(tmp_path / "a.wav")
    assert 0 < np.abs(y).max() <= 2 / 32768


def test_match_loudness_tracks_gain():
    x = R.standard_normal(9600) * np.exp(-np.arange(9600) / 1500)
    assert abs(B.match_loudness(x * 0.5) - B.match_loudness(x) + 6.02) < 0.05


def test_match_loudness_ignores_trailing_silence():
    x = R.standard_normal(9600) * np.exp(-np.arange(9600) / 1500)
    assert abs(B.match_loudness(np.concatenate([x, np.zeros(48000)])) - B.match_loudness(x)) < 0.2


def test_to_mono_averages_coincident_channels():
    x = R.standard_normal(9600)
    y, how = alib.to_mono(np.stack([x, 0.8 * x], 1))
    assert how == "average" and np.allclose(y, 0.9 * x)


def test_to_mono_picks_the_louder_of_spaced_channels():
    x = R.standard_normal(9600)
    d = np.concatenate([np.zeros(30), x[:-30]])
    y, how = alib.to_mono(np.stack([0.5 * d, x], 1))
    assert how == "right" and np.allclose(y, x)


def test_to_mono_picks_when_one_channel_is_unrelated():
    x, n = R.standard_normal(9600), R.standard_normal(9600)
    y, how = alib.to_mono(np.stack([x, 0.3 * n], 1))
    assert how == "left" and np.allclose(y, x)


def test_to_mono_leaves_mono_alone():
    x = R.standard_normal(100)
    y, how = alib.to_mono(x)
    assert how == "mono" and y is x


def test_ogg_bed_keeps_length_and_loops(tmp_path):
    t = np.arange(48000 * 12) / 48000
    n = R.standard_normal((len(t), 2))
    x = 0.1 * alib.lowpass(n, 2000)
    y = alib.make_loop(x, 2.0)
    B.write_ogg(tmp_path / "a.ogg", y)
    z, sr = sf.read(tmp_path / "a.ogg", always_2d=True)
    assert sr == 48000 and z.shape == y.shape
    assert alib.seam_jump(z.mean(axis=1)) <= 3.0


def blow(seed, at, db, decay=0.006, n=14400):
    r = np.random.default_rng(seed)
    x = np.zeros(n)
    k = int(at * SR)
    x[k:] += 10 ** (db / 20) * r.standard_normal(n - k) * np.exp(-np.arange(n - k) / (decay * SR))
    return x


def power(x, a, b):
    return 10 * np.log10(np.mean(x[int(a * SR):int(b * SR)] ** 2) + 1e-14)


AFTER = [(18, -9.0), (40, -14.0), (70, -18.0), (100, -22.0)]


def test_a_second_blow_is_brought_down_to_where_films_have_it():
    x = 0.3 * (blow(1, 0.02, 0.0) + blow(2, 0.055, -3.0))
    y = B.single(x, AFTER)
    assert abs(power(y, 0.02, 0.033) - power(x, 0.02, 0.033)) < 0.1                      # the blow itself is as it was
    assert -B.MOST_AFTER - 0.1 < power(y, 0.055, 0.060) - power(x, 0.055, 0.060) <= -5.0  # (wanted: 10 dB, from -3 to -13) the second one is down, and not by more than MOST_AFTER
    assert abs(power(y, 0.16, 0.2) - power(x, 0.16, 0.2)) < 0.3                           # what comes long after is as it was
    assert B.MOST_AFTER <= 8.0


def test_what_dies_away_as_films_do_is_not_touched():
    x = 0.3 * blow(3, 0.02, 0.0)
    assert np.abs(B.single(x, AFTER) - x).max() < 0.02 * np.abs(x).max()


def line_over(x, sr=alib.SR, lo=350.0, hi=1100.0):
    """The strongest thin line in lo..hi, dB over what is beside it (a third of an octave of the middle of the spectrum)."""
    from scipy import signal
    from scipy.ndimage import median_filter
    f, p = signal.welch(x, sr, nperseg=16384)
    q = 10 * np.log10(p + 1e-18)
    ex = q - median_filter(q, size=137)
    m = (f > lo) & (f < hi)
    return float(ex[m].max())


def test_wheels_that_turn_free_have_no_steady_lines():
    """Two critics saw thin steady lines at 550 to 750 Hz through whole runs: free wheels at 500 to 800 Hz, up to 14 dB over what is beside them. They are a whistle of one bearing; the rest of the sound stays as it is."""
    r = np.random.default_rng(4)
    t = np.arange(3 * alib.SR) / alib.SR
    x = 0.05 * r.standard_normal(len(t)) + 0.004 * np.sin(2 * np.pi * 539 * t) + 0.003 * np.sin(2 * np.pi * 756 * t)          # (as strong as in our six files: 9 to 14 dB over what is beside)
    y = B.unlined(x)
    assert line_over(x) > 9.0 and line_over(y) < 4.5, (line_over(x), line_over(y))
    from scipy import signal
    f, p = signal.welch(x, alib.SR, nperseg=4096)
    _, q = signal.welch(y, alib.SR, nperseg=4096)
    far = (f > 2000) & (f < 12000)
    assert abs(10 * np.log10(q[far].sum() / p[far].sum())) < 0.2                  # (what is elsewhere is not touched)


def test_no_line_means_nothing_is_done():
    x = 0.05 * np.random.default_rng(6).standard_normal(3 * alib.SR)
    assert np.abs(B.unlined(x) - x).max() < 0.02 * np.abs(x).max() * 5


def test_a_recordist_is_not_an_email_address():
    for raw, want in (("chase_lynn@hotma...", "chase_lynn"), ("dudleyconnor24@gma...", "dudleyconnor24"), ("MaartenVanOverveldt@gma...", "MaartenVanOverveldt"), ("Noise%20Cuisine", "Noise Cuisine"),
                      ("Sheyvan", "Sheyvan"), ("Jean-François CAVRO", "Jean-François CAVRO"), ("21100354", "21100354")):
        assert B.recordist(raw) == want, raw


def test_what_nobody_plays_is_not_in_the_library():
    """(64 files shipped and were thanked for and never heard: the sceptical readers of Nov 29.)"""
    for c in ("body_fall", "push_shoe", "flick_rub", "board_shoot", "kick_up", "roll_up", "skatepark_hall"):
        assert c in B.UNPLAYED


def low_end(y, sr=alib.SR):
    """dB of the last 60 ms of what is under 250 Hz against the loudest 20 ms of it."""
    from scipy import signal
    z = signal.sosfiltfilt(signal.butter(4, [60, 250], "band", fs=sr, output="sos"), np.concatenate([y, np.zeros(sr // 2)]))[:len(y)]
    h = int(0.02 * sr)
    e = 10 * np.log10(np.convolve(z ** 2, np.ones(h) / h, "same") + 1e-14)
    return float(e[-int(0.06 * sr):].max() - e.max()) if e[-int(0.06 * sr):].max() > -52.0 else -99.0          # (so soft that it is not heard as a block: what else stands out of it there is its own second blow)


def test_the_bottom_of_a_hit_dies_before_its_file_ends():
    """What is under 300 Hz goes down smoothly from 60 ms after the blow on (a landing's recording carries on with wheels and ground, and a file that ends in the middle of that is a block of low noise that is cut off; the game's
    own wheels are heard under it). What is over is not touched, and the blow is not."""
    n = int(0.34 * alib.SR)
    r = np.random.default_rng(2)
    x = 0.3 * r.standard_normal(n) * np.exp(-np.arange(n) / (0.04 * alib.SR))
    x += 0.12 * np.sin(2 * np.pi * 110 * np.arange(n) / alib.SR)                   # (a low hum that stands on to the end of the file)
    y = B.low_dies(x, 0.004)
    assert low_end(x) > -8 and low_end(y) < -24, (low_end(x), low_end(y))
    i = int(0.08 * alib.SR)
    assert np.abs(y[:i] - x[:i]).max() < 0.01                                       # (the blow itself and its first tenth of a second)
    from scipy import signal
    sos = signal.butter(4, 800, "highpass", fs=alib.SR, output="sos")
    a, b = signal.sosfiltfilt(sos, x), signal.sosfiltfilt(sos, y)
    assert np.abs(a - b).max() < 0.02 * np.abs(a).max()


def test_a_short_hit_is_left_as_it_is():
    x = 0.3 * np.random.default_rng(1).standard_normal(int(0.07 * alib.SR))
    assert np.abs(B.low_dies(x, 0.002) - x).max() < 1e-9


def from_the_blow(y, sr=alib.SR, lo=60.0, hi=260.0):
    """dB of the loudest 20 ms at 100 to 160 ms, and at 180 to 320 ms, after the blow (the first place it is half as loud as it is in its first 60 ms), against the loudest of the first 60 ms: what stands on, or comes later, shows here."""
    from scipy import signal
    z = signal.sosfiltfilt(signal.butter(4, [lo, hi], "band", fs=sr, output="sos"), np.concatenate([np.zeros(int(0.05 * sr)), y, np.zeros(sr // 2)]))
    h = int(0.02 * sr)
    e = 10 * np.log10(np.convolve(z ** 2, np.ones(h) / h, "same") + 1e-14)
    k = int(0.05 * sr) + int(np.nonzero(e[int(0.05 * sr):int(0.11 * sr)] > e[int(0.05 * sr):int(0.11 * sr)].max() - 6)[0][0])
    top = e[k:k + int(0.06 * sr)].max()
    mx = lambda a, b: float(e[k + int(a * sr):k + int(b * sr)].max() - top)
    return mx(0.10, 0.16), mx(0.18, 0.32)


def test_the_weight_dies_from_its_blow_even_if_the_recording_gets_louder_later():
    """What was left of the block both critics saw (s04 at 7.15 s): a landing whose bottom swells to its loudest 180 ms after the blow. Dying from the loudest leaves all of it; it must die from the blow."""
    n = int(0.6 * alib.SR)
    t = np.arange(n) / alib.SR
    r = np.random.default_rng(8)
    x = 0.12 * r.standard_normal(n) * np.exp(-t / 0.03)                                     # (the blow)
    x += 0.5 * np.sin(2 * np.pi * 95 * t) * np.exp(-((t - 0.28) / 0.08) ** 2)               # (and a swell of the bottom a quarter of a second later, stronger than it: it is the ground or the wheels)
    a, b = from_the_blow(B.thump(x))
    assert a < -9 and b < -16, (a, b)


def test_ticks_of_wheels_are_found_and_cut_short():
    """Pebbles, joints and cracks under wheels, cut out of recordings of rolling (three judges: 9 to 15 high ticks a second in real rolling, 2 to 5 in ours): each is short, begins at its click, is faded at both ends, and steady hiss holds none."""
    r = np.random.default_rng(5)
    n = 6 * SR
    hiss = 0.01 * r.standard_normal(n)
    assert len(B.ticks(hiss)) <= 3
    x = hiss.copy()
    at = np.arange(0.4, 5.8, 0.21)
    for t in at:
        k = int(t * SR)
        m = int(0.006 * SR)
        x[k:k + m] += 0.25 * r.standard_normal(m) * np.exp(-np.arange(m) / (0.0012 * SR))
    got = B.ticks(x, most=100)
    assert len(at) * 0.8 <= len(got) <= len(at) + 3, len(got)
    for t, y in got:
        assert min(abs(t - a) for a in at) < 0.004, t
        assert 0.012 <= len(y) / SR <= 0.040, len(y) / SR
        assert abs(y[0]) < 1e-3 and abs(y[-1]) < 1e-3
        k = int(np.argmax(np.abs(y)))
        assert k / SR < 0.008, k / SR
        lo = alib.lowpass(y, 1000.0)
        assert np.sum(lo ** 2) < 0.05 * np.sum(y ** 2)                          # (the wheels' own rumble is not in it)
    # (of many, the clearest)
    few = B.ticks(x, most=10)
    assert len(few) == 10
