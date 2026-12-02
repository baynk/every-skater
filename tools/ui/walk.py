"""A walk through every page and every state of the game, in pictures, as somebody sees it who opens it: with the keyboard, and the same pages
with a gamepad in the hands.

  .venv/bin/python tools/ui/walk.py COPY OUT [--size 1280x720] [--port 7931] [--only title,card,...] [--tag x]

COPY: a frozen copy of the game (work/snap/NAME); OUT: where the pictures go (OUT/01_title.jpg ...), with OUT/words.json: all that is written in
each, and where. Says what is cut off at the edge of the picture and what lies on something else. Drawn without a window (tools/play.py); it
takes one of the two turns on the graphics card and ends with quit.
"""
import argparse
import json
import os
import signal
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
EDGE = 6.0          # a picture's pixel of 1080 that writing keeps from its edge
LAP = 5.0           # so far two pieces of writing may go into each other's boxes (which have air above and below)
LONG = "Switch Frontside 360 Kickflip Melon to Switch Backside Crooked Grind"
ALL = {k: True for k in ("pop", "flip", "lock", "manual", "kerb", "link", "grab", "pump", "stall", "spin", "turn", "wall")}


class Walk:
    def __init__(self, g, out, tag, width):
        self.g, self.out, self.tag, self.width = g, out, tag, width
        self.n = 0
        self.words = {}
        self.faults = []
        self.pad = False

    # ---- hands
    def step(self, n=2):
        while n > 0:
            if self.pad:
                self.g.cmd(cmd="call", method="test_pad", args=[True])
            self.g.step(min(n, 6 if self.pad else n))
            n -= 6 if self.pad else n

    def call(self, m, *a):
        return self.g.cmd(cmd="call", method=m, args=list(a)).get("result")

    def state(self):
        return self.g.cmd(cmd="state")["state"]

    def tap(self, k, after=4):
        self.g.key(k, True)
        self.g.step(3)
        self.g.key(k, False)
        if self.pad:
            self.call("test_pad", True)
        self.step(after)

    def use(self, pad):
        self.pad = pad
        self.call("test_pad", pad)
        self.step(4)

    def choose(self, id_, enter=True, after=24):
        for _ in range(30):
            if self.state()["item"] == id_:
                break
            self.tap("s", 2)
        if self.state()["item"] != id_:
            self.faults.append("no such line here: %s on %s" % (id_, self.state()["page"]))
            return False
        self.step(8)
        if enter:
            self.tap("enter", after)
        return True

    def until(self, f, most=3000, by=10):
        n = 0
        while n < most:
            s = self.state()
            if f(s):
                return s
            self.g.step(by)
            n += by
        self.faults.append("it did not come to that")
        return self.state()

    # ---- looking
    def shot(self, name, check=True):
        self.n += 1
        name = "%02d_%s%s" % (self.n, name, "_pad" if self.pad else "")
        p = os.path.join(self.out, name + (".jpg" if not self.tag else "_%s.jpg" % self.tag))
        self.g.shot(p, self.width)
        if not check:
            return
        self.call("test_texts", True)
        self.g.step(2)
        if self.pad:
            self.call("test_pad", True)
        w = [x for x in (self.call("test_texts") or []) if x[5] > 0.3 and str(x[0]).strip()]
        size = self.call("test_size") or [1920.0, 1080.0]
        self.words[name] = w
        for x in w:
            if x[1] < EDGE or x[2] < EDGE - 4 or x[1] + x[3] > size[0] - EDGE or x[2] + x[4] > size[1] - EDGE + 4:
                self.faults.append("%s: '%s' at the edge: %s" % (name, x[0], [round(v) for v in x[1:5]]))
        for i in range(len(w)):
            for j in range(i + 1, len(w)):
                a, b = w[i], w[j]
                # (the same piece, drawn twice meanwhile: a number that counts up, a clock that beats)
                if min(abs(a[1] - b[1]), abs(a[1] + a[3] - b[1] - b[3])) < 8 and abs(a[2] - b[2]) < 14 and abs(a[4] - b[4]) < 14:
                    continue
                # (boxes are as high as the type is set: a third of that is air)
                dx = min(a[1] + a[3], b[1] + b[3]) - max(a[1], b[1])
                dy = min(a[2] + a[4] * 0.78, b[2] + b[4] * 0.78) - max(a[2] + a[4] * 0.12, b[2] + b[4] * 0.12)
                if dx > LAP and dy > LAP:
                    self.faults.append("%s: '%s' on '%s' by %.0f x %.0f" % (name, a[0], b[0], dx, dy))

    # ---- the walk
    def title(self):
        self.until(lambda s: s["mode"] == "title", 12000, 20)
        self.step(60)
        self.shot("title_new")
        self.step(240)
        self.shot("title_later")
        self.call("test_scores", {"best": 231747, "best_line": 98120, "runs": 3, "goals": {}, "gaps": {"Headwall Drop": 1}, "spots": {str(k): 1 for k in range(1, 60)}, "zones": {"plaza": 45210, "basin": 98120}})
        self.choose("practice", False)
        self.shot("title_second_line")
        # (where a run begins: the place is seen from there)
        self.choose("run", False)
        for k in range(3):
            self.tap("d", 30)
            self.shot("title_start_%d" % (k + 1))
        self.use(True)
        self.shot("title_start")
        self.use(False)
        # (as somebody comes back to it)
        self.choose("credits")
        self.tap("esc", 30)
        self.shot("title_with_best")

    def card(self):
        for pad in (False, True):
            self.use(pad)
            self.choose("controls")
            self.step(20)
            self.shot("controls")
            self.tap("esc", 20)
        self.use(False)

    def settings(self):
        for pad in (False, True):
            self.use(pad)
            self.choose("settings")
            self.shot("settings")
            if not pad:
                last = ""
                for _ in range(20):
                    self.tap("s", 6)
                    it = self.state()["item"]
                    if it == last:
                        break
                    last = it
                    if it in ("camera", "lens", "lessons", "clear"):
                        self.shot("settings_" + it)
                self.choose("clear")
                self.shot("settings_clear_asked")
            self.choose("keys")
            self.shot("keys")
            self.tap("enter", 10)
            self.shot("keys_waiting")
            self.tap("esc", 12)
            if self.state()["page"] == "keys":
                self.tap("esc", 20)
            if self.state()["page"] == "settings":
                self.choose("done")
            self.step(12)
        self.use(False)

    def place(self):
        for pad in (False, True):
            self.use(pad)
            self.choose("place")
            self.step(50)
            self.shot("place_all")
            for k in range(7 if not pad else 2):
                self.tap("s", 60)
                self.shot("place_%d" % (k + 1))
                if k in (0, 2) and not pad:
                    self.tap("d", 12)
                    self.shot("place_%d_goal" % (k + 1))
                    for _ in range(6):
                        self.tap("s", 4)
                    self.step(8)
                    self.shot("place_%d_gap" % (k + 1))
                    for _ in range(7):
                        self.tap("s", 4)
                    self.step(8)
                    self.shot("place_%d_spot" % (k + 1))
                    self.tap("esc", 10)
            self.tap("esc", 24)
        self.use(False)

    def lines(self):
        self.choose("place")
        self.step(40)
        # (up from the first is the last)
        self.tap("w", 60)
        self.shot("lines")
        self.tap("d", 60)
        for k in range(3):
            self.shot("lines_%d" % (k + 1))
            for _ in range(7):
                self.tap("s", 4)
            self.step(60)
        # a start, from the title
        self.tap("esc", 10)
        self.tap("s", 20)
        self.tap("s", 60)
        self.tap("d", 10)
        for _ in range(40):
            self.tap("s", 2)
            if not self.call("test_row") or self.call("test_row") == "start":
                break
        self.step(30)
        self.shot("plan_a_start")
        self.tap("esc", 10)
        self.tap("esc", 24)

    def sources(self):
        self.choose("credits")
        self.shot("sources_top")
        for k in range(2):
            self.g.key("s", True)
            self.g.step(220)
            self.g.key("s", False)
            self.step(6)
            self.shot("sources_%d" % (k + 1))
        self.g.key("s", True)
        self.g.step(900)
        self.g.key("s", False)
        self.step(6)
        self.shot("sources_end")
        self.tap("esc", 20)

    def run(self):
        self.call("test_scores", {"runs": 0})
        self.choose("run")
        self.step(20)
        self.shot("card_before_run")
        self.use(True)
        self.shot("card_before_run")
        self.use(False)
        self.tap("h", 10)
        self.shot("card_before_run_whole")
        self.tap("h", 10)
        self.tap("enter", 30)
        self.shot("run_first_lesson")
        self.g.key("space", True)
        self.g.step(26)
        self.g.key("space", False)
        self.step(40)
        self.shot("run_first_trick")
        self.step(60)
        self.shot("run_next_lesson")
        self.use(True)
        self.shot("run_next_lesson")
        self.use(False)
        # a line of many places
        for g_, t in ((3, "5050"), (1, "5050"), (2, "5050"), (6, "5050"), (5, "5050")):
            self.call("test_grind", g_)
            self.step(16)
        self.call("test_feed", {"k": "gap", "name": "Headwall Drop", "first": True})
        self.call("test_feed", {"k": "trick", "name": LONG, "pts": 1834, "again": True, "factor": 0.5, "q": 1.0, "tight": False, "why": "3rd Crooked Grind"})
        self.call("test_feed", {"k": "tell", "text": "Too far from the ledge"})
        self.step(24)
        self.shot("run_line")
        self.call("test_goal", 3)
        self.step(130)
        self.shot("run_goal")
        self.call("test_bank")
        self.step(24)
        self.shot("run_banked")
        self.step(150)
        self.call("test_bank")
        for g_ in (3, 1, 2):
            self.call("test_grind", g_)
            self.step(16)
        self.call("test_bail")
        self.step(40)
        self.shot("run_fell")
        self.until(lambda s: s["state"] != "bail", 900)
        self.step(40)
        self.shot("run_up_again")
        self.tap("esc", 30)
        self.shot("pause")
        self.use(True)
        self.shot("pause")
        self.use(False)
        self.choose("last", True, 60)
        self.shot("last_20")
        self.step(300)
        self.tap("space", 20)
        self.shot("last_20_paused")
        self.tap("v", 20)
        self.tap("v", 30)
        self.shot("last_20_round")
        self.use(True)
        self.step(10)
        self.shot("last_20")
        self.use(False)
        self.tap("esc", 30)
        self.choose("controls")
        self.step(10)
        self.shot("controls_from_pause")
        self.tap("esc", 20)
        self.choose("place")
        self.step(60)
        self.shot("place_from_pause")
        self.tap("esc", 20)
        self.choose("settings")
        self.shot("settings_from_pause")
        self.choose("done")
        self.choose("resume", True, 20)
        self.call("test_clock", 9.5)
        self.step(30)
        self.shot("run_last_ten")
        self.until(lambda s: s["mode"] == "result", 2400)
        self.step(150)
        self.shot("result")
        self.use(True)
        self.shot("result")
        self.use(False)
        self.choose("watch", True, 90)
        self.shot("watch_line")
        self.step(200)
        self.tap("enter", 10)
        self.tap("s", 4)
        self.tap("enter", 30)
        self.shot("watch_line_half")
        self.tap("f", 20)
        self.shot("watch_line_kept")
        self.tap("esc", 40)
        self.shot("result_kept")
        if self.choose("lost", True, 90):
            self.shot("watch_lost")
            self.tap("esc", 40)
        self.choose("run", False)
        self.tap("d", 20)
        self.shot("result_another_start")
        self.choose("title", True, 40)
        self.shot("title_with_kept")
        if self.choose("kept", True, 30):
            self.shot("kept")
            self.tap("enter", 90)
            self.shot("kept_watched")
            self.tap("esc", 30)
            self.tap("f", 20)
            self.shot("kept_asked")
            self.tap("f", 20)
            self.shot("kept_none")
            self.tap("esc", 30)
        # (the second time there is no card)
        self.choose("run", True, 40)
        self.shot("run_again_at_once")
        self.tap("esc", 30)
        self.choose("title", True, 40)

    def practice(self):
        self.call("test_scores", {"runs": 3, "known": ALL})
        self.choose("practice", True, 40)
        self.shot("practice")
        self.use(True)
        self.shot("practice")
        self.use(False)
        self.tap("f", 20)
        self.shot("practice_marker")
        self.g.key("space", True)
        self.g.step(24)
        self.shot("practice_crouch")
        self.g.key("space", False)
        self.g.step(16)
        self.shot("practice_air")
        self.step(60)
        self.tap("r", 30)
        self.shot("practice_back")
        self.call("test_bail")
        self.step(50)
        self.shot("practice_fell")
        self.until(lambda s: s["state"] != "bail", 900)
        self.step(30)
        self.tap("esc", 30)
        self.shot("practice_pause")
        self.choose("place")
        self.step(40)
        for _ in range(2):
            self.tap("s", 40)
        self.tap("d", 10)
        for _ in range(40):
            self.tap("s", 2)
            if not self.call("test_row") or self.call("test_row") == "start":
                break
        self.step(10)
        self.shot("practice_choose_start")
        self.tap("enter", 60)
        self.shot("practice_started_there")
        self.tap("esc", 30)
        self.choose("title", True, 40)


