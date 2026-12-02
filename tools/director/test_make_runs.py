#!/usr/bin/env python3
"""Tests of how make_runs.py thinks (nothing is started): python3 tools/director/test_make_runs.py"""
import json
import os
import sys
import tempfile
import types
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_runs as m


class Jobs(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp()
        self.o = m.Options(seeds=2, gain=0.5, dry=3)

    def put(self, route, part, value, falls=0, judged="j"):
        d = os.path.join(self.d, route, part)
        os.makedirs(d, exist_ok=True)
        json.dump({"outcome": {}}, open(os.path.join(d, "outcome_%s_s1.json" % route), "w"))
        if value is not None:
            json.dump({"value": value, "total": int(value * 1000), "falls": falls, "stumbles": 0, "judged_by": judged, "tape": part, "route": {"name": route}, "plan": [1], "goals_done": 3},
                      open(os.path.join(d, "%s_s1_0.json" % route), "w"))

    def state(self, *routes):
        return m.state(self.d, list(routes))

    def test_every_route_once_before_any_twice(self):
        s = self.state("a", "b")
        self.assertEqual(m.next_job(s, self.o, []), ("a", "s1"))
        self.assertEqual(m.next_job(s, self.o, [("a", "s1")]), ("b", "s1"))
        self.put("a", "s1", 10.0)
        self.put("b", "s1", 5.0)
        s = self.state("a", "b")
        self.assertEqual(m.next_job(s, self.o, []), ("a", "s2"))

    def test_then_the_best_plan_is_made_better_chunk_by_chunk(self):
        for r in "ab":
            for k in ("s1", "s2"):
                self.put(r, k, 10.0 if r == "a" else 5.0)
        s = self.state("a", "b")
        self.assertEqual(m.next_job(s, self.o, []), ("a", "p001"))
        self.assertEqual(m.next_job(s, self.o, [("a", "p001")]), ("b", "p001"))
        # (one route is made better by one process at a time)
        self.assertIsNone(m.next_job(s, self.o, [("a", "p001"), ("b", "p001")]))
        self.put("a", "p001", 12.0)
        self.assertEqual(m.next_job(self.state("a", "b"), self.o, []), ("b", "p001"))

    def test_what_is_cut_off_is_done_again(self):
        os.makedirs(os.path.join(self.d, "a", "s1"))
        self.assertEqual(m.next_job(self.state("a"), self.o, []), ("a", "s1"))

    def test_what_does_not_get_better_is_let_be(self):
        for k in ("s1", "s2"):
            self.put("a", k, 10.0)
        for k in range(1, 4):
            self.put("a", "p%03d" % k, 10.1)
        self.assertIsNone(m.next_job(self.state("a"), self.o, []))
        o = m.Options(seeds=2, gain=0.05, dry=3)
        self.put("a", "p003", 10.9)
        self.assertEqual(m.next_job(self.state("a"), o, []), ("a", "p004"))

    def test_the_best_is_the_best_that_is_whole(self):
        self.put("a", "s1", 10.0)
        self.put("a", "s2", 99.0, falls=1)
        self.put("a", "p001", 11.0)
        self.put("a", "p002", None)
        s = self.state("a")
        self.assertEqual((s["a"]["best"]["part"], s["a"]["best"]["value"]), ("p001", 11.0))

    def test_values_of_another_judge_are_not_compared(self):
        self.put("a", "s1", 50.0, judged="old")
        self.put("a", "s2", 10.0, judged="new")
        s = m.state(self.d, ["a"], judge="new")
        self.assertEqual(s["a"]["best"]["part"], "s2")


class Gate(unittest.TestCase):
    def test_one_ticket_in_the_short_lane(self):
        import types
        g = m.gate(types.SimpleNamespace(short=True), "x")
        self.assertTrue(g[1].endswith("one.py") and g.index("--") < g.index("--short"))
        self.assertFalse(any(x.endswith("one.py") for x in m.gate(types.SimpleNamespace(short=False), "x")))


class Hands(unittest.TestCase):
    """FIND_AIDS=on: with the game's help; FIND_HANDS=keys: hands on keys (the help is then on)."""

    def said(self, **env):
        a = types.SimpleNamespace(longest=110, editor=False, snap="/snap", out="/out", routes="/r.json", cache="/c", width=24, look=1, judge="new", piece=100, book="", ticks=5, short=False)
        was = {k: os.environ.pop(k, None) for k in ("FIND_AIDS", "FIND_HANDS")}
        os.environ.update(env)
        try:
            return " ".join(m.command(a, "r", "s1", "/best", "")[1])
        finally:
            for k, v in was.items():
                os.environ.pop(k, None)
                if v is not None:
                    os.environ[k] = v

    def test_what_is_started(self):
        self.assertNotIn("--aids", self.said())
        self.assertNotIn("--hands", self.said())
        self.assertIn("--aids on", self.said(FIND_AIDS="on"))
        self.assertIn("--hands keys", self.said(FIND_HANDS="keys"))


if __name__ == "__main__":
    unittest.main()
