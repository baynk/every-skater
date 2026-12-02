#!/usr/bin/env python3
"""Tests of what ten_runs.py thinks (nothing is started): python3 tools/director/test_ten_runs.py"""
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ten_runs as t


def tape(*ticks):
    return bytes(b for k in ticks for b in k)


class Presses(unittest.TestCase):
    def test_only_what_changes_is_sent(self):
        p, lost = t.presses(tape((128, 128, 0), (128, 128, 0), (178, 128, 1), (178, 128, 1), (128, 128, 0), (128, 128, 0)), 1)
        self.assertEqual(lost, 0)
        self.assertEqual([len(q) for q in p], [0, 0, 2, 0, 2, 0])
        self.assertEqual(p[2], [["lx", 0.35 + 0.65 * 0.5], ["pop", 1.0]])
        self.assertEqual(p[4], [["lx", 0.0], ["pop", 0.0]])

    def test_up_on_a_stick_is_minus(self):
        p, _ = t.presses(tape((128, 228, 0)), 1)
        self.assertEqual(p[0], [["ly", -1.0]])

    def test_every_button_has_its_part(self):
        for b, name in enumerate(["pop", "flip", "grab", "lock", "turn_l", "turn_r", "push"]):
            p, _ = t.presses(tape((128, 128, 1 << b)), 1)
            self.assertEqual(p[0], [[name, 1.0]])

    def test_two_ticks_a_picture(self):
        p, lost = t.presses(tape((128, 128, 0), (128, 128, 0), (178, 128, 0), (178, 128, 0)), 2)
        self.assertEqual((len(p), lost), (2, 0))
        # what changes between two pictures cannot be pressed at that many pictures
        p, lost = t.presses(tape((128, 128, 0), (178, 128, 0), (178, 128, 0), (178, 128, 0)), 2)
        self.assertEqual(lost, 1)


class Differ(unittest.TestCase):
    A = [("Kickflip", "Rail"), ("50-50", "Ledge"), ("Air", "Wall"), ("Manual", "Pad")]

    def run_(self, pairs, path):
        return {"tricks": [{"name": n, "what": o, "t0": i, "t1": i + 1, "full": 100} for i, (n, o) in enumerate(pairs)], "path": path}

    def test_the_same_run(self):
        a = self.run_(self.A, [[0, 0, 0, 0], [1, 9, 0, 0]])
        d = t.differ(a, a)
        self.assertEqual((d["obstacles"], d["order"], d["tricks"], d["way"]), (1.0, 1.0, 1.0, 1.0))

    def test_nothing_in_common(self):
        a = self.run_(self.A, [[0, 0, 0, 0], [1, 9, 0, 0]])
        b = self.run_([("Kickflip", "Bench"), ("Air", "Pool")], [[0, 50, 0, 0], [1, 59, 0, 0]])
        d = t.differ(a, b)
        self.assertEqual((d["obstacles"], d["order"], d["tricks"], d["way"]), (0.0, 0.0, 0.0, 0.0))

    def test_the_same_things_the_other_way_round(self):
        a = self.run_(self.A, [[0, 0, 0, 0]])
        b = self.run_(self.A[::-1], [[0, 0, 0, 0]])
        d = t.differ(a, b)
        self.assertEqual((d["obstacles"], d["order"]), (1.0, 0.25))

    def test_plain_ground_is_no_obstacle(self):
        a = self.run_([("Kickflip", ""), ("50-50", "Ledge")], [])
        b = self.run_([("Kickflip", ""), ("Air", "Wall")], [])
        self.assertEqual(t.differ(a, b)["obstacles"], 0.0)

    def test_the_stance_is_not_another_trick(self):
        a = self.run_([("Switch Frontside 50-50", "Ledge")], [])
        b = self.run_([("Backside 50-50", "Ledge")], [])
        self.assertEqual(t.differ(a, b)["tricks"], 1.0)


class Names(unittest.TestCase):
    def test_to_fakie_is_the_same_trick(self):
        self.assertEqual(t.plain("Switch Melon to Fakie"), "Melon")
        self.assertEqual(t.plain("Rock to Fakie"), "Rock to Fakie")
        self.assertEqual(t.plain("Wallride to Fakie"), "Wallride to Fakie")


