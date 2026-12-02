"""What the comparison of every target has to do. Written before compare_all.py and real_all.py, and before any number of ours was read.

  .venv/bin/python -m pytest -q tools/measure/test_compare_all.py
"""
import hashlib
import json
import math
import os
import sys

import pytest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
import compare_all as C  # noqa: E402
import real_all as RA  # noqa: E402
import rows_all as RO  # noqa: E402

T = json.load(open(os.path.join(ROOT, "research", "measure_games.json")))["targets"]
REAL = RA.real()


# --- the table of directions ------------------------------------------------------------------------------------------------

def test_every_target_that_has_a_number_is_in_exactly_one_row():
    seen = {}
    for r in RO.ROWS:
        for g, k in C.keys_of(r, T).items():
            for one in (k if isinstance(k, list) else [k]):
                seen.setdefault(one, []).append(r["id"])
    want = {k for k, v in T.items() if v.get("mean") is not None}
    assert want - set(seen) == set()
    assert set(seen) - want == set()
    assert {k: v for k, v in seen.items() if len(v) > 1} == {}


def test_no_row_is_about_nothing():
    for r in RO.ROWS:
        assert C.keys_of(r, T), r["id"]
    assert len({r["id"] for r in RO.ROWS}) == len(RO.ROWS)


def test_every_row_says_which_way_and_why():
    for r in RO.ROWS + RO.EXTRA:
        assert r["better"] in ("less", "more", "real", None), r["id"]
        assert len(r["why"]) >= 10, r["id"]
        assert r["tol"] in RO.TOL, r["id"]
        if "cannot" in r:
            assert len(r["cannot"]) >= 20, r["id"]


def test_nearer_to_real_is_asked_only_where_real_skaters_were_measured():
    for r in RO.ROWS + RO.EXTRA:
        if r["better"] == "real":
            assert r["id"] in REAL, r["id"]


def test_what_the_reader_missed_has_a_row():
    ids = {r["id"]: r for r in RO.ROWS}
    for k in ("vert.apex_over_coping", "vert.air_coping_to_touchdown", "bail.loss_to_control_clean", "speed.cruise"):
        assert ids[k]["better"] in ("less", "more"), k
        assert "cannot" not in ids[k]


def test_the_old_comparison_is_as_it_was():
    import compare
    assert len(compare.ROWS) == 20
    assert hashlib.sha256(open(os.path.join(HERE, "compare.py"), "rb").read()).hexdigest() == "49b32ebcf1f99c9cec010990a053caa1ded5f0ef842a1bc57fe725f7a49797a2"


# --- like with like ----------------------------------------------------------------------------------------------------------

def S(mean, lo=None, hi=None, n=5):
    return {"mean": mean, "min": mean if lo is None else lo, "max": mean if hi is None else hi, "n": n}


def test_the_mean_is_set_against_the_mean_and_never_against_the_range():
    # ours lies inside their range but under their mean: that is behind, not a match
    v = C.beside_game(S(1.20, 0.4, 2.1), S(1.52, 0.94, 1.95), "more", ("s", 0.0167), None)
    assert v == "behind"
    assert C.beside_game(S(1.60), S(1.52, 0.94, 1.95), "more", ("s", 0.0167), None) == "beats"
    assert C.beside_game(S(1.51), S(1.52, 0.94, 1.95), "more", ("s", 0.0167), None) == "matches"


def test_less_is_the_other_way_round():
    assert C.beside_game(S(0.10), S(0.21), "less", ("abs", 0.0), None) == "beats"
    assert C.beside_game(S(0.21), S(0.21), "less", ("abs", 0.0), None) == "matches"
    assert C.beside_game(S(0.22), S(0.21), "less", ("abs", 0.0), None) == "behind"


def test_nearer_to_real_is_measured_from_the_real_mean():
    real = S(0.20, 0.10, 0.40, 31)
    assert C.beside_game(S(0.15), S(0.07), "real", ("s", 0.0167), real) == "beats"
    assert C.beside_game(S(0.33), S(0.07), "real", ("s", 0.0167), real) == "matches"       # as far off on the other side
    assert C.beside_game(S(0.60), S(0.07), "real", ("s", 0.0167), real) == "behind"


