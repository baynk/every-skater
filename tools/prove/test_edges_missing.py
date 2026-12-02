#!/usr/bin/env python3
"""edges_missing.py: every convex edge of the mesh that could be ground and is in no list.   python3 tools/prove/test_edges_missing.py"""
import json
import os
import struct
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import edges_missing  # noqa: E402


def box(lo, hi):
    """A closed box as triangles with normals outwards."""
    x0, y0, z0 = lo
    x1, y1, z1 = hi
    v = [(x, y, z) for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)]
    q = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    t = []
    for a, b, c, d in q:
        t += [(v[a], v[b], v[c]), (v[a], v[c], v[d])]
    return t


class Level:
    def __init__(self, d):
        self.d = d
        self.tris, self.objects = [], []

    def add(self, name, tris, zone="yard"):
        self.objects.append({"name": name, "zone": zone, "group": 0, "surf": "concrete", "ranges": [[len(self.tris), len(tris)]], "id": len(self.objects)})
        self.tris += tris
        return self

    def write(self, edges=(), spawn=(0.0, 0.0, 0.0)):
        os.makedirs(self.d, exist_ok=True)
        with open(os.path.join(self.d, "col.bin"), "wb") as f:
            for t in self.tris:
                for p in t:
                    f.write(struct.pack("<3f", *p))
        json.dump({"version": 1, "tris": len(self.tris), "chunk": 20.0, "surfaces": {}, "chunks": [], "objects": self.objects}, open(os.path.join(self.d, "col.json"), "w"))
        json.dump([{"id": i, "pts": [list(p) for p in e], "kind": "ledge", "name": "e%d" % i} for i, e in enumerate(edges)], open(os.path.join(self.d, "edges.json"), "w"))
        json.dump({"zones": [{"name": "yard", "area": [[-20, -20], [20, -20], [20, 20], [-20, 20]]}], "spawns": [{"pos": list(spawn)}], "water": []}, open(os.path.join(self.d, "meta.json"), "w"))
        return self.d


def floor():
    return box((-20, -1, -20), (20, 0, 20))


def tops(rows, name):
    return [r for r in rows if r["object"] == "yard/" + name]


