#!/usr/bin/env python3
"""Tests of replay_keys.py (nothing is started): python3 tools/director/test_replay_keys.py"""
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import replay_keys as r


class Lines(unittest.TestCase):
    def test_a_key_comes_in_the_frame_it_came_in(self):
        self.assertEqual(r.lines([[3, "a", True], [3, "space", True], [5, "a", False]], 8), [("step", 3), ("a", True), ("space", True), ("step", 2), ("a", False), ("step", 3)])

    def test_a_long_way_is_gone_in_pieces(self):
        self.assertEqual(r.lines([[500, "a", True]], 700, most=240), [("step", 240), ("step", 240), ("step", 20), ("a", True), ("step", 200)])

    def test_events_out_of_order_are_refused(self):
        with self.assertRaises(ValueError):
            r.lines([[5, "a", True], [3, "a", False]], 8)


class Parts(unittest.TestCase):
    """Two logs of the game: of then and of now (a frame later). A run of then is what it was as far as its events are there again."""

    def e(self, f, t, k="pop", p=(1.0, 2.0, 3.0)):
        return {"frame": f, "t": t, "e": k, "pos": list(p)}

    def test_a_run_begins_where_the_clock_begins(self):
        runs = r.runs([self.e(160, 1.0), self.e(220, 2.0), self.e(400, 0.5), self.e(430, 1.0)])
        self.assertEqual([(round(q["start"]), len(q["events"])) for q in runs], [(100, 2), (370, 2)])

    def test_the_same_to_the_end_and_apart(self):
        then = [self.e(160, 1.0), self.e(220, 2.0), self.e(280, 3.0), self.e(400, 0.5), self.e(430, 1.0)]
        now = [self.e(161, 1.0), self.e(221, 2.0), self.e(281, 3.0, p=(1.5, 2.0, 3.0)), self.e(401, 0.5), self.e(431, 1.0)]
        q = r.exact(then, now)
        # (up to the last event that was the same)
        self.assertEqual([x["same_to"] for x in q], [2.0, None])
        self.assertEqual([x["events"] for x in q], [3, 2])

    def test_another_frame_is_another_thing(self):
        q = r.exact([self.e(160, 1.0)], [self.e(165, 1.0)])
        self.assertEqual(q[0]["same_to"], 0.0)

    def test_a_tape_is_cut_there(self):
        import base64
        d = {"tape": base64.b64encode(bytes(3 * 1200)).decode(), "total": 500, "seconds": 120.0, "downs": [[100, 1, 2, 3], [900, 1, 2, 3]]}
        c = r.cut(d, 5.0)
        self.assertEqual(len(base64.b64decode(c["tape"])), 3 * 600)
        self.assertEqual(c["downs"], [[100, 1, 2, 3]])
        self.assertEqual(c["total"], -1)
        self.assertEqual(r.cut(d, None), d)


if __name__ == "__main__":
    unittest.main()
