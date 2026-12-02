#!/usr/bin/env python3
"""Is everything that ships on the list of sources, and may it ship?

  .venv/bin/python -I tools/build/test_sources.py      the rules on game/, SOURCES.md, game/CREDITS.txt and game/LICENSES.txt,
                                                       and the rules themselves: each is broken on purpose and has to complain
  ... --game work/snap/NAME                            a frozen copy instead of game/ (what tools/build/export_mac.sh builds from)
  ... --app "OUT/Every Skater.app"                     also opens a built app and traces every file in it to the list
  ... -v, -k WORD                                      as in unittest

Nothing here is shared with tools/build/sources.py, which writes the list. This file reads the desks' own records again
(the manifests of sounds and music, clips.json and the tracked segments, getups.json, research/sources_art.md, the art build's
tex.json, what the fonts and models say about themselves, what the engine says about itself) and compares.

What ships is every file the export preset takes. Scripts, shaders and scenes were written here and need no row of their own
(but none of them may carry a notice of somebody else's); everything else needs a row in SOURCES.md, either as borrowed (author,
licence, link, day it was taken, what was changed) or as made here (with the tool that makes it).
"""
import argparse
import copy
import fnmatch
import hashlib
import json
import os
import re
import struct
import subprocess
import sys
import tempfile
import unittest
from collections import Counter, defaultdict
from pathlib import Path
from urllib.parse import unquote

ROOT = Path(__file__).resolve().parents[2]

# licences that let a thing ship: the link that has to be given, and whether a credit is asked for
LICENCES = {
    "CC0 1.0": ("creativecommons.org/publicdomain/zero/1.0", False),
    "Public Domain Mark 1.0": ("creativecommons.org/publicdomain/mark/1.0", False),
    "Public domain (CC dedication)": ("creativecommons.org/licenses/publicdomain", False),
    "CC BY 2.0": ("creativecommons.org/licenses/by/2.0", True),
    "CC BY 2.5": ("creativecommons.org/licenses/by/2.5", True),
    "CC BY 3.0": ("creativecommons.org/licenses/by/3.0", True),
    "CC BY 4.0": ("creativecommons.org/licenses/by/4.0", True),
    "CC BY-SA 2.5": ("creativecommons.org/licenses/by-sa/2.5", True),
    "CC BY-SA 3.0": ("creativecommons.org/licenses/by-sa/3.0", True),
    "CC BY-SA 4.0": ("creativecommons.org/licenses/by-sa/4.0", True),
    "MIT": ("opensource.org/license/mit", True),
    "SIL OFL 1.1": ("openfontlicense.org", True),
    "Apache 2.0": ("apache.org/licenses/LICENSE-2.0", True),
    "BSD 3-Clause": ("opensource.org/license/bsd-3-clause", True),
    "ODC-By 1.0": ("opendatacommons.org/licenses/by/1-0", True),
    "CMU mocap terms": ("mocap.cs.cmu.edu", True),
    "not free: the mark of Every": ("every.to", True),
}
NEVER = re.compile(r"\bNC\b|non.?commercial|\bND\b|no.?deriv|unknown|not recorded|none stated|all rights reserved|no open licence|research (use )?only|personal use|\?", re.I)
NOBODY = re.compile(r"^\W*$|unknown|no creator|not given|not recorded|anonymous|\?\?", re.I)
OURS = {".gd", ".gdshader", ".gdshaderinc", ".tscn"}                             # written here
RESOURCES = OURS | {".tres", ".res", ".scn", ".glb", ".gltf", ".obj", ".fbx", ".png", ".jpg", ".jpeg", ".webp", ".svg", ".bmp", ".tga", ".hdr", ".exr", ".dds",
                    ".ktx", ".wav", ".ogg", ".mp3", ".ttf", ".otf", ".woff", ".woff2", ".fnt", ".json", ".glsl", ".ogv", ".mesh", ".anim", ".material", ".po"}
NOTICE = re.compile(r"https?://|shadertoy|copyright|\(c\)\s*(19|20)\d\d|spdx|stack ?overflow|adapted from|ported from|licen[cs]ed under|public domain|creative commons", re.I)
CMU = ("The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.")
APP = {"Contents/Resources/icon.icns", "Contents/Resources/PrivacyInfo.xcprivacy", "Contents/Info.plist", "Contents/PkgInfo"}        # and its program, which is called what the game is called
MARK = "not free: the mark of Every"                                             # no licence at all: one thing only may have it (marks)
ORDER = "used by order of Ryan, who works for Every"
LETTERS = {"icon/boot.png"}                                                      # the letters of the logo are in these, too
OUR_FILMS = {"src/ui/splash.ogv"}                                                # drawn by our own engine, with a row of our own work that names the tool
PAGE_MUST = (CMU, "Godot Engine", "godotengine.org/license", "Portions of this software are copyright", "The FreeType Project", "based in part on the work of the Independent JPEG Group",
             "Copyright (c) 2014-present Godot Engine contributors", "Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur", "Copyright (c) 2020 Microsoft",
             "The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software")
WIDTH = 105                                                                      # characters a line of the page in the game may have
PAGE = 1920 - 2 * 122                                                            # and points, in its type (screens.gd)
LINES = 220


def read(p):
    return Path(p).read_text(encoding="utf-8") if Path(p).exists() else ""


def load(p):
    return json.loads(Path(p).read_text(encoding="utf-8")) if Path(p).exists() else None


def norm(s):
    for a, b in (("“", '"'), ("”", '"'), ("’", "'"), ("‘", "'"), ("|", "/"), (" ", " ")):
        s = s.replace(a, b)
    return re.sub(r"\s+", " ", s).strip().casefold()


def canon(licence):
    """"CC BY-SA 4.0 (3.0 on FMA)" -> "CC BY-SA 4.0"."""
    l = re.sub(r"\s+\((?!CC dedication).*$", "", licence.strip())
    return {"CC0": "CC0 1.0"}.get(l, l)


def by_link(u):
    """The licence a Creative Commons link stands for."""
    m = re.search(r"licenses/([a-z-]+)/(\d\.\d)", u or "")
    if m:
        return "CC %s %s" % (m.group(1).upper(), m.group(2))
    return "CC0 1.0" if "publicdomain/zero" in (u or "") else "Public Domain Mark 1.0" if "publicdomain/mark" in (u or "") else \
        "Public domain (CC dedication)" if "licenses/publicdomain" in (u or "") else ""


def person(a):
    """An author as a manifest has it, without web escapes, the part he played, or the rest of a mail address."""
    a = re.sub(r"@\S*$", "", unquote(a or "").strip())
    return re.sub(r"^(sound|video|photo)[^:]*:\s*", "", a, flags=re.I)


class Row:
    def __init__(self, head, cells, section, line):
        self.head, self.cells, self.section, self.line = head, cells, section, line
        self.by = dict(zip(head, cells))
        self.kind = "own" if "Made by" in head else "borrowed" if "Ships as" in head and "Licence" in head else "other" if "Licence" in head and "Link" in head else ""

    def get(self, k):
        return self.by.get(k, "")

    @property
    def paths(self):
        return re.findall(r"`([^`]+)`", self.get("Ships as"))

    @property
    def details(self):
        """{path: [what of it]}: `anim/clips.json` (push, manual)."""
        return {p: [x.strip() for x in d.split(",") if x.strip()] for p, d in re.findall(r"`([^`]+)`(?:\s*\(([^)]*)\))?", self.get("Ships as"))}

    @property
    def title(self):
        m = re.search(r"“([^”]+)”", self.get("Source"))
        return m.group(1) if m else re.sub(r"\s*\([^)]*\)", "", self.get("Source")).strip()

    @property
    def licence(self):
        return canon(self.get("Licence"))

    @property
    def in_game(self):
        return [p for p in self.paths if not p.startswith("app:")]

    def __str__(self):
        return "SOURCES.md:%d %s" % (self.line, (self.get("Source") or self.get("What"))[:60])


def tables(md):
    rows, section, head = [], "", None
    for i, l in enumerate(md.splitlines(), 1):
        if l.startswith("## "):
            section, head = l[3:].strip(), None
        elif l.startswith("|"):
            cells = [c.strip() for c in l.strip()[1:-1].split("|")]
            if head is None:
                head = cells
            elif not set("".join(cells)) <= set("-: "):
                rows.append(Row(head, cells, section, i))
        else:
            head = None
    return [r for r in rows if r.kind]


def engine_says(cache={}):
    """Engine.get_license_text() and friends, asked of the engine that is installed."""
    if not cache:
        with tempfile.TemporaryDirectory(prefix="licences") as d:
            Path(d, "project.godot").write_text('config_version=5\n\n[application]\n\nconfig/name="licences"\n')
            out = Path(d, "out.json")
            subprocess.run(["godot", "--headless", "--path", d, "-s", str(ROOT / "tools/build/licences.gd"), "--", str(out)], check=True, capture_output=True, timeout=600)
            cache.update(json.loads(out.read_text()))
    return cache


class World:
    """Everything the rules look at. A test that breaks something changes a copy."""

    def __init__(self, game):
        self.game = Path(game)
        self.presets, self.project = read(self.game / "export_presets.cfg"), read(self.game / "project.godot")
        self.files = sorted(str(Path(d, f).relative_to(self.game)) for d, dirs, fs in os.walk(self.game) for f in fs
                            if not any(p.startswith(".") for p in Path(d, f).relative_to(self.game).parts))
        self.sources, self.credits, self.licences = read(ROOT / "SOURCES.md"), read(self.game / "CREDITS.txt"), read(self.game / "LICENSES.txt")
        self.sfx = (load(self.game / "audio/sfx_manifest.json") or {}).get("files", [])
        self.room = load(self.game / "audio/room_manifest.json") or {}
        self.music = (load(self.game / "audio/music_manifest.json") or {}).get("tracks", [])
        self.clips = (load(self.game / "anim/clips.json") or {}).get("clips", {})
        self.getups = (load(self.game / "anim/getups.json") or {}).get("clips", [])
        self.art, self.tex = read(ROOT / "research/sources_art.md"), load(ROOT / "work/art/tex/tex.json")
        self.segment = lambda s: load(ROOT / "research/track" / (s + ".json"))
        self.open_films, self.clip_list, self.credit_list = load(ROOT / "research/track/open_sources.json") or {}, read(ROOT / "refs/clips/README.md"), read(ROOT / "research/track/OPEN_SOURCES.md")
        self.refs = ROOT / "refs"
        self.tracked = set(subprocess.run(["git", "-C", str(ROOT), "ls-files"], capture_output=True, text=True).stdout.splitlines())
        self._rows = (None, None)

    def but(self, **kw):
        w = copy.copy(self)
        for k, v in kw.items():
            assert hasattr(w, k), k
            setattr(w, k, v)
        return w

    @property
    def rows(self):
        if self._rows[0] != self.sources:
            self._rows = (self.sources, tables(self.sources))
        return self._rows[1]

    @property
    def borrowed(self):
        return [r for r in self.rows if r.kind == "borrowed"]

    @property
    def own(self):
        return [r for r in self.rows if r.kind == "own"]

    def filter(self, key):
        m = re.search(r'^%s="(.*)"$' % key, self.presets, re.M)
        return [x.strip() for x in (m.group(1) if m else "").split(",") if x.strip()]

    @property
    def ships(self):
        """Files the export preset takes: every resource, what the include filter names, less what the exclude filter names."""
        hit = lambda f, pats: any(fnmatch.fnmatch(f, p) or fnmatch.fnmatch("res://" + f, p) for p in pats)
        inc, exc, out = self.filter("include_filter"), self.filter("exclude_filter"), []
        for f in self.files:
            if f in ("export_presets.cfg", "project.godot") or f.endswith((".import", ".uid")) or hit(f, exc):
                continue
            if Path(f).suffix.lower() in RESOURCES or hit(f, inc):
                out.append(f)
        return out

    @property
    def icon(self):
        """The picture the app is given. It may be of a kind that goes into the app and not into its pack."""
        for text, key in ((self.presets, "application/icon"), (self.project, "config/macos_native_icon"), (self.project, "config/icon")):
            m = re.search(r'^%s="([^"]+)"' % key, text, re.M)
            if m:
                return m.group(1).replace("res://", "")
        return ""

    @property
    def name(self):
        """What it is called (project.godot): the program in the app, too."""
        return re.search(r'^config/name="([^"]+)"', self.project, re.M).group(1)

    @property
    def app_files(self):
        return APP | {"Contents/MacOS/" + self.name}

    @property
    def to_list(self):
        fs = self.ships
        return [f for f in fs if Path(f).suffix not in OURS] + ([self.icon] if self.icon in self.files and self.icon not in fs else [])

    def rows_of(self, path, kind="borrowed"):
        return [r for r in self.rows if r.kind == kind and path in r.paths]


