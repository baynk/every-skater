#!/usr/bin/env python3
"""Ten whole runs (PROMPT.md, condition 5), played in the finished app the way a player plays them, and what came of it.

    python3 tools/heavy.py run -- python3 tools/director/ten_runs.py OUT RUN.json [RUN.json ...] (--app PATH.app | --game DIR)
        [--fps 120] [--drawn] [--each] [--port 7931] [--check-game DIR] [--cache DIR] [--secs 120]

What a "full run" is here, and what every one of them has to be:
  1  begun from the title through the menus (Two-minute run, the controls, the run; after that "Again" on the results) and played with a
     gamepad that the harness in the game holds (--menus keys: the menus with Enter, as somebody who lays the pad aside): the game reads it
     as it reads anybody's (InputEvents, Controls, the dead zone); or, when the file says "hands": "keys" (it was searched with hands on keys:
     find_runs --hands keys), with key events from the title to the end, and no pad is touched;
  2  two minutes of the game's own clock, over the horn to the results page, which comes by itself;
  3  what the game kept of it is the run that was meant, byte for byte, and pays the same;
  4  not one error in the game's log, and it leaves with 0;
  5  nobody fell, and nothing broke: the kept tape is played once more under the provers' guard (guard_tape.gd: through anything, in
     anything, no ground under him, under the lowest ground, off the map, under water, hanging, badly put down), and he was in the app where
     he was there, to the millimetre, ten times a second;
  6  the ten are on different lines: of any two, at most LIMITS of the obstacles of the shorter one are in both, in the same order, ...

--app     an exported app: its own program, --headless (nothing is drawn, everything else runs). With --drawn its pack is played by this Mac's
          Godot without a window (--embedded), drawn on the card, and pictures are kept.
          With --window it is its own program in a window of its own, its sound out of the speakers with --speakers only.
--game    a copy of the game instead.
--fps     120 (one tick a picture: any tape can be pressed) or 60 (two: only tapes that change every other tick).
--each    a game of its own for every run; otherwise all in one sitting, one after another.
The start of a run is chosen in the menus, with the stick, as a player does it (games from Nov 27 on); in one before, a run that does not begin at
Headworks is put to its start by the test (call _start): it says so.

A fresh profile's first run from Headworks begins half a metre beside the start, on purpose (NEWCOMER below, main.gd NEARER): the first run of a sitting is one from another
start when there is one, and otherwise a run of nothing is finished first; the report says which.

OUT/report.txt, OUT/report.json, OUT/<run>/ (kept tape, log, pictures), OUT/guard.jsonl. Ends with 1 when anything is not as it has to be.
"""
import argparse
import base64
import json
import os
import re
import subprocess
import sys
import time

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools"))
PARTS = ["pop", "flip", "grab", "lock", "turn_l", "turn_r", "push"]
KEYS = {"pop": "space", "flip": "j", "grab": "k", "lock": "l", "turn_l": "q", "turn_r": "e", "push": "shift"}       # (Controls.KEYS: the first of each)
WAYS = {("x", -1): "a", ("x", 1): "d", ("y", 1): "w", ("y", -1): "s"}
DEAD = 0.35                                     # Controls: a stick is nothing up to here, and stretched from there on
# (runs that are known to be different ways have 0.14-0.52, 0.08-0.26, 0-0.15, 0.13-0.31: rounds/02/director, Nov 26) of any two runs, at most: the obstacles of the shorter one that are in both; ... in the same order; tricks on obstacles that are in both
# (of the shorter one); two-metre squares of the shorter one's way that the other one rolls over as well
LIMITS = {"obstacles": 0.55, "order": 0.30, "tricks": 0.15, "way": 0.35}
OFF = 0.002                                     # m: so far from where he is in the guard's play


# ---- what is thought -------------------------------------------------------------------------------------------------

def order(runs, starts):
    """The runs as they are played in one sitting: the first one not from Headworks, when there is another (a profile that has never been on an edge begins a first run from
    there half a metre beside the start: main.gd, NEARER)."""
    if starts and starts[0] == "Headworks":
        for i, s in enumerate(starts):
            if s != "Headworks":
                return [runs[i]] + runs[:i] + runs[i + 1:]
    return list(runs)


NEWCOMER = ("A profile that has never finished a run and never been on an edge begins a first run from Headworks half a metre nearer to the Weighbridge, on purpose (main.gd NEARER: the first try needs no stick there). "
            "The run that was searched begins where everybody else does; so before it a run was finished in this sitting (%s).")


