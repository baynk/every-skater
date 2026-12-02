"""Pictures of the real game with the rider in it, at places all over the level.
PLAY_PORT=7790 (the game must already be running: see game/src/art/ingame.gd)
.venv/bin/python tools/art/ingame_shots.py OUTDIR [--only a,b] [--spots tools/art/dark_spots.json] [--pairs]
spots: name, pos, deg, speed; without: all spawns. pairs: also the pictures tools/art/reads.py wants (game started with --pairs=OUTDIR)"""
import json
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from play import Game, PORT

out = sys.argv[1]
only = sys.argv[sys.argv.index("--only") + 1].split(",") if "--only" in sys.argv else None
width = int(sys.argv[sys.argv.index("--width") + 1]) if "--width" in sys.argv else 1920
os.makedirs(out, exist_ok=True)
meta = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "level", "meta.json")))
g = Game(PORT)
g.run("step 60")                      # nothing is there before frames have gone by
if g.cmd(cmd="state")["state"].get("mode") == "title":
    g.run("step 30; tap enter; step 30; tap enter; step 20")
import math
spots = []
if "--spots" in sys.argv:
    for q in json.load(open(sys.argv[sys.argv.index("--spots") + 1])):
        spots.append((q["name"], q["pos"], q["deg"], q.get("speed", 5.0)))
else:
    for i, s in enumerate(meta["spawns"]):
        p = s["pos"]
        d = s.get("dir") or [math.sin(math.radians(s.get("deg", 0))), 0, -math.cos(math.radians(s.get("deg", 0)))]
        spots.append(("sp%02d_%s" % (i, s.get("name", s.get("zone", ""))), p, math.degrees(math.atan2(d[0], -d[2])), 5.0))
for name, p, deg, speed in spots:
    name = name.replace(" ", "_").replace("/", "_")
    if only and not any(o in name for o in only):
        continue
    g.cmd(cmd="call", method="test_clock", args=[110.0])
    g.cmd(cmd="call", method="test_place", args=[p[0], p[1], p[2], deg, speed])
    g.run("step 22; shot %s 0" % os.path.join(os.path.abspath(out), name + "_a.jpg"))
    if "--pairs" in sys.argv:
        open(os.path.join(out, "want.txt"), "w").write(os.path.join(os.path.abspath(out), name))
        g.run("step 1; shot %s 0" % os.path.join(os.path.abspath(out), name + "_p.png"))
    g.run("hold space; step 14; release space; step 12; shot %s 0" % os.path.join(os.path.abspath(out), name + "_b.jpg"))
    g.run("step 34; shot %s 0" % os.path.join(os.path.abspath(out), name + "_c.jpg"))
    print(name, flush=True)
