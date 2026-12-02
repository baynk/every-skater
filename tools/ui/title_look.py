"""The first thing anybody sees: the title with somebody who skates behind it, a start being chosen, the card, and the first ten seconds of a run.

  .venv/bin/python tools/ui/title_look.py COPY OUT [--size 1280x720] [--port 7932] [--secs 40]

COPY: a frozen copy of the game with title/tapes.json in it. OUT gets title_SSS.jpg (one every two seconds), start_N.jpg, card.jpg, run_SS.jpg (one every half second) and
a sheet of each. Drawn without a window.
"""
import argparse
import os
import signal
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def sheet(files, out, cols=4, width=640):
    ims = [Image.open(f).convert("RGB") for f in files]
    if not ims:
        return
    h = int(width * ims[0].height / ims[0].width)
    s = Image.new("RGB", (cols * width, ((len(ims) + cols - 1) // cols) * h))
    for i, m in enumerate(ims):
        s.paste(m.resize((width, h), Image.LANCZOS), ((i % cols) * width, (i // cols) * h))
    s.save(out, quality=86)


def main():
    a = argparse.ArgumentParser()
    a.add_argument("copy")
    a.add_argument("out")
    a.add_argument("--size", default="1280x720")
    a.add_argument("--port", type=int, default=7932)
    a.add_argument("--secs", type=int, default=40)
    o = a.parse_args()
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(1))
    os.environ["PLAY_GAME"] = os.path.abspath(o.copy)
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    import play
    play.PORT = o.port
    out = os.path.abspath(o.out)
    os.makedirs(out, exist_ok=True)
    g = play.launch(["--godot", "--embedded", "--scene", "res://src/main.tscn", "--state", "--size", o.size, "--port", str(o.port), "--drive_idle=600"])

    def state():
        return g.cmd(cmd="state")["state"]

    def tap(k, after=4):
        g.key(k, True)
        g.step(3)
        g.key(k, False)
        g.step(after)

    def take(n):
        p = os.path.join(out, n + ".jpg")
        g.shot(p)
        return p

    try:
        n = 0
        while state()["mode"] != "title" and n < 20000:
            g.step(20)
            n += 20
        pics = []
        for k in range(o.secs // 2):
            g.step(120 if k else 30)
            pics.append(take("title_%03d" % (k * 2)))
        sheet(pics, os.path.join(out, "sheet_title.jpg"))
        pics = []
        for k in range(8):
            tap("d", 60)
            pics.append(take("start_%d" % (k + 1)))
        sheet(pics, os.path.join(out, "sheet_starts.jpg"))
        for k in range(8):
            tap("a", 4)
        tap("enter", 40)
        pics = [take("card")]
        tap("enter", 1)
        t = 0
        first = None
        for k in range(20):
            g.step(30)
            t += 30
            if k in (3, 8, 13):
                g.key("space", True)
            if k in (4, 9, 14):
                g.key("space", False)
            pics.append(take("run_%04.1f" % (t / 60.0)))
            if first is None and state()["tricks"] > 0:
                first = t / 60.0
        sheet(pics, os.path.join(out, "sheet_run.jpg"))
        print("from Enter to something landed: %s s (POP held for half a second after two seconds)" % first)
    finally:
        # (also when this is ended from outside, in the middle of it: no game of ours stays behind)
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
