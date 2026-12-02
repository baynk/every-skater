#!/usr/bin/env python3
"""rounds/04/complaints.md is what tools/deliver/complaints.py says today, and its numbers are the ones in the files it names (looked up another way)."""
import json
import re
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


class T(unittest.TestCase):
    def setUp(self):
        self.paper = (ROOT / "rounds/04/complaints.md").read_text(encoding="utf-8")

    def test_it_is_what_the_program_says(self):
        r = subprocess.run([sys.executable, "-I", str(ROOT / "tools/deliver/complaints.py"), "--print"], capture_output=True, text=True)
        self.assertEqual(r.stderr, "")
        self.assertEqual(r.stdout, self.paper)

    def test_all_five_are_there_with_their_state(self):
        rows = [l for l in self.paper.split("\n") if re.match(r"\| \d\. ", l)]
        self.assertEqual(len(rows), 5)
        for l in rows:
            self.assertRegex(l, r"\*\*(met|partly met|not met|not shown)\*\* \|$")
        asked = (ROOT / "research/complaints.md").read_text(encoding="utf-8")
        for n, w in enumerate(["Ramps that go where they point", "Falls that are fair, named, heavy and quick", "Nothing stops you without a visible reason", "A score a bot could not loop", "A low camera that still shows the landing"], 1):
            self.assertIn("%d. **%s" % (n, w.split(",")[0]), asked.replace("**\n", "** "), w)
            self.assertTrue(rows[n - 1].startswith("| %d. %s" % (n, w.split(" (")[0])), rows[n - 1][:80])

    def test_its_numbers(self):
        cam = json.loads((ROOT / "rounds/03/measured/camera.json").read_text())["result"]
        self.assertIn("%.1f %%" % (100 * cam["landing_in_frame"]), self.paper)
        self.assertIn("%.2f m behind" % cam["distance"], self.paper)
        g = None
        for d in ("rounds/03/prover", "work/wt/prover/rounds/03/prover"):
            p = ROOT / d / "after_c/glance.txt"
            if p.exists():
                g = p.read_text(encoding="utf-8")
                break
        self.assertIsNotNone(g)
        line = [l for l in g.split("\n") if "cannot see why" in l][0]
        for word, n in (("stopped", "stopped (\\d+)"), ("turned in passing", "turned in passing (\\d+)")):
            self.assertIn("%s %s" % (re.search(n, line).group(1), word), self.paper)

    def test_what_is_not_measured_is_said(self):
        self.assertIn("was never measured", self.paper)
        self.assertIn("was not run", self.paper)


if __name__ == "__main__":
    unittest.main()
