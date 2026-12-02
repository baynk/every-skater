"""What is read off a recording of ours, on made-up recordings whose answers are known. Written before ours_all.py.

  .venv/bin/python -m pytest -q tools/measure/test_ours_all.py
"""
import os
import sys

import numpy as np
import pytest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import ours_all as O  # noqa: E402

FPS = 60.0
RIDE, AIR, GRIND, WALL, BAIL = range(5)


def rec(n, **over):
    """He stands upright on the board at the origin and nothing happens; `over` replaces columns."""
    c = {k: np.zeros((n, 3)) for k in ("up", "fwd", "vel", "pos", "cam", "cam_x", "cam_y", "cam_z", "board", "board_z", "board_y") + tuple(O.JOINTS)}
    for k in ("st", "push_t", "manual", "loading", "con0", "con1", "att0", "att1", "planted", "fov", "cuts", "since_cut", "falling", "play"):
        c[k] = np.zeros(n)
    c["t"] = np.arange(n) / FPS
    c["up"][:] = (0, 1, 0)
    c["fwd"][:] = (0, 0, -1)
    c["push_t"][:] = -1
    c["con0"][:] = c["con1"][:] = c["att0"][:] = c["att1"][:] = 1
    c["fov"][:] = 54.0
    c["since_cut"][:] = 9
    c["cam_x"][:] = (1, 0, 0)
    c["cam_y"][:] = (0, 1, 0)
    c["cam_z"][:] = (0, 0, 1)
    c["board_z"][:] = (0, 0, -1)
    c["board_y"][:] = (0, 1, 0)
    y = {"top": 1.80, "head": 1.60, "neck": 1.50, "lsh": 1.42, "rsh": 1.42, "lel": 1.15, "rel": 1.15, "lha": 0.95, "rha": 0.95, "hips": 0.95, "lhi": 0.95, "rhi": 0.95, "lkn": 0.5, "rkn": 0.5,
         "lan": 0.10, "ran": 0.10, "lto": 0.06, "rto": 0.06}
    for j in O.JOINTS:
        c[j][:, 1] = y[j] + 0.10
        c[j][:, 2] = -0.2 if j[0] == "l" else (0.2 if j[0] == "r" else 0.0)
    c.update(over)
    return O.Rec(c, [], {})


def test_a_stat_is_mean_smallest_largest_and_how_many():
    s = O.stat([1.0, 2.0, 6.0], unit="s", note="x")
    assert (s["mean"], s["min"], s["max"], s["n"]) == (3.0, 1.0, 6.0, 3)
    assert s["samples"] == [1.0, 2.0, 6.0] and s["unit"] == "s"
    assert O.stat([], note="why not") == {"n": 0, "note": "why not"}


def test_an_air_is_what_lies_between_leaving_and_the_next_thing():
    r = rec(200)
    r.ev = [{"e": "air", "t": 0.5, "kind": "pop", "vert": False}, {"e": "flip", "t": 0.55, "id": "kickflip"}, {"e": "catch", "t": 0.9}, {"e": "land", "t": 1.0, "drop": 0.0, "up": [0, 1, 0], "spin": 0.0, "vert": False},
            {"e": "air", "t": 2.0, "kind": "roll", "vert": True}, {"e": "lock", "t": 2.5}, {"e": "air", "t": 3.0, "kind": "pop", "vert": False}]
    a = O.airs(r)
    assert len(a) == 2
    assert a[0]["end"] == "land" and a[0]["flips"] == [0.55] and a[0]["catches"] == [0.9] and a[0]["secs"] == pytest.approx(0.5)
    assert a[1]["end"] == "lock" and a[1]["vert"]


def test_a_parabola_gives_back_its_gravity_and_height():
    t = np.arange(0, 0.6, 1 / FPS)
    y = 0.1 + 2.9 * t - 0.5 * 9.81 * t * t
    g, apex = O.parabola(t, y)
    assert g == pytest.approx(9.81, rel=1e-6)
    assert apex == pytest.approx(0.1 + 2.9 ** 2 / (2 * 9.81), rel=1e-6)


def down_and_up(n, f0, down, up, depth=0.4, h=0.85):
    """Hips over the feet: straight until f0, lowest `down` frames later, back up over `up` frames."""
    y = np.full(n, h)
    for f in range(n):
        if f0 <= f <= f0 + down:
            y[f] = h - depth * np.sin(0.5 * np.pi * (f - f0) / down)
        elif f0 + down < f <= f0 + down + up:
            y[f] = h - depth * np.cos(0.5 * np.pi * (f - f0 - down) / up)
    return y


