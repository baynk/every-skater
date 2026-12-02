"""hit_levels.py on sounds whose levels are known, and the list of moments in films it reads."""
import json, sys
from pathlib import Path
import numpy as np
import pytest
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import alib, hit_levels as H

SR = alib.SR


def noise(secs, db, seed=0):
    """Pink-ish noise whose K-weighted level is db."""
    r = np.random.default_rng(seed)
    x = np.cumsum(r.standard_normal(int(secs * SR))) * 0.02 + r.standard_normal(int(secs * SR))
    x -= np.mean(x)
    m = np.median(H.envelope(x))
    return x * 10 ** ((db - m) / 20)


def put(x, t, secs, db, seed=1, fade=0.0):
    """A burst of noise at t whose level is db (K-weighted, 10 ms)."""
    n = noise(secs + 0.2, db, seed)[:int(secs * SR)]
    if fade:
        n = n * np.exp(-np.arange(len(n)) / (fade * SR))
    i = int(t * SR)
    x[i:i + len(n)] += n
    return x


def test_a_hit_is_measured_over_the_rolling_before_it():
    x = put(noise(4.0, -40), 2.0, 0.12, -20)
    s = H.Sound(x)
    r = s.hit(2.0, roll=(1.3, 1.9))
    assert abs(r["peak"] - 20.0) < 2.0
    assert abs(r["body"] - 20.0) < 1.5           # 100 ms of it
    # read off a picture 0.1 s early or late, it is the same hit
    for off in (-0.08, 0.08):
        q = s.hit(2.0 + off, roll=(1.3, 1.85))
        assert abs(q["peak"] - r["peak"]) < 0.7 and abs(q["body"] - r["body"]) < 1.0


def test_a_short_hit_has_a_smaller_100_ms_than_a_long_one_of_the_same_peak():
    a = H.Sound(put(noise(4.0, -45), 2.0, 0.012, -15)).hit(2.0, roll=(1.3, 1.9))
    b = H.Sound(put(noise(4.0, -45), 2.0, 0.10, -15)).hit(2.0, roll=(1.3, 1.9))
    assert abs(a["peak"] - b["peak"]) < 2.5
    assert b["body"] - a["body"] > 5.0


def test_what_went_before_is_the_rolling_not_the_air():
    x = noise(5.0, -60)
    i = int(0.5 * SR)
    x[i:i + int(1.0 * SR)] += noise(1.0, -40, 5)          # wheels until 1.5, then air until 2.5
    x[int(2.5 * SR):] += noise(2.5, -38, 6)
    put(x, 2.5, 0.1, -20, 7)
    r = H.Sound(x).hit(2.5, roll=(0.7, 1.4), after=True)
    assert abs(r["peak"] - 20.0) < 2.0
    assert r["peak_air"] > 36.0                          # over the air it is far more
    assert abs(r["peak_after"] - 18.0) < 2.0             # over the wheels after it


def test_what_lasts_is_the_middle_of_it_over_the_rolling():
    x = noise(6.0, -40)
    i, j = int(2.0 * SR), int(4.0 * SR)
    x[i:j] = noise(2.0, -34, 3)
    r = H.Sound(x).lasting(2.0, 4.0, roll=(1.0, 1.8))
    assert abs(r["level"] - 6.0) < 0.7


def test_bands_tell_which_part_of_a_hit_is_missing():
    x = noise(4.0, -45)
    n = int(0.08 * SR)
    t = np.arange(n) / SR
    x[int(2.0 * SR):int(2.0 * SR) + n] += 0.1 * np.sin(2 * np.pi * 6000 * t)
    r = H.Sound(x).hit(2.0, roll=(1.3, 1.9))
    assert r["peak_top"] > r["peak_low"] + 15


