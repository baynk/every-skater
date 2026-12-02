#!/usr/bin/env python3
"""Tests for the lists of openly licensed footage (written before the part of open_sources.py that writes them).

  .venv/bin/python -I tools/track/tests/test_sources.py
"""
import glob
import json
import os
import re
import sys
import unittest
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import fetch_look
import open_sources as src

ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OPEN = os.path.join(ROOT, "refs", "clips", "open")
KEYS = sorted(d for d in os.listdir(OPEN) if os.path.isdir(os.path.join(OPEN, d)))
ALLOWED = re.compile(r"^(CC0|CC BY(-SA)? [0-9.]+( nl)?|Public domain.*)$")


def text(*path):
    with open(os.path.join(ROOT, *path)) as f:
        return f.read()


def segments():
    for p in sorted(glob.glob(os.path.join(ROOT, "research", "track", "*.json"))):
        r = json.loads(text(p))
        if "frames" in r:
            yield r


class TestWords(unittest.TestCase):
    def test_size_rate_length_volume(self):
        """As in refs/clips/README.md: 1920x1080, 25 fps, 22 s, -21.1 dB."""
        self.assertEqual(src.tech(dict(w=1920, h=1080, fps=25.0, secs=21.9, db=-21.12)), "1920x1080, 25 fps, 22 s, -21.1 dB")
        self.assertEqual(src.tech(dict(w=480, h=360, fps=14.99, secs=36.4, db=None)), "480x360, 15 fps, 36 s, no sound")

    def test_a_phone_film_lying_on_its_side(self):
        j = dict(streams=[dict(codec_type="video", width=1920, height=1080, avg_frame_rate="30000/1001", side_data_list=[dict(rotation=-90)])], format=dict(duration="10.1"))
        t = src.from_probe(j)
        self.assertEqual((t["w"], t["h"]), (1080, 1920))
        self.assertAlmostEqual(t["fps"], 29.97, 2)
        self.assertAlmostEqual(t["secs"], 10.1)
        self.assertFalse(t["sound"])

    def test_oblong_pixels(self):
        """Size as shown: 720x576 with 16:15 pixels is 768x576."""
        j = dict(streams=[dict(codec_type="video", width=720, height=576, sample_aspect_ratio="16:15", avg_frame_rate="25/1"), dict(codec_type="audio")], format=dict(duration="51.8"))
        t = src.from_probe(j)
        self.assertEqual((t["w"], t["h"]), (768, 576))
        self.assertTrue(t["sound"])

    def test_rate_not_given(self):
        """Some Ogg films give no average rate, only the one they are coded at."""
        j = dict(streams=[dict(codec_type="video", width=384, height=288, avg_frame_rate="0/0", r_frame_rate="25/1")], format=dict(duration="68.4"))
        self.assertEqual(src.from_probe(j)["fps"], 25.0)

    def test_mean_volume(self):
        self.assertEqual(src.mean_volume("[Parsed_volumedetect_0 @ 0x1] n_samples: 5\n[Parsed_volumedetect_0 @ 0x1] mean_volume: -21.1 dB\n"), -21.1)
        self.assertIsNone(src.mean_volume("nothing"))


class TestDownloads(unittest.TestCase):
    """Every download has its own directory, says where it came from, and is under a licence that was asked for."""

    def test_each_says_where_it_came_from(self):
        for k in KEYS:
            s = src.source(k)
            self.assertTrue(s["page"].startswith(("https://commons.wikimedia.org/", "https://archive.org/details/")), k)
            self.assertTrue(s["author"], k)
            self.assertRegex(src.words(s["licence"]), ALLOWED, k)
            self.assertNotRegex(json.dumps([s["licence"], s.get("licence_url")]), r"(?i)\b(nc|nd)\b|-nc|-nd", k)

    def test_photographs_one_by_one(self):
        for k in KEYS:
            for n, p in src.source(k).get("photos", {}).items():
                self.assertRegex(p["licence"], ALLOWED, f"{k} {n}")
                self.assertTrue(p["page"].endswith(f"{int(n):05d}.jpg"), f"{k} {n}")


