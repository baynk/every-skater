#!/usr/bin/env python3
"""Pictures of saved runs (tapes) from the game's own camera, at times nobody has chosen: every so many seconds.

    forty.py OUT_DIR GAME_COPY TAPE[:FIRST,STEP,N] [TAPE...]  [--size 1920x1080] [--port 7944] [--hud] [--pairs]

FIRST, STEP seconds and N pictures (3, 6, 20 if not said). The way to a picture is not drawn; the last third of a second before it is, so that what
gathers over pictures (the scaler's history, blur, dust) is there. Drawn without a window; waits for a turn on the graphics card (tools/gpu.py).
--pairs: also what tools/art/reads.py wants (NAME_him.png, NAME_bare.png: him without his shadow, the picture without him).
"""
import argparse
import json
import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools"))


def plan(words):
    """[(tape, [seconds...])]"""
    out = []
    for w in words:
        tape, _, how = w.partition(":")
        q = [float(x) for x in how.split(",")] if how else [3.0, 6.0, 20.0]
        if len(q) != 3 or q[1] <= 0 or q[2] < 1:
            raise SystemExit("what is this: " + w)
        out.append((os.path.abspath(tape), [q[0] + q[1] * i for i in range(int(q[2]))]))
    return out


def main():
    import play
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("game")
    ap.add_argument("tapes", nargs="+")
    ap.add_argument("--size", default="1920x1080")
    ap.add_argument("--port", type=int, default=7944)
    ap.add_argument("--hud", action="store_true")
    ap.add_argument("--pairs", action="store_true")
    a = ap.parse_args()
    if a.pairs:
        plain = play.command

        def with_pairs(args):
            c = plain(args)
            i = c["cmd"].index("--")
            c["cmd"][i:i] = ["-s", "res://src/art/ingame.gd"]
            c["cmd"] += ["--nofollow", "--pairs=" + os.path.abspath(a.out)]
            return c
        play.command = with_pairs
    os.environ["PLAY_GAME"] = os.path.abspath(a.game)
    os.makedirs(a.out, exist_ok=True)
    for tape, times in plan(a.tapes):
        name = os.path.splitext(os.path.basename(tape))[0]
        g = play.launch(["--godot", "--embedded", "--port", str(a.port), "--size", a.size, "--state", "--nosave=1", "--tape=" + tape, "--tape_tail=600"] + ([] if a.hud else ["--hud=0"]))
        try:
            for i in range(400):
                st = g.cmd(cmd="state").get("state", {})
                if st.get("mode") == "run":
                    break
                g.step(1)
            at = int(round((float(json.load(open(tape))["seconds"]) - st["clock"]) * 60.0))
            for t in times:
                want = int(round(t * 60.0))
                if want - 20 > at:
                    g.cmd(cmd="step", n=want - 20 - at, dark=True)
                    at = want - 20
                p = os.path.join(os.path.abspath(a.out), "%s_%05.1f" % (name, t))
                if want > at:
                    g.step(want - at - 1)
                    if a.pairs:
                        open(os.path.join(a.out, "want.txt"), "w").write(p)
                    g.step(1)
                    at = want
                g.shot(p + ".jpg")
                print("%s %.1f" % (name, t), flush=True)
        finally:
            try:
                g.cmd(cmd="quit")
                g.proc.wait(30)
            except Exception as e:
                print("quit:", e)


if __name__ == "__main__":
    main()
