#!/usr/bin/env python3
"""Faults of A that only a start by the program can have (nobody in C, D and E had the speed and height for the place they began at, 0.5 m margin) are told by name, apart from what is passed through.
python3 tools/prove/test_unreached.py"""
import json
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import unreached  # noqa: E402


def ex(check, pos, vel, n=None):
    return {"fault": {"check": check, "pos": pos, "n": n}, "run": {"kind": "air", "pos": pos, "vel": vel, "up": [0, 1, 0], "fwd": [0, 0, 1], "seed": 1, "fps": 120}}


def row(chunk, faults):
    return {"chunk": chunk, "faults": faults}


class U(unittest.TestCase):
    def setUp(self):
        self.t = tempfile.TemporaryDirectory()
        self.d = self.t.name
        self.reach = os.path.join(self.d, "r")
        os.makedirs(self.reach)
        with open(os.path.join(self.reach, "reach_a_b_v1_0of1.jsonl"), "w") as f:
            # (2 m cells: (0,0) is 0 to 2 m; the most anybody had there is good for 8.35 m)
            f.write(json.dumps({"secs": 3600.0, "cells": [[0, 0, 8.35], [0, 1, 7.0]]}) + "\n")

    def tearDown(self):
        self.t.cleanup()

    def put(self, rows):
        with open(os.path.join(self.d, "surf_a_b_v1_0of1.jsonl"), "w") as f:
            for r in rows:
                f.write(json.dumps(r) + "\n")

    def test_what_only_the_program_can_have_is_told(self):
        # (begins at 15 m on a roof: needs 15 + 2 m; nobody was good for more than 8.35)
        self.put([row(0, {"below|plaza/Gatehouse|A": {"check": "below", "object": "plaza/Gatehouse", "state": "A", "n": 1, "examples": [ex("below", [1, 15.0, 1], [2, 0, 6])]}}),
                  row(1, {"through board|plaza/Wall|A": {"check": "through board", "object": "plaza/Wall", "state": "A", "n": 1, "examples": [ex("through board", [1, 0.3, 1], [5, 0, 0])]}})])
        out = unreached.look(self.d, [self.reach], 0.5)
        self.assertEqual([(o["check"], o["object"], o["n"], o["unreached"]) for o in out], [("below", "plaza/Gatehouse", 1, True), ("through board", "plaza/Wall", 1, False)])
        self.assertAlmostEqual(out[0]["needs"], 15 + 40 / 19.62, places=1)
        self.assertEqual(out[0]["most"], 8.35)
        self.assertEqual(out[0]["runs"], [[0, 1]])          # (chunk and seed: hits are not runs)

    def test_half_a_metre_of_margin(self):
        # (good for 8.35 + 0.5 = 8.85: what needs 8.8 could have been; what needs 8.9 could not)
        for y, want in ((8.8, False), (8.9, True)):
            self.put([row(0, {"below|plaza/Roof|A": {"check": "below", "object": "plaza/Roof", "state": "A", "n": 1, "examples": [ex("below", [1, y, 1], [0, 0, 0])]}})])
            out = unreached.look(self.d, [self.reach], 0.5)
            self.assertEqual(out[0]["unreached"], want, y)

    def test_where_nobody_was_at_all_it_is_not_reached_too(self):
        self.put([row(0, {"inside|far/Thing|A": {"check": "inside", "object": "far/Thing", "state": "A", "n": 2, "examples": [ex("inside", [90, 1, 90], [1, 0, 0]), ex("inside", [91, 1, 90], [1, 0, 0])]}})])
        out = unreached.look(self.d, [self.reach], 0.5)
        self.assertTrue(out[0]["unreached"])
        self.assertIsNone(out[0]["most"])

    def test_what_is_not_kept_is_not_excused(self):
        """Two of five have examples: the other three are unknown, and count."""
        self.put([row(0, {"below|plaza/Gatehouse|A": {"check": "below", "object": "plaza/Gatehouse", "state": "A", "n": 5, "examples": [ex("below", [1, 15.0, 1], [2, 0, 6])] * 2}})])
        out = unreached.look(self.d, [self.reach], 0.5)
        self.assertFalse(out[0]["unreached"])

    def test_one_of_them_somebody_had_the_height_for_and_all_of_it_counts(self):
        self.put([row(0, {"below|plaza/Roof|A": {"check": "below", "object": "plaza/Roof", "state": "A", "n": 2, "examples": [ex("below", [1, 15.0, 1], [0, 0, 0]), ex("below", [1, 5.0, 1], [0, 0, 0])]}})])
        self.assertFalse(unreached.look(self.d, [self.reach], 0.5)[0]["unreached"])

    def test_what_the_program_gives_the_wild_players_is_not_what_anybody_had(self):
        """prove_wild.gd begins its players up to five metres over an edge and at up to 14 m/s: the height and speed of that start are the program's, as A's are. The players of the game's own session (prove_session.gd, lib/played.gd) are begun by the same code (lib/wild.gd _start): theirs are too. (C and D begin at markers and run-ups.)"""
        self.put([row(0, {"below|plaza/Gatehouse|A": {"check": "below", "object": "plaza/Gatehouse", "state": "A", "n": 1, "examples": [ex("below", [1, 15.0, 1], [2, 0, 6])]}})])
        with open(os.path.join(self.reach, "reach_wild_a_b_v1_0of1.jsonl"), "w") as f:
            f.write(json.dumps({"secs": 60.0, "cells": [[0, 0, 18.0]]}) + "\n")
        with open(os.path.join(self.reach, "reach_session_a_b_v1_0of1.jsonl"), "w") as f:
            f.write(json.dumps({"run": 1, "secs": 120.0, "cells": [[0, 0, 19.0]]}) + "\n")
        out = unreached.look(self.d, [self.reach], 0.5)
        self.assertTrue(out[0]["unreached"])
        self.assertEqual(out[0]["most"], 8.35)
        self.assertEqual(round(unreached.grid_of([self.reach])[1]), 3600)

    def test_a_chunk_run_again_with_all_its_examples(self):
        """The same chunk of the same checks on the same level, every example kept: those rows stand for the chunk's, if they count the same."""
        two = [ex("below", [1, 15.0, 1], [2, 0, 6])] * 2
        self.put([row(0, {"below|plaza/Gatehouse|A": {"check": "below", "object": "plaza/Gatehouse", "state": "A", "n": 3, "examples": two}}), row(7, {"below|plaza/Gatehouse|A": {"check": "below", "object": "plaza/Gatehouse", "state": "A", "n": 1, "examples": two[:1]}})])
        more = os.path.join(self.d, "more")
        os.makedirs(more)
        again = {"below|plaza/Gatehouse|A": {"check": "below", "object": "plaza/Gatehouse", "state": "A", "n": 3, "examples": two + two[:1]}}
        with open(os.path.join(more, "surf_a_b_v2_0of1.jsonl"), "w") as f:
            f.write(json.dumps(row(0, again)) + "\n")
        self.assertFalse(unreached.look(self.d, [self.reach], 0.5)[0]["unreached"])
        o = unreached.look(self.d, [self.reach], 0.5, more)[0]
        self.assertEqual((o["n"], o["examples"], o["unreached"]), (4, 4, True))
        # (it did not count the same: it stands for nothing)
        again["below|plaza/Gatehouse|A"]["n"] = 2
        with open(os.path.join(more, "surf_a_b_v2_0of1.jsonl"), "w") as f:
            f.write(json.dumps(row(0, again)) + "\n")
        self.assertFalse(unreached.look(self.d, [self.reach], 0.5, more)[0]["unreached"])

    def test_before_anybody_has_skated_nothing_is_excused(self):
        """Nobody had the height, because nobody has skated yet (C and D have not run): that says nothing. (At the first page of the final run this was all 16 of them, and the page said that 0 went through.)"""
        self.put([row(0, {"below|plaza/Gatehouse|A": {"check": "below", "object": "plaza/Gatehouse", "state": "A", "n": 1, "examples": [ex("below", [1, 15.0, 1], [2, 0, 6])]}})])
        none = os.path.join(self.d, "none")
        os.makedirs(none)
        self.assertFalse(unreached.look(self.d, [none], 0.5)[0]["unreached"])
        # (and a little is not enough: 100 hours are asked for where it is told to)
        self.assertTrue(unreached.look(self.d, [self.reach], 0.5, least=1.0)[0]["unreached"])
        self.assertFalse(unreached.look(self.d, [self.reach], 0.5, least=1.5)[0]["unreached"])

    def test_told_and_drawn_is_nothing_of_it(self):
        self.put([row(0, {"through drawn board|x/Y|A": {"check": "through drawn board", "object": "x/Y", "state": "A", "n": 1, "examples": [ex("through drawn board", [1, 15, 1], [0, 0, 0])]}})])
        self.assertEqual(unreached.look(self.d, [self.reach], 0.5), [])


if __name__ == "__main__":
    unittest.main()
