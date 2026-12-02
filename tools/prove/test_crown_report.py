#!/usr/bin/env python3
"""crown_report.py on made-up rows.   python3 tools/prove/test_crown_report.py"""
import json
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import crown_report  # noqa: E402


def put(d, name, rows):
    with open(os.path.join(d, name), "w") as f:
        for r in rows:
            f.write(json.dumps(r) + "\n")


class T(unittest.TestCase):
    def setUp(self):
        self.t = tempfile.TemporaryDirectory()
        self.d = self.t.name

    def tearDown(self):
        self.t.cleanup()

    def rows(self, on=0):
        near = {"tree": 0, "g": {"p": [1.0, 5.0, 2.0], "n": [0, 1, 0], "dir": 0, "speed": 8.0, "moves": []}, "tape": ""}
        put(self.d, "climb_search_a_b_v1_0of1.jsonl", [
            {"tree": 0, "round": 0, "tries": 1200, "ticks": 12000, "secs": 60.0, "best": 1.4, "high": 6.0, "nearest": near, "on": [], "touched": {"board": 3, "hips": 5, "head": 40}, "through": 1, "through_at": [[30, near]], "hist": {"under 2 m": 4}, "above": 0},
            {"tree": 0, "round": 1, "tries": 1200, "ticks": 24000, "secs": 60.0, "best": 0.9, "high": 6.5, "nearest": near, "on": [near] * on, "touched": {"board": 1, "hips": 0, "head": 10}, "through": 0, "through_at": [], "hist": {"under 1 m": 4}, "above": 2},
            {"tree": 1, "round": 0, "tries": 1200, "ticks": 12000, "secs": 60.0, "best": 2.4, "high": 5.4, "nearest": near, "on": [], "touched": {"board": 0, "hips": 0, "head": 0}, "through": 0, "through_at": [], "hist": {"further": 4}, "above": 0}])
        put(self.d, "climb_wild_a_b_v1_0of1.jsonl", [{"run": 0, "tree": 0, "d": 1.1, "on": False, "head": True, "hips": False, "board": False, "crossed": 0, "guard": [], "above": 0, "ticks": 2400}, {"run": 1, "tree": 1, "d": 3.0, "on": False, "head": False, "hips": False, "board": False, "crossed": 0, "guard": [], "above": 0, "ticks": 2400}])
        put(self.d, "climb_tapes_a_b_v1_0of1.jsonl", [{"what": "tapes 0", "ticks": 432000, "above": 3, "tapes": 10, "trees": [{"d": 1.9, "at": [1, 2, 3, "AIR"], "above": 3}, {"d": 2.7, "at": [1, 2, 3, "RIDE"], "above": 0}]}])

    def test_each_tree_is_told(self):
        self.rows()
        r = crown_report.read(self.d)
        a, b = r["trees"][0], r["trees"][1]
        self.assertEqual((a["tries"], a["nearest"], a["touched"]["head"], a["on"], a["through"]), (2400, 0.9, 50, 0, 1))
        self.assertEqual((a["wild"], a["wild_nearest"], a["wild_touched"], a["tapes_nearest"], a["tapes_above"]), (1, 1.1, 1, 1.9, 3))
        self.assertEqual((b["nearest"], b["wild_nearest"], b["tapes_nearest"]), (2.4, 3.0, 2.7))
        t = "\n".join(crown_report.text(r))
        self.assertIn("no way was found", t)
        self.assertNotIn("nobody can", t)
        self.assertIn("0.90", t)
        self.assertIn("1.0 h of tapes", t)

    def test_somebody_got_on_it(self):
        self.rows(on=2)
        t = "\n".join(crown_report.text(crown_report.read(self.d)))
        self.assertIn("A WAY WAS FOUND", t)

    def test_the_ways_are_written_as_hands(self):
        self.rows(on=2)
        f = os.path.join(self.d, "ways.json")
        crown_report.main(["--ways", f, self.d])
        self.assertEqual(len(json.load(open(f))), 2)

    def test_the_falls_out_of_the_crowns_are_told(self):
        f = lambda i, **k: dict({"fall": i, "tree": i % 2, "looked": 350, "close": 900, "in_thick_wood": {}, "longer_than_a_tick": {}, "went_through": [], "errors": 0}, **k)
        put(self.d, "crownfalls_a_b_v1_0of1.jsonl", [f(0), f(1, in_thick_wood={"head2": 1}), f(2, in_thick_wood={"board": 4}, longer_than_a_tick={"board": [4, [1, 2, 3, 0.2, 60]]}),
            f(3, went_through=["body: went through hips plaza/Headworks plaza moved 7.9 after 0.0 at (1, 2, 3)"]), f(4, went_through=["body: went through chest plaza/Tree moved 0.07 after 0.2 at (1, 2, 3)"]), f(5, close=0)])
        r = crown_report.falls(self.d)
        self.assertEqual((r["falls"], r["near"], r["parts_a_tick"], r["longer"]), (6, 5, 2, {"board": 1}))
        # (a picture that is metres away from the one before it is no way through anything: it is told by itself)
        self.assertEqual((r["through"], r["jumped"]), (1, 1))
        t = "\n".join(crown_report.falls_text(r))
        self.assertIn("board 1", t)
        self.assertIn("6 falls", t)

    def test_the_grid_of_what_anybody_had_is_written(self):
        put(self.d, "reach_a_b_v1_0of1.jsonl", [{"secs": 10.0, "cells": [[0, 0, 4.0], [1, 0, 5.5]]}, {"secs": 10.0, "cells": [[0, 0, 4.5]]}])
        put(self.d, "reach_wild_a_b_v1_0of1.jsonl", [{"secs": 10.0, "cells": [[0, 0, 40.0]]}])
        f = os.path.join(self.d, "grid.json")
        crown_report.main(["--grid", f, self.d])
        self.assertEqual(sorted(json.load(open(f))), [[0, 0, 4.5], [1, 0, 5.5]])


if __name__ == "__main__":
    unittest.main()
