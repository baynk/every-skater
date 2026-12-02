#!/usr/bin/env python3
"""What makes the simulation is told by what the files use, and its key is the one the rows are named after.   python3 tools/prove/test_sim_files.py"""
import os
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sim_files  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def put(d, rel, text):
    p = os.path.join(d, rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "w") as f:
        f.write(text)


class SimFiles(unittest.TestCase):
    def setUp(self):
        self.t = tempfile.TemporaryDirectory()
        d = self.d = os.path.join(self.t.name, "game")
        put(d, "src/sim/skater_sim.gd", "class_name SkaterSim\nvar e: EdgeSet\nvar s := \"Hero\"   # Hero, in a comment\n")
        put(d, "src/sim/edge_set.gd", "class_name EdgeSet\n")
        put(d, "src/sim/world_query.gd", "class_name WorldQuery\n")
        put(d, "src/sim/sim_input.gd", "class_name SimInput\n")
        put(d, "src/score/line_score.gd", "class_name LineScore\nvar x: SkaterSim\n")
        put(d, "src/anim/hero.gd", "class_name Hero\nvar f: Fall\n")
        put(d, "src/game/fall.gd", "class_name Fall\n")
        put(d, "src/game/session.gd", "class_name Session\nvar h: Hero\n")
        put(d, "src/ui/screens.gd", "class_name Screens\nvar s: Session\n")
        put(d, "tests/prove/prove_session.gd", "var s: Session\n")
        for f in ("col.bin", "edges.json", "meta.json", "col.json"):
            put(d, "level/" + f, f)

    def tearDown(self):
        self.t.cleanup()

    def groups(self):
        return sim_files.groups(sim_files.Folder(self.d))

    def test_the_simulation_is_what_is_used_and_not_what_is_named_in_words(self):
        g = self.groups()
        self.assertEqual(g["simulation"], ["src/score/line_score.gd", "src/sim/edge_set.gd", "src/sim/sim_input.gd", "src/sim/skater_sim.gd", "src/sim/world_query.gd"])
        self.assertIn("src/game/fall.gd", g["session"])
        self.assertIn("src/anim/hero.gd", g["session"])
        self.assertNotIn("src/ui/screens.gd", g["session"])
        self.assertNotIn("src/anim/hero.gd", g["simulation"])
        self.assertEqual(g["level"], ["level/col.bin", "level/edges.json", "level/meta.json", "level/col.json"])

    def test_a_change_outside_is_shown_not_to_touch_it(self):
        a = sim_files.state(sim_files.Folder(self.d))
        put(self.d, "src/ui/screens.gd", "class_name Screens\nvar s: Session\nvar other := 1\n")
        b = sim_files.state(sim_files.Folder(self.d))
        self.assertEqual(sim_files.compare(a, b), {"simulation": [], "level": [], "session": []})
        put(self.d, "src/anim/hero.gd", "class_name Hero\nvar f: Fall\nvar y := 2\n")
        c = sim_files.state(sim_files.Folder(self.d))
        self.assertEqual(sim_files.compare(a, c), {"simulation": [], "level": [], "session": ["src/anim/hero.gd"]})
        put(self.d, "src/score/line_score.gd", "class_name LineScore\nvar x: SkaterSim\nvar z := 1\n")
        put(self.d, "level/edges.json", "changed")
        e = sim_files.state(sim_files.Folder(self.d))
        self.assertEqual(sim_files.compare(a, e)["simulation"], ["src/score/line_score.gd"])
        self.assertEqual(sim_files.compare(a, e)["level"], ["level/edges.json"])
        self.assertNotEqual(a["sim_hash"], e["sim_hash"])
        self.assertEqual(a["sim_hash"], c["sim_hash"])

    def test_a_file_that_is_new_or_gone_is_a_change(self):
        a = sim_files.state(sim_files.Folder(self.d))
        put(self.d, "src/sim/sim_other.gd", "class_name Other\n")
        put(self.d, "src/sim/skater_sim.gd", "class_name SkaterSim\nvar e: EdgeSet\nvar o: Other\n")
        b = sim_files.state(sim_files.Folder(self.d))
        self.assertEqual(sim_files.compare(a, b)["simulation"], ["src/sim/sim_other.gd", "src/sim/skater_sim.gd"])

    def test_a_level_without_its_big_file_is_not_called_different_for_it(self):
        """col.bin is made by a script and not in git: a commit has no level key of its own; what is there of it is compared."""
        a = sim_files.state(sim_files.Folder(self.d))
        b = {**a, "md5": {k: v for k, v in a["md5"].items() if k != "level/col.bin"}, "groups": {**a["groups"], "level": [x for x in a["groups"]["level"] if x != "level/col.bin"]}}
        self.assertEqual(sim_files.compare(a, b)["level"], [])
        self.assertEqual(sim_files.compare(b, a)["level"], [])
        c = sim_files.state(sim_files.Commit(ROOT, "HEAD"))
        self.assertIsNone(c["level_key"])
        self.assertEqual(a["level_key"] is None, False)

    def test_a_place_where_nothing_is_is_said_to_be_wrong(self):
        for what in (os.path.join(self.t.name, "nowhere"), self.t.name):
            p = subprocess.run([sys.executable, os.path.join(os.path.dirname(os.path.abspath(sim_files.__file__)), "sim_files.py"), what], capture_output=True, text=True)
            self.assertEqual(p.returncode, 2)
            self.assertIn("no simulation", p.stdout + p.stderr)

    def test_the_key_is_the_one_the_rows_are_named_after(self):
        """falls_45fea00589_c833207d_... was driven on 4eeff89, edges_45fea00589_ff05a830_... on 915a65d (frozen with its files)."""
        for commit, key in (("4eeff89", "c833207d"), ("915a65d", "ff05a830")):
            if subprocess.run(["git", "-C", ROOT, "cat-file", "-e", commit + "^{commit}"], capture_output=True).returncode:
                self.skipTest("the commit is not here")
            self.assertEqual(sim_files.state(sim_files.Commit(ROOT, commit))["key"], key)


if __name__ == "__main__":
    unittest.main()
