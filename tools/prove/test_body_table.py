#!/usr/bin/env python3
"""body_table.py: what it counts, on made-up rows."""
import json, os, sys, tempfile, unittest
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import body_table as b


def put(d, name, rs):
    with open(os.path.join(d, name), "w") as f:
        f.write("\n".join(json.dumps(r) for r in rs) + "\n")


class T(unittest.TestCase):
    def test_inside_and_quantiles(self):
        sq = [[0, 0], [10, 0], [10, 10], [0, 10]]
        self.assertTrue(b.within((5, 5), sq))
        self.assertFalse(b.within((11, 5), sq))
        self.assertEqual(b.quantile({6: 5, 20: 4, 43: 1}, 0.5), 0.6)
        self.assertEqual(b.quantile({6: 5, 20: 4, 43: 1}, 0.95), 4.3)

    def test_who_does_not_lie_there_is_told_by_where_he_was_drawn(self):
        d = tempfile.mkdtemp()
        falls = {"n": 3, "by_himself": 1, "pop": 1, "waited": 0, "cut": 1, "far": 1, "far_by": {"in the water": 1}, "longest": 4.0, "off": {"0": 2}, "tenths": {"6": 1, "20": 1}}
        ev = [{"check": "got up: does not lie there", "drawn": [5, 1.5, 5], "lies": [5, 1.0, 5], "hit": "x/Planter"}, {"check": "got up: does not lie there", "drawn": [5, -3, 14], "lies": [5, 1, 10], "hit": "x/Parapet"},
              {"check": "went through: 1.6 m"}, {"check": "went through: hips"}]
        put(d, "session_aa_bb_v1_0of1.jsonl", [{"run": 0, "pictures": 100, "errors": 0, "falls": falls, "events": ev}])
        put(d, "surf_aa_bb_v1_0of1.jsonl", [{"chunk": 0, "runs": {"a": 4}, "faults": {"through drawn body|x|y": {"n": 2}}}, {"chunk": 1, "runs": {"a": 6}, "faults": {"through board|x|y": {"n": {"z": 3}}}}])
        put(d, "wild_aa_bb_v1_0of1.jsonl", [{"run": 0, "events": [{"check": "went through: hips"}]}])
        put(d, "stand_aa_bb_v1_0of1.jsonl", [{"stood": True, "away": False}])
        put(d, "crownfalls_aa_bb_v1_0of1.jsonl", [{"went_through": [], "in_thick_wood": {"foot": [7, 1.0]}}, {"went_through": [], "in_thick_wood": {}}])
        c = b.column(d, d, [[[0, 0], [10, 0], [10, 10], [0, 10]]])
        self.assertEqual(c["A: runs"], 10)
        self.assertEqual(c["A: through (simulated) board, legs, body, inside, below"], 3)
        self.assertEqual(c["session: falls with the body"], 3)
        self.assertEqual(c["session: went through: hips"], 1)
        self.assertEqual(c["session: got up: does not lie there"], 2)
        self.assertEqual(c["... drawn outside the place (told to lie on its border)"], 1)
        self.assertEqual(c["... drawn inside the place (told under what he lies on)"], "1: Planter (5.0, 5.0), 0.50 m over it")
        self.assertEqual(c["session: the rest (1.6 m up, told)"], "went through: 1.6 m 1")
        self.assertEqual(c["wild players: runs"], 1)
        self.assertEqual(c["standing: places, stood, got away"], "1, 1, 0")
        self.assertEqual(c["... with a part's middle in thick wood (longest, ticks)"], "1 (7)")
        self.assertEqual(c["A: as drawn (first page)"], "?")

    def test_rows_are_the_same_whatever_the_seconds(self):
        self.assertEqual(b.same([{"a": 1, "secs": 2}]), b.same([{"a": 1, "secs": 9}]))
        self.assertNotEqual(b.same([{"a": 1}]), b.same([{"a": 2}]))


if __name__ == "__main__":
    unittest.main()