class Order(unittest.TestCase):
    """Whoever has never been on an edge begins half a metre beside the first start (main.gd, NEARER): so the first run of a sitting is one from another start."""
    def test_not_first_from_headworks(self):
        r = ["a", "b", "c"]
        self.assertEqual(t.order(r, ["Headworks", "Crest", "The Wave"]), ["b", "a", "c"])
        self.assertEqual(t.order(r, ["Crest", "Headworks", "Headworks"]), r)
        self.assertEqual(t.order(r[:1], ["Headworks"]), ["a"])

    def test_a_first_run_of_nothing_only_when_all_are_from_headworks(self):
        self.assertTrue(t.needs_warm("Headworks", first=True))
        self.assertFalse(t.needs_warm("Crest", first=True))
        self.assertFalse(t.needs_warm("Headworks", first=False))
        self.assertIn("on purpose", t.NEWCOMER)

    def test_a_stick_in_the_first_picture_is_told(self):
        self.assertEqual(t.first_hand([["pop", 1.0]]), 0.0)
        self.assertEqual(t.first_hand([["lx", -0.8], ["pop", 1.0]]), -0.8)
        self.assertEqual(t.first_hand([]), 0.0)


class Log(unittest.TestCase):
    def test_what_the_game_says(self):
        e, w = t.said("Godot Engine v4\nMetal 4.0\nERROR: bad thing\n   at: x (y.cpp:1)\nSCRIPT ERROR: worse\n   at: f (res://a.gd:3)\nWARNING: hm\n   at: z\nUSER ERROR: no such\n")
        self.assertEqual(e, ["ERROR: bad thing", "SCRIPT ERROR: worse", "USER ERROR: no such"])
        self.assertEqual(w, ["WARNING: hm"])


class Aids(unittest.TestCase):
    def test_what_is_switched_off_before_a_run(self):
        self.assertEqual(t.aids_off("on"), [])
        g = t.aids_off("nogrind")
        self.assertEqual(g[0], ("set_indexed", ["settings:grindhelp", "Off"]))
        self.assertEqual(g[1], ("_pushes", []))
        n = t.aids_off("none")
        self.assertIn(("set_indexed", ["session:late_flick", False]), n)
        self.assertEqual(n[:2], g)

    def test_what_it_is_called_is_told(self):
        self.assertIn("as the options page", t.AIDS["nogrind"])
        self.assertIn("no player can", t.AIDS["none"])


class Pressed(unittest.TestCase):
    def test_what_is_pressed_is_the_pressed_of_the_file_or_the_tape(self):
        import base64
        tape = bytes([1, 2, 3, 4, 5, 6])
        pressed = bytes([1, 2, 3, 4, 5, 7])
        d = {"tape": base64.b64encode(tape).decode(), "pressed": base64.b64encode(pressed).decode()}
        self.assertEqual(t.to_press(d), pressed)
        self.assertEqual(t.to_press({"tape": d["tape"]}), tape)

    def test_it_is_told_when_a_file_wants_the_help_and_it_is_off(self):
        self.assertTrue(t.needs_aids({"pressed": "x"}))
        self.assertFalse(t.needs_aids({"tape": "x"}))


class Begun(unittest.TestCase):
    """How the game is begun: headless, drawn without a window, or the exported app in a window of its own."""

    def app(self):
        import tempfile
        d = os.path.join(tempfile.mkdtemp(), "T.app")
        os.makedirs(os.path.join(d, "Contents", "MacOS"))
        open(os.path.join(d, "Contents", "MacOS", "Tailrace"), "w").close()
        return d

    def test_headless(self):
        a = self.app()
        self.assertEqual(t.begun(a, "", "headless", False), [os.path.join(a, "Contents", "MacOS", "Tailrace"), "--headless"])
        self.assertEqual(t.begun("", "/g", "headless", False), ["godot", "--headless", "--path", "/g"])

    def test_the_app_in_a_window_is_its_own_program_and_is_drawn(self):
        a = self.app()
        c = t.begun(a, "", "window", True)
        self.assertEqual(c[0], os.path.join(a, "Contents", "MacOS", "Tailrace"))
        self.assertNotIn("--headless", c)
        self.assertNotIn("--embedded", c)
        self.assertIn("--windowed", c)
        self.assertNotIn("Dummy", c)

    def test_without_leave_nothing_comes_out_of_the_speakers(self):
        c = t.begun(self.app(), "", "window", False)
        self.assertEqual(c[c.index("--audio-driver") + 1], "Dummy")

    def test_a_copy_of_the_game_has_no_window(self):
        with self.assertRaises(SystemExit):
            t.begun("", "/g", "window", False)


