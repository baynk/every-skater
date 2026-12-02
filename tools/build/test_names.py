#!/usr/bin/env python3
"""The game is called Every Skater (Nov 29, 2026); until round 3 it was Tailrace. Nothing that was saved under the old name is lost, the system takes it for the same app, and every tool that looks for the
app, its zip, its program or its crash reports finds both, wherever a blank is in the path.

  .venv/bin/python -I tools/build/test_names.py [--app "OUT/Every Skater.app"] [-v]

No app is begun but small ones made here (shell scripts that write down how they were called), and the engine headless, in a home of its own.
"""
import json
import os
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
sys.path[:0] = [os.path.join(ROOT, "tools", "build"), os.path.join(ROOT, "tools")]
NOW, BEFORE = "Every Skater", "Tailrace"
APP = sys.argv.pop(sys.argv.index("--app") + 1) if "--app" in sys.argv else ""
if APP:
    sys.argv.remove("--app")


def text(*p):
    with open(os.path.join(ROOT, *p), encoding="utf-8") as f:
        return f.read()


def folder():
    return tempfile.mkdtemp(prefix="names of it ")


def fake_app(where, name, body):
    """An app that is a shell script."""
    app = os.path.join(where, name + ".app")
    mac, res = os.path.join(app, "Contents", "MacOS"), os.path.join(app, "Contents", "Resources")
    os.makedirs(mac)
    os.makedirs(res)
    open(os.path.join(res, name + ".pck"), "w").close()
    with open(os.path.join(app, "Contents", "Info.plist"), "wb") as f:
        plistlib.dump({"CFBundleExecutable": name, "CFBundleIdentifier": "org.morrowweir.test", "LSEnvironment": {"SAID": "yes"}}, f)
    exe = os.path.join(mac, name)
    with open(exe, "w") as f:
        f.write("#!/bin/sh\n" + body + "\n")
    os.chmod(exe, 0o755)
    return app


class WhatItIsCalled(unittest.TestCase):
    def setUp(self):
        self.project, self.presets = text("game", "project.godot"), text("game", "export_presets.cfg")

    def test_the_project(self):
        self.assertRegex(self.project, r'(?m)^config/name="%s"$' % NOW)

    def test_the_tools_say_the_same(self):
        import names
        self.assertEqual(names.name_of(os.path.join(ROOT, "game")), NOW)
        self.assertEqual(names.NAMES, (NOW, BEFORE))
        self.assertEqual(names.zip_name(NOW), "Every-Skater.zip")
        self.assertEqual(names.zip_name(BEFORE), "Tailrace.zip")

    def test_the_system_takes_it_for_the_same_app(self):
        self.assertRegex(self.presets, r'(?m)^application/bundle_identifier="org\.morrowweir\.tailrace"$')

    def test_whose_it_is(self):
        self.assertRegex(self.presets, r'(?m)^application/copyright="2026 %s\. ' % NOW)

    def test_the_old_name_is_nowhere_else_in_what_makes_the_app(self):
        rest = [l for l in (self.project + "\n" + self.presets).splitlines() if "tailrace" in l.lower() and "bundle_identifier" not in l and "custom_user_dir_name" not in l and not l.startswith(";")]
        self.assertEqual(rest, [])

    def test_the_app(self):
        if not APP:
            self.skipTest("no --app given")
        with open(os.path.join(APP, "Contents", "Info.plist"), "rb") as f:
            p = plistlib.load(f)
        self.assertEqual([p["CFBundleName"], p["CFBundleDisplayName"], p["CFBundleExecutable"], p["CFBundleIdentifier"]], [NOW, NOW, NOW, "org.morrowweir.tailrace"])
        self.assertEqual(os.path.basename(os.path.abspath(APP)), NOW + ".app")
        self.assertIn(NOW, p["NSHumanReadableCopyright"])
        self.assertEqual(os.listdir(os.path.join(APP, "Contents", "MacOS")), [NOW])
        self.assertEqual([f for f in os.listdir(os.path.join(APP, "Contents", "Resources")) if f.endswith(".pck")], [NOW + ".pck"])
        z = os.path.join(os.path.dirname(os.path.abspath(APP)), "Every-Skater.zip")
        if os.path.exists(z):
            got = subprocess.run(["unzip", "-Z1", z], capture_output=True, text=True).stdout.splitlines()
            self.assertTrue(all(n.startswith(NOW + ".app/") or n.startswith("__MACOSX/") for n in got), got[:3])


