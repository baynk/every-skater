"""Every lesson done by hand in the real game: what is asked stands there, what it says is done with the keys a step at a time, and looked at.

  .venv/bin/python tools/ui/lessons.py COPY OUT [--only pop,flip,...] [--port 7936] [--pad]

COPY: a frozen copy of the game. OUT gets a strip for each (NAME.jpg, one picture every EVERY frames, 640 wide) and lessons.json: what was asked, what
was said, whether it was learned, after how many seconds, what the tells said. Drawn without a window; every lesson begins where a player meets it.
"""
import argparse
import json
import os
import signal
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
EVERY = 8

# name: the lesson that is asked, where (x, y, z, degrees: 90 is +x, 180 is +z, speed), and what the hand does:
#   [">KEY" down, "<KEY" up, N steps, ("y", m) until he is so high, ("state", S) until he is in that, at most 240 frames]
START = (-33.99, 5.0, -36.96, 90, 4.6)
GABLE = (-10.5, 2.6, -9.0, 90)
DO = {
    "pop": ("pop", START, [">space", 27, "<space", 60]),
    "flip": ("flip", START, [">space", 27, "<space", 5, ">j", 24, "<j", 45]),
    "lock": ("lock", (-11.0, 5.0, -37.4, 90, 4.6), [">space", 14, ">l", 6, ">a", 10, "<space", 10, "<a", 80, "<l", 30]),
    "lock_away": ("lock", (-11.0, 5.0, -37.0, 90, 4.6), [">space", 14, ">l", 6, ">a", 10, "<space", 10, "<a", 80, "<l", 30]),
    "lock_rail": ("lock", (-30.0, 5.0, -43.1, 90, 4.6), [">space", 36, ">l", 8, ">a", 2, "<space", 8, "<a", 82, "<l", 30]),
    "reach_rail": ("lock", (-31.0, 5.0, -42.6, 90, 4.6), [10, ">space", 50, ">l", 6, ">a", 12, "<space", 10, "<a", 60, "<l", 20]),
    "reach_wall": ("lock", (-12.0, 5.0, -37.0, 84, 4.6), [10, ">space", 50, ">l", 6, ">a", 12, "<space", 10, "<a", 60, "<l", 20]),
    "lock_plain": ("lock", (-11.0, 5.0, -37.6, 90, 4.6), [">space", 20, ">l", 8, "<space", 90, "<l", 30]),
    "manual": ("manual", START, [">space", 21, "<space", 12, ">l", 80, "<l", 40]),
    "kerb": ("kerb", (-12.0, 5.0, -30.6, 0, 4.0), [">space", 70, "<space", 60]),
    "grab": ("grab", (-21.99, 5.0, -33.0, 180, 4.6), [">space", 30, ("state", "air"), ">k", 18, "<k", 60, "<space", 60]),
    "grab_flat": ("grab", START, [">space", 48, "<space", 10, ">k", 20, "<k", 60]),
    "drop_brake": ("drop", (44.0, 4.2, -40.0, 270, 4.0), [4, ">s", 22, "<s", 150]),
    "pump": ("pump", GABLE + (5.4,), [10, ">space", ("y", 4.0), "<space", 100]),
    "spin": ("spin", START, [">space", ">e", 34, "<space", 8, ("state", "ride"), "<e", 40]),
    "turn": ("turn", START, [">e", 4, "<e", 70]),
    "stall": ("stall", GABLE + (6.3,), [("y", 3.0), ">l", 60, "<l", 30, ">space", 6, "<space", 70]),
    "stall_late": ("stall", GABLE + (6.3,), [("y", 4.2), ">l", 60, "<l", 30, ">space", 6, "<space", 70]),
    "lip_grind": ("stall", (-10.5, 2.6, -11.0, 70, 6.3), [("y", 3.0), ">l", 90, "<l", 60]),
    "drop": ("drop", (43.0, 4.2, -40.0, 270, 2.6), [170]),
    "drop_push": ("drop", (43.0, 4.2, -40.0, 270, 0.5), [60, ">w", 60, "<w", 120]),
    "wall": ("wall", (-31.5, 5.0, -38.2, 72, 5.0), [8, ">l", 70, "<l", 50]),
    "wall_pop": ("wall", (-31.5, 5.0, -38.2, 72, 5.0), [">space", 16, "<space", 3, ">l", 60, "<l", 50]),
}


