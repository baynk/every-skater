#!/usr/bin/env python3
"""Tests of pairs_spec.py (nothing is started): python3 tools/director/test_pairs_spec.py"""
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pairs_spec as s


class Rects(unittest.TestCase):
    def test_per_cent_of_the_whole_picture_in_pixels_of_what_is_shown(self):
        self.assertEqual(s.boxes([[2, 2.5, 25.5, 12]], (2560, 1440), [0, 0, 2560, 1440]), [[25, 18, 327, 87]])

    def test_beyond_the_edge_is_cut(self):
        (x, y, w, h), = s.boxes([[93, 0.5, 7.5, 13.5]], (1920, 1080), [0, 0, 1920, 1080])
        self.assertEqual(x + w, 1280)

    def test_in_a_crop_only_what_reaches_in(self):
        crop = [482, 234, 1596, 898]
        self.assertEqual(s.boxes([[2, 2.5, 25.5, 12]], (2560, 1440), crop), [])
        (x, y, w, h), = s.boxes([[9, 77.5, 82, 10]], (2560, 1440), crop)
        self.assertEqual((x, x + w, y + h), (0, 1280, 720))

    def test_how_much_is_shown(self):
        # (a quarter of the picture is painted over, twice the same)
        self.assertAlmostEqual(s.shown([[0, 0, 640, 360], [0, 0, 640, 360]]), 0.75, places=3)

    def test_the_larger_part_of_the_whole_is_taken(self):
        which, crop, hide, shares = s.frame("thps34-pc-b.mp4", (2560, 1440), [[2, 2.5, 25.5, 12], [9, 77.5, 82, 10]])
        self.assertEqual(which, "whole")
        self.assertEqual(crop, [0, 0, 2560, 1440])
        self.assertGreater(shares["whole"], shares["crop"])
        # (nearly all of the picture is written over but the middle: then the crop)
        which, crop, hide, shares = s.frame("thps34-pc-b.mp4", (2560, 1440), [[0, 0, 100, 18], [0, 76, 100, 24], [0, 0, 20, 100], [78, 0, 22, 100]])
        self.assertEqual(which, "crop")


class Spec(unittest.TestCase):
    PICK = {"pairs": [{"id": "p01", "what": "Big vert airs, one after another. He rides ...", "writing": [[2, 2.5, 25.5, 12]], "theirs": {"film": "refs/clips/games/thps34-pc-b.mp4", "start": 135.2}},
                      {"id": "p10", "what": "A fall. He ...", "writing": [], "theirs": {"film": "refs/clips/games/skate3-x360-360p.mp4", "start": 7.6}}]}
    SIZE = {"thps34-pc-b.mp4": (2560, 1440), "skate3-x360-360p.mp4": (640, 360)}

    def test_what_stands_in_the_judges_folder_tells_neither_side(self):
        got, told = s.spec(self.PICK, {"p01": "big vert airs", "p10": "a fall"}, self.SIZE)
        self.assertEqual([p["what"] for p in got["pairs"]], ["big vert airs", "a fall"])

    def test_a_small_film_makes_the_other_side_as_small(self):
        got, told = s.spec(self.PICK, {"p01": "a", "p10": "b"}, self.SIZE)
        self.assertNotIn("via", got["pairs"][0])
        self.assertEqual(got["pairs"][1]["via"], [640, 360])

    def test_one_that_is_shorter_is_as_short_on_both_sides(self):
        p = {"pairs": [{"id": "r07", "what": "x", "writing": [], "theirs": {"film": "refs/clips/games/skater-xl-clip.mp4", "start": 0, "seconds": 8.4}},
                       {"id": "r01", "what": "x", "writing": [], "theirs": {"film": "refs/clips/games/skater-xl-clip.mp4", "start": 0, "seconds": 10}}]}
        got, _ = s.spec(p, {"r07": "a", "r01": "b"}, {"skater-xl-clip.mp4": (1920, 1080)})
        self.assertEqual(got["pairs"][0]["secs"], 8.4)
        self.assertNotIn("secs", got["pairs"][1])

    def test_every_pair_of_both_sets_has_a_kind(self):
        self.assertEqual(sorted(k for k in s.KINDS), ["p%02d" % i for i in range(1, 11)] + ["r%02d" % i for i in range(1, 11)])

    def test_a_pick_may_bring_its_own_title(self):
        p = {"pairs": [dict(self.PICK["pairs"][0], id="q01", title="a fall in a bowl")]}
        out, told = s.spec(p, s.KINDS, {"thps34-pc-b.mp4": (2560, 1440)})
        self.assertEqual(out["pairs"][0]["what"], "a fall in a bowl")

    def test_a_pick_without_a_title_and_without_a_kind_is_refused(self):
        p = {"pairs": [dict(self.PICK["pairs"][0], id="q99")]}
        with self.assertRaises(KeyError):
            s.spec(p, s.KINDS, {"thps34-pc-b.mp4": (2560, 1440)})

    def test_the_frame_and_what_is_hidden(self):
        got, told = s.spec(self.PICK, {"p01": "a", "p10": "b"}, self.SIZE)
        self.assertEqual(got["pairs"][0]["theirs"]["crop"], [0, 0, 2560, 1440])
        self.assertEqual(got["pairs"][0]["hide"], [[25, 18, 327, 87]])
        self.assertEqual(told[0]["frame"], "whole")


if __name__ == "__main__":
    unittest.main()
