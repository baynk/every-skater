#!/usr/bin/env python3
"""through.py: every run of A that went through something, one row each.   python3 tools/prove/test_through.py"""
import json
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import through  # noqa: E402


def ex(check, obj, seed, pos="(1, 15, 1)", vel="(3, 0, 4)", **fault):
    return {"fault": dict({"check": check, "object": obj, "pos": pos, "tick": 40, "state": "AIR>AIR"}, **fault), "run": {"kind": "ride", "run": "roll on", "pos": pos, "vel": vel, "seed": seed, "patch": 7, "toward": obj, "up": "(0, 1, 0)", "fwd": "(0, 0, 1)"}}


class Through(unittest.TestCase):
    def setUp(self):
        self.t = tempfile.TemporaryDirectory()
        self.d = self.t.name
        self.r = os.path.join(self.d, "reach")
        os.makedirs(self.r)
        with open(os.path.join(self.r, "reach_a_b_v1_0of1.jsonl"), "w") as f:
            f.write(json.dumps({"secs": 7200.0, "cells": [[0, 0, 9.0]]}) + "\n")

    def tearDown(self):
        self.t.cleanup()

    def put(self, name, rows):
        with open(os.path.join(self.d, name), "w") as f:
            for r in rows:
                f.write(json.dumps(r) + "\n")

    def test_one_row_for_every_run_and_check(self):
        fa = {"through board|hall/Soffit|A": {"check": "through board", "object": "hall/Soffit", "n": 1, "examples": [ex("through board", "hall/Soffit", 5)]},
              "through board|hall/Pit|A": {"check": "through board", "object": "hall/Pit", "n": 1, "examples": [ex("through board", "hall/Pit", 5)]},
              "through legs|hall/Pit|A": {"check": "through legs", "object": "hall/Pit", "n": 1, "examples": [ex("through legs", "hall/Pit", 5)]},
              "hang|hall/Pit|A": {"check": "hang", "object": "hall/Pit", "n": 1, "examples": [ex("hang", "hall/Pit", 6)]}}
        self.put("surf_a_b_v1_0of1.jsonl", [{"chunk": 3, "faults": fa, "failed": {"through board": {"air": 1}, "through legs": {"air": 1}}}])
        rows, missing = through.rows(self.d, "", [self.r], 0.5)
        self.assertEqual([(r["check"], r["seed"], r["things"]) for r in rows], [("through board", 5, ["hall/Soffit", "hall/Pit"]), ("through legs", 5, ["hall/Pit"])])
        self.assertEqual(missing, {})
        self.assertAlmostEqual(rows[0]["needs"], 15 + 25 / 19.62, places=2)
        self.assertEqual((rows[0]["most"], rows[0]["could"]), (9.0, False))
        self.assertAlmostEqual(rows[0]["short"], 15 + 25 / 19.62 - 9.0, places=2)

    def test_what_has_no_example_is_missed_by_number(self):
        fa = {"inside|fell|A": {"check": "inside", "object": "fell", "n": 3, "examples": [ex("inside", "fell", s) for s in (1, 2)]}}
        self.put("surf_a_b_v1_0of1.jsonl", [{"chunk": 50, "faults": fa, "failed": {"inside": {"air": 3}}}])
        rows, missing = through.rows(self.d, "", [self.r], 0.5)
        self.assertEqual((len(rows), missing), (2, {"inside": 1}))
        more = os.path.join(self.d, "more")
        os.makedirs(more)
        fa["inside|fell|A"]["examples"].append(ex("inside", "fell", 3))
        with open(os.path.join(more, "surf_a_b_v2_0of1.jsonl"), "w") as f:
            f.write(json.dumps({"chunk": 50, "faults": fa, "failed": {"inside": {"air": 3}}}) + "\n")
        rows, missing = through.rows(self.d, more, [self.r], 0.5)
        self.assertEqual((len(rows), missing), (3, {}))

    def test_words_of_ours_stand_beside_the_numbers(self):
        fa = {"sunk|basin/Slip|A": {"check": "sunk", "object": "basin/Slip", "n": 1, "examples": [ex("sunk", "basin/Slip", 9, "(0.5, 5, 0.5)", "(3, 0, 0)", by=0.035)]}}
        self.put("surf_a_b_v1_0of1.jsonl", [{"chunk": 49, "faults": fa, "failed": {"sunk": {"roll": 1}}}])
        rows, _ = through.rows(self.d, "", [self.r], 0.5)
        self.assertTrue(rows[0]["could"])
        t = through.table(rows, {"sunk|49|9": {"what": "a drop-in", "mend": "nothing"}}, 2.0, 0.5)
        line = [l for l in t if l.startswith("| 1 |")][0]
        for w in ("sunk", "basin/Slip", "chunk 49", "seed 9", "a drop-in", "nothing", "somebody could"):
            self.assertIn(w, line)
        self.assertIn("2.0 hours", "\n".join(t))
        # (what nobody has said anything of says so)
        self.assertIn("(not said)", "\n".join(through.table(rows, {}, 2.0, 0.5)))

    def test_before_anybody_has_skated_it_is_not_said_that_nobody_could(self):
        fa = {"below|plaza/Roof|A": {"check": "below", "object": "plaza/Roof", "n": 1, "examples": [ex("below", "plaza/Roof", 9)]}}
        self.put("surf_a_b_v1_0of1.jsonl", [{"chunk": 49, "faults": fa, "failed": {"below": {"roll": 1}}}])
        none = os.path.join(self.d, "none")
        os.makedirs(none)
        import contextlib, io
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            through.main([self.d, "--reach", none])
        self.assertIn("not judged", out.getvalue())
        self.assertNotIn("nobody could have begun 1", out.getvalue())
        self.assertNotIn("nobody was ever there", out.getvalue())
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            through.main([self.d, "--reach", self.r, "--least", "1"])
        self.assertIn("nobody could have begun 1", out.getvalue())
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            through.main([self.d, "--reach", self.r, "--least", "3"])
        self.assertIn("not judged", out.getvalue())


if __name__ == "__main__":
    unittest.main()
