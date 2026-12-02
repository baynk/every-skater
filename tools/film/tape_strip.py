#!/usr/bin/env python3
"""Look at a moment of a saved run (tape), from the game's own camera, as a contact sheet.

    tape_strip.py TAPE.json OUT.jpg --at SECONDS --n 60 --every 6 [--cols 4] [--width 640] [--port 7970] [--game work/snap/film]
                  [--size 1280x720] [--quit] [--window]

Drawn without a window (tools/film/EMBEDDED.md); --window opens one, on the desktop of whoever sits there.

SECONDS is counted from the start of the run. Started games stay up so that a later moment of the same tape can be looked at
next (the tape only runs forward); --quit closes it. Nothing is drawn on the way there, so it is quick.
"""
import argparse
import json
import os
import subprocess
import sys
import time

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import play

ap = argparse.ArgumentParser()
ap.add_argument("tape")
ap.add_argument("out")
ap.add_argument("--at", type=float, default=0.0)
ap.add_argument("--n", type=int, default=60)
ap.add_argument("--every", type=int, default=6)
ap.add_argument("--cols", type=int, default=4)
ap.add_argument("--width", type=int, default=640)
ap.add_argument("--port", type=int, default=7970)
ap.add_argument("--game", default=os.path.join(ROOT, "game"))
ap.add_argument("--size", default="1280x720")
ap.add_argument("--quit", action="store_true")
ap.add_argument("--window", action="store_true")
ap.add_argument("--embedded", action="store_true")          # (as it is anyway)
a = ap.parse_args()
tape = os.path.abspath(a.tape)
mark = os.path.join(ROOT, "work", "tape_strip_%d.json" % a.port)
at = -1
try:
    g = play.Game(a.port, wait=0.5)
    m = json.load(open(mark))
    if m["tape"] == tape and m["frame"] <= a.at * 60.0:
        at = m["frame"]
    else:
        g.cmd(cmd="quit")
        g.s.close()
        time.sleep(4.0)
        raise OSError
except OSError:
    os.environ["PLAY_GAME"] = os.path.abspath(a.game)
    g = play.launch(["--godot", "--window" if a.window else "--embedded", "--port", str(a.port), "--size", a.size, "--state", "--nosave=1", "--tape=" + tape, "--tape_tail=600"])
    # up to the first tick of the run
    for i in range(400):
        st = g.cmd(cmd="state").get("state", {})
        if st.get("mode") == "run":
            break
        g.step(1)
    at = int(round((float(json.load(open(tape))["seconds"]) - st["clock"]) * 60.0))
want = int(round(a.at * 60.0))
if want > at:
    g.cmd(cmd="step", n=want - at, dark=True)
print(json.dumps(g.strip(os.path.abspath(a.out), a.n, a.every, a.cols, a.width)))
json.dump({"tape": tape, "frame": want + a.n}, open(mark, "w"))
if a.quit:
    g.cmd(cmd="quit")
