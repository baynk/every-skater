#!/usr/bin/env python3
"""The game drawn with nobody logged in at the screen (godot --embedded): play.py starts it so by itself where no window can be opened, and it is
the same game: the same port, the same keys, pictures of the size asked for, and it leaves when it is told to.

  .venv/bin/python tools/tests/test_embedded.py [GAME_DIR]        (one small game without a window; about half a minute)
"""
import io
import os
import socket
import sys
import tempfile
import time
from contextlib import redirect_stderr

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools"))
PORT = 7912
os.environ["PLAY_PORT"] = str(PORT)
if len(sys.argv) > 1:
    os.environ["PLAY_GAME"] = os.path.abspath(sys.argv[1])
import play

bad = 0
FLAGS = ["--embedded", "-d", "--ignore-error-breaks", "--audio-driver", "Dummy"]


def check(ok, what):
    global bad
    print("ok   " if ok else "FAIL ", what, flush=True)
    bad += 0 if ok else 1


# ---- how it is started (nothing is)
def started(args, desktop):
    was = play.desktop
    play.desktop = lambda: desktop
    err = io.StringIO()
    try:
        with redirect_stderr(err):
            c = play.command(args)
    finally:
        play.desktop = was
    return c, err.getvalue()


lot = ["--godot", "--scene", "res://src/lot.tscn", "--state", "--size", "640x360"]
c, said = started(lot, True)
check(not any(f in c["cmd"] for f in FLAGS) and said == "", "with a desktop: a window, and nothing is said about it")
c, said = started(lot, False)
check(all(f in c["cmd"] and c["cmd"].index(f) < c["cmd"].index("--") for f in FLAGS), "without one: " + " ".join(FLAGS))
check(said.count("\n") == 1 and "--embedded" in said, "... and that is told in one line (%s)" % said.strip())
c, said = started(["--embedded"] + lot, True)
check(all(f in c["cmd"] for f in FLAGS) and said == "", "asked for, it is done anywhere")
c, said = started(["--window"] + lot, False)
check(not any(f in c["cmd"] for f in FLAGS), "--window: never")
check("--embedded" not in c["cmd"][c["cmd"].index("--"):] and "--window" not in c["cmd"], "the game itself is not told of either")
check(play.program("", "--window")[0] == c["cmd"][:3], "how: the first words of it, for other scripts")

# an exported app ("Embedded mode is not supported in release builds"): its pack, by this Mac's Godot
with tempfile.TemporaryDirectory() as tmp:
    d = os.path.join(tmp, "T.app", "Contents")
    exe, pck = os.path.join(d, "MacOS", "T"), os.path.join(d, "Resources", "T.pck")
    for f in (exe, pck):
        os.makedirs(os.path.dirname(f))
        open(f, "w").close()
    for app in (os.path.join(tmp, "T.app"), exe):
        c, said = started(["--app", app, "--size", "640x360"], True)
        check(c["cmd"][:2] == [exe, "--resolution"] and said == "", "an exported app in a window: itself")
        c, said = started(["--app", app, "--size", "640x360"], False)
        check(c["cmd"][:3] == ["godot", "--main-pack", pck] and all(f in c["cmd"] for f in FLAGS) and "--path" not in c["cmd"], "without one: its pack, by this Mac's Godot")
        check(said.count("\n") == 1 and "T.pck" in said, "... told in one line (%s)" % said.strip().replace(tmp, ""))
    os.remove(pck)
    try:
        started(["--app", exe], False)
        check(False, "no pack: nothing is started")
    except SystemExit as e:
        check("pack" in str(e), "no pack: nothing is started (%s)" % str(e).replace(tmp, ""))


# ---- when it cannot be
def refused(args):
    t0 = time.time()
    try:
        play.launch(args)
        return "it was started", time.time() - t0
    except SystemExit as e:
        return str(e), time.time() - t0


with socket.socket() as s:
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    s.bind(("127.0.0.1", PORT))
    s.listen(1)
    said, t = refused(["--window", "--app", "/usr/bin/false"])
    check("taken" in said and t < 20, "a port where somebody else's game listens: refused (%s)" % said)
said, t = refused(["--window", "--app", "/usr/bin/false"])
check("left" in said and t < 20, "one that leaves at once: told at once (%.1f s: %s)" % (t, said))

# ---- the thing itself
with tempfile.TemporaryDirectory() as tmp:
    t0 = time.time()
    g = play.launch(["--embedded"] + lot + ["--drive_idle=120"])
    p = g.proc
    try:
        check(g.step(5).get("ok"), "it answers (%.0f s)" % (time.time() - t0))
        check(play.taken(PORT), "its port is taken now")
        g.cmd(cmd="call", method="orbit", args=[90.0, 3.2, 0.6, 0.75, 45.0])
        g.cmd(cmd="call", method="place", args=[6.0, 20.0, 6.0])
        g.step(60)
        a = os.path.join(tmp, "a.png")
        g.shot(a)
        im = np.asarray(Image.open(a).convert("RGB"), float)
        check(im.shape == (360, 640, 3), "a picture of the size asked for (%dx%d)" % (im.shape[1], im.shape[0]))
        mid = im[40:340, 220:420]
        check(mid.std() > 15 and im[:40].mean() > 20, "there is something in it (spread %.0f in the middle, sky %.0f)" % (mid.std(), im[:40].mean()))
        # jeans: blue is well over red in some of the middle of the picture
        blue = (mid[:, :, 2] > mid[:, :, 0] * 1.25) & (mid[:, :, 2] > 40) & (mid.sum(axis=2) < 420)
        blue &= np.arange(40, 340)[:, None] > 180
        check(blue.mean() > 0.01, "he is in it, in his jeans (%.1f %% of the middle)" % (100 * blue.mean()))
        g.key("space", True)
        g.step(26)
        g.key("space", False)
        most = 0.0
        for k in range(30):
            g.step(1)
            most = max(most, g.cmd(cmd="state")["state"]["pos"][1])
        check(most > 0.5, "keys reach it: he jumps (%.2f m)" % most)
        s = os.path.join(tmp, "s.jpg")
        g.cmd(cmd="call", method="place", args=[6.0, 20.0, 6.0])
        g.strip(s, 12, 4, 3, 200)
        sh = np.asarray(Image.open(s).convert("RGB"), float)
        check(sh.shape[1] == 3 * 200 + 4, "a strip of three (%dx%d)" % (sh.shape[1], sh.shape[0]))
        d = np.abs(sh[:, 0:200] - sh[:, 404:604]).mean()
        check(d > 0.3, "its pictures are not the same one (%.2f)" % d)
        t0 = time.time()
        g.step(120)
        print("      120 pictures in %.2f s" % (time.time() - t0))
        t0 = time.time()
        check(g.cmd(cmd="quit").get("ok"), "told to leave")
        try:
            code = p.wait(timeout=60)
        except Exception:
            code = None
        check(code == 0, "it is gone, with 0 (%s after %.1f s)" % (code, time.time() - t0))
        check(not play.taken(PORT), "... and its port is free")
    finally:
        if p.poll() is None:
            p.kill()
print("%d failed" % bad)
sys.exit(1 if bad else 0)
