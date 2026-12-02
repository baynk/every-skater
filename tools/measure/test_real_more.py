"""What is read on real footage (real_speed.py, real_more.py), on made-up films and tracks whose answers are known. Written before them.

  .venv/bin/python -m pytest -q tools/measure/test_real_more.py
"""
import os
import sys

import numpy as np
import pytest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import real_speed as S  # noqa: E402


def ground(n, w=640, h=360, pan=0.0, zoom=0.0, seed=3):
    """n pictures of a textured wall, the camera moving by `pan` pixels a picture and drawing nearer by `zoom` a picture."""
    import cv2
    rng = np.random.default_rng(seed)
    big = (rng.integers(0, 2, (90, 400)) * 180 + 30).astype(np.uint8)
    big = cv2.GaussianBlur(cv2.resize(big, None, fx=8, fy=8, interpolation=cv2.INTER_NEAREST), (5, 5), 0)
    out, M = [], []
    for i in range(n):
        s = 1.0 + zoom * i
        A = np.array([[s, 0, -200 - pan * i], [0, s, -150]], np.float64)
        out.append(cv2.warpAffine(big, A, (w, h)))
        M.append(A)
    return out, M


@pytest.mark.parametrize("pan,zoom", [(0.0, 0.0), (4.0, 0.0), (-6.0, 0.002)])
def test_the_boards_way_over_the_ground_does_not_depend_on_the_camera(pan, zoom):
    im, M = ground(10, pan=pan, zoom=zoom)
    # a board that goes 5 wall pixels a picture along x
    wall = np.array([[520.0 + 5 * i, 330.0] for i in range(10)])
    c = np.array([M[i][:, :2] @ wall[i] + M[i][:, 2] for i in range(10)])
    for i in range(9):
        box = (c[i][0] - 20, c[i][1] - 80, c[i][0] + 20, c[i][1] + 5)
        G, k = S.background(im[i], im[i + 1], box, (0, 640, 0, 360))
        assert k >= 15
        d = c[i + 1] - (G[:, :2] @ c[i] + G[:, 2])
        assert np.linalg.norm(d - (1 + zoom * (i + 1)) * np.array([5.0, 0.0])) < 0.35


def test_metres_by_the_way_he_goes_and_not_only_across_the_picture():
    f, P = 800.0, np.array([0.2, 0.5, 6.0])
    for deg in (0, 20, 45):
        d = np.array([np.cos(np.radians(deg)), 0, -np.sin(np.radians(deg))])
        Q = P + 0.1 * d                                    # a tenth of a metre on
        p, q = (f * v[:2] / v[2] for v in (P, Q))
        m, share = S.per_metre(f, P, d)
        assert (q - p) @ m / (m @ m) == pytest.approx(0.1, rel=0.03)
    assert S.per_metre(f, P, np.array([1.0, 0, 0]))[1] == pytest.approx(1.0, abs=0.01)
    assert S.per_metre(f, P, np.array([np.cos(np.radians(60)), 0, -np.sin(np.radians(60))]))[1] < 0.6


def test_the_board_is_its_own_ruler_whatever_way_it_points():
    f = 800.0
    for deg in (0, 25, 45):
        d = np.array([np.cos(np.radians(deg)), 0, -np.sin(np.radians(deg))])
        P = np.array([-1.5, 0.5, 6.0])
        pic = lambda q: f * q[:2] / q[2]
        tail, nose, on = pic(P - 0.4 * d), pic(P + 0.4 * d), pic(P + 0.1 * d)
        # a tenth of a metre on its own line, in board lengths of 0.80 m
        assert S.ruler(on - pic(P), nose - tail) == pytest.approx(0.1, rel=0.04)
    assert S.ruler(np.array([0.0, 5.0]), np.array([100.0, 0.0])) == pytest.approx(0.0)      # across itself it does not roll


def test_a_stretch_is_unbroken_and_long_enough():
    t = np.arange(20) / 25.0
    ok = np.ones(20, bool)
    ok[8] = False
    assert S.stretches(ok, t, 0.25) == [(0, 7), (9, 19)]
    assert S.stretches(ok, t, 0.35) == [(9, 19)]


def test_the_pose_of_a_track_is_made_sixty_a_second_by_lines_between_its_pictures():
    import real_more as RM
    t = np.array([0.0, 0.04, 0.08])
    J = {"hips": np.array([[0, 0, 0], [0, 1, 0], [0, 3, 0.0]])}
    u, K = RM.at_sixty(t, J)
    assert u[1] == pytest.approx(1 / 60) and K["hips"][1][1] == pytest.approx((1 / 60) / 0.04)
    assert u[-1] <= 0.08 + 1e-9


