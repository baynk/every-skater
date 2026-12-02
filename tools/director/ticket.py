#!/usr/bin/env python3
"""The director's one ticket in the gate's short lane, used to its end: what is to be done lies in a folder, a file each, and every ticket does as many of
them, in the order of their names, as fit into its 145 seconds.

  ticket.py add DIR NAME EST "CMD"     puts a task there (EST: seconds it wants at least; {left} in CMD: what is left of the ticket, less 14)
  ticket.py loop DIR [long]            one ticket after another through tools/heavy.py --short, as long as there is something to do (or DIR/stop);
                                       long: turns of ten minutes in the long lane (main, Nov 27 09:24: one long slot)
  ticket.py work DIR [SECONDS]         what a ticket does

A task is DIR/NAME.json {"est", "cmd"}; ended with 0 it goes to DIR/done/, with 3 it stays (it was put aside and is gone on with), with anything else to
DIR/failed/. What it says is in DIR/NAME.txt. A task that does not fit any more is passed over; a later one that does is done.
"""
import json
import os
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
SECS = 145.0


def add(d, name, est, cmd):
    os.makedirs(d, exist_ok=True)
    json.dump({"est": float(est), "cmd": cmd}, open(os.path.join(d, name + ".json"), "w"))


def todo(d):
    return sorted(f[:-5] for f in os.listdir(d) if f.endswith(".json"))


def work(d, secs=SECS):
    t0 = time.time()
    did = set()
    while True:
        left = secs - (time.time() - t0)
        for n in todo(d):
            p = os.path.join(d, n + ".json")
            j = json.load(open(p))
            if n in did or j["est"] > left:
                continue
            did.add(n)
            with open(os.path.join(d, n + ".txt"), "a") as f:
                f.write("== %s, %.0f s left\n" % (time.strftime("%d %H:%M:%S"), left))
                f.flush()
                t = time.time()
                c = subprocess.run("timeout %d %s" % (max(5, left - 2), j["cmd"].replace("{left}", "%d" % (left - 14))), shell=True, stdout=f, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL).returncode
                f.write("== ended with %d after %.0f s\n" % (c, time.time() - t))
            if c != 3:
                to = os.path.join(d, "done" if c == 0 else "failed")
                os.makedirs(to, exist_ok=True)
                os.replace(p, os.path.join(to, n + ".json"))
            break
        else:
            return


def loop(d, long=False):
    while todo(d) and not os.path.exists(os.path.join(d, "stop")):
        subprocess.run([sys.executable, os.path.join(HERE, "one.py"), os.environ.get("LINE_LOCK", os.path.join(HERE, "..", "..", "work", "director2", "one.lock")), "--", sys.executable, os.path.join(HERE, "..", "heavy.py"), "run"] + ([] if long else ["--short"]) + ["--wait", "20000",
                        "--what", "director: " + todo(d)[0] + (" (a turn of ten minutes)" if long else ""), "--", "timeout", "600" if long else "148", sys.executable, os.path.abspath(__file__), "work", d, "590" if long else str(SECS)], stdin=subprocess.DEVNULL)


if __name__ == "__main__":
    a = sys.argv[1:]
    if a[:1] == ["add"] and len(a) == 5:
        add(*a[1:])
    elif a[:1] == ["loop"] and len(a) in (2, 3):
        loop(os.path.abspath(a[1]), a[2:] == ["long"])
    elif a[:1] == ["work"] and len(a) in (2, 3):
        work(os.path.abspath(a[1]), float(a[2]) if len(a) == 3 else SECS)
    else:
        print(__doc__)
