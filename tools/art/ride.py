#!/usr/bin/env python3
"""He rolls through a place in the real game, seen by the game's own camera: pictures of it (what a light does to him, what lies under his board).

    ride.py OUT_DIR GAME LIST.json [--only a,b] [--size 1600x900] [--port 7953]

With "film": N in an entry every one of N pictures is kept and made into OUT_DIR/name.mp4 (60 a second, no sound); with "say": K his place is printed every K frames.
LIST: [{"name", "at": [x, y, z, degrees (90 is +x, 180 is +z), speed], "shots": [frames after that], "hand": [[frame, key, down], ...]}]. Needs a turn (tools/heavy.py run -- ...).
"""
import argparse
import json
import os
import signal
import subprocess
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools"))


def main():
    import play
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(143))
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("game")
    ap.add_argument("list")
    ap.add_argument("--only", default="")
    ap.add_argument("--size", default="1600x900")
    ap.add_argument("--port", type=int, default=7953)
    a = ap.parse_args()
    a.out = os.path.abspath(a.out)
    os.makedirs(a.out, exist_ok=True)
    os.environ["PLAY_GAME"] = os.path.abspath(a.game)
    only = [x for x in a.only.split(",") if x]
    g = play.launch(["--godot", "--embedded", "--scene", "res://src/main.tscn", "--state", "--nosave=1", "--hud=0", "--size", a.size, "--port", str(a.port), "--drive_idle=120"])
    st = lambda: g.cmd(cmd="state")["state"]
    try:
        n = 0
        while st().get("mode") != "title" and n < 6000:
            g.step(20)
            n += 20
        g.cmd(cmd="call", method="go", args=["practice"])
        g.step(20)
        for r in json.load(open(a.list)):
            if only and not any(o in r["name"] for o in only):
                continue
            g.cmd(cmd="call", method="test_place", args=[float(v) for v in r["at"]])
            at = 0
            todo = sorted([(f, 0, None) for f in r["shots"]] + [(f, 1, (k, d)) for f, k, d in r.get("hand", [])], key=lambda q: (q[0], -q[1]))
            if r.get("film") or r.get("say"):
                d = os.path.join(a.out, "f_" + r["name"])
                os.makedirs(d, exist_ok=True)
                hand = {}
                for f, k, down in r.get("hand", []):
                    hand.setdefault(f, []).append((k, down))
                n = int(r.get("film") or max(r["shots"]))
                for f in range(n):
                    for k, down in hand.get(f, []):
                        g.key(k, bool(down))
                    if r.get("film"):
                        g.step(1)
                        g.shot(os.path.join(d, "%05d.jpg" % f))
                    else:
                        g.cmd(cmd="step", n=1)
                    if r.get("say") and f % int(r["say"]) == 0:
                        q = st()
                        print(r["name"], f, q.get("pos"), q.get("speed"), q.get("state"), flush=True)
                for f, k, down in r.get("hand", []):
                    g.key(k, False)
                if r.get("film"):
                    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", "60", "-i", os.path.join(d, "%05d.jpg"), "-c:v", "libx264", "-crf", "17", "-pix_fmt", "yuv420p", os.path.join(a.out, r["name"] + ".mp4")], check=True)
                    for q in os.listdir(d):
                        os.remove(os.path.join(d, q))
                    os.rmdir(d)
                print(r["name"], "done", flush=True)
                continue
            for f, kind, w in todo:
                if f > at + 40:
                    g.cmd(cmd="step", n=f - 30 - at, dark=True)          # a long way on: only the last half second is drawn
                    at = f - 30
                if f > at:
                    g.step(f - at)
                    at = f
                if kind:
                    g.key(w[0], bool(w[1]))
                else:
                    g.shot(os.path.join(a.out, "%s_%03d.%s" % (r["name"], f, "png" if r.get("png") else "jpg")))
            for f, k, d in r.get("hand", []):
                g.key(k, False)
            print(r["name"], "done", flush=True)
    finally:
        try:
            g.cmd(cmd="quit")
            g.proc.wait(30)
        except Exception as e:
            print("quit:", e)
        log = open(os.path.join(ROOT, "work", "drive_%d.log" % a.port), errors="replace").read()
        bad = [l.strip()[:200] for l in log.split("\n") if "SHADER ERROR" in l]
        if bad:
            print("SHADERS THAT DO NOT COMPILE:", *bad, sep="\n  ", flush=True)


if __name__ == "__main__":
    main()
