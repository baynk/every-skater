#!/usr/bin/env python3
"""Is everybody of CC BY and CC BY-SA in the short credits (tools/deliver/credits.py), with a link, and is page_text.md's block what the program says today?

  .venv/bin/python -I tools/deliver/test_credits.py [--draft: what is unfinished in the page's text is only printed] [--page rounds/NN/page: an older app's facts and text] [-v]

Nothing here is shared with credits.py: the rows of SOURCES.md are read another way. Written before it.
"""
import json
import re
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PAGE = sys.argv.pop(sys.argv.index("--page") + 1) if "--page" in sys.argv else "deliver"
if "--page" in sys.argv:
    sys.argv.remove("--page")
TEXT, FACTS = ROOT / PAGE / "page_text.md", ROOT / PAGE / "facts.json"
SOURCES = ROOT / json.loads(FACTS.read_text(encoding="utf-8")).get("sources", "SOURCES.md")       # (of the app that is delivered)
DRAFT = "--draft" in sys.argv


def shipped():
    """Every borrowed thing in the game under a licence of the CC BY family: (title, author, licence, link), read line by line."""
    part, out = "", []
    for line in SOURCES.read_text(encoding="utf-8").splitlines():
        if line.startswith("# "):
            part = line
        if not line.startswith("| “") or part != "# Sources":
            continue
        m = re.match(r"\| “(.+?)”.*? \| ([^|]+) \| (CC[ -]BY[^|]*?) \| (https?://\S+) \|", line)
        if m:
            lic = re.match(r"CC[ -]BY(?:-SA)?[ -][\d.]+", m.group(3)).group(0)
            out.append((m.group(1), m.group(2).strip(), re.sub(r"^CC-BY-(?=\d)", "CC BY ", lic), m.group(4)))
    return out


class CreditsTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        r = subprocess.run([sys.executable, "-I", str(ROOT / "tools/deliver/credits.py"), "--sources", str(SOURCES)], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        cls.err = r.stderr.decode()
        cls.out = r.stdout.decode("utf-8")
        cls.rows = shipped()

    def test_it_runs(self):
        self.assertEqual(self.err, "")
        self.assertGreater(len(self.out), 2000)

    def test_as_many_as_sources_counts(self):
        """SOURCES.md's own table at its head counts the things of each licence (what came through a collection is counted there once, the collection is named too)."""
        told = {}
        for m in re.finditer(r"^\| \[(CC BY[^\]]*)\]\([^)]*\) \| (\d+) \|", SOURCES.read_text(encoding="utf-8"), re.M):
            told[m.group(1)] = int(m.group(2))
        self.assertEqual(len(told), 5)
        got = {}
        for t, a, lic, u in self.rows:
            got[lic] = got.get(lic, 0) + 1
        collection = [r for r in self.rows if r[0].startswith("FSD50K")]
        self.assertEqual(len(collection), 1)
        got["CC BY 4.0"] -= 1
        self.assertEqual(got, told)

    def test_everybody_is_there_with_a_link(self):
        for t, a, lic, u in self.rows:
            self.assertIn("“%s”" % t, self.out, t)
            for one in re.split(r"; ", a):
                self.assertIn(one, self.out, "%s of %s" % (one, t))
            self.assertIn(u, self.out, "the link of %s" % t)
        self.assertEqual(len(re.findall(r"“", self.out)), len(self.rows), "each once, and nothing else")

    def test_under_its_licence(self):
        """Every title stands under the heading of its licence, and the heading has the licence's link."""
        at = {}
        for m in re.finditer(r"^\*\*\[(CC BY[^\]]*)\]\((https://creativecommons\.org/licenses/[^)]+)\)\*\*", self.out, re.M):
            at[m.group(1)] = m.start()
            kind, ver = re.match(r"CC (BY(?:-SA)?) ([\d.]+)", m.group(1)).groups()
            self.assertEqual(m.group(2), "https://creativecommons.org/licenses/%s/%s/" % (kind.lower(), ver))
        self.assertEqual(sorted(at), sorted({r[2] for r in self.rows}))
        order = sorted(at, key=at.get)
        for t, a, lic, u in self.rows:
            i = self.out.index("“%s”" % t)
            here = [x for x in order if at[x] < i][-1]
            self.assertEqual(here, lic, t)

    def test_what_is_asked(self):
        """That it was changed, that nobody endorses it, what share-alike means here, and where the whole list is."""
        for w in ["changed", "endorse", "share-alike", "LICENSES.txt", "Godot Engine", "Andrea Calabró", "Carnegie Mellon"]:
            self.assertIn(w, self.out)

    def test_the_page_text_has_it(self):
        t = TEXT.read_text(encoding="utf-8")
        m = re.search(r"<!-- credits -->\n(.*?)<!-- /credits -->", t, re.S)
        self.assertTrue(m, "its place is there")
        self.assertEqual(m.group(1).strip(), self.out.strip(), "run tools/deliver/credits.py --into deliver/page_text.md")


class PageTextTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.t = TEXT.read_text(encoding="utf-8")
        cls.body = re.sub(r"<!-- (controls|credits) -->.*?<!-- /\1 -->", "", cls.t, flags=re.S)

    def test_what_it_is_called(self):
        name = json.loads(FACTS.read_text(encoding="utf-8"))["name"]
        self.assertRegex(self.t, r"(?m)^# %s$" % re.escape(name))
        if name != "Tailrace":
            self.assertNotRegex(self.body, r"(?<!app_userdata/)Tailrace(?! channel)")

    def test_it_is_short(self):
        own = re.sub(r"(?s)\[MAIN:[^\]]*\]|<!--.*?-->", "", self.body.split("## Controls")[0])
        n = len(re.findall(r"[A-Za-z0-9’'-]+", re.sub(r"(?m)^#.*$", "", own)))
        self.assertTrue(150 <= n <= 260, "%d words" % n)

    def test_nothing_is_open(self):
        left = re.findall(r"\[(?:MAIN|RYAN)\b[^\]]*|\? [GMk]B\b|it is not there", self.t)
        if DRAFT:
            print("\n%d things are open in the page's text" % len(left))
        else:
            self.assertEqual(left, [])

    def test_no_other_game_is_named(self):
        for w in ["Tony Hawk", "THPS", "Pro Skater", "Skate 3", "Skater XL", "Session:", "Skate.", "OlliOlli", "Thrasher", "Vans", "EA "]:
            self.assertNotIn(w, self.body, w)

    def test_nobody_is_named_who_is_no_author(self):
        for w in ["Ryan", "Wright", "Every Consulting", "/Users/", "@", "Claude", "Anthropic"]:
            self.assertNotIn(w, self.body, w)

    def test_nothing_loud(self):
        self.assertNotIn("!", re.sub(r"<!--.*?-->", "", self.body, flags=re.S))
        self.assertFalse(re.findall("[\U0001F000-\U0001FAFF☀-➿]", self.t), "no emoji")
        for w in ["awe-inspiring", "stunning", "breathtaking", "ultimate", "immersive", "epic", "next-level", "revolutionary", "amazing", "best ", "unique"]:
            self.assertNotIn(w, self.body.lower(), w)

    def test_what_somebody_has_to_know(self):
        for w in ["macOS 13", "Open Anyway", "notarized", "keyboard", "gamepad", "Windows"]:
            self.assertIn(w, self.t, w)

    def test_the_numbers_are_the_levels(self):
        """Counted from the level's own file, not asked of the game."""
        import json
        m = json.loads((ROOT / "game/level/meta.json").read_text(encoding="utf-8"))
        goals = len(re.findall(r'(?m)^\t\{"id": "', (ROOT / "game/src/game/goals.gd").read_text(encoding="utf-8")))
        s = re.search(r"<!-- counts -->\n(.*?)<!-- /counts -->", self.t, re.S).group(1)
        for k, v in {"districts": len([z for z in m["zones"] if z.get("area")]), "obstacles": len(m["groups"]), "gaps": len({g["name"] for g in m["gaps"]}), "goals": goals}.items():
            self.assertRegex(s, r"\b%d %s" % (v, k), k)

    def test_the_controls_are_there(self):
        m = re.search(r"<!-- controls -->\n(.*?)<!-- /controls -->", self.t, re.S)
        self.assertTrue(m)
        for w in ["Pop", "Flip", "Grab", "Lock", "Turn", "Steer", "Tab"]:
            self.assertIn(w, m.group(1), w)


if __name__ == "__main__":
    unittest.main(argv=[x for x in sys.argv if x != "--draft"])
