#!/usr/bin/env python3
"""Is INSTRUCTIONS.txt what somebody needs who got the zip and nothing else, and is it what the facts and the game say today?

  .venv/bin/python -I tools/deliver/test_instructions.py [--file PATH] [--answers JSON of facts.gd] [--facts PATH] [--draft] [-v]

Nothing here is shared with tools/deliver/instructions.py. Written before it.
"""
import argparse
import json
import re
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ARGS = argparse.Namespace(file=str(ROOT / "deliver/INSTRUCTIONS.txt"), answers="", facts=str(ROOT / "deliver/facts.json"), draft=False)


class InstructionsTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.raw = Path(ARGS.file).read_text(encoding="utf-8")
        cls.t = re.sub(r"\s+", " ", cls.raw)
        cls.g = json.loads(Path(ARGS.answers).read_text(encoding="utf-8")) if ARGS.answers else None
        cls.facts = json.loads(Path(ARGS.facts).read_text(encoding="utf-8"))

    def test_it_is_plain_text(self):
        self.assertTrue(self.raw.startswith(self.facts["name"].upper() + "\n"))
        for i, line in enumerate(self.raw.split("\n")):
            self.assertLessEqual(len(line), 80, "line %d" % (i + 1))
            self.assertEqual(line, line.rstrip(), "line %d" % (i + 1))
        for mark in ("**", "](", "<", "{", "}"):
            self.assertNotIn(mark, re.sub(r"\[MAIN:[^\]]*\]", "", self.raw), mark)
        self.assertFalse(re.findall("[\U0001F000-\U0001FAFF☀-➿]", self.raw), "no emoji")

    def test_what_comes_first_comes_first(self):
        name = self.facts["name"]
        order = ["Double-click %s.zip" % name.replace(" ", "-"), "Double-click %s. " % name, "The first start", "Press Enter", "If macOS does not open it", "Open Anyway", "What it runs on", "A Mac with macOS 13", "Where it keeps things", "into the Trash", "The keys"]
        at = [self.t.find(w) for w in order]
        self.assertNotIn(-1, at, dict(zip(order, at)))
        self.assertEqual(at, sorted(at), dict(zip(order, at)))

    def test_the_steps_past_gatekeeper(self):
        for w in ["notarized", "Not Opened", "Press Done", "System Settings", "Privacy & Security", "Open Anyway", "about an hour", "password", "macOS 15", "macOS 13 and 14"]:
            self.assertIn(w, self.t, w)

    def test_where_the_saves_lie_and_how_it_goes_away(self):
        for w in ["Library/Application Support/Godot/app_userdata/Tailrace", "Go to Folder", "Trash"]:
            self.assertIn(w, self.t, w)

    def test_what_it_is_called(self):
        """It was called Tailrace until 29 November 2026; what was saved then lies where it lay."""
        name = self.facts["name"]
        if name == "Tailrace":
            self.skipTest("of an app of that name")
        self.assertIn("called Tailrace", self.t[:900])
        self.assertIn("29 November 2026", self.t[:900])
        for old in ("Tailrace.zip", "Tailrace.app", "double-click Tailrace", "click Tailrace", "put Tailrace", "about Tailrace", "“Tailrace” Not"):
            self.assertNotIn(old, self.t)
        self.assertIn("click %s, Show Package Contents" % name, self.t)

    def test_every_step_of_the_facts_is_in_it(self):
        g = self.facts["game"]
        for x in g["steps"] + g["asks"]["text"] + g["needs"]["text"] + g["keeps"]["text"]:
            x = x if isinstance(x, str) else x["text"]
            x = re.sub(r"\*([^*\n]+)\*", r"\1", x)
            x = re.sub(r"\s+", " ", x)
            # (what is put in from the game: either side of it)
            for piece in re.split(r"\{\w+\}", x):
                self.assertIn(piece.strip(), self.t, piece)

    def test_the_keys_are_the_games(self):
        if not self.g:
            self.skipTest("no --answers")
        c = self.g["controls"]
        for r in c["rows"]:
            self.assertIn(re.sub(r"\s+", " ", r["hold"]), self.t)
        for m in c["more"]:
            self.assertIn(m["what"], self.t)
        for x in c["tricks"]:
            self.assertIn(x["what"], self.t)
            for line in x["lines"]:
                for p in line:
                    if "words" in p:
                        self.assertIn(p["words"].strip(), self.t, x["what"])
        for w in c["wheels"]:
            for n in w["names"]:
                if n:
                    self.assertIn(n, self.t)
        for x in (c.get("recipes") or {}).get("grinds", []):
            self.assertIn(x["what"], self.t)

    def test_the_grind_is_told(self):
        """What Ryan asked on Nov 29: how to grind, which grind, where to look it up, how it is switched off."""
        for w in ["Grind help", "Prompts", "lipslide's is for coming down", "How to do it", "Tricks you can do now", "stands until you push"]:
            self.assertIn(w, self.t, w)

    def test_nothing_is_open(self):
        left = re.findall(r"\[(?:MAIN|RYAN)\b[^\]]*|\? [GMk]B\b|it is not there", self.t)
        if ARGS.draft:
            print("\n%d things are open" % len(left))
        else:
            self.assertEqual(left, [])


if __name__ == "__main__":
    ap = argparse.ArgumentParser(add_help=False)
    for k in ("file", "answers", "facts"):
        ap.add_argument("--" + k, default=getattr(ARGS, k))
    ap.add_argument("--draft", action="store_true")
    known, rest = ap.parse_known_args()
    for k in ("file", "answers", "facts", "draft"):
        setattr(ARGS, k, getattr(known, k))
    unittest.main(argv=[sys.argv[0]] + rest)