def test_without_a_direction_nothing_is_won_or_lost():
    assert C.beside_game(S(5.0), S(5.1), None, ("share", 0.08), None) == "same"
    assert C.beside_game(S(5.0), S(17.7), None, ("share", 0.08), None) == "differs"


def test_a_share_of_the_games_number_is_what_the_yardstick_allows():
    assert C.beside_game(S(4.1), S(4.4), "more", ("share", 0.08), None) == "matches"
    assert C.beside_game(S(4.0), S(4.4), "more", ("share", 0.08), None) == "behind"


def test_the_row_is_as_good_as_against_the_harder_of_the_games():
    assert C.together(["beats", "behind"]) == "behind one, beats one"
    assert C.together(["beats", "beats"]) == "beats both"
    assert C.together(["beats", "matches"]) == "matches one, beats one"
    assert C.together(["behind", "behind"]) == "behind both"
    assert C.together(["behind"]) == "behind"
    assert C.together(["beats"]) == "beats"
    assert C.holds("beats both") and C.holds("matches one, beats one") and C.holds("matches") and C.holds("matches both")
    assert not C.holds("behind one, beats one") and not C.holds("behind")
    assert C.holds("same") is None and C.holds("differs") is None


def test_the_largest_is_set_against_the_largest_with_as_many_draws():
    # expected largest of 2 of [1, 2, 3] = (2 + 3 + 3) / 3
    assert C.largest_of([1, 2, 3], 2) == pytest.approx(8 / 3)
    assert C.largest_of([1, 2, 3], 3) == 3
    assert C.largest_of([1, 2, 3], 9) == 3
    assert C.largest_of([1, 2, 3], 1) == pytest.approx(2.0)
    # more is better: fewer draws, so that the many samples of ours are no help
    many = [0.0] * 99 + [10.0]
    v = C.largest(many, S(5.0, 1.0, 6.0, 4), "more", ("abs", 0.0))
    assert v["verdict"] == "behind" and v["ours"] < 1.0 and v["ours_plain"] == 10.0
    # less is better: all draws, so that the many samples of ours are no help either
    v = C.largest(many, S(5.0, 1.0, 6.0, 4), "less", ("abs", 0.0))
    assert v["verdict"] == "behind" and v["ours"] == 10.0


def test_the_largest_is_not_asked_where_there_is_only_one_or_no_direction():
    assert C.largest([1.0], S(5.0, 1.0, 6.0, 4), "more", ("abs", 0.0)) is None
    assert C.largest([1.0, 2.0], S(5.0, 5.0, 5.0, 1), "more", ("abs", 0.0)) is None
    assert C.largest([1.0, 2.0], S(5.0, 1.0, 6.0, 4), None, ("abs", 0.0)) is None
    assert C.largest([1.0, 2.0], S(5.0, 1.0, 6.0, 4), "real", ("abs", 0.0)) is None


# --- beside real skating -----------------------------------------------------------------------------------------------------

def test_inside_the_measured_range_or_not():
    real = S(0.20, 0.10, 0.40, 31)
    assert C.beside_real(S(0.15), real) == "inside"
    assert C.beside_real(S(0.09), real) == "outside"
    assert C.beside_real(S(0.41), real) == "outside"
    assert C.beside_real(S(0.15), None) == "not measured"


def test_one_real_skater_is_a_point_and_its_reading_error():
    # n = 1: the range is the one number; what a picture at 24 a second cannot tell is let through, and nothing else
    real = {"mean": 2.42, "min": 2.42, "max": 2.42, "n": 1, "err": 0.04}
    assert C.beside_real(S(2.45), real) == "inside"
    assert C.beside_real(S(1.31), real) == "outside"


# --- Ryan's rule (DECISIONS.md, Nov 30: "Count a row as met if it matches real skating or beats the games.") ---------------------

def V(games_mean, real_verdict="not measured", state="measured"):
    return {"state": state, "games_mean": games_mean, "real_verdict": real_verdict}


def test_met_is_behind_neither_game_or_inside_what_people_do():
    assert C.ryan(V("beats both")) == "met"
    assert C.ryan(V("matches one, beats one")) == "met"
    assert C.ryan(V("behind both", "inside")) == "met"
    assert C.ryan(V("behind one, beats one", "inside")) == "met"
    assert C.ryan(V("beats both", "outside")) == "met"


