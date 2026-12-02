"""The shade under a board: the shader's sum against rays, and that the shader's numbers are these.  .venv/bin/python tools/art/test_contact.py"""
import os
import re
import sys
import unittest

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import under_board as B


class UnderABoard(unittest.TestCase):
    def test_it_is_as_dark_as_under_a_board(self):
        for height, most in ((0.0, 0.045), (0.06, 0.03), (0.15, 0.02), (0.30, 0.015)):
            u, v, t = B.truth(height, step=0.02, rays=256)
            d = B.new(u, v, 0.082 + height) - t
            self.assertLess(np.sqrt((d ** 2).mean()), most, height)
            self.assertLess(np.sqrt((d ** 2).mean()), 0.45 * np.sqrt(((B.old(u, v, 0.082 + height) - t) ** 2).mean()), height)

    def test_darkest_where_the_wheels_stand_and_board_shaped(self):
        u, v = np.meshgrid(np.arange(0, 0.6, 0.004), np.arange(0, 0.3, 0.004), indexing="ij")
        d = B.new(u, v, 0.082)
        i = np.unravel_index(d.argmax(), d.shape)
        self.assertLess(abs(u[i] - B.AXLE), 0.02)
        self.assertLess(abs(v[i] - B.WHEEL_V), 0.02)
        # long as a board, not round: as far out along as it is at 0.45 there it is three times as far as across
        along = u[:, 0][d[:, 0] > 0.40].max()
        across = v[0][d[0] > 0.40].max()
        self.assertGreater(along / across, 2.5)
        # and the edge is an edge: within six centimetres beyond the rail it loses half
        k = lambda x: float(np.interp(x, v[0], d[0]))
        self.assertGreater(k(0.08), 1.7 * k(0.145))

    def test_the_shader_has_the_same_numbers(self):
        s = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "art", "shaders", "world.gdshaderinc")).read()
        f = s[s.index("float board_shade("):s.index("float body_shade(")]
        for n in ("0.372", "0.101", "0.19 ", "0.0865", "0.32 * low", "0.97 * touch", "0.060"):
            self.assertIn(n, f)
        self.assertTrue(re.search(r"0\.15915494", s))


if __name__ == "__main__":
    unittest.main()
