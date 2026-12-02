#!/usr/bin/env python3
"""How fast the game is drawn without a window, and what it takes. Only to know whether it is drawn at full speed or paced: no evidence for the
frame rate of the game (it is another display, and the Mac is busy with other things).

  embedded_times.py [GAME_DIR]        three games, one after the other; about a minute
"""
import os
import subprocess
import sys
import tempfile
import time

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools"))
if len(sys.argv) > 1:
    os.environ["PLAY_GAME"] = os.path.abspath(sys.argv[1])
import play

PORT = 7917
TAPE = os.path.join(ROOT, "rounds", "01", "critic", "tapes", "run_12.json")


def sh(*cmd):
    return subprocess.run(cmd, capture_output=True, text=True, timeout=120).stdout.strip()


def secs(f):
    t = time.time()
    f()
    return time.time() - t


print(sh("uptime"))
with tempfile.TemporaryDirectory() as tmp:
    for scene in ("lot", "level"):
        more = ["--scene", "res://src/lot.tscn"] if scene == "lot" else []
        t = time.time()
        g = play.launch(["--embedded", "--godot", "--port", str(PORT), "--size", "1280x720", "--state", "--nosave=1", "--drive_idle=120"] + more)
        print("%s: there after %.1f s" % (scene, time.time() - t))
        if scene == "level":
            g.run("step 60; tap enter; step 30; tap enter; step 20")
        g.step(60)
        print("%s: 240 pictures in %.2f s" % (scene, secs(lambda: g.step(240))))
        for every in (1, 6):
            print("%s: a strip of %d, every %d: %.2f s" % (scene, 60 // every, every, secs(lambda: g.strip(os.path.join(tmp, "t.jpg"), 60, every, 10, 260))))
        print("%s: one picture as a PNG %.2f s; 600 steps undrawn %.2f s" % (scene, secs(lambda: g.shot(os.path.join(tmp, "t.png"))), secs(lambda: g.cmd(cmd="step", n=600, dark=True))))
        mem = [l.strip() for l in sh("footprint", "-p", str(g.proc.pid)).splitlines() if "phys_footprint_peak" in l]
        a = sh("ps", "-o", "time=", "-p", str(g.proc.pid))
        time.sleep(10)
        print("%s: memory %s; processor time before and after 10 s of waiting %s %s" % (scene, (mem or ["?"])[0], a, sh("ps", "-o", "time=", "-p", str(g.proc.pid))))
        g.cmd(cmd="quit")
        print("%s: left with %d" % (scene, g.proc.wait(timeout=60)))
out = subprocess.run(play.program("", "--embedded")[0] + ["--resolution", "1280x720", "-s", os.path.join(ROOT, "tools", "film", "embedded_times.gd"), "--", "--tape=" + TAPE, "--nosave=1"],
                     stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=180).stdout
for l in out.splitlines():
    if l.startswith("TIMES"):
        print("level, in its own time:" + l[5:])
print(sh("uptime"))
