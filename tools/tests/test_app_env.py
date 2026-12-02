#!/usr/bin/env python3
"""An app that a tool starts by hand gets what a double click gives it (Info.plist's LSEnvironment), and the preset asks for what the first start needs.

  .venv/bin/python tools/tests/test_app_env.py
"""
import os
import plistlib
import re
import sys
import tempfile
import unittest

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools", "build"))
import app_env


def app(plist):
    d = os.path.join(tempfile.mkdtemp(), "Some.app")
    os.makedirs(os.path.join(d, "Contents", "MacOS"))
    if plist is not None:
        plistlib.dump(plist, open(os.path.join(d, "Contents", "Info.plist"), "wb"))
    return d


class AppEnv(unittest.TestCase):
    def test_what_the_plist_says_is_there_and_the_rest_stays(self):
        e = app_env.env_of(app({"LSEnvironment": {"GODOT_MTL_SHADER_LOAD_STRATEGY": "lazy", "OTHER": "x"}}), {"HOME": "/h", "OTHER": "y"})
        self.assertEqual(e, {"HOME": "/h", "GODOT_MTL_SHADER_LOAD_STRATEGY": "lazy", "OTHER": "x"})

    def test_an_app_that_says_nothing(self):
        self.assertEqual(app_env.env_of(app({}), {"HOME": "/h"}), {"HOME": "/h"})
        self.assertEqual(app_env.env_of(app(None), {"HOME": "/h"}), {"HOME": "/h"})

    def test_nothing_else_is_changed(self):
        mine = {"HOME": "/h"}
        app_env.env_of(app({"LSEnvironment": {"A": "1"}}), mine)
        self.assertEqual(mine, {"HOME": "/h"})

    def test_the_preset_asks_for_it(self):
        cfg = open(os.path.join(ROOT, "game", "export_presets.cfg")).read()
        m = re.search(r'^application/additional_plist_content="(.*)"$', cfg, re.M)
        self.assertTrue(m, "nothing is added to the plist")
        p = plistlib.loads(("<?xml version=\"1.0\"?><plist version=\"1.0\"><dict>%s</dict></plist>" % m.group(1)).encode())
        self.assertEqual(p["LSEnvironment"], {"GODOT_MTL_SHADER_LOAD_STRATEGY": "lazy"})

    def test_who_starts_an_app_uses_it(self):
        for f in ("tools/build/start_quit.py", "tools/measure/fps.py"):
            self.assertIn("app_env.env_of(", open(os.path.join(ROOT, f)).read(), f)


if __name__ == "__main__":
    unittest.main()
