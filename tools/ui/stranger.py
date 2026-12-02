"""The ten most looked-at seconds: from Enter on the title to the first landing, as somebody sees them who has never played. He reads what stands
there for --read seconds and does it. A picture six times a second, twenty seconds.

  .venv/bin/python tools/ui/stranger.py COPY OUT [--size 1280x720] [--port 7937] [--card 2.5] [--read 1.5] [--secs 20] [--wide 640] [--mark]

OUT gets strip_1.jpg ... (30 pictures each, in rows of five), and stranger.json with when what happened. Drawn without a window.
"""
import argparse
import json
import os
import signal
import sys

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
EVERY = 10


def hand(asks):
    """What somebody does who has read it: [(frames from now, key, down)]."""
    if asks == "pop":
        return [(0, "space", True), (27, "space", False)]
    if asks == "flip":
        return [(0, "space", True), (27, "space", False), (33, "j", True), (57, "j", False)]
    if asks in ("lock", "Guide Wall"):
        return [(0, "space", True), (14, "l", True), (20, "a", True), (30, "space", False), (40, "a", False), (100, "l", False)]
    if asks == "manual":
        return [(0, "space", True), (21, "space", False), (33, "l", True), (110, "l", False)]
    return []


def main():
    a = argparse.ArgumentParser()
    a.add_argument("copy")
    a.add_argument("out")
    a.add_argument("--size", default="1280x720")
    a.add_argument("--port", type=int, default=7937)
    a.add_argument("--card", type=float, default=2.5)
    a.add_argument("--read", type=float, default=1.5)
    a.add_argument("--secs", type=float, default=20.0)
    a.add_argument("--wide", type=int, default=640)
    a.add_argument("--plain", action="store_true", help="the hand does not lean to the first edge")
    o = a.parse_args()
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(1))
    os.environ["PLAY_GAME"] = os.path.abspath(o.copy)
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    import play
    play.PORT = o.port
    out = os.path.abspath(o.out)
    os.makedirs(os.path.join(out, "pics"), exist_ok=True)
    g = play.launch(["--godot", "--embedded", "--scene", "res://src/main.tscn", "--state", "--nosave", "--size", o.size, "--port", str(o.port), "--drive_idle=600"])

    def state():
        return g.cmd(cmd="state")["state"]

    when = {"size": o.size, "card_s": o.card, "read_s": o.read, "seen": []}
    try:
        n = 0
        while state()["mode"] != "title" and n < 20000:
            g.step(20)
            n += 20
        g.step(60)
        acts = {0: [("enter", True)], 4: [("enter", False)]}       # frame -> keys
        pics = []
        was_mode, was_ask, was_tricks, was_state = "title", "", 0, ""
        pressed_card = False
        wait = None
        for f in range(int(o.secs * 60)):
            for k, d in acts.pop(f, []):
                g.key(k, d)
            if f % EVERY == 0:
                p = os.path.join(out, "pics", "%04d.jpg" % f)
                g.shot(p, o.wide)
                pics.append((f, p))
            g.step(1)
            s = state()
            t = round((f + 1) / 60.0, 2)
            if s["mode"] != was_mode:
                when["seen"].append([t, "mode " + s["mode"]])
                was_mode = s["mode"]
                if s["mode"] not in ("run", "title") and not pressed_card:
                    pressed_card = True
                    at = f + int(o.card * 60)
                    acts.setdefault(at, []).append(("enter", True))
                    acts.setdefault(at + 4, []).append(("enter", False))
            if s["mode"] == "run":
                if s["asks"] != was_ask:
                    was_ask = s["asks"]
                    when["seen"].append([t, "asks " + (was_ask or "nothing")])
                    if was_ask == "Guide Wall":
                        wait = f + int(o.read * 60)
                    elif was_ask:
                        for k, key, d in hand(was_ask):
                            acts.setdefault(f + int(o.read * 60) + k, []).append((key, d))
                # (it says beside it: he has read it, and begins where it begins)
                if wait is not None and f >= wait and s["pos"][0] > -9.5:
                    for k, key, d in [x for x in hand("Guide Wall") if not (o.plain and x[1] == "a")]:
                        acts.setdefault(f + 1 + k, []).append((key, d))
                    wait = None
                if s["tricks"] != was_tricks:
                    was_tricks = s["tricks"]
                    when["seen"].append([t, "landed (%d), %d points" % (was_tricks, s["value"])])
                if s["state"] != was_state:
                    was_state = s["state"]
                    when["seen"].append([t, "(%s) at %.2f, %.2f, %.2f, %.1f m/s" % (was_state, *s["pos"], s["speed"])])
        cols = 5
        for i in range(0, len(pics), 30):
            part = pics[i:i + 30]
            m0 = Image.open(part[0][1])
            w = 448
            h = int(w * m0.height / m0.width)
            sh = Image.new("RGB", (cols * w, ((len(part) + cols - 1) // cols) * h))
            for j, (f, p) in enumerate(part):
                sh.paste(Image.open(p).convert("RGB").resize((w, h), Image.LANCZOS), ((j % cols) * w, (j // cols) * h))
                ImageDraw.Draw(sh).text(((j % cols) * w + 4, (j // cols) * h + h - 14), "%.1f" % (f / 60.0), fill=(255, 255, 0))
            sh.save(os.path.join(out, "strip_%d.jpg" % (i // 30 + 1)), quality=84)
        for x in when["seen"]:
            print("%6.2f  %s" % tuple(x))
    finally:
        json.dump(when, open(os.path.join(out, "stranger.json"), "w"), indent=1)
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
