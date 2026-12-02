#!/usr/bin/env python3
"""How many shares the memory of this Mac has room for, and what the programs of a run hold.
   mem.py --shares N [--of PID]      prints N, or 3 when memory gets tight (and N is more than 3); with --of also, on stderr, a line for the log: free, pressure, swap, and what the programs under PID hold
Tight here is long before the gate (tools/heavy.py) starts nothing more: under 30 % free, macOS's pressure level above normal, or more than 5 MB a second being swapped out.
PROVE_MEM_FILE: "FREE LEVEL SWAP" in a file instead of what the Mac says (tests)."""
import os
import struct
import sys
import time

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import heavy  # noqa: E402
import procs  # noqa: E402

FREE, OUT = 30.0, 5.0


def shares(n, free, level, out):
    return 3 if n > 3 and (free < FREE or level >= 2 or out > OUT) else n


def now():
    f = os.environ.get("PROVE_MEM_FILE")
    if f:
        a, b, c = open(f).read().split()
        return float(a), int(b), float(c)
    os.makedirs(heavy.DIR, exist_ok=True)
    w = [l.split(":")[1] for l in heavy.said("memory_pressure", "-Q").splitlines() if "free percentage" in l]
    level = heavy.said("sysctl", "-n", "kern.memorystatus_vm_pressure_level").strip() or "1"
    return float(w[0].strip().rstrip("%")) if w else 100.0, int(level), heavy.out_per_second()


def held(pid):
    """(programs, MB of the largest, MB of all) of those under pid, itself too, that are there and hold more than 20 MB."""
    got = []
    for p in procs.family(pid):
        b = procs._info(p, procs.PROC_PIDTASKINFO, 96) if procs.alive(p) else None
        if b:
            mb = struct.unpack_from("<Q", b, 8)[0] / 1e6
            if mb > 20.0:
                got.append(mb)
    return len(got), max(got or [0.0]), sum(got)


def main(a):
    n = int(a[a.index("--shares") + 1])
    free, level, out = now()
    got = shares(n, free, level, out)
    if "--of" in a:
        k, most, total = held(int(a[a.index("--of") + 1]))
        print("%s free %.0f %%, level %d, swapped out %.1f MB/s; %d programs, the largest %.0f MB, all %.0f MB; room for %d" % (time.strftime("%H:%M:%S"), free, level, out, k, most, total, got), file=sys.stderr)
    print(got)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]) if "--shares" in sys.argv else (print(__doc__) or 2))
