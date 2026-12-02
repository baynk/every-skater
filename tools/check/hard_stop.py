#!/usr/bin/env python3
"""When the run has to stop.

The run began Wed Nov 25 04:08 CET 2026 and was to stop seven days later, Wed Dec 2 04:08 CET. Ryan, Nov 26: "Move the hard stop later by exactly the
time the move takes." The move began with Ryan's "I'm moving this project to my MacBook Pro" (23:19:23 CET, when new work stopped) and ends when the run
goes on there. That moment is written once, by the first command of the run on the MacBook, and never changed after:

    python3 tools/check/hard_stop.py --resumed      once, first thing on the MacBook: keeps the moment and prints the new hard stop
    python3 tools/check/hard_stop.py                prints it again, and what is left

The moment lies in rounds/02/handoff/resumed_at.txt. Standard library only (Python 3.9 and later)."""
import argparse
import datetime as dt
import os

UTC = dt.timezone.utc
BEGAN = dt.datetime(2026, 11, 26, 22, 19, 23, tzinfo=UTC)
OLD_STOP = dt.datetime(2026, 12, 2, 3, 8, 0, tzinfo=UTC)
FILE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "rounds", "02", "handoff", "resumed_at.txt")


def new_stop(resumed):
    if resumed < BEGAN:
        raise ValueError("the run cannot go on before the move began (%s)" % BEGAN.isoformat())
    return OLD_STOP + (resumed - BEGAN)


def kept(path):
    if not os.path.exists(path):
        return None
    with open(path) as f:
        return dt.datetime.fromisoformat(f.read().strip())


def mark(path, now):
    """Keeps the moment if there is none yet; gives the one that is kept."""
    old = kept(path)
    if old is not None:
        return old
    now = now.astimezone(UTC).replace(microsecond=0)
    new_stop(now)
    with open(path, "x") as f:
        f.write(now.isoformat() + "\n")
    return now


def said(t):
    return "%s (%s UTC)" % (t.astimezone().strftime("%a %b %d %H:%M:%S %Z %Y"), t.strftime("%Y-%m-%d %H:%M:%S"))


def main():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("--resumed", action="store_true", help="the run goes on now (kept once)")
    a.add_argument("--file", default=FILE)
    o = a.parse_args()
    at = mark(o.file, dt.datetime.now(UTC)) if o.resumed else kept(o.file)
    print("stop before the move:", said(OLD_STOP))
    print("the move began:      ", said(BEGAN))
    if at is None:
        print("not resumed yet: the stop moves on with every second until `hard_stop.py --resumed` is called on the MacBook")
        return
    print("the run went on:     ", said(at), "after", at - BEGAN)
    print("new hard stop:       ", said(new_stop(at)))
    print("left:                ", new_stop(at) - dt.datetime.now(UTC).replace(microsecond=0))


if __name__ == "__main__":
    main()