def test_settled_on_a_track_is_the_very_rule_that_ours_is_read_with():
    import ours_all as O
    import real_more as RM
    t = np.arange(0, 2.0, 0.04)
    J = {j: np.zeros((len(t), 3)) for j in RM.NEED}
    for j in J:
        J[j][:, 1] = 1.0
    for j in O.BODY:
        J[j][:, 1] -= 0.4 * np.exp(-np.maximum(t - 0.4, 0) / 0.1) * (t >= 0.4)
    s = RM.settle(t, J, 0.4, 1.6)
    assert s == pytest.approx(0.161, abs=0.04)
    assert RM.settle(t, J, 0.4, 1.0) is None              # held for 0.6 s: the rule asks for 0.8


def test_a_reading_is_kept_with_its_film_its_pictures_and_its_error():
    import real_more as RM
    rows = RM.readings()
    assert rows
    for r in rows:
        assert r["film"] and r["from"] != "" and r["how"] and float(r["err"]) >= 0, r
        assert r["row"] in RM.ROWS_ASKED, r


def test_what_is_made_of_the_readings_says_where_it_comes_from():
    import real_more as RM
    out = RM.real_more()
    for k, v in out.items():
        assert v["min"] <= v["mean"] <= v["max"] and v["n"] == len(v["values"]), k
        assert "research/" in v["src"] and v["note"], k


def piece(**over):
    n = 40
    r = dict(name="x", view="side, toe side, pan", camera="pan", moves=["crouch", "ollie"], film="refs/clips/real/x.mp4", frame_start=100, events={}, t=[i / 25 for i in range(n)], ns=list(range(100, 100 + n)),
             speed=[3.0] * n, seen=[1.0] * n, ruler=[3.2] * n, part=[1.0] * n, corners=[50] * n, rolling=[True] * n, contact=[[True, True]] * n, pitch=[0.0] * n, level=[1.0] * n, tips_seen=[True] * n)
    r.update(over)
    return r


def test_rolling_is_what_is_left_when_tricks_pushes_grinds_and_slopes_are_taken_out():
    import real_more as RM
    got = RM.speeds_of(piece(events={"pop": 0.5, "touchdown": 1.0}, rolling=[i < 13 or i >= 25 for i in range(40)]))
    assert [g["row"] for g in got] == ["speed.cruise", "speed.cruise"] and all(g["value"] == pytest.approx(3.2) for g in got)
    assert RM.speeds_of(piece(events={"push_plant": 0.0, "push_foot_on": 1.6})) == []
    assert RM.speeds_of(piece(level=[0.8] * 40)) == []
    assert RM.speeds_of(piece(camera="follow")) == []                       # the ground by the board is too quick to be followed: what is followed is far off
    assert RM.speeds_of(piece(view="side on, photographs ten a second")) == []
    assert RM.speeds_of(piece(moves=["bowl_wall"])) == []
    assert RM.speeds_of(piece(part=[0.5] * 40, seen=[0.5] * 40)) == []
    assert RM.speeds_of(piece(seen=[0.7] * 40)) == []                       # his way is more than 30 degrees out of the picture's plane
    assert RM.speeds_of(piece(speed=[-1.0] * 40)) == []                     # the two readings do not agree: something else was followed
    assert RM.speeds_of(piece(speed=[1.0] * 40)) == []


def test_a_grind_a_manual_and_the_second_before_it():
    import real_more as RM
    n = 60
    b = dict(t=[i / 25 for i in range(n)], ns=list(range(100, 100 + n)), speed=[2.0] * n, seen=[1.0] * n, ruler=[2.5] * n, part=[1.0] * n, corners=[50] * n, contact=[[True, True]] * n, pitch=[0.0] * n, level=[1.0] * n, tips_seen=[True] * n)
    got = RM.speeds_of(piece(**b, events={"pop": 0.9, "lock_in": 1.2, "off": 1.8}, moves=["fifty_fifty"], rolling=[i < 22 for i in range(n)]))
    by = {}
    for g in got:
        by.setdefault(g["row"], []).append(g["value"])
    assert by["speed.on_rail"] == [pytest.approx(2.5)] and by["speed.rolling_next_to_rail"] == [pytest.approx(2.5)] and by["speed.cruise"] == [pytest.approx(2.5)]
    got = RM.speeds_of(piece(**b, events={"lock_in": 1.2, "off": 1.8}, moves=["boardslide"], rolling=[False] * n))
    assert [(g["row"], g["value"]) for g in got] == [("speed.on_rail", pytest.approx(2.0))]        # the board lies across: the fit's metres, not its own length
    got = RM.speeds_of(piece(**b, events={"manual_start": 0.4, "manual_end": 1.6}, moves=["manual"], rolling=[False] * n))
    assert [(g["row"], g["value"]) for g in got] == [("speed.in_manual", pytest.approx(2.5))]


