"""flashes.py counts what flashes, and only that."""
import os
import sys
import unittest

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import flashes


class Flashes(unittest.TestCase):
    def rows(self, f, secs=3):
        t = np.arange(secs * 60) / 60.0
        return np.repeat(f(t)[:, None], 144, 1)

    def test_a_steady_picture_and_one_that_only_gets_lighter(self):
        self.assertEqual(flashes.worst(self.rows(lambda t: 0 * t + 0.3)), (0.0, 0.0))
        self.assertLessEqual(flashes.worst(self.rows(lambda t: t * 0.3))[1], 0.5)

    def test_five_a_second(self):
        b, q = flashes.worst(self.rows(lambda t: 0.3 + 0.2 * np.sin(2 * np.pi * 5 * t)))
        self.assertGreaterEqual(q, 4.5)
        self.assertLessEqual(b, 5.6)

    def test_small_ones_do_not_count(self):
        self.assertEqual(flashes.worst(self.rows(lambda t: 0.3 + 0.04 * np.sin(2 * np.pi * 9 * t))), (0.0, 0.0))

    def test_in_a_corner_only(self):
        r = self.rows(lambda t: 0 * t + 0.3)
        r[:, :20] += 0.2 * np.sin(2 * np.pi * 6 * np.arange(180) / 60.0)[:, None]
        b, q = flashes.worst(r)
        self.assertGreater(b, 5.0)
        self.assertEqual(q, 0.0)


if __name__ == "__main__":
    unittest.main()
