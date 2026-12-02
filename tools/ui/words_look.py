"""The words of Nov 29 as they are seen: the lit kerb, why it is not yet, the goals with what to do in the pause and on the page of goals and places, the result.

  .venv/bin/python tools/ui/words_look.py COPY OUT [--size 1280x720] [--port 7953]

Drawn without a window (play.py), a new profile."""
import argparse
import os
import signal
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def main():
    a = argparse.ArgumentParser()
    a.add_argument("copy")
    a.add_argument("out")
    a.add_argument("--size", default="1280x720")
    a.add_argument("--port", type=int, default=7953)
    o = a.parse_args()
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(1))
    os.environ["PLAY_GAME"] = os.path.abspath(o.copy)
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    import play
    os.makedirs(o.out, exist_ok=True)
    play.PORT = o.port
    g = play.launch(["--godot", "--embedded", "--scene", "res://src/main.tscn", "--state", "--nosave", "--size", o.size, "--port", str(o.port), "--drive_idle=600"])

    def state():
        return g.cmd(cmd="state")["state"]

    def call(m, *args):
        return g.cmd(cmd="call", method=m, args=list(args))

    def tap(k, after=20):
        g.key(k, True)
        g.step(4)
        g.key(k, False)
        g.step(after)

    def shot(name):
        g.shot(os.path.join(o.out, "%s_%s.jpg" % (name, o.size)))
        s = state()
        print(name, s.get("asks"), s.get("prompt"), s.get("state"), flush=True)

    try:
        n = 0
        while state()["mode"] != "title" and n < 20000:
            g.step(20)
            n += 20
        g.step(60)
        shot("title")
        call("go", "practice")
        g.step(20)
        call("test_lesson", "kerb")
        call("test_place", -14.0, 5.0, -42.0, 60.0, 2.2)
        g.step(80)
        shot("kerb")
        call("test_place", -15.0, 5.0, -41.0, 115.0, 2.0)
        g.step(60)
        shot("kerb2")
        call("test_lesson", "wall")
        call("test_place", 52.0, 5.0, -46.0, 60.0, 4.0)
        g.step(70)
        shot("wall")
        # why it is not yet
        call("test_settings", {"lessons": "Off"})
        call("go", "run")
        g.step(30)
        for k, (x, z, deg, v) in enumerate([(-30.0, -35.0, 90.0, 4.0), (-28.0, -35.4, 70.0, 2.0), (-31.0, -34.4, 120.0, 5.0)]):
            call("test_place", x, 5.0, z, deg, v)
            for i in range(10):
                g.step(5)
                if state()["prompt"]:
                    break
            g.step(8)
            shot("why%d" % k)
        # W still down from pushing
        call("test_place", -30.0, 5.0, -35.0, 90.0, 4.0)
        g.step(10)
        g.key("w", True)
        call("test_prompt", {"id": "board", "parts": [{"edge": -1}, "Hold", ["pop", "+", "lock", "+", "left"], ", let go of", ["pop"], "try: boardslide"], "poly": 0, "hand": -1}, True)
        g.step(14)
        shot("let_go_of_w")
        g.key("w", False)
        g.step(10)
        shot("let_go_then_now")
        call("test_prompt", {}, False)
        tap("tab", 30)
        tap("tab", 30)
        shot("page2")
        tap("tab", 30)
        call("go", "pause")
        g.step(30)
        shot("pause")
        call("_open_place", "pause")
        g.step(30)
        tap("d")
        tap("s")
        shot("place")
        tap("s")
        shot("place2")
        call("go", "run")
        g.step(30)
        call("_finish_run")
        g.step(120)
        shot("result")
    finally:
        try:
            g.s.settimeout(5)
            g.cmd(cmd="quit")
        except BaseException:
            pass
        try:
            g.proc.wait(8)
        except BaseException:
            g.proc.kill()


main()