@pytest.mark.parametrize("e,want", [
    ({"vert": True, "height": 1.0, "drop": 0.0, "up": [0, 0.3, 0.9], "kind": "pop"}, "vert"),
    ({"vert": False, "height": 0.45, "drop": 0.05, "up": [0, 1, 0], "kind": "pop"}, "flat"),
    ({"vert": False, "height": 0.45, "drop": 0.5, "up": [0, 1, 0], "kind": "pop"}, "half"),
    ({"vert": False, "height": 0.30, "drop": 1.5, "up": [0, 1, 0], "kind": "pop"}, "big"),
    ({"vert": False, "height": 0.8, "drop": 0.3, "up": [0, 0.85, 0.5], "kind": "pop"}, "bank"),
    ({"vert": False, "height": 0.5, "drop": -0.4, "up": [0, 1, 0], "kind": "pop"}, "up"),
    # rolled or slid off something, with no pop: nobody's legs have slapped the board down
    ({"vert": False, "height": 0.02, "drop": 0.1, "up": [0, 1, 0], "kind": "roll"}, "small"),
    ({"vert": False, "height": 0.02, "drop": 0.5, "up": [0, 1, 0], "kind": "end"}, "off"),
    ({"vert": False, "height": 0.02, "drop": 1.2, "up": [0, 1, 0], "kind": "roll"}, "offbig"),
])
def test_landings_of_ours_by_how_far_he_came_down(e, want):
    assert H.land_class(e) == want


def test_films_have_the_same_two_kinds_of_coming_down():
    """Off a ledge at the end of a grind, or off a pad he was on, is not a jump down."""
    L = [{"film": "a", "kind": "pop", "t": 1.0}, {"film": "a", "kind": "lock", "t": 1.3}, {"film": "a", "kind": "land", "t": 2.2, "cls": "half"},
         {"film": "a", "kind": "pop", "t": 5.0}, {"film": "a", "kind": "land", "t": 5.8, "cls": "big"}, {"film": "a", "kind": "land", "t": 9.0, "cls": "half"},
         {"film": "a", "kind": "pop", "t": 11.0}, {"film": "a", "kind": "lock", "t": 11.3}, {"film": "a", "kind": "pop", "t": 12.0}, {"film": "a", "kind": "land", "t": 12.6, "cls": "half"},
         {"film": "b", "kind": "land", "t": 12.8, "cls": "big"}, {"film": "a", "kind": "lock", "t": 20.0}, {"film": "a", "kind": "land", "t": 21.0, "cls": "big"}]
    got = [H.film_class(L, i) for i, q in enumerate(L) if q["kind"] == "land"]
    assert got == ["off", "big", "off", "half", "big", "offbig"]


def test_what_is_locked_onto():
    assert H.on_what({"surf": "steel", "kind": "rail"}) == "steel"
    assert H.on_what({"surf": "steel", "kind": "pipe"}) == "pipe"
    assert H.on_what({"surf": "granite", "kind": "ledge"}) == "stone"
    assert H.on_what({"surf": "concrete", "kind": "ledge"}) == "stone"
    assert H.on_what({"surf": "brick", "kind": "ledge"}) == "brick"
    assert H.on_what({"surf": "wood", "kind": "ledge"}) == "wood"
    assert H.on_what({"surf": "concrete", "kind": "coping"}) == "coping"


def test_the_middle_and_the_spread():
    s = H.spread([1, 2, 3, 4, 100, float("nan")])
    assert s["n"] == 5 and s["mid"] == 3 and s["lo"] <= 2 and s["hi"] >= 4


def test_side_by_side_says_what_is_outside_two_db():
    films = {"pop": {"peak": {"n": 20, "mid": 20.0, "lo": 15, "hi": 25}}, "slide": {"peak": {"n": 3, "mid": 9.0, "lo": 8, "hi": 10}}}
    ours = {"pop": {"peak": {"n": 30, "mid": 16.5, "lo": 12, "hi": 20}}, "slide": {"peak": {"n": 8, "mid": 3.0, "lo": 1, "hi": 4}}}
    rows = H.beside(films, ours, ["peak"])
    by = {(r["kind"], r["what"]): r for r in rows}
    assert by[("pop", "peak")]["off"] == -3.5 and by[("pop", "peak")]["judged"] and not by[("pop", "peak")]["ok"]
    # fewer than five of films: shown, not judged
    assert not by[("slide", "peak")]["judged"]