def test_a_speed_is_not_read_where_the_boards_ends_are_not_seen():
    import real_more as RM
    e = {"pop": 1.5}
    assert RM.speeds_of(piece(events=e, tips_seen=[i % 3 == 0 for i in range(40)])) == []          # in a third of the pictures only: the ruler is guessed
    assert len(RM.speeds_of(piece(events=e, tips_seen=[i % 2 == 0 for i in range(40)]))) == 1


def pic(stretch, n, head, feet, state="up", horizon="", film="real/x.mp4"):
    return {"film": film, "stretch": stretch, "n": str(n), "head": str(head), "feet": str(feet), "horizon": str(horizon), "state": state}


def test_the_mans_share_of_the_picture_is_the_middle_of_each_filmed_stretch():
    import real_more as RM
    rows = [pic("s1", 1, .2, .7), pic("s1", 2, .1, .7), pic("s1", 3, .1, .9), pic("s2", 1, .3, .7), pic("s2", 9, .4, .7, "tuck"), pic("s2", 10, .5, .6, "grind"), pic("s2", 11, .5, .9, "air"), pic("s2", 12, .5, .75, "manual")]
    got = {}
    for g in RM.of_pictures(rows):
        got.setdefault(g["row"], []).append(round(g["value"], 3))
    assert got["picture_height.rolling_upright"] == [0.6, 0.4] and got["picture_height.rolling"] == [0.3] and got["picture_height.grind_settled"] == [0.1]
    assert got["picture_height.street_air_middle"] == [0.4] and got["picture_height.manual_settled"] == [0.25]
    assert got["camera.head_row"] == [0.1, 0.3] and got["camera.feet_row"] == [0.7, 0.7] and "camera.horizon_row" not in got


def test_a_stretch_in_which_his_head_is_out_of_the_picture_more_often_than_not_is_not_read():
    import real_more as RM
    rows = [pic("s1", 1, "", .7), pic("s1", 2, "", .8), pic("s1", 3, .1, .9)]
    assert RM.of_pictures(rows) == []
    rows = [pic("s1", 1, "", .7), pic("s1", 2, .2, .8), pic("s1", 3, .1, .9)]          # head out of it in one of three: that one is higher than both: the middle of three is the larger of two
    g = {x["row"]: x for x in RM.of_pictures(rows)}
    assert g["picture_height.rolling_upright"]["value"] == pytest.approx(0.8)


def test_the_cameras_height_is_where_the_horizon_cuts_the_man():
    import real_more as RM
    g = {x["row"]: x["value"] for x in RM.of_pictures([pic("s1", 1, .2, .8, horizon=.5), pic("s1", 2, .2, .8)])}
    assert g["camera.horizon_row"] == .5 and g["camera.height_above_ground_cruise"] == pytest.approx(0.5 * 1.78)
    g = {x["row"]: x["value"] for x in RM.of_pictures([pic("s1", 1, .2, .8, state="tuck", horizon=.5)])}
    assert "camera.height_above_ground_cruise" not in g                            # he is not 1.78 m when he is crouched


def test_what_is_read_here_is_put_together_with_what_was_there():
    import real_more as RM
    a = {"x": {"mean": 2.0, "min": 1.0, "max": 3.0, "n": 2, "err": .04, "src": "research/track/a", "note": "A", "values": [1.0, 3.0]}, "only": {"mean": 1.0, "min": 1.0, "max": 1.0, "n": 1, "err": .1, "src": "s", "note": "", "values": [1.0]}}
    b = {"x": {"mean": 8.0, "min": 8.0, "max": 8.0, "n": 1, "err": .1, "src": "research/real_more/b", "note": "B", "values": [8.0]}, "new": {"mean": 5.0, "min": 5.0, "max": 5.0, "n": 1, "err": .2, "src": "t", "note": "N", "values": [5.0]}}
    g = RM.together(a, b)
    assert g["x"]["values"] == [1.0, 3.0, 8.0] and g["x"]["mean"] == 4.0 and g["x"]["min"] == 1.0 and g["x"]["max"] == 8.0 and g["x"]["n"] == 3 and g["x"]["err"] == .1
    assert "research/track/a" in g["x"]["src"] and "research/real_more/b" in g["x"]["src"] and g["only"] == a["only"] and g["new"] == b["new"]


def test_what_is_by_arithmetic_follows_from_what_was_read():
    import real_more as RM
    g = RM.real_more()
    c, k = g["speed.cruise"], g["derived.cruise_speed_kmh"]
    assert k["mean"] == pytest.approx(3.6 * c["mean"]) and k["n"] == c["n"] and k["max"] == pytest.approx(3.6 * c["max"])


