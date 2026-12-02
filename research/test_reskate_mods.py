"""Tests for reskate_mods.py. Run: python3 -m unittest discover -s research"""
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import reskate_mods as rm


def pkg(name, desc, cats, downloads):
    return {"full_name": name, "categories": cats, "versions": [{"description": desc, "downloads": d} for d in downloads]}


class Groups(unittest.TestCase):
    def test_camera(self):
        self.assertIn("camera", rm.groups(pkg("a-Low_Cam", "Lower camera for better street skating", ["Camera Mods"], [1])))

    def test_injury(self):
        self.assertIn("bail consequences", rm.groups(pkg("a-Road_Rash", "wounds build up where you really hit", ["Mods"], [1])))

    def test_music_is_not_sound(self):
        g = rm.groups(pkg("a-Skate3Soundtrack", "46 tracks, radio station, songs", ["Audio"], [1]))
        self.assertIn("music", g)
        self.assertNotIn("surface and board sound", g)

    def test_clothes_with_physics_are_not_gameplay(self):
        self.assertEqual(rm.groups(pkg("a-Jeans", "jeans with hem physics", ["Cosmetics", "Mods"], [1])), set())


class Table(unittest.TestCase):
    def test_downloads_summed_over_versions_and_ranked(self):
        rows = rm.table([pkg("a-Cam", "camera", [], [5, 7]), pkg("b-Cam2", "camera", [], [20])])
        self.assertEqual([(r[0], r[1]) for r in rows["camera"]], [(20, "b-Cam2"), (12, "a-Cam")])


if __name__ == "__main__":
    unittest.main()