def test_the_table_is_one_line_for_every_number_with_the_before_beside_it():
    q = lambda m, n=9: {"n": n, "mid": m, "lo": m - 2, "hi": m + 2}
    films = {"pop": {"peak": q(18.0), "body": q(9.0)}, "lock brick": {"peak": q(16.0, 1)}}
    ours = {"pop": {"peak": q(17.0), "body": q(12.0)}, "lock brick": {"peak": q(10.0)}}
    t = H.table(films, ours, {"pop": {"peak": q(13.0)}}).splitlines()
    assert t[0].count("|") == t[1].count("|") == t[2].count("|")
    row = [x for x in t if x.startswith("| pop | peak")][0]
    assert "18.0" in row and "13.0" in row and "17.0" in row and "-1.0" in row and "yes" in row
    assert "NO" in [x for x in t if x.startswith("| pop | body")][0]
    assert "(1 in films)" in [x for x in t if x.startswith("| lock brick")][0]
    assert len(H.table(films, ours).splitlines()) == len(t)


def test_the_list_of_moments_in_films():
    L = H.labels()
    assert len(L) > 120
    for q in L:
        assert q["kind"] in H.KINDS, q
        assert q["film"] in H.FILMS, q
        assert q["t"] > 0.05
        if q.get("roll"):
            a, b = q["roll"]
            assert b - a >= 0.15 and b <= q["t"] + 0.05, q
        if q["kind"] in ("grind", "slide"):
            assert q["end"] > q["t"] + 0.2, q
        if q["kind"] == "land":
            assert q["cls"] in H.LANDS, q
        if q["kind"] in ("lock", "grind"):
            assert q["on"] in H.ONTO, q
    # the same moment is not counted twice
    seen = {}
    for q in L:
        for t in seen.get((q["film"], q["kind"]), []):
            assert abs(t - q["t"]) > 0.12, q
        seen.setdefault((q["film"], q["kind"]), []).append(q["t"])


def test_a_landing_and_a_lock_are_also_measured_against_the_pop_of_the_same_trick():
    """It does not depend on how loud the ground was, or on the camera's own gain."""
    x = noise(12.0, -60)
    put(x, 3.0, 0.06, -22, 2)                # pop
    put(x, 3.6, 0.10, -18, 3)                # landing of it, 4 dB louder
    put(x, 7.0, 0.06, -20, 4)                # pop
    put(x, 7.4, 0.10, -23, 5)                # lock of it
    put(x, 7.5, 1.0, -35, 6)                 # the grind
    put(x, 8.6, 0.06, -24, 8)                # popped out of it
    put(x, 9.1, 0.10, -21, 7)                # landing of that
    f = lambda t: int(round(t * 60))
    flat = {"e": "land", "surf": "concrete", "height": 0.4, "drop": 0.0, "up": [0, 1, 0], "vert": False, "kind": "pop", "impact": 3.0}
    ev = [{"e": "pop", "frame": f(3.0), "surf": "concrete"}, {"e": "air", "frame": f(3.0)}, dict(flat, frame=f(3.6)),
          {"e": "pop", "frame": f(7.0), "surf": "concrete"}, {"e": "air", "frame": f(7.0)},
          {"e": "lock", "frame": f(7.4), "surf": "steel", "kind": "rail", "type": "fiftyfifty", "speed": 5.0},
          {"e": "grind_end", "frame": f(8.5), "why": "pop"}, {"e": "pop", "frame": f(8.6), "surf": "steel", "grind": True}, dict(flat, frame=f(9.1))]
    rows = H.rows_of_run(H.Sound(x), ev)
    by = lambda k: [r for r in rows if r["kind"] == k]
    assert abs(by("land")[0]["vs_pop"] - 4.0) < 1.6
    assert abs(by("lock")[0]["vs_pop"] - -3.0) < 1.6
    assert abs(by("grind")[0]["vs_lock"] - -12.0) < 2.0
    # off a rail: against the pop out of it, not against the one onto it
    assert by("land")[1].get("vs_pop") is None or abs(by("land")[1]["vs_pop"] - 3.0) < 1.8
    assert {"vs_pop"} <= set(H.KEYS["land"]) and "vs_pop" in H.KEYS["lock"] and "vs_lock" in H.KEYS["grind"]
    films = H.film_rows()
    assert len([r for r in films if r["kind"] == "land" and r.get("vs_pop") is not None and r["judged"]]) >= 12
    assert len([r for r in films if r["kind"] == "grind" and r.get("vs_lock") is not None and r["judged"]]) >= 12