# ------------------------------------------------------------------------------------------------ the rules: each gives a list of complaints

def accounted(w):
    """Every shipped file has a row."""
    named = {p for r in w.borrowed + w.own for p in r.paths}
    return ["nothing in SOURCES.md says where %s is from" % f for f in w.to_list if f not in named]


def ghosts(w):
    """Every file a row names ships."""
    ships, out = set(w.ships) | {w.icon}, []
    for r in w.borrowed + w.own:
        for p in r.paths:
            if p.startswith("app:"):
                if p[4:] not in w.app_files:
                    out.append("%s names %s, which is no part of the app" % (r, p))
            elif p not in ships:
                out.append("%s names %s, which %s" % (r, p, "is not exported" if p in w.files else "does not exist"))
    return out


def complete(w):
    """Every row says what, who, under what licence, where, when, what was done, and where it went."""
    out = []
    for r in w.rows:
        if len(r.cells) != len(r.head):
            out.append("%s has %d cells, its table has %d" % (r, len(r.cells), len(r.head)))
        if r.kind in ("borrowed", "other"):
            if not r.get("Licence"):
                out.append("%s has no licence" % r)
            if not re.match(r"https?://[^\s]+\.[^\s]+", r.get("Link")):
                out.append("%s has no link" % r)
        if r.kind == "borrowed":
            if NOBODY.search(r.get("Author")):
                out.append("%s: its author is not recorded (\"%s\")" % (r, r.get("Author")))
            if not re.fullmatch(r"20\d\d-\d\d-\d\d", r.get("Taken")):
                out.append("%s: the day it was taken is not recorded" % r)
            for k in ("Source", "What was changed", "Ships as"):
                if not r.get(k):
                    out.append("%s: nothing under \"%s\"" % (r, k))
        if r.kind == "own":
            if not r.paths:
                out.append("%s names no file" % r)
            if not r.get("What"):
                out.append("%s: what is it?" % r)
    return out


def may_ship(w):
    """Nothing non-commercial, nothing that may not be changed, nothing whose licence is not known."""
    out = []
    for r in w.borrowed:
        if NEVER.search(r.get("Licence")):
            out.append("%s may not ship: %s" % (r, r.get("Licence")))
        elif r.licence not in LICENCES:
            out.append("%s: is \"%s\" a licence under which it may ship?" % (r, r.get("Licence")))
    return out


def marks(w):
    """The logo of Every is no free work. The files it is in have the one row that says so, nothing else goes by that word, it is not changed, and the two texts say whose it is."""
    out = []
    for f in w.to_list:
        if (re.search(r"(^|[/_-])every([._-]|$)", f.lower()) or f in LETTERS) and not any(r.licence == MARK for r in w.rows_of(f)):
            out.append("%s looks like the logo of Every and has no row \"%s\"" % (f, MARK))
    rows = [r for r in w.borrowed if r.licence == MARK]
    for r in rows:
        if r.title != "Logo of Every" or r.get("Author") != "Every":
            out.append("%s: only the logo of Every may stand there without a licence" % r)
        if ORDER not in r.get("Licence"):
            out.append("%s does not say by whose order (%s)" % (r, ORDER))
        if not r.get("What was changed").startswith("not changed"):
            out.append("%s: the logo is never changed" % r)
    for n, t in (("CREDITS.txt", w.credits), ("LICENSES.txt", w.licences)) if rows else ():
        if "the logo of every belongs to every" not in norm(t):
            out.append("%s does not say whose the logo is" % n)
    if rows and re.search(r"Nothing here is non-commercial", w.sources):
        out.append("SOURCES.md says that nothing here is unfree, and the logo is")
    return out


def titles(w):
    """The two texts begin with what the game is called."""
    return ["%s does not begin with the name" % n for n, t, want in (("CREDITS.txt", w.credits, "# %s\n" % w.name), ("LICENSES.txt", w.licences, w.name.upper() + ": ")) if not t.startswith(want)]


def share_alike(w):
    """What has to stay under its licence is marked so, in the list and on the page in the game."""
    out, page = [], norm(w.credits)
    part = norm(re.sub(r"(?s)^.*?\n## Share-alike\n", "", w.sources).split("\n## ")[0]) if "\n## Share-alike\n" in w.sources else ""
    for r in w.borrowed:
        if "SA" in r.licence:
            if "share-alike" not in r.get("Licence"):
                out.append("%s is %s and not marked share-alike" % (r, r.licence))
            if norm(r.title) not in part:
                out.append("%s is share-alike and not under \"Share-alike\" in SOURCES.md" % r)
            if "share-alike" not in page or norm(r.title) not in page or norm(r.licence) not in page:
                out.append("%s is share-alike and CREDITS.txt does not say so" % r)
    for t in w.music:
        if t.get("share_alike") or "SA" in t["licence"]:
            rs = w.rows_of(t["file"].replace("res://", ""))
            if not any("share-alike" in r.get("Licence") for r in rs):
                out.append("%s: music_manifest.json has share-alike about it (%s), its row has not" % (t["title"], t["licence"]))
    for name, c in w.clips.items():
        if "SA" in c["licence"]:
            rs = [r for r in w.rows_of("anim/clips.json") if name in r.details["anim/clips.json"]]
            if not any("share-alike" in r.get("Licence") for r in rs):
                out.append("clip %s is %s and its row is not marked share-alike" % (name, c["licence"]))
    return out


def own_work(w):
    """What is said to be made here names a tool that exists, or was made by hand and is kept in git; and it says nothing else about itself."""
    out = []
    for r in w.own:
        tools = re.findall(r"`([^`]+)`", r.get("Made by"))
        for t in tools:
            if not (ROOT / t).exists():
                out.append("%s: there is no %s" % (r, t))
        if not tools and "by hand" not in r.get("Made by"):
            out.append("%s: made by what?" % r)
        if not tools:
            out += ["%s is said to be made by hand and is not in git" % p for p in r.paths if "game/" + p not in w.tracked]
        text = "".join(q.read_text(errors="replace") for t in tools if (ROOT / t).exists()
                       for q in ([ROOT / t] if (ROOT / t).is_file() else sorted(x for x in (ROOT / t).rglob("*") if x.suffix in (".py", ".gd", ".sh"))))
        for p in r.paths if tools else []:
            stem = re.sub(r"^hero_|_([anrgbl]|albedo|normal|orm|\d+)$", "", re.sub(r"^hero_", "", Path(p).stem))
            if text and not re.search(r"[\"'/%%]%s" % re.escape(stem), text, re.I):
                out.append("%s: none of its tools knows a \"%s\" (%s)" % (r, stem, p))
        for p in r.paths:
            if p.startswith("level/vis/") and glb(w.game / p).get("asset", {}).get("generator") != "tools/level":
                out.append("%s was not written by tools/level" % p)
            if p.startswith("level/vis/") and glb(w.game / p).get("images"):
                out.append("%s has pictures in it" % p)
    return out


def glb(p):
    with open(p, "rb") as f:
        if f.read(4) != b"glTF":
            return {}
        f.seek(12)
        n = struct.unpack("<I", f.read(4))[0]
        f.seek(20)
        return json.loads(f.read(n))


def pictures_inside(p):
    """{name: the file} of the pictures inside a model."""
    j, b = glb(p), Path(p).read_bytes()
    start, out = 28 + struct.unpack("<I", b[12:16])[0], {}
    for m in j.get("images", []):
        v = j["bufferViews"][m["bufferView"]]
        at = start + v.get("byteOffset", 0)
        out[m["name"]] = b[at:at + v["byteLength"]]
    return out


def notes_inside(p):
    """What a picture, sound or model says about who made it."""
    s, p = Path(p).suffix.lower(), Path(p)
    if s == ".glb":
        return [glb(p).get("asset", {}).get("copyright") or ""]
    if s == ".png":
        b, out, i = p.read_bytes(), [], 8
        while i + 8 <= len(b):
            n, k = struct.unpack(">I4s", b[i:i + 8])
            if k in (b"tEXt", b"iTXt", b"zTXt", b"eXIf"):
                out.append(b[i + 8:i + 8 + min(n, 200)].decode("latin1"))
            i += 12 + n
        return out
    if s in (".jpg", ".jpeg"):
        b, out, i = p.read_bytes(), [], 2
        while i + 4 <= len(b) and b[i] == 0xFF and b[i + 1] != 0xDA:
            n = struct.unpack(">H", b[i + 2:i + 4])[0]
            if b[i + 1] in (0xFE, 0xE1, 0xED):                                   # comment, Exif or XMP, IPTC
                out.append(b[i + 4:i + 4 + min(n, 200)].decode("latin1"))
            i += 2 + n
        return out
    if s == ".ogg":
        b = p.read_bytes()[:65536]
        i = b.find(b"\x03vorbis")
        if i < 0:
            return []
        i += 7
        i += 4 + struct.unpack("<I", b[i:i + 4])[0]
        n, out = struct.unpack("<I", b[i:i + 4])[0], []
        i += 4
        for _ in range(n):
            k = struct.unpack("<I", b[i:i + 4])[0]
            out.append(b[i + 4:i + 4 + k].decode("utf8", "replace"))
            i += 4 + k
        return [x for x in out if not x.upper().startswith("ENCODER=")]
    if s == ".wav":
        b, out, i = p.read_bytes(), [], 12
        while i + 8 <= len(b):
            k, n = struct.unpack("<4sI", b[i:i + 8])
            if k in (b"LIST", b"bext", b"id3 ", b"iXML"):
                out.append(b[i + 8:i + 8 + min(n, 200)].decode("latin1"))
            i += 8 + n + (n & 1)
        return out
    return []


def notes_agree(w):
    """A maker named inside a file is named in its row."""
    out = []
    for f in w.to_list:
        for n in notes_inside(w.game / f):
            if not n.strip():
                continue
            named = [x for x in ("Rocketbox", "MakeHuman", "MindFront", "inciprocal", "arkify") if x.lower() in n.lower()]
            rows = norm(" ".join(r.get("Source") + " " + r.get("Author") for r in w.rows_of(f)))
            miss = [x for x in named if x.lower() not in rows]
            if not named:
                out.append("%s says about itself: %s" % (f, n[:120]))
            out += ["%s says it has something of %s in it; no row for it says so" % (f, x) for x in miss]
    return out


