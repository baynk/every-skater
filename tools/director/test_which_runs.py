#!/usr/bin/env python3
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import which_runs as w

A = {"tape": "x.json", "total": 1000, "falls": 0, "stumbles": 0, "over": True, "over_at": 14399, "ticks": 14400, "end": [1.0, 0.4, 2.0], "way": "aa", "broke": [],
     "path": [[0.0, 0.0, 0.0, 0.0], [0.1, 1.0, 0.0, 0.0], [0.2, 2.0, 0.0, 0.0]],
     "tricks": [{"t0": 1.0, "t1": 2.0, "name": "Kickflip", "full": 100, "on": 3, "kind": "air", "line": 1}, {"t0": 3.0, "t1": 4.0, "name": "50-50", "full": 200, "on": 4, "kind": "grind", "line": 1}]}


def other(**k):
    d = {q: (list(v) if isinstance(v, list) else v) for q, v in A.items()}
    d.update(k)
    return d


class Compare(unittest.TestCase):
    def test_the_same(self):
        self.assertIsNone(w.compare(A, other()))

    def test_another_total_is_another_run(self):
        q = w.compare(A, other(total=900, way="bb"))
        self.assertEqual((q["points"], q["falls"]), ((1000, 900), (0, 0)))

    def test_the_same_points_and_another_way_is_another_run(self):
        q = w.compare(A, other(way="bb", path=[[0.0, 0.0, 0.0, 0.0], [0.1, 1.0, 0.0, 0.5], [0.2, 2.0, 0.0, 0.0]]))
        self.assertEqual(q["from"], 0.1)

    def test_the_same_ride_that_pays_differently(self):
        a, n = other(state="state 0 | pos 1 2 3 | score 1000 value 0"), other(total=1010, state="state 0 | pos 1 2 3 | score 1010 value 0")
        self.assertEqual(w.compare(a, n)["ride"], "same")
        # (another way, another end of it, a fall, something that broke, another trick: another ride)
        self.assertEqual(w.compare(a, other(total=1010, way="bb", state=n["state"]))["ride"], "other")
        self.assertEqual(w.compare(a, other(total=1010, state="state 0 | pos 1 2 4 | score 1010 value 0"))["ride"], "other")
        self.assertEqual(w.compare(a, other(total=1000, state="state 0 | pos 1 2 4 | score 1000 value 0"))["ride"], "other")
        self.assertEqual(w.compare(a, other(total=1010, falls=1, state=n["state"]))["ride"], "other")

    def test_what_is_another_trick(self):
        q = w.compare(A, other(total=1050, way="bb", tricks=[A["tricks"][0], {"t0": 3.0, "t1": 4.2, "name": "Smith", "full": 250, "on": 4, "kind": "grind", "line": 1}]))
        self.assertEqual(q["tricks"], (2, 2, 1))
        self.assertIn("50-50 -> Smith", q["first_trick"])

    def test_a_fall_and_a_shorter_run_are_told(self):
        q = w.compare(A, other(falls=1, over_at=13000, way="bb"))
        self.assertEqual(q["falls"], (0, 1))
        self.assertEqual(q["over_s"], (119.99, 108.33))

    def test_a_tape_that_is_not_in_the_base(self):
        self.assertEqual(w.compare(None, A)["points"], (None, 1000))


class Table(unittest.TestCase):
    def test_what_is_said(self):
        s = w.table([("x.json", None), ("y.json", {"points": (1000, 900), "falls": (0, 1), "from": 3.1, "over_s": (119.99, 100.0), "tricks": (9, 8, 2), "first_trick": "a -> b", "broke": []})])
        self.assertIn("1 of 2 is another run", s[0])
        self.assertIn("y.json", "\n".join(s))
        self.assertNotIn("x.json", "\n".join(s[1:]))

    def test_the_same_ride_with_other_points_is_no_other_run(self):
        s = w.table([("x.json", None), ("y.json", {"ride": "same", "points": (1000, 1010), "falls": (0, 0), "from": None, "over_s": (119.99, 119.99), "tricks": (9, 9, 0), "first_trick": "", "broke": []})])
        self.assertIn("0 of 2 are other runs", s[0])
        self.assertIn("1 of 2 is the same ride and pays differently", s[0])
        self.assertIn("1000 -> 1010", "\n".join(s))


if __name__ == "__main__":
    unittest.main()
