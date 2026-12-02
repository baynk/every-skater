"""What does the display do to the picture? Takes pictures (game/tests/hud_edges.gd) and works out
  - that nothing is touched outside the letters' own edges: from the display alone on black and on white comes how much of it there is in every
    pixel; whatever is there further from a letter than its edge and shadow reach is counted (it must be nothing),
  - how every word stands out from its own edge, on black, on white and in the places (WCAG: (L1 + 0.05) / (L2 + 0.05); 4.5 is the least),
  - how much darker the left third of the picture is for a line of ten tricks (no more than 3 %).

  .venv/bin/python tools/ui/edges.py COPY OUT [--sizes 1280x720,1512x982,2560x1440] [--json FILE] [--keep]

COPY: a copy of the game (work/snap/NAME). OUT/SIZE/*.jpg: the pictures. Drawn without a window, with a turn on the graphics card.
"""
import argparse
import json
import math
import os
import shutil
import subprocess
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
EDGE = 2.3          # how far the edge of letters goes, in pixels of 1080 ...
LARGE, EDGE_LARGE = 76, 4.1      # ... and of those that are so large (the sum, the total, the clock: Ink.rim)
UNDER = 1.5         # and the shadow under it
THERE = 2.5 / 255   # less of it than this is nothing
LETTER = 0.16       # so much of it at least is a letter (a stroke thinner than a pixel is less than half there)
LEAST = 4.5
DARKER = 0.03