def test_every_film_that_was_read_is_there_by_name_and_every_row_is_asked_for():
    import real_more as RM
    rows = RM.readings() + RM.table("speeds.csv")
    assert len(rows) > 20
    for r in rows:
        assert r["row"] in RM.ROWS_ASKED and float(r["value"]) > 0 and float(r["err"]) > 0 and r["film"].split("/")[0] in ("real", "open", "tricks") and int(r["to"]) >= int(r["from"]) and r["how"]
    for r in RM.table("left_out.csv"):
        assert r["why"] and r["row"]


def test_how_far_the_camera_is_follows_from_the_angle_he_fills_where_the_lens_was_measured():
    import math
    import real_more as RM
    f, d, c = 500.0, 3.0, 0.6
    span = math.atan(c / d) + math.atan((1.78 - c) / d)
    hi = math.atan((1.78 - c) / d)
    head, feet, hz = 0.5 - hi * f / 720, 0.5 + math.atan(c / d) * f / 720, 0.5          # (a lens whose picture is the angle: what is at the middle is at half the height)
    g = {x["row"]: x["value"] for x in RM.of_lens([pic("s", 1, head, feet, horizon=hz)], {"real/x.mp4": {"f": f}})}
    assert g["camera.distance_behind_cruise"] == pytest.approx(d, rel=0.02) and g["camera.distance_3d_cruise"] == pytest.approx(math.hypot(d, 0.9 - c), rel=0.02)
    assert RM.of_lens([pic("s", 1, head, feet, horizon=hz)], {}) == [] and RM.of_lens([pic("s", 1, head, feet)], {"real/x.mp4": {"f": f}}) == []


def test_photographs_ten_a_second_give_the_speed_across_where_he_is_seen_from_the_side():
    import real_more as RM
    p = {"segment": "x", "photos": list(range(20)), "metres": [.5] * 5 + [.7] * 5 + [.6] * 3 + [.55] * 6, "late_after": []}
    tr = {"view": "side on, heel side, photographs ten a second", "events": {"pop": .5, "lock_in": 1.0, "off": 1.3, "touchdown": 1.5}, "source": {"file": "refs/clips/open/b", "frame_start": 100}, "moves": ["ride", "kickflip", "feeble"]}
    got = {}
    for g in RM.of_burst(p, tr):
        got.setdefault(g["row"], []).append(round(g["value"], 3))
    assert got == {"speed.cruise": [5.0, 5.5], "speed.on_rail": [6.0], "speed.rolling_next_to_rail": [5.0]}
    assert RM.of_burst(p, dict(tr, view="three quarter from ahead, then side on, photographs ten a second")) == []
    assert RM.of_burst(dict(p, late_after=[7]), tr) == []                                          # a photograph that came late: the clock is not known
    q = dict(tr, events={"foot_off": 0.0, "foot_back": 1.8})
    assert RM.of_burst(p, q) == []                                                                # a push all along
    assert RM.of_burst(p, dict(tr, moves=["bail"])) == []


def an_air(**over):
    return dict(dict(height=1.2, T=1.0, g=9.6, at=110, px_per_m=200.0, px_spread=[180.0, 220.0], back_minus_leave_m=0.1, sideways_m=0.5, score=0.6, n=30), **over)


def test_an_air_counts_where_its_scale_holds_and_its_time_where_it_is_not_slowed():
    import real_more as RM
    films = {"a": ("real/x.mp4", 80, 140), "b": ("real/x.mp4", 200, 240), "c": ("real/x.mp4", 300, 340), "d": ("real/x.mp4", 400, 440)}
    k, left = RM.of_airs({"a": an_air(), "b": an_air(g=5.0, height=.7), "c": an_air(px_spread=[100.0, 220.0]), "d": an_air(back_minus_leave_m=-0.9)}, films)
    got = {}
    for x in k:
        got.setdefault(x["row"], []).append(x["value"])
    assert got == {"vert.apex_over_coping": [1.2], "vert.air_coping_to_coping": [1.0]}          # (b: slowed down, or the height is seen foreshortened: which of the two cannot be told, so neither counts)
    assert sorted((x["row"], x["from"]) for x in left) == [("vert.apex_over_coping", 200), ("vert.apex_over_coping", 300), ("vert.apex_over_coping", 400)]
    assert all(x["why"] for x in left)


def test_the_height_by_the_air_time_follows_from_the_times_on_people():
    import real_all
    import real_more as RM
    a = real_all.real()
    g = RM.real_more()["vert.apex_over_coping_from_air_time"]
    assert g["values"] == pytest.approx([a["vert.height_coefficient"]["mean"] * t * t for t in a["vert.air_coping_to_touchdown"]["values"]])


def test_an_air_that_is_too_high_for_its_time_is_not_read():
    import real_more as RM
    k, left = RM.of_airs({"a": an_air(height=1.9, g=14.0)}, {"a": ("real/x.mp4", 80, 140)})
    assert k == [] and [x["row"] for x in left] == ["vert.apex_over_coping"]
