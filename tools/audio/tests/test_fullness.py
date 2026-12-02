"""How full a sound is: what is measured of ten seconds (tools/audio/fullness.py). Written before it."""
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import alib
import fullness as F

SR = alib.SR


def pink(n, seed=1):
    r = np.random.default_rng(seed)
    f = np.fft.rfftfreq(n, 1 / SR)
    s = (r.standard_normal(len(f)) + 1j * r.standard_normal(len(f))) / np.sqrt(np.maximum(f, 20.0))
    x = np.fft.irfft(s, n)
    return x / np.sqrt(np.mean(x * x))


def test_louder_is_louder_and_nothing_else():
    x = 0.05 * pink(10 * SR)
    a, b = F.measure(x), F.measure(2.0 * x)
    assert abs(b["lufs"] - a["lufs"] - 6.02) < 0.1
    for k in ("fill", "range", "hole"):
        assert abs(a[k] - b[k]) < 0.02 * max(1.0, abs(a[k]))
    assert max(abs(u - v) for u, v in zip(a["bands"], b["bands"])) < 0.05


def test_a_full_band_is_fuller_than_a_narrow_one():
    x = pink(10 * SR)
    wide, narrow = F.measure(0.05 * x), F.measure(0.05 * alib.lowpass(x, 500))
    assert wide["fill"] > 0.9
    assert narrow["fill"] < wide["fill"] - 0.2


def test_holes_in_time_are_found():
    x = 0.05 * pink(10 * SR)
    g = np.ones(len(x))
    for k in range(10):                      # a third of every second is nearly nothing
        g[k * SR:k * SR + SR // 3] = 0.01
    a, b = F.measure(x), F.measure(x * g)
    assert a["hole"] < 4.0 and b["hole"] > 20.0
    assert b["fill"] < a["fill"] - 0.2


def test_hits_are_counted():
    r = np.random.default_rng(3)
    x = 0.01 * pink(10 * SR)
    for k in range(20):
        i = int((0.25 + 0.48 * k) * SR)
        n = SR // 10
        x[i:i + n] += 0.4 * r.standard_normal(n) * np.exp(-np.arange(n) / (0.015 * SR))
    assert abs(F.measure(x)["hits"] - 2.0) < 0.25
    assert F.measure(0.01 * pink(10 * SR))["hits"] < 0.2


def test_windows_say_where():
    x = 0.05 * pink(25 * SR)
    w = list(F.windows(x, 10.0, 10.0, 1.0))
    assert [round(t) for t, _ in w] == [1, 11] and all(len(y) == 10 * SR for _, y in w)