def test_a_landing_is_read_to_its_lowest_and_back_to_nine_tenths():
    r = rec(200)
    hips = down_and_up(200, 60, 12, 30)
    r.c["hips"][:, 1] = hips + 0.11         # (soles: 5 cm under the toe joints, 0.11 m over the ground, as theirs are taken)
    L = O.landing(r, 60, roll=0.85)
    assert L["down"] == pytest.approx(12 / FPS, abs=1.5 / FPS)
    assert L["lowest"] == pytest.approx(0.45 / 0.85, abs=0.02)
    # nine tenths of the way up: cos(x) = 0.1
    want = 30 * (np.arccos(0.1) / (0.5 * np.pi)) / FPS
    assert L["up"] == pytest.approx(want, abs=2 / FPS)


def test_a_landing_whose_crouch_is_the_next_jumps_has_no_way_up():
    r = rec(200)
    r.c["hips"][:, 1] = down_and_up(200, 60, 12, 30) + 0.11
    r.c["loading"][85:] = 1
    L = O.landing(r, 60, roll=0.85)
    assert L["down"] is not None and L["up"] is None
    r.c["loading"][66:] = 1                # ... and if it began on the way down, no lowest either
    assert O.landing(r, 60, roll=0.85)["down"] is None


def test_a_pose_that_is_replaced_in_one_picture_is_told_from_a_quick_crouch():
    r = rec(200)
    quick = down_and_up(200, 60, 5, 30)
    for j in ("lsh", "rsh", "lel", "rel", "lhi", "rhi", "lkn", "rkn"):
        r.c[j][:, 1] += quick - 0.85
    a = O.pop_at(r, 60)
    assert not a["replaced"]
    r2 = rec(200)
    for j in ("lsh", "rsh", "lel", "rel", "lhi", "rhi", "lkn", "rkn"):
        r2.c[j][62:, 1] -= 0.30
    b = O.pop_at(r2, 60)
    assert b["replaced"] and b["fast"] and b["step"] == pytest.approx(0.30 / 1.80, rel=1e-3)
    assert not O.pop_at(rec(200), 60)["replaced"]


def test_settled_is_when_the_pose_is_the_one_he_then_holds():
    r = rec(200)
    r.c["st"][60:] = GRIND
    for j in ("lsh", "rsh", "lel", "rel", "lhi", "rhi", "lkn", "rkn"):
        r.c[j][60:, 1] -= 0.4 * np.exp(-np.arange(140) / (0.1 * FPS))
    s = O.settled(r, 60, GRIND)
    # 0.4 exp(-t / 0.1) under 0.02 + 0.15 * 0.4 = 0.08: t = 0.161 s
    assert s == pytest.approx(0.161, abs=2 / FPS)
    r.c["st"][90:] = AIR
    assert O.settled(r, 60, GRIND) is None


def test_the_pull_is_the_boards_way_to_its_place_across_the_edge_and_not_along_it():
    r = rec(200)
    r.c["pos"][:, 2] = r.c["board"][:, 2] = -6.0 * np.arange(200) / FPS
    r.c["vel"][:, 2] = -6.0
    assert O.pull(r, 60) == pytest.approx(0.0, abs=1e-9)
    r.c["board"][:60, 0] = 0.20            # 20 cm to the side, and gone in one picture
    assert O.pull(r, 60) == pytest.approx(0.20, abs=1e-6)


def test_his_height_in_the_picture_is_head_to_lowest_point_through_the_lens():
    r = rec(50)
    r.c["cam"][:] = (0, 1.0, 5.0)
    h = O.extent(r, slice(0, 50))
    # top 1.90 and toes 0.16 at z = 0 and 0.2 and -0.2: between 1.74 / 5.2 and 1.74 / 4.8 of the frame's 2 tan(27 deg)
    lo, hi = 1.74 / 5.2 / (2 * np.tan(np.radians(27))), 1.74 / 4.8 / (2 * np.tan(np.radians(27)))
    assert lo <= h <= hi


def test_where_a_point_is_in_the_picture():
    r = rec(3)
    r.c["cam"][:] = (0, 1.0, 5.0)
    u, v, z = O.project(r, np.array([[0.0, 1.0, 0.0]] * 3), np.arange(3))
    assert np.allclose(u, 0.5) and np.allclose(v, 0.5) and np.allclose(z, 5.0)
    u, v, z = O.project(r, np.array([[1.0, 2.0, 0.0]] * 3), np.arange(3))
    assert u[0] > 0.5 and v[0] < 0.5


