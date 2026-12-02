"""What is measured of a fall's sound (tools/audio/fall_levels.py)."""
import json, sys
from pathlib import Path
import numpy as np
import soundfile as sf
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import alib
import fall_levels as L

SR = alib.SR


def test_a_slam_is_found_where_it_is_and_as_loud_as_it_is(tmp_path):
    r = np.random.default_rng(1)
    x = 0.005 * r.standard_normal(6 * SR)
    k = int(2.30 * SR)
    n = SR // 5
    x[k:k + n] += 0.2 * r.standard_normal(n) * np.exp(-np.arange(n) / (0.02 * SR))
    x[int(2.0 * SR):k] *= 0.2
    x[k + n:] *= 0.05
    sf.write(tmp_path / "a.wav", x, SR)
    json.dump(dict(name="a", knocks=[[2.31, 0, 4.0], [2.4, 99, 2.0]], t0=10.0, bail=12.0, up=15.0, played=[dict(t=12.3, cat="bail"), dict(t=11.0, cat="pop_concrete")]), open(tmp_path / "a.json", "w"))
    q = L.one(tmp_path / "a.json")
    assert abs(q["at"] - 0.30) < 0.02                 # s after he fell
    assert abs(q["late"] + 0.01) < 0.02               # the slam against the first hard knock of his body
    assert 25 < q["slam"] < 40 and q["body"] < q["slam"]
    assert q["cats"] == {"bail": 1}
    assert 0.0 < q["heard"] < 0.4


def test_no_fall_is_said(tmp_path):
    sf.write(tmp_path / "b.wav", np.zeros(SR), SR)
    json.dump(dict(name="b", knocks=[], t0=0.0, bail=-1.0, up=-1.0, played=[]), open(tmp_path / "b.json", "w"))
    assert L.one(tmp_path / "b.json") is None
