"""How far a sound is from its picture (tools/audio/sync.py). Written before it."""
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import alib
import sync as Y

SR = alib.SR


def test_a_blow_is_found_to_a_millisecond():
    r = np.random.default_rng(1)
    x = 0.004 * r.standard_normal(4 * SR)
    for t, lead in ((0.5, 0.0), (1.2, 0.006), (2.4, 0.012)):
        k = int(t * SR)
        n = SR // 5
        x[k:k + n] += 0.4 * r.standard_normal(n) * np.exp(-np.arange(n) / (0.02 * SR))
        a = int((t - lead) * SR)
        if lead:
            x[a:k] += 0.01 * r.standard_normal(k - a)
        assert abs(Y.blow(x, t + 0.010) - t) < 0.0015
        assert abs(Y.blow(x, t - 0.020) - t) < 0.0015


def test_nothing_is_nothing():
    r = np.random.default_rng(2)
    assert Y.blow(0.01 * r.standard_normal(SR), 0.5) is None


def test_rows():
    r = np.random.default_rng(3)
    x = 0.002 * r.standard_normal(3 * SR)
    ev = []
    for f, late in ((30, 0.004), (90, 0.009), (150, 0.002)):
        k = int((f / 60 + late) * SR)
        n = SR // 5
        x[k:k + n] += 0.3 * r.standard_normal(n) * np.exp(-np.arange(n) / (0.02 * SR))
        ev.append({"e": "land", "frame": f, "kind": "pop"})
    rows = Y.rows(x, ev + [{"e": "push", "frame": 100}])
    assert [q["e"] for q in rows] == ["land"] * 3
    assert np.allclose([q["late"] for q in rows], [0.004, 0.009, 0.002], atol=0.0016)


def test_one_truck_before_the_other_is_the_moment():
    r = np.random.default_rng(5)
    x = 0.002 * r.standard_normal(2 * SR)
    for late, g in ((0.003, 0.25), (0.030, 0.4)):
        k = int((1.0 + late) * SR)
        n = SR // 10
        x[k:k + n] += g * r.standard_normal(n) * np.exp(-np.arange(n) / (0.004 * SR))
    assert abs(Y.blow(x, 1.0) - 1.003) < 0.002
