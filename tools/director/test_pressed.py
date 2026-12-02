#!/usr/bin/env python3
"""A tape is pressed on a gamepad in the real game, through its menus, at 120 and at 60 pictures a second (in the lot, some seconds, headless): what the
game keeps of it is the tape, byte for byte.   test_pressed.py [GAME_DIR] [--app PATH.app]"""
import base64
import json
import os
import sys
import tempfile
import types
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.dirname(HERE))
import ten_runs as t

APP = sys.argv.pop(sys.argv.index("--app") + 1) if "--app" in sys.argv else ""
if APP:
    sys.argv.remove("--app")
GAME = "" if APP else os.path.abspath(sys.argv.pop(1) if len(sys.argv) > 1 and os.path.isdir(sys.argv[1]) else os.path.join(HERE, "..", "..", "game"))


def a_tape():
    """Three and a half seconds: a push, a little to the right, a kickflip."""
    b = bytearray()
    for k in range(420):
        b += bytes([148 if 60 <= k < 120 else 128, 128, (64 if k < 60 else 0) | (1 if 100 <= k < 130 else 0) | (2 if 136 <= k < 146 else 0)])
    return bytes(b)


class Pressed(unittest.TestCase):
    def pressed(self, fps, port):
        d = ""
        a = types.SimpleNamespace(out=tempfile.mkdtemp(), drawn=False, app=APP, game=GAME, fps=fps, port=port, menus="keys", extra="--stage=lot --tapes=" + (d := tempfile.mkdtemp()))
        s = t.Sitting(a, "t")
        try:
            tape = a_tape()
            put, lost = t.presses(tape, 120 // fps)
            self.assertEqual(lost, 0)
            s.tap("enter")
            self.assertTrue(s.until("howto", 60), "the controls are shown first")
            s.step(30)
            s.g.cmd(cmd="pad", set=put[0])
            s.g.key("enter", True)
            s.step(1)
            self.assertEqual(s.state()["mode"], "run")
            lines = []
            for q in put[1:]:
                if q:
                    lines.append({"cmd": "pad", "set": q})
                lines.append({"cmd": "step", "n": 1})
            s.many(lines)
            s.g.key("enter", False)
            s.g.cmd(cmd="pad", set=[[q, 0.0] for q in ["lx", "ly"] + t.PARTS])
            # (R held starts again, and what was skated until then is kept)
            s.g.key("r", True)
            s.step(fps)
            s.g.key("r", False)
            s.step(4)
            kept = sorted(os.listdir(d))
            self.assertEqual(len(kept), 1)
            b = base64.b64decode(json.load(open(os.path.join(d, kept[0])))["tape"])
            self.assertEqual(b[:len(tape)], tape)
        finally:
            code, errors, _, _ = s.leave()
        self.assertEqual((code, errors), (0, []))

    def test_starts_are_chosen_in_the_menus(self):
        """(the real place: the lot has one start) Four of them, one after the other, by the stick; he rolls where the run was to begin."""
        game = GAME or os.path.abspath(os.path.join(HERE, "..", "..", "game"))
        by = {x["id"]: x for x in json.load(open(os.path.join(game, "level", "meta.json")))["spawns"]}
        s = t.Sitting(types.SimpleNamespace(out=tempfile.mkdtemp(), drawn=False, app=APP, game=GAME, fps=120, port=7935, menus="pad", extra=""), "t")
        try:
            for k, want in enumerate(("the_wave", "levee_path", "start", "crest")):
                r = {}
                self.assertTrue(s.choose(by[want], r), "%s: %s" % (want, r))
                s.accept()
                s.step(2)
                if k == 0:
                    self.assertTrue(s.until("howto", 60), "the controls are shown first")
                    s.step(30)
                    s.accept()
                s.step(1)
                self.assertTrue(s.until("run", 60, 1))
                self.assertLess(max(abs(x - y) for x, y in zip(s.state()["pos"], by[want]["pos"])), 0.3, want)
                s.g.key("esc", True)
                s.step(3)
                s.g.key("esc", False)
                s.step(20)
                for i in range(8):
                    s.tap("s")
                    if s.state()["item"] == "title":
                        break
                s.accept()
                s.step(40)
                self.assertTrue(s.until("title", 200))
                s.step(20)
        finally:
            code, errors, _, _ = s.leave()
        self.assertEqual((code, errors), (0, []))

    def test_at_120(self):
        self.pressed(120, 7933)

    def test_at_60(self):
        self.pressed(60, 7934)


if __name__ == "__main__":
    unittest.main()