def main():
    a = argparse.ArgumentParser()
    a.add_argument("copy")
    a.add_argument("out")
    a.add_argument("--only", default="")
    a.add_argument("--size", default="1280x720")
    a.add_argument("--port", type=int, default=7936)
    a.add_argument("--pad", action="store_true")
    a.add_argument("--reach", action="store_true", help="the edge within reach is shown")
    o = a.parse_args()
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(1))
    os.environ["PLAY_GAME"] = os.path.abspath(o.copy)
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    import play
    play.PORT = o.port
    out = os.path.abspath(o.out)
    os.makedirs(out, exist_ok=True)
    g = play.launch(["--godot", "--embedded", "--scene", "res://src/main.tscn", "--state", "--nosave", "--size", o.size, "--port", str(o.port), "--drive_idle=600"])

    def state():
        return g.cmd(cmd="state")["state"]

    def call(m, *args):
        return g.cmd(cmd="call", method=m, args=list(args)).get("result")

    def tap(k, after=4):
        g.key(k, True)
        g.step(3)
        g.key(k, False)
        g.step(after)

    told = {}
    try:
        n = 0
        while state()["mode"] != "title" and n < 20000:
            g.step(20)
            n += 20
        names = [x for x in o.only.split(",") if x] or list(DO)
        call("go", "practice")
        if o.reach:
            call("test_settings", {"edges": "Always"})
        g.step(20)
        for name in names:
            asks, at, hand = DO[name]
            call("test_lesson", asks)
            call("test_place", *[float(v) for v in at])
            for i in range(30):
                g.step(4)
                if state()["asks"] != "":
                    break
            call("test_texts", True)
            g.step(1)
            said = [t[0] for t in (call("test_texts") or [])]
            stood = state()["asks"]
            call("test_place", *[float(v) for v in at])
            pics, f, words, learned = [], 0, set(), None
            tmp = os.path.join(out, "_" + name)
            os.makedirs(tmp, exist_ok=True)

            def go(k, until=None):
                nonlocal f, learned
                for _ in range(k):
                    if f % EVERY == 0:
                        p = os.path.join(tmp, "%04d.jpg" % f)
                        g.shot(p, 640)
                        pics.append(p)
                    g.step(1)
                    f += 1
                    s = state()
                    if learned is None and asks in s["known"]:
                        learned = round(f / 60.0, 2)
                    if until and until(s):
                        return
            for h in hand:
                if isinstance(h, int):
                    go(h)
                elif isinstance(h, tuple):
                    go(240, (lambda s: s["pos"][1] > h[1]) if h[0] == "y" else (lambda s: s["state"] == h[1]))
                else:
                    g.key(h[1:], h[0] == ">")
                if f > 560:
                    break
            for k in ("space", "l", "j", "k", "a", "d", "w", "s", "q", "e"):
                g.key(k, False)
            s = state()
            told[name] = {"asks": asks, "stood": stood, "said": said, "learned_s": learned, "state": s["state"], "falls": s["falls"], "pos": s["pos"], "frames": f}
            ims = [Image.open(p).convert("RGB") for p in pics]
            cols = 5
            w, h = 448, 252
            sh = Image.new("RGB", (cols * w, ((len(ims) + cols - 1) // cols) * h))
            for i, m in enumerate(ims):
                sh.paste(m.resize((w, h), Image.LANCZOS), ((i % cols) * w, (i // cols) * h))
            sh.save(os.path.join(out, name + ".jpg"), quality=84)
            print(name, "asked:", stood, "learned:", learned, "falls", s["falls"], s["state"], [round(x, 1) for x in s["pos"]], flush=True)
            if s["state"] == "bail":
                g.step(150)
    finally:
        old = {}
        j = os.path.join(out, "lessons.json")
        if os.path.exists(j):
            old = json.load(open(j))
        old.update(told)
        json.dump(old, open(j, "w"), indent=1)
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