def test_behind_the_games_and_no_real_number_or_outside_it_is_not_met():
    assert C.ryan(V("behind both")) == "not met"
    assert C.ryan(V("behind one, beats one")) == "not met"
    assert C.ryan(V("behind", "outside")) == "not met"


def test_where_neither_way_is_better_only_people_decide():
    # nothing can be beaten there: inside is met, outside is not, and without a real number there is nothing to ask
    assert C.ryan(V("differs both", "inside")) == "met"
    assert C.ryan(V("differs both", "outside")) == "not met"
    assert C.ryan(V("same both", "outside")) == "not met"
    assert C.ryan(V("differs both")) == "not asked"
    assert C.ryan(V("same both")) == "not asked"


def test_what_is_not_measured_is_not_met_by_silence():
    assert C.ryan(V("", state="cannot")) == "cannot"
    assert C.ryan(V("", state="not measured")) == "not measured"


def test_the_rule_is_one_function_of_the_two_verdicts_and_of_nothing_else():
    import inspect
    src = inspect.getsource(C.ryan)
    assert '"id"' not in src and "'id'" not in src and "why" not in src and len(src.splitlines()) < 25


def test_worst_first():
    rows = [dict(V("behind"), id="a", better="more", ours={"mean": 2.0}, games={"g": S(8.0)}, games_each={"g": "behind"}, real=None, ryan="not met"),
            dict(V("behind"), id="b", better="less", ours={"mean": 0.30}, games={"g": S(0.28)}, games_each={"g": "behind"}, real=None, ryan="not met"),
            dict(V("behind", "outside"), id="c", better="real", ours={"mean": 0.9}, games={"g": S(0.5)}, games_each={"g": "behind"}, real=S(0.4, 0.3, 0.5), ryan="not met"),
            dict(V("differs", "outside"), id="d", better=None, ours={"mean": 0.1}, games={"g": S(0.5)}, games_each={"g": "differs"}, real=S(0.4, 0.2, 0.5), ryan="not met"),
            dict(V("beats"), id="e", better="less", ours={"mean": 0.1}, games={"g": S(0.5)}, games_each={"g": "beats"}, real=None, ryan="met")]
    got = [r["id"] for r in C.not_met(rows)]
    # how many times off: a 4, c 2.25 (against the real mean), d 2 (against the near end of people's range), b 1.07
    assert got == ["a", "c", "d", "b"]


def test_the_table_has_the_third_column_and_the_counts_and_the_other_two_are_as_they_were():
    place = {"rows": {"vert.apex_over_coping": dict(S(1.96, 0.1, 4.83, 40), samples=[1.0] * 39 + [4.83]), "landing.flat_touchdown_to_lowest": dict(S(0.2, 0.1, 0.3, 9), samples=[0.2] * 9)}}
    out = C.table(T, REAL, place, {"rows": {}}, {"rows": {}}, {"rows": {}})
    by = {r["id"]: r for r in out}
    assert by["vert.apex_over_coping"]["games_mean"] == "behind both" and by["vert.apex_over_coping"]["ryan"] in ("not met", "met")
    assert by["landing.flat_touchdown_to_lowest"]["ryan"] == "met"
    k = C.counts(out)
    for part in ("own", "derived"):
        assert k[part]["ryan: met"] + k[part]["ryan: not met"] + k[part]["ryan: not asked"] == k[part]["measured"]
    md = C.markdown(out, {})
    assert "Ryan's rule" in md and "## Not met under Ryan's rule, worst first" in md


# --- which of ours decides ---------------------------------------------------------------------------------------------------

def test_the_place_decides_when_it_has_five_samples():
    place, lot = S(1.0, 0.5, 2.0, 5), S(3.0, 3.0, 3.0, 9)
    assert C.which(place, lot) == ("place", place)
    assert C.which(S(1.0, n=4), lot) == ("lot", lot)
    assert C.which(S(1.0, n=2), None)[0] == "place"
    assert C.which(None, lot) == ("lot", lot)
    assert C.which(None, None) == (None, None)
    # what follows from many samples (arithmetic on means, the worst of hundreds) is one number and enough
    assert C.which(dict(S(1.0, n=1), enough=True), lot)[0] == "place"
    assert C.which({"n": 0}, {"n": 0}) == (None, None)


