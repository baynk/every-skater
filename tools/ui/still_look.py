"""What a timed run says, as it is seen: a lesson, a name, what missed, the line at an edge and its sign, a bump, another obstacle, a goal, a line that is over, a fall; before brick, leaves and grey ground.

  .venv/bin/python tools/ui/still_look.py COPY OUT [--size 1280x720] [--port 7954]

Drawn without a window (play.py), a new profile."""
import argparse
import os
import signal
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BRICK = (-16.4, 0.4, 22.0, 0.0, 4.0)
LEAVES = (-49.0, 0.4, 23.5, 62.0, 4.0)
EDGE = (-30.0, 5.0, -35.0, 90.0, 4.0)


def main():
    a = argparse.ArgumentParser()
    a.add_argument("copy")
    a.add_argument("out")
    a.add_argument("--size", default="1280x720")
    a.add_argument("--port", type=int, default=7954)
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

    def shot(name):
        g.shot(os.path.join(o.out, "%s_%s.jpg" % (name, o.size)))
        s = state()
        print(name, s.get("asks"), s.get("prompt"), s.get("state"), flush=True)

    def trick(name, pts, why=""):
        call("test_feed", {"k": "trick", "name": name, "pts": pts, "again": why != "", "factor": 0.4 if why else 1.0, "q": 1.0, "tight": False, "why": why})

    def line(worth, mult=1):
        call("test_grind", 3)
        call("test_line", worth)

    try:
        n = 0
        while state()["mode"] != "title" and n < 20000:
            g.step(20)
            n += 20
        g.step(60)
        call("go", "run")
        g.step(20)
        for nm, at in (("brick", BRICK), ("leaves", LEAVES)):
            call("test_lesson", "spin")
            call("test_place", *at)
            g.step(130)
            shot("lesson_" + nm)
        call("test_lesson", "lock")
        call("test_place", *LEAVES)
        g.step(90)
        shot("lesson_lock")
        call("test_settings", {"lessons": "Off"})
        for nm, at in (("brick", BRICK), ("leaves", LEAVES)):
            call("go", "run")
            g.step(10)
            call("test_place", *at)
            line(1218.0)
            trick("Kickflip", 120, "3rd Kickflip")
            g.step(8)
            shot("line_" + nm)
            call("test_feed", {"k": "touch", "what": "ledge", "why": "Knocked the ledge", "share": 0.5, "n": 1, "left": 1.2, "had": 2.4})
            g.step(10)
            shot("bump_" + nm)
            g.step(90)
            call("test_line", 1218.0)
            call("test_feed", {"k": "mult", "n": 2})
            g.step(12)
            shot("mult_" + nm)
            g.step(150)
            call("test_line", 1218.0)
            call("test_feed", {"k": "gap", "name": "Headwall Drop", "first": True})
            g.step(12)
            shot("gap_" + nm)
            g.step(100)
            call("test_line", 1218.0)
            call("test_feed", {"k": "touch", "what": "ledge", "why": "Knocked the ledge", "share": 0.0, "n": 2, "left": 1.2, "had": 1.2})
            call("test_feed", {"k": "bank", "value": 2436, "mult": 2, "why": "stumble", "cause": "Knocked the ledge", "share": 1.0})
            g.step(10)
            shot("over_" + nm)
            g.step(120)
            call("test_place", *at)
            line(1218.0)
            g.step(6)
            call("test_bail")
            g.step(45)
            shot("fell_" + nm)
            g.step(30)
            shot("fell2_" + nm)
        # at an edge
        for k, (x, y, z, deg, v) in enumerate([EDGE, (-28.0, 5.0, -35.4, 70.0, 2.0), (-31.0, 5.0, -34.4, 110.0, 5.0)]):
            call("go", "run")
            g.step(10)
            call("test_place", x, y, z, deg, v)
            for i in range(8):
                g.step(8)
                shot("edge%d_%d" % (k, i))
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


if __name__ == "__main__":
    main()
