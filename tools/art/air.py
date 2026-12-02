"""How high things stand, seen from above (0.4 m grid): keeps blowing leaves out of rooms and off the floor under roofs.
Writes work/art/out/height.bin / height.json."""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from survey import Survey
from world import WORK


def main():
    s = Survey()
    inside = s.zone != s.zones.index("bounds") if "bounds" in s.zones else np.ones(len(s.T), bool)
    v = s.V[s.T[inside]].reshape(-1, 3)
    lo, hi = v.min(0) - 3, v.max(0) + 3
    st = 0.4
    nx, nz = int(np.ceil((hi[0] - lo[0]) / st)), int(np.ceil((hi[2] - lo[2]) / st))
    X, Z = np.meshgrid(lo[0] + (np.arange(nx) + 0.5) * st, lo[2] + (np.arange(nz) + 0.5) * st)
    P = np.column_stack([X.ravel(), np.full(X.size, hi[1] + 20), Z.ravel()])
    t, i = s.R.cast(P, (0, -1, 0), 80)
    h = np.where(i >= 0, P[:, 1] - t, lo[1]).reshape(nz, nx)
    h.astype(np.float16).tofile(os.path.join(WORK, "out", "height.bin"))
    json.dump(dict(w=nx, h=nz, x=float(lo[0]), z=float(lo[2]), sx=nx * st, sz=nz * st), open(os.path.join(WORK, "out", "height.json"), "w"))
    print("height map", nx, nz, h.min().round(2), h.max().round(2))


if __name__ == "__main__":
    main()
