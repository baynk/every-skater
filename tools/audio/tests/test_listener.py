"""What a critic who cannot hear is told about a pair (tools/audio/listener.py): what does not need the models."""
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import alib
import listener as L


def known(good=3.0, bad=0.0, sets=None):
    return {q: {s: [(good - 0.1 * k, bad) for k in range(10)] for s in v["sets"]} for q, v in L.QUESTIONS.items()} if sets is None else sets


def test_how_sure_it_has_to_be_is_read_off_the_known_pairs():
    e = L.edges({"a": [(2.0, 0.0)] * 10, "b": [(0.1, 0.0)] * 5 + [(0.0, 0.1)] * 5})
    assert L.trust(1.0, e) == (10, 10) and L.trust(0.05, e) == (15, 20)
    assert L.answer(1.0, e) == "A" and L.answer(-1.0, e) == "B"
    assert L.answer(0.05, e) == "undecided"                          # three of four is not nine of ten
    assert L.answer(0.0, e) == "undecided" and L.answer(9.0, e) == "A"
    assert L.answer(1.0, [2.0] * 12) == "undecided"                  # (nearer than any known pair was: nothing is known about it)


def test_a_question_that_failed_its_known_pairs_is_never_answered():
    k = known(good=0.0, bad=3.0)
    r = L.judge({q: (5.0, 1.0) for q in L.QUESTIONS}, (0.0, 0.0), k)
    assert all(v["answer"] == "nobody can say" for v in r.values())


def test_with_music_in_either_nothing_is_said_about_how_real_it_is():
    v = {q: (5.0, 1.0) for q in L.QUESTIONS}
    assert L.judge(v, (0.0, 0.1), known())["real skating"]["answer"] == "A"
    for m in ((0.5, 0.0), (0.0, 0.5), (0.4, 0.6)):
        r = L.judge(v, m, known())["real skating"]
        assert r["answer"] == "undecided" and "music" in r["why"]
    assert L.judge(v, (0.5, 0.6), known())["board in front"]["answer"] == "A"          # (that one is about the music)


def test_a_question_passes_by_the_same_rule_as_every_listener():
    q = "real skating"
    k = {s: [(1.0, 0.0)] * 9 + [(0.0, 1.0)] for s in L.QUESTIONS[q]["sets"]}
    assert L.passes(q, k)
    k[L.QUESTIONS[q]["must"][0]] = [(1.0, 0.0)] * 7 + [(0.0, 1.0)] * 3
    assert not L.passes(q, k)
    assert not L.passes(q, {})


def test_the_middle_ten_seconds_are_taken_out_of_what_is_longer():
    x = np.arange(25 * alib.SR) / alib.SR
    y = L.ten_of(x)
    assert len(y) == 10 * alib.SR and abs(y[0] - 7.5) < 1e-3
    assert len(L.ten_of(x[:3 * alib.SR])) == 10 * alib.SR


def test_hits_that_stand_out_are_counted_whatever_the_loudness():
    r = np.random.default_rng(1)
    x = 0.01 * r.standard_normal(10 * alib.SR)
    for t in range(1, 9):
        i = t * alib.SR
        x[i:i + 4000] += 0.3 * r.standard_normal(4000) * np.exp(-np.arange(4000) / 700)
    n, over = L.hits(x)
    assert n == 8 and over > 15
    assert L.hits(x * 0.1)[0] == 8 and L.hits(0.01 * r.standard_normal(10 * alib.SR))[0] == 0


def test_two_clips_that_both_sound_real_are_not_ranked():
    k = known(good=3.0, bad=0.0)
    v = {q: (L.logit(0.997), L.logit(0.992)) for q in L.QUESTIONS}
    r = L.judge(v, (0.0, 0.0), k)["real skating"]
    assert r["answer"] == "undecided" and "both" in r["why"]
    v = {q: (L.logit(0.97), L.logit(0.5)) for q in L.QUESTIONS}
    assert L.judge(v, (0.0, 0.0), k)["real skating"]["answer"] == "A"
