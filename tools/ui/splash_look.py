"""The film of the splash (splash_look.gd): drawn without a window, one drawing program at a time.

  tools/heavy.py run --what "screens: the splash, looked at" -- .venv/bin/python tools/ui/splash_film.py COPY OUT --of=ABS.json --air=4.0 [--plan] [--cam=N] ... [--size 1920x1200]"""
import os
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]


def main():
    a = sys.argv[1:]
    game, out = pathlib.Path(a[0]).resolve(), pathlib.Path(a[1]).resolve()
    size = a[a.index("--size") + 1] if "--size" in a else "1920x1200"
    out.mkdir(parents=True, exist_ok=True)
    rest = [x for x in a[2:] if x.startswith("--") and x != "--size"]
    cmd = ["godot", "--embedded", "-d", "--ignore-error-breaks", "--audio-driver", "Dummy", "--path", str(game), "--resolution", size, "--fixed-fps", "60",
           "-s", str(ROOT / "tools/ui/splash_look.gd"), "--", "--nosave", "--out=" + str(out)] + rest
    with open(out / "log.txt", "w") as log:
        r = subprocess.run([sys.executable, str(ROOT / "tools/gpu.py"), "run", "--wait", "1500", "--what", "screens: the splash, looked at", "--", "timeout", "280"] + cmd,
                           env=dict(os.environ), stdin=subprocess.DEVNULL, stdout=log, stderr=subprocess.STDOUT)
    print("exit %d" % r.returncode)
    sys.exit(r.returncode)


main()