class WhatWasSaved(unittest.TestCase):
    """What the app TAILRACE wrote is what this one reads, and it writes there again."""

    def test_the_folder(self):
        p = text("game", "project.godot")
        self.assertRegex(p, r"(?m)^config/use_custom_user_dir=true$")
        self.assertRegex(p, r'(?m)^config/custom_user_dir_name="Godot/app_userdata/Tailrace"$')

    def test_scores_and_settings_are_still_there(self):
        home = folder()
        support = os.path.join(home, "Library", "Application Support", "Godot", "app_userdata")
        old = os.path.join(support, BEFORE)
        os.makedirs(old)
        kept = {"best": 12345, "best_line": 4321, "gaps": {"Headwall Drop": 2}, "runs": 4}
        for n, d in (("scores.json", kept), ("settings.json", {"music": 5, "lens": 70})):
            with open(os.path.join(old, n), "w") as f:
                json.dump(d, f)
        ask = os.path.join(home, "ask.gd")
        with open(ask, "w") as f:
            f.write("extends SceneTree\nfunc _init() -> void:\n\tvar keep: GDScript = load(\"res://src/core/keep.gd\")\n\tprint(\"ASKED \", JSON.stringify({\"dir\": OS.get_user_data_dir(), "
                    "\"scores\": keep.read(\"user://scores.json\"), \"settings\": keep.read(\"user://settings.json\")}))\n\tkeep.write([[\"user://scores.json\", JSON.stringify({\"best\": 99999})]], false)\n\tquit()\n")
        r = subprocess.run(["godot", "--headless", "--path", os.path.join(ROOT, "game"), "-s", ask], env=dict(os.environ, HOME=home), stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=140)
        said = next((l for l in r.stdout.splitlines() if l.startswith("ASKED ")), None)
        self.assertIsNotNone(said, r.stdout[-2000:] + r.stderr[-2000:])
        d = json.loads(said[6:])
        self.assertEqual(d["dir"], old)
        self.assertEqual([d["scores"]["best"], d["scores"]["gaps"], d["settings"]["lens"]], [12345, {"Headwall Drop": 2}, 70])
        self.assertEqual(json.load(open(os.path.join(old, "scores.json")))["best"], 99999, "and it writes there")
        self.assertEqual(sorted(os.listdir(support)), [BEFORE], "no second folder")
        shutil.rmtree(home)