def code_is_ours(w):
    """No script, shader or scene carries a notice of somebody else's."""
    out = []
    for f in w.ships:
        if Path(f).suffix in OURS:
            for i, l in enumerate(read(w.game / f).splitlines(), 1):
                if NOTICE.search(l):
                    out.append("%s:%d %s" % (f, i, l.strip()[:100]))
    return out


# What known code looks like without its notice: a mark in the code, whose it is, what its row (borrowed) or its line under "Methods" (a formula, nobody's code) has to say, its copyright line.
# (two fresh readers of Nov 29 found the first two in shaders that "were all written here": code that is pasted without a notice passes NOTICE)
MARKS = [
    (r"\b0?\.1031\b|\+ 33\.33\)", "row", "Hash without Sine", "David Hoskins", "Copyright (c) 2014 David Hoskins"),
    (r"\(b \+ d \+ f \+ h\) \* w \+ e", "row", "FidelityFX CAS", "Advanced Micro Devices", "Copyright (c) 2017-2019 Advanced Micro Devices, Inc."),
    (r"52\.9829189", "method", "Interleaved gradient noise", "Jorge Jimenez", ""),
    (r"159733467[37]u", "method", "Integer hash", "", ""),
    (r"43758\.5453", "method", "One-line noise", "", ""),
    (r"Geomerics", "method", "L1 fit", "Geomerics", ""),
]


def methods_of(w):
    """The table "Methods": file -> the names of what is in it."""
    out = defaultdict(set)
    part = w.sources.split("\n## Methods\n", 1)[1].split("\n## ", 1)[0].split("\n# ", 1)[0] if "\n## Methods\n" in w.sources else ""
    for l in part.splitlines():
        c = [x.strip() for x in l.strip().strip("|").split(" | ")]
        if l.startswith("| ") and len(c) == 4 and c[0] != "What":
            for f in re.findall(r"`([^`]+)`", c[3]):
                out[f].add(" ".join(c[:2]))
    return out


def code_borrowed(w):
    """Code that is known though it carries no notice has a row with its author and its notice, or a line under "Methods"."""
    out, m = [], methods_of(w)
    for f in w.ships:
        if Path(f).suffix not in OURS:
            continue
        text = read(w.game / f)
        for mark, how, name, who, notice in MARKS:
            if not re.search(mark, text):
                continue
            if how == "row":
                rs = [r for r in w.rows_of(f) if name in r.title and (not who or who in r.get("Author"))]
                if not rs:
                    out.append("%s has %s in it (%s), and no row says so" % (f, name, who))
                if norm(notice) not in norm(w.licences):
                    out.append("%s: LICENSES.txt does not have \"%s\"" % (f, notice))
                if who not in w.credits:
                    out.append("%s: CREDITS.txt does not name %s" % (f, who))
            elif not any(name in x and who in x for x in m.get(f, ())):
                out.append("%s has the %s in it, and no line under Methods says so" % (f, name))
    return out + ["%s is listed under Methods and is not shipped" % f for f in m if f not in w.ships]


def getups(w):
    """How he gets up is keyed by hand after a film: the list says which, and nobody else is thanked for it."""
    out = []
    rs = [r for r in w.own if "anim/getups.json" in r.paths]
    if not any("raw-mayhem-2021.mp4" in (r.get("What")) for r in rs):
        out.append("the row of anim/getups.json does not name the film the keys were set after (tools/anim/build_lunges.py)")
    if not re.search(r"^## Motion\n(?:(?!^## ).)*no segment of it is in the game", w.sources, re.S | re.M | re.I):
        out.append("the paragraph of Motion says no segment of any other film is in the game, and not that the get-up was set after one")
    if re.search(r"Getting up after a fall:\s+“?CMU", w.credits) or re.search(r"CMU[^\n]*\(getting up after a fall\)", w.licences, re.I):
        out.append("CREDITS or LICENSES give how he gets up to CMU; what is CMU's is the stride and the stance (anim/run.json) and poses of the shirt")
    return out


def same(r, author, licence, link, out, what):
    if r.licence != canon(licence):
        out.append("%s: %s has \"%s\", its record has \"%s\"" % (what, r, r.get("Licence"), licence))
    if link and r.get("Link") != link:
        out.append("%s: %s has the link %s, its record has %s" % (what, r, r.get("Link"), link))
    if author and norm(person(author)) not in norm(r.get("Author")):
        out.append("%s: %s has \"%s\" as its author, its record has \"%s\"" % (what, r, r.get("Author"), author))


def sounds(w):
    """Every sound is in the manifest, and the list says the same of it as the manifest."""
    out, seen = [], set()
    for m in w.sfx:
        p = m["file"].replace("res://", "")
        seen.add(p)
        if p not in w.ships:                                                     # (what nobody plays stays out of the pack, and needs no row)
            continue
        rs = [r for r in w.rows_of(p) if r.get("Link") == m["source_url"]]
        if not rs:
            out.append("%s: no row with its link %s" % (p, m["source_url"]))
        for r in rs:
            same(r, m["author"], m["licence"], m["source_url"], out, p)
        if "refs/" in json.dumps(m) or not m.get("source_id"):
            out.append("%s: its recording is not one of the downloads (%s)" % (p, m.get("source_id")))
    return out + ["%s is not in sfx_manifest.json" % f for f in w.ships if re.match(r"audio/(sfx|amb)/", f) and f not in seen] \
        + ["sfx_manifest.json names %s, which does not ship" % p for p in sorted(seen - set(w.ships) - unplayed(w))]


def unplayed(w):
    """Sounds of the manifest that nobody plays and that the preset leaves out on purpose (test_pack.py): no shipped script names their category. The library skips what is not there."""
    code = None
    out = set()
    for m in w.sfx:
        p = m["file"].replace("res://", "")
        if p in w.files and p not in w.ships and m.get("category"):
            if code is None:
                code = re.sub(r"(?m)#.*$", "", "\n".join(read(w.game / f) for f in w.ships if f.endswith(".gd")))
            if not re.search(r"\b%s\b" % re.escape(m["category"]), code):
                out.add(p)
    return out


def rooms(w):
    """Every file of a room is in their manifest, is in the row of the place whose impulse response made it, and is made of recordings that are in the list of sounds."""
    out, seen = [], set()
    places = {p["kind"]: p for p in w.room.get("places", [])}
    ours = {m["file"] for m in w.sfx}
    for f in w.room.get("files", []):
        p, q = f["file"].replace("res://", ""), places.get(f["room"])
        seen.add(p)
        if q is None:
            out.append("%s: no place %s" % (p, f["room"]))
            continue
        rs = [r for r in w.rows_of(p) if r.get("Link") == q["page"]]
        if not rs:
            out.append("%s: no row with its link %s" % (p, q["page"]))
        for r in rs:
            same(r, q["author"], q["licence"], q["page"], out, p)
        out += ["%s is made of %s, which is not in sfx_manifest.json" % (p, x) for x in f.get("of") or ["nothing"] if x not in ours]
    return out + ["%s is not in room_manifest.json" % f for f in w.ships if f.startswith("audio/room/") and f not in seen] \
        + ["room_manifest.json names %s, which does not ship" % p for p in sorted(seen - set(w.ships))]


def songs(w):
    """The same for music; what is changed or kept from changing is said."""
    out, seen = [], set()
    for t in w.music:
        p = t["file"].replace("res://", "")
        seen.add(p)
        rs = w.rows_of(p)
        if not rs:
            out.append("%s: no row" % p)
        for r in rs:
            same(r, t["artist"], t["licence"], t["page"], out, p)
            if norm(t["title"]) != norm(r.title):
                out.append("%s: %s is not its title (\"%s\")" % (p, r.title, t["title"]))
    return out + ["%s is not in music_manifest.json" % f for f in w.ships if f.startswith("audio/music/") and f not in seen] \
        + ["music_manifest.json names %s, which does not ship" % p for p in sorted(seen - set(w.ships))]


def motion(w):
    """Every clip of real motion is credited as it was when it was tracked; none comes from a film whose licence is not open."""
    out, f = [], "anim/clips.json"
    rows = w.rows_of(f)
    listed = Counter(n for r in rows for n in r.details[f])
    open_rows = {}                                                               # file in refs/clips -> its licence, from its README
    for l in w.clip_list.splitlines():
        c = [x.strip() for x in l.strip().strip("|").split("|")]
        if len(c) == 4 and c[0].startswith("`"):
            m = re.search(r"CC0|CC BY(-SA)? \d\.\d|Public domain", c[3])
            open_rows[c[0].strip("`")] = canon(m.group(0)) if m and "No open licence" not in c[3] else ""
    for name, c in w.clips.items():
        rs = [r for r in rows if name in r.details[f]]
        if not rs:
            out.append("clip %s has no row" % name)
        seg = w.segment(c["segment"])
        src = (seg or {}).get("source", {})
        cr = src.get("credit") or {}
        for r in rs:
            same(r, cr.get("author"), c["licence"], cr.get("page"), out, "clip " + name)
            if "motion tracked from the film" not in r.get("What was changed"):
                out.append("clip %s: %s does not say \"motion tracked from the film\"" % (name, r))
        if not seg:
            out.append("clip %s: no record of its segment %s" % (name, c["segment"]))
            continue
        if src.get("open_licence") is not True:
            out.append("clip %s: segment %s is not from openly licensed film" % (name, c["segment"]))
        if canon(cr.get("licence", "")) != canon(c["licence"]):
            out.append("clip %s is said to be %s, its segment %s" % (name, c["licence"], cr.get("licence")))
        path = src.get("file", "")
        parts = Path(path).parts                                                 # refs/clips/<shelf>/<name>...
        if parts[:3] == ("refs", "clips", "open") and len(parts) > 3:
            film = w.open_films.get(parts[3]) or {}
            lic = by_link(film.get("licence_url")) or canon(str(film.get("licence", "")))
        else:
            lic = open_rows.get("/".join(parts[2:]), "")
        if lic != canon(c["licence"]):
            out.append("clip %s comes from %s, which is listed as \"%s\", not %s" % (name, path, lic or "no open licence", c["licence"]))
        if cr.get("page") and cr["page"] not in w.credit_list:
            out.append("clip %s: %s is not in research/track/OPEN_SOURCES.md" % (name, cr["page"]))
    out += ["%s is listed as a clip of %s and is none" % (n, f) for n in listed if n not in w.clips]
    g = "anim/getups.json"
    # (what was keyed by hand has a name that is none of CMU's)
    names = {n for n in (c["name"].removesuffix("_m") for c in w.getups) if re.match(r"\d+_\d+$", n)}
    cmu = [r for r in w.rows_of(g) if r.licence == "CMU mocap terms"]
    have = {n for r in cmu for n in r.details[g]}
    out += ["get-up %s has no row" % n for n in sorted(names - have)] + ["%s is listed as a get-up and is none" % n for n in sorted(have - names)]
    # (numbers in a script that were measured on somebody's captured motion)
    for p in w.ships:
        if Path(p).suffix == ".gd":
            for who in re.findall(r"100STYLE|TH Koeln", read(w.game / p)):
                if not any(who in (r.title + " " + r.get("Author")) for r in w.rows_of(p)):
                    out.append("%s has numbers measured on %s's motion in it, and no row says so" % (p, who))
    return out


