"""How quiet the air is (tools/audio/air_floor.py)."""
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import alib
import air_floor as F

SR = alib.SR


def test_the_air_against_the_rolling_before_it():
    r = np.random.default_rng(0)
    x = 0.1 * r.standard_normal(6 * SR)
    x[2 * SR:4 * SR] *= 0.1                     # (two seconds of air, 20 dB quieter)
    v = F.air(x, 2.0, 4.0, roll=(1.3, 1.9))
    assert -22.0 < v["air"] < -18.0 and v["secs"] == 2.0
    assert F.air(x, 2.0, 2.4, roll=(1.3, 1.9)) is None          # (too short to be an air)


def test_airs_of_a_run_are_found_in_its_events():
    ev = [{"e": "pop", "frame": 60}, {"e": "land", "frame": 150, "air": 1.5, "vert": False}, {"e": "pop", "frame": 300}, {"e": "land", "frame": 324, "air": 0.4}, {"e": "air", "frame": 600, "vert": True}, {"e": "land", "frame": 710, "air": 1.83, "vert": True}]
    a = F.airs(ev)
    assert [(round(q[0], 2), round(q[1], 2)) for q in a] == [(1.0, 2.5), (10.0, 11.83)]
