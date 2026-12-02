"""What the game is called and what it was called before. Who looks for the app, its zip, its program or its crash reports asks here: there is one of either name on this Mac, and the new one has a blank in it.

    python3 tools/build/names.py name [GAME_DIR]      what that game is called (project.godot)      Every Skater
    python3 tools/build/names.py zip [GAME_DIR]       and its zip (no blank in it: it goes through browsers)      Every-Skater.zip

Until round 3 it was Tailrace; the name changed on Nov 29, 2026. Two things keep the old one, so that nothing is lost: the bundle's identifier (the system takes it for the same app: what it has translated for the card,
what was allowed in System Settings) and the folder where scores and settings lie (project.godot: config/custom_user_dir_name). The place keeps its names, too: the tailrace is a channel in it.
"""
import glob
import os
import plistlib
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
NAMES = ("Every Skater", "Tailrace")       # now, and before
USER_DIR = "Godot/app_userdata/Tailrace"


def name_of(game=os.path.join(ROOT, "game")):
    with open(os.path.join(game, "project.godot"), encoding="utf-8") as f:
        return re.search(r'^config/name="([^"]+)"', f.read(), re.M).group(1)


def zip_name(name):
    return name.replace(" ", "-") + ".zip"


def program(app):
    """The program in an app, as its Info.plist says."""
    p, d = os.path.join(app, "Contents", "Info.plist"), os.path.join(app, "Contents", "MacOS")
    if os.path.exists(p):
        with open(p, "rb") as f:
            exe = plistlib.load(f).get("CFBundleExecutable")
        if exe and os.path.exists(os.path.join(d, exe)):
            return os.path.join(d, exe)
    return os.path.join(d, sorted(n for n in os.listdir(d) if not n.startswith("."))[0])


def crash_reports(home=None):
    """What macOS has written down of either when it crashed."""
    d = os.path.join(home or os.path.expanduser("~"), "Library", "Logs", "DiagnosticReports")
    return sorted(p for n in NAMES for p in glob.glob(os.path.join(glob.escape(d), n + "-*.ips")))


if __name__ == "__main__":
    n = name_of(*sys.argv[2:3])
    print(zip_name(n) if sys.argv[1:2] == ["zip"] else n)