def pictures(w):
    """Everything the art desk recorded for a file is in a row for that file."""
    out = []

    def want(path, author, licence, link):
        rs = [r for r in w.rows_of(path) if r.get("Link") == link]
        if not rs:
            out.append("%s: no row with the link %s (%s)" % (path, link, author))
        for r in rs:
            same(r, None if author == "ambientCG" else author, licence, link, out, path)
    for l in w.art.splitlines():
        c = [x.strip() for x in l.strip().strip("|").split("|")]
        if l.startswith("| ") and len(c) == 6 and c[3].startswith("http"):
            for pat in c[5].split(", "):
                hits = fnmatch.filter(w.ships, "art/" + pat)
                if not hits:
                    out.append("research/sources_art.md names %s, which does not ship" % pat)
                for p in hits:
                    want(p, c[1], c[2], c[3])
    for f in w.ships:
        if w.tex and f.startswith("art/tex/"):
            t = w.tex.get(re.sub(r"_[an]$", "", Path(f).stem)) or w.tex.get(Path(f).stem) or {}
            for q in t.get("from", []):
                if q.get("author") != "this project":
                    want(f, q["author"], q["licence"], q.get("page", ""))
                elif not any(f in r.paths for r in w.own):
                    out.append("%s was made here (tex.json) and no row says so" % f)
    return out


def skater(w):
    """The figure's parts: what its file says is in it, and the poses its clothes were fitted in."""
    f, out = "char/hero/hero.glb", []
    if f not in w.ships:
        return ["there is no %s" % f]
    rows = w.rows_of(f)
    inside = pictures_inside(w.game / f)
    for p in w.ships:
        if p.startswith("char/hero/") and Path(p).suffix in (".jpg", ".png") and inside.get(Path(p).stem.removeprefix("hero_")) != (w.game / p).read_bytes():
            out.append("%s is not the picture of that name inside %s" % (p, f))
    known = load(ROOT / "tools/char/hero/real_poses.json") or {}
    used = {known[n]["clip"] for n in re.findall(r"""\breal\(["'](\w+)["']\)""", read(ROOT / "tools/char/hero/compose.py")) if n in known}
    have = {d for r in rows if r.licence == "CMU mocap terms" for d in r.details[f]}
    out += ["pose of %s shapes the clothes and no row says so" % x for x in sorted(used - have)] + ["%s is listed as a pose in %s and is none" % (x, f) for x in sorted(have - used)]
    said = norm(glb(w.game / f).get("asset", {}).get("copyright") or "")
    for word, lic in (("rocketbox", "MIT"), ("makehuman", "CC0 1.0"), ("mindfront", "CC0 1.0"), ("inciprocal", "CC BY 4.0"), ("arkify", "CC BY 4.0")):
        if word not in said:
            out.append("%s no longer says anything of %s" % (f, word))
        if not any(word in norm(r.get("Source") + " " + r.get("Author")) and r.licence == lic for r in rows):
            out.append("%s: no row for what is %s's in it (%s)" % (f, word, lic))
    return out


def fonts(w):
    """The fonts say whose they are."""
    from fontTools.ttLib import TTFont
    out = []
    for f in w.ships:
        if Path(f).suffix in (".ttf", ".otf"):
            n = TTFont(w.game / f)["name"]
            who, lic = n.getDebugName(0) or "", (n.getDebugName(13) or "") + (n.getDebugName(14) or "")
            for r in w.rows_of(f) or [None]:
                if r is None or r.get("Author").split(";")[0] not in who or r.get("Link") not in who:
                    out.append("%s says \"%s\"; its row does not" % (f, who))
                if r is not None and ("Open Font License" in lic) != (r.licence == "SIL OFL 1.1"):
                    out.append("%s: %s, but the font says \"%s\"" % (f, r.licence, lic[:80]))
    if not any(f.endswith("OFL.txt") for f in w.ships):
        out.append("the fonts' licence does not ship with them")
    return out


def study(w):
    """Nothing in the game is one of the study films or photographs (refs/), whole."""
    sizes, out = defaultdict(list), []
    for d, _, fs in os.walk(w.refs):
        for f in fs:
            p = Path(d, f)
            if p.is_file() and p.stat().st_size > 0:
                sizes[p.stat().st_size].append(p)
    sha = lambda p: hashlib.sha256(Path(p).read_bytes()).hexdigest()
    for f in w.ships:
        p = w.game / f
        if p.exists() and any(sha(q) == sha(p) for q in sizes.get(p.stat().st_size, [])):
            out.append("%s is a file of refs/" % f)
        if Path(f).suffix.lower() in (".ogv", ".webm", ".mp4", ".mov", ".avi", ".gif") and not (f in OUR_FILMS and any("tools/" in r.get("Made by") for r in w.rows_of(f, "own"))):
            out.append("%s is a film" % f)
    return out


FILMS = {".jpg", ".jpeg", ".png", ".gif", ".webm", ".mp4", ".ogv", ".mov", ".ogg"}


def references(w):
    """Every photograph and film that was only looked at is in the list too."""
    out, md, seen = [], w.sources, set()
    links = {}                                                                   # file in refs/clips -> the links its README gives it
    for l in w.clip_list.splitlines():
        m = re.match(r"\| `([^`]+)` \|", l)
        if m:
            links[m.group(1)] = re.findall(r"\]\((https?://.*?)\)[,|]", l.replace(") |", "),|"))
    for p in sorted(x for x in w.refs.rglob("*") if x.is_file()):
        rel = p.relative_to(w.refs).as_posix()
        parts = rel.split("/")
        if parts[:2] == ["clips", "open"] and len(parts) > 3:
            key, page_ = "refs/clips/open/" + parts[2], (w.open_films.get(parts[2]) or {}).get("page")
            ok = bool(page_) and page_ in md
        elif parts[:2] == ["clips", "style-notes"]:
            key, urls = "refs/" + rel, re.findall(r"Source video: (https?://\S+)", read(p))
            ok = bool(urls) and all(u in md for u in urls)
        elif p.suffix.lower() in FILMS:
            key = "refs/" + rel
            ok = "`%s`" % key in md or any(u in md for u in links.get("/".join(parts[1:]), []))
        else:
            continue
        if not ok and key not in seen:
            seen.add(key)
            out.append("%s was looked at and is not in SOURCES.md" % key)
    return out


def workshop(w):
    """What it was made and tested with is named: the programs that tools/ calls, the weights it fetches."""
    flat = lambda s: re.sub(r"[^a-z0-9]", "", s.lower())
    text = flat(" ".join(r.get("What") + " " + r.get("Link") for r in w.rows if r.kind == "other"))
    code = "\n".join(read(p) for p in sorted((ROOT / "tools").rglob("*")) if p.suffix in (".py", ".sh") and "/build/" not in p.as_posix())
    need = {name for cmd, name in (("ffmpeg", "FFmpeg"), ("ffprobe", "FFmpeg"), ("whisper-cli", "whisper.cpp"), ("llama-server", "llama.cpp"), ("godot", "Godot"), ("blender", "Blender"))
            if re.search(r"[\"'/ ]%s[\"' \n]" % cmd, code)}
    track = read(ROOT / "tools/track/get_models.sh")
    need |= {m.group(1) for m in re.finditer(r"\$H/([\w.-]+/[\w.-]+)/resolve", track)} | {m.group(1) for m in re.finditer(r"\$M/([a-z]+)", track)}
    return ["tools/ use %s and SOURCES.md does not name it" % n for n in sorted(need) if flat(n) not in text]


def asks_credit(r):
    return LICENCES.get(r.licence, ("", True))[1]


def where(link):
    """The least of a link that leads to the thing. (A film on Wikimedia Commons is found by its title.)"""
    for pat in (r"freesound\.org/people/[^/]+/sounds/(\d+)", r"sketchfab\.com/3d-models/(\w+)", r"archive\.org/details/([^/]+)", r"(freemusicarchive\.org/music/[^/]+)"):
        m = re.search(pat, link)
        if m:
            return m.group(1)
    return "Wikimedia Commons" if "commons.wikimedia.org" in link else re.sub(r"^https?://(www\.)?", "", link).rstrip("/")


def page(w):
    """The page "Sources" in the game: every credit that is asked for, and fit to be read."""
    out, text, lines = [], norm(w.credits), w.credits.rstrip("\n").split("\n")
    if not w.credits:
        return ["there is no game/CREDITS.txt"]
    parts = {"": ""}
    key = ""
    for l in lines:
        if l.startswith("# "):
            key = l[2:]
        parts[key] = parts.get(key, "") + "\n" + l
    parts = {k: norm(v) for k, v in parts.items()}
    for r in w.borrowed:
        if not asks_credit(r) or not r.in_game:
            continue
        t = norm(r.title)
        if t not in text:
            out.append("%s: \"%s\" is not on the page" % (r, r.title))
        if NOBODY.search(r.get("Author")):                                       # complete() complains of it
            if "names no author" not in text:
                out.append("%s: the page does not say that its author is not known" % r)
        else:
            for a in re.split(r"[;,]\s*", r.get("Author")):
                if norm(a) and norm(a) not in text:
                    out.append("%s: %s is not on the page" % (r, a))
        here = [v for v in parts.values() if t in v]
        if here and not any(re.search(r"\bchanged\b|motion tracked from the film", v) for v in here):
            out.append("%s: the page does not say whether it was changed" % r)
        if here and not any(norm(r.licence) in v for v in here):
            out.append("%s: the page does not give its licence (%s)" % (r, r.licence))
        if here and not any(norm(where(r.get("Link"))) in v for v in here):
            out.append("%s: the page does not say where it is from (%s)" % (r, where(r.get("Link"))))
        if "motion tracked from the film" in r.get("What was changed") and here and not any("motion tracked from the film" in v for v in here):
            out.append("%s: the page does not say \"motion tracked from the film\"" % r)
    for l in sorted({r.licence for r in w.borrowed if r.in_game and r.licence in LICENCES}):
        if norm(LICENCES[l][0]) not in text:
            out.append("the page has no link to %s (%s)" % (l, LICENCES[l][0]))
    for must in PAGE_MUST:
        if norm(must) not in text:
            out.append("the page does not have: %s" % must)
    from fontTools.ttLib import TTFont
    faces = {}
    for name in ("DINishCondensed-Regular", "DINishCondensed-Medium"):
        t = TTFont(w.game / "fonts" / (name + ".ttf"))
        faces[name] = (t.getBestCmap(), t["hmtx"], t["head"].unitsPerEm)
    for i, l in enumerate(lines, 1):
        head = l.startswith("# ")
        s = l[2:] if head else l
        cmap, hmtx, em = faces["DINishCondensed-Medium" if head else "DINishCondensed-Regular"]
        bad = sorted({c for c in s if ord(c) not in cmap})
        if bad:
            out.append("CREDITS.txt:%d the type has no %s" % (i, " ".join(bad)))
        if len(s) > WIDTH:
            out.append("CREDITS.txt:%d is %d characters long" % (i, len(s)))
        px = sum(hmtx[cmap[ord(c)]][0] for c in s if ord(c) in cmap) * (34 if head else 26) / em
        if px > PAGE:
            out.append("CREDITS.txt:%d is %d points wide" % (i, px))
        if l != l.rstrip() or "\t" in l or l.startswith("#") and not head:
            out.append("CREDITS.txt:%d has a tab, a blank at its end or a # that is no heading" % i)
    if len(lines) > LINES:
        out.append("CREDITS.txt has %d lines" % len(lines))
    if not any(l.startswith("# ") for l in lines):
        out.append("CREDITS.txt has no headings")
    return out


