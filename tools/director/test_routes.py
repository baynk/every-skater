#!/usr/bin/env python3
"""Is everything that the routes name there in the level? (names change when the level does)   test_routes.py [LEVEL_DIR]"""
import json
import os
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
LEVEL = sys.argv.pop(1) if len(sys.argv) > 1 and os.path.isdir(sys.argv[1]) else os.path.join(HERE, "..", "..", "game", "level")
M = json.load(open(os.path.join(LEVEL, "meta.json")))
NAMES = {g["name"] for g in M["groups"].values() if g.get("name")}
GAPS = {"gap " + g["name"] for g in M["gaps"]}
PLACES = {v["name"] for v in M.get("volumes", [])} | {z.get("display", z["name"]) for z in M["zones"]} | {z["name"] for z in M["zones"]}
STARTS = {s["name"] for s in M["spawns"]} | {s["id"] for s in M["spawns"]}
KINDS = {"air", "grind", "wall", "manual"}


class Routes(unittest.TestCase):
    def each(self):
        for f in ("routes.json", "routes_moments.json", "routes_ten.json", "routes_r2.json", "routes_r2b.json", "routes_r2c.json", "routes_r2v.json", "routes_flow.json", "routes_starts.json", "routes_r3.json", "routes_film.json", "routes_m31.json", "routes_final.json", "routes_m44.json", "routes_m51.json"):
            for r in json.load(open(os.path.join(HERE, f))):
                yield f, r

    def test_every_name_is_there(self):
        for f, r in self.each():
            for g in r["goals"]:
                with self.subTest("%s %s %s" % (f, r["name"], g)):
                    if "spot" in g:
                        self.assertIn(g["spot"], NAMES | GAPS)
                        self.assertIn(g.get("kind", "air"), KINDS)
                    elif "zone" in g:
                        self.assertIn(g["zone"], PLACES)
                    else:
                        self.assertEqual(len(g["pos"]), 3)
            for b in r.get("ban", []):
                self.assertIn(b, NAMES | GAPS)

    def test_every_start_is_there(self):
        for f, r in self.each():
            if isinstance(r.get("start"), str):
                self.assertIn(r["start"], STARTS, r["name"])

    def test_names_are_told_apart_and_times_go_on(self):
        for f in ("routes.json", "routes_moments.json", "routes_ten.json", "routes_r2.json", "routes_r2b.json", "routes_r2c.json", "routes_r2v.json", "routes_flow.json", "routes_starts.json", "routes_r3.json", "routes_film.json", "routes_m31.json", "routes_final.json", "routes_m44.json", "routes_m51.json"):
            rs = json.load(open(os.path.join(HERE, f)))
            self.assertEqual(len({r["name"] for r in rs}), len(rs))
            for r in rs:
                by = [g["by"] for g in r["goals"] if "by" in g]
                self.assertEqual(by, sorted(by), r["name"])


if __name__ == "__main__":
    unittest.main()
