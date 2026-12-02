"""How much of the picture is filled by what grows within arm's length of the lens (pictures 141, 028c and 136 of the first critic: one leaf over a
quarter of the screen).

Every view of views_near.json stands among plants. It is drawn three times, with the clock at the same place: as the game draws it, without the fade
(lens=0: before), and with everything that grows within --reach of the lens taken away at once (the picture behind). Two numbers for each: the share
of the picture that differs from that last one by more than 24 of 255 (a leaf that is nine tenths gone does not count as a leaf), and the mean
difference over the whole picture.
.venv/bin/python tools/art/nearlens.py --game game --out DIR [--reach 1.1]   (a window for about a minute: needs the GPU)"""
import argparse
import json
import os
import subprocess
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))


def draw(game, out, views, extra):
    os.makedirs(out, exist_ok=True)
    subprocess.run(["godot", "--path", game, "--resolution", "1280x720", "--fixed-fps", "60", "-s", "res://src/art/shots.gd", "--", "--out", out, "--views", views] + extra,
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=1500)


def covered(a, b, over=24.0):
    """Share of the picture where a differs from b, and the mean difference (of 255)."""
    from PIL import Image
    x = np.asarray(Image.open(a).convert("RGB"), float)
    y = np.asarray(Image.open(b).convert("RGB"), float)
    d = np.abs(x - y).max(2)
    return float((d > over).mean()), float(d.mean())


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--game", default=os.path.join(ROOT, "game"))
    ap.add_argument("--out", required=True)
    ap.add_argument("--views", default=os.path.join(HERE, "views_near.json"))
    ap.add_argument("--reach", type=float, default=1.1)
    a = ap.parse_args()
    out = os.path.abspath(a.out)
    for k, extra in (("before", ["--set", "lens=0"]), ("after", []), ("behind", ["--set", "lens=%g" % a.reach])):
        if not os.path.exists(os.path.join(out, k)):
            draw(os.path.abspath(a.game), os.path.join(out, k), os.path.abspath(a.views), extra)
    rows = {}
    for v in json.load(open(a.views)):
        f = [os.path.join(out, k, v["name"] + ".jpg") for k in ("before", "after", "behind")]
        q, r = covered(f[0], f[2]), covered(f[1], f[2])
        rows[v["name"]] = dict(before=round(q[0], 4), after=round(r[0], 4), mean_before=round(q[1], 2), mean_after=round(r[1], 2))
        print("%-18s within %.1f m of the lens: before %5.1f %% (mean %5.1f)   after %5.1f %% (mean %5.1f)" % (v["name"], a.reach, 100 * q[0], q[1], 100 * r[0], r[1]))
    json.dump(rows, open(os.path.join(out, "nearlens.json"), "w"), indent=1)
