"""What the seconds before a game's first script are: the system's check of a program it sees for the first time, the engine's own start, what it makes for the card, the project.
boot_time.py OUT.txt [--game DIR]     A copy of the engine under a name the system has never seen (as cold.py --fresh); every line: wall clock from the start of the process to the
first script, and the engine's own clock there. Through the gate and with the card's turn."""
import os
import pathlib
import shutil
import subprocess
import sys
import time

ROOT = pathlib.Path(__file__).resolve().parents[2]
W = ROOT / "work/world2/boot"
shutil.rmtree(W, ignore_errors=True)
app, tiny = W / "First.app", W / "tiny"
tiny.mkdir(parents=True)
(tiny / "project.godot").write_text('config_version=5\n\n[application]\n\nconfig/name="tiny"\n\n[rendering]\n\nrenderer/rendering_method="forward_plus"\n')
(tiny / "t.gd").write_text('extends SceneTree\nfunc _initialize() -> void:\n\tprint("FIRST %d %f" % [Time.get_ticks_usec(), Time.get_unix_time_from_system()])\n\tif OS.get_cmdline_user_args().has("--draw"):\n\t\troot.add_child((load(\"res://painter.gd\" if ResourceLoader.exists(\"res://painter.gd\") else \"res://src/art/painter.gd\") as GDScript).new())\n\t\tfor i in 3:\n\t\t\tawait process_frame\n\t\tprint("THIRD %d" % Time.get_ticks_usec())\n\tquit()\n')
shutil.copy(ROOT / "game/src/art/painter.gd", tiny / "painter.gd")
subprocess.run(["cp", "-cR", "/Applications/Godot.app", str(app)], check=True)
ident = "org.tailrace.firstboot%d" % time.time()
subprocess.run(["plutil", "-replace", "CFBundleIdentifier", "-string", ident, str(app / "Contents/Info.plist")], check=True)
t = time.time()
subprocess.run(["codesign", "--force", "--sign", "-", str(app)], check=True, capture_output=True)
rows = ["signed in %.1f s; load %.1f" % (time.time() - t, os.getloadavg()[0])]
kept = pathlib.Path(subprocess.run(["getconf", "DARWIN_USER_CACHE_DIR"], capture_output=True, text=True, check=True).stdout.strip()) / ident
game = pathlib.Path(sys.argv[sys.argv.index("--game") + 1]).resolve() if "--game" in sys.argv else ROOT / "game"


def run(what, card, path, home, script):
    h = W / home
    h.mkdir(exist_ok=True)
    cmd = ["timeout", "60", str(app / "Contents/MacOS/Godot")] + (["--embedded", "-d", "--ignore-error-breaks", "--audio-driver", "Dummy", "--resolution", "1280x720"] if card else ["--headless"]) + ["--path", str(path), "-s", script] + (["--", "--draw"] if card else [])
    t = time.time()
    r = subprocess.run(cmd, env=dict(os.environ, HOME=str(h), GODOT_MTL_SHADER_LOAD_STRATEGY="lazy"), stdin=subprocess.DEVNULL, capture_output=True, text=True)
    f = [l.split() for l in r.stdout.splitlines() if l.startswith(("FIRST", "THIRD"))]
    if f:
        rows.append("%-66s %5.2f s to the first script (the engine's clock: %.2f), %s, whole %.2f" % (what, float(f[0][2]) - t, float(f[0][1]) / 1e6, ("three pictures at %.2f" % (float(f[1][1]) / 1e6)) if len(f) > 1 else "no picture", time.time() - t))
    else:
        rows.append("%-66s nothing (exit %d) %s" % (what, r.returncode, (r.stdout + r.stderr)[-200:]))


s, t2 = str(tiny / "t.gd"), str(tiny / "t.gd")
run("a program never run before, no card, an empty project", False, tiny, "h0", s)
run("the same again", False, tiny, "h0", s)
run("with the card, nothing made (Metal's nor the engine's), empty project", True, tiny, "h1", s)
run("the same again", True, tiny, "h1", s)
run("the same, the engine's cache empty", True, tiny, "h2", s)
run("the game's project, no card, no scene", False, game, "h3", s)
run("the game's project, with the card, no scene, the engine's cache empty", True, game, "h4", s)
run("the same again", True, game, "h4", s)
if kept.name.startswith("org.tailrace.first") and kept.exists():
    shutil.rmtree(kept, ignore_errors=True)
shutil.rmtree(W, ignore_errors=True)
rows.append("load %.1f" % os.getloadavg()[0])
pathlib.Path(sys.argv[1]).write_text("\n".join(rows) + "\n")
print("\n".join(rows))
