"""What the awe panel measured (rounds/02/awe_panel/merged.json, "checked"), for folders of pictures of the same places (tools/art/places.py):
  centre.py DIR [DIR...] [--only a,b]
Of the middle of each picture (22..78 % across, 16..88 % down; luma 0..255): mean, 95th hundredth; of the whole: share under 60, under 30, over 200, share of strong orange.
The panel's aim for pictures in the shade: middle at least 75, 95th at least 150."""
import os
import sys

import numpy as np
from PIL import Image


def measure(path):
    im = Image.open(path).convert("RGB")
    a = np.asarray(im.resize((960, round(960 * im.height / im.width)), Image.BILINEAR), dtype=float)
    h, w = a.shape[:2]
    y = a @ np.array([0.2126, 0.7152, 0.0722])
    c = y[int(0.16 * h):int(0.88 * h), int(0.22 * w):int(0.78 * w)]
    mx, mn = a.max(2), a.min(2)
    d = np.maximum(mx - mn, 1e-6)
    hue = np.where(mx == a[..., 0], ((a[..., 1] - a[..., 2]) / d) % 6, np.where(mx == a[..., 1], (a[..., 2] - a[..., 0]) / d + 2, (a[..., 0] - a[..., 1]) / d + 4)) * 60
    sat = d / np.maximum(mx, 1)
    orange = (hue > 5) & (hue < 28) & (sat > 0.6) & (mx > 60)
    return dict(mean=c.mean(), p95=np.percentile(c, 95), dark=100 * (y < 60).mean(), black=100 * (y < 30).mean(), bright=100 * (y > 200).mean(), orange=100 * orange.mean())


KEYS = ("mean", "p95", "dark", "black", "bright", "orange")


def main():
    a = sys.argv[1:]
    only = []
    if "--only" in a:
        i = a.index("--only")
        only = a[i + 1].split(",")
        a = a[:i] + a[i + 2:]
    names = sorted(set.intersection(*[{f for f in os.listdir(d) if f.endswith(".jpg")} for d in a]))
    if only:
        names = [n for n in names if any(o in n for o in only)]
    print("%-18s" % "" + "".join("%-38s" % os.path.basename(os.path.normpath(d)) for d in a))
    print("%-18s" % "" + ("".join("%6s" % k for k in KEYS) + "  ") * len(a))
    rows = []
    for n in names:
        r = [measure(os.path.join(d, n)) for d in a]
        rows.append(r)
        print("%-18s" % n[:-4] + "".join("".join("%6.0f" % q[k] for k in KEYS) + "  " for q in r))
    print("%-18s" % "median" + "".join("".join("%6.0f" % np.median([r[i][k] for r in rows]) for k in KEYS) + "  " for i in range(len(a))))


if __name__ == "__main__":
    main()
