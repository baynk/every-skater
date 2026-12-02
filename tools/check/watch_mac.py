#!/usr/bin/env python3
"""Looks every 30 s whether this Mac begins to hang as on Nov 27 12:30 (all processes asked for: no answer; swap filling; macOS's pressure level up), and then
closes the gate (work/heavy/closed: nothing heavy is started any more), says why, and ends. A line a minute in work/watch_mac.log.

  python3 tools/check/watch_mac.py [--once]
"""
import os
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LOG = os.path.join(ROOT, "work", "watch_mac.log")
SHUT = os.path.join(ROOT, "work", "heavy", "closed")


def said(*cmd, secs=10.0):
    t = time.time()
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=secs).stdout, time.time() - t
    except subprocess.TimeoutExpired:
        return None, time.time() - t


def look(before=None):
    """What is measured, and what is wrong (nothing: "")."""
    out, secs = said("ps", "-axo", "pid=,stat=,comm=")
    level = int((said("sysctl", "-n", "kern.memorystatus_vm_pressure_level")[0] or "1").strip() or 1)
    swap = said("sysctl", "-n", "vm.swapusage")[0] or ""
    used = float(swap.split("used = ")[1].split("M")[0]) if "used = " in swap else 0.0
    stuck = [l.split()[-1].split("/")[-1] for l in (out or "").splitlines() if l.split()[1].startswith("U")]
    load = os.getloadavg()[0]
    what = "ps %.2f s, level %d, swap %.0f MB, load %.1f, stuck %s" % (secs, level, used, load, ",".join(stuck[:6]) or "none")
    wrong = ""
    if out is None:
        wrong = "`ps` of all processes gave no answer in 10 s"
    elif secs > 5:
        wrong = "`ps` of all processes took %.1f s" % secs
    elif level >= 4:
        wrong = "macOS's memory pressure is critical"
    elif used > 8000:
        # (4,000 until Nov 27 15:27: one step of a build, "dress", wrote 4.1 GB of cold pages out in half a minute and was over; they stay in swap, 72 % of memory was free. New heavy jobs are
        # held back by the gate itself while pages go out; this is for a Mac that fills up)
        wrong = "%.0f MB in swap" % used
    elif before is not None and used - before > 2000:
        wrong = "%.0f MB more in swap than half a minute ago" % (used - before)
    return what, wrong, used


def main():
    seen, last, before = 0, 0.0, None
    while True:
        what, wrong, before = look(before)
        if time.time() - last > 55 or wrong:
            last = time.time()
            with open(LOG, "a") as f:
                f.write("%s %s %s\n" % (time.strftime("%m-%d %H:%M:%S"), what, wrong))
        seen = seen + 1 if wrong else 0
        if "--once" in sys.argv:
            print(what, wrong)
            return 0
        if seen >= 2:
            with open(SHUT, "w") as f:
                f.write("%s (watch_mac.py, %s)\n" % (wrong, time.strftime("%H:%M:%S")))
            print("GATE CLOSED: %s; %s" % (wrong, what))
            return 1
        time.sleep(30)


if __name__ == "__main__":
    sys.exit(main())
