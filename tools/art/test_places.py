"""Test of places.py.  .venv/bin/python tools/art/test_places.py"""
import json
import os
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import places


class Places(unittest.TestCase):
    def test_a_shader_that_does_not_compile_is_said(self):
        log = "DRIVE listening\nSHADER ERROR: Redefinition of 'grain'.\n   at: (shader)\nfine"
        self.assertEqual(places.broken(log), ["SHADER ERROR: Redefinition of 'grain'."])
        self.assertEqual(places.broken("DRIVE listening\nfine"), [])

    def test_in_the_order_they_come(self):
        v = [{"tape": "b", "t": 2.0, "name": "z"}, {"tape": "a", "t": 3.0, "name": "y"}, {"tape": "b", "t": 1.0, "name": "x"}]
        self.assertEqual(places.plan(v), {"a": [(180, "y")], "b": [(60, "x"), (120, "z")]})

    def test_only_some(self):
        v = [{"tape": "b", "t": 2.0, "name": "r1_pit"}, {"tape": "a", "t": 3.0, "name": "r2_rail"}]
        self.assertEqual(places.plan(v, ["pit"]), {"b": [(120, "r1_pit")]})

    def test_the_list_is_of_tapes_that_are_there_and_long_enough(self):
        v = json.load(open(os.path.join(HERE, "places.json")))
        self.assertEqual(len({q["name"] for q in v}), len(v))
        long = {t: q for t, q in places.every(1.0, sorted({q["tape"] for q in v})).items()}
        for q in v:
            self.assertLess(q["t"] * 60, long[q["tape"]][-1][0] + 90, q["name"])

    def test_every(self):
        q = places.every(2.0, ["run_01"])["run_01"]
        self.assertEqual(q[0], (60, "run_01_001.0"))
        self.assertEqual(q[1][0] - q[0][0], 120)


if __name__ == "__main__":
    unittest.main()
