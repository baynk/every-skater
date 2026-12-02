"""What somebody new is told in the first minutes, as it is seen (main's list of Nov 29 06:28, after the third fresh person).

  .venv/bin/python tools/ui/first_look.py COPY OUT [--sizes 1280x720,1920x1247] [--port 7953] [--only card,push,...]

Drawn without a window (play.py), a new profile, a picture each: card_SIZE.jpg, push, not_yet, now, steer, safe, banked, mult, half, lying, again, corner, arrow."""
import argparse
import os
import signal
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def main():
    a = argparse.ArgumentParser()
    a.add_argument("copy")
    a.add_argument("out")
    a.add_argument("--sizes", default="1280x720")
    a.add_argument("--port", type=int, default=7953)
    o = a.parse_args()
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(1))
    os.environ["PLAY_GAME"] = os.path.abspath(o.copy)
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    import play
    os.makedirs(o.out, exist_ok=True)
    for size in o.sizes.split(","):
        play.PORT = o.port
        g = play.launch(["--godot", "--embedded", "--scene", "res://src/main.tscn", "--state", "--nosave", "--size", size, "--port", str(o.port), "--drive_idle=600"])

        def state():
            return g.cmd(cmd="state")["state"]

        def call(m, *args):
            return g.cmd(cmd="call", method=m, args=list(args))

        def tap(k, after=30):
            g.key(k, True)
            g.step(4)
            g.key(k, False)
            g.step(after)

        def shot(name):
            g.shot(os.path.join(o.out, "%s_%s.jpg" % (name, size)))
            s = state()
            print(size, name, s.get("asks"), s.get("prompt"), s.get("state"), flush=True)

        def grind(group, n=3.0):
            call("test_score", {"e": "lock", "type": "5050", "fs": False, "group": group, "t": 0.0})
            call("test_score", {"e": "grind_end", "why": "pop", "type": "5050", "len": n, "dur": 0.6, "group": group})

        try:
            n = 0
            while state()["mode"] != "title" and n < 20000:
                g.step(20)
                n += 20
            g.step(60)
            tap("enter", 40)
            shot("card")
            tap("enter", 45)
            shot("push")
            # the place it says now, and what is said of steering
            edge = {"id": "tail", "parts": [{"edge": 1}, "Hold", ["pop", "+", "lock", "+", "back", "+", "left"], ", let go of", ["pop"], "try: frontside tailslide"], "poly": 0, "hand": 1}
            call("test_settings", {"lessons": "Off"})
            g.step(20)
            for lit in (False, True):
                call("test_prompt", edge, lit)
                g.step(20)
                shot("now" if lit else "not_yet")
            call("test_prompt", {}, False)
            call("test_settings", {"lessons": "On"})
            call("test_event", {"e": "pop", "pow": 0.4})
            for l in ("push", "pop", "lock"):
                call("test_lesson", "wall")
            # a line
            call("test_place", -20.0, 5.0, -44.0, 0.0, 2.0)
            g.step(10)
            grind(3)
            call("test_line", 340.0)
            g.step(40)
            shot("safe")
            call("test_line", 340.0)
            g.step(70)
            call("test_score", {"e": "stumble", "why": ""})
            g.step(14)
            shot("banked")
            g.step(200)
            grind(5)
            grind(9)
            g.step(30)
            shot("mult")
            call("test_line", 232.0)
            call("test_score", {"e": "stumble", "why": "Knocked the ledge"})
            g.step(24)
            shot("half")
            g.step(200)
            call("test_bail")
            for k in range(30):
                g.step(5)
                if state()["asks"] or state()["state"] != "bail":
                    break
            g.step(40)
            shot("lying")
            tap("space", 12)
            shot("again")
            # in practice the list of keys makes room; far beside it the sign says closer
            call("test_settings", {"lessons": "Off"})
            call("go", "practice")
            g.step(30)
            four = {"id": "crooked", "parts": [{"edge": 1}, "Hold", ["pop", "+", "lock", "+", "fwd", "+", "left"], ", let go of", ["pop"], "try: frontside crooked grind"], "poly": 0, "hand": 1}
            call("test_prompt", four, True)
            g.step(30)
            shot("practice")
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
