#!/usr/bin/env python3
import json
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import outcomes as o


class Outcomes(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp()

    def put(self, name, outcome):
        p = os.path.join(self.d, name)
        json.dump({"outcome": outcome, "sure_by": {}, "sure_why": {}, "stats": {}}, open(p, "w"))
        return p

    def test_sums(self):
        a = self.put("a.json", {"grind Rail A": {"tries": 10, "landed": 5, "why": {"went past it": 5}}, "wall W": {"tries": 4, "landed": 1, "why": {}}})
        b = self.put("b.json", {"grind Rail A": {"tries": 10, "landed": 1, "why": {"went past it": 9}}, "grind Rail B": {"tries": 5, "landed": 0, "why": {}}})
        all_ = o.add([a, b])
        self.assertEqual(all_["grind Rail A"]["tries"], 20)
        self.assertEqual(all_["grind Rail A"]["landed"], 6)
        self.assertEqual(all_["grind Rail A"]["why"], {"went past it": 14})
        self.assertEqual(o.by_how(all_)["grind"]["tries"], 25)

    def test_what_has_gone(self):
        old = {"grind A": {"tries": 40, "landed": 20, "why": {}}, "grind B": {"tries": 30, "landed": 15, "why": {}}, "grind C": {"tries": 3, "landed": 2, "why": {}}}
        new = {"grind A": {"tries": 50, "landed": 1, "why": {"x": 49}}, "grind B": {"tries": 30, "landed": 14, "why": {}}, "grind C": {"tries": 3, "landed": 0, "why": {}}}
        gone = [n for n, _, _ in o.changed(old, new, least=20)]
        self.assertEqual(gone, ["grind A"])


if __name__ == "__main__":
    unittest.main()
