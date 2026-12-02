#!/usr/bin/env python3
import json
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pairs_films as f

SPEC = {"pairs": [{"id": "q01", "what": "a", "ours": {"film": "work/x/films/q01_m01.mp4", "start": 1.7}, "theirs": {"moment": "M06"}},
                  {"id": "q08", "what": "b", "ours": {"film": "work/x/films/q08_m08.mp4", "start": 4.0}, "theirs": {"film": "r.mp4", "start": 0.0, "crop": [1, 2, 3, 4]}, "secs": 8.4}]}
MOM = [{"kind": "a", "tape": "/t/m01.json", "start": 1.6}, {"kind": "b", "tape": "/t/m08.json", "start": 3.9}]


class Films(unittest.TestCase):
    def test_the_spec_is_the_old_one_with_new_films(self):
        s = f.spec(SPEC, MOM, "work/new/films", {})
        self.assertEqual(s["pairs"][0]["ours"], {"film": "work/new/films/q01_m01.mp4", "start": 1.7})
        self.assertEqual(s["pairs"][1]["theirs"], SPEC["pairs"][1]["theirs"])
        self.assertEqual(s["pairs"][1]["secs"], 8.4)

    def test_what_is_hidden_stays_hidden(self):
        old = json.loads(json.dumps(SPEC))
        old["pairs"][0]["hide"] = ["grind balance arc"]
        s = f.spec(old, MOM, "work/new/films", {})
        self.assertEqual(s["pairs"][0]["hide"], ["grind balance arc"])
        self.assertNotIn("hide", s["pairs"][1])

    def test_the_size_both_go_through_stays(self):
        old = json.loads(json.dumps(SPEC))
        old["pairs"][1]["via"] = [640, 360]
        self.assertEqual(f.spec(old, MOM, "work/new/films", {})["pairs"][1]["via"], [640, 360])

    def test_a_start_can_be_moved(self):
        s = f.spec(SPEC, MOM, "work/new/films", {"q01": 2.5})
        self.assertEqual(s["pairs"][0]["ours"]["start"], 2.5)
        self.assertEqual(s["pairs"][1]["ours"]["start"], 4.0)

    def test_moved_by_at_most_three_seconds(self):
        with self.assertRaises(SystemExit):
            f.spec(SPEC, MOM, "work/new/films", {"q01": 9.0})

    def test_every_film_is_drawn_without_the_hud_and_the_tape_is_cut_after_what_is_seen(self):
        c = f.films([("q01", "/o/tapes/q01_m01.json", "/o/films/q01_m01.mp4", 20.0)], "/g")
        self.assertIn("--hud=0", c)
        self.assertIn("film_game.sh", c)
        self.assertEqual(f.tape_seconds(SPEC["pairs"][1], MOM[1], 4.0), 4.0 - 0.1 + 8.4 + 1.0)


class Time(unittest.TestCase):
    def test_a_film_is_begun_only_when_there_is_time_for_all_of_it(self):
        c = f.films([("q01", "/o/tapes/a.json", "/o/films/a.mp4", 100.0)], "/g")
        self.assertIn("-gt %d ]" % f.takes(100.0), c)
        self.assertGreater(f.takes(100.0), 300)
        self.assertLess(f.takes(12.0), 100)

    def test_one_for_which_there_is_no_time_does_not_stop_the_others(self):
        c = f.films([("q01", "/o/tapes/a.json", "/o/films/a.mp4", 100.0), ("q02", "/o/tapes/b.json", "/o/films/b.mp4", 10.0)], "/g").splitlines()
        self.assertFalse(any("exit 3" in l and "film_game" in l for l in c))
        self.assertEqual(sum("|| exit 3" in l for l in c), 2)


if __name__ == "__main__":
    unittest.main()