class Keys(unittest.TestCase):
    """A run that was searched with hands on keys is pressed with keys (file: "hands": "keys")."""

    def test_only_what_changes_is_sent(self):
        p, lost = t.key_presses(tape((128, 128, 0), (228, 128, 1), (228, 128, 1), (128, 28, 64)), 1)
        self.assertEqual(lost, 0)
        self.assertEqual(p, [[], [("d", True), ("space", True)], [], [("d", False), ("space", False), ("s", True), ("shift", True)]])

    def test_the_keys_are_those_of_the_game(self):
        for k, name in (((28, 128, 0), "a"), ((228, 128, 0), "d"), ((128, 228, 0), "w"), ((128, 28, 0), "s")):
            self.assertEqual(t.key_presses(tape(k), 1)[0], [[(name, True)]])
        for b, name in enumerate(["space", "j", "k", "l", "q", "e", "shift"]):
            self.assertEqual(t.key_presses(tape((128, 128, 1 << b)), 1)[0], [[(name, True)]])

    def test_what_is_let_go_comes_first(self):
        # (from left to right in one picture: never both down at the end, and never in between)
        p, _ = t.key_presses(tape((28, 128, 0), (228, 128, 0)), 1)
        self.assertEqual(p[1], [("a", False), ("d", True)])

    def test_two_ticks_a_picture(self):
        _, lost = t.key_presses(tape((128, 128, 0), (228, 128, 0), (228, 128, 0), (228, 128, 0)), 2)
        self.assertEqual(lost, 1)

    def test_a_stick_between_is_no_key(self):
        with self.assertRaises(ValueError):
            t.key_presses(tape((178, 128, 0)), 1)

    def test_which_files_are_pressed_with_keys(self):
        self.assertTrue(t.on_keys({"hands": "keys", "pressed": "x"}))
        self.assertFalse(t.on_keys({"pressed": "x"}))

    def test_how_hands_on_keys_are_counted(self):
        a = tape(*([(128, 128, 0)] * 10 + [(228, 128, 0)] * 8 + [(128, 128, 1)] * 12 + [(128, 128, 0)] * 10))
        n = t.key_counts(a)
        self.assertEqual((n["presses"], n["shortest_ticks"], n["most_in_a_second"]), (2, 8, 2))
        self.assertEqual(n["by_key"], {"d": 1, "space": 1})


class Kept(unittest.TestCase):
    A = bytes([128, 128, 0] * 3 + [40, 128, 64])
    QUIET = bytes([128, 128, 0])

    def test_the_same_and_then_nothing(self):
        self.assertTrue(t.same_tape(self.A, self.A, 2))
        self.assertTrue(t.same_tape(self.A + self.QUIET * 5, self.A, 2))

    def test_another_tick_or_too_short(self):
        self.assertFalse(t.same_tape(bytes([128, 128, 1]) + self.A[3:], self.A, 2))
        self.assertFalse(t.same_tape(self.A[:-3], self.A, 2))

    def test_a_tape_that_ends_within_a_picture_holds_its_last_hand_to_the_end_of_it(self):
        a = self.A + bytes([40, 128, 64])
        self.assertTrue(t.same_tape(a + bytes([40, 128, 64]) + self.QUIET * 4, a, 2))
        self.assertTrue(t.same_tape(a + self.QUIET * 4, a, 2))
        # (not longer than the picture, and not another hand)
        self.assertFalse(t.same_tape(a + bytes([40, 128, 64]) * 2, a, 2))
        self.assertFalse(t.same_tape(a + bytes([40, 128, 65]) + self.QUIET * 4, a, 2))
        # (a tape that ends with the picture has nothing to hold)
        self.assertFalse(t.same_tape(self.A + bytes([40, 128, 64]), self.A, 2))


class Verdict(unittest.TestCase):
    GOOD = {"reached": ["title", "howto", "run", "result"], "kept_same": True, "total": 1000, "said": 1000, "seconds": 120.0, "errors": [], "code": 0, "falls": 0, "off": 0.0004,
            "guard": {"broke": [], "falls": 0, "over": True, "total": 1000}}

    def bad(self, **k):
        r = dict(self.GOOD)
        r.update(k)
        return t.wrong(r)

    def test_a_good_one(self):
        self.assertEqual(t.wrong(dict(self.GOOD)), [])

    def test_every_thing_that_can_be_wrong(self):
        self.assertTrue(self.bad(reached=["title", "howto", "run"]))
        self.assertTrue(self.bad(kept_same=False))
        self.assertTrue(self.bad(total=999))
        self.assertTrue(self.bad(seconds=90.0))
        self.assertTrue(self.bad(errors=["ERROR: x"]))
        self.assertTrue(self.bad(code=1))
        self.assertTrue(self.bad(off=0.2))
        self.assertTrue(self.bad(guard={"broke": [{"check": "went through"}], "falls": 0, "over": True, "total": 1000}))
        self.assertTrue(self.bad(guard={"broke": [], "falls": 1, "over": True, "total": 1000}))
        self.assertTrue(self.bad(guard={"broke": [], "falls": 0, "over": False, "total": 1000}))
        self.assertTrue(self.bad(guard=None))


if __name__ == "__main__":
    unittest.main()
