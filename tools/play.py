#!/usr/bin/env python3
"""Drive the running game: press its buttons, step it a few frames, look at the screen.

  play.py launch [--app PATH | --godot] [--port 7777] [--scene res://...] [--size 1280x720] [--state] [--embedded | --window]
  play.py how [--app PATH] [--embedded | --window]   the first words of that command, a line each (for other scripts)
  play.py do "hold space; step 24; release space; step 10; hold l; step 30; release l" [--strip out.jpg]
  play.py step N          advance N frames (60 = one second)
  play.py shot out.png [width]
  play.py strip out.jpg N EVERY COLS WIDTH     step N frames, one picture every EVERY frames
  play.py state | save replay.json | quit

In a "do" script the steps are separated by ';':
  hold KEY, release KEY, tap KEY [frames], step N, shot FILE [width], strip FILE N EVERY COLS WIDTH
Keys: w a s d (or up down left right), space, j, k, l, q, e, shift, enter, esc, r, v

--embedded: drawn without a window, so also with nobody logged in at the screen (tools/film/EMBEDDED.md). Where no window can be opened
(`launchctl managername` is not Aqua) that is done by itself; --window keeps it from that.
"""
import json
import os
import socket
import subprocess
import sys
import time

PORT = int(os.environ.get("PLAY_PORT", "7777"))


class Game:
    def __init__(self, port=PORT, wait=40):
        t0 = time.time()
        while True:
            try:
                self.s = socket.create_connection(("127.0.0.1", port), timeout=5)
                break
            except OSError:
                if time.time() - t0 > wait:
                    raise
                time.sleep(0.2)
        self.s.settimeout(600)
        self.f = self.s.makefile("r")

    def cmd(self, **kw):
        self.s.sendall((json.dumps(kw) + "\n").encode())
        line = self.f.readline()
        if not line:
            raise SystemExit("the game closed the connection")
        r = json.loads(line)
        if not r.get("ok"):
            print("error:", r.get("error"), file=sys.stderr)
        return r

    def key(self, k, down):
        return self.cmd(cmd="key", k=k, down=down)

    def step(self, n):
        return self.cmd(cmd="step", n=n)

    def shot(self, path, w=0):
        return self.cmd(cmd="shot", path=os.path.abspath(path), w=w)

    def strip(self, path, n, every, cols, w):
        return self.cmd(cmd="strip", path=os.path.abspath(path), n=n, every=every, cols=cols, w=w)

    def run(self, script):
        out = None
        for part in script.replace("\n", ";").split(";"):
            p = part.split()
            if not p:
                continue
            a = p[0].lower()
            if a == "hold":
                for k in p[1:]:
                    self.key(k, True)
            elif a == "release":
                for k in p[1:]:
                    self.key(k, False)
            elif a == "tap":
                n = int(p[2]) if len(p) > 2 else 3
                self.key(p[1], True)
                self.step(n)
                self.key(p[1], False)
            elif a == "step":
                out = self.step(int(p[1]))
            elif a == "shot":
                out = self.shot(p[1], int(p[2]) if len(p) > 2 else 0)
            elif a == "strip":
                out = self.strip(p[1], int(p[2]), int(p[3]), int(p[4]), int(p[5]))
            else:
                raise SystemExit("unknown step: " + part)
        return out


# godot without a window, on the GPU: its embedded display needs a debugger to be there (-d), and that must not stop at errors. Nobody is there
# to hear it: no sound out of the speakers (a film has its sound all the same: that is taken from the mix).
EMBEDDED = ["--embedded", "-d", "--ignore-error-breaks", "--audio-driver", "Dummy"]
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def desktop():
    """Can windows be opened from here? (Not with nobody logged in at the screen.)"""
    try:
        return subprocess.run(["launchctl", "managername"], capture_output=True, text=True, timeout=20).stdout.strip() in ("Aqua", "")
    except (OSError, subprocess.TimeoutExpired):
        return True


def program(app, how):
    """The game's program, as the first words of a command, and whether it draws without a window.
    app: an exported one, or nothing (this folder's game, or the copy in PLAY_GAME: work on the files does not disturb what is being
    filmed, tools/snap.sh); how: "--embedded", "--window", or "" for a window wherever there can be one."""
    note = ""
    if how == "" and not desktop():
        how = "--embedded"
        note = "no window can be opened from here: drawn without one (--embedded)"
    if app:
        exe = app
        if app.endswith(".app"):
            d = os.path.join(app, "Contents", "MacOS")
            exe = os.path.join(d, os.listdir(d)[0])
        cmd = [exe]
        if how == "--embedded":
            # "Embedded mode is not supported in release builds."
            d = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(exe))), "Resources")
            packs = sorted(f for f in (os.listdir(d) if os.path.isdir(d) else []) if f.endswith(".pck"))
            if not packs:
                raise SystemExit("play: an exported app cannot be drawn without a window, and there is no pack of it in " + d)
            cmd = ["godot", "--main-pack", os.path.join(d, packs[0])]
            note = (note or "drawn without a window") + "; an exported app refuses that, so " + packs[0] + " is played by this Mac's Godot"
    else:
        cmd = ["godot", "--path", os.environ.get("PLAY_GAME", os.path.join(ROOT, "game"))]
    if how == "--embedded":
        cmd += EMBEDDED
    if note:
        print("play: " + note, file=sys.stderr)
    return cmd, how == "--embedded"


