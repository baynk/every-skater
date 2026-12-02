#!/usr/bin/env python3
"""What is in a tree's crown is told apart by how thick the wood is that he went through: a bough (a hand's breadth and more) has to hold, a twig or a leaf gives way.
python3 tools/prove/test_crowns.py"""
import json
import math
import os
import struct
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import crowns  # noqa: E402


def tube(c, r, y0, y1, n=12):
    """Triangles of an upright cylinder."""
    out = []
    for i in range(n):
        a, b = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
        p = [(c[0] + r * math.cos(x), y, c[1] + r * math.sin(x)) for x in (a, b) for y in (y0, y1)]
        out += [(p[0], p[1], p[3]), (p[0], p[3], p[2])]
    return out


class Crowns(unittest.TestCase):
    def setUp(self):
        self.t = tempfile.TemporaryDirectory()
        d = self.t.name
        tris = tube((0, 0), 0.07, 0, 10) + tube((5, 0), 0.01, 0, 10) + tube((20, 0), 0.3, 0, 3)
        with open(os.path.join(d, "col.bin"), "wb") as f:
            for t in tris:
                for p in t:
                    f.write(struct.pack("<3f", *p))
        objs = [{"name": "Tree", "zone": "plaza", "surf": "wood", "group": 0, "ranges": [[0, 48]], "id": 1}, {"name": "Wall", "zone": "plaza", "surf": "brick", "group": 0, "ranges": [[48, 24]], "id": 2}]
        with open(os.path.join(d, "col.json"), "w") as f:
            json.dump({"objects": objs}, f)

    def tearDown(self):
        self.t.cleanup()

    def test_how_thick_the_wood_is(self):
        w = crowns.Wood(self.t.name)
        self.assertEqual(len(w.tris), 48)
        self.assertAlmostEqual(w.thick((0.07, 5, 0), (1, 0, 0)), 0.14, delta=0.01)
        self.assertAlmostEqual(w.thick((5.01, 5, 0), (1, 0, 0)), 0.02, delta=0.005)

    def test_boughs_are_faults_and_twigs_are_not(self):
        ex = lambda at, n, y: {"fault": {"check": "through board", "at": "(%f, %f, %f)" % at, "n": "(%f, 0.0, 0.0)" % n, "pos": "(%f, %f, %f)" % at}, "run": {}}
        rows = [{"faults": {"through board|plaza/Tree|AIR>AIR": {"check": "through board", "object": "plaza/Tree", "state": "AIR>AIR", "n": 3, "examples": [ex((0.07, 8.0, 0.0), 1.0, 8)]},
                            "through board|plaza/Tree|AIR>RIDE": {"check": "through board", "object": "plaza/Tree", "state": "AIR>RIDE", "n": 2, "examples": [ex((5.01, 8.0, 0.0), 1.0, 8)]},
                            "through board|plaza/Wall|AIR>RIDE": {"check": "through board", "object": "plaza/Wall", "state": "AIR>RIDE", "n": 7, "examples": [ex((20.3, 2.0, 0.0), 1.0, 2)]},
                            "tree's top: through legs|plaza/Tree|AIR>AIR": {"check": "tree's top: through legs", "object": "plaza/Tree", "state": "AIR>AIR", "n": 5, "examples": [ex((0.07, 8.0, 0.0), 1.0, 8)]}}}]
        c = crowns.count(rows, crowns.Wood(self.t.name))
        self.assertEqual(c["hits"], 10)                          # the wall is none of it
        self.assertEqual(c["foliage"], {"through board": 2})
        self.assertEqual(c["boughs"], {"through board": 3})
        self.assertEqual(c["told"], {"tree's top: through legs": 5})
        self.assertEqual(c["unknown"], 0)
        self.assertAlmostEqual(c["thinnest"], 0.14, delta=0.01)
        self.assertIn("foliage, accepted: 2 of 5", crowns.sentence(c))

    def test_nothing_there_is_told_as_none(self):
        c = crowns.count([{"faults": {}}], crowns.Wood(self.t.name))
        self.assertEqual(c["hits"], 0)
        self.assertIn("foliage, accepted: 0 of 0", crowns.sentence(c))


if __name__ == "__main__":
    unittest.main()