def needs_warm(start, first):
    """Has a run of nothing to be finished before this one?"""
    return first and start == "Headworks"


def first_hand(moves):
    """Where the stick is put to the side in the first picture (there it would choose another start on the page that is still open)."""
    return next((v for k, v in moves if k == "lx"), 0.0)


def stick(v):
    """A tape's byte as what a stick has to be at."""
    s = (v - 128) / 100.0
    return 0.0 if v == 128 else (1 if s > 0 else -1) * (DEAD + (1.0 - DEAD) * abs(s))


def presses(tape, per):
    """For every picture of `per` ticks what is moved before it, and how many ticks are not what the tape says."""
    out, lost, was = [], 0, (128, 128, 0)
    n = len(tape) // 3
    for k in range(0, n, per):
        now = tuple(tape[3 * k:3 * k + 3])
        put = []
        if now[0] != was[0]:
            put.append(["lx", stick(now[0])])
        if now[1] != was[1]:
            put.append(["ly", -stick(now[1]) if now[1] != 128 else 0.0])
        for b, part in enumerate(PARTS):
            if (now[2] ^ was[2]) >> b & 1:
                put.append([part, 1.0 if now[2] >> b & 1 else 0.0])
        out.append(put)
        was = now
        for j in range(k + 1, min(k + per, n)):
            lost += tuple(tape[3 * j:3 * j + 3]) != now
    return out, lost


def keys_of(tick):
    """The keys that are down for a tick of a tape that was pressed with keys."""
    out = []
    for axis, v in (("x", tick[0]), ("y", tick[1])):
        if v == 128:
            continue
        if v not in (28, 228):
            raise ValueError("a stick at %d is no key" % v)
        out.append(WAYS[(axis, 1 if v > 128 else -1)])
    return out + [KEYS[part] for b, part in enumerate(PARTS) if tick[2] >> b & 1]


def key_presses(tape, per):
    """As presses(), with keys: for every picture [(key, down)], what is let go first; and how many ticks are not what the tape says."""
    out, lost, was = [], 0, []
    n = len(tape) // 3
    for k in range(0, n, per):
        tick = tuple(tape[3 * k:3 * k + 3])
        now = keys_of(tick)
        out.append([(q, False) for q in was if q not in now] + [(q, True) for q in now if q not in was])
        was = now
        for j in range(k + 1, min(k + per, n)):
            lost += tuple(tape[3 * j:3 * j + 3]) != tick
    return out, lost


def key_counts(tape):
    """What hands on keys did: presses, the shortest, the most in a second, and how many of each key."""
    put, _ = key_presses(tape, 1)
    down, short, at, by = {}, 10 ** 9, [], {}
    for k, q in enumerate(put):
        for key, on in q:
            if on:
                down[key] = k
                at.append(k)
                by[key] = by.get(key, 0) + 1
            else:
                short = min(short, k - down.pop(key))
    most = max((sum(1 for b in at if a <= b < a + 120) for a in at), default=0)
    return {"presses": len(at), "shortest_ticks": short if at else 0, "most_in_a_second": most, "by_key": by}


def on_keys(d):
    """Was it searched with hands on keys? Then it is pressed with keys: the game makes something else of a key than of a stick (aim_help.gd, keys)."""
    return d.get("hands") == "keys"


def begun(app, game, how, speakers):
    """The first words of the command: how is headless or window (drawn without one: play.program)."""
    if how == "window":
        if not app:
            raise SystemExit("ten_runs: --window is for an exported app")
        d = os.path.join(app, "Contents", "MacOS")
        return [os.path.join(d, os.listdir(d)[0]), "--resolution", "1280x720", "--windowed"] + ([] if speakers else ["--audio-driver", "Dummy"])
    if app:
        d = os.path.join(app, "Contents", "MacOS")
        return [os.path.join(d, os.listdir(d)[0]), "--headless"]
    return ["godot", "--headless", "--path", game]


def sent(put, keyed):
    """What is moved before a picture, as commands."""
    if not put:
        return []
    return [{"cmd": "key", "k": k, "down": on} for k, on in put] if keyed else [{"cmd": "pad", "set": put}]


