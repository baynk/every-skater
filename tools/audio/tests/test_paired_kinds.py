"""Tests for tools/audio/paired_kinds.py. Run:
  .venv/bin/python -I tools/audio/tests/test_paired_kinds.py"""
import sys, unittest
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import paired_kinds as pk


class Pairs(unittest.TestCase):
    def test_only_moments_that_both_runs_have(self):
        a = [{"e": "pop", "frame": 120}, {"e": "push", "frame": 260}, {"e": "bail", "frame": 600}]
        b = [{"e": "pop", "frame": 120}, {"e": "push", "frame": 264}, {"e": "bail", "frame": 600}]
        got = pk.both(a, b, 20.0)
        self.assertEqual(sorted(got), [("fall", 10.5), ("pop", 2.0)])

    def test_kinds_and_how_many_of_each(self):
        ev = [{"e": "pop", "frame": 120 + 60 * i} for i in range(8)]
        self.assertEqual(len(pk.some(pk.both(ev, ev, 20.0), 3)), 3)


if __name__ == "__main__":
    unittest.main()
