"""Ten-second pairs, heard blind (tools/audio/pairs_sound.py): what does not need the models."""
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import alib
import pairs_sound as P

SR = alib.SR


def test_auc():
    assert P.auc([3, 4, 5], [0, 1, 2]) == 1.0
    assert P.auc([0, 1], [2, 3]) == 0.0
    assert abs(P.auc([1, 2], [1, 2]) - 0.5) < 1e-9


def test_what_is_made_worse_is_worse_in_the_way_it_says():
    r = np.random.default_rng(1)
    n = 4 * SR
    x = 0.02 * r.standard_normal(n)
    for k in range(6):
        i = int((0.3 + 0.6 * k) * SR)
        x[i:i + 4800] += 0.5 * r.standard_normal(4800) * np.exp(-np.arange(4800) / 400)
    thin = P.thin(x)
    f = np.fft.rfftfreq(n, 1 / SR)
    e = lambda y, a, b: np.sum(np.abs(np.fft.rfft(y))[(f >= a) & (f < b)] ** 2)
    assert e(thin, 20, 200) < 0.1 * e(x, 20, 200)
    soft = P.soft(x)
    crest = lambda y: np.abs(y).max() / np.sqrt(np.mean(y ** 2))
    assert crest(soft) < 0.6 * crest(x)
    assert abs(alib.lufs(soft) - alib.lufs(x)) < 1.5 and abs(alib.lufs(thin) - alib.lufs(x)) < 1.5


def test_a_question_that_cannot_tell_is_not_asked():
    v = {"good": dict(auc=0.95), "bad": dict(auc=0.62)}
    assert P.asked(v) == ["good"]


def test_pairs_are_won_by_what_scores_more():
    w = P.wins([1.0, 2.0, 0.0], [0.5, 2.5, 0.0])
    assert w == (1, 1, 1)