def test_the_horizon_lies_where_level_is():
    assert O.horizon_row(0.0, 54.0) == pytest.approx(0.5)
    assert O.horizon_row(-9.0, 54.0) == pytest.approx(0.5 - 0.5 * np.tan(np.radians(9)) / np.tan(np.radians(27)))


def test_the_time_to_come_round_is_the_lag_of_a_first_order_follow():
    n, dt, tau = 600, 1 / FPS, 0.28
    head = np.radians(60) * np.sin(np.arange(n) * dt * 1.5)
    yaw = np.zeros(n)
    for i in range(1, n):
        yaw[i] = yaw[i - 1] + (head[i] - yaw[i - 1]) * (1 - np.exp(-dt / tau))
    t, r, _ = O.yaw_lag(head, yaw, dt)
    assert t == pytest.approx(tau, abs=0.03) and r > 0.95


def test_rolling_windows_are_flat_unbroken_and_begin_after_the_landing():
    r = rec(300)
    r.c["vel"][:, 2] = -5.0
    r.c["pos"][:, 2] = -5.0 * np.arange(300) / FPS
    r.c["st"][100:120] = AIR
    w = O.windows(r)
    assert [(a, b) for a, b in w] == [(18, 99), (138, 299)] or [(a, b) for a, b in w] == [(0, 99), (138, 299)]
    r.c["up"][200:] = (0.6, 0.8, 0)
    assert all(b < 200 for a, b in O.windows(r))


def test_a_turn_of_the_body_in_one_picture_is_seen_in_the_picture():
    r = rec(50)
    r.c["cam"][:] = (0, 1.0, 6.0)
    assert O.turn_at(r, 20, 30) == pytest.approx(0.0, abs=1e-6)
    r.c["neck"][25:, 0] = 1.4               # the neck is 45 degrees to the side of the ankles, at once
    r.c["neck"][25:, 1] = r.c["lan"][25:, 1] + 1.4
    assert O.turn_at(r, 20, 30) == pytest.approx(45.0, abs=2.0)


def test_how_long_a_thing_stood_there():
    a = np.zeros(100)
    a[10:40] = 1
    a[60:61] = 1
    assert O.spans(a > 0.5) == [(10, 40), (60, 61)]


def test_the_catch_is_the_picture_from_which_both_feet_are_on_the_board():
    r = rec(200)
    r.c["lto"][60:80, 1] += 0.10
    r.c["rto"][60:86, 1] += 0.10
    assert O.feet_back(r, 1.0, 2.0) == pytest.approx(86 / FPS, abs=1e-6)
    # a foot that has only shifted before the flick is no catch: it is the last time they come on
    r.c["lto"][50:53, 1] += 0.10
    assert O.feet_back(r, 48 / FPS, 2.0) == pytest.approx(86 / FPS, abs=1e-6)
    # feet at the deck's height are not on it while the board is the wrong way up under them
    r.c["board_y"][86:100] = (0, -1, 0)
    assert O.feet_back(r, 1.0, 2.0) == pytest.approx(100 / FPS, abs=1e-6)
    # and one that comes on after the touchdown is told as late
    r.c["lto"][86:124, 1] += 0.10
    assert O.feet_back(r, 1.0, 2.0) == pytest.approx(124 / FPS, abs=1e-6)
    assert O.feet_back(rec(200), 1.0, 2.0) is None


def test_jumps_of_the_camera_are_counted_and_its_cuts_are_not():
    r = rec(200)
    r.c["cam"][:, 2] = -5.0 * np.arange(200) / FPS + 4
    assert O.camera_jumps(r) == 0
    r.c["cam"][100:, 0] += 0.8
    assert O.camera_jumps(r) == 1
    r.c["cuts"][100:] = 1
    assert O.camera_jumps(r) == 0


def test_the_foots_slide_is_its_share_of_the_boards_way():
    r = rec(100)
    v = 5.0 * np.arange(100) / FPS
    r.c["pos"][:, 2] = r.c["board"][:, 2] = -v
    for j in ("lan", "lto"):
        r.c[j][:, 2] = -v
    for j in ("ran", "rto"):
        r.c[j][:, 2] = 0.0
    assert O.foot_slide(r, 40, 50, "r") == pytest.approx(0.0, abs=1e-6)
    for j in ("ran", "rto"):
        r.c[j][:, 2] = -0.5 * v
    assert O.foot_slide(r, 40, 50, "r") == pytest.approx(0.5, abs=1e-6)


