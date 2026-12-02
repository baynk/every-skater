"""The learned ratings of sound (tools/audio/aesthetics.py): what does not need the model."""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import aesthetics as E
import ask_lm as A


def test_the_ratings_are_counted_per_axis_and_set():
    rates = {}
    for k in range(10):
        rates["dull|%d|good" % k] = dict(PQ=7.0, PC=3.0, CE=5.0, CU=5.0)
        rates["dull|%d|bad" % k] = dict(PQ=6.0, PC=3.0 + (k < 6), CE=5.0, CU=4.0 if k < 8 else 6.0)
    t = E.count(rates)
    assert t["PQ"]["dull"] == dict(right=10, order=0, wrong=0, none=0, n=10)
    assert t["PC"]["dull"]["wrong"] == 6 and t["PC"]["dull"]["order"] == 4
    assert t["CU"]["dull"]["right"] == 8


def test_an_axis_passes_a_question_only_as_a_model_would():
    sets = A.QUESTIONS["mix"]["sets"]
    t = {s: dict(right=9, order=0, wrong=1, none=0, n=10) for s in sets}
    assert E.passes({"PQ": t}, "PQ", "mix")
    t[A.QUESTIONS["mix"]["must"][0]] = dict(right=7, order=0, wrong=3, none=0, n=10)
    assert not E.passes({"PQ": t}, "PQ", "mix")


def test_the_critics_pairs_are_counted_without_the_one_that_was_made_again():
    rates = {}
    for p in ["p01", "p02", "p05", "p05b"]:
        rates["pair|%s|good" % p] = dict(PQ=7.0)
        rates["pair|%s|bad" % p] = dict(PQ=6.0 if p != "p02" else 8.0)
    assert E.pairs(rates, "PQ") == (2, 1, ["p02"])


def test_the_levels_of_music_are_kept_apart_from_the_known_pairs():
    r = {"level|ours, music none|ours bare p01 None": dict(PQ=5.0), "level|ours, music none|ours bare p02 None": dict(PQ=7.0), "dull|0|good": dict(PQ=2.0), "dull|0|bad": dict(PQ=1.0)}
    assert E.levels(r) == {"ours, music none": {"PQ": 6.0}}
    assert list(E.count(r)["PQ"]) == ["dull"]