def texts(w):
    """LICENSES.txt: every notice that has to come along, as it was given."""
    if not w.licences:
        return ["there is no game/LICENSES.txt"]
    out, t = [], norm(w.licences)
    e = engine_says()
    if norm(e["licence"]) not in t:
        out.append("the engine's licence is not in it, word for word")
    for c in e["components"]:
        if norm(c["name"]) not in t:
            out.append("the engine's part \"%s\" is not in it" % c["name"])
        for p in c["parts"]:
            out += ["the engine's part \"%s\": \"%s\" is not in it" % (c["name"], x) for x in p["copyright"] if norm(x) not in t]
    out += ["the text of %s is not in it" % k for k, v in e["texts"].items() if norm(v) not in t]
    for p in [w.game / "fonts/DINish-OFL.txt", ROOT / "assets_src/characters/rocketbox_previews/LICENSE.md"]:
        if p.exists() and norm(read(p)) not in t:
            out.append("the text of %s is not in it" % p.relative_to(p.parents[1]))
    for must in ("Copyright (c) 2020 Microsoft", "Permission is hereby granted, free of charge", CMU, "SIL OPEN FONT LICENSE Version 1.1", "MoltenVK", "cereal", "SPIRV-Tools",
                 "AccessKit", "Portions of this software are copyright", "based in part on the work of the Independent JPEG Group", "Apache License"):
        if norm(must) not in t:
            out.append("it does not have: %s" % must)
    for r in w.borrowed:
        for k in (r.title, r.get("Link"), LICENCES.get(r.licence, ("",))[0]):
            if norm(k) not in t:
                out.append("%s: \"%s\" is not in it" % (r, k))
        if asks_credit(r) and r.in_game and r.get("What was changed") and norm(r.get("What was changed").split(";")[0].split(",")[0]) not in t:
            out.append("%s: it does not say what was changed" % r)
    return out


def exported(w):
    """The two texts ship, and the preset takes them by name of their kind."""
    out = []
    if "*.txt" not in w.filter("include_filter"):
        out.append("export_presets.cfg does not take *.txt")
    return out + ["%s is not exported" % f for f in ("CREDITS.txt", "LICENSES.txt", "fonts/DINish-OFL.txt") if f not in w.ships]


def fresh(w):
    """SOURCES.md and the two texts are what tools/build/sources.py writes from the records as they are now."""
    r = subprocess.run([sys.executable, "-I", str(ROOT / "tools/build/sources.py"), "--check", "--game", str(w.game)], capture_output=True, text=True, timeout=900)
    return [l for l in (r.stdout + r.stderr).splitlines() if l.startswith(("is out of date", "NOT ACCOUNTED", "Traceback")) or "Error" in l] or (["sources.py --check failed"] if r.returncode else [])


def icon(w):
    """The app has a picture of its own. Without one the export puts the engine's mark on it."""
    if w.icon:
        return [] if (w.game / w.icon).exists() else ["the app's icon %s does not exist" % w.icon]
    row = [r for r in w.borrowed if "app:Contents/Resources/icon.icns" in r.paths]
    return ["no icon is set: the app carries the mark of its engine, %s" % ("a placeholder (its row is there)" if row else "and no row says so")]


# ------------------------------------------------------------------------------------------------ a built app

def pck_files(path):
    """Names of the files in a Godot pack (formats 2 to 4)."""
    with open(path, "rb") as f:
        magic, form = struct.unpack("<4sI", f.read(8))
        if magic != b"GDPC" or form not in (2, 3, 4):
            raise ValueError("%s is not a pack this reads (%r %d)" % (path, magic, form))
        f.read(12)
        flags, base = struct.unpack("<IQ", f.read(12))
        if flags & 1:
            raise ValueError("its list is encrypted")
        at = struct.unpack("<Q", f.read(8))[0] if form >= 3 else 0
        f.read(64)
        if at:
            f.seek(at)
        out = []
        for _ in range(struct.unpack("<I", f.read(4))[0]):
            n = struct.unpack("<I", f.read(4))[0]
            out.append(f.read(n).rstrip(b"\0").decode("utf8").removeprefix("res://"))
            f.read(36)
        return out


def trace(w, names):
    """Each file of a pack back to the file of the project it was made from. Returns (project files, complaints)."""
    md5 = {hashlib.md5(("res://" + f).encode()).hexdigest(): f for f in w.files}
    house = {"project.binary", ".godot/global_script_class_cache.cfg", ".godot/uid_cache.bin", ".godot/extension_list.cfg"}
    got, out, have = set(), [], set(w.files)
    for n in names:
        if n in house:
            continue
        m = re.match(r"\.godot/(imported|exported)/(.*/)?(export-)?.*?([0-9a-f]{32})", n)
        src = md5.get(m.group(4)) if m else next((s for s in (n.removesuffix(".import").removesuffix(".remap"), n.removesuffix(".gdc") + ".gd") if s in have), None)
        if src is None:
            out.append("%s is in the pack and comes from no file of the project" % n)
        else:
            got.add(src)
    return got, out


def built(w, app):
    app, out = Path(app), []
    packs = sorted(app.glob("Contents/Resources/*.pck"))
    if not packs:
        return ["%s has no pack" % app]
    for pack in packs:
        got, bad = trace(w, pck_files(pack))
        out += bad
        named = {p for r in w.borrowed + w.own for p in r.paths}
        out += ["%s is in the app and nothing in SOURCES.md says where it is from" % f for f in sorted(got) if Path(f).suffix not in OURS and f not in named]
        out += ["%s is in the app, though the preset leaves it out" % f for f in sorted(got - set(w.ships))]
        out += ["%s is not in the app" % f for f in ("CREDITS.txt", "LICENSES.txt") if f not in got]
        out += ["%s should be in the app and is not" % f for f in w.ships if f not in got and f not in ("CREDITS.txt", "LICENSES.txt")]
    for d, _, fs in os.walk(app):
        for f in fs:
            rel = str(Path(d, f).relative_to(app))
            if not rel.endswith((".pck", "CodeResources", "CREDITS.txt", "LICENSES.txt", "DINish-OFL.txt", "SOURCES.md")) and rel not in w.app_files:
                out.append("%s is in the app and is not known" % rel)
    b, text = (app / "Contents/MacOS" / w.name).read_bytes(), norm(w.licences)
    for mark, name in ((b"MoltenVK version", "MoltenVK"), (b"N6cereal", "cereal"), (b"spvtools", "SPIRV-Tools"), (b"accesskit_consumer", "AccessKit"), (b"objc2-foundation-", "objc2"),
                       (b"hashbrown-", "hashbrown"), (b"/rustc/", "Rust standard library"), (b"/uuid-", "uuid")):
        if mark in b and norm(name) not in text:
            out.append("%s is in the program and LICENSES.txt does not name it" % name)
    crates = {m.group(1).decode() for m in re.finditer(rb"index\.crates\.io-[0-9a-f]+/([A-Za-z0-9_-]+?)-\d", b)}
    out += ["the crate %s is in the program and LICENSES.txt does not name it" % c for c in sorted(crates) if norm(c) not in text]
    return out


# ------------------------------------------------------------------------------------------------ the rules on the real thing

RULES = (accounted, ghosts, complete, may_ship, marks, titles, share_alike, own_work, notes_agree, code_is_ours, code_borrowed, getups, sounds, rooms, songs, motion, pictures, skater, fonts, study, references, workshop, page, texts, exported, fresh, icon)


class OnTheGame(unittest.TestCase):
    """Each rule on game/, SOURCES.md and the two texts."""

    def hold(self, rule, *more):
        bad = rule(WORLD, *more)
        self.assertEqual(len(bad), 0, "\n  " + "\n  ".join(bad[:60] + (["and %d more" % (len(bad) - 60)] if len(bad) > 60 else [])))


for _r in RULES:
    def _t(self, rule=_r):
        self.hold(rule)
    _t.__doc__ = _r.__doc__
    setattr(OnTheGame, "test_" + _r.__name__, _t)


class OnTheApp(unittest.TestCase):
    """A built app: --app "DIR/Every Skater.app\""""

    def test_built(self):
        if not APP_DIR:
            self.skipTest("no --app given")
        bad = built(WORLD, APP_DIR)
        self.assertEqual(len(bad), 0, "\n  " + "\n  ".join(bad[:80]))


# ------------------------------------------------------------------------------------------------ the rules bite

HEAD = "| Source | Author | Licence | Link | Taken | What was changed | Ships as |\n|---|---|---|---|---|---|---|\n"
GOOD = "| “A thing” | Somebody | CC BY 4.0 | https://example.org/a | 2026-11-25 | cut; levelled | `audio/sfx/a.wav` |\n"
OWN = "| What | Made by | Ships as |\n|---|---|---|\n"