def test_where_the_ten_runs_have_too_little_the_critics_runs_on_the_same_place_decide():
    k = "hud.landed_score_on_screen"
    out = C.table(T, REAL, {"rows": {k: dict(S(0.9, 0.2, 2.0, 3), samples=[1, 2, 3])}}, {"rows": {k: dict(S(1.2, 1.0, 2.0, 20), samples=[1.0] * 20)}}, {"rows": {}}, {"rows": {}})
    r = {x["id"]: x for x in out}[k]
    assert r["source"] == "falls" and r["ours"]["n"] == 20
    out = C.table(T, REAL, {"rows": {k: dict(S(0.9, 0.2, 2.0, 5), samples=[1] * 5)}}, {"rows": {k: dict(S(1.2, 1.0, 2.0, 20), samples=[1.0] * 20)}}, {"rows": {}}, {"rows": {}})
    assert {x["id"]: x for x in out}[k]["source"] == "place"


# --- the real skaters' numbers -----------------------------------------------------------------------------------------------

def test_real_numbers_come_from_the_tracks_and_say_so():
    for k, v in REAL.items():
        assert v["n"] >= 1 and v["min"] <= v["mean"] <= v["max"], k
        assert "research/track" in v["src"], k
        assert math.isfinite(v["mean"]), k


def test_some_real_numbers_worked_out_by_hand():
    # landing: touchdown to lowest is the table's own row
    assert REAL["landing.flat_touchdown_to_lowest"]["mean"] == pytest.approx(0.1966, abs=1e-3)
    assert REAL["landing.flat_touchdown_to_lowest"]["n"] == 31
    # board height of the four ollies under a still camera: 0.533, 0.499, 0.604, 0.665
    assert REAL["ollie.apex_height"]["mean"] == pytest.approx((0.533 + 0.499 + 0.604 + 0.665) / 4, abs=1e-3)
    assert REAL["ollie.apex_height"]["n"] == 4
    # the one whole fall: board lost at 0.125 s, upright at 2.544 s
    assert REAL["bail.loss_to_upright_on_board"]["mean"] == pytest.approx(2.544 - 0.125, abs=1e-3)
    # lock to lowest: 1.802 - 1.618 and 1.44 - 1.30
    assert REAL["grind.contact_to_lowest"]["mean"] == pytest.approx(0.5 * (0.184 + 0.14), abs=1e-3)
    # airs out of a transition: 1.1366, 0.46, 0.54, 0.4379
    assert REAL["vert.air_coping_to_touchdown"]["n"] == 4
    assert REAL["vert.air_coping_to_touchdown"]["max"] == pytest.approx(1.1366, abs=1e-3)


# --- the whole table ---------------------------------------------------------------------------------------------------------

def test_the_table_has_every_row_and_says_what_cannot_be_measured():
    place = {"rows": {"vert.apex_over_coping": dict(S(1.96, 0.1, 4.83, 40), samples=[1.0] * 39 + [4.83])}}
    out = C.table(T, REAL, place, {"rows": {}}, {"rows": {}}, {"rows": {}})
    assert len(out) == len(RO.ROWS) + len(RO.EXTRA)
    by = {r["id"]: r for r in out}
    assert by["vert.apex_over_coping"]["games_mean"] == "behind both"
    assert by["bail.loss_to_glitch"]["state"] == "cannot"
    assert by["speed.on_rail"]["state"] == "not measured"
    md = C.markdown(out, {})
    assert all(r["words"] in md for r in RO.ROWS)


def test_counts_add_up():
    out = C.table(T, REAL, {"rows": {}}, {"rows": {}}, {"rows": {}}, {"rows": {}})
    k = C.counts(out)
    assert k["rows"] == len(out)
    assert k["measured"] + k["cannot"] + k["not measured"] == k["rows"]


def test_the_real_numbers_are_those_of_the_tracks_and_those_read_later():
    import real_all
    import real_more
    import compare_all as C
    a, b, g = real_all.real(), real_more.real_more(), C.real_numbers()
    assert set(g) == set(a) | set(b)
    k = "bail.loss_to_upright_on_board"
    assert g[k]["values"] == a[k]["values"] + b[k]["values"] and g[k]["n"] == a[k]["n"] + b[k]["n"]
