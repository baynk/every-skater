#!/usr/bin/env python3
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import words as w


class Read(unittest.TestCase):
    LINE = "/a/b.jpg | 0.0320 0.9018 0.1250 0.0362 39 1.00 Basin East Wall | 0.2775 0.4151 0.1049 0.0458 49 0.95 FOREBAY | 0.5000 0.5000 0.1000 0.0100 10 0.30 nSWER"

    def test_a_line(self):
        q = w.parse(self.LINE)
        self.assertEqual(q[0]["text"], "Basin East Wall")
        self.assertEqual(q[1]["h"], 49)
        self.assertAlmostEqual(q[2]["conf"], 0.30)
        self.assertEqual(w.parse("/a/b.jpg -"), [])

    def test_what_is_in_the_rectangle(self):
        c = (0.25, 0.1, 0.5, 0.8)            # x y w h (shares)
        self.assertTrue(w.inside(w.parse(self.LINE)[1], c))
        self.assertFalse(w.inside(w.parse(self.LINE)[0], c))

    def test_names_of_the_place(self):
        names = {"FOREBAY", "MORROW", "WEIR", "OUTFALL", "HAUL", "TAILRACE"}
        self.assertTrue(w.is_name("FOREBAY", names))
        self.assertTrue(w.is_name("TORROW", names))              # (misread by a letter: one place away from MORROW)
        self.assertFalse(w.is_name("SWIMMING", names))
        self.assertFalse(w.is_name("NO", names))

    def test_the_title_of_the_game_and_the_name_of_the_works(self):
        self.assertTrue(w.is_title("TAILRACE"))
        self.assertTrue(w.is_title("TALLRACE"))
        self.assertTrue(w.is_title("MORROW WEIR"))
        self.assertTrue(w.is_title("TORROW"))
        self.assertFalse(w.is_title("FOREBAY"))
        self.assertFalse(w.is_title("NO SWIMMING"))

    def test_the_best_window(self):
        # seconds (here: 0, 1, 2) in which a name is read; a window (half seconds) that has as few of them as can be, near the start that was chosen
        self.assertEqual(w.best_window({0, 1, 2}, 20.0, 5.0, want=0.0, near=4.0), (2.5, 0))
        # not further away than `near`
        s, n = w.best_window({0, 1, 2}, 20.0, 5.0, want=0.0, near=1.0)
        self.assertEqual((s, n), (0.5, 2))
        # nothing is better: the chosen one stays
        self.assertEqual(w.best_window(set(), 20.0, 5.0, want=3.0, near=4.0), (3.0, 0))


if __name__ == "__main__":
    unittest.main()