class TheRulesBite(unittest.TestCase):
    """A rule that lets a planted fault through proves nothing. Small made-up worlds, and the real one with one thing broken."""

    def world(self, md="", files=("audio/sfx/a.wav",), **kw):
        w = copy.copy(WORLD)
        base = dict(files=list(files), sources=md, sfx=[], room={}, music=[], clips={}, getups=[], art="", tex=None, credits="", licences="")
        base.update(kw)
        return w.but(**base)

    def bites(self, rule, w, *words):
        bad = rule(w)
        self.assertTrue(any(all(x in b for x in words) for b in bad), "%s let it through: %s" % (rule.__name__, bad[:5]))

    def quiet(self, rule, w):
        self.assertEqual(rule(w), [])

    def test_a_good_row_is_let_through(self):
        w = self.world("## Sound\n\n" + HEAD + GOOD)
        for r in (accounted, ghosts, complete, may_ship):
            self.quiet(r, w)

    def test_a_file_without_a_row(self):
        self.bites(accounted, self.world("## Sound\n\n" + HEAD + GOOD, files=["audio/sfx/a.wav", "audio/sfx/b.wav"]), "b.wav")

    def test_a_row_must_not_swallow_with_a_star(self):
        self.bites(accounted, self.world("## Sound\n\n" + HEAD + GOOD.replace("a.wav", "*.wav")), "a.wav")

    def test_code_needs_no_row_but_tests_and_notes_do_not_ship(self):
        w = self.world("", files=["src/a.gd", "src/a.gdshader", "tests/t.gd", "tests/x.png", "a.md", "src/a.gd.uid", "x.png.import", "project.godot", "export_presets.cfg"])
        self.quiet(accounted, w)
        self.assertEqual(w.ships, ["src/a.gd", "src/a.gdshader"])

    def test_what_the_filters_take(self):
        w = self.world("", files=["a.bin", "b.dat", "c.txt", "deep/d.json", "tests/e.json", "f.res"])
        self.assertEqual(w.ships, ["a.bin", "c.txt", "deep/d.json", "f.res"])

    def test_a_row_for_a_file_that_is_gone(self):
        self.bites(ghosts, self.world("## Sound\n\n" + HEAD + GOOD, files=[]), "a.wav", "does not exist")
        self.bites(ghosts, self.world("## Sound\n\n" + HEAD + GOOD.replace("audio/sfx", "tests"), files=["tests/a.wav"]), "is not exported")
        self.bites(ghosts, self.world("## Sound\n\n" + HEAD + GOOD.replace("audio/sfx/a.wav", "app:Contents/Other"), files=[]), "no part of the app")
        self.bites(ghosts, self.world("## Own\n\n" + OWN + "| Level | `tools/level/build.py` | `level/x.bin` |\n", files=[]), "level/x.bin")

    def test_the_logo_of_every_is_not_free(self):
        row = "| “Logo of Every” | Every | not free: the mark of Every (used by order of Ryan, who works for Every) | https://every.to | 2026-11-29 | not changed; drawn small | `src/ui/every_logo.png` |\n"
        said = "The logo of Every belongs to Every."
        base = dict(files=["src/ui/every_logo.png"], credits=said, licences=said)
        w = self.world("## Marks\n\n" + HEAD + row, **base)
        for r in (accounted, ghosts, complete, may_ship, marks):
            self.quiet(r, w)
        self.bites(marks, self.world("## Own\n\n" + OWN + "| Logo | `a.py` | `src/ui/every_logo.png` |\n", **base), "every_logo.png", "no row")
        self.bites(marks, self.world("## Marks\n\n" + HEAD + row.replace("Logo of Every", "A song"), **base), "only the logo")
        self.bites(marks, self.world("## Marks\n\n" + HEAD + row.replace(" (used by order of Ryan, who works for Every)", ""), **base), "by whose order")
        self.bites(marks, self.world("## Marks\n\n" + HEAD + row.replace("not changed; drawn small", "stretched"), **base), "never changed")
        self.bites(marks, self.world("## Marks\n\n" + HEAD + row, **dict(base, credits="")), "CREDITS.txt")
        self.bites(marks, self.world("Nothing here is non-commercial, forbids changes.\n\n## Marks\n\n" + HEAD + row, **base), "unfree")
        self.quiet(marks, self.world("", files=["src/ui/everything.png", "art/very.png"]))
        self.bites(marks, self.world("", files=["icon/boot.png"]), "boot.png", "no row")

    def test_a_film_in_the_game_is_our_own_or_none(self):
        own = "## Own\n\n" + OWN + "| The splash | `tools/ui/splash.py` | `src/ui/splash.ogv` |\n"
        self.quiet(study, self.world(own, files=["src/ui/splash.ogv"]))
        self.bites(study, self.world("", files=["src/ui/splash.ogv"]), "is a film")
        self.bites(study, self.world(own.replace("`tools/ui/splash.py`", "by hand"), files=["src/ui/splash.ogv"]), "is a film")
        self.bites(study, self.world(own.replace("splash.ogv", "other.ogv"), files=["src/ui/other.ogv"]), "is a film")

    def test_the_texts_begin_with_the_name(self):
        w = self.world("", credits="# Every Skater\nx", licences="EVERY SKATER: CREDITS\n").but(project='config/name="Every Skater"\n')
        self.quiet(titles, w)
        self.bites(titles, w.but(credits="# Tailrace\n"), "CREDITS.txt")
        self.bites(titles, w.but(licences="TAILRACE: CREDITS\n"), "LICENSES.txt")

    def test_a_row_with_a_hole(self):
        for a, b, word in (("CC BY 4.0", "", "no licence"), ("https://example.org/a", "", "no link"), ("https://example.org/a", "from a friend", "no link"), ("Somebody", "", "author"),
                           ("Somebody", "unknown", "author"), ("Somebody", "(no creator given; see the item page)", "author"), ("2026-11-25", "", "the day"), ("2026-11-25", "last week", "the day"),
                           ("cut; levelled", "", "What was changed"), ("“A thing”", "", "Source"), ("`audio/sfx/a.wav`", "", "Ships as")):
            self.bites(complete, self.world("## Sound\n\n" + HEAD + GOOD.replace(a, b)), word)
        self.bites(complete, self.world("## Sound\n\n" + HEAD + GOOD.replace(" | cut; levelled", "")), "cells")
        self.bites(complete, self.world("## Tools\n\n| What | Licence | Link |\n|---|---|---|\n| Hammer | | https://example.org |\n"), "no licence")
        self.bites(complete, self.world("## Tools\n\n| What | Licence | Link |\n|---|---|---|\n| Hammer | MIT | |\n"), "no link")

    def test_licences_under_which_nothing_ships(self):
        for l in ("CC BY-NC 4.0", "CC BY-NC-SA 3.0", "CC BY-ND 4.0", "CC BY-NC-ND 4.0", "unknown", "All rights reserved", "No open licence confirmed", "RemArc, non-commercial use only", "free for personal use",
                  "Sampling+ 1.0", "freeware", "Qwen Research Licence, research use only", "CC BY 9.0", "licence not recorded", "?"):
            self.bites(may_ship, self.world("## Sound\n\n" + HEAD + GOOD.replace("CC BY 4.0", l)), "SOURCES.md")
        for l in LICENCES:
            self.quiet(may_ship, self.world("## Sound\n\n" + HEAD + GOOD.replace("CC BY 4.0", l)))

    def test_share_alike_has_to_be_marked(self):
        row = GOOD.replace("CC BY 4.0", "CC BY-SA 4.0")
        marked = row.replace("CC BY-SA 4.0", "CC BY-SA 4.0 (share-alike)")
        part = "# S\n\n## Share-alike\n\n- “A thing” by Somebody\n\n## Sound\n\n"
        page_ = "# Sound\n“A thing” by Somebody, CC BY-SA 4.0\nshare-alike"
        self.quiet(share_alike, self.world(part + HEAD + marked, credits=page_))
        self.bites(share_alike, self.world(part + HEAD + row, credits=page_), "not marked share-alike")
        self.bites(share_alike, self.world("## Sound\n\n" + HEAD + marked, credits=page_), "not under")
        self.bites(share_alike, self.world(part + HEAD + marked, credits="# Sound\n“A thing” by Somebody, CC BY-SA 4.0"), "CREDITS.txt")
        self.bites(share_alike, self.world(part + HEAD + marked, credits="# Sound\nshare-alike"), "CREDITS.txt")
        t = {"file": "res://audio/sfx/a.wav", "title": "A thing", "licence": "CC BY 4.0 (BY-SA 4.0 elsewhere)", "share_alike": True}
        self.bites(share_alike, self.world("## Sound\n\n" + HEAD + GOOD, music=[t]), "music_manifest.json")
        c = GOOD.replace("`audio/sfx/a.wav`", "`anim/clips.json` (push)")
        self.bites(share_alike, self.world("## Sound\n\n" + HEAD + c, files=["anim/clips.json"], clips={"push": {"licence": "CC BY-SA 4.0"}}), "clip push")

    def test_own_work_names_its_tool(self):
        row = "| Level | %s | `x/components_a.res` |\n"                             # licences.gd writes a key called "components"
        own = lambda by, r=row: self.world("## Own\n\n" + OWN + r % by, files=["x/components_a.res"])
        self.quiet(own_work, own("`tools/build/licences.gd`"))
        self.quiet(own_work, own("`tools/nothing_at_all`, `tools/build`").but(sources="## Own\n\n" + OWN + row % "`tools/build`"))
        self.bites(own_work, own("`tools/nothing/here.py`"), "there is no")
        self.bites(own_work, own("us"), "made by what")
        self.bites(own_work, own("by hand"), "not in git")
        self.bites(own_work, own("`tools/build/licences.gd`", row.replace("components", "sticker")), "none of its tools knows")
        self.quiet(own_work, self.world("## Own\n\n" + OWN + "| Poses | by hand | `anim/poses.json` |\n", files=["anim/poses.json"]))

    def test_records_that_disagree(self):
        m = {"file": "res://audio/sfx/a.wav", "source_url": "https://example.org/a", "author": "Some%20body", "licence": "CC BY 4.0", "source_id": "x_1"}
        md = "## Sound\n\n" + HEAD + GOOD.replace("Somebody", "Some body")
        self.quiet(sounds, self.world(md, sfx=[m]))
        self.bites(sounds, self.world(md, sfx=[dict(m, licence="CC BY 3.0")]), "its record has")
        self.bites(sounds, self.world(md, sfx=[dict(m, author="Nobody")]), "its author")
        self.bites(sounds, self.world(md, sfx=[dict(m, source_url="https://example.org/b")]), "no row with its link")
        self.bites(sounds, self.world(md, sfx=[]), "is not in sfx_manifest.json")
        self.bites(sounds, self.world(md, sfx=[m, dict(m, file="res://audio/sfx/c.wav")]), "does not ship")
        self.bites(sounds, self.world(md, sfx=[dict(m, source_id="refs/clips/real/raw")]), "not one of the downloads")
        q = {"places": [{"kind": "hall", "author": "Somebody", "licence": "CC BY 4.0", "page": "https://example.org/a"}], "files": [{"file": "res://audio/room/hall_a_01.ogg", "room": "hall", "of": ["res://audio/sfx/a.wav"]}]}
        a = {"file": "res://audio/sfx/a.wav"}
        md = "## Rooms\n\n" + HEAD + GOOD.replace("audio/sfx/a.wav", "audio/room/hall_a_01.ogg")
        f = ["audio/room/hall_a_01.ogg"]
        self.quiet(rooms, self.world(md, files=f, room=q, sfx=[a]))
        self.bites(rooms, self.world(md, files=f, room=q, sfx=[]), "is not in sfx_manifest.json")
        self.bites(rooms, self.world(md, files=f, room=dict(q, places=[dict(q["places"][0], page="https://example.org/b")]), sfx=[a]), "no row with its link")
        self.bites(rooms, self.world(md, files=f, room=dict(q, places=[]), sfx=[a]), "no place hall")
        self.bites(rooms, self.world(md, files=f + ["audio/room/b.ogg"], room=q, sfx=[a]), "b.ogg is not in room_manifest.json")
        self.bites(rooms, self.world(md, files=[], room=q, sfx=[a]), "does not ship")
        t = {"file": "res://audio/music/a.ogg", "title": "A thing", "artist": "Somebody", "licence": "CC BY 4.0", "page": "https://example.org/a"}
        md = "## Music\n\n" + HEAD + GOOD.replace("audio/sfx/a.wav", "audio/music/a.ogg")
        self.quiet(songs, self.world(md, files=["audio/music/a.ogg"], music=[t]))
        self.bites(songs, self.world(md, files=["audio/music/a.ogg"], music=[dict(t, title="Another")]), "is not its title")
        self.bites(songs, self.world(md, files=["audio/music/a.ogg"], music=[dict(t, licence="CC BY-SA 4.0")]), "its record has")
        self.bites(songs, self.world(md, files=["audio/music/a.ogg", "audio/music/b.ogg"], music=[t]), "b.ogg")
        md = "## Pictures\n\n" + HEAD + GOOD.replace("audio/sfx/a.wav", "art/tex/a_a.res")
        art = "| a | Somebody | CC BY 4.0 | https://example.org/a | recoloured | tex/a_a.res |\n"
        self.quiet(pictures, self.world(md, files=["art/tex/a_a.res"], art=art))
        self.bites(pictures, self.world(md, files=["art/tex/a_a.res"], art=art.replace("4.0", "3.0")), "its record has")
        self.bites(pictures, self.world(md, files=["art/tex/a_a.res"], art=art.replace("/a |", "/b |")), "no row with the link")
        self.bites(pictures, self.world(md, files=["art/tex/a_a.res"], art=art.replace("a_a", "gone_a")), "does not ship")
        tex = {"a": {"from": [{"author": "Other", "licence": "CC BY 4.0", "page": "https://example.org/c"}]}}
        self.bites(pictures, self.world(md, files=["art/tex/a_a.res"], tex=tex), "https://example.org/c")

    def test_motion_from_a_closed_film(self):
        f = "anim/clips.json"
        credit = dict(title="Film", author="Somebody", licence="CC BY 4.0", page="https://example.org/a")
        seg = dict(source=dict(file="refs/clips/open/film/film.webm", open_licence=True, credit=credit))
        clip = {"push": dict(segment="s", licence="CC BY 4.0", source="Film, Somebody, https://example.org/a")}
        md = "## Motion\n\n" + HEAD + GOOD.replace("`audio/sfx/a.wav`", "`anim/clips.json` (push)").replace("cut; levelled", "motion tracked from the film")
        base = dict(files=[f], clips=clip, segment=lambda s: seg, open_films={"film": dict(licence_url="https://creativecommons.org/licenses/by/4.0")}, clip_list="", credit_list="https://example.org/a")
        self.quiet(motion, self.world(md, **base))
        self.bites(motion, self.world(md.replace("motion tracked from the film", "cut"), **base), "motion tracked from the film")
        self.bites(motion, self.world(md.replace("(push)", "(push, jump)"), **base), "jump is listed")
        self.bites(motion, self.world(md.replace("(push)", "(roll)"), **base), "clip push has no row")
        self.bites(motion, self.world(md.replace("CC BY 4.0", "CC BY 3.0"), **base), "its record has")
        closed = dict(source=dict(seg["source"], open_licence=False))
        self.bites(motion, self.world(md, **dict(base, segment=lambda s: closed)), "not from openly licensed film")
        self.bites(motion, self.world(md, **dict(base, segment=lambda s: None)), "no record of its segment")
        game = dict(source=dict(seg["source"], file="refs/clips/games/session-trailer.webm"))
        lst = "| `games/session-trailer.webm` | 1920 | a trailer | Internet Archive. No open licence confirmed |\n| `real/film.webm` | 1280 | a film | Commons, Somebody, CC BY 4.0 |\n"
        self.bites(motion, self.world(md, **dict(base, segment=lambda s: game, clip_list=lst)), "no open licence")
        real = dict(source=dict(seg["source"], file="refs/clips/real/film.webm"))
        self.quiet(motion, self.world(md, **dict(base, segment=lambda s: real, clip_list=lst)))
        self.bites(motion, self.world(md, **dict(base, credit_list="")), "OPEN_SOURCES.md")
        self.bites(motion, self.world(md, **dict(base, open_films={"film": dict(licence_url="https://creativecommons.org/licenses/by-nc/4.0")})), "BY-NC")
        self.bites(motion, self.world(md, **dict(base, getups=[dict(name="140_01")])), "get-up 140_01 has no row")

    def test_study_footage_in_the_game(self):
        with tempfile.TemporaryDirectory() as d:
            for p in ("refs/clips/real/a.webm", "game/x.bin", "game/y.bin", "game/z.mp4"):
                Path(d, p).parent.mkdir(parents=True, exist_ok=True)
                Path(d, p).write_bytes(b"other" if p.endswith(("y.bin", "z.mp4")) else b"pictures of skating")
            w = self.world("", files=["x.bin", "y.bin"], game=Path(d, "game"), refs=Path(d, "refs"))
            self.assertEqual(study(w), ["x.bin is a file of refs/"])
            self.bites(study, w.but(files=["z.mp4"], presets=w.presets.replace("*.txt", "*.mp4")), "is a film")

    def test_code_with_a_notice(self):
        with tempfile.TemporaryDirectory() as d:
            for i, l in enumerate(("// from https://www.shadertoy.com/view/abc", "# Copyright (c) 2021 Somebody", "# adapted from a book", "# SPDX-License-Identifier: MIT", "var credit := 3")):
                Path(d, "a%d.gd" % i).write_text(l + "\n")
            bad = code_is_ours(self.world("", files=["a%d.gd" % i for i in range(5)], game=Path(d)))
            self.assertEqual([b.split(":")[0] for b in bad], ["a0.gd", "a1.gd", "a2.gd", "a3.gd"])

    def test_borrowed_code_without_a_notice(self):
        with tempfile.TemporaryDirectory() as d:
            Path(d, "a.gdshader").write_text("float hash12(vec2 p) {\n\tvec3 q = fract(vec3(p.xyx) * 0.1031);\n}\n")
            Path(d, "b.gdshader").write_text("\tvec3 c = clamp(((b + d + f + h) * w + e) / (1.0 + 4.0 * w), 0.0, 1.0);\n")
            Path(d, "c.gdshader").write_text("\treturn fract(52.9829189 * fract(dot(at, vec2(0.06711056, 0.00583715))));\n")
            w = self.world("", files=["a.gdshader", "b.gdshader", "c.gdshader"], game=Path(d), licences="", credits="")
            for f, word in (("a", "no row"), ("b", "no row"), ("a", "does not have"), ("c", "Methods")):
                self.bites(code_borrowed, w, f + ".gdshader", word)
            rows = ("| “Hash without Sine” | David Hoskins | MIT | https://example.org/h | 2026-11-29 | written out again | `a.gdshader` |\n"
                    "| “FidelityFX CAS” | Advanced Micro Devices, Inc. | MIT | https://example.org/c | 2026-11-29 | written out again | `b.gdshader` |\n")
            meth = "\n## Methods\n\n| What | Whose | Link | In |\n|---|---|---|---|\n| Interleaved gradient noise | Jorge Jimenez | https://example.org | `c.gdshader` |\n"
            good = w.but(sources="## Engine and libraries\n\n" + HEAD + rows + meth, licences="Copyright (c) 2014 David Hoskins\nCopyright (c) 2017-2019 Advanced Micro Devices, Inc.", credits="David Hoskins, Advanced Micro Devices, Inc.")
            self.quiet(code_borrowed, good)
            self.bites(code_borrowed, good.but(licences="Copyright (c) 2014 David Hoskins"), "b.gdshader", "does not have")
            self.bites(code_borrowed, good.but(files=["a.gdshader", "b.gdshader"]), "c.gdshader", "not shipped")

    def test_a_get_up_after_a_film(self):
        row = "## Motion\n\nThe keys were set after a film, and no segment of it is in the game.\n\n## Motion: our own part\n\n" + OWN + "| Getting up, set after refs/clips/real/raw-mayhem-2021.mp4 | `tools/anim/build_lunges.py` | `anim/getups.json` |\n"
        w = self.world(row, files=["anim/getups.json"], credits="", licences="")
        self.quiet(getups, w)
        self.bites(getups, w.but(sources=row.replace("raw-mayhem-2021.mp4", "a film")), "does not name the film")
        self.bites(getups, w.but(credits="Getting up after a fall: “CMU Graphics Lab Motion Capture Database”"), "CMU")
        self.bites(getups, w.but(licences="CMU Graphics Lab Motion Capture Database (getting up after a fall)"), "CMU")
        self.bites(getups, w.but(sources=row.replace("no segment of it is in the game", "")), "Motion")

    def test_a_name_inside_a_file(self):
        with tempfile.TemporaryDirectory() as d:
            j = json.dumps({"asset": {"version": "2.0", "copyright": "Hat by arkify"}}).encode()
            j += b" " * (-len(j) % 4)
            Path(d, "a.glb").write_bytes(b"glTF" + struct.pack("<II", 2, 20 + len(j)) + struct.pack("<I4s", len(j), b"JSON") + j)
            png = lambda k, v: struct.pack(">I4s", len(v), k) + v + b"crc."
            Path(d, "b.png").write_bytes(b"\x89PNG\r\n\x1a\n" + png(b"tEXt", b"Author\0Somebody"))
            Path(d, "c.wav").write_bytes(b"RIFF\0\0\0\0WAVE" + b"LIST" + struct.pack("<I", 12) + b"INFOIARTJoe ")
            Path(d, "d.jpg").write_bytes(b"\xff\xd8\xff\xfe\x00\x0bby nobody" + b"\xff\xda")
            vc = struct.pack("<I", 3) + b"abc" + struct.pack("<I", 2) + struct.pack("<I", 10) + b"ENCODER=xy" + struct.pack("<I", 10) + b"ARTIST=Joe"
            Path(d, "e.ogg").write_bytes(b"OggS....\x03vorbis" + vc)
            md = "## Own\n\n" + OWN + "| All | by hand | `a.glb` `b.png` `c.wav` `d.jpg` `e.ogg` |\n"
            w = self.world(md, files=["a.glb", "b.png", "c.wav", "d.jpg", "e.ogg"], game=Path(d))
            bad = notes_agree(w)
            self.assertEqual(len(bad), 5, bad)
            self.assertIn("arkify", bad[0])
            row = HEAD + GOOD.replace("“A thing” | Somebody", "“Beanie” | arkify").replace("audio/sfx/a.wav", "a.glb")
            self.assertEqual(len(notes_agree(w.but(sources=md + "\n## Hat\n\n" + row))), 4)

    def test_the_page(self):
        need = ["# Engine", "MIT, changed"]
        for s in PAGE_MUST:
            need += [""] if len(need) < 3 else []
            for word in s.split():
                if len(need[-1]) + len(word) < 90 and need[-1]:
                    need[-1] += " " + word
                else:
                    need.append(word)
            need.append("")
        need = "\n".join(x for x in need if x) + "\n"
        good = need + "# Sound\nAll were changed: cut.\n“A thing” by Somebody, CC BY 4.0, example.org/a.\n# Licences\nCC BY 4.0: creativecommons.org/licenses/by/4.0\n"
        md = "## Sound\n\n" + HEAD + GOOD
        w = self.world(md, credits=good)
        self.quiet(page, w)
        for a, b, word in (("“A thing”", "“A thin”", "is not on the page"), ("Somebody", "Sombody", "Somebody is not on the page"), ("All were changed: cut.", "", "whether it was changed"),
                           ("creativecommons.org/licenses/by/4.0", "", "no link"), ("Somebody, CC BY 4.0", "Somebody", "does not give its licence"), ("Godot Engine", "Godo", "Godot Engine"), ("mocap.cs", "mocap", "The data used"), ("example.org/a", "example.org", "where it is from"),
                           ("All were", "All ☃ were", "the type has no"), ("All were", "x" * 110 + " All were", "characters long"), ("All were", "W" * 104 + "\nAll were", "points wide"), ("All were", "All\twere", "a tab"), ("# Sound", "#Sound", "no heading")):
            self.bites(page, w.but(credits=good.replace(a, b)), word)
        nobody = md.replace("Somebody", "unknown")
        self.bites(page, w.but(sources=nobody, credits=good.replace("Somebody", "its maker")), "its author is not known")
        self.quiet(page, w.but(sources=nobody, credits=good.replace("by Somebody", "(its page names no author)")))
        for s in PAGE_MUST:
            self.assertTrue(page(w.but(credits=good.replace(s.split()[-1], ""))), s)
        self.bites(page, w.but(credits=good + "\n" * 3 + "a\n" * 300), "lines")
        self.bites(page, w.but(sources=md.replace("cut; levelled", "motion tracked from the film"), credits=good), "motion tracked from the film")

    def test_the_texts(self):
        good = WORLD.licences
        if not good:
            self.skipTest("there is no LICENSES.txt yet")
        e = engine_says()
        for cut in (e["licence"].splitlines()[0], e["components"][5]["name"], e["components"][40]["parts"][0]["copyright"][0], e["texts"]["FTL"].strip().splitlines()[5], "Copyright (c) 2020 Microsoft", "MoltenVK",
                    "SIL OPEN FONT LICENSE Version 1.1", "NSF EIA-0196217"):
            self.assertIn(cut, good)
            self.assertTrue(texts(WORLD.but(licences=good.replace(cut, ""))), cut)
        for asks in (True, False):
            r = next(r for r in WORLD.borrowed if asks_credit(r) is asks and r.in_game)
            self.bites(texts, WORLD.but(licences=good.replace(r.get("Link"), "")), r.get("Link"))
        self.assertTrue(texts(WORLD.but(licences="")))

    def test_a_picture_that_is_not_the_one_in_the_model(self):
        with tempfile.TemporaryDirectory() as d:
            pics = [b"first picture", b"the second"]
            j = json.dumps({"asset": {}, "images": [{"name": "Head_albedo", "bufferView": 0}, {"name": "Head_orm", "bufferView": 1}],
                            "bufferViews": [{"byteLength": len(pics[0])}, {"byteOffset": len(pics[0]), "byteLength": len(pics[1])}]}).encode()
            j += b" " * (-len(j) % 4)
            b = b"".join(pics)
            Path(d, "char/hero").mkdir(parents=True)
            Path(d, "char/hero/hero.glb").write_bytes(b"glTF" + struct.pack("<II", 2, 0) + struct.pack("<I4s", len(j), b"JSON") + j + struct.pack("<I4s", len(b), b"BIN\0") + b)
            Path(d, "char/hero/hero_Head_albedo.jpg").write_bytes(pics[0])
            Path(d, "char/hero/hero_Head_orm.jpg").write_bytes(b"somebody else's")
            Path(d, "char/hero/hero_New_albedo.png").write_bytes(b"from nowhere")
            self.assertEqual(pictures_inside(Path(d, "char/hero/hero.glb")), {"Head_albedo": pics[0], "Head_orm": pics[1]})
            bad = [x for x in skater(self.world("", files=["char/hero/hero.glb", "char/hero/hero_Head_albedo.jpg", "char/hero/hero_Head_orm.jpg", "char/hero/hero_New_albedo.png"], game=Path(d))) if "is not the picture" in x]
            self.assertEqual([x.split()[0] for x in bad], ["char/hero/hero_Head_orm.jpg", "char/hero/hero_New_albedo.png"])

    def test_where_a_thing_is_from(self):
        for link, least in (("https://freesound.org/people/ars4063/sounds/620076/", "620076"), ("https://sketchfab.com/3d-models/71b55cf7cb4c48f29e170b95b7e7bce0", "71b55cf7cb4c48f29e170b95b7e7bce0"),
                            ("https://archive.org/details/DanCallahanAGameofSKATE", "DanCallahanAGameofSKATE"), ("https://freemusicarchive.org/music/Salmo/Salmo/SALMO_-_x", "freemusicarchive.org/music/Salmo"),
                            ("https://commons.wikimedia.org/wiki/File:Kickflip.ogv", "Wikimedia Commons"), ("https://www.example.org/a/", "example.org/a")):
            self.assertEqual(where(link), least)

    def test_poses_of_the_clothes(self):
        row = next(r for r in WORLD.rows if r.licence == "CMU mocap terms")
        lines = WORLD.sources.splitlines()
        one = next(iter(row.details["char/hero/hero.glb"]))
        for a, b, word in ((one, "000_00", "shapes the clothes"), (one, one + ", 999_99", "999_99 is listed as a pose")):
            self.bites(skater, WORLD.but(sources="\n".join(l.replace(a, b) if i == row.line - 1 else l for i, l in enumerate(lines))), word)

    def test_a_reference_that_is_not_named(self):
        with tempfile.TemporaryDirectory() as d:
            for p, text in (("01.jpg", "x"), ("README.md", "x"), ("clips/README.md", "x"), ("clips/games/a.mp4", "x"), ("clips/real/b.webm", "x"), ("clips/open/film/film.webm", "x"), ("clips/open/film/film.json", "x"),
                            ("clips/open/strange/film.webm", "x"), ("clips/style-notes/n.md", "Source video: https://example.org/v (not downloaded).")):
                Path(d, p).parent.mkdir(parents=True, exist_ok=True)
                Path(d, p).write_text(text)
            lst = "| `games/a.mp4` | 1 | a game | Internet Archive. No open licence confirmed |\n| `real/b.webm` | 1 | b | [Commons](https://example.org/File:b_(1).webm), Somebody, CC BY 4.0 |\n"
            md = "`refs/01.jpg` `refs/clips/games/a.mp4` https://example.org/File:b_(1).webm https://example.org/film https://example.org/v"
            w = self.world(md, refs=Path(d), clip_list=lst, open_films={"film": dict(page="https://example.org/film")})
            self.assertEqual(references(w), ["refs/clips/open/strange was looked at and is not in SOURCES.md"])
            for word in md.split():
                self.assertEqual(len(references(w.but(sources=md.replace(word, "")))), 2, word)

    def test_a_tool_that_is_not_named(self):
        rows = [r for r in WORLD.rows if r.kind == "other"]
        for name in ("FFmpeg", "Blender", "whisper.cpp", "llama.cpp", "GeoCalib", "ViTPose", "MoGe", "YOLOX"):
            gone = {r.line for r in rows if name.lower() in (r.get("What") + r.get("Link")).lower()}
            self.assertTrue(gone, name)
            md = "\n".join(l for i, l in enumerate(WORLD.sources.splitlines(), 1) if i not in gone)
            self.assertTrue(workshop(WORLD.but(sources=md)), name)

    def test_the_icon_needs_a_row_too(self):
        w = self.world("## Sound\n\n" + HEAD + GOOD, presets=re.sub(r'application/icon="[^"]*"', 'application/icon="res://art/mark.icns"', WORLD.presets), files=["audio/sfx/a.wav", "art/mark.icns"])
        self.assertEqual(w.icon, "art/mark.icns")
        self.assertNotIn("art/mark.icns", w.ships)                                   # it goes into the app, not into its pack
        self.bites(accounted, w, "art/mark.icns")
        row = "\n## Own\n\n" + OWN + "| The mark | `tools/build/licences.gd` | `art/mark.icns` |\n"
        for rule in (accounted, ghosts):
            self.quiet(rule, w.but(sources=w.sources + row))
        self.bites(ghosts, w.but(sources=w.sources + row, presets=WORLD.presets), "art/mark.icns")

    def test_the_preset(self):
        self.bites(exported, WORLD.but(presets=WORLD.presets.replace("*.txt, ", "")), "*.txt")
        self.bites(exported, WORLD.but(presets=WORLD.presets.replace('exclude_filter="', 'exclude_filter="LICENSES.txt, ')), "LICENSES.txt")
        self.bites(icon, WORLD.but(presets='application/icon=""', project=""), "no icon is set")
        self.bites(icon, WORLD.but(presets='application/icon="res://no/such.png"', project=""), "does not exist")
        self.quiet(icon, WORLD.but(presets='application/icon="res://assets/board/grip.png"', project=""))

    def test_one_real_row_taken_out(self):
        """Every row of the real list that is the only one for a file is missed when it goes."""
        rows = WORLD.borrowed + WORLD.own
        if not rows:
            self.skipTest("there is no list yet")
        times = Counter(p for r in rows for p in r.paths)
        lines = WORLD.sources.splitlines()
        for r in rows:
            only = [p for p in r.in_game if times[p] == 1]
            if only:
                w = WORLD.but(sources="\n".join(lines[:r.line - 1] + lines[r.line:]))
                gone = accounted(w)
                for p in only:
                    if Path(p).suffix not in OURS:
                        self.assertTrue(any(p in g for g in gone), p)

    def test_a_pack_and_where_its_files_come_from(self):
        with tempfile.TemporaryDirectory() as d:
            h = hashlib.md5(b"res://audio/sfx/a.wav").hexdigest()
            names = ["res://project.binary", ".godot/imported/a.wav-%s.sample" % h, "audio/sfx/a.wav.import", "src/a.gdc", "src/a.gd.remap", ".godot/exported/1/export-%s-a.scn" % hashlib.md5(b"res://m.tscn").hexdigest(),
                     "m.tscn.remap", "c.json", "stranger.png", ".godot/imported/b.png-%s.ctex" % ("0" * 32)]
            body = b"".join(struct.pack("<I", len(n.encode()) + (-len(n.encode()) % 4)) + n.encode() + b"\0" * (-len(n.encode()) % 4) + b"\0" * 36 for n in names)
            for form in (2, 3, 4):
                head = struct.pack("<4sIIIIIQ", b"GDPC", form, 4, 7, 2, 2, 0)
                at = len(head) + (8 if form >= 3 else 0) + 64
                Path(d, "p.pck").write_bytes(head + (struct.pack("<Q", at) if form >= 3 else b"") + b"\0" * 64 + struct.pack("<I", len(names)) + body)
                self.assertEqual(pck_files(Path(d, "p.pck")), [n.removeprefix("res://") for n in names])
            got, bad = trace(self.world("", files=["audio/sfx/a.wav", "audio/sfx/a.wav.import", "src/a.gd", "src/a.gd.uid", "m.tscn", "c.json"]), pck_files(Path(d, "p.pck")))
            self.assertEqual(got, {"audio/sfx/a.wav", "src/a.gd", "m.tscn", "c.json"})
            self.assertEqual(len(bad), 2)

    def test_reading_what_a_manifest_has(self):
        self.assertEqual(canon("CC BY-SA 4.0 (3.0 on FMA and archive.org)"), "CC BY-SA 4.0")
        self.assertEqual(canon("CC0"), "CC0 1.0")
        self.assertEqual(canon("Public domain (CC dedication)"), "Public domain (CC dedication)")
        self.assertEqual(by_link("http://creativecommons.org/licenses/by/2.5/"), "CC BY 2.5")
        self.assertEqual(by_link("https://creativecommons.org/licenses/by-sa/3.0/nl/deed.en"), "CC BY-SA 3.0")
        self.assertEqual(person("Noise%20Cuisine"), "Noise Cuisine")
        self.assertEqual(person("Sound recorder, video recorder, photographer: Mikael Maffei"), "Mikael Maffei")
        self.assertEqual(person("chase_lynn@hotma..."), "chase_lynn")


