#!/usr/bin/env python3
"""Tests of rects.py (nothing is started): python3 tools/director/test_rects.py"""
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rects as r


def q(x, y, w, h, text="SCORE", conf=0.9, px=20, t=1.0):
    return {"t": t, "x": x, "y": y, "w": w, "h": h, "px": px, "conf": conf, "text": text}


class Rects(unittest.TestCase):
    def test_what_is_inside_is_covered(self):
        self.assertTrue(r.covered(q(2, 2, 20, 4), [[1, 1, 27, 14]]))

    def test_an_end_that_stands_out_is_not(self):
        self.assertFalse(r.covered(q(20, 2, 20, 4), [[1, 1, 27, 14]]))

    def test_two_beside_each_other_cover_what_lies_over_both(self):
        self.assertTrue(r.covered(q(20, 2, 20, 4), [[1, 1, 27, 14], [28, 1, 20, 14]]))

    def test_what_is_left_to_read(self):
        rows = [q(2, 2, 10, 4), q(40, 40, 10, 4, "TONY HAWK"), q(40, 40, 10, 4, "TONY", conf=0.2), q(40, 40, 10, 4, "x"), q(40, 80, 10, 2, "small", conf=0.3, px=7), q(40, 40, 10, 2, "small", px=7)]
        self.assertEqual([x["text"] for x in r.left(rows, [[1, 1, 27, 14]])], ["TONY HAWK", "small"])

    def test_the_smallest_box_of_what_a_rectangle_covers(self):
        (rect, n, box), = r.boxes_of([q(2, 2, 10, 4), q(5, 8, 10, 3), q(60, 60, 5, 5)], [[1, 1, 27, 14]])
        self.assertEqual((n, box), (2, [2, 2, 15, 11]))


if __name__ == "__main__":
    unittest.main()
