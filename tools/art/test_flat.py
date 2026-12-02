"""Tests of flat.py.  .venv/bin/python tools/art/test_flat.py"""
import os
import sys
import unittest

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import flat


def grid(n, f=lambda x, y: 0 * x):
    x, y = np.meshgrid(np.linspace(0, 4, n), np.linspace(0, 4, n), indexing="ij")
    V = np.column_stack([x.ravel(), y.ravel(), f(x, y).ravel()])
    T = []
    for i in range(n - 1):
        for j in range(n - 1):
            a = i * n + j
            T += [(a, a + n, a + 1), (a + 1, a + n, a + n + 1)]
    return V, np.array(T)


def area(V, T):
    p = V[T]
    return np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])


class Flat(unittest.TestCase):
    def test_a_level_face_keeps_its_edge_and_its_area(self):
        V, T = grid(17)
        t = flat.simplify(V, None, [], T)
        self.assertLess(len(t), 0.25 * len(T))
        a = area(V, t)
        self.assertAlmostEqual(a[:, 2].sum() / 2, 16.0, places=6)
        self.assertTrue((a[:, 2] > 0).all())
        e = lambda t: {v for v in np.unique(t) if min(V[v][:2]) == 0 or max(V[v][:2]) == 4}
        self.assertEqual(e(t), e(T))                                                    # every point of the edge is still there
        b = flat.simplify(V, None, [], T, border=True)
        self.assertLess(len(b), 40)
        self.assertAlmostEqual(area(V, b)[:, 2].sum() / 2, 16.0, places=6)

    def test_what_is_bent_stays(self):
        V, T = grid(17, lambda x, y: 0.2 * x * x)
        t = flat.simplify(V, None, [], T)
        z = lambda t: sorted({round(float(V[v][0]), 6) for v in np.unique(t)})
        self.assertEqual(z(t), z(T))                                                    # every line across the bend
        c = V[t].mean(1)
        self.assertLess(np.abs(c[:, 2] - 0.2 * c[:, 0] ** 2).max(), 0.02)

    def test_what_is_painted_on_it_stays(self):
        V, T = grid(17)
        step = (V[:, 0] > 1.9).astype(float)[:, None]                                  # a colour that changes in the middle
        t = flat.simplify(V, step, [0.02], T)
        c, k = V[t].mean(1), step[t].mean(1)[:, 0]
        self.assertTrue((np.abs(k - 0) < 1e-9)[c[:, 0] < 1.74].all())
        self.assertTrue((np.abs(k - 1) < 1e-9)[c[:, 0] > 2.01].all())
        slope = V[:, :2] * [0.3, 0.7] + 5                                              # a texture's places go along evenly: nothing in the way
        self.assertLess(len(flat.simplify(V, slope, [1e-4, 1e-4], T)), 0.25 * len(T))


if __name__ == "__main__":
    unittest.main()
