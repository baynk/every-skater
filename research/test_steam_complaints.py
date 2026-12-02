"""Tests for steam_complaints.py. Run: python3 -m unittest discover -s research"""
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import steam_complaints as sc


class MatchThemes(unittest.TestCase):
    def hit(self, theme, text):
        self.assertIn(theme, sc.match_themes(text), text)

    def miss(self, theme, text):
        self.assertNotIn(theme, sc.match_themes(text), text)

    def test_bails(self):
        self.hit("bails", "You bail for no reason and it takes ages to get up")
        self.hit("bails", "the ragdoll is broken")
        self.miss("bails", "Anti-cheat bailed me out of buying it, jailbait")

    def test_bail_is_whole_word(self):
        self.miss("bails", "he is on bailiff duty")

    def test_grinds(self):
        self.hit("grinds", "the rails magnet you from a mile away")
        self.hit("grinds", "I can't lock into a grind")
        self.miss("grinds", "the grind for currency is awful")
        self.miss("grinds", "it is such a grind")

    def test_controls(self):
        self.hit("controls", "input lag makes this unplayable")
        self.hit("controls", "the controls are so unintuitive")

    def test_timer(self):
        self.hit("timer", "two minute timer on every map")
        self.hit("timer", "2-minute runs")
        self.miss("timer", "refunded after two minutes")

    def test_camera(self):
        self.hit("camera", "camera keeps swinging behind walls")
        self.miss("camera", "replay photo mode is fun")

    def test_dialogue(self):
        self.hit("tone", "the dialogue is cringe")
        self.hit("tone", "corporate and soulless")

    def test_sound(self):
        self.hit("sound", "the skateboard sounds are terrible")
        self.hit("music", "soundtrack is missing half the songs")

    def test_empty_text(self):
        self.assertEqual(sc.match_themes(""), set())
        self.assertEqual(sc.match_themes(None), set())


class Summarise(unittest.TestCase):
    def rows(self):
        return [
            {"review": "ragdoll bails are bad", "voted_up": False, "playtime_at_review": 700},
            {"review": "camera bad", "voted_up": False, "playtime_at_review": 20},
            {"review": "camera great", "voted_up": True, "playtime_at_review": 5000},
        ]

    def test_counts_negative_only(self):
        out = sc.summarise(self.rows())
        self.assertEqual(out["n_negative"], 2)
        self.assertEqual(out["themes"]["bails"]["n"], 1)
        self.assertEqual(out["themes"]["camera"]["n"], 1)

    def test_share_is_of_negative_with_text(self):
        out = sc.summarise(self.rows())
        self.assertAlmostEqual(out["themes"]["bails"]["share"], 0.5)

    def test_min_hours_filter(self):
        out = sc.summarise(self.rows(), min_minutes=600)
        self.assertEqual(out["n_negative"], 1)
        self.assertEqual(out["themes"]["camera"]["n"], 0)

    def test_short_reviews_excluded_by_min_chars(self):
        out = sc.summarise(self.rows(), min_chars=15)
        self.assertEqual(out["n_negative"], 1)


if __name__ == "__main__":
    unittest.main()
