"""A first start: the game played back with shaders no machine has seen and a home of its own.   cold.py NAME --game COPY [--fresh] [--there | --tape FILE] [--secs N] [--late MS] [--most MS]
Two caches make a second start smooth: Godot's own (user://shader_cache) and the system's, which keeps what Metal compiled, by what the program text is (one store for every program
without a bundle). An empty HOME empties the first only. Here every shader file of COPY (a frozen copy of game/, work/snap/..., never game/ itself) gets one unused uniform with a
name that has never been, so the system knows none of them: all of the place's, his and the water's materials are compiled anew. (The engine's own shaders stay known.)
The app's own switch is on (Info.plist: GODOT_MTL_SHADER_LOAD_STRATEGY=lazy; --eager leaves it out, as the runs c1 and c2 of Nov 28 were). --secs N leaves N seconds into the run.
--fresh instead: the shaders as they are, and the engine as a copy of its app under a name the system has never seen, signed again by hand as tools/ui/first_app.py does it (a copy
whose name is changed and which is not signed again is ended by the system at once): then nothing is known, the engine's own shaders neither, and the box of translated shaders
(game/src/art/made.gd) counts. This is the nearest to a person's first start.
Writes firsts/NAME.json and .log, removes the home, and prints what firsts.py says. Goes through the gate and takes the card's turn (tools/heavy.py run -- python3 tools/art/cold.py NAME ...)."""
import os
import pathlib
import re
import shutil
import signal
import subprocess
import sys
import time

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "work/world2/firsts"
MARK = "uniform float never_seen_"


def salt(game, word):
    n = 0
    for f in sorted(game.rglob("*.gdshader")):
        s = re.sub(r"\n*" + MARK + r"\w+;\n*$", "\n", f.read_text())
        f.write_text(s.rstrip("\n") + "\n\n" + MARK + word + ";\n")
        n += 1
    return n


def main():
    a = sys.argv[1:]
    name = a[0]
    opt = lambda k, d: a[a.index(k) + 1] if k in a else d
    game = pathlib.Path(opt("--game", "")).resolve()
    assert ("snap" in game.parts or "--fresh" in a) and (game / "project.godot").exists(), "a frozen copy, not the game itself"
    tape = opt("--tape", str(ROOT / "work/wt/director/rounds/02/director/r2/headworks_1.json"))
    godot, kept = "godot", None
    if "--fresh" in a:
        app = ROOT / "work/world2/cold/First.app"
        shutil.rmtree(app.parent, ignore_errors=True)
        app.parent.mkdir(parents=True)
        subprocess.run(["cp", "-cR", "/Applications/Godot.app", str(app)], check=True)
        ident = "org.tailrace.first%s%d" % (name, time.time())
        subprocess.run(["plutil", "-replace", "CFBundleIdentifier", "-string", ident, str(app / "Contents/Info.plist")], check=True)
        subprocess.run(["codesign", "--force", "--sign", "-", str(app)], check=True, capture_output=True)
        godot = str(app / "Contents/MacOS/Godot")
        kept = pathlib.Path(subprocess.run(["getconf", "DARWIN_USER_CACHE_DIR"], capture_output=True, text=True, check=True).stdout.strip()) / ident
    else:
        print("%d shader files never seen before" % salt(game, "%s_%d" % (name, time.time())), flush=True)
    home = OUT / ("home_" + name)
    shutil.rmtree(home, ignore_errors=True)
    home.mkdir(parents=True)
    out = OUT / (name + ".json")
    cmd = [godot, "--embedded", "-d", "--ignore-error-breaks", "--audio-driver", "Dummy", "--fixed-fps", "60", "--disable-vsync", "--path", str(game), "--resolution", "1920x1080", "-s", str(ROOT / "tools/art/gd/firsts.gd"), "--", "--tape=" + tape, "--tape_tail=1.5", "--nosave=1", "--firsts=" + str(out)]
    if "--secs" in a:
        cmd.append("--secs=" + opt("--secs", "0"))
    if "--there" in a:
        cmd = [x for x in cmd if not x.startswith("--tape")] + ["--there", "--after=" + opt("--after", "200")]
    try:
        with open(OUT / (name + ".log"), "w") as log:
            # (told to end, it ends what it has begun: gpu.py, timeout and the game are one group)
            signal.signal(signal.SIGTERM, lambda *_: sys.exit(143))
            r = subprocess.Popen([sys.executable, str(ROOT / "tools/gpu.py"), "run", "--wait", opt("--wait", "400"), "--what", "world: a first start", "--", "timeout", opt("--timeout", "300")] + cmd, env=dict(os.environ, HOME=str(home), GODOT_MTL_SHADER_LOAD_STRATEGY="" if "--eager" in a else "lazy"), stdin=subprocess.DEVNULL, stdout=log, stderr=subprocess.STDOUT, start_new_session=True)
            try:
                r.wait()
            finally:
                if r.poll() is None:
                    os.killpg(r.pid, signal.SIGTERM)
                    r.wait()
        print("exit %d" % r.returncode, flush=True)
        if kept:
            print("the system keeps %.0f MB for this program" % (sum(f.stat().st_size for f in kept.rglob("*") if f.is_file()) / 1e6), flush=True)
    finally:
        shutil.rmtree(home, ignore_errors=True)
        # (what this run has made goes with it)
        if kept and kept.name.startswith("org.tailrace.first") and kept.exists():
            shutil.rmtree(kept, ignore_errors=True)
        if kept:
            shutil.rmtree(app.parent, ignore_errors=True)
    if out.exists() and "--there" in a:
        sys.exit(subprocess.run([sys.executable, str(ROOT / "tools/art/loading.py"), str(out)]).returncode)
    if out.exists():
        sys.exit(subprocess.run([sys.executable, str(ROOT / "tools/art/firsts.py"), str(out), "--late", opt("--late", "18"), "--most", opt("--most", "25")]).returncode)
    sys.exit(2)


if __name__ == "__main__":
    main()
