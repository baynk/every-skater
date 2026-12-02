"""Tests for check_quotes.py. Run: python3 -m unittest discover -s research"""
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import check_quotes as cq


class Extract(unittest.TestCase):
    def test_finds_straight_and_curly_quotes(self):
        md = 'He said "the board never sticks to it" and “wheels caught on the lip again”.'
        self.assertEqual(cq.quotes(md), ["the board never sticks to it", "wheels caught on the lip again"])

    def test_skips_short_labels(self):
        self.assertEqual(cq.quotes('the "Tailrace" name and "revert"'), [])

    def test_splits_on_ellipsis(self):
        self.assertEqual(
            cq.parts("The board has no weight to it… sterile, perfectly clean"),
            ["The board has no weight to it", "sterile, perfectly clean"])
        self.assertEqual(cq.parts("one two three [...] four five six"), ["one two three", "four five six"])

    def test_code_spans_are_not_quotes(self):
        self.assertEqual(cq.quotes('run `python3 "a very long quoted path here"` now'), [])

    def test_quotes_do_not_span_lines(self):
        self.assertEqual(cq.quotes('an inch mark 5" here\nand another 6" there'), [])


class Normalise(unittest.TestCase):
    def test_quote_marks_spaces_and_case(self):
        self.assertEqual(cq.norm("I’d  get\ncaught — on"), cq.norm("I'd get caught - on"))

    def test_bbcode_removed(self):
        self.assertEqual(cq.norm("[b]no weight[/b] at all"), cq.norm("no weight at all"))


class Find(unittest.TestCase):
    def test_missing_and_found(self):
        corpus = {"page a": cq.norm("My board never sticks to it, ever.")}
        self.assertEqual(cq.find("board never sticks to it", corpus), "page a")
        self.assertIsNone(cq.find("board always sticks to it", corpus))

    def test_all_parts_must_come_from_one_source(self):
        corpus = {"a": cq.norm("the board has no weight"), "b": cq.norm("perfectly clean landings")}
        self.assertIsNone(cq.find("the board has no weight… perfectly clean landings", corpus))


if __name__ == "__main__":
    unittest.main()