def test_recordings_come_back_from_the_disk_as_they_were(tmp_path):
    cols = ["t", "st", "hips.x", "hips.y", "hips.z"]
    a = np.arange(10, dtype="<f4").reshape(2, 5)
    (tmp_path / "a.bin").write_bytes(a.tobytes())
    (tmp_path / "a.json").write_text('{"cols": %s, "rows": 2, "events": [{"e": "air", "t": 0.5}], "meta": {"tape": "x"}}' % str(cols).replace("'", '"'))
    r = O.load(str(tmp_path / "a"))
    assert r.c["hips"].shape == (2, 3) and r.c["hips"][1, 2] == 9 and r.ev[0]["e"] == "air"
    # a picture is of the tick that has just been worked out (the pose is), drawn a tick behind it (the place is): its time is the tick's
    assert r.c["t"][1] == pytest.approx(5 + 1 / 120)


def test_the_picture_of_something_is_the_one_in_which_its_tick_was_worked_out():
    r = rec(100)
    r.c["t"] = np.arange(100) / FPS + 1 / 120
    assert O.Rec(r.c, [], {}).f(50 / FPS + 1 / 120) == 50
    assert O.Rec(r.c, [], {}).f(50 / FPS + 0.5 / 120) == 50


def push(n, off, planted):
    r = rec(n)
    r.c["pos"][:, 2] = -4.0 * np.arange(n) / FPS
    r.c["vel"][:, 2] = -4.0
    r.c["push_t"][10:n - 10] = 0.1
    r.c["board"][:] = r.c["pos"]
    for j in O.JOINTS:
        r.c[j][:, 2] += r.c["pos"][:, 2]
    r.c["att1"][off[0]:off[1]] = 0          # (the animator's own: a foot that swings by close over the deck is not on it yet)
    for j in ("ran", "rto"):
        r.c[j][off[0]:off[1] - 8, 0] = 0.30
        r.c[j][off[0]:off[1] - 8, 1] -= 0.10
    for a, b in planted:
        r.c["planted"][a:b] = 1
    return r


def test_a_push_is_one_foot_off_the_board_once_down_and_on_again():
    B = O.Bag()
    O.pushes(push(200, (40, 90), [(55, 68)]), B)
    assert B["push.foot_off_to_foot_on"] == [pytest.approx(50 / FPS)]
    B = O.Bag()
    O.pushes(push(200, (40, 140), [(55, 68), (95, 108)]), B)          # two pushes without a foot on the board between them: no single push
    assert "push.foot_off_to_foot_on" not in B
    r = push(200, (40, 90), [(55, 68)])
    r.c["vel"][:] = 0.0                                                # standing with a foot down
    B = O.Bag()
    O.pushes(r, B)
    assert "push.foot_off_to_foot_on" not in B


def test_the_pushing_foot_is_the_one_that_left_the_board():
    r = push(200, (40, 90), [(55, 68)])
    for j in ("ran", "rto"):                # it stands on the ground while the board goes on
        r.c[j][55:68, 2] = r.c["pos"][55, 2]
    B = O.Bag()
    O.pushes(r, B)
    assert B["push.foot_slides_share_of_travel"] == [pytest.approx(0.0, abs=1e-6)]
    assert B["push.foot_off_to_foot_on"] == [pytest.approx(50 / FPS)]


def test_what_comes_after_the_end_of_the_tape_is_not_of_the_run():
    r = rec(200)
    r.ev = [{"e": "land", "t": 1.0}, {"e": "bail", "t": 2.1}]
    r.meta = {"tape_ticks": 240}
    q = O.cut(r)
    assert q.n == 121 and [e["e"] for e in q.ev] == ["land"]


def test_a_carve_is_his_own_turning_and_not_the_cameras():
    n = 200
    r = rec(n)
    r.c["vel"][:, 2] = -5.0                 # straight on
    a = np.radians(90) * np.arange(n) / n * 3.5
    r.c["cam_z"][:, 0], r.c["cam_z"][:, 2] = -np.sin(a), np.cos(a)
    r.c["cam_x"][:, 0], r.c["cam_x"][:, 2] = np.cos(a), np.sin(a)
    B = O.Bag()
    O.rolling(r, B, 0.75)
    assert "turning.camera_yaw_rate_in_carves" not in B and "turning.heading_rate_in_carves" not in B


