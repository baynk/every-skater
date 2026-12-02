"""Does a change of how the place is put together change what is seen?   same.py take GAME OUT_DIR [--first] [--places=10,11]    |    same.py compare BEFORE_DIR AFTER_DIR AFTER_AGAIN_DIR
take: eight starts of the game as it is played (1280x720, its own loading), each twice a second apart, all at the same picture since the start (the shaders' clock and the scaler's
turn go by that). compare: before against after, beside after against after again. Ends with 1 if at a place more dots differ than between two runs of the same game (a quarter
more and 0.4 %), or the mean colour is a quarter of a level off."""
import os
import pathlib
import shutil
import subprocess
import sys

import cv2
import numpy as np

ROOT = pathlib.Path(__file__).resolve().parents[2]
if sys.argv[1] == "take":
    game, out = pathlib.Path(sys.argv[2]).resolve(), pathlib.Path(sys.argv[3]).resolve()
    out.mkdir(parents=True, exist_ok=True)
    home = ROOT / "work/world2/firsts" / ("home_same_" + out.name)
    home.mkdir(parents=True, exist_ok=True)
    if "--first" in sys.argv:                       # (as on a first start: what is small comes later)
        shutil.rmtree(home)
        home.mkdir()
    r = subprocess.run([sys.executable, str(ROOT / "tools/gpu.py"), "run", "--wait", "60", "--what", "world: eight places", "--", "timeout", "125", "godot", "--embedded", "-d", "--ignore-error-breaks", "--audio-driver", "Dummy", "--fixed-fps", "60", "--disable-vsync", "--path", str(game), "--resolution", "1280x720", "-s", str(ROOT / "tools/art/gd/same.gd"), "--", "--out=" + str(out), "--nosave=1"] + [a for a in sys.argv if a.startswith("--places=")],
                       env=dict(os.environ, HOME=str(home), GODOT_MTL_SHADER_LOAD_STRATEGY="lazy"), stdin=subprocess.DEVNULL, stdout=open(out / "log.txt", "w"), stderr=subprocess.STDOUT)
    print("exit", r.returncode, len(list(out.glob("*.png"))), "pictures")
else:
    A, B, C = (pathlib.Path(x) for x in sys.argv[2:5])
    bad = 0
    for k in range(len(list(A.glob("*_a.png")))):
        a, b, c = (cv2.imread(str(d / ("%d_a.png" % k))).astype(np.int16) for d in (A, B, C))
        far = lambda x, y: [float((np.abs(x - y).max(axis=2) > t).mean()) for t in (1, 4, 20)]
        ab, bc = far(a, b), far(b, c)
        mean = np.abs(a.mean(axis=(0, 1)) - b.mean(axis=(0, 1))).max()
        over = any(x > 1.25 * y + 0.004 for x, y in zip(ab, bc)) or mean > 0.25
        bad += over
        print("%d: before and after differ by more than 1, 4, 20 of 255 in %.1f, %.1f, %.2f %% of the dots; after and after again in %.1f, %.1f, %.2f %%; mean colour %.3f apart%s" % (k, *[100 * x for x in ab], *[100 * x for x in bc], mean, "   MORE" if over else ""))
    sys.exit(1 if bad else 0)
