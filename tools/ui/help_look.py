"""Ryan's line and the controls page, as they are seen: in a run, in practice, the page (Tab), the settings page.

  .venv/bin/python tools/ui/help_look.py COPY OUT [--sizes 1280x720,1920x1080,3024x1964] [--port 7951]

Drawn without a window (play.py), a picture each: run_SIZE.jpg, practice_SIZE.jpg, page_SIZE.jpg, pause_SIZE.jpg, settings_SIZE.jpg."""
import argparse
import os
import signal
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def main():
    a = argparse.ArgumentParser()
    a.add_argument("copy")
    a.add_argument("out")
    a.add_argument("--sizes", default="1280x720,1920x1080,3024x1964")
    a.add_argument("--port", type=int, default=7951)
    o = a.parse_args()
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(1))
    os.environ["PLAY_GAME"] = os.path.abspath(o.copy)
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    import play
    os.makedirs(o.out, exist_ok=True)
    for size in o.sizes.split(","):
        play.PORT = o.port
        g = play.launch(["--godot", "--embedded", "--scene", "res://src/main.tscn", "--state", "--size", size, "--port", str(o.port), "--drive_idle=600"])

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
            # the card, then the run
            tap("enter", 30)
            if state()["mode"] == "howto":
                tap("enter", 60)
            g.step(120)
            shot("run")
            tap("tab", 40)
            shot("page")
            tap("tab", 30)
            tap("esc", 40)
            shot("pause")
            tap("esc", 20)
            # from the pause to the title, practice and its keys, and the settings
            g.cmd(cmd="call", method="go", args=["practice"])
            g.step(60)
            shot("practice")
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
