#!/usr/bin/env python3
"""How visible the crouch is before an ollie and how long the push-up takes, from the 2D pose.

  popcrouch.py [--out work/measure_games/popcrouch.json]

Hip height = vertical picture distance between the hip keypoint and the middle of the six foot keypoints,
in metres with the distance from the body size (heights.py), median of 3 frames.
crouch_drop = highest hip height in the 30 frames before the first upward motion ('rise' in events.csv) minus the
lowest one after it and before 'rise' + 2; crouch counts as visible when that is more than 0.08 m.
crouch_time = frames from the moment the hip has gone down by a fifth of the drop until it starts up again.
extension = frames from the lowest hip height to the highest one (legs straight) within 14 frames after 'rise' - 4.
"""
import argparse
import json
import os
import sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import world as W  # noqa: E402
import stats as ST  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
POS = os.path.join(ROOT, "work", "measure_games", "pose")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(ROOT, "work", "measure_games", "popcrouch.json"))
    a = ap.parse_args()
    out, cache = [], {}
    for e in ST.events():
        if e["kind"] not in ("ollie",) or not e["clip"].startswith("thps") or "rise" not in e["m"]:
            continue
        clip = e["clip"]
        p = os.path.join(POS, clip + ".npz")
        if not os.path.exists(p):
            print(e["id"], "no pose yet")
            continue
        if clip not in cache:
            cache[clip] = W.load(p)
        pose = cache[clip]
        idx = {int(k): i for i, k in enumerate(pose["frames"])}
        rise = int(e["m"]["rise"])
        F = list(range(rise - 30, rise + 15))
        kp = np.array([pose["kp"][idx[n]] for n in F])
        zs, zt = W.bone_depth(kp, 707.0)
        Z = np.array((zs + zt) / 2)
        Z = np.array([np.median(Z[max(0, i - 3):i + 4]) for i in range(len(Z))])
        h = (kp[:, W.FOOT].mean(1)[:, 1] - kp[:, 19, 1]) * Z / 707.0
        h = np.array([np.median(h[max(0, i - 1):i + 2]) for i in range(len(h))])
        F = np.array(F)
        pre = F <= rise + 2
        hp, Fp = h[pre], F[pre]
        # lowest after the running maximum: largest drop
        best = (0, 0, 0)
        for i in range(len(hp)):
            j = i + int(np.argmin(hp[i:]))
            if hp[i] - hp[j] > best[0]:
                best = (hp[i] - hp[j], i, j)
        drop, i0, j0 = best
        # the same drop, but from where it has gone one fifth of the way
        k0 = next((k for k in range(i0, j0 + 1) if hp[k] < hp[i0] - 0.2 * drop), i0)
        k1 = next((k for k in range(k0, len(hp)) if hp[k] < hp[j0] + 0.2 * drop), j0)
        # when it starts upward again
        up0 = max([k for k in range(len(F)) if F[k] <= rise + 4 and h[k] <= hp[j0] + 0.02] or [j0])
        post = (F >= rise - 4) & (F <= rise + 14)
        top = int(F[post][np.argmax(h[post])])
        low = int(F[(F >= rise - 8) & (F <= rise + 2)][np.argmin(h[(F >= rise - 8) & (F <= rise + 2)])])
        # last frame at (near) the lowest value before going up
        near = [int(f) for f, v in zip(F, h) if rise - 8 <= f <= rise + 3 and v <= h[(F >= rise - 8) & (F <= rise + 2)].min() + 0.02]
        start = max(near)
        visible = drop > 0.08
        r = dict(id=e["id"], clip=clip, rise=rise, hip_before=round(float(hp[i0]), 3), hip_low=round(float(hp[j0]), 3), drop=round(float(drop), 3), visible=bool(visible),
                 crouch_frames=[int(Fp[k0]), int(F[up0])] if visible else None, crouch_s=round(float(ST.tf(clip, F[up0]) - ST.tf(clip, Fp[k0])), 3) if visible else None,
                 hip_top=round(float(h[post].max()), 3), extension_frames=[start, top], extension_s=round(float(ST.tf(clip, top) - ST.tf(clip, start)), 3))
        out.append(r)
        print(r)
    json.dump(out, open(a.out, "w"), indent=1)


if __name__ == "__main__":
    main()
