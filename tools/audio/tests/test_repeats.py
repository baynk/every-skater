"""Tests for tools/audio/repeats.py. Run: .venv/bin/python -I tools/audio/tests/test_repeats.py"""
import sys, unittest
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import repeats


class Count(unittest.TestCase):
    def test_again_within_ten_seconds(self):
        p = [{"t": t, "cat": "pop", "file": f} for t, f in ((0, "a"), (3, "b"), (9, "a"), (25, "b"), (26, "b"))]
        self.assertEqual(repeats.count(p), {"pop": [5, 2, 2, 1]})

    def test_kinds_are_counted_by_themselves(self):
        p = [{"t": 0, "cat": "pop", "file": "a"}, {"t": 1, "cat": "land", "file": "c"}, {"t": 2, "cat": "pop", "file": "b"}]
        self.assertEqual(repeats.count(p), {"pop": [2, 2, 0, 0], "land": [1, 1, 0, 0]})

    def test_one_recording_that_does_for_two_kinds_is_the_same_recording(self):
        p = [{"t": 0, "cat": "lock_metal", "file": "a"}, {"t": 1, "cat": "off_metal", "file": "a"}]
        self.assertEqual(repeats.count(p)["off_metal"], [1, 1, 1, 0])


if __name__ == "__main__":
    unittest.main()
