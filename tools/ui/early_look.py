"""The first half minute of somebody new, as it is seen: a picture every second, and what stood in it. He rolls, and jumps every three seconds as a beginner does who tries what a key is for.

  .venv/bin/python tools/ui/early_look.py COPY OUT [--size 1280x720] [--port 7955] [--secs 34]

Drawn without a window (play.py), a new profile, nothing kept."""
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
    a.add_argument("--port", type=int, default=7955)
    a.add_argument("--secs", type=int, default=34)
    o = a.parse_args()
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(1))
    os.environ["PLAY_GAME"] = os.path.abspath(o.copy)
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    import play
    os.makedirs(o.out, exist_ok=True)
    play.PORT = o.port
    g = play.launch(["--godot", "--embedded", "--scene", "res://src/main.tscn", "--state", "--nosave", "--size", o.size, "--port", str(o.port), "--drive_idle=600"])
    names = []
    try:
        n = 0
        while g.cmd(cmd="state")["state"]["mode"] != "title" and n < 20000:
            g.step(20)
            n += 20
        g.step(60)
        g.cmd(cmd="call", method="go", args=["run"])
        for sec in range(o.secs):
            if sec >= 4 and sec % 3 == 1:
                g.key("space", True)
                g.step(18)
                g.key("space", False)
                g.step(42)
            else:
                g.step(60)
            f = os.path.join(o.out, "%02d.jpg" % (sec + 1))
            g.shot(f)
            s = g.cmd(cmd="state")["state"]
            print(sec + 1, "asks", s.get("asks"), "prompt", s.get("prompt"), s.get("state"), flush=True)
            names.append(f)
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
    from PIL import Image
    w, h = 480, 270
    sheet = Image.new("RGB", (w * 4, h * ((len(names) + 3) // 4)))
    for i, f in enumerate(names):
        sheet.paste(Image.open(f).convert("RGB").resize((w, h)), (w * (i % 4), h * (i // 4)))
    sheet.save(os.path.join(o.out, "sheet.jpg"), quality=85)


if __name__ == "__main__":
    main()
