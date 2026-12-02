#!/usr/bin/env python3
"""A saved run becomes a film with its sound, also with nobody logged in at the screen.

  .venv/bin/python tools/tests/test_render_tape.py [GAME_DIR]        (one game of a few seconds; one to three minutes on a busy Mac)
"""
import base64
import json
import os
import re
import subprocess
import sys
import tempfile
import time

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TAPE = os.path.join(ROOT, "rounds", "01", "critic", "tapes", "run_12.json")
SECS = 2.0
env = dict(os.environ, PLAY_GAME=os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.path.join(ROOT, "game"))
sh = os.path.join(ROOT, "tools", "video", "render_tape.sh")
bad = 0


def check(ok, what):
    global bad
    print("ok   " if ok else "FAIL ", what, flush=True)
    bad += 0 if ok else 1


def probe(path, what):
    return json.loads(subprocess.run(["ffprobe", "-v", "error", "-show_entries", what, "-of", "json", path], capture_output=True, text=True).stdout or "{}")


with tempfile.TemporaryDirectory() as tmp:
    # the first two seconds of a run of 120 (3 bytes for each of 120 steps in a second)
    d = json.load(open(TAPE))
    d["tape"] = base64.b64encode(base64.b64decode(d["tape"])[:int(SECS * 120) * 3]).decode()
    tape = os.path.join(tmp, "two.json")
    json.dump(d, open(tape, "w"))

    r = subprocess.run([sh, tape, os.path.join(tmp, "odd.mp4"), "640", "480", "--embedded"], env=env, capture_output=True, text=True, timeout=60, stdin=subprocess.DEVNULL)
    check(r.returncode != 0 and "16:9" in r.stderr, "without a window only 16:9, and it says so (%s)" % r.stderr.strip()[-80:])

    out = os.path.join(tmp, "two_%d.mp4" % os.getpid())
    t0 = time.time()
    r = subprocess.run([sh, tape, out, "640", "360", "--", "--tape_stop=1", "--tape_tail=0.2"], env=env, capture_output=True, text=True, timeout=600, stdin=subprocess.DEVNULL)
    check(r.returncode == 0 and os.path.exists(out), "it makes a film (%d after %.0f s)" % (r.returncode, time.time() - t0))
    if not os.path.exists(out):
        print(r.stdout[-1500:], r.stderr[-1500:])
        sys.exit(1)
    p = probe(out, "format=duration:stream=codec_type,codec_name,width,height,r_frame_rate")
    v = [s for s in p["streams"] if s["codec_type"] == "video"]
    a = [s for s in p["streams"] if s["codec_type"] == "audio"]
    check(len(v) == 1 and (v[0]["width"], v[0]["height"], v[0]["r_frame_rate"]) == (640, 360, "60/1"), "its size and its 60 pictures a second are those asked for (%s)" % v)
    dur = float(p["format"]["duration"])
    check(SECS < dur < SECS + 2.5, "it is as long as the run and what is before and after (%.2f s)" % dur)
    check(len(a) == 1, "it has a sound")
    s = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", out, "-af", "volumedetect", "-vn", "-f", "null", "-"], capture_output=True, text=True).stderr
    m = re.search(r"mean_volume: (-?[\d.]+) dB", s)
    check(m and float(m.group(1)) > -60.0, "... that can be heard (%s dB)" % (m.group(1) if m else "?"))
    raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-ss", "%.2f" % (dur - 0.3), "-i", out, "-frames:v", "1", "-vf", "scale=64:36", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True).stdout
    mean = sum(raw) / max(len(raw), 1)
    check(len(raw) == 64 * 36 * 3 and 40 < mean < 230 and max(raw) - min(raw) > 100, "... and a picture to be seen (mean %.0f, from %d to %d)" % (mean, min(raw or [0]), max(raw or [0])))
    left = [f for f in os.listdir(os.path.join(ROOT, "work", "video")) if f.startswith("two_%d" % os.getpid())] if os.path.isdir(os.path.join(ROOT, "work", "video")) else []
    check(not left, "nothing of it is left in work/video")
print("%d failed" % bad)
sys.exit(1 if bad else 0)
