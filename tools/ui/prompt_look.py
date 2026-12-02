"""The prompts at an edge, the two leaves of the controls and the settings, as they are seen (Ryan, Nov 29).

  .venv/bin/python tools/ui/prompt_look.py COPY OUT [--sizes 1280x720,1920x1080] [--port 7953] [--dark]

Drawn without a window (play.py), a new profile, a picture each: start_SIZE.jpg (the first second of a run beside the Guide Wall), grind_SIZE.jpg (in the grind), next_SIZE.jpg (after the first
grind), tail_SIZE.jpg (a backside tailslide is next), page1_SIZE.jpg, page2_SIZE.jpg, settings_SIZE.jpg."""
import argparse
import os
import signal
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def main():
    a = argparse.ArgumentParser()
    a.add_argument("copy")
    a.add_argument("out")
    a.add_argument("--sizes", default="1280x720,1920x1080")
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

        def tap(k, after=30):
            g.key(k, True)
            g.step(4)
            g.key(k, False)
            g.step(after)

        def shot(name):
            g.shot(os.path.join(o.out, "%s_%s.jpg" % (name, size)))

        try:
            n = 0
            while state()["mode"] != "title" and n < 20000:
                g.step(20)
                n += 20
            g.step(60)
            tap("enter", 30)
            if state()["mode"] == "howto":
                tap("enter", 30)
            # beside the Guide Wall, as a newcomer begins: what is said
            g.step(45)
            shot("start")
            print(size, "start", state()["prompt"], state()["asks"], flush=True)
            # a jump (the first thing asked), then what is drawn at the edge
            g.key("space", True)
            g.step(14)
            g.key("space", False)
            for k in range(40):
                g.step(8)
                st = state()
                if st["prompt"] and st["state"] == "ride":
                    g.step(14)
                    shot("edge")
                    print(size, "prompt", st["prompt"], st["pos"], flush=True)
                    break
            # jump with L held
            g.key("l", True)
            g.key("space", True)
            g.step(22)
            g.key("space", False)
            for k in range(6):
                g.step(12)
                st = state()
                print(size, "after the jump", st["state"], st["prompt"], st["grinds"], flush=True)
                if st["state"] == "grind":
                    g.step(40)
                    shot("grind")
                    break
            g.key("l", False)
            # the pages
            tap("tab", 40)
            shot("page1")
            tap("tab", 40)
            shot("page2")
            tap("tab", 30)
            # what is next, when so much has been ground: beside an edge again (the Guide Wall, from the start)
            for name, d in (("next", {"n": 1, "5050": 1}), ("tail", {"n": 7, "5050": 5, "nose": 1, "50": 1, "board": 1})):
                g.cmd(cmd="call", method="test_grinds", args=[d])
                g.cmd(cmd="call", method="go", args=["run"])
                for k in range(14):
                    g.step(12)
                    if state()["prompt"]:
                        break
                g.step(12)
                shot(name)
                print(size, name, state()["prompt"], flush=True)
            # ... and as a gamepad has it
            g.cmd(cmd="call", method="test_pad", args=[True])
            g.step(3)
            shot("tail_pad")
            tap("tab", 40)
            g.cmd(cmd="call", method="test_pad", args=[True])
            g.step(3)
            shot("page1_pad")
            tap("tab", 20)
            g.cmd(cmd="call", method="test_pad", args=[True])
            g.step(3)
            shot("page2_pad")
            tap("tab", 20)
            g.cmd(cmd="call", method="test_pad", args=[False])
            # where there is no edge the lesson says where to ride
            g.cmd(cmd="call", method="test_grinds", args=[{}])
            g.cmd(cmd="call", method="go", args=["run"])
            g.step(20)
            g.cmd(cmd="call", method="test_place", args=[-16.99, 2.6, -6.5, 90.0, 3.0])
            for k in range(30):
                g.step(12)
                st = state()
                if st["asks"] == "lock" and not st["prompt"]:
                    break
            g.step(20)
            shot("ride_to")
            print(size, "ride to", state()["asks"], state()["prompt"], state()["pos"], flush=True)
            g.cmd(cmd="call", method="go", args=["title"])
            g.step(30)
            g.cmd(cmd="call", method="_open_settings", args=["title"])
            g.step(20)
            shot("settings")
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
