#!/usr/bin/env python3
"""Does index.html hold what the brief asks for, is it one file that needs no network, and is what it says so?

  .venv/bin/python -I tools/deliver/test_page.py                  index.html in the project's folder
  ... --page PATH  --facts PATH  --game work/snap/NAME  --draft   another page, the facts it was made of; a frozen copy of the game; what is unfinished is only printed
  ... -v, -k WORD                                                 as in unittest

Nothing here is shared with tools/deliver/page.py, which writes the page. Written before it.
"""
import argparse
import base64
import html.parser
import json
import os
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from urllib.parse import unquote

ROOT = Path(__file__).resolve().parents[2]
ARGS = argparse.Namespace(page=str(ROOT / "index.html"), facts=str(ROOT / "deliver/facts.json"), game=str(ROOT / "game"), draft=False)
UNFINISHED = r"\[(?:MAIN|RYAN)\b[^\]]{0,300}|\? [GMk]B\b|it is not there\b|\bstand-?in[_-]?\w*\.jpg"
VOID = {"area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "source", "track", "wbr"}
INLINE = {"a", "b", "strong", "span", "kbd", "wbr", "i", "mark"}
LOADS = {"img": ["src", "srcset"], "script": ["src"], "link": ["href"], "source": ["src", "srcset"], "video": ["src", "poster"], "audio": ["src"], "iframe": ["src"],
         "object": ["data"], "embed": ["src"], "use": ["href", "xlink:href"], "image": ["href", "xlink:href"], "track": ["src"], "input": ["src"], "form": ["action"]}


class Reader(html.parser.HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.stack, self.faults, self.tags, self.text, self.heads, self.css = [], [], [], [], [], ""
        self.ids, self._quiet, self._svg, self.svgs = [], 0, None, []

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        self.tags.append((tag, a))
        if tag not in INLINE:
            self.text.append(" ")
        if "id" in a:
            self.ids.append(a["id"])
        if tag in ("style", "script"):
            self._quiet += 1
        if tag not in VOID:
            self.stack.append(tag)
        if tag == "svg":
            self._svg = {"attrs": a, "title": False}
        if tag == "title" and self._svg is not None:
            self._svg["title"] = True
        if tag in ("h1", "h2", "h3"):
            self.heads.append([tag, ""])

    def handle_startendtag(self, tag, attrs):
        self.tags.append((tag, dict(attrs)))

    def handle_endtag(self, tag):
        if tag in VOID:
            return
        if not self.stack or self.stack[-1] != tag:
            self.faults.append("</%s> closes <%s>" % (tag, self.stack[-1] if self.stack else "nothing"))
        if tag in self.stack:
            while self.stack and self.stack.pop() != tag:
                pass
        if tag in ("style", "script"):
            self._quiet -= 1
        if tag == "svg" and self._svg is not None:
            self.svgs.append(self._svg)
            self._svg = None

    def handle_data(self, data):
        if self._quiet:
            if self.stack and self.stack[-1] == "style":
                self.css += data
            return
        self.text.append(data)
        if self.heads and any(t in ("h1", "h2", "h3") for t in self.stack):
            self.heads[-1][1] += data


def words(s):
    return re.sub(r"\s+", " ", s).strip()


def luminance(h):
    c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    c = [x / 12.92 if x <= 0.03928 else ((x + 0.055) / 1.055) ** 2.4 for x in c]
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]


def contrast(a, b):
    x, y = sorted([luminance(a), luminance(b)], reverse=True)
    return (x + 0.05) / (y + 0.05)


class PageTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.path = Path(ARGS.page).resolve()
        cls.raw = cls.path.read_text(encoding="utf-8")
        cls.r = Reader()
        cls.r.feed(cls.raw)
        cls.text = words("".join(cls.r.text))
        cls.facts = json.loads(Path(ARGS.facts).read_text(encoding="utf-8"))
        with tempfile.TemporaryDirectory() as d:
            out = os.path.join(d, "game.json")
            subprocess.run(["godot", "--headless", "--path", ARGS.game, "-s", str(ROOT / "tools/deliver/facts.gd"), "--", "--out", out], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=600)
            cls.game = json.loads(Path(out).read_text(encoding="utf-8"))

    def link(self, pred):
        return [a for t, a in self.r.tags if t == "a" and pred(a.get("href", ""))]

    # ---- one file, nothing from anywhere else

    def test_it_is_well_made(self):
        self.assertTrue(self.raw.lower().startswith("<!doctype html>"))
        self.assertEqual(self.r.faults, [])
        self.assertEqual(self.r.stack, [])
        self.assertEqual(len(self.r.ids), len(set(self.r.ids)), "ids are there once")
        h = [a for t, a in self.r.tags if t == "html"]
        self.assertTrue(h and h[0].get("lang") == "en")
        metas = [a for t, a in self.r.tags if t == "meta"]
        self.assertTrue(any(a.get("charset", "").lower() == "utf-8" for a in metas))
        self.assertTrue(any(a.get("name") == "viewport" and "width=device-width" in a.get("content", "") for a in metas))
        self.assertTrue(any(a.get("name") == "color-scheme" and "dark" in a.get("content", "") and "light" in a.get("content", "") for a in metas))
        self.assertIn("<title>%s</title>" % self.facts["name"], self.raw)

    def test_no_script(self):
        self.assertFalse([1 for t, _ in self.r.tags if t == "script"])
        self.assertFalse([k for _, a in self.r.tags for k in a if k.startswith("on")], "nothing runs on an event")
        self.assertFalse(self.link(lambda h: h.lower().startswith("javascript:")))

    def test_nothing_is_fetched(self):
        for t, a in self.r.tags:
            for k in LOADS.get(t, []):
                v = a.get(k)
                if v is None:
                    continue
                self.assertFalse(re.match(r"(?i)(https?:)?//", v), "%s %s=%s" % (t, k, v[:80]))
                self.assertFalse(v.startswith("/"), "a path of this Mac alone: %s" % v[:80])
                if not v.startswith(("data:", "#")):
                    self.assertTrue((self.path.parent / unquote(v)).exists(), "%s is there" % v)
        for u in re.findall(r"url\(\s*['\"]?([^)'\"]+)", self.r.css):
            self.assertTrue(u.startswith("data:"), u[:80])
        self.assertNotIn("@import", self.r.css)
        self.assertFalse([1 for t, a in self.r.tags if t == "link" and a.get("rel") in ("preconnect", "dns-prefetch", "stylesheet", "preload")])
        # only the film and the game lie beside it
        local = [a["href"] for a in self.link(lambda h: h and not re.match(r"(?i)https?://|#|mailto:", h))]
        for h in local:
            self.assertTrue((self.path.parent / unquote(h)).exists(), "%s is there" % h)

    def test_it_is_set_in_the_games_type(self):
        faces = re.findall(r"@font-face\s*{([^}]*)}", self.r.css)
        self.assertGreaterEqual(len(faces), 3)
        for f in faces:
            m = re.search(r"url\(\s*['\"]?data:font/(woff2?|ttf);base64,([A-Za-z0-9+/=]+)", f)
            self.assertTrue(m, f[:100])
            head = base64.b64decode(m.group(2)[:16])
            self.assertIn(head[:4], (b"wOFF", b"wOF2", b"\0\1\0\0"))
            self.assertIn("DINish", f)
        self.assertIn("SIL Open Font License", self.raw + self.text, "with its licence")
        self.assertIn("The DINish Project Authors", self.raw)
        for k, c in self.game["colours"].items():
            if k in ("cream", "dark", "rust"):
                self.assertIn(c, self.raw.lower(), "the game's %s" % k)

    def test_pictures_are_said_in_words_too(self):
        imgs = [a for t, a in self.r.tags if t == "img"]
        self.assertGreaterEqual(len(imgs), 2, "there are pictures of the game")
        for a in imgs:
            self.assertGreater(len(a.get("alt", "")), 15, str(a)[:120])
            self.assertTrue(a.get("width") and a.get("height"), "the page does not jump: %s" % a.get("alt"))
        for s in self.r.svgs:
            self.assertTrue(s["title"] or s["attrs"].get("aria-hidden") == "true", "a drawing has a name")

    def test_it_is_not_heavy(self):
        self.assertLess(len(self.raw.encode()), 12_000_000)

    # ---- what the brief asks for

    def test_every_part_is_there(self):
        h = [words(t).lower() for k, t in self.r.heads if k in ("h1", "h2")]
        self.assertEqual(h[0], self.facts["name"].lower())
        for w in ["play", "controls", "built", "round", "behind", "credits"]:
            self.assertTrue(any(w in x for x in h), "%s: %s" % (w, h))
        order = [next(i for i, x in enumerate(h) if w in x) for w in ["play", "controls", "built", "round", "behind", "credits"]]
        self.assertEqual(order, sorted(order))

    def test_what_it_is_called(self):
        """It was called Tailrace until 29 November 2026. A page that has the new name says so, near its top, and gives a zip of that name; nothing on it still calls the app by the old one."""
        name = self.facts["name"]
        if name == "Tailrace":
            self.skipTest("the page of an app of that name")
        top = self.text[:self.text.index("The film as a file")]
        self.assertIn("called Tailrace", top)
        self.assertIn("29 November 2026", top)
        z = self.link(lambda h: unquote(h).endswith(".zip"))
        self.assertEqual(os.path.basename(unquote(z[0]["href"])), name.replace(" ", "-") + ".zip")
        self.assertIn("Double-click %s.zip." % name.replace(" ", "-"), self.text)
        for old in ("Tailrace.zip", "Tailrace.app", "double-click Tailrace", "click Tailrace", "put Tailrace", "about Tailrace", "“Tailrace” Not"):
            self.assertNotIn(old, self.text)

    def test_the_film(self):
        v = [a for t, a in self.r.tags if t == "video"]
        self.assertEqual(len(v), 1)
        self.assertIn("controls", v[0])
        self.assertIn("playsinline", v[0])
        self.assertEqual(v[0].get("preload"), "metadata")
        self.assertTrue(v[0].get("poster", "").startswith("data:image/jpeg;base64,"), "a picture before it runs")
        self.assertTrue(v[0].get("width") and v[0].get("height"))
        self.assertNotIn("autoplay", v[0])
        src = [a for t, a in self.r.tags if t == "source"]
        self.assertTrue(src and src[0]["type"] == "video/mp4")
        f = self.path.parent / unquote(src[0]["src"])
        self.assertGreater(f.stat().st_size, 10_000_000)
        self.assertTrue(self.link(lambda h: unquote(h) == unquote(src[0]["src"])), "and as a link, for who cannot see it here")
        p = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "stream=codec_type,codec_name:format=duration", "-of", "json", str(f)], stdout=subprocess.PIPE)
        d = json.loads(p.stdout)
        kinds = {s["codec_type"]: s["codec_name"] for s in d["streams"]}
        self.assertEqual(kinds.get("video"), "h264")
        self.assertEqual(kinds.get("audio"), "aac", "with its sound")
        self.assertGreater(float(d["format"]["duration"]), 118.0, "a whole run")

    def test_the_game(self):
        z = self.link(lambda h: unquote(h).endswith(".zip"))
        self.assertTrue(z, "the game is linked")
        f = self.path.parent / unquote(z[0]["href"])
        n = f.stat().st_size
        self.assertIn("%d MB" % round(n / 1e6), self.text, "its size is said")
        for w in ["double-click", "Apple", "Privacy", "Open Anyway", "macOS"]:
            self.assertIn(w.lower(), self.text.lower(), w)

    def test_what_has_to_be_known_first(self):
        """For whoever got the zip and nothing else: how macOS is told to open it, where its files are, how it goes away again, what it does not run on."""
        t = self.text
        for w in ["notarized", "about an hour", "Press Done", "macOS 15", "macOS 13 and 14", "Application Support/Godot/app_userdata/Tailrace", "Trash", "Go to Folder", "Windows", "Apple silicon", "Intel"]:
            self.assertIn(w, t, w)
        self.assertIn(self.game["controls"]["pages"]["help_key"], [words(x) for x in re.findall(r"<kbd[^>]*>(.*?)</kbd>", self.raw)], "the key to the controls in the game")

    def test_the_controls_are_the_games(self):
        c = self.game["controls"]
        caps = [words(x) for x in re.findall(r"<kbd[^>]*>(.*?)</kbd>", self.raw)]
        self.assertIn(c["head"], self.text)
        for r in c["rows"]:
            self.assertIn(words(r["hold"]), self.text)
            self.assertIn(words(r["let_go"]), self.text)
            for k in r["keys"] + r["pad"]:
                self.assertIn(k, caps, "%s of %s is drawn" % (k, r["what"]))
        for m in c["more"]:
            self.assertIn(m["what"], self.text)
            for k in m["keys"] + m["pad"]:
                self.assertIn(m["before"] + k if m["before"] else k, caps, "%s of %s is drawn" % (k, m["what"]))
        self.assertIn(words(c["late"]), self.text)
        self.assertEqual(len([s for s in self.r.svgs if s["title"]]), len(c["wheels"]))
        for w in c["wheels"]:
            for n in w["names"]:
                if n:
                    self.assertIn(n, self.text)

    def gd(self, rel):
        return (Path(ARGS.game) / rel).read_text(encoding="utf-8")

    def test_every_trick_the_simulation_knows_is_there(self):
        """Read from the simulation's own lists, whatever the game's pages show of them."""
        sim = self.gd("src/sim/skater_sim.gd")
        n = {}
        for what in ("FLIPS", "GRABS", "GRINDS"):
            block = re.search(r"const %s := \{(.*?)\n\}" % what, sim, re.S).group(1)
            n[what] = re.findall(r'\{"name": "([^"]+)"', block)
        self.assertEqual({k: len(v) for k, v in n.items()}, {"FLIPS": 8, "GRABS": 8, "GRINDS": 10})
        for v in n.values():
            for t in v:
                self.assertIn(t.lower().replace(" grind", ""), self.text.lower(), t)

    def test_a_wheel_says_what_the_stick_picks(self):
        """A flip and a grab on the wheels, read in the simulation: forward and left, back and right."""
        w = {x["head"].split()[0]: x["names"] for x in self.game["controls"]["wheels"]}
        self.assertEqual(sorted(w), ["Flip", "Grab", "Lock"])
        # (the middle, then clockwise from forward)
        self.assertEqual((w["Flip"][0], w["Flip"][8], w["Flip"][4], w["Flip"][5]), ("Kickflip", "Hardflip", "Laser Flip", "Pop Shove-It"))
        self.assertEqual((w["Grab"][0], w["Grab"][4], w["Grab"][6], w["Grab"][1]), ("Indy", "Method", "Stalefish", "Nosegrab"))
        self.assertEqual((w["Lock"][0], w["Lock"][1], w["Lock"][5], w["Lock"][6]), ("50-50", "Nosegrind", "5-0", "Tailslide"))
        self.assertIn("Feeble", w["Lock"][4])
        self.assertTrue(all(len(x) == 9 for x in w.values()))

    def test_how_each_trick_is_done_is_there(self):
        """The game's own page of how it is done (Screens.TRICKS), with the keys in it."""
        names = re.findall(r'^\t\["([^"]+)", \[\[', self.gd("src/ui/screens.gd").split("const TRICKS := [")[1].split("\n]\n")[0], re.M)
        self.assertGreater(len(names), 8)
        t = self.game["controls"]["tricks"]
        self.assertEqual([x["what"] for x in t], names)
        caps = [words(x) for x in re.findall(r"<kbd[^>]*>(.*?)</kbd>", self.raw)]
        for x in t:
            self.assertIn(x["what"], self.text)
            for line in x["lines"]:
                for p in line:
                    if "words" in p:
                        self.assertIn(words(p["words"]), self.text, x["what"])
                    for k in p.get("keys", []) + p.get("pad", []):
                        self.assertIn(k, caps, "%s of %s is drawn" % (k, x["what"]))

    def test_the_recipes_are_there_when_the_game_has_them(self):
        """Which keys make which grind, for an edge on either side (src/ui/recipes.gd, with the grind help)."""
        has = (Path(ARGS.game) / "src/ui/recipes.gd").exists()
        c = self.game["controls"]
        self.assertEqual(bool(c.get("recipes")), has)
        if not has:
            return
        names = re.findall(r'\["([^"]+)", "[a-z0-9]+"\]', self.gd("src/ui/recipes.gd").split("const EDGE :=")[1])
        self.assertGreater(len(names), 7)
        self.assertEqual([x["what"] for x in c["recipes"]["grinds"]], names)
        caps = [words(x) for x in re.findall(r"<kbd[^>]*>(.*?)</kbd>", self.raw)]
        for x in c["recipes"]["grinds"]:
            self.assertIn(x["what"], self.text)
            for side in ("left", "right"):
                for k in x[side]:
                    self.assertIn(k, caps, "%s of %s is drawn" % (k, x["what"]))
        tail = [x for x in c["recipes"]["grinds"] if x["what"] == "Tailslide"][0]
        self.assertEqual((sorted(tail["left"]), sorted(tail["right"])), (["D", "S"], ["A", "S"]), "back and away from the edge")

    def test_the_words_of_the_first_minutes_are_the_games(self):
        """The grind help, the prompt at an edge, the two pages behind Tab, the first lessons: as the game says them, read from its files."""
        keys = self.game["controls"]["pages"]
        fill = lambda t: re.sub(r"\{(pop|lock)\}", lambda m: keys[m.group(1) + "_key"], t).replace("{push}", "%s or %s" % (keys["fwd_key"], keys["push_key"])).replace("{pushkey}", keys["push_key"]).replace("\\n", " ")
        lessons = re.findall(r'^\t\["(\w+)", "\w*", "([^"]+)"\]', self.gd("src/ui/coach.gd").split("const LESSONS := [")[1].split("\n]\n")[0], re.M)
        self.assertGreater(len(lessons), 8)
        self.assertIn(words(fill(lessons[0][1])), self.text, "the first lesson")
        self.assertIn(words(fill(dict(lessons)["lock"])), self.text, "the lesson of the first grind")
        self.assertIn(re.search(r'^const SAFE := "([^"]+)"', self.gd("src/ui/hud.gd"), re.M).group(1), self.text, "when a line is safe")
        for o in ("Grind help", "Prompts", "He pushes"):
            self.assertIn('"text": "%s"' % o, self.gd("src/ui/options.gd"))
            self.assertIn(o, self.text, o)
        for leaf in ("How to do it", "Tricks you can do now"):
            self.assertIn('"%s"' % leaf, self.gd("src/ui/screens.gd"))
            self.assertIn(leaf, self.text, leaf)
        late = re.search(r'^const LATE := \[([^\]]*)\]', self.gd("src/ui/recipes.gd"), re.M).group(1)
        self.assertEqual(late, '"lip"', "only the lipslide's direction comes later")
        self.assertIn("the lipslide's is for coming down", self.text)

    def test_everybody_is_thanked(self):
        """Every word of CREDITS.txt, in its order."""
        src = (Path(ARGS.game) / "CREDITS.txt").read_text(encoding="utf-8")
        src = re.sub(r"(?m)^# ", "", src)
        plain = re.sub(r"[^\w]+", " ", src).split()
        page = re.sub(r"[^\w]+", " ", self.text).split()
        i, gone = 0, []
        start = None
        for k in range(len(page) - 6):
            if page[k:k + 6] == plain[:6]:
                start = k
                break
        self.assertIsNotNone(start, "they begin: %s" % " ".join(plain[:6]))
        self.assertEqual(page[start:start + len(plain)][:40], plain[:40])
        for k, w in enumerate(plain):
            if start + k >= len(page) or page[start + k] != w:
                gone.append((k, w, page[start + k] if start + k < len(page) else None))
                break
        self.assertEqual(gone, [], "as they stand in the game: %s" % " ".join(plain[max(0, (gone[0][0] if gone else 0) - 8):(gone[0][0] if gone else 0) + 4]))

    def test_the_music_of_the_film_is_named(self):
        m = self.facts["film"]["music"]
        for s in m if isinstance(m, list) else [m]:
            for k in ("title", "artist", "licence"):
                self.assertIn(words(s[k]), self.text)
            self.assertTrue(self.link(lambda h: h == s["link"]), s["title"])
            if "MAIN" not in s["licence"]:
                self.assertNotIn("SA", s["licence"], "a film with a share-alike song would have to be share-alike itself")

    # ---- what it says is so

    def test_numbers_come_from_somewhere(self):
        """A claim with a number in it names the file it comes from, and that file is there."""
        def numbers(t):
            return re.search(r"\d", re.sub(r"\{\w+\}|\[MAIN:[^\]]*\]|\[([^\]]*)\]\([^)]*\)", "", t))

        def walk(x, where, has=False):
            if isinstance(x, str):
                self.assertFalse(numbers(x) and not has, "%s: '%s' has numbers and names no file" % (where, x[:90]))
            elif isinstance(x, dict):
                t = x.get("text")
                if isinstance(t, str) and numbers(t) and not x.get("plain"):
                    self.assertTrue(x.get("from") or has, "%s: '%s' has numbers and names no file" % (where, t[:90]))
                for f in ([x["from"]] if isinstance(x.get("from"), str) else x.get("from") or []):
                    self.assertTrue((ROOT / f).exists(), "%s: %s is there" % (where, f))
                    self.assertIn(f, self.text, "and is named on the page")
                for k, v in x.items():
                    if k in ("found", "changed") or isinstance(v, (dict, list)) and k != "from":
                        walk(v, where + "." + k, bool(x.get("from")))
            elif isinstance(x, list):
                for i, v in enumerate(x):
                    walk(v, "%s[%d]" % (where, i), has)
        walk({k: v for k, v in self.facts.items() if k in ("built", "rounds", "behind", "goal", "place")}, "facts")
        self.assertNotRegex(self.text, r"\{\w+\}", "no number is left out")

    def test_the_place_is_counted_as_the_game_counts_it(self):
        """A gap that can be taken two ways is one; the land outside is no district."""
        m = json.loads((Path(ARGS.game) / "level" / "meta.json").read_text(encoding="utf-8"))
        n = {"gaps": len({g["name"] for g in m["gaps"]}), "obstacles": len(m["groups"]), "districts": len([z for z in m["zones"] if z.get("area")]),
             "goals": len(re.findall(r'(?m)^\t\{"id": "', (Path(ARGS.game) / "src/game/goals.gd").read_text(encoding="utf-8")))}
        for k, v in n.items():
            self.assertEqual(self.game["numbers"][k], v, k)
        place = " ".join(x if isinstance(x, str) else x["text"] for x in self.facts["place"])
        for k, v in n.items():
            if "{%s}" % k in place:
                self.assertRegex(self.text, r"\b%d\b" % v, k)

    def test_the_six_conditions_stand_there_with_their_state(self):
        g = self.facts.get("goal", [])
        self.assertEqual(len(g), 6)
        for x in g:
            self.assertIn(words(x["ask"]), self.text)
            # ("not shown yet": the evidence is not there; to call it met or not met would both be a guess)
            self.assertRegex(x["state"], r"^(met|not met|partly met|not shown yet)", x["state"])

    def test_nothing_is_open(self):
        """No note that something is still to be said, no "? GB", no stand-in picture, on the page, in what a picture is said to be, in the facts and in what lies beside them (deliver/, or rounds/NN/page of an older app); --draft only prints."""
        bad = []
        for m in re.finditer(UNFINISHED, re.sub(r"data:[a-z/+-]+;base64,[A-Za-z0-9+/=]+", "", self.raw)):
            bad.append("page: " + m.group(0)[:120])
        for p in sorted(Path(ARGS.facts).resolve().parent.rglob("*")):
            if p.suffix in (".json", ".txt", ".md"):
                for m in re.finditer(UNFINISHED, p.read_text(encoding="utf-8")):
                    bad.append("%s: %s" % (p.name, m.group(0)[:120]))
            if re.search(r"(?i)stand-?in", p.name):
                bad.append("a stand-in picture: %s" % p.name)
        for k, d in self.facts.get("pictures", {}).items():
            self.assertTrue("film_at" in d or (ROOT / d["file"]).exists(), "%s is there" % k)
        if ARGS.draft:
            print("\n%d things are open" % len(bad))
        else:
            self.assertEqual(bad, [])
        self.assertNotRegex(self.text, r"(?i)\b(lorem|todo|tbd|xxx)\b")

    def test_nothing_loud(self):
        self.assertFalse(re.findall("[\U0001F000-\U0001FAFF☀-➿]", self.text), "no emoji")
        self.assertNotIn("!", re.sub(r"“[^”]*”", "", self.text[: self.text.find("# ") if "# " in self.text else None]).split("Credits")[0], "nobody shouts")

    # ---- it can be read

    def test_it_can_be_read_in_light_and_dark(self):
        light = re.search(r":root\s*{([^}]*)}", self.r.css).group(1)
        m = re.search(r"@media\s*\(prefers-color-scheme:\s*dark\)\s*{\s*:root\s*{([^}]*)}", self.r.css)
        self.assertTrue(m, "there is a dark one")
        for name, block in (("light", light), ("dark", m.group(1))):
            v = dict(re.findall(r"--([\w-]+):\s*#([0-9a-fA-F]{6})\b", block))
            for a in ("ink", "soft", "dim", "link"):
                self.assertIn(a, v, name)
                self.assertGreaterEqual(round(contrast(v[a].lower(), v["page"].lower()), 2), 4.5, "%s: %s on the page" % (name, a))
            self.assertGreaterEqual(contrast(v["ink"].lower(), v["page"].lower()), 10.0, name)

    def test_print_and_small_windows_are_thought_of(self):
        self.assertRegex(self.r.css, r"@media[^{]*max-width")
        self.assertIn("prefers-reduced-motion", self.r.css) if "transition" in self.r.css or "animation" in self.r.css else None


if __name__ == "__main__":
    ap = argparse.ArgumentParser(add_help=False)
    ap.add_argument("--page", default=ARGS.page)
    ap.add_argument("--facts", default=ARGS.facts)
    ap.add_argument("--game", default=ARGS.game)
    ap.add_argument("--draft", action="store_true")
    known, rest = ap.parse_known_args()
    ARGS.page, ARGS.facts, ARGS.draft = known.page, known.facts, known.draft
    ARGS.game = os.path.join(ROOT, known.game) if not os.path.isabs(known.game) else known.game
    unittest.main(argv=[sys.argv[0]] + rest)