def test_how_hard_the_last_limiter_works():
    """in: what goes into it, out: what comes out (2 ms later, as much up as the limiter is fed with); it took 3 dB off at 2.0 s and none elsewhere."""
    x = noise(4.0, -30)
    g = np.ones(len(x))
    i = int(2.0 * SR)
    g[i:i + int(0.02 * SR)] = 10 ** (-3 / 20)
    y = np.concatenate([np.zeros(96), x * g * 10 ** (H.PRE / 20)])[:len(x)]
    t, work = H.limiter_work(x, y)
    at = lambda a, b: work[(t >= a) & (t < b)]
    assert abs(at(2.002, 2.018).max() - 3.0) < 0.3
    assert at(0.5, 1.9).max() < 0.2 and at(2.2, 3.8).max() < 0.2
    w = H.work_at(t, work, [2.0, 3.0])
    assert abs(w[0] - 3.0) < 0.3 and w[1] < 0.2


def test_a_touch_of_a_tenth_of_a_second_is_no_landing():
    x = put(noise(8.0, -40), 3.0, 0.06, -20, 2)
    ev = [{"e": "pop", "frame": 180, "surf": "concrete"}, {"e": "land", "frame": 183, "air": 0.05, "surf": "concrete", "height": 0.0, "drop": 0.0, "up": [0, 1, 0], "kind": "pop", "impact": 0.1},
          {"e": "land", "frame": 300, "air": 0.5, "surf": "concrete", "height": 0.4, "drop": 0.0, "up": [0, 1, 0], "kind": "pop", "impact": 3.0}]
    lands = [r for r in H.rows_of_run(H.Sound(x), ev) if r["kind"] == "land"]
    assert len(lands) == 1 and lands[0]["label"] == 5.0


def test_wheels_that_hardly_turn_are_no_bed():
    """In the films he rolls before it; where the log says how fast he was (sound_only.gd), the same is asked of ours."""
    x = put(noise(8.0, -60), 4.0, 0.06, -20, 2)
    land = {"e": "land", "frame": 264, "air": 0.4, "surf": "concrete", "height": 0.4, "drop": 0.0, "up": [0, 1, 0], "kind": "pop", "impact": 3.0}
    def rows(v0, v1):
        way = [{"e": "_", "frame": f, "v": v0 if f < 250 else v1} for f in range(0, 480, 6)]
        return H.rows_of_run(H.Sound(x), sorted(way + [{"e": "pop", "frame": 240, "surf": "concrete"}, land], key=lambda q: q["frame"]))
    slow, fast = rows(0.5, 0.5), rows(4.0, 4.0)
    assert [r for r in fast if r["kind"] == "pop"][0].get("peak") is not None
    assert not [r for r in slow if r["kind"] == "pop" and r.get("peak") is not None]
    assert [r for r in fast if r["kind"] == "land"][0].get("peak_after") is not None
    assert [r for r in slow if r["kind"] == "land"][0].get("peak_after") is None


def test_events_of_ours_become_the_same_rows():
    T = 12.0
    x = noise(T, -42)
    y = noise(T, -70, 9)
    for a, b in ((3.0, 3.6),):
        x[int(a * SR):int(b * SR)] = y[int(a * SR):int(b * SR)]
    put(x, 3.0, 0.06, -22, 2)
    put(x, 3.6, 0.10, -20, 3)
    f = lambda t: int(round(t * 60))
    ev = [{"e": "pop", "frame": f(3.0), "surf": "concrete"}, {"e": "air", "frame": f(3.0)},
          {"e": "land", "frame": f(3.6), "surf": "concrete", "height": 0.4, "drop": 0.0, "up": [0, 1, 0], "vert": False, "kind": "pop", "impact": 3.0}]
    rows = H.rows_of_run(H.Sound(x), ev)
    kinds = {(r["kind"], r.get("cls")) for r in rows}
    assert ("pop", None) in kinds or ("pop", "") in kinds
    land = [r for r in rows if r["kind"] == "land"][0]
    assert land["cls"] == "flat" and abs(land["peak"] - 22.0) < 2.5
