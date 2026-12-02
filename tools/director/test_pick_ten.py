#!/usr/bin/env python3
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pick_ten as p


def run(name, value, things, route=None):
    return {"file": name, "value": value, "route": route or name, "d": {"tricks": [{"name": "Trick %s %d" % (name, i), "what": o, "t0": i, "t1": i + 1, "full": 100} for i, o in enumerate(things)], "path": [[0, ord(name[0]) * 20, 0, 0]]}}


class Pick(unittest.TestCase):
    def test_the_best_that_differ(self):
        a = run("a", 100, ["A", "B", "C", "D"])
        b = run("b", 99, ["A", "B", "C", "E"])            # too much like a
        c = run("c", 50, ["F", "G", "H"])
        d = run("d", 40, ["I", "J", "K"])
        got, why = p.pick([a, b, c, d], 3)
        self.assertEqual([q["file"] for q in got], ["a", "c", "d"])

    def test_two_of_one_route_never(self):
        a = run("a", 100, ["A"], "r")
        b = run("b", 90, ["B"], "r")
        c = run("c", 10, ["C"], "s")
        got, _ = p.pick([a, b, c], 2)
        self.assertEqual([q["file"] for q in got], ["a", "c"])

    def test_a_worse_one_where_the_best_would_leave_too_few(self):
        a = run("a", 100, ["A", "B", "C", "D", "E", "F"])
        b = run("b", 60, ["A", "B", "C", "D", "X", "Y"])
        c = run("c", 60, ["E", "F", "D", "C", "V", "W"])      # (like a, not like b)
        d = run("d", 50, ["Q"])
        got, _ = p.pick([a, b, c, d], 3)
        self.assertEqual(sorted(q["file"] for q in got), ["b", "c", "d"])

    def test_not_enough(self):
        got, why = p.pick([run("a", 1, ["A"]), run("b", 1, ["A"])], 2)
        self.assertEqual(len(got), 1)
        self.assertIn("a", why)


if __name__ == "__main__":
    unittest.main()
