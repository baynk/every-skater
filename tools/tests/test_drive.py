#!/usr/bin/env python3
"""A game started to be driven that nobody can reach, or that nobody talks to any more, leaves by itself (a window left open is one more
thing for WindowServer, which took the Mac down on Nov 26).

  .venv/bin/python tools/tests/test_drive.py [GAME_DIR]        (two headless games; about a minute, ten on a busy Mac)
"""
import os
import subprocess
import sys
import time

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools"))
PORT = 7991
os.environ["PLAY_PORT"] = str(PORT)
import play

GAME = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "game")
bad = 0


def check(ok, what):
    global bad
    print("ok   " if ok else "FAIL ", what)
    bad += 0 if ok else 1


def start(*more):
    return subprocess.Popen(["godot", "--headless", "--path", GAME, "--fixed-fps", "60", "res://src/lot.tscn", "--", "--drive=%d" % PORT, *more],
                            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


a = start("--drive_idle=20")
g = play.Game(PORT, wait=300)
check(bool(g.step(2).get("ok")), "the first one answers")
b = start("--drive_idle=20")
try:
    code = b.wait(timeout=300)
except subprocess.TimeoutExpired:
    code = None
check(code == 3, "the second one, whose port is taken, leaves with 3 (%s)" % code)
check(bool(g.step(2).get("ok")), "the first one answers still")
time.sleep(25)
check(a.poll() is None and bool(g.step(2).get("ok")), "nobody is thrown out who is connected")
g.s.close()
g.f.close()
t0 = time.time()
try:
    code = a.wait(timeout=300)
except subprocess.TimeoutExpired:
    code = None
check(code == 0, "left alone for its 20 seconds it leaves with 0 (%s after %.0f s)" % (code, time.time() - t0))
check(time.time() - t0 > 15, "... and not sooner")
print("%d failed" % bad)
sys.exit(1 if bad else 0)
