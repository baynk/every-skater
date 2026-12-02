"""One kind of sound beside the films' (tools/audio/events_beside.py)."""
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import alib
import events_beside as B

SR = alib.SR


def hit(seed, decay=0.03, cut=None, gain=1.0):
    r = np.random.default_rng(seed)
    x = 0.003 * r.standard_normal(SR)
    i = SR // 2
    n = SR // 2 - 10
    x[i:i + n] += r.standard_normal(n) * np.exp(-np.arange(n) / (decay * SR)) * (0.8 + 0.4 * r.random())
    return gain * (alib.lowpass(x, cut) if cut else x)


def test_the_picture_of_a_hit_does_not_know_how_loud_it_is():
    a, b = B.hit_picture(hit(1), 0.5), B.hit_picture(hit(1, gain=0.05), 0.5)
    assert a.shape == (len(B.HITS), len(B.BANDS)) and np.abs(a - b).max() < 0.1


def test_what_is_like_the_others_is_nearer_than_what_is_dull_or_rings_on():
    ref = [B.hit_picture(hit(k), 0.5) for k in range(8)]
    near = B.far(B.hit_picture(hit(20), 0.5), ref)
    assert near < 1.5
    assert B.far(B.hit_picture(hit(20, cut=900), 0.5), ref) > near + 0.5
    assert B.far(B.hit_picture(hit(20, decay=0.2), 0.5), ref) > near + 0.5


def test_what_lasts_has_a_colour_and_a_roughness():
    r = np.random.default_rng(3)
    x = 0.1 * r.standard_normal(2 * SR)
    y = x * (1 + 0.9 * np.sin(2 * np.pi * 12 * np.arange(len(x)) / SR))
    a, b = B.lasting_picture(x, 0.2, 1.8), B.lasting_picture(y, 0.2, 1.8)
    assert np.abs(a[:len(B.BANDS)] - b[:len(B.BANDS)]).max() < 2.0          # the same colour
    assert b[-1] > a[-1] + 1.0                                              # rougher


def test_a_side_of_a_kind_is_only_judged_where_its_own_known_answers_come_out_right():
    k = {"colour": {"dull": [(1.0, 2.0)] * 9 + [(1.0, 0.5)], "thin": [(1.0, 2.0)] * 10}, "ring": {"ringing": [(1.0, 2.0)] * 7 + [(1.0, 0.5)] * 3}}
    assert B.passes(k["colour"]) and not B.passes(k["ring"])


def test_the_colour_is_the_blow_and_the_ring_is_what_comes_after():
    c, r = B.cells("pop", "colour"), B.cells("pop", "ring")
    n = len(B.BANDS)
    assert c.sum() == 3 * n and r.sum() == 2 * n and not (c & r).any()
    assert B.cells("roll", "colour").sum() == n + 1 and B.cells("roll", "ring") is None
    ref = [B.hit_picture(hit(k), 0.5) for k in range(8)]
    a, b = B.hit_picture(hit(20), 0.5), B.hit_picture(hit(20, decay=0.06), 0.5)
    assert B.far(b, ref, r) > B.far(a, ref, r) + 0.5


def test_the_kinds_of_the_films():
    k = B.kinds_of_films()
    assert len(k["pop"]) > 15 and len(k["grind steel"]) > 8 and len(k["land flat"]) > 8
    assert len({m["film"] for m in k["pop"]}) >= 3
