#!/usr/bin/env python3
"""The fast path: crops straight from the detector's track, no masks. Finished stages are skipped, so it can be rerun.

  quick.py NAME [NAME ...]     track -> box.json, board.json -> pose_raw.npz -> fused.npz

Board ends come from the detector's board box when the board is side on and level; elsewhere they are read by hand (annot.py tips).
"""
import os
import sys
import time
import traceback
os.environ["PYTORCH_ENABLE_MPS_FALLBACK"] = "1"
os.environ.setdefault("NOVIT", "1")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import segio
from segs import SEGS


def widen(full, still):
    """The detector sometimes cuts a limb off: half way to the widest of three neighbouring frames. Between photographs the camera
    jumps, so neighbours say nothing there and each box just gets a margin of 6 % of its longer side."""
    full = full.copy()
    if still:
        m = 0.06 * (full[:, 2:] - full[:, :2]).max(1, keepdims=True)
        return full + np.concatenate([-m, -m, m, m], 1)
    k = np.pad(full, ((1, 1), (0, 0)), mode="edge")
    full[:, :2] = np.minimum(np.minimum(k[:-2, :2], k[1:-1, :2]), k[2:, :2]) * .5 + full[:, :2] * .5
    full[:, 2:] = np.maximum(np.maximum(k[:-2, 2:], k[1:-1, 2:]), k[2:, 2:]) * .5 + full[:, 2:] * .5
    return full


def boxes(name):
    import autoprompt
    if not os.path.exists(segio.d(name, "track.json")):
        autoprompt.run(name)
    tr = {int(k): v for k, v in segio.jload(segio.d(name, "track.json")).items()}
    ns = segio.frame_numbers(name)
    have = [n for n in ns if n in tr]
    lo, hi = min(have), max(have)
    keep = [n for n in ns if lo - 2 <= n <= hi + 2]
    b = np.array([tr[n] for n in have], float)
    full = np.stack([np.interp(keep, have, b[:, k]) for k in range(4)], 1)
    full = widen(full, SEGS[name]["cam"] == "still")
    for a in SEGS[name].get("boxes", {}).items():          # hand-given crops
        if a[0] in keep:
            full[keep.index(a[0])] = a[1]
    segio.jsave(segio.d(name, "box.json"), {str(n): [round(float(v), 1) for v in q] for n, q in zip(keep, full)})
    det = {int(k): v for k, v in segio.jload(segio.d(name, "det.json")).items()}
    bd = autoprompt.boards_for(tr, det)
    segio.jsave(segio.d(name, "board.json"), {str(n): [round(float(v), 1) for v in q[1]] + [q[0]] for n, q in bd.items()})


def main(names):
    import fuse
    import pose2d
    for name in names:
        for attempt in range(3):
            try:
                t = time.time()
                segio.cache_frames(name)
                if not os.path.exists(segio.d(name, "box.json")):
                    boxes(name)
                if not os.path.exists(segio.d(name, "pose_raw.npz")):
                    pose2d.main([name])
                if not os.path.exists(segio.d(name, "fused.npz")):
                    fuse.run(name)
                print(name, "done", round(time.time() - t, 1), "s", flush=True)
                break
            except Exception as e:
                print("FAILED", name, attempt, repr(e)[:300], flush=True)
                traceback.print_exc()
                time.sleep(10)


if __name__ == "__main__":
    main(sys.argv[1:])
