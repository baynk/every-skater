#!/usr/bin/env python3
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import window_rank as w


def q(t0, t1, kind="air", full=250, name="Kickflip"):
    return {"t0": t0, "t1": t1, "kind": kind, "full": full, "name": name, "on": 1, "what": ""}


class Rank(unittest.TestCase):
    def test_what_is_in_a_window(self):
        d = {"seconds": 30, "tricks": [q(1, 2.4), q(3, 4, "grind"), q(4.2, 4.8, "manual", 60), q(8, 8.5)], "airs": [[2.4, 1.4, 2.0, 0.1, 2, 3.0, True, 4.0]], "grinds": [[4.0, 1.0, 5.0, "50"]]}
        m = w.measure(d, 0.5)
        self.assertEqual(m["n"], 4)
        self.assertEqual(m["kinds"], 4)                      # big air, edge, manual, flip
        self.assertAlmostEqual(m["wait"], 3.2)
        self.assertAlmostEqual(m["pose"], 1.0)

    def test_waits_and_poses_cost(self):
        good = {"seconds": 12, "tricks": [q(k * 1.6 + 0.5, k * 1.6 + 1.2, ["air", "grind", "manual"][k % 3]) for k in range(6)], "airs": [], "grinds": []}
        wait = {"seconds": 12, "tricks": [q(0.5 + k * 0.8, 1.0 + k * 0.8, ["air", "grind", "manual"][k % 3]) for k in range(6)], "airs": [], "grinds": []}
        pose = {"seconds": 12, "tricks": good["tricks"][:2] + [q(3.0, 8.5, "grind")], "airs": [], "grinds": [[8.5, 5.5, 20.0, "50"]]}
        self.assertGreater(w.measure(good, 0.0)["value"], w.measure(wait, 0.0)["value"] + 2)
        self.assertGreater(w.measure(good, 0.0)["value"], w.measure(pose, 0.0)["value"] + 2)

    def test_a_whole_run(self):
        d = {"seconds": 30, "tricks": [q(1, 1.5), q(2, 4.5, "grind"), q(8, 9.4), q(20, 20.5), q(22, 22.5)], "airs": [[9.4, 1.4, 2.0, 0.1, 2, 3.0, True, 4.0]], "grinds": [[4.5, 2.5, 9.0, "50"]]}
        m = w.whole(d)
        self.assertEqual((m["tricks"], m["waits25"], m["big"], m["pose"]), (5, 2, 1, 2.5))
        self.assertAlmostEqual(m["longest"], 10.6)
        self.assertLess(m["low"], m["mean"])

    def test_the_best_do_not_lie_over_one_another(self):
        d = {"seconds": 60, "tricks": [q(k * 1.5, k * 1.5 + 0.7) for k in range(38)], "airs": [], "grinds": []}
        b = w.best(d, 4)
        self.assertEqual(len(b), 4)
        for i in range(4):
            for j in range(i):
                self.assertGreaterEqual(abs(b[i]["start"] - b[j]["start"]), 6.0)


if __name__ == "__main__":
    unittest.main()
