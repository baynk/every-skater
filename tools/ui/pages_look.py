"""The pages that have the game's name, as they are seen.   .venv/bin/python tools/ui/pages_look.py COPY OUT [--size 1280x720] [--port 7936]"""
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
    a.add_argument("--port", type=int, default=7936)
    o = a.parse_args()
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(1))
    os.environ["PLAY_GAME"] = os.path.abspath(o.copy)
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    import play
    play.PORT = o.port
    os.makedirs(o.out, exist_ok=True)
    g = play.launch(["--godot", "--embedded", "--scene", "res://src/main.tscn", "--state", "--nosave", "--size", o.size, "--port", str(o.port), "--drive_idle=600"])
    shot = lambda n: g.shot(os.path.join(o.out, "%s_%s.jpg" % (n, o.size)))
    call = lambda m, *x: g.cmd(cmd="call", method=m, args=list(x))
    try:
        shot("boot")
        n = 0
        while g.cmd(cmd="state")["state"]["mode"] != "title" and n < 20000:
            g.step(20)
            n += 20
            if n == 60:
                shot("boot2")
        g.step(60)
        shot("title")
        call("_on_chosen", "credits")
        g.step(40)
        shot("sources")
        call("go", "title")
        call("go", "run")
        g.step(40)
        call("test_grind", 3)
        g.step(10)
        call("go", "pause")
        g.step(40)
        shot("pause")
        call("_resume")
        g.step(5)
        call("test_clock", 0.05)
        g.step(320)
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
