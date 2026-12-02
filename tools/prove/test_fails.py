#!/usr/bin/env python3
"""tools/prove/fails.py tells of every kind of fault how often, where, and with which press.   python3 tools/prove/test_fails.py"""
import json
import os
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import fails  # noqa: E402


def ex(check, tick, tape, pos="(1.0, 2.0, 3.0)", **more):
    return {"fault": dict({"check": check, "tick": tick, "state": "AIR>GRIND", "pos": pos}, **more),
            "run": {"kind": "air", "pos": "(0.0, 1.0, 0.0)", "vel": "(3.0, 0.0, 4.0)", "seed": 7, "tape": tape, "ticks": 60, "toward": "plaza/Wall", "fps": 30}}


class T(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp()
        with open(self.d + "/surf_a_b_v1_0of1.jsonl", "w") as f:
            f.write(json.dumps({"chunk": 0, "runs": 1000, "faults": {"through board|plaza/Wall|AIR>GRIND": {"n": 3, "examples": [ex("through board", 40, [[0, 0.0, 0.0, 0], [24, -1.0, 0.0, 9]])]},
                                                                      "graze board|plaza/Wall|RIDE>RIDE": {"n": 9, "examples": [ex("graze board", 3, [])]}}}) + "\n")
            f.write(json.dumps({"chunk": 8, "runs": 500, "faults": {"through board|plaza/Wall|AIR>GRIND": {"n": 2, "examples": []}}}) + "\n")
            f.write('{"chunk": 9, "fau')                                                  # (stopped in the middle of a line)
        with open(self.d + "/edges_a_b_v1_0of1.jsonl", "w") as f:
            f.write(json.dumps({"id": 4, "name": "Rail", "zone": "hall", "faults": {"moved aside over 0.12 m": {"n": 6, "examples": [ex("moved aside over 0.12 m", 41, [[0, 0.0, 0.0, 0], [10, 0.0, 0.0, 8]], by=0.2, off=0.4)]}}}) + "\n")

    def test_presses(self):
        self.assertEqual(fails.hands([[0, 0.0, 0.0, 0], [24, -1.0, 0.5, 9]], 40), "from tick 24 (16 before it): stick -1.0, +0.5, POP LOCK")
        self.assertEqual(fails.hands([[0, 0.0, 0.0, 0]], 5), "hands still")
        self.assertEqual(fails.hands([], 5), "hands still")
        self.assertEqual(fails.hands([[0, 0.0, 0.0, 0], [24, 1.0, 0.0, 8], [50, 0.0, 0.0, 0]], 40), "from tick 24 (16 before it): stick +1.0, 0, LOCK")

    def test_first_presses(self):
        """In a flight to an edge the hands are on it early, and only keep the balance when the fault is told: what they did first is what counts."""
        t = [[0, 0.0, 0.0, 0], [22, 0.0, 0.0, 8], [24, -1.0, 0.0, 8], [41, -0.2, 0.0, 0], [42, -0.1, 0.0, 0], [43, 0.1, 0.0, 0]]
        self.assertEqual(fails.presses(t, 80), "tick 22 LOCK, tick 24 stick -1.0, 0 LOCK, tick 41 nothing")
        self.assertEqual(fails.presses([], 5), "nothing")
        self.assertEqual(fails.presses([[0, 1.0, 0.0, 8]], 5), "tick 0 stick +1.0, 0 LOCK")

    def test_list(self):
        out = subprocess.run([sys.executable, os.path.join(HERE, "fails.py"), self.d], capture_output=True, text=True)
        self.assertEqual(out.returncode, 0, out.stderr)
        t = out.stdout
        self.assertIn("1500 runs", t)
        self.assertIn("through board", t)
        self.assertIn("5 x", [l for l in t.split("\n") if "plaza/Wall" in l and "through board" in l][0])
        self.assertIn("at (1.00, 2.00, 3.00)", t)
        self.assertIn("seed 7", t)
        self.assertIn("stick -1.0, 0, POP LOCK", t)
        self.assertNotIn("graze board", t)                                            # (what is only told is not in the list ...)
        self.assertIn("moved aside over 0.12 m", t)
        self.assertIn("by 0.2", t)
        self.assertIn("hall/Rail", t)
        self.assertIn("hands: tick 10 LOCK", t)
        out = subprocess.run([sys.executable, os.path.join(HERE, "fails.py"), self.d, "--all"], capture_output=True, text=True)
        self.assertIn("graze board", out.stdout)                                       # (... unless all is asked for)


if __name__ == "__main__":
    unittest.main()
