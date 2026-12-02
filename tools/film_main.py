#!/usr/bin/env python3
"""Film a moment in the real game from the game camera: film_main.py OUT.jpg --place X Y Z DEG SPEED [--do "keys script"] [--bail] --n N --every K --cols C --width W
Needs: play.py launch --godot --state --stage=lot (port from PLAY_PORT)."""
import argparse, json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from play import Game, PORT
ap = argparse.ArgumentParser()
ap.add_argument("out")
ap.add_argument("--place", nargs=5, type=float)
ap.add_argument("--do", default="")
ap.add_argument("--pre", type=int, default=0)
ap.add_argument("--bail", action="store_true")
ap.add_argument("--n", type=int, default=60)
ap.add_argument("--every", type=int, default=6)
ap.add_argument("--cols", type=int, default=4)
ap.add_argument("--width", type=int, default=480)
ap.add_argument("--start", action="store_true", help="press through title and controls first")
a = ap.parse_args()
g = Game(PORT)
if a.start:
    g.run("step 60; tap enter; step 30; tap enter; step 20")
if a.place:
    g.cmd(cmd="call", method="test_place", args=a.place)
if a.pre:
    g.step(a.pre)
if a.do:
    g.run(a.do)
if a.bail:
    g.cmd(cmd="call", method="test_bail", args=[])
print(json.dumps(g.strip(a.out, a.n, a.every, a.cols, a.width)))