# What lies between a person's hands and the simulation since m50/m51 (aim_help.gd: the grind help, a late flick that is kept): it changes a run that was searched without it.
UP = -1.0                         # of the stick's ly: up the page (the tape's y is the other way round, see presses())
AIDS = {"on": "the game's own help between hands and simulation is as it comes", "nogrind": "Grind help is Off, as the options page can set it",
        "none": "Grind help is Off and the late flick too, which no player can do: for looking where a run that was pressed comes apart"}


def aids_off(which):
    """The calls of the game's own methods that switch off what that word says, [(method, args)]."""
    out = []
    if which in ("nogrind", "none"):
        out += [("set_indexed", ["settings:grindhelp", "Off"]), ("_pushes", [])]
    if which == "none":
        out.append(("set_indexed", ["session:late_flick", False]))
    return out


def started(extra):
    """The line of the report that says what the game was started with (nothing, if it was nothing)."""
    if not extra:
        return ""
    s = "(The game was started with: %s.)" % extra
    if "--turn=quick" in extra.split():
        s += " (Turning: Quick: the rates these runs were searched with. With Calm, the game's default since Dec 1, the same presses are other rides.)"
    return s


def to_press(d):
    """What is to be pressed: what a player pressed (a run that was searched with the help in between), or the tape itself."""
    return base64.b64decode(d.get("pressed") or d["tape"])


def needs_aids(d):
    return bool(d.get("pressed"))


