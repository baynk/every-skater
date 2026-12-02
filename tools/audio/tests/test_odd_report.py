"""What is heard that he did not do on purpose, beside a landing (tools/audio/odd_report.py)."""
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import alib
import odd_report as R

SR = alib.SR


def test_a_sound_is_measured_at_its_event_over_what_was_before_it():
    x = 0.001 * np.random.default_rng(0).standard_normal(3 * SR)
    i = int(1.5 * SR)
    x[i:i + 2400] += 0.2 * np.random.default_rng(1).standard_normal(2400) * np.exp(-np.arange(2400) / 600)
    r = R.level(x, 1.5)
    assert r["over"] > 25 and abs(R.level(0.1 * x, 1.5)["over"] - r["over"]) < 0.2
    assert R.level(0.1 * x, 1.5)["peak"] < r["peak"] - 15
    assert R.level(x, 2.5)["over"] < 6


def test_the_verdict_says_heard_and_not_louder_than_a_landing():
    land = dict(peak=-10.0)
    assert R.verdict(dict(peak=-18.0, over=12.0), land, [dict(cat="push", db=-3.0)]) == "ok"
    assert R.verdict(dict(peak=-8.0, over=12.0), land, [dict(cat="bail", db=1.0)]) == "LOUDER than the landing"
    assert R.verdict(dict(peak=-30.0, over=1.0), land, [dict(cat="push", db=-3.0)]) == "NOT HEARD"
    assert R.verdict(dict(peak=-18.0, over=12.0), land, []) == "NOTHING PLAYED"
