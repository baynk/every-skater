#!/usr/bin/env python3
"""At most one program of this run gives the graphics card work at one time (two until Nov 27 13:17); the others wait their turn.

  tools/gpu.py run [--what "words"] [--wait SECONDS] -- CMD ...      waits for a turn, runs CMD, gives the turn back; ends with CMD's code
  tools/gpu.py who                                                   who has a turn, since when

In Python:  import gpu; s = gpu.take("what"); s.owner(pid)           a turn that is given back when process pid is gone (tools/play.py)
            s.give()                                                 ... or here

Why: on Nov 26 2026 the window server of this Mac died of one program that gave the card ten thousand passes in one picture; an hour later
five games drawing at once (load 92) made one of them wait for a fence that did not come. On Nov 27 2026, with two drawing on the MacBook, the
window server there died as well and took the Mac with it (NOTES.md, "The panic"). A turn is a file in work/gpu with the process
that has it; a turn whose process is gone is free. --wait 0 (default 1800): then it ends with 75 and one line, and nothing was started.
"""
import json
import os
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from procs import holds, used

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIR = os.environ.get("GPU_TURNS", os.path.join(ROOT, "work", "gpu"))
# one that works at one time; one that hangs or waits for commands (no second of the processor in IDLE seconds) does not count (Nov 27 05:06: two that did nothing held both)
TURNS = int(os.environ.get("GPU_N", "1"))
IDLE = float(os.environ.get("GPU_IDLE", "90"))
FILES = TURNS + 4


_seen = {}


def works(pid):
    """Has it used the processor lately? (as long as we have not looked for IDLE seconds: yes)"""
    now, u = time.time(), used(pid)
    at = _seen.get(pid)
    if at is None or u - at[1] >= min(1.0, IDLE * 0.1):
        _seen[pid] = (now, u)
        return True
    return now - at[0] < IDLE


class Turn:
    def __init__(self, path, what):
        self.path, self.what = path, what

    def owner(self, pid):
        tmp = self.path + ".%d" % os.getpid()
        with open(tmp, "w") as f:
            json.dump({"pid": pid, "what": self.what, "since": time.strftime("%H:%M:%S")}, f)
        os.replace(tmp, self.path)

    def give(self):
        try:
            os.remove(self.path)
        except FileNotFoundError:
            pass


def _read(path):
    try:
        with open(path) as f:
            return json.load(f)
    except (FileNotFoundError, ValueError):
        return None


def _try(i, what):
    """Turn i, if it is free. A file that was only just made is somebody's who has not written in it yet."""
    path = os.path.join(DIR, "turn%d.json" % i)
    r = _read(path)
    if os.path.exists(path):
        if r is None:
            try:
                if time.time() - os.path.getmtime(path) < 20:
                    return None
            except FileNotFoundError:
                return None
        elif holds(r["pid"], path):
            return None
        # nobody's any more: whoever can move it away first has it
        gone = path + ".gone%d" % os.getpid()
        try:
            os.rename(path, gone)
        except FileNotFoundError:
            return None
        os.remove(gone)
    try:
        os.close(os.open(path, os.O_CREAT | os.O_EXCL | os.O_WRONLY))
    except FileExistsError:
        return None
    t = Turn(path, what)
    t.owner(os.getpid())
    return t


def _holds(k):
    path = os.path.join(DIR, "turn%d.json" % k)
    r = _read(path)
    return bool(r and holds(r["pid"], path) and works(r["pid"]))


def take(what="", wait=1800.0, every=2.0):
    """Waits for a turn; None when there was none in that time."""
    os.makedirs(DIR, exist_ok=True)
    end = time.time() + wait
    told = False
    while True:
        n = 0
        for i in range(FILES):
            n += 1 if _holds(i) else 0
        for i in range(FILES) if n < TURNS else []:
            t = _try(i, what)
            if t:
                # (two who looked at the same moment: whoever is one too many gives it back)
                if sum(1 for k in range(FILES) if k != i and _holds(k)) < TURNS:
                    return t
                t.give()
                break
        if time.time() >= end:
            return None
        if not told:
            print("gpu: waiting for a turn (%s)" % "; ".join(who()), file=sys.stderr)
            told = True
        time.sleep(every)


def who():
    out = []
    for i in range(FILES):
        path = os.path.join(DIR, "turn%d.json" % i)
        r = _read(path)
        if r and holds(r["pid"], path):
            out.append("%s since %s: %s" % (r["pid"], r["since"], r["what"]))
    return out


def main(a):
    if a[:1] == ["who"]:
        print("\n".join(who()) or "nobody")
        return 0
    if a[:1] != ["run"] or "--" not in a:
        print(__doc__)
        return 2
    k = a.index("--")
    opts, cmd = a[1:k], a[k + 1:]
    what, wait = " ".join(cmd)[:90], 1800.0
    for i in range(0, len(opts) - 1, 2):
        if opts[i] == "--what":
            what = opts[i + 1]
        elif opts[i] == "--wait":
            wait = float(opts[i + 1])
    t = take(what, wait)
    if t is None:
        print("gpu: no turn in %.0f s (%s); nothing was started" % (wait, "; ".join(who())), file=sys.stderr)
        return 75
    try:
        p = subprocess.Popen(cmd)
        t.owner(p.pid)
        return p.wait()
    finally:
        t.give()


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
