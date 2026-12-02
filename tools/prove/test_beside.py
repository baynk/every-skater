#!/usr/bin/env python3
"""beside.py: the same set of lines played twice."""
import json, os, sys, tempfile, unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import beside


def row(i, sight, clock, n=20, still=1, **more):
    r = {"i": i, "key": "k%d" % i, "again": "by tape", "still": {"sight": still, "steered": still}, "line_sight": [sight, n], "line_steered": [clock, n], "first_sight": [[0, "RIDE", "x", 5, 0, 0, ""]] * (n - sight),
         "first_steered": [], "names": ["Ollie"], "kinds": ["air"], "breaks": {}, "tricks_sight": [1, 2]}
    r.update(more)
    return r


def put(d, name, rows):
    with open(os.path.join(d, name), "w") as f:
        for r in rows:
            f.write(json.dumps(r) + "\n")


class Beside(unittest.TestCase):
    def setUp(self):
        self.t = tempfile.TemporaryDirectory()
        self.a, self.b = os.path.join(self.t.name, "a"), os.path.join(self.t.name, "b")
        os.makedirs(self.a)
        os.makedirs(self.b)

    def tearDown(self):
        self.t.cleanup()

    def test_the_lines_both_have_are_counted_each_way(self):
        put(self.a, "jitter_l_s_v11_0of2.jsonl", [row(0, 8, 4), row(1, 15, 2), row(2, 20, 20)])
        put(self.a, "jitter_l_s_v11_1of2.jsonl", [row(3, 1, 1), row(9, 20, 20)])
        put(self.b, "jitter_l_s_v22_0of1.jsonl", [row(0, 12, 4, help={"md5": "x", "gave": 30}), row(1, 5, 12, help={"md5": "x", "gave": 0}), row(2, 20, 20, help={"md5": "x", "gave": 4}), row(3, 1, 1, still=0, help={"md5": "x", "gave": 4})])
        r = beside.compare(beside.read(self.a), beside.read(self.b))
        self.assertEqual(r["lines"], 4)                                   # (k9 is in one only)
        s, c = r["by place"], r["by the clock"]
        self.assertEqual((s["plays"], s["n"]), ([44, 38], 80))
        self.assertEqual(s["mostly"], [2, 2])                             # (11 of 20 and more; 8>12 gained, 15>5 lost)
        self.assertEqual((s["gained"], s["lost"], s["better"], s["worse"], s["same"]), (["k0"], ["k1"], 1, 1, 2))
        self.assertEqual((c["plays"], c["mostly"], c["gained"]), ([27, 37], [1, 2], ["k1"]))
        self.assertEqual(r["unmoved"], [4, 3])
        self.assertEqual(r["gave"], {"lines": 3, "ticks": 38})
        t = "\n".join(beside.text(r))
        self.assertIn("44 of 80 (55%)", t)
        self.assertIn("38 of 80 (48%)", t)

    def test_the_same_numbers_are_said_to_be_the_same(self):
        put(self.a, "jitter_l_s_v11_0of1.jsonl", [row(0, 8, 4), row(1, 15, 2)])
        put(self.b, "jitter_l_s_v22_0of1.jsonl", [row(0, 8, 4, windows={"x": 1}), row(1, 15, 2)])
        self.assertEqual(beside.differences(beside.read(self.a), beside.read(self.b)), [])
        put(self.b, "jitter_l_s_v22_0of1.jsonl", [row(0, 8, 4), row(1, 15, 2, breaks={"fell": 1})])
        self.assertEqual(beside.differences(beside.read(self.a), beside.read(self.b)), ["k1: breaks"])
        put(self.b, "jitter_l_s_v22_0of1.jsonl", [row(0, 8, 4)])
        self.assertEqual(beside.differences(beside.read(self.a), beside.read(self.b)), [])
        self.assertEqual(beside.differences(beside.read(self.b), {}), ["no line in both"])

    def test_the_newest_version_of_the_programs_counts(self):
        put(self.a, "jitter_l_s_v11_0of1.jsonl", [row(0, 8, 4)])
        put(self.a, "jitter_l_s_v33_0of1.jsonl", [row(0, 9, 4)])
        os.utime(os.path.join(self.a, "jitter_l_s_v11_0of1.jsonl"), (10, 10))
        self.assertEqual(beside.read(self.a)["k0"]["line_sight"], [9, 20])

    def test_a_dropped_line_counts_as_not_landed(self):
        put(self.a, "jitter_l_s_v11_0of1.jsonl", [row(0, 20, 20), {"i": 1, "key": "k1", "again": "", "why": "gone"}])
        put(self.b, "jitter_l_s_v22_0of1.jsonl", [row(0, 20, 20), {"i": 1, "key": "k1", "again": "", "why": "gone"}])
        r = beside.compare(beside.read(self.a), beside.read(self.b))
        self.assertEqual((r["lines"], r["by place"]["mostly"], r["by place"]["n"]), (2, [1, 1], 20))


if __name__ == "__main__":
    unittest.main()
