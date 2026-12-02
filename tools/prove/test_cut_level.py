"""python3 tools/prove/test_cut_level.py"""
import json
import os
import struct
import tempfile
import unittest

import cut_level


def tri(x, z):
    return [(x, 0.0, z), (x + 1, 0.0, z), (x, 0.0, z + 1)]


class CutLevel(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp()
        self.src = os.path.join(self.d, "a")
        self.dst = os.path.join(self.d, "b")
        os.makedirs(self.src)
        # two chunks: brick 0..3 (group 0), steel 3..6 (group 7); object "far" lies outside but for one triangle
        ts = [tri(0, 0), tri(50, 0), tri(2, 2), tri(1, 1), tri(60, 60), tri(3, 3)]
        with open(os.path.join(self.src, "col.bin"), "wb") as f:
            for t in ts:
                for p in t:
                    f.write(struct.pack("<3f", *p))
        json.dump({"version": 1, "tris": 6, "chunk": 20.0, "surfaces": {"brick": [0, 3], "steel": [3, 3]},
                   "chunks": [{"surf": "brick", "group": 0, "cx": 0, "cz": 0, "start": 0, "count": 3}, {"surf": "steel", "group": 7, "cx": 0, "cz": 0, "start": 3, "count": 3}],
                   "objects": [{"name": "floor", "zone": "z", "group": 0, "surf": "brick", "ranges": [[0, 1], [2, 1]], "id": 0}, {"name": "far", "zone": "z", "group": 0, "surf": "brick", "ranges": [[1, 1]], "id": 1},
                               {"name": "rail", "zone": "z", "group": 7, "surf": "steel", "ranges": [[3, 3]], "id": 2}]}, open(os.path.join(self.src, "col.json"), "w"))
        e = {"kind": "rail", "surf": "steel", "out": [0, 0, 0], "up": [0, 1, 0], "width": 0.05, "closed": False, "name": "r", "zone": "z"}
        json.dump([dict(e, id=0, pts=[[1, 0, 1], [3, 0, 3]], group=7), dict(e, id=1, pts=[[1, 0, 1], [30, 0, 3]], group=8)], open(os.path.join(self.src, "edges.json"), "w"))
        json.dump({"spawns": [{"id": "a", "pos": [2, 0, 2]}, {"id": "b", "pos": [40, 0, 2]}], "gaps": [{"name": "in", "from_box": [[1, 0, 1], [2, 1, 2]], "to_box": [[3, 0, 3], [4, 1, 4]]}, {"name": "out", "from_box": [[1, 0, 1], [2, 1, 2]], "to_box": [[30, 0, 3], [40, 1, 4]]}, {"name": "by groups", "from_group": 7, "to_group": 7}, {"name": "half", "from_group": 7, "to_group": 8}],
                   "groups": {"7": {"name": "Rail"}, "8": {"name": "Other"}}, "spots": [{"group": 7, "name": "Rail"}, {"group": 8, "name": "Other"}], "zones": [{"name": "z"}]}, open(os.path.join(self.src, "meta.json"), "w"))
        cut_level.cut(self.src, self.dst, -1, 10, -1, 10)

    def read(self, n):
        return json.load(open(os.path.join(self.dst, n)))

    def test_the_triangles_inside_stay_and_everything_points_at_them(self):
        raw = open(os.path.join(self.dst, "col.bin"), "rb").read()
        self.assertEqual(len(raw), 4 * 36)
        xs = [struct.unpack_from("<f", raw, 36 * i)[0] for i in range(4)]
        self.assertEqual(xs, [0.0, 2.0, 1.0, 3.0])
        c = self.read("col.json")
        self.assertEqual(c["tris"], 4)
        self.assertEqual([(q["surf"], q["start"], q["count"]) for q in c["chunks"]], [("brick", 0, 2), ("steel", 2, 2)])
        self.assertEqual([(o["name"], o["ranges"]) for o in c["objects"]], [("floor", [[0, 2]]), ("rail", [[2, 2]])])
        self.assertEqual(c["surfaces"], {"brick": [0, 2], "steel": [2, 2]})

    def test_edges_gaps_spawns_and_groups_inside_stay(self):
        self.assertEqual([e["group"] for e in self.read("edges.json")], [7])
        m = self.read("meta.json")
        self.assertEqual([s["id"] for s in m["spawns"]], ["a"])
        self.assertEqual([g["name"] for g in m["gaps"]], ["in", "by groups"])
        self.assertEqual(list(m["groups"]), ["7"])
        self.assertEqual([s["group"] for s in m["spots"]], [7])
        self.assertEqual(m["zones"], [{"name": "z"}])


if __name__ == "__main__":
    unittest.main()
