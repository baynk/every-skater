#!/usr/bin/env python3
"""A first start, as somebody has it who wants to skate (cold_title.gd): a home of its own, so nothing of the engine's is made; --salt: every shader file of COPY gets a line that has
never been, so the system knows none of them either (as tools/art/cold.py does it; COPY is a frozen copy, never game/ itself).
  tools/heavy.py run --what "screens: a first start" -- .venv/bin/python tools/ui/cold_title.py COPY OUT [--salt] [--home DIR] [--wait | --at-once] [--size 1280x720]
--fresh: the engine as a copy under a name the system has never seen (as tools/art/cold.py): nothing is known, the engine's own shaders neither: the nearest to a person's first start.
--home: a home that is kept: a second start with it is a warm one. Says when the title was there, how long the keys took, when the run began, and the longest pictures between
the title and the place."""
import json
import os
import pathlib
import shutil
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/art"))


def answer(rows):
    """What somebody would see who pressed something at any moment between the title and the place: the game gets a press with the next picture and it is drawn at that one's end. (Worked out
    from how long the pictures were; the picture that a press meets is the longest of it. What may_go puts off cannot be in it, so this is never too good.)"""
    t = [r for r in rows if r[2] != "boot"]
    if not t:
        return
    ends = [r[0] for r in t]
    title, place = ends[0] - t[0][1], next((r[0] for r in t if r[3]), ends[-1])
    waits = []
    for p in range(title, place, 10):
        i = next((k for k, e in enumerate(ends) if e > p), None)
        if i is None or i + 1 >= len(ends):
            break
        waits.append((p - title, ends[i + 1] - p))
    for lo, hi, what in ((0, 3000, "the first 3 s of the title"), (0, 10000, "the first 10 s"), (0, 10 ** 9, "until the place")):
        w = [x[1] for x in waits if lo <= x[0] < hi]
        if w:
            print("a press in %-24s answered within 300 ms at %.0f %% of the moments; at most %d ms after it" % (what + ":", 100.0 * sum(x <= 300 for x in w) / len(w), max(w)))
    bad, run = [], None
    for p, w in waits:
        if w > 300:
            run = [p, p, w] if run is None else [run[0], p, max(run[2], w)]
        elif run is not None:
            bad.append(run)
            run = None
    if run is not None:
        bad.append(run)
    print("   moments in which a press waits longer than 300 ms (s after the title: from, to, worst ms): %s" % [(round(b[0] / 1000.0, 2), round(b[1] / 1000.0, 2), b[2]) for b in bad][:24])


def main():
    a = sys.argv[1:]
    game, out = pathlib.Path(a[0]).resolve(), pathlib.Path(a[1]).resolve()
    opt = lambda k, d: a[a.index(k) + 1] if k in a else d
    out.mkdir(parents=True, exist_ok=True)
    if "--salt" in a:
        import time
        import cold
        assert "snap" in game.parts, "a frozen copy, not the game itself"
        print("%d shader files never seen before" % cold.salt(game, "screens_%d" % time.time()))
    home = pathlib.Path(opt("--home", str(out / "home"))).resolve()
    if "--home" not in a:
        shutil.rmtree(home, ignore_errors=True)
    home.mkdir(parents=True, exist_ok=True)
    godot, kept = "godot", None
    if "--fresh" in a:
        import time
        app = out / "First.app"
        shutil.rmtree(app, ignore_errors=True)
        subprocess.run(["cp", "-cR", "/Applications/Godot.app", str(app)], check=True)
        ident = "org.tailrace.first_screens%d" % time.time()
        subprocess.run(["plutil", "-replace", "CFBundleIdentifier", "-string", ident, str(app / "Contents/Info.plist")], check=True)
        subprocess.run(["codesign", "--force", "--sign", "-", str(app)], check=True, capture_output=True)
        godot = str(app / "Contents/MacOS/Godot")
        kept = pathlib.Path(subprocess.run(["getconf", "DARWIN_USER_CACHE_DIR"], capture_output=True, text=True, check=True).stdout.strip()) / ident
    cmd = [godot] + (["--verbose"] if "--verbose" in a else []) + ["--embedded", "-d", "--ignore-error-breaks", "--audio-driver", "Dummy", "--path", str(game), "--resolution", opt("--size", "1280x720"),
           "-s", str(ROOT / "tools/ui/cold_title.gd"), "--", "--out=" + str(out)] + (["--nosave"] if "--home" not in a else []) + [k for k in ("--wait", "--at-once", "--abrupt", "--probe", "--splash=1") if k in a]
    with open(out / "log.txt", "w") as log:
        r = subprocess.run([sys.executable, str(ROOT / "tools/gpu.py"), "run", "--wait", "1500", "--what", "screens: a first start", "--", "timeout", "280"] + cmd,
                           env=dict(os.environ, HOME=str(home), GODOT_MTL_SHADER_LOAD_STRATEGY="lazy"), stdin=subprocess.DEVNULL, stdout=log, stderr=subprocess.STDOUT)
    if "--home" not in a:
        shutil.rmtree(home, ignore_errors=True)
    if kept is not None:
        # (what this run has made goes with it)
        shutil.rmtree(out / "First.app", ignore_errors=True)
        if kept.name.startswith("org.tailrace.first_screens") and kept.exists():
            shutil.rmtree(kept, ignore_errors=True)
    d = json.load(open(out / "cold_title.json"))
    for t, w in d["marks"]:
        print("%7.2f s  %s" % (t / 1000.0, w))
    rows = d["rows"]
    for what, f in (("boot", lambda r: r[2] == "boot"), ("title and pages before the place", lambda r: r[2] != "boot" and not r[3]), ("after", lambda r: r[3] and r[2] != "boot")):
        ms = sorted((r[1] for r in rows if f(r)), reverse=True)
        if ms:
            print("%-34s %5d pictures, longest %s ms, over 100 ms: %d" % (what, len(ms), ms[:5], sum(x > 100 for x in ms)))
    answer(rows)
    if d.get("taken"):
        t = sorted(x[1] for x in d["taken"])
        n = len(t)
        print("presses on the title before the place: %d; the cursor was elsewhere %d ms after in the middle one, %d ms in nine of ten, %d ms at most; within 300 ms: %d of %d; not answered: %d" %
              (n, t[n // 2], t[int(n * 0.9)], t[-1], sum(x <= 300 for x in t), n, sum(not x[2] for x in d["taken"])))
        print("   later than 300 ms (pressed at s after the start, ms): %s" % [(round(x[0] / 1000.0, 1), x[1]) for x in d["taken"] if x[1] > 300])
    print("exit %d, load %s" % (r.returncode, [round(x, 1) for x in os.getloadavg()[:2]]))
    sys.exit(r.returncode)


main()
