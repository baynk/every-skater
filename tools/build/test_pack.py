#!/usr/bin/env python3
"""What goes into the app and what stays out: the export preset against the files of the game.

  .venv/bin/python -I tools/build/test_pack.py [--game work/snap/NAME] [--app OUT/Tailrace.app] [-v]

Test scenes, tools, the bare first shapes of the level and sounds that nobody plays stay out of the pack; nothing that the game asks for does. One version number; a line of copyright.
--app: the pack of a built app is read, too. Nothing here is shared with sources.py.
"""
import argparse
import fnmatch
import json
import re
import struct
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ARGS = argparse.Namespace(game=str(ROOT / "game"), app="")
# no player gets to these: test scenes and tools (started with -s), the grey first shapes of the level
OUT = ["src/lot.tscn", "src/lot.gd", "level/level_view.tscn", "level/level_view.gd", "level/smoke.gd", "level/lines.gd", "level/gaps.gd", "level/ends.gd", "level/walls.gd", "level/getout.gd", "level/test_level.gd",
       "src/art/bench.gd", "src/art/bench_ab.gd", "src/art/shots.gd", "src/art/fxshots.gd", "src/art/sweep.gd", "src/art/ingame.gd", "level/vis/hall.glb", "tests/run_tests.gd"]


class PackTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.game = Path(ARGS.game) if Path(ARGS.game).is_absolute() else ROOT / ARGS.game
        cls.presets = (cls.game / "export_presets.cfg").read_text(encoding="utf-8")
        cls.project = (cls.game / "project.godot").read_text(encoding="utf-8")
        f = lambda k: [x.strip() for x in re.search(r'^%s="(.*)"$' % k, cls.presets, re.M).group(1).split(",") if x.strip()]
        cls.exc, cls.inc = f("exclude_filter"), f("include_filter")
        cls.files = [p.relative_to(cls.game).as_posix() for p in cls.game.rglob("*") if p.is_file() and not any(x.startswith(".") for x in p.relative_to(cls.game).parts)]

    def out(self, f):
        return any(fnmatch.fnmatch(f, p) for p in self.exc)

    def code(self):
        for f in self.files:
            if f.endswith((".gd", ".tscn", ".tres")) and not self.out(f):
                yield f, (self.game / f).read_text(encoding="utf-8", errors="replace")

    def test_test_scenes_and_tools_stay_out(self):
        for f in OUT:
            self.assertTrue((self.game / f).exists() or f == "level/vis/hall.glb", f)
            self.assertTrue(self.out(f), "%s is in the pack" % f)

    def test_what_stays_out_is_asked_for_by_nobody(self):
        """No script or scene that ships names a file that does not."""
        out = [f for f in self.files if self.out(f) and not f.endswith((".import", ".uid")) and not f.startswith(("tests/", "level/vis/"))]
        self.assertGreater(len(out), 12)
        for f, text in self.code():
            text = re.sub(r"(?m)#.*$", "", text)
            for o in out:
                self.assertNotIn("res://" + o, text, "%s asks for %s" % (f, o))

    def test_the_bare_shapes_are_looked_for_only_if_they_are_there(self):
        self.assertTrue(self.out("level/vis/hall.glb"))
        text = (self.game / "src/level/level.gd").read_text(encoding="utf-8")
        body = text.split("func _load_visuals")[1].split("\nfunc ")[0]
        self.assertRegex(body, r"dir_exists_absolute\(dir \+ \"vis\"\)", "a folder that is not there is an error in the log")

    def test_sounds_nobody_plays_stay_out_and_the_others_do_not(self):
        files = json.loads((self.game / "audio/sfx_manifest.json").read_text())["files"]
        text = "\n".join(t for f, t in self.code() if f.endswith(".gd"))
        for m in files:
            f, c = m["file"].replace("res://", ""), m["category"]
            used = re.search(r"\b%s\b" % re.escape(c), re.sub(r"(?m)#.*$", "", text)) is not None
            if not used:
                self.assertTrue(self.out(f), "nobody plays %s (%s), and it is in the pack" % (f, c))
            else:
                self.assertFalse(self.out(f), "%s (%s) is played and stays out" % (f, c))

    def test_one_version(self):
        v = re.search(r'^config/version="([^"]+)"', self.project, re.M).group(1)
        self.assertEqual(v, "1.0.0")
        self.assertEqual(v, re.search(r'^application/short_version="([^"]+)"', self.presets, re.M).group(1))

    def test_whose_it_is(self):
        c = re.search(r'^application/copyright="([^"]*)"', self.presets, re.M).group(1)
        self.assertIn("2026", c)
        self.assertIn("CREDITS", c)

    def test_a_release_has_no_stage_of_the_tests(self):
        m = (self.game / "src/main.gd").read_text(encoding="utf-8")
        self.assertRegex(m, r"asked_stage\(Drive\.opt\(\"stage\"\), OS\.is_debug_build\(\)\)")

    def test_the_app(self):
        if not ARGS.app:
            self.skipTest("no --app given")
        res = list((Path(ARGS.app) / "Contents/Resources").glob("*.pck"))
        self.assertEqual(len(res), 1)
        names = pack_names(res[0])
        self.assertGreater(len(names), 1000)
        bad = [n for n in names if any(fnmatch.fnmatch(n, p) or fnmatch.fnmatch(re.sub(r"\.import$|\.remap$", "", n), p) for p in self.exc)]
        self.assertEqual(bad, [], "left out of the preset, and in the pack")
        plist = (Path(ARGS.app) / "Contents/Info.plist").read_text(errors="replace")
        self.assertIn("1.0.0", plist)
        self.assertIn("2026", plist)


def pack_names(p):
    """The names in a pack of Godot 4 (format 2 and 3)."""
    b = p.read_bytes()
    assert b[:4] == b"GDPC"
    ver = struct.unpack_from("<I", b, 4)[0]
    flags = struct.unpack_from("<I", b, 20)[0]
    at = 4 + 4 + 12 + 4 + 4 * 1
    # version, engine, flags, base, reserved; format 3 has the place of the directory after the flags and the base
    if ver >= 3:
        base, dir_at = struct.unpack_from("<QQ", b, 24)
        at = dir_at
    else:
        at = 24 + 8 + 64
    n = struct.unpack_from("<I", b, at)[0]
    at += 4
    out = []
    for _ in range(n):
        k = struct.unpack_from("<I", b, at)[0]
        at += 4
        out.append(b[at:at + k].rstrip(b"\0").decode("utf-8", "replace").replace("res://", ""))
        at += k + 8 + 8 + 16 + (4 if ver >= 2 else 0)
    return out


if __name__ == "__main__":
    ap = argparse.ArgumentParser(add_help=False)
    ap.add_argument("--game", default=ARGS.game)
    ap.add_argument("--app", default="")
    known, rest = ap.parse_known_args()
    ARGS.game, ARGS.app = known.game, known.app
    unittest.main(argv=[sys.argv[0]] + rest)