def luminance(rgb):
    c = rgb.astype(np.float32) / 255.0
    c = np.where(c <= 0.03928, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    return c[..., 0] * 0.2126 + c[..., 1] * 0.7152 + c[..., 2] * 0.0722


def masks(black, white):
    """(how much of the display there is in every pixel; where there is a letter or a line)"""
    b = black.astype(np.float32) / 255.0
    w = white.astype(np.float32) / 255.0
    there = np.clip(1.0 - (w - b).max(axis=2), 0.0, 1.0)
    return there, b.max(axis=2) > LETTER


def _disk(r):
    n = int(math.ceil(r))
    y, x = np.mgrid[-n:n + 1, -n:n + 1]
    return x * x + y * y <= r * r + 0.01


def touched(black, white, scale, shapes, large=()):
    """What is there, and what of it is further from a letter than its edge goes. shapes: lines and plates told of, [x, y, w, h] in pixels; large: where
    there are large letters, which have wider edges."""
    there, letters = masks(black, white)
    # (a key's frame closes round its plate)
    whole = ndimage.binary_fill_holes(letters)
    near = ndimage.binary_dilation(whole, _disk((EDGE + UNDER) * scale + 1.0))
    if large:
        here = np.zeros_like(whole)
        for x, y, w, h in large:
            here[max(0, int(y)):int(math.ceil(y + h)), max(0, int(x)):int(math.ceil(x + w))] = True
        near |= ndimage.binary_dilation(whole & here, _disk((EDGE_LARGE + UNDER) * scale + 1.0))
    for x, y, w, h in shapes:
        near[max(0, int(y) - 1):int(math.ceil(y + h)) + 1, max(0, int(x) - 1):int(math.ceil(x + w)) + 1] = True
    out = (there > THERE) & ~near
    return {"letters": int(letters.sum()), "there": int((there > THERE).sum()), "outside": int(out.sum()), "strongest": round(float(there[out].max()), 3) if out.any() else 0.0,
            "where": [int(v) for v in np.argwhere(out)[0][::-1]] if out.any() else None}


def word(pic, m, box, scale):
    """Letters against the edge round them, in a picture. box: [x, y, w, h] in pixels; None where there is nothing."""
    H, W = pic.shape[:2]
    g = int(math.ceil((EDGE + 1) * scale))
    x0, y0 = max(0, int(box[0]) - g), max(0, int(box[1]) - g)
    x1, y1 = min(W, int(math.ceil(box[0] + box[2])) + g), min(H, int(math.ceil(box[1] + box[3])) + g)
    letters = m[1][y0:y1, x0:x1]
    if letters.sum() < 12:
        return None
    lum = luminance(pic[y0:y1, x0:x1])
    # the letters where they are whole: the lighter half of what is letter; their edge: what is no letter, next to one, where it is whole
    inside = np.sort(lum[letters])
    ring = ndimage.binary_dilation(letters, _disk(max(1.0, 2.0 * scale))) & ~letters
    if not ring.any():
        return None
    outside = np.sort(lum[ring])
    a = float(np.median(inside[len(inside) // 2:]))
    b = float(np.median(outside[:max(1, len(outside) // 2)]))
    return (max(a, b) + 0.05) / (min(a, b) + 0.05)


def darker(bare, pic):
    """By how much of it the left third is darker: 0.1 is a tenth; less than nothing: brighter."""
    n = bare.shape[1] // 3
    a = float(bare[:, :n].astype(np.float64).mean())
    b = float(pic[:, :n].astype(np.float64).mean())
    return (a - b) / max(a, 1e-9)


def load(d, n):
    return np.asarray(Image.open(os.path.join(d, n + ".png")).convert("RGB"))


def work_out(d):
    what = json.load(open(os.path.join(d, "what.json")))
    scale = what["window"][1] / what["size"][1]
    views = sorted(n[:-4] for n in os.listdir(d) if n.endswith(".png") and not any(n[:-4] == s + c or n[:-4].endswith("_" + s) for s in what["states"] for c in ("_black", "_white")))
    out = {"window": what["window"], "states": {}}
    for s, words in what["states"].items():
        b, w = load(d, s + "_black"), load(d, s + "_white")
        m = masks(b, w)
        r = touched(b, w, scale, [[v * scale for v in q] for q in what["shapes"].get(s, [])], [[v * scale for v in x[1:5]] for x in words if x[6] >= LARGE])
        r["words"] = {}
        pics = {"black": b, "white": w}
        pics.update({v: load(d, v + "_" + s) for v in views})
        for name, p in pics.items():
            c = [(word(p, m, [v * scale for v in x[1:5]], scale), x[0]) for x in words if x[5] > 0.5]
            c = sorted((k for k in c if k[0] is not None), key=lambda k: k[0])
            r["words"][name] = {"of": len(c), "least": round(c[0][0], 2), "which": c[0][1], "below": sum(k[0] < LEAST for k in c)} if c else {"of": 0}
        if views:
            r["darker"] = {v: round(darker(load(d, v), pics[v]), 4) for v in views}
        out["states"][s] = r
    return out, views


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("copy")
    ap.add_argument("out")
    ap.add_argument("--sizes", default="1280x720,1512x982,2560x1440")
    ap.add_argument("--json", default="")
    ap.add_argument("--keep", action="store_true", help="keep the whole pictures (PNG) too")
    ap.add_argument("--again", action="store_true", help="only work out what is there")
    a = ap.parse_args()
    all_ = {}
    for size in a.sizes.split(","):
        d = os.path.join(os.path.abspath(a.out), size)
        if not a.again:
            os.makedirs(d, exist_ok=True)
            cmd = ["nice", "-n", "15", sys.executable, os.path.join(ROOT, "tools", "gpu.py"), "run", "--what", "display: edges", "--wait", "3600", "--", "timeout", "1500", "godot", "--embedded", "-d", "--ignore-error-breaks",
                   "--audio-driver", "Dummy", "--resolution", size, "--fixed-fps", "60", "--path", os.path.abspath(a.copy), "-s", "res://tests/hud_edges.gd", "--", "--out", d]
            r = subprocess.run(cmd, stdin=subprocess.DEVNULL, capture_output=True, text=True)
            bad = [x for x in (r.stdout + r.stderr).split("\n") if "SCRIPT ERROR" in x or "Parse Error" in x]
            if r.returncode != 0 or bad:
                print("\n".join(bad[:8]) or (r.stdout + r.stderr)[-800:])
                return 1
        o, views = work_out(d)
        all_[size] = o
        for s, r in o["states"].items():
            w = r["words"]
            print("%s %s: letters %d, touched %d, outside the edges %d (%.3f %s); least contrast %s; darker %s" % (
                size, s, r["letters"], r["there"], r["outside"], r["strongest"], r["where"], ", ".join("%s %.1f (%s)" % (k, v["least"], v["which"][:18]) for k, v in w.items() if v["of"]), r.get("darker")))
        if not a.keep:
            for n in sorted(os.listdir(d)):
                if n.endswith(".png"):
                    Image.open(os.path.join(d, n)).convert("RGB").save(os.path.join(d, n[:-4] + ".jpg"), quality=88)
                    os.remove(os.path.join(d, n))
    if a.json:
        with open(a.json, "w") as f:
            json.dump(all_, f, indent=1)
    ok = all(r["outside"] == 0 and all(v.get("below", 0) == 0 for v in r["words"].values()) and all(x <= DARKER for x in r.get("darker", {}).values()) for o in all_.values() for r in o["states"].values())
    print("ALL WELL" if ok else "NOT WELL")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