def same_tape(kept, meant, per):
    """Is what the game kept what was meant, and after it nothing? A hand is moved between pictures only: a tape that ends within one holds its last hand to the end of it."""
    n = len(meant)
    if kept[:n] != meant:
        return False
    rest = [tuple(kept[i:i + 3]) for i in range(n, len(kept), 3)]
    held = -(n // 3) % per
    while held > 0 and rest and n and rest[0] == tuple(meant[n - 3:n]):
        rest.pop(0)
        held -= 1
    return all(h == (128, 128, 0) for h in rest)


def plain(name):
    for p in ("Fakie ", "Switch ", "Nollie ", "Frontside ", "Backside "):
        name = name.replace(p, "")
    if name.endswith(" to Fakie") and not name.startswith(("Rock", "Wallride")):
        name = name[:-len(" to Fakie")]
    return name.strip()


def in_order(a, b):
    """The longest row of things that is in both in the same order."""
    row = [0] * (len(b) + 1)
    for x in a:
        last = 0
        for j, y in enumerate(b, 1):
            keep = row[j]
            row[j] = last + 1 if x == y else max(row[j], row[j - 1])
            last = keep
    return row[-1]


def things(r):
    """The obstacles of a run in the order in which they are come to."""
    out = []
    for q in r["tricks"]:
        if q["what"] and q["full"] >= 15 and (not out or out[-1] != q["what"]):
            out.append(q["what"])
    return out


def differ(a, b):
    """How much of the shorter one the other one has as well (0: nothing, 1: all)."""
    def part(x, y):
        return round(len(x & y) / min(len(x), len(y)), 3) if x and y else 0.0
    ta, tb = things(a), things(b)
    tr = [{(plain(q["name"]), q["what"]) for q in r["tricks"] if q["what"] and q["full"] >= 15} for r in (a, b)]
    way = [{(int(p[1] // 2), int(p[3] // 2)) for p in r["path"]} for r in (a, b)]
    return {"obstacles": part(set(ta), set(tb)), "order": round(in_order(ta, tb) / min(len(ta), len(tb)), 3) if ta and tb else 0.0, "tricks": part(*tr), "way": part(*way)}


def said(text):
    """The errors and the warnings of a log."""
    e = [l.strip() for l in text.splitlines() if re.match(r"\s*([A-Z]+ )*ERROR:", l)]
    w = [l.strip() for l in text.splitlines() if re.match(r"\s*([A-Z]+ )*WARNING:", l)]
    return e, w


def wrong(r):
    """What is not as it has to be in a run."""
    bad = []
    for m in ("title", "howto", "run", "result"):
        if m not in r["reached"]:
            bad.append("did not come to: " + m)
    if not r["kept_same"]:
        bad.append("what the game kept is not what was pressed")
    if r["total"] != r["said"]:
        bad.append("pays %s, not %s" % (r["total"], r["said"]))
    if abs(r["seconds"] - r.get("meant_seconds", 120.0)) > 0.02:
        bad.append("the clock ran %.2f s" % r["seconds"])
    if r["errors"]:
        bad.append("%d errors, the first: %s" % (len(r["errors"]), r["errors"][0]))
    if r["code"] != 0:
        bad.append("left with %s" % r["code"])
    if r["falls"]:
        bad.append("%d falls" % r["falls"])
    if r.get("began_off", 0.0) > 0.3:
        bad.append("began %.2f m from its start" % r["began_off"])
    if r["off"] is None or r["off"] > OFF:
        bad.append("he was %s m away from where the tape puts him" % r["off"])
    g = r["guard"]
    if not g:
        bad.append("not looked at by the guard")
    else:
        if g["broke"]:
            bad.append("broke: " + "; ".join("%s at tick %s" % (e["check"], e.get("tick")) for e in g["broke"][:4]))
        if g["falls"]:
            bad.append("%d falls (guard)" % g["falls"])
        if not g["over"]:
            bad.append("not over (guard)")
        if g["total"] != r["said"]:
            bad.append("the guard's play pays %s" % g["total"])
    return bad


# ---- what is done ----------------------------------------------------------------------------------------------------

class Sitting:
    """One game that is played."""

    def __init__(self, a, name):
        import play
        self.a = a
        self.dir = os.path.join(a.out, name)
        os.makedirs(self.dir, exist_ok=True)
        self.tapes = os.path.join(self.dir, "kept")
        os.makedirs(self.tapes, exist_ok=True)
        self.logp = os.path.join(self.dir, "log.txt")
        turn, env = None, None
        if a.drawn or a.window:
            import gpu
        if a.window:
            sys.path.insert(0, os.path.join(ROOT, "tools", "build"))
            import app_env
            cmd, env = begun(a.app, a.game, "window", a.speakers), app_env.env_of(a.app)
        elif a.drawn:
            if a.game:
                os.environ["PLAY_GAME"] = a.game
            cmd, _ = play.program(a.app, "--embedded")
            cmd += ["--resolution", "1280x720"]
        else:
            cmd = begun(a.app, a.game, "headless", False)
        if a.drawn or a.window:
            turn = gpu.take("ten runs: " + name, 3600.0)
            if turn is None:
                raise SystemExit("ten_runs: no turn on the graphics card")
        cmd = ["timeout", "14000"] + cmd + ["--fixed-fps", str(a.fps), "--", "--drive=%d" % a.port, "--state", "--nosave=1"] + (["--windowed=1"] if a.window else []) + (a.extra.split() if a.extra else [])
        self.cmd = cmd
        self.log = open(self.logp, "w")
        self.p = subprocess.Popen(cmd, stdin=subprocess.DEVNULL, stdout=self.log, stderr=subprocess.STDOUT, start_new_session=True, env=env)
        if turn:
            turn.owner(self.p.pid)
        self.turn = turn
        t0 = time.time()
        while True:
            try:
                self.g = play.Game(a.port, wait=2)
                break
            except OSError:
                if self.p.poll() is not None:
                    raise SystemExit("ten_runs: the game left by itself with %s, see %s" % (self.p.returncode, self.logp))
                if time.time() - t0 > 300:
                    raise
        self.reached = []
        self.keyed = False                      # (this run is skated with keys, and nothing of it is done with a pad)
        self.until("title", 3000)
        self.step(40)
        for m, args in aids_off(a.aids):
            q = self.g.cmd(cmd="call", method=m, args=args)
            if not q.get("ok"):
                raise SystemExit("ten_runs: %s(%s) is refused: %s" % (m, args, q))

    def state(self):
        s = self.g.cmd(cmd="state").get("state", {})
        if not self.reached or self.reached[-1] != s.get("mode"):
            self.reached.append(s.get("mode"))
        return s

    def many(self, lines):
        """All of these at once, and how it is then (the game need not wait for each)."""
        lines = lines + [{"cmd": "state"}]
        self.g.s.sendall("".join(json.dumps(x) + "\n" for x in lines).encode())
        s = {}
        for x in lines:
            t = self.g.f.readline()
            if not t:
                raise SystemExit("ten_runs: the game closed the connection, see " + self.logp)
            q = json.loads(t)
            if not q.get("ok"):
                print("ten_runs:", q.get("error"), x, file=sys.stderr)
            s = q.get("state", s)
        if self.reached[-1] != s.get("mode"):
            self.reached.append(s.get("mode"))
        return s

    def step(self, n=1):
        self.g.cmd(cmd="step", n=n)

    def until(self, mode, most, each=2):
        for i in range(most):
            if self.state().get("mode") == mode:
                return True
            self.step(each)
        return False

    def accept(self):
        """A on the pad, down and up before the next picture (held, it would be POP in the run); or Enter, which is let go later."""
        if self.a.menus == "pad" and not self.keyed:
            self.g.cmd(cmd="pad", set=[["pop", 1.0], ["pop", 0.0]])
        else:
            self.g.key("enter", True)

    def choose(self, at, r):
        """The start of this run, on the page that is open (title or results), by the stick as a player does it: True when the run will begin there."""
        want = at.get("id", "start")
        self.to_the_run()
        if "item" not in self.state():                       # (a game before Nov 27: Headworks only)
            return want == "start"
        ids = [x.get("id") for x in self.g.cmd(cmd="call", method="starts", args=[]).get("result", [])]
        # (the place knows its starts by their names)
        want = at["name"] if at.get("name") in ids else want
        now = lambda: self.g.cmd(cmd="call", method="start_at", args=[]).get("result", {}).get("id")
        if want not in ids or now() not in ids:
            return want == now()
        n = (ids.index(want) - ids.index(now())) % len(ids)
        way = 1.0
        if n > len(ids) // 2:
            n, way = len(ids) - n, -1.0
        for i in range(n):
            self.nudge("right" if way > 0 else "left", "lx", way)
        r["chosen_by"] = "%d to the %s" % (n, "right" if way > 0 else "left")
        r["chosen"] = now()
        return now() == want

    def to_the_run(self):
        """The page of results may stand on another line: what was pressed after the horn has moved it there (the stick of a tape that is longer than the run). Up, as a player does, to "Again"."""
        for i in range(8):
            s = self.state()
            if s.get("mode") != "result" or s.get("item") in (None, "run"):
                return
            self.nudge("up", "ly", UP)

    def nudge(self, key, part, v):
        """One step on a page: the stick to a side and back, or that arrow."""
        on, off = ({"cmd": "key", "k": key, "down": True}, {"cmd": "key", "k": key, "down": False}) if self.keyed else ({"cmd": "pad", "set": [[part, v]]}, {"cmd": "pad", "set": [[part, 0.0]]})
        self.many([on, {"cmd": "step", "n": 3}, off, {"cmd": "step", "n": 3}])

    def tap(self, k):
        self.g.key(k, True)
        self.step(4)
        self.g.key(k, False)
        self.step(4)

    def into_the_first(self):
        """From the title to the controls (they are shown before the first run only)."""
        self.accept()
        self.step(2)
        self.g.key("enter", False)
        for i in range(60):
            if self.state().get("mode") in ("howto", "run"):
                break
            self.step(1)
        if self.state().get("mode") == "run":
            raise SystemExit("ten_runs: the first run began without its controls")
        self.step(30)

    def warm(self):
        """A first run in which nothing is done, to its results: what a player does who has skated here before (NEWCOMER)."""
        self.reached = ["title"]
        self.into_the_first()
        self.accept()
        self.step(20)
        self.g.key("enter", False)
        for i in range(120 + 20):
            if self.many([{"cmd": "step", "n": self.a.fps}]).get("mode") == "result":
                break
        if self.state().get("mode") != "result":
            raise SystemExit("ten_runs: the first run of nothing came to no results")
        self.step(60)

    def play(self, d, name, first):
        a = self.a
        self.reached = ["title"] if first else ["title", "howto"]
        tape = base64.b64decode(d["tape"])
        per = 120 // a.fps
        keyed = on_keys(d)
        put, lost = (key_presses if keyed else presses)(to_press(d), per)
        r = {"run": name, "said": int(d["total"]), "meant_seconds": float(d["seconds"]), "ticks": len(tape) // 3, "lost": lost, "fps": a.fps, "start": d["at"].get("name", d["at"].get("id", "?")), "put_there": False, "hands": "keys" if keyed else "pad"}
        if keyed:
            r["keys"] = key_counts(to_press(d))
        if lost:
            r["note"] = "%d ticks of it cannot be pressed at %d pictures a second" % (lost, a.fps)
        if needs_aids(d) and a.aids != "on":
            r["note"] = (r.get("note", "") + "; this run was searched with the help on, and it is off here").lstrip("; ")
        own = self.choose(d["at"], r)
        if put and not keyed and abs(first_hand(put[0])) > DEAD:
            r["note"] = (r.get("note", "") + "; the stick is moved in its first picture: on the page that is another start").lstrip("; ")
        if first:
            self.into_the_first()
        # the first hand is there when the page is left
        if own:
            self.accept()
            if put and put[0]:
                self.many(sent(put[0], keyed))
            self.step(1)
        else:
            self.accept()
            self.step(1)
            self.until("run", 60, 1)
            self.g.cmd(cmd="call", method="_start", args=[d["at"], float(d["seconds"])])
            r["put_there"] = True
            if put and put[0]:
                self.many(sent(put[0], keyed))
            self.step(1)
        s = self.state()
        clock0 = s.get("clock", 0.0)
        way = [[0.0] + s.get("pos", [0, 0, 0])]
        shots = []
        lines = []
        for i in range(1, len(put)):
            lines += sent(put[i], keyed)
            if i == 20:
                lines.append({"cmd": "key", "k": "enter", "down": False})
            lines.append({"cmd": "step", "n": 1})
            if (i * per) % 12 == 0 or i == len(put) - 1:
                s = self.many(lines)
                lines = []
                if (i * per) % 12 == 0:
                    way.append([round(i * per / 120.0, 3)] + s["pos"])
                if s["mode"] not in ("run", "result"):
                    break
            if (a.drawn or a.window) and (i * per) % 1200 == 0:
                p = os.path.join(self.dir, "%s_%03d.jpg" % (name, i * per // 120))
                self.g.shot(p, 640)
                shots.append(p)
        if keyed:
            self.many([{"cmd": "key", "k": k, "down": False} for k in list(WAYS.values()) + list(KEYS.values())])
        else:
            self.g.cmd(cmd="pad", set=[[q, 0.0] for q in ["lx", "ly"] + PARTS])
        s = self.state()
        r["falls"] = s.get("falls", -1)
        r["total_then"] = s.get("total", -1)
        r["clock_first"], r["clock_last"] = clock0, s.get("clock", -1.0)
        r["seconds"] = float(d["seconds"]) - max(s.get("clock", -1.0), 0.0)
        self.until("result", 1500, 1)
        self.step(60)
        r["total"] = self.state().get("total", -1)
        r["reached"] = list(self.reached)
        if a.drawn or a.window:
            p = os.path.join(self.dir, "%s_result.jpg" % name)
            self.g.shot(p, 960)
            shots.append(p)
        r["pictures"] = shots
        r["way"] = way
        # (by the game's own hand; --tapes leaves out a run that is as long to the tick as the one before)
        r["kept"] = os.path.join(self.tapes, name + ".json")
        self.g.cmd(cmd="call", method="save_tape", args=[r["kept"]])
        # (where he was in the first picture: at the start that was meant)
        r["began_off"] = round(max(abs(x - y) for x, y in zip(way[0][1:], d["at"]["pos"])), 3)
        r["kept_same"] = False
        if os.path.exists(r["kept"]):
            k = json.load(open(r["kept"]))
            b = base64.b64decode(k["tape"])
            r["kept_same"] = same_tape(b, tape, per) and max(abs(x - y) for x, y in zip(k["at"]["pos"] + k["at"]["dir"], d["at"]["pos"] + d["at"]["dir"])) < 1e-5 and float(k["seconds"]) == float(d["seconds"])
            if b[:len(tape)] != tape:
                r["first_difference"] = next((i // 3 for i in range(min(len(b), len(tape))) if b[i] != tape[i]), -1)
            r["kept_total"] = k["total"]
            r["downs"] = k.get("downs", [])
        return r

    def leave(self):
        self.log.flush()
        n = os.path.getsize(self.logp)
        try:
            self.g.cmd(cmd="quit")
        except SystemExit:
            pass
        try:
            code = self.p.wait(timeout=120)
        except subprocess.TimeoutExpired:
            code = "nothing (it did not leave within two minutes)"
        self.log.close()
        text = open(self.logp, errors="replace").read()
        e, w = said(text)
        e2, _ = said(text[n:])
        return code, e, w, len(e2)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("runs", nargs="+")
    ap.add_argument("--app", default="")
    ap.add_argument("--game", default="")
    ap.add_argument("--fps", type=int, default=120)
    ap.add_argument("--drawn", action="store_true")
    ap.add_argument("--window", action="store_true", help="the exported app's own program in a window of 1280x720 (somebody has to be logged in at the screen)")
    ap.add_argument("--speakers", action="store_true", help="with --window: its sound goes to the Mac's speakers as a player has it (without it the sound is made and goes nowhere)")
    ap.add_argument("--each", action="store_true")
    ap.add_argument("--port", type=int, default=7931)
    ap.add_argument("--menus", default="pad", choices=["pad", "keys"])
    ap.add_argument("--aids", default="on", choices=sorted(AIDS), help="; ".join("%s: %s" % kv for kv in sorted(AIDS.items())))
    ap.add_argument("--extra", default="", help="options for the game (tests: --extra=--stage=lot)")
    ap.add_argument("--check-game", default=os.path.join(ROOT, "game"))
    ap.add_argument("--cache", default=os.path.join(ROOT, "work", "director", "cache"))
    a = ap.parse_args()
    if bool(a.app) == bool(a.game):
        raise SystemExit("--app or --game")
    a.out = os.path.abspath(a.out)
    a.app = os.path.abspath(a.app) if a.app else ""
    a.game = os.path.abspath(a.game) if a.game else ""
    if os.path.exists(os.path.join(a.out, "report.json")):
        raise SystemExit("%s is there already: old results stay" % a.out)
    os.makedirs(a.out, exist_ok=True)
    t0 = time.time()
    if not a.each:
        a.runs = order(a.runs, [json.load(open(p))["at"].get("name", "") for p in a.runs])
    rows, sit = [], None
    names = []
    for p in a.runs:
        n = os.path.splitext(os.path.basename(p))[0]
        while n in names:
            n += "_"
        names.append(n)
    ends, warmed = {}, []
    for i, (p, n) in enumerate(zip(a.runs, names)):
        d = json.load(open(p))
        if sit is None:
            sit = Sitting(a, n if a.each else "sitting")
            first = True
        sit.keyed = on_keys(d)
        if needs_warm(d["at"].get("name", ""), first):
            sit.warm()
            first = False
            warmed.append(n)
        r = sit.play(d, n, first)
        first = False
        r["sitting"] = sit.dir
        r["nth"] = 1 if a.each else i + 1
        rows.append(r)
        print("%s: %s points (said %d), kept %s, %.2f s, %d falls (%.0f s)" % (n, r["total"], r["said"], "the same" if r["kept_same"] else "NOT THE SAME", r["seconds"], r["falls"], time.time() - t0), flush=True)
        if a.each or i + 1 == len(a.runs):
            ends[sit.dir] = sit.leave()
            sit = None
    for r in rows:
        r["code"], r["errors"], r["warnings"], r["errors_leaving"] = ends[r["sitting"]]
    # once more under the guard's eyes: the tapes the game kept, as far as they were meant to go
    guarded = []
    for r, p in zip(rows, a.runs):
        if not os.path.exists(r["kept"]):
            continue
        k = json.load(open(r["kept"]))
        k["tape"] = base64.b64encode(base64.b64decode(k["tape"])[:3 * r["ticks"]]).decode()
        k["total"] = r["said"]
        q = os.path.join(a.out, r["run"] + "_kept.json")
        json.dump(k, open(q, "w"))
        guarded.append(q)
    gp = os.path.join(a.out, "guard.jsonl")
    if guarded:
        subprocess.run(["timeout", "3600", "godot", "--headless", "--path", a.check_game, "-s", "res://tests/director/guard_tape.gd", "--", "--tapes", ",".join(guarded), "--out", gp, "--cache", a.cache],
                       stdout=open(os.path.join(a.out, "guard.txt"), "w"), stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL)
    guard = {}
    if os.path.exists(gp):
        for l in open(gp):
            g = json.loads(l)
            guard[g["tape"]] = g
    for r in rows:
        g = guard.get(r["run"] + "_kept.json")
        r["guard"] = g
        r["off"] = None
        if g:
            by = {round(q[0], 2): q[1:] for q in g["path"]}
            off = [max(abs(x - y) for x, y in zip(q[1:], by[round(q[0], 2)])) for q in r["way"] if round(q[0], 2) in by]
            # (a picture of two ticks is asked after its second one)
            r["off"] = round(max(off), 5) if off and r["fps"] == 120 else (0.0 if off else None)
            r["places"] = len(off)
        r["wrong"] = wrong(r)
    pairs = []
    for i in range(len(rows)):
        for j in range(i):
            if rows[i]["guard"] and rows[j]["guard"]:
                x = differ(rows[i]["guard"], rows[j]["guard"])
                x["runs"] = [rows[j]["run"], rows[i]["run"]]
                x["alike"] = [k for k in LIMITS if x[k] > LIMITS[k]]
                pairs.append(x)
    everything = sorted({q for r in rows if r["guard"] for q in things(r["guard"])})
    zones = sorted({z[0] for r in rows if r["guard"] for z in r["guard"]["zones"]})
    L = ["%d full runs in %s (%s), %d pictures a second, %s; %.0f s" % (len(rows), a.app or a.game, "in a window of its own, %s" % ("with sound" if a.speakers else "its sound going nowhere") if a.window else "drawn without a window" if a.drawn else "headless", a.fps, "a game for each" if a.each else "one sitting", time.time() - t0), ""]
    L.append("%-22s %-14s %8s %8s %5s %6s %5s %4s %5s %7s %6s  %s" % ("run", "start", "points", "said", "kept", "secs", "falls", "errs", "obst", "off m", "lowest", "what is wrong"))
    for r in rows:
        g = r["guard"] or {}
        L.append("%-22s %-14s %8s %8d %5s %6.2f %5d %4d %5s %7s %6s  %s" % (r["run"], r["start"] + (" *" if r["put_there"] else ""), r["total"], r["said"], "same" if r["kept_same"] else "NO", r["seconds"], r["falls"], len(r["errors"]), g.get("obstacles", "-"), r["off"], g.get("lowest", "-"), "; ".join(r["wrong"]) or "nothing"))
    for r in rows:
        if r.get("keys"):
            L.append("(%s is skated with key events, and its menus too: %d presses, the shortest %d ticks, at most %d in a second; %s.)" % (r["run"], r["keys"]["presses"], r["keys"]["shortest_ticks"], r["keys"]["most_in_a_second"], ", ".join("%s %d" % q for q in sorted(r["keys"]["by_key"].items()))))
    L.append("(Aids between hands and simulation: %s: %s.)" % (a.aids, AIDS[a.aids]))
    if started(a.extra):
        L.append(started(a.extra))
    if any(r["start"] == "Headworks" for r in rows):
        L.append("(" + NEWCOMER % ("before %s one in which nothing was done" % ", ".join(warmed) if warmed else "another one of these") + ")")
    if any(r["put_there"] for r in rows):
        L.append("(* put to that start by the test: the menus of this game begin a two-minute run at Headworks only)")
    L.append("")
    if pairs:
        L.append("alike (of the shorter one; limits %s):" % ", ".join("%s %.2f" % k for k in LIMITS.items()))
        for k in LIMITS:
            top = max(pairs, key=lambda x: x[k])
            L.append("   %-10s middle %.2f, most %.2f (%s)" % (k, sorted(x[k] for x in pairs)[len(pairs) // 2], top[k], " and ".join(top["runs"])))
        for x in pairs:
            if x["alike"]:
                L.append("   TOO MUCH ALIKE: %s: %s" % (" and ".join(x["runs"]), ", ".join("%s %.2f" % (k, x[k]) for k in x["alike"])))
    L.append("together: %d obstacles and gaps, districts %s" % (len(everything), ", ".join(zones)))
    seen = {}
    for c, e, w, n in ends.values():
        for x in w:
            seen[x] = seen.get(x, 0) + 1
    L.append("warnings: %s" % (", ".join("%d x %s" % (v, k[:110]) for k, v in seen.items()) or "none"))
    good = [r for r in rows if not r["wrong"]]
    alike = [x for x in pairs if x["alike"]]
    L.append("")
    L.append("VERDICT: %d of %d as they have to be; %s" % (len(good), len(rows), "every two on different lines" if not alike else "%d pairs too much alike" % len(alike)))
    for r in rows:
        r.pop("way", None)
        if r["guard"]:
            r["guard"] = {k: r["guard"][k] for k in ("broke", "counts", "ticks", "zones", "lowest", "falls", "stumbles", "total", "over", "over_at", "end", "obstacles", "idle_most", "poor")}
    json.dump({"rows": rows, "pairs": pairs, "everything": everything, "limits": LIMITS}, open(os.path.join(a.out, "report.json"), "w"), indent=1)
    open(os.path.join(a.out, "report.txt"), "w").write("\n".join(L) + "\n")
    print("\n".join(L))
    return 0 if len(good) == len(rows) and not alike else 1


if __name__ == "__main__":
    sys.exit(main())