ORDER = ["title", "card", "settings", "place", "lines", "sources", "run", "practice"]


def main():
    a = argparse.ArgumentParser()
    a.add_argument("copy")
    a.add_argument("out")
    a.add_argument("--size", default="1280x720")
    a.add_argument("--port", type=int, default=7931)
    a.add_argument("--only", default="")
    a.add_argument("--tag", default="")
    a.add_argument("--width", type=int, default=0, help="the pictures this wide")
    o = a.parse_args()
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(1))
    os.environ["PLAY_GAME"] = os.path.abspath(o.copy)
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    import play
    play.PORT = o.port
    out = os.path.abspath(o.out)
    os.makedirs(out, exist_ok=True)
    # (never a window on somebody's screen)
    g = play.launch(["--godot", "--embedded", "--scene", "res://src/main.tscn", "--state", "--size", o.size, "--port", str(o.port), "--drive_idle=900"])
    w = Walk(g, out, o.tag, o.width)
    try:
        w.until(lambda s: s["mode"] == "title", 20000, 20)
        only = o.only.split(",") if o.only else ORDER
        for what in ORDER:
            if what in only or what == "title" and not o.only:
                getattr(w, what)()
                print(what, "done:", w.n, "pictures", flush=True)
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
    json.dump(w.words, open(os.path.join(out, "words.json"), "w"), indent=1)
    print("%d pictures, %d faults" % (w.n, len(w.faults)))
    for f in w.faults:
        print("  " + f)


if __name__ == "__main__":
    main()
