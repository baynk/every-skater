#!/usr/bin/env python3
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import final as f
import one_search as s


class Final(unittest.TestCase):
    def test_every_route_every_seed_in_one_of_the_lines(self):
        t = f.tasks("/o", "/s", "/r.json", ["a", "b", "c"], seeds=2, lines=2, pieces=2, ticks=100, book="/b", cache="/c")
        self.assertEqual(len(t), 2)
        names = [n for line in t for n, _, _ in line]
        self.assertEqual(len(names), len(set(names)))
        self.assertEqual(len(names), 3 * 2 + 3)
        # (a route stays in its line: what makes it better comes after its searches)
        for line in t:
            for r in "abc":
                mine = [n for n, _, _ in sorted(line) if n.split("_", 1)[1].startswith(r + "_") or n.endswith("_" + r)]
                if mine:
                    self.assertTrue(mine[-1].startswith("5"))
        cmd = [c for line in t for n, _, c in line if n == "1_b_s1"][0]
        self.assertIn("one_search.py /o b 1 {left}", cmd)
        self.assertIn("--ticks 100", cmd)
        self.assertIn("--book /b", cmd)

    def test_the_help_in_the_search_is_asked_for_in_every_command(self):
        t = f.tasks("/o", "/s", "/r.json", ["a"], 1, 1, 1, 100, "/b", "/c", aids=True)
        self.assertTrue(all(c.startswith("env FIND_AIDS=on python3") for line in t for _, _, c in line))
        t = f.tasks("/o", "/s", "/r.json", ["a"], 1, 1, 1, 100, "/b", "/c")
        self.assertFalse(any("FIND_AIDS" in c for line in t for _, _, c in line))

    def test_the_seeds_come_before_the_next_seeds(self):
        t = f.tasks("/o", "/s", "/r.json", ["a", "b", "c", "d"], seeds=3, lines=1, pieces=1, ticks=1, book="", cache="/c")
        order = [n for n, _, _ in sorted(t[0])]
        self.assertEqual([n[0] for n in order], ["1"] * 4 + ["2"] * 4 + ["3"] * 4 + ["5"] * 4)

    def test_one_search(self):
        a = s.options(["/o", "r", "2", "500", "--snap", "/s", "--cache", "/c"])
        out, cmd = s.m.command(a, "r", "s2", "/o/best", "")
        c = " ".join(cmd)
        self.assertEqual(out, "/o/r/s2")
        self.assertIn("--seed 2 --ticks 12000000 --polish 0 --unlike /o/best", c)
        self.assertIn("--piece 500", c)
        self.assertIn("timeout 510", c)

    def test_written(self):
        d = tempfile.mkdtemp()
        f.write(d, f.tasks(d, "/s", "/r.json", ["a"], seeds=1, lines=1, pieces=1, ticks=1, book="", cache="/c"))
        self.assertEqual(sorted(os.listdir(os.path.join(d, "line0"))), ["1_a_s1.json", "5_a.json"])


if __name__ == "__main__":
    unittest.main()
