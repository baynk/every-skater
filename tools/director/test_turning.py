#!/usr/bin/env python3
"""ten_runs.started: the report says what the game was started with (Dec 1: the ten are pressed with Turning: Quick, the rates they were searched with)."""
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ten_runs


class Started(unittest.TestCase):
    def test_nothing_is_said_of_nothing(self):
        self.assertEqual(ten_runs.started(""), "")

    def test_quick_says_so_and_that_calm_is_another_game_for_them(self):
        s = ten_runs.started("--turn=quick")
        self.assertIn("--turn=quick", s)
        self.assertIn("Turning: Quick", s)
        self.assertIn("Calm", s)

    def test_another_option_is_named_and_nothing_is_made_up_about_turning(self):
        s = ten_runs.started("--stage=lot")
        self.assertIn("--stage=lot", s)
        self.assertNotIn("Quick", s)


if __name__ == "__main__":
    unittest.main()
