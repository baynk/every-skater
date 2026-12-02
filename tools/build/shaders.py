"""What the engine has translated of our shaders, into one box the game carries (game/src/art/made.gd).   GAME=game .venv/bin/python tools/build/shaders.py [--if-needed]
Starts the game once with a home of its own, as far as the title (embedded, no window, no sound), packs the cache the engine has written there into GAME/art/made/shaders.bin, and
says beside it what it was made on and for which shader texts. Made anew whenever a shader changes: export_mac.sh asks (--if-needed). An old box does no harm, it only does not help.
About half a minute; goes through the gate and takes the card's turn."""
import json
import os
import pathlib
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
GAME = pathlib.Path(os.environ.get("GAME", ROOT / "game")).resolve()


def godot(home, *a, card=True, t=120):
    cmd = ["timeout", str(t), "godot"] + (["--embedded", "--audio-driver", "Dummy", "--disable-vsync", "--resolution", "1280x720"] if card else ["--headless"]) + ["-d", "--ignore-error-breaks", "--path", str(GAME), *a]
    if card:
        cmd = [sys.executable, str(ROOT / "tools/gpu.py"), "run", "--wait", "120", "--what", "the shaders of the game, translated", "--"] + cmd
    return subprocess.run(cmd, env=dict(os.environ, HOME=str(home)), stdin=subprocess.DEVNULL, capture_output=True, text=True)


def main():
    if "--if-needed" in sys.argv:
        with tempfile.TemporaryDirectory(dir=ROOT / "work") as h:
            if "FITS" in godot(h, "-s", str(ROOT / "tools/build/gd/shaders.gd"), "--", "--check", card=False).stdout:
                print("the box is of these shaders")
                return
    tmp = pathlib.Path(tempfile.mkdtemp(prefix="shaders_", dir=ROOT / "work"))
    try:
        # (an old box would be unpacked into the new home and packed again)
        for f in ("shaders.bin", "shaders.json"):
            (GAME / "art/made" / f).unlink(missing_ok=True)
        r = godot(tmp, "-s", str(ROOT / "tools/build/gd/shaders.gd"), "--", "--start", "--nosave=1")
        cache = list(tmp.rglob("shader_cache"))
        if not cache or not list(cache[0].rglob("*.cache")):
            sys.exit("no cache was written (exit %d)\n%s" % (r.returncode, (r.stdout + r.stderr)[-800:]))
        godot(tmp, "-s", str(ROOT / "tools/build/gd/shaders.gd"), "--", "--ask=" + str(tmp / "stamp.txt"), t=40)
        on = (tmp / "stamp.txt").read_text()
        p = godot(tmp, "-s", str(ROOT / "tools/build/gd/shaders.gd"), "--", "--from=" + str(cache[0]), "--box=res://art/made/shaders.bin", "--label=res://art/made/shaders.json", "--on=" + on, card=False)
        d = json.loads((GAME / "art/made/shaders.json").read_text())
        print("%d files, %.1f MB, made on %s" % (d["files"], d["bytes"] / 1e6, d["made_on"]))
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


if __name__ == "__main__":
    main()