def command(args):
    """What is started for `launch` with these arguments: {cmd, port, embedded}."""
    port = PORT
    size = "1280x720"
    scene = None
    app = None
    how = ""
    extra = []
    i = 0
    while i < len(args):
        a = args[i]
        if a == "--port":
            port = int(args[i + 1]); i += 1
        elif a == "--size":
            size = args[i + 1]; i += 1
        elif a == "--scene":
            scene = args[i + 1]; i += 1
        elif a == "--app":
            app = args[i + 1]; i += 1
        elif a == "--godot":
            app = None
        elif a in ("--embedded", "--window"):
            how = a
        else:
            extra.append(a)
        i += 1
    cmd, embedded = program(app, how)
    cmd += ["--resolution", size, "--fixed-fps", "60"]
    if scene:
        cmd.append(scene)
    cmd += ["--", "--drive=%d" % port] + extra
    return {"cmd": cmd, "port": port, "embedded": embedded}


def taken(port):
    """Does a game listen there already?"""
    with socket.socket() as s:
        s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        try:
            s.bind(("127.0.0.1", port))
        except OSError:
            return True
    return False


def launch(args):
    c = command(args)
    # (one that has just been told to quit needs a moment)
    t0 = time.time()
    while taken(c["port"]):
        if time.time() - t0 > 8.0:
            raise SystemExit("play: port %d is taken by another game: choose another (--port, PLAY_PORT)" % c["port"])
        time.sleep(0.5)
    logp = os.path.join(ROOT, "work", "drive_%d.log" % c["port"])
    os.makedirs(os.path.dirname(logp), exist_ok=True)
    # (at most two draw at one time, see tools/gpu.py; the turn goes back when the game is gone. A player's window, --window, waits for nobody)
    turn = None
    if "--window" not in args:
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        import gpu
        turn = gpu.take("port %d: %s" % (c["port"], " ".join(c["cmd"])[-80:]), float(os.environ.get("GPU_WAIT", "1800")))
        if turn is None:
            raise SystemExit("play: no turn on the graphics card (%s); nothing was started" % "; ".join(gpu.who()))
    p = subprocess.Popen(c["cmd"], stdin=subprocess.DEVNULL, stdout=open(logp, "w"), stderr=subprocess.STDOUT, start_new_session=True)
    if turn:
        turn.owner(p.pid)
    t0 = time.time()
    while True:
        try:
            g = Game(c["port"], wait=1)
            break
        except OSError:
            if p.poll() is not None:
                raise SystemExit("play: it left by itself with %d, see %s" % (p.returncode, logp))
            if time.time() - t0 > 180:
                raise
    g.proc = p
    print("running on port", c["port"], "log", logp)
    return g


def main():
    a = sys.argv[1:]
    if not a:
        print(__doc__)
        return
    c = a[0]
    if c == "launch":
        launch(a[1:])
        return
    if c == "how":
        how = [x for x in a[1:] if x in ("--embedded", "--window")]
        print("\n".join(program(a[a.index("--app") + 1] if "--app" in a else None, how[0] if how else "")[0]))
        return
    g = Game()
    if c == "do":
        r = g.run(a[1])
        if "--strip" in a:
            print("use a strip step inside the script")
        print(json.dumps(r))
    elif c == "step":
        print(json.dumps(g.step(int(a[1]))))
    elif c == "shot":
        print(json.dumps(g.shot(a[1], int(a[2]) if len(a) > 2 else 0)))
    elif c == "strip":
        print(json.dumps(g.strip(a[1], *[int(x) for x in a[2:6]])))
    elif c == "state":
        print(json.dumps(g.cmd(cmd="state"), indent=1))
    elif c == "call":
        print(json.dumps(g.cmd(cmd="call", method=a[1], args=json.loads(a[2]) if len(a) > 2 else [])))
    elif c == "save":
        print(json.dumps(g.cmd(cmd="save", path=os.path.abspath(a[1]))))
    elif c == "quit":
        print(json.dumps(g.cmd(cmd="quit")))


if __name__ == "__main__":
    main()