class TestReadme(unittest.TestCase):
    """refs/clips/open/README.md: the same table as refs/clips/README.md."""

    @classmethod
    def setUpClass(cls):
        cls.text = text("refs", "clips", "open", "README.md")
        cls.rows = [[c.strip() for c in line.strip().strip("|").split("|")] for line in cls.text.splitlines() if line.startswith("| `")]

    def test_same_columns(self):
        head = next(line for line in text("refs", "clips", "README.md").splitlines() if line.startswith("| File"))
        self.assertIn(head, self.text)
        for r in self.rows:
            self.assertEqual(len(r), 4, r)

    def test_every_file_is_in_it(self):
        named = {r[0].strip("`") for r in self.rows}
        for k in KEYS:
            films = [f for f in os.listdir(os.path.join(OPEN, k)) if f.lower().endswith((".webm", ".ogv", ".mpg", ".mpeg", ".mp4", ".mov", ".avi", ".gif"))]
            for n in ([f"{k}/{f}" for f in films] or [k + "/"]):
                self.assertIn(n, named)
        self.assertEqual(len(named), len(self.rows))

    def test_every_row_gives_page_author_and_licence(self):
        for r in self.rows:
            s = src.source(r[0].strip("`").split("/")[0])
            self.assertIn(f"]({s['page']}), ", r[3])
            self.assertTrue(r[3].endswith(", " + src.words(s["licence"])), r)
            self.assertIn(src.name_of(s["author"]), r[3])
            self.assertGreater(len(r[2]), 8, r)

    def test_numbers_look_like_numbers(self):
        for r in self.rows:
            self.assertRegex(r[1], r"^(\d+x\d+, [1-9]\d* fps, \d+ s, (no sound|-\d+\.\d dB)|\d+ photographs, \d+x\d+, no sound)$", r)


class TestOpenSources(unittest.TestCase):
    """research/track/OPEN_SOURCES.md: page, author, licence of everything, and the credits to give."""

    @classmethod
    def setUpClass(cls):
        cls.text = text("research", "track", "OPEN_SOURCES.md")

    def test_every_download_is_listed(self):
        for k in KEYS:
            s = src.source(k)
            line = [x for x in self.text.splitlines() if x.startswith(f"| `open/{k}`")]
            self.assertEqual(len(line), 1, k)
            self.assertIn(s["page"], line[0], k)
            self.assertIn(src.name_of(s["author"]), line[0], k)
            self.assertIn(src.words(s["licence"]), line[0], k)

    def test_every_open_segment_is_listed_with_its_page(self):
        for r in segments():
            if not r["source"]["open_licence"]:
                self.assertNotRegex(self.text, rf"`{r['name']}`")
                continue
            line = [x for x in self.text.splitlines() if x.startswith("| `") and f"`{r['name']}`" in x]
            self.assertEqual(len(line), 1, r["name"])
            self.assertIn(r["source"]["credit"]["page"], line[0], r["name"])

    def test_every_film_used_has_a_credit_line(self):
        part = self.text.split("## Whom to credit", 1)[1].split("\n## ", 1)[0]
        for r in segments():
            c = r["source"]["credit"]
            if c:
                self.assertTrue(any(c["author"] in x and c["licence"] in x and c["page"] in x for x in part.splitlines()), c)

    def test_share_alike_is_pointed_out(self):
        self.assertRegex(self.text, r"(?i)share.?alike")


class TestRecord(unittest.TestCase):
    """research/track/open_sources.json: what every page said, word for word, where git keeps it (git leaves refs/clips out)."""

    def test_the_same_as_beside_the_downloads(self):
        j = json.loads(text("research", "track", "open_sources.json"))
        self.assertEqual(sorted(j), KEYS)
        for k in KEYS:
            self.assertEqual(j[k], src.source(k), k)


class TestLook(unittest.TestCase):
    """Films looked at and not kept can be fetched again, the very same file."""

    def test_the_file_with_the_same_checksum(self):
        files = [dict(name="a.mp4", md5="1" * 32), dict(name="b c.ogv", md5="2" * 32), dict(name="no_sum.txt")]
        self.assertEqual(fetch_look.pick(files, "2" * 32), "b c.ogv")
        self.assertIsNone(fetch_look.pick(files, "3" * 32))

    def test_every_film_has_one(self):
        self.assertEqual(len(fetch_look.LOOK), 34)
        for item, (name, md5) in fetch_look.LOOK.items():
            self.assertRegex(item, r"^[A-Za-z0-9_-]+$")
            self.assertRegex(name, r"^a\.(mp4|avi|mov|ogv|m4v)$")
            self.assertRegex(md5, r"^[0-9a-f]{32}$")


if __name__ == "__main__":
    unittest.main(verbosity=1)