class T(unittest.TestCase):
    def setUp(self):
        self.t = tempfile.TemporaryDirectory()

    def level(self, **k):
        return Level(os.path.join(self.t.name, "lv"))

    def test_a_block_that_no_list_has_is_found_on_all_four_sides(self):
        d = self.level().add("Floor", floor()).add("Block", box((4, 0, -2), (7, 0.4, 2))).write()
        rows = edges_missing.look(d)
        b = tops(rows, "Block")
        self.assertAlmostEqual(sum(r["length"] for r in b), 14.0, delta=0.6)
        self.assertTrue(all(abs(r["high"] - 0.4) < 0.03 for r in b))

    def test_one_that_is_in_the_list_is_not(self):
        pts = [(4, 0.4, -2), (7, 0.4, -2), (7, 0.4, 2), (4, 0.4, 2), (4, 0.4, -2)]
        d = self.level().add("Floor", floor()).add("Block", box((4, 0, -2), (7, 0.4, 2))).write(edges=[pts])
        self.assertEqual(tops(edges_missing.look(d), "Block"), [])

    def test_an_edge_ten_centimetres_beside_the_listed_one_is_still_missing(self):
        # (the listed line is 15 cm over it: it is another edge)
        pts = [(4, 0.55, -2), (7, 0.55, -2)]
        d = self.level().add("Floor", floor()).add("Block", box((4, 0, -2), (7, 0.4, 2))).write(edges=[pts])
        self.assertGreater(sum(r["length"] for r in tops(edges_missing.look(d), "Block")), 12.0)

    def test_too_low_and_too_high_are_not_asked_for(self):
        for h, want in ((0.05, 0), (0.12, 1), (1.0, 1), (1.3, 0)):
            d = self.level().add("Floor", floor()).add("Block", box((4, 0, -2), (7, h, 2))).write()
            self.assertEqual(bool(tops(edges_missing.look(d), "Block")), bool(want), h)

    def test_stair_nosing_is_in_the_list_and_so_asks_for_a_reason(self):
        l = self.level().add("Floor", floor())
        for i in range(4):
            l.add("Stairs", box((4 + 0.35 * i, 0, -2), (7, 0.17 * (i + 1), 2)))
        rows = edges_missing.look(l.write())
        self.assertGreater(sum(r["length"] for r in tops(rows, "Stairs")), 10.0)

    def test_a_corner_that_stands_upright_is_no_edge_to_grind(self):
        d = self.level().add("Floor", floor()).add("Post", box((4, 0, -2), (4.4, 0.6, -1.6))).write()
        rows = tops(edges_missing.look(d), "Post")
        self.assertTrue(rows)
        self.assertTrue(all(abs(r["from"][1] - r["to"][1]) < 0.05 for r in rows))

    def test_an_edge_that_something_stands_against_is_told_as_such(self):
        # (a wall 5 cm beside it: nobody comes by)
        d = self.level().add("Floor", floor()).add("Block", box((4, 0, -2), (7, 0.4, 2))).add("Wall", box((7.05, 0, -3), (7.4, 3.0, 3))).write()
        rows = tops(edges_missing.look(d), "Block")
        self.assertTrue(all(abs(r["from"][0] - 7.0) > 0.3 or abs(r["to"][0] - 7.0) > 0.3 for r in rows), rows)

    def test_the_border_of_a_floor_that_lies_in_a_wall_is_no_edge(self):
        """World, Nov 29: the Towpath's border is in Pool Wall West: a wall of 40 cm stands over the line. (The slab's side is a convex edge of the mesh all the same.)"""
        l = self.level().add("Floor", floor()).add("Deck", box((4, -0.5, -2), (7, 0.3, 2)))
        l.add("Wall", box((6.9, -0.5, -3), (7.3, 1.4, 3)))
        rows = tops(edges_missing.look(l.write()), "Deck")
        # (x = 7.0 is in the wall; x = 4, z = -2 and z = 2 are free)
        self.assertTrue(rows)
        self.assertTrue(all(r["lo"][0] < 6.95 for r in rows), rows)
        self.assertGreater(sum(r["length"] for r in rows), 7.0)

    def test_the_inner_side_of_a_rim_is_no_edge(self):
        """World, Nov 29 (The Weighbridge, the planters): a pad is a ring with a plate in it, level with each other; the ring's inner side looks at the plate's side, 10 to 36 cm in from the real edge."""
        l = self.level().add("Floor", floor())
        for q in (((4, 0, -2), (7, 0.2, -1.7)), ((4, 0, 1.7), (7, 0.2, 2)), ((4, 0, -2), (4.3, 0.2, 2)), ((6.7, 0, -2), (7, 0.2, 2))):
            l.add("Pad", box(*q))
        l.add("Pad", box((4.3, 0, -1.7), (6.7, 0.2, 1.7)))
        rows = tops(edges_missing.look(l.write()), "Pad")
        # (the outer sides: 3 and 3 and 4 and 4 m; the inner ones are not asked for)
        self.assertAlmostEqual(sum(r["length"] for r in rows), 14.0, delta=0.8)
        self.assertTrue(all(abs(r["lo"][0] - 4.0) < 0.4 or abs(r["hi"][0] - 7.0) < 0.4 or abs(r["lo"][2] + 2) < 0.4 or abs(r["hi"][2] - 2) < 0.4 for r in rows))

    def test_the_border_of_a_plate_that_lies_under_a_rim_is_no_edge(self):
        """World, Nov 29 (Planter One): the soil's plate ends under the rim, which stands 4 cm over it: its border is seen by nobody. (The rim's outer edge is the edge, and that one is in the list.)"""
        l = self.level().add("Floor", floor())
        l.add("Soil", box((4.3, 0.2, -1.7), (6.7, 0.41, 1.7)))
        for q in (((4, 0, -2), (7, 0.45, -1.6)), ((4, 0, 1.6), (7, 0.45, 2)), ((4, 0, -2), (4.4, 0.45, 2)), ((6.6, 0, -2), (7, 0.45, 2))):
            l.add("Rim", box(*q))
        rows = edges_missing.look(l.write(edges=[[(4, 0.45, -2), (7, 0.45, -2), (7, 0.45, 2), (4, 0.45, 2), (4, 0.45, -2)]]))
        self.assertEqual(tops(rows, "Soil"), [], rows)

    def test_a_crease_is_no_edge(self):
        # (the block's foot on the floor is concave; only its top is listed)
        d = self.level().add("Floor", floor()).add("Block", box((4, 0, -2), (7, 0.4, 2))).write()
        self.assertTrue(all(r["from"][1] > 0.3 for r in tops(edges_missing.look(d), "Block")))

    def test_what_is_outside_the_place_is_not_asked_for(self):
        d = self.level().add("Floor", floor()).add("Block", box((30, 0, -2), (33, 0.4, 2))).write()
        self.assertEqual(tops(edges_missing.look(d), "Block"), [])

    def test_every_one_needs_a_reason_and_one_without_is_told_and_the_code_says_so(self):
        d = self.level().add("Floor", floor()).add("Block", box((4, 0, -2), (7, 0.4, 2))).write()
        r = os.path.join(self.t.name, "reasons.json")
        json.dump([], open(r, "w"))
        p = subprocess.run([sys.executable, os.path.join(HERE, "edges_missing.py"), d, "--reasons", r], capture_output=True, text=True)
        self.assertEqual(p.returncode, 1)
        self.assertIn("without a reason", p.stdout)
        json.dump([{"object": "yard/Block", "why": "it is a test"}], open(r, "w"))
        p = subprocess.run([sys.executable, os.path.join(HERE, "edges_missing.py"), d, "--reasons", r], capture_output=True, text=True)
        self.assertEqual(p.returncode, 0)
        self.assertIn("it is a test", p.stdout)

    def test_a_reason_for_nothing_is_told(self):
        """A reason that fits no edge is a stale one: the mesh has changed under it."""
        d = self.level().add("Floor", floor()).write()
        r = os.path.join(self.t.name, "reasons.json")
        json.dump([{"object": "yard/Block", "why": "it is a test"}], open(r, "w"))
        p = subprocess.run([sys.executable, os.path.join(HERE, "edges_missing.py"), d, "--reasons", r], capture_output=True, text=True)
        self.assertEqual(p.returncode, 1)
        self.assertIn("fits nothing", p.stdout)

    def test_a_reason_can_be_for_a_part_of_it(self):
        d = self.level().add("Floor", floor()).add("Block", box((4, 0, -2), (7, 0.4, 2))).write()
        r = os.path.join(self.t.name, "reasons.json")
        json.dump([{"object": "yard/Block", "within": [[3.5, -3, -2.5], [7.5, 1, -1.5]], "why": "one side only"}], open(r, "w"))
        p = subprocess.run([sys.executable, os.path.join(HERE, "edges_missing.py"), d, "--reasons", r], capture_output=True, text=True)
        self.assertEqual(p.returncode, 1)
        self.assertIn("one side only", p.stdout)


if __name__ == "__main__":
    unittest.main()
