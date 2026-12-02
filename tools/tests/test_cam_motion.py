import os
import sys
import unittest

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "check"))
import cam_motion as cm


class Motion(unittest.TestCase):
    def test_a_nervous_hand_is_counted(self):
        t = np.arange(0, 10, 1 / 60)
        w = 30 * np.sin(2 * np.pi * 1.5 * t)          # 1.5 times there and back a second
        self.assertTrue(26 <= cm.back_and_forth(w, 60, 12.0) <= 30)

    def test_a_turn_and_much_later_another_is_not(self):
        w = np.zeros(600)
        w[100:140] = 60
        w[300:340] = -60
        self.assertEqual(cm.back_and_forth(w, 60, 12.0), 0)

    def test_a_motor_at_its_stop(self):
        w = np.zeros(300)
        w[100:160] = 110.0
        e, f = cm.even(w, 60)
        self.assertGreater(e / f, 0.9)
        t = np.arange(300) / 60
        w = 110 * np.exp(-0.5 * ((t - 2.5) / 0.25) ** 2)   # a hand: quicker and slower again
        e, f = cm.even(w, 60)
        self.assertLess(e / f, 0.35)

    def test_how_late(self):
        t = np.arange(0, 6, 1 / 60)
        his = 60 * np.sin(2 * np.pi * 0.5 * t)
        its = 60 * np.sin(2 * np.pi * 0.5 * (t - 0.3))
        s, c = cm.lag(his, its, 60)
        self.assertAlmostEqual(s, 0.3, delta=0.04)
        self.assertGreater(c, 0.98)

    def test_games_turn_the_way_the_solve_says(self):
        # a camera looking 9 degrees down that pans 60 degrees a second to the right and does not tilt
        import tempfile
        d = tempfile.mkdtemp()
        hz = 30
        Rs = []
        for i in range(31):
            y = np.radians(60 * i / hz)
            p = np.radians(9.0)
            # world: x right, y down, z ahead. Camera to world: turn about y (down), then look down
            Ry = np.array([[np.cos(y), 0, np.sin(y)], [0, 1, 0], [-np.sin(y), 0, np.cos(y)]])
            Rx = np.array([[1, 0, 0], [0, np.cos(p), np.sin(p)], [0, -np.sin(p), np.cos(p)]])   # z ahead goes to y down
            Rs.append((Ry @ Rx).T)
        np.savez(os.path.join(d, "thps34-pc-a_100_f.npz"), frames=np.arange(100, 100 + 62, 2), R=np.array(Rs), rms=0.4)
        g = cm.games(d)
        self.assertEqual(len(g), 1)
        self.assertAlmostEqual(abs(g[0]["pan"][-1]), 58.0, delta=1.5)
        self.assertLess(np.abs(g[0]["tilt"]).max(), 0.6)


if __name__ == "__main__":
    unittest.main()
