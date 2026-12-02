#!/usr/bin/env python3
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import moments_list as m


class List(unittest.TestCase):
    D = {"seconds": 16, "total": 1000, "falls": 0, "tricks": [{"name": "Kickflip", "what": "Pad", "t0": 1.2, "t1": 2.4, "full": 200, "kind": "air", "pts": 1, "on": 1}, {"name": "Manual", "what": "", "t0": 3.0, "t1": 3.4, "full": 60, "kind": "manual", "pts": 1, "on": 0}],
         "airs": [[2.4, 1.2, 1.5, 0.2, 2, 3.0, True, 4.0, 0.6]], "grinds": [], "path": [[k / 10.0, k * 0.5, 0.0, 0.0, 0] for k in range(100)], "districts": [["Plaza", 0.0], ["Hall", 2.5]], "at": {"name": "x"}}

    def test_second_by_second(self):
        s = m.seconds(self.D, 1.0, 3)
        self.assertEqual(len(s), 3)
        self.assertIn("Kickflip", s[0])
        self.assertIn("1.5 m", s[0])
        self.assertIn("Kickflip (goes on)", s[1])
        self.assertIn("Manual", s[2])
        self.assertIn("Hall", s[1])

    def test_rolling_is_said(self):
        s = m.seconds(self.D, 4.0, 1)
        self.assertIn("rolls", s[0])
        self.assertIn("5.0 m/s", s[0])

    def test_seconds_with_nothing(self):
        self.assertEqual(m.nothing(self.D, 1.0, 5.0), [4.0, 5.0])


if __name__ == "__main__":
    unittest.main()
