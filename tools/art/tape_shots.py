"""Pictures of runs that are played back, for before and after.   tape_shots.py OUT_DIR [--game DIR] [--size 1280x720] [--lum FROM,TO] [--fixed x,y,z,tx,ty,tz] [--timeout 70] NAME=TAPE.json:5.7,8.2 ...
tape_shots.py OUT_DIR --sheet BEFORE_DIR AFTER_DIR SHEET.jpg [--only m01,m03]: the two side by side, a row a picture."""
import os
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
HOME = ROOT / "work/world2/firsts/home_tapes"         # (one home for all of them: nothing of it is a first start)
HOME.mkdir(parents=True, exist_ok=True)
a = sys.argv[1:]
if "--sheet" in a:
    import cv2
    import numpy as np
    i = a.index("--sheet")
    A, B, S = (pathlib.Path(x) for x in a[i + 1:i + 4])
    only = a[a.index("--only") + 1].split(",") if "--only" in a else None
    rows = []
    for f in sorted(A.glob("*.png")):
        if (only and f.name.split("_")[0] not in only) or not (B / f.name).exists():
            continue
        x, y = (cv2.resize(cv2.imread(str(d / f.name)), (960, 540), interpolation=cv2.INTER_AREA) for d in (A, B))
        r = np.hstack([x, np.full((540, 6, 3), 255, np.uint8), y])
        cv2.putText(r, f.stem, (8, 20), cv2.FONT_HERSHEY_SIMPLEX, 0.55, (255, 255, 255), 1, cv2.LINE_AA)
        rows.append(r)
    cv2.imwrite(str(S), np.vstack(rows), [cv2.IMWRITE_JPEG_QUALITY, 90])
    print(len(rows), "rows")
    sys.exit()
out = pathlib.Path(a[0]).resolve()
out.mkdir(parents=True, exist_ok=True)
game = pathlib.Path(a[a.index("--game") + 1]).resolve() if "--game" in a else ROOT / "game"
size = a[a.index("--size") + 1] if "--size" in a else "1280x720"
lum = ["--lum=" + a[a.index("--lum") + 1]] if "--lum" in a else []
if "--fixed" in a:
    lum += ["--fixed=" + a[a.index("--fixed") + 1]]
secs = a[a.index("--timeout") + 1] if "--timeout" in a else "70"
for q in [x for x in a[1:] if "=" in x and ":" in x]:
    name, rest = q.split("=", 1)
    tape, shots = rest.rsplit(":", 1)
    tape = os.path.abspath(tape)
    r = subprocess.run([sys.executable, str(ROOT / "tools/gpu.py"), "run", "--wait", os.environ.get("GPU_WAIT", "60"), "--what", "world: pictures of a tape", "--", "timeout", secs, "godot", "--embedded", "-d", "--ignore-error-breaks", "--audio-driver", "Dummy", "--fixed-fps", "60", "--disable-vsync", "--path", str(game), "--resolution", size, "-s", str(ROOT / "tools/art/gd/tape_shots.gd"), "--", "--tape=" + tape, "--tape_tail=1.0", "--nosave=1", "--out=" + str(out), "--name=" + name, "--shots=" + shots] + lum,
                       env=dict(os.environ, GODOT_MTL_SHADER_LOAD_STRATEGY="lazy", HOME=str(HOME)), stdin=subprocess.DEVNULL, stdout=open(out / (name + ".log"), "w"), stderr=subprocess.STDOUT)
    print(name, "exit", r.returncode, len(list(out.glob(name + "_*.png"))), flush=True)
