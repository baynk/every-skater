"""Does anything flash? From what tape_shots.py --lum writes of a run: flashes.py NAME_lum.json ...
A flash, as the guidelines for moving pictures have it: a part of the picture gets lighter and darker again (or the other way round) by a tenth of full white or more, the darker of the two below
0.80. More than three in a second over a quarter of the picture is not allowed. Here every 16th x 9th of the picture is followed, sixty times a second; given are the most flashes within a second of
any part, and the most that a quarter of all parts has within the same second (what the camera's own turning does is in it)."""
import json
import sys

import numpy as np

LEAST, DARK = 0.10, 0.80


def turns(x):
    """Where a curve has gone up or down by LEAST or more since its last turn: (picture, +1 or -1)."""
    out, lo, hi, way = [], x[0], x[0], 0
    for i, v in enumerate(x):
        if way >= 0:
            hi = max(hi, v)
        if way <= 0:
            lo = min(lo, v)
        if way <= 0 and v - lo >= LEAST and lo < DARK:
            out.append((i, 1)); way, hi = 1, v
        elif way >= 0 and hi - v >= LEAST and v < DARK:
            out.append((i, -1)); way, lo = -1, v
    return out


def worst(rows, fps=60):
    R = np.array(rows)
    T = [np.array([i for i, _ in turns(R[:, k])]) for k in range(R.shape[1])]
    n = len(R)
    best, quarter = 0, 0.0
    for i in range(max(1, n - fps)):
        f = np.array([((t >= i) & (t < i + fps)).sum() / 2.0 for t in T])          # (two opposing changes are one flash)
        best = max(best, f.max())
        quarter = max(quarter, float(np.sort(f)[::-1][len(f) // 4]))
    return float(best), quarter


if __name__ == "__main__":
    for p in sys.argv[1:]:
        d = json.load(open(p))
        b, q = worst(d["rows"], d["fps"])
        m = np.array(d["rows"]).mean(1)
        print("%s: %.1f s; flashes in a second: at most %.1f in any part, %.1f in a quarter of the picture (3 are allowed); whole picture %.3f to %.3f" % (p.split("/")[-1], len(m) / d["fps"], b, q, m.min(), m.max()))