def summary():
    if not WORLD.rows:
        return
    print("\n%d files ship: %d written here (scripts, shaders, scenes), %d in the list (%d with something borrowed in them)" % (
        len(WORLD.ships), len(WORLD.ships) - len(WORLD.to_list), len(WORLD.to_list), len({p for r in WORLD.borrowed for p in r.in_game})))
    n, fs = Counter(), defaultdict(set)
    by_way = [r for r in WORLD.borrowed if r.section.startswith("Collections")]
    for r in WORLD.borrowed:
        if r not in by_way:
            n[r.licence] += 1
            fs[r.licence] |= set(r.in_game)
    for l, k in n.most_common():
        print("  %-28s %3d things, %3d files%s" % (l, k, len(fs[l]), "  SHARE-ALIKE" if "SA" in l else ""))
    for r in by_way:
        print("  (%d of these files by way of “%s”, %s)" % (len(r.in_game), r.title, r.licence))


if __name__ == "__main__":
    ap = argparse.ArgumentParser(add_help=False)
    ap.add_argument("--game", default=str(ROOT / "game"))
    ap.add_argument("--app")
    ARGS, rest = ap.parse_known_args()
    WORLD, APP_DIR = World(Path(ARGS.game).resolve()), ARGS.app
    res = unittest.main(argv=[sys.argv[0]] + rest, exit=False).result
    summary()
    sys.exit(0 if res.wasSuccessful() else 1)
else:
    WORLD, APP_DIR = World(ROOT / "game"), None
