"""Checks on game/anim/clips.json (run: .venv/bin/python -I tools/anim/tests/test_clips.py)."""
import json
import os
import sys

import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools", "anim"))
import build_clips as bc  # noqa: E402

OUT = os.path.join(ROOT, "game", "anim", "clips.json")
fails = 0


def check(ok, what):
    global fails
    if not ok:
        fails += 1
        print("FAIL", what)


def main():
    d = json.load(open(OUT))
    check(len(d["clips"]) >= 10, "at least ten clips")
    for name, c in d["clips"].items():
        seg = json.load(open(os.path.join(ROOT, "research", "track", c["segment"] + ".json")))
        # 1. nothing from footage without an open licence
        check(seg["source"].get("open_licence") is True, name + ": footage without an open licence")
        check(c["licence"].startswith("CC") or c["licence"].startswith("Public domain"), name + ": no licence written down")
        n = len(c["hips"])
        for k in ("qh", "qc", "qd", "ua0", "ua1", "la0", "la1", "foot0", "foot1", "on0", "on1", "board"):
            check(len(c[k]) == n, "%s: %s has %d frames, hips %d" % (name, k, len(c[k]), n))
        T = (n - 1) / d["fps"]
        for e, t in c["events"].items():
            check(-1e-6 <= t <= T + 1e-6, "%s: event %s at %.3f is outside 0..%.3f" % (name, e, t, T))
        # 2. unit rotations that do not flip sign or spin faster than a body can
        for k in ("qh", "qc", "qd"):
            q = np.array(c[k])
            check(np.abs(np.linalg.norm(q, axis=1) - 1).max() < 1e-3, name + ": %s not unit" % k)
            dots = (q[1:] * q[:-1]).sum(1)
            check(dots.min() > 0.0, name + ": %s flips sign" % k)
            w = 2 * np.arccos(np.clip(dots, -1, 1)) * d["fps"]
            check(w.max() < (16 if k != "qd" else 10), "%s: %s turns at %.1f rad/s" % (name, k, w.max()))
        for k in ("ua0", "ua1", "la0", "la1"):
            u = np.array(c[k])
            check(np.abs(np.linalg.norm(u, axis=1) - 1).max() < 1e-3, name + ": %s not unit" % k)
        h = np.array(c["hips"])
        check(h[:, 1].min() > 0.15 and h[:, 1].max() < 1.02, "%s: hips between %.2f and %.2f" % (name, h[:, 1].min(), h[:, 1].max()))
        # 3. the trunk and arms put back together land where they were tracked
        if c.get("body", True):
            err = bc.rebuild_error(c, seg, d["fps"])
            # the tracking itself is good to 2-4 cm in the picture and 5-10 cm in depth (research/track/INDEX.md)
            side = "side" in seg["view"].split(",")[0] and "three quarter" not in seg["view"]
            check(np.mean(err) < 0.03, "%s: rebuilt joints are %.3f m off on average" % (name, np.mean(err)))
            check(np.percentile(err, 95) < (0.075 if side else 0.10), "%s: rebuilt joints are %.3f m off (95 %%)" % (name, np.percentile(err, 95)))
    print("clips: %d, failed checks: %d" % (len(d["clips"]), fails))
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
