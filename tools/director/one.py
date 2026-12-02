#!/usr/bin/env python3
"""One heavy piece of the director at a time: one waits in the gate's queue or works, the others wait here, outside of it (main, Nov 27: one at a time).
   one.py LOCKFILE -- CMD ...        (CMD is the gate's: tools/heavy.py run --short ... -- ...; ends with its code)"""
import fcntl
import subprocess
import sys

k = sys.argv.index("--")
f = open(sys.argv[1], "w")
fcntl.flock(f, fcntl.LOCK_EX)
sys.exit(subprocess.run(sys.argv[k + 1:]).returncode)