def test_falls_with_space_pressed_are_told_apart_from_those_without():
    r = rec(300)
    r.ev = [{"e": "bail", "t": 1.0}, {"e": "respawn", "t": 3.0}]
    r.meta = {"name": "bail0 wall"}
    B = O.Bag()
    O.falls(r, B)
    r.meta = {"name": "bail1 wall"}
    O.falls(r, B)
    assert B["bail.loss_to_upright_on_board"] == [2.0] and B["_bail_mash"] == [2.0]


def test_the_legs_extension_goes_from_their_lowest_to_their_highest_after_it():
    r = rec(200)
    y = np.full(200, 0.85)
    y[40:60] = 0.85 - 0.4 * np.arange(20) / 20
    y[60:66] = 0.45 + 0.4 * np.arange(6) / 6
    y[66:] = 0.6                            # tucked
    r.c["hips"][:, 1] = y + 0.11
    r.c["st"][60:90] = AIR
    r.ev = [{"e": "air", "t": 60 / FPS, "kind": "pop", "vert": False}, {"e": "land", "t": 90 / FPS, "drop": 0.0, "up": [0, 1, 0], "spin": 0.0}]
    B = O.Bag()
    O.ollies_and_flips(r, B, 0.85)
    assert B["ollie.leg_extension_time"][0] == pytest.approx(6 / FPS, abs=2.5 / FPS)


def test_a_notice_that_fades_where_he_is_and_comes_back_is_one_notice():
    ev = [(1.0, "A|x"), (1.2, ""), (1.5, "A|x"), (2.5, ""), (6.0, "A|x"), (6.5, "B|Goal done, 1 of 9"), (8.0, "")]
    got = O.notices([{"e": "hud_note", "t": t, "name": n} for t, n in ev])
    assert got == [("A|x", 1.0, 2.5), ("A|x", 6.0, 6.5), ("B|Goal done, 1 of 9", 6.5, 8.0)]
    # (how far it is counts on while it stands there: the same one)
    ev = [(1.0, "Outfall|the stage: 15 m"), (1.2, "Outfall|the stage: 16 m"), (4.0, "")]
    assert O.notices([{"e": "hud_note", "t": t, "name": n} for t, n in ev]) == [("Outfall|the stage: 15 m", 1.0, 4.0)]


def test_what_is_always_on_the_screen_is_the_box_of_what_is_drawn_where_the_recording_has_it():
    def r_(with_idle):
        r = rec(100)
        for k in ("h_score", "h_clock", "h_rows", "h_number", "h_meter", "h_note", "h_paid", "h_paid_b", "h_out", "h_keyline", "a_line", "a_meter", "a_note", "a_keyline"):
            r.c[k] = np.zeros(100)
        r.c["h_score"][:] = 1
        r.c["h_keyline"][:] = 1
        r.c["a_keyline"][:] = 3000.0
        if with_idle:
            r.c["a_idle"] = np.full(100, 41472.0)           # 2 % of 1920 by 1080
        r.meta = {"hud_size": [1920, 1080]}
        B = O.Bag()
        O.screen(r, B)
        return B
    assert r_(True)["hud.coverage_idle"] == [pytest.approx(2.0)]
    assert r_(False)["hud.coverage_idle"] == [pytest.approx((360 * 112 + 200 * 76 + 3000) / 20736.0)]      # recordings of before


def test_a_line_is_told_twice_what_it_is_worth_and_that_it_is_his_and_the_row_is_the_second():
    r = rec(600)
    for k in ("h_score", "h_clock", "h_rows", "h_number", "h_meter", "h_note", "h_paid", "h_paid_b", "h_out", "h_keyline", "a_line", "a_meter", "a_note", "a_keyline"):
        r.c[k] = np.zeros(600)
    r.c["h_score"][:] = 1
    r.c["h_paid"][240:300] = 1
    r.meta = {"hud_size": [1920, 1080]}
    r.ev = [{"e": "land", "t": 2.0}, {"e": "hud_worth", "t": 2.05, "value": 900}, {"e": "score", "k": "bank", "t": 4.0, "value": 900}, {"e": "hud_worth", "t": 4.1, "value": -1}]
    B = O.Bag()
    O.screen(r, B)
    assert B["hud.touchdown_to_landed_score"] == [pytest.approx(2.0, abs=0.02)]       # theirs is the sum that has been landed: ours is when it is his
    assert B["_worth"] == [pytest.approx(0.05)]                                        # what it is worth, before it is: told in the note
