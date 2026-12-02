#!/usr/bin/env python3
"""plays_film.py GAME PORT DIR OUTDIR [NAME[:before:n:every] ...]   strips of the plays that make_plays.gd wrote (DIR/plays.json), from the game's own camera and light, without a window.
One game is started and plays one after the other. before: seconds before the event the first picture is; n pictures of the game, one kept of every `every`."""
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import play

game, port, src, out = os.path.abspath(sys.argv[1]), int(sys.argv[2]), os.path.abspath(sys.argv[3]), os.path.abspath(sys.argv[4])
plays = json.load(open(os.path.join(src, "plays.json")))
what = sys.argv[5:] or sorted(plays)
os.makedirs(out, exist_ok=True)
os.environ["PLAY_GAME"] = game
first = os.path.join(src, what[0].split(":")[0] + ".json")
g = play.launch(["--godot", "--embedded", "--port", str(port), "--size", "1280x720", "--state", "--nosave=1", "--hud=0", "--tape=" + first, "--tape_tail=600"])
for a in what:
    p = a.split(":")
    name = p[0]
    if name not in plays:
        print("no play", name)
        continue
    before = float(p[1]) if len(p) > 1 else 0.25
    n, every = (int(p[2]), int(p[3])) if len(p) > 3 else (72, 3)
    tape = os.path.join(src, name + ".json")
    g.cmd(cmd="call", method="play_tape", args=[tape])
    st = {}
    for i in range(600):
        st = g.cmd(cmd="state").get("state", {})
        if st.get("mode") == "run":
            break
        g.step(1)
    at = int(round((float(json.load(open(tape))["seconds"]) - st.get("clock", 60.0)) * 60.0))
    want = max(at, int(round((plays[name]["t"] - before) * 60.0)))
    if want > at:
        g.cmd(cmd="step", n=want - at, dark=True)
    r = g.strip(os.path.join(out, name + ".jpg"), n, every, 6, 480)
    print(name, plays[name]["what"], r.get("ok"), flush=True)
g.cmd(cmd="quit")
