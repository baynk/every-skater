#!/usr/bin/env python3
"""The same pictures of the real game again and again: where the rehearsal's player was (rounds/02/rehearsal/tapes), from the game's own camera.

    places.py OUT_DIR GAME [--only a,b] [--list tools/art/places.json] [--size 1920x1080] [--port 7946] [--hud] [--pairs] [--jpg]
    places.py OUT_DIR GAME --every 1.0 [--tape run_01]      a picture every so many seconds instead (small ones, to choose places from)

The way to a picture is not drawn; the last third of a second before it is, so that what gathers over pictures (the scaler's history, blur, dust) is there.
Needs a turn (tools/heavy.py run -- ...); drawn without a window, play.py waits for the card itself. --pairs: what tools/art/reads.py wants.
"""
import argparse
import json
import os
import signal
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools"))
TAPES = os.path.join(ROOT, "rounds", "02", "rehearsal", "tapes")


def plan(views, only=()):
    """{tape: [(frame, name)]} in the order they come."""
    out = {}
    for v in views:
        if only and not any(o in v["name"] for o in only):
            continue
        out.setdefault(v["tape"], []).append((int(round(v["t"] * 60.0)), v["name"]))
    return {k: sorted(q) for k, q in sorted(out.items())}


def broken(log):
    """What the game's log says of shaders that do not compile (what they are on is white then, and no headless test sees it)."""
    return [l.strip()[:200] for l in log.split("\n") if "SHADER ERROR" in l]


def every(dt, tapes):
    out = {}
    for t in tapes:
        import base64
        n = len(base64.b64decode(json.load(open(os.path.join(TAPES, t + ".json")))["tape"])) // 6          # frames: two ticks of three bytes
        out[t] = [(f, "%s_%05.1f" % (t, f / 60.0)) for f in range(60, n - 30, max(1, int(round(dt * 60))))]
    return out


def main():
    import play
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(143))          # (its time is up, `timeout`: the game is told to quit on the way out, or it would keep its turn on the card)
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("game")
    ap.add_argument("--only", default="")
    ap.add_argument("--list", default=os.path.join(ROOT, "tools", "art", "places.json"))
    ap.add_argument("--size", default="1920x1080")
    ap.add_argument("--port", type=int, default=7946)
    ap.add_argument("--hud", action="store_true")
    ap.add_argument("--pairs", action="store_true")
    ap.add_argument("--every", type=float, default=0.0)
    ap.add_argument("--tape", default="")
    ap.add_argument("--extra", default="", help="more words for the game's own command line")
    a = ap.parse_args()
    a.out = os.path.abspath(a.out)
    if a.pairs:
        plain = play.command

        def with_pairs(args):
            c = plain(args)
            i = c["cmd"].index("--")
            c["cmd"][i:i] = ["-s", "res://src/art/ingame.gd"]
            c["cmd"] += ["--nofollow", "--pairs=" + a.out]
            return c
        play.command = with_pairs
    os.environ["PLAY_GAME"] = os.path.abspath(a.game)
    os.makedirs(a.out, exist_ok=True)
    if a.every > 0:
        todo = every(a.every, [a.tape] if a.tape else ["run_%02d" % i for i in range(1, 8)])
    else:
        todo = plan(json.load(open(a.list)), [x for x in a.only.split(",") if x])
    if not todo:
        raise SystemExit("no such places")
    # one game for all of them: the tapes are played in it one after the other (the level is loaded once)
    first = os.path.join(TAPES, next(iter(todo)) + ".json")
    g = play.launch(["--godot", "--embedded", "--port", str(a.port), "--size", a.size, "--state", "--nosave=1", "--tape=" + first, "--tape_tail=600"] + ([] if a.hud else ["--hud=0"]) + a.extra.split())
    try:
        for k, (tape, shots) in enumerate(todo.items()):
            path = os.path.join(TAPES, tape + ".json")
            long = float(json.load(open(path))["seconds"])
            if k:
                g.cmd(cmd="call", method="play_tape", args=[path])
            for i in range(600):
                st = g.cmd(cmd="state").get("state", {})
                if st.get("mode") == "run" and long - st.get("clock", 0.0) < 30.0:
                    break
                g.step(1)
            at = int(round((long - st["clock"]) * 60.0))
            for want, name in shots:
                if want - 20 > at:
                    g.cmd(cmd="step", n=want - 20 - at, dark=True)
                    at = want - 20
                p = os.path.join(a.out, name)
                if want > at:
                    g.step(want - at - 1)
                    if a.pairs:
                        open(os.path.join(a.out, "want.txt"), "w").write(p)
                    g.step(1)
                    at = want
                g.shot(p + ".jpg")
                print("%s %.2f" % (name, want / 60.0), flush=True)
    finally:
        try:
            g.cmd(cmd="quit")
            g.proc.wait(30)
        except Exception as e:
            print("quit:", e)
        bad = broken(open(os.path.join(ROOT, "work", "drive_%d.log" % a.port), errors="replace").read())
        if bad:
            print("SHADERS THAT DO NOT COMPILE:", *bad, sep="\n  ", flush=True)


if __name__ == "__main__":
    main()
