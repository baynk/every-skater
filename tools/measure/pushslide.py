#!/usr/bin/env python3
"""Does the pushing foot stand still on the ground during a push? And how fast is the start of a run?

  pushslide.py [--out work/measure_games/pushslide.json]

For each push: ground plane and scale from the given frames (as in heights.py); both feet (heel and toes)
and the body (middle of both feet) are put on that plane through their picture positions. The result is the share of
the distance the body covers while the pushing foot is down beside the board (frames given) that the foot
covers too. 0 = the foot is planted and the body rolls past it, 1 = the foot slides along with the board.
Start: speed of the body against time from a standstill (window on flat ground).
"""
import argparse
import json
import os
import sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import heights as Hh  # noqa: E402
import world as W  # noqa: E402

ROOT = Hh.ROOT
L, R = [20, 22, 24], [21, 23, 25]
# id, clip, solve, plane frames, frames with the pushing foot down beside the board
PUSH = [("PU6", "thps34-pc-b", "thps34-pc-b_478_f", [(486, 560)], 508, 516, "right"),
        ("PU7", "thps34-pc-b", "thps34-pc-b_600_f", [(602, 630)], 604, 614, "right")]
START = ("thps34-pc-b", "thps34-pc-b_478_f", [(486, 560)], 480, 560)


def ground(d, n, c, s, i, uv, up):
    f, w, h = float(d["sol"]["f"]), float(d["sol"]["w"]), float(d["sol"]["h"])
    q = np.array([(uv[0] - w / 2) / f, (uv[1] - h / 2) / f, 1.0]) @ d["sol"]["R"][i]
    C = d["C"][i]
    return s * (C + (c + up / s - n @ C) / (q @ n) * q)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(ROOT, "work", "measure_games", "pushslide.json"))
    a = ap.parse_args()
    out = dict(push=[], start=None)
    for i, clip, solve, gr, fa, fb, foot in PUSH:
        d = Hh.prepare(clip, solve)
        ps = Hh.plane_scale(d, gr)
        if ps is None:
            print(i, "no plane")
            continue
        n, c, s = ps[:3]
        k = [j for j, x in enumerate(d["fr"]) if fa <= x <= fb]
        idx = R if foot == "right" else L
        # body from the standing foot (the other one), which stays on the board: no swing
        std = L if foot == "right" else R
        pf = np.array([ground(d, n, c, s, j, d["kp"][j][idx].mean(0), 0.03) for j in k])
        pb = np.array([ground(d, n, c, s, j, d["kp"][j][std].mean(0), 0.11) for j in k])
        u = pb[-1] - pb[0]
        dist = float(np.linalg.norm(u))
        u /= dist
        slid = float((pf[-1] - pf[0]) @ u)
        t = float(d["t"][k[-1]] - d["t"][k[0]])
        r = dict(id=i, clip=clip, frames=f"{d['fr'][k[0]]}-{d['fr'][k[-1]]}", body_travel=dist, foot_travel=slid, share=slid / dist, body_speed=dist / t, foot_speed=slid / t, plane=f"{ps[4]}/{ps[5]}", scale_spread=[float(ps[3].min() / s), float(ps[3].max() / s)])
        out["push"].append(r)
        print(f"{i} {clip} {r['frames']}: board moves {dist:.2f} m ({r['body_speed']:.1f} m/s), pushing foot moves {slid:.2f} m ({r['foot_speed']:.1f} m/s), slides {100 * r['share']:.0f} % of the way; plane {r['plane']}, scale spread {r['scale_spread'][0]:.2f}-{r['scale_spread'][1]:.2f}")
    clip, solve, gr, fa, fb = START
    r = W.analyse(W.load(os.path.join(Hh.SOL, solve + ".npz")), W.load(os.path.join(Hh.POS, clip + ".npz")), W.load_pts(clip), None, None, 0.1, ground=gr, verbose=False)
    sp = [(int(k), float(v)) for k, v in zip(r["frames"], r["speed"]) if fa <= k <= fb and np.isfinite(v)]
    print("start of the run (frame, m/s):", " ".join(f"{k}:{v:.1f}" for k, v in sp))
    t = Hh.prepare(clip, solve)
    tm = {int(k): float(x) for k, x in zip(t["fr"], t["t"])}
    lo = next(k for k, v in sp if v > 2.0)
    hi = next(k for k, v in sp if v > 15.0)
    v0 = dict(sp)[lo]
    v1 = dict(sp)[hi]
    out["start"] = dict(clip=clip, trace=sp, from_frame=lo, to_frame=hi, v0=v0, v1=v1, seconds=tm[hi] - tm[lo], accel=(v1 - v0) / (tm[hi] - tm[lo]))
    print(f"{lo} ({v0:.1f} m/s) to {hi} ({v1:.1f} m/s): {tm[hi] - tm[lo]:.2f} s, {(v1 - v0) / (tm[hi] - tm[lo]):.1f} m/s2")
    json.dump(out, open(a.out, "w"), indent=1)


if __name__ == "__main__":
    main()