class ToolsThatLookForIt(unittest.TestCase):
    def setUp(self):
        self.home, self.at = folder(), os.path.join(folder(), "a folder")
        os.makedirs(self.at)
        self.reports = os.path.join(self.home, "Library", "Logs", "DiagnosticReports")
        os.makedirs(self.reports)

    def tearDown(self):
        shutil.rmtree(self.home)
        shutil.rmtree(os.path.dirname(self.at))

    def run_(self, cmd, **kw):
        return subprocess.run(cmd, env=dict(os.environ, HOME=self.home, **kw.pop("env", {})), stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=120, **kw)

    def test_crash_reports_of_both(self):
        import names
        for n in ("Every Skater-2026-11-30-010203.ips", "Tailrace-2026-11-29-010203.ips", "Every Skater-2026-11-30-010204.000.ips", "Tailscale-2026-11-29-010203.ips", "godot-2026-11-29-010203.ips"):
            open(os.path.join(self.reports, n), "w").close()
        self.assertEqual([os.path.basename(p) for p in names.crash_reports(self.home)],
                         ["Every Skater-2026-11-30-010203.ips", "Every Skater-2026-11-30-010204.000.ips", "Tailrace-2026-11-29-010203.ips"])

    def test_start_quit(self):
        for name in (NOW, BEFORE):
            out = os.path.join(self.home, "out " + name, "sq.json")
            app = fake_app(self.at, name, 'echo "SAID $SAID $*"')
            r = self.run_([sys.executable, "-I", os.path.join(ROOT, "tools/build/start_quit.py"), app, "3", out])
            self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
            self.assertEqual([x["exit"] for x in json.load(open(out))["starts"]], [0, 0, 0])
            shutil.rmtree(app)
            app = fake_app(self.at, name, ': > "$HOME/Library/Logs/DiagnosticReports/%s-2026-11-30-01020$$.ips"' % name)
            r = self.run_([sys.executable, "-I", os.path.join(ROOT, "tools/build/start_quit.py"), app, "1", out])
            self.assertEqual(r.returncode, 1, "a crash report of %s is not seen" % name)
            self.assertIn(name, json.load(open(out))["starts"][0]["crash_reports"][0])

    def test_whole_run(self):
        """(`open` is a small program made here: no app is opened)"""
        tool = os.path.join(self.home, "bin")
        os.makedirs(tool)
        with open(os.path.join(tool, "open"), "w") as f:
            f.write('#!/bin/sh\nfor a in "$@"; do case "$a" in *.app) app=$a ;; --fpslog=*) fps=${a#--fpslog=} ;; esac; done\n'
                    '[ "$4" = "--stdout" ] || [ "$3" = "--stdout" ] && log=$4; echo "REPLAY $app" > "$log"\n'
                    'ls "$app/Contents/MacOS" > "$HOME/seen"\n'
                    'python3 -c "import json,sys; json.dump({\'marks\': [[\'run\', 0], [\'result\', 7300]], \'frame_ms\': [16.7] * 7400, \'unseen\': 0}, open(sys.argv[1], \'w\'))" "$fps"\n'
                    '[ -n "$CRASHED" ] && : > "$HOME/Library/Logs/DiagnosticReports/$CRASHED-2026-11-30-010203.ips"; exit 0\n')
        os.chmod(os.path.join(tool, "open"), 0o755)
        keys = os.path.join(self.home, "keys.json")
        json.dump({"frames": 60, "events": []}, open(keys, "w"))
        for name, z in ((NOW, "Every-Skater.zip"), (BEFORE, "Tailrace.zip")):
            app = fake_app(self.at, name, "exit 0")
            subprocess.run(["ditto", "-c", "-k", "--sequesterRsrc", "--keepParent", app, os.path.join(self.at, z)], check=True)
            for crashed in ("", name):
                out = os.path.join(self.home, "out %s %s" % (name, crashed and "crashed"))
                r = self.run_([sys.executable, "-I", os.path.join(ROOT, "tools/build/whole_run.py"), os.path.join(self.at, z), keys, out, "--times", "1"],
                              env={"PATH": tool + ":" + os.environ["PATH"], "CRASHED": crashed})
                self.assertEqual(r.returncode, 1 if crashed else 0, r.stdout + r.stderr)
                self.assertEqual(open(os.path.join(self.home, "seen")).read().strip(), name)
                self.assertEqual(len(json.load(open(os.path.join(out, "whole_run.json")))["times"][0]["crash_reports"]), 1 if crashed else 0)

    def test_fps(self):
        app = fake_app(self.at, NOW, 'for a in "$@"; do case "$a" in --fpslog=*) f=${a#--fpslog=} ;; esac; done\n'
                       'python3 -c "import json,sys; json.dump({\'marks\': [[\'run\', 0], [\'result\', 300]], \'frame_ms\': [16.7] * 400, \'unseen\': 0, \'window\': [1280, 720]}, open(sys.argv[1], \'w\'))" "$f"')
        tape, out = os.path.join(self.home, "a tape.json"), os.path.join(self.home, "run 1.json")
        json.dump({}, open(tape, "w"))
        self.run_([sys.executable, "-I", os.path.join(ROOT, "tools/measure/fps.py"), tape, out, "--app", app, "--limit", "10000"])
        self.assertTrue(os.path.exists(out + ".raw.json"), "the app was not begun")

    def test_play_begins_both(self):
        import play
        for name in (NOW, BEFORE):
            app = fake_app(self.at, name, "exit 0")
            self.assertEqual(play.program(app, "--window")[0], [os.path.join(app, "Contents", "MacOS", name)])
            self.assertEqual(play.program(app, "--embedded")[0][:3], ["godot", "--main-pack", os.path.join(app, "Contents", "Resources", name + ".pck")])
            r = self.run_([sys.executable, os.path.join(ROOT, "tools/play.py"), "how", "--app", app, "--embedded"])
            self.assertIn(os.path.join(app, "Contents", "Resources", name + ".pck"), r.stdout.splitlines(), "a line for each word (render_tape.sh, film_app.sh read them so)")

    def test_where_shells_take_it_in_one_piece(self):
        for f, want in (("tools/measure/quiet_window.sh", '--app "$APP"'), ("tools/video/render_tape.sh", '--app "$2"'), ("tools/film/film_app.sh", '--app "$APP"')):
            self.assertIn(want, text(f), f)
        for f in ("tools/video/render_tape.sh", "tools/film/film_app.sh"):
            self.assertIn('while IFS= read -r w; do CMD+=("$w")', text(f), f)

    def test_the_critics_game_is_known_by_both_names_and_no_shell_is_taken_for_it(self):
        pat = re.search(r'pid\(\) \{ pgrep -f -- "(.*?)" \|', text("tools/critic/hold.sh")).group(1).replace("$PLAY_PORT", "7871").replace("\\$", "$")
        yes = ["godot --main-pack /x y/Every Skater.app/Contents/Resources/Every Skater.pck --embedded -- --drive=7871",
               "/Applications/Godot.app/Contents/MacOS/Godot --path game -- --drive=7871 --nosave",
               "/Users/a/skate-game/rounds/03/build/Tailrace.app/Contents/MacOS/Tailrace --resolution 1280x720 -- --drive=7871",
               "/Users/a/skate-game/rounds/04/build/Every Skater.app/Contents/MacOS/Every Skater --resolution 1280x720 -- --drive=7871 --nosave",
               "/Users/a/some folder/Tailrace.app/Contents/MacOS/Tailrace -- --drive=7871"]
        no = ["/bin/zsh -c cd /Users/a/skate-game; tools/play.py launch --app rounds/04/build/Every Skater.app --port 7871 -- --drive=7871",
              "zsh tools/critic/hold.sh /x/Every Skater.app --drive=7871",
              "/bin/zsh -c /Users/a/rounds/04/build/Every Skater.app/Contents/MacOS/Every Skater -- --drive=7871",
              "/Users/a/Every Skater.app/Contents/MacOS/Every Skater -- --drive=78712", "/usr/bin/tail -f Tailrace --drive=7871"]
        for l in yes + no:
            g = subprocess.run(["grep", "-E", "-e", pat], input=l + "\n", capture_output=True, text=True)
            self.assertEqual(g.returncode, 0 if l in yes else 1, l)

    def test_the_export_is_called_what_the_project_is(self):
        """(`godot` and the signature are small programs made here)"""
        tool = os.path.join(self.home, "bin")
        os.makedirs(tool)
        with open(os.path.join(tool, "godot"), "w") as f:
            f.write('#!/bin/sh\nfor a in "$@"; do case "$a" in *.app) app=$a ;; esac; done\n[ -n "$app" ] || exit 0\nn=$(basename "$app" .app)\nmkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"\n'
                    'cp /usr/bin/true "$app/Contents/MacOS/$n"\n'
                    'printf \'<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>CFBundleExecutable</key><string>%s</string><key>CFBundleIdentifier</key><string>org.morrowweir.test</string>'
                    '<key>LSEnvironment</key><dict><key>GODOT_MTL_SHADER_LOAD_STRATEGY</key><string>lazy</string></dict></dict></plist>\' "$n" > "$app/Contents/Info.plist"\n')
        for n in ("codesign",):
            with open(os.path.join(tool, n), "w") as f:
                f.write("#!/bin/sh\nexit 0\n")
            os.chmod(os.path.join(tool, n), 0o755)
        os.chmod(os.path.join(tool, "godot"), 0o755)
        for name, z in ((NOW, "Every-Skater.zip"), (BEFORE, "Tailrace.zip")):
            game, out = os.path.join(self.at, "game of " + name), os.path.join(self.at, "out of " + name)
            os.makedirs(os.path.join(game, "fonts"))
            for f, t in (("project.godot", 'config_version=5\n\n[application]\n\nconfig/name="%s"\n' % name), ("CREDITS.txt", "c"), ("LICENSES.txt", "l"), ("fonts/DINish-OFL.txt", "o")):
                with open(os.path.join(game, f), "w") as h:
                    h.write(t)
            r = self.run_(["bash", os.path.join(ROOT, "tools/build/export_mac.sh"), out], env={"PATH": tool + ":" + os.environ["PATH"], "GAME": game})
            self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
            self.assertTrue(os.path.isdir(os.path.join(out, name + ".app")) and os.path.isfile(os.path.join(out, z)), os.listdir(out))
            self.assertTrue(os.path.isfile(os.path.join(out, name + ".app", "Contents", "Resources", "LICENSES.txt")))

    def test_no_tool_knows_only_the_old_one(self):
        """Who wants a name asks names.py. (An app of an old round may be named, with its round; a place in the old folder of what is saved, too: it is still the folder.)"""
        said = subprocess.run(["git", "-C", ROOT, "grep", "-n", "-I", "-E", r"Tailrace(\.app|\.zip|\.pck|\*)|MacOS/Tailrace|Godot\|Tailrace", "--", "tools", "game/src", "game/tests"], capture_output=True, text=True).stdout.splitlines()
        self.assertTrue(said, "git found nothing, not even this file")
        left = [l[:160] for l in said if not re.match(r"tools/[\w/]*(names|test_\w+)\.py:", l) and not re.search(r"rounds/0[0-3]/build/Tailrace\.app", l)]
        self.assertEqual(left, [])


if __name__ == "__main__":
    unittest.main()
