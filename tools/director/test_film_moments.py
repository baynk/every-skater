#!/usr/bin/env python3
import base64
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import film_moments as f


class Cut(unittest.TestCase):
    D = {"tape": base64.b64encode(bytes(range(256)) * 9 + bytes(16)).decode(), "seconds": 18.0, "secs": 6.4, "total": 5, "at": {"pos": [1, 2, 3]}, "downs": [[1, 2, 3]]}

    def test_the_first_seconds_of_it_and_the_rest_as_it_is(self):
        n = len(base64.b64decode(self.D["tape"])) // 3
        c = f.cut(dict(self.D), 2.0)
        b = base64.b64decode(c["tape"])
        self.assertEqual(len(b), 240 * 3)
        self.assertEqual(b, base64.b64decode(self.D["tape"])[:240 * 3])
        self.assertEqual({k: v for k, v in c.items() if k != "tape"}, {k: v for k, v in self.D.items() if k != "tape"})
        self.assertLess(240, n)

    def test_not_longer_than_it_is(self):
        self.assertEqual(f.cut(dict(self.D), 100.0)["tape"], self.D["tape"])

    def test_a_tape_that_falls_is_not_cut(self):
        # (a tick of it would be missing from what it means: `downs` are ticks)
        self.assertEqual(f.cut(dict(self.D, falls=1), 2.0)["tape"], self.D["tape"])


class Spec(unittest.TestCase):
    MOM = [{"kind": "big vert airs", "tape": "/x/m01_outfall.json", "start": 3.6}, {"kind": "pool", "tape": "/x/m02_gauge.json", "start": 5.5}]
    OLD = {"pairs": [{"id": "q01", "what": "a", "ours": {"film": "old.mp4", "start": 1}, "theirs": {"moment": "M06"}},
                     {"id": "q02", "what": "b", "ours": {"film": "old.mp4", "start": 1}, "theirs": {"film": "r.mp4", "start": 2.0, "crop": [1, 2, 3, 4]}, "secs": 8.4}]}

    def test_every_pair_has_our_new_film_and_theirs_as_it_was(self):
        s = f.spec(self.MOM, self.OLD, "work/p/films")
        self.assertEqual([p["id"] for p in s["pairs"]], ["q01", "q02"])
        self.assertEqual(s["pairs"][0]["ours"], {"film": "work/p/films/q01_m01_outfall.mp4", "start": round(3.6 + f.LEAD, 3)})
        self.assertEqual(s["pairs"][1]["theirs"], self.OLD["pairs"][1]["theirs"])
        self.assertEqual(s["pairs"][1]["secs"], 8.4)
        self.assertEqual(s["pairs"][0]["what"], "a")

    def test_as_many_moments_as_pairs(self):
        with self.assertRaises(SystemExit):
            f.spec(self.MOM[:1], self.OLD, "w")


if __name__ == "__main__":
    unittest.main()
