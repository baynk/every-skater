#!/usr/bin/env python3
"""Look at moments of a run (tape) from the game's own camera: several strips of one start of the game.

    strip.py TAPE.json OUT_DIR/PREFIX "AT,SECS[,FPS]" ["AT,SECS[,FPS]" ...] [--game work/snap/dirn14] [--plain] [--hud] [--cols 6] [--width 420] [--port 7967]

Every moment is a contact sheet PREFIX_<AT>.jpg (FPS pictures a second, 6 if not said). The moments are made in the order of their times (a
tape only runs forward). --plain: without the art (--art=0), for a level that has not been baked. The game is closed at the end.
(tools/film/tape_strip.py does one moment at a time and cannot leave out the art.)
"""
import argparse
import json
import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import play

ap = argparse.ArgumentParser()
ap.add_argument("tape")
ap.add_argument("out")
ap.add_argument("moments", nargs="+")
ap.add_argument("--game", default=os.path.join(ROOT, "game"))
ap.add_argument("--plain", action="store_true")
ap.add_argument("--hud", action="store_true")
ap.add_argument("--cols", type=int, default=6)
ap.add_argument("--width", type=int, default=420)
ap.add_argument("--port", type=int, default=7967)
ap.add_argument("--size", default="960x540")
a = ap.parse_args()
tape = os.path.abspath(a.tape)
os.environ["PLAY_GAME"] = os.path.abspath(a.game)
os.makedirs(os.path.dirname(os.path.abspath(a.out)) or ".", exist_ok=True)
extra = (["--art=0"] if a.plain else []) + ([] if a.hud else ["--hud=0"])
g = play.launch(["--godot", "--embedded", "--port", str(a.port), "--size", a.size, "--state", "--nosave=1", "--tape=" + tape, "--tape_tail=600"] + extra)
try:
    for i in range(400):
        st = g.cmd(cmd="state").get("state", {})
        if st.get("mode") == "run":
            break
        g.step(1)
    at = int(round((float(json.load(open(tape))["seconds"]) - st["clock"]) * 60.0))
    for m in sorted(a.moments, key=lambda m: float(m.split(",")[0])):
        q = [float(x) for x in m.split(",")]
        fps = q[2] if len(q) > 2 else 6.0
        every = max(1, int(round(60.0 / fps)))
        n = int(round(q[1] * 60.0))
        want = int(round(q[0] * 60.0))
        if want > at:
            g.cmd(cmd="step", n=want - at, dark=True)
            at = want
        out = os.path.abspath("%s_%s.jpg" % (a.out, ("%.1f" % q[0]).replace(".", "p")))
        print(json.dumps(g.strip(out, n, every, a.cols, a.width)))
        at += n
finally:
    g.cmd(cmd="quit")
