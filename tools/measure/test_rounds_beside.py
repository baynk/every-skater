import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rounds_beside as B  # noqa: E402


def row(i, ryan, mean, derived=False, state="measured"):
    return {"id": i, "ryan": ryan, "derived": derived, "state": state, "ours": {"mean": mean} if mean is not None else None, "unit": "s"}


def test_the_count_is_of_the_rows_the_rule_asks_about_and_not_of_those_by_arithmetic():
    c = B.count([row("a", "met", 1), row("b", "not met", 1), row("c", "not asked", 1), row("d", "met", 1, True), row("e", "cannot", None, state="cannot")])
    assert c == {"met": 1, "not met": 1, "not asked": 1, "asked": 2, "by arithmetic": {"met": 1, "not met": 0, "not asked": 0}}


def test_what_changed_is_told_by_verdict_first_and_by_number_next():
    a = [row("a", "met", 1.0), row("b", "not met", 2.0), row("c", "met", 3.0), row("d", "not met", 4.0), row("e", "met", 5.0)]
    b = [row("a", "met", 1.0), row("b", "met", 2.5), row("c", "not met", 3.0), row("d", "not met", 4.2), row("f", "met", 1.0)]
    v, n, gone, new = B.changes(a, b, 0.02)
    assert v == [("b", "not met", "met", 2.0, 2.5), ("c", "met", "not met", 3.0, 3.0)]
    assert n == [("d", "not met", 4.0, 4.2)]
    assert gone == ["e"] and new == ["f"]


def test_a_row_that_is_not_measured_any_more_is_a_change_of_verdict():
    v, n, gone, new = B.changes([row("a", "met", 1.0)], [row("a", "not measured", None, state="not measured")], 0.02)
    assert v == [("a", "met", "not measured", 1.0, None)] and n == [] and gone == [] and new == []


def full(i, ryan, mean, better="less", why="PROMPT: a camera that is close and low", games=None, real=None, gm="beats both"):
    return {"id": i, "ryan": ryan, "derived": False, "state": "measured", "ours": {"mean": mean}, "unit": "m", "better": better, "why": why, "games": games or {"thps34": {"mean": 1.97}, "thps12": {"mean": 1.88}},
            "real": real, "games_mean": gm, "real_verdict": "outside" if real else "not measured"}


def test_a_row_is_told_with_both_rounds_the_games_the_people_the_way_and_the_rule_it_stands_under():
    a = [full("camera.h", "met", 0.72, real={"min": 0.5, "max": 0.58, "n": 4}), full("pace.x", "met", 1.0)]
    b = [full("camera.h", "not met", 1.4, real={"min": 0.5, "max": 0.58, "n": 4}, gm="behind both"), full("pace.x", "not met", 2.0)]
    L = B.about(a, b, ["camera."])
    assert len(L) == 1
    r = L[0]
    assert r["changed"] and r["ryan"] == ("met", "not met") and r["ours"] == (0.72, 1.4) and r["games"] == {"thps34": 1.97, "thps12": 1.88} and r["real"] == (0.5, 0.58, 4)
    assert r["better"] == "less" and r["close_and_low"] and r["games_mean"] == ("beats both", "behind both") and "close and low" in r["why"]


def test_what_is_not_about_closeness_is_not_marked_and_what_stays_is_not_changed():
    a, b = [full("camera.p", "met", 1.0, why="TASTE", better=None)], [full("camera.p", "met", 1.1, why="TASTE", better=None)]
    r = B.about(a, b, ["camera."])[0]
    assert not r["changed"] and not r["close_and_low"]
