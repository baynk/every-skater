#!/usr/bin/env python3
"""A move of the game becomes pictures without Godot drawing anything.

  .venv/bin/python tools/film/plain/test_plain.py NAME        (work/snap/NAME; one headless Godot and one Blender, about half a minute)
"""
import os
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
PLAIN = [sys.executable, os.path.join(HERE, "plain.py")]
snap = sys.argv[1]
bad = 0


def check(ok, what):
    global bad
    print("ok   " if ok else "FAIL ", what, flush=True)
    bad += 0 if ok else 1


r = subprocess.run(PLAIN + ["--list", "--snap", snap], capture_output=True, text=True, timeout=200)
check("ollie" in r.stdout and "ledge board" in r.stdout, "it knows the lot's moves and motion_audit's")
with tempfile.TemporaryDirectory() as tmp:
    out = os.path.join(tmp, "o.jpg")
    r = subprocess.run(PLAIN + [out, "--snap", snap, "--move", "ollie", "--side", "--from", "pop-0.2", "--every", "20", "--frames", "2", "--cols", "2", "--width", "320", "--bare"],
                       capture_output=True, text=True, timeout=400)
    said = r.stdout + r.stderr
    check(r.returncode == 0 and os.path.exists(out), "it draws (%d)" % r.returncode)
    check("pop@" in said and "land@" in said, "it says what happened: %s" % [l for l in said.splitlines() if "happened" in l])
    im = np.asarray(Image.open(out).convert("RGB"), float)
    w = (im.shape[1] - 2) // 2
    check(w == 320 and im.shape[0] >= 180, "two pictures of the width asked for (%dx%d)" % (im.shape[1], im.shape[0]))
    a, b = im[:, :w], im[:, -w:]
    blue = lambda p: (p[:, :, 2] > p[:, :, 0] * 1.4) & (p.sum(axis=2) < 360)
    # (how much of it is jeans depends on how he stands: crouched before the pop it is 0.6 % of a picture of 320. What counts is that it is there and that
    # what this looks for is nowhere where he is not: 1 % was a guess made before the first run)
    none = max(blue(p[:, :w // 4]).mean() for p in (a, b))
    check(min(blue(a).mean(), blue(b).mean()) > 0.003 and none < 0.0001, "he is in both, in his jeans (%.1f %% and %.1f %%; %.3f %% beside him)" % (100 * blue(a).mean(), 100 * blue(b).mean(), 100 * none))
    ya, yb = (np.nonzero(blue(p))[0].mean() for p in (a, b))
    check(ya - yb > 8, "... and higher up in the second, after the pop (%.0f lines)" % (ya - yb))
print("%d failed" % bad)
sys.exit(1 if bad else 0)
