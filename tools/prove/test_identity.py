#!/usr/bin/env python3
"""identity.py: which rows of two runs give the same numbers.   python3 tools/prove/test_identity.py"""
import json
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import identity  # noqa: E402


def put(d, name, rows):
    with open(os.path.join(d, name), "w") as f:
        for r in rows:
            f.write(json.dumps(r) + "\n")


class T(unittest.TestCase):
    def setUp(self):
        self.t = tempfile.TemporaryDirectory()
        self.a, self.b = os.path.join(self.t.name, "a"), os.path.join(self.t.name, "b")
        os.makedirs(self.a)
        os.makedirs(self.b)

    def tearDown(self):
        self.t.cleanup()

    def test_numbers_are_compared_not_seconds_and_not_examples(self):
        f = lambda n, e: {"hang|x|A": {"check": "hang", "object": "x", "state": "A", "n": n, "kinds": {}, "examples": e}}
        put(self.a, "surf_l_s1_v1_0of1.jsonl", [{"chunk": 0, "secs": 1.0, "runs": {"air": 5}, "faults": f(2, [1])}, {"chunk": 1, "secs": 1.0, "runs": {"air": 5}, "faults": {}}, {"chunk": 2, "runs": {"air": 9}, "faults": {}}])
        put(self.b, "surf_l_s2_v2_0of2.jsonl", [{"chunk": 0, "secs": 9.0, "runs": {"air": 5}, "faults": f(2, [1, 2, 3]), "sim": "s2"}])
        put(self.b, "surf_l_s2_v2_1of2.jsonl", [{"chunk": 1, "secs": 1.0, "runs": {"air": 6}, "faults": {}}])
        put(self.a, "wild_l_s1_v1_0of1.jsonl", [{"run": 4, "ms": 3, "ticks": 100, "events": []}])
        put(self.b, "wild_l_s2_v1_0of1.jsonl", [{"run": 4, "ms": 8, "ticks": 100, "events": []}])
        r = identity.compare(self.a, self.b)
        self.assertEqual(r["surf"], {"both": 2, "same": 1, "other": [1]})
        self.assertEqual(r["wild"], {"both": 1, "same": 1, "other": []})
        self.assertNotIn("edges", r)
        t = "\n".join(identity.text(r, "the run before"))
        self.assertIn("1 of 2 chunks of A", t)
        self.assertIn("1 of 1 runs of the wild players", t)

    def test_the_newest_version_of_the_programs_and_every_share(self):
        put(self.a, "stand_l_s_v1_0of2.jsonl", [{"i": 0, "moved": 1.0}])
        put(self.a, "stand_l_s_v1_1of2.jsonl", [{"i": 1, "moved": 1.0}])
        put(self.b, "stand_l_s_v1_0of1.jsonl", [{"i": 0, "moved": 1.0}, {"i": 1, "moved": 2.0}])
        self.assertEqual(identity.compare(self.a, self.b)["stand"], {"both": 2, "same": 1, "other": [1]})


if __name__ == "__main__":
    unittest.main()
