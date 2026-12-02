#!/usr/bin/env python3
"""A few steps on foot (off the board and out of it, or after it and on again), from motion capture: game/anim/run.json.

Source: CMU Graphics Lab Motion Capture Database (mocap.cs.cmu.edu), BVH conversion by Bruce Hahne; free for any use (research/mocap.md):
16_35 "run/jog", one stride of it, left foot down to left foot down, made a loop; 143_02 "Run to Stop", how he stands at its end.
The legs of it are only the way knees and feet go: where the feet are put is the game's (src/game/afoot.gd).

usage: .venv/bin/python -I tools/anim/build_run.py [OUT.json]
"""
import json, os, sys

import numpy as np
from scipy.spatial.transform import Rotation as Rot, Slerp

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools", "anim"))
import build_getups as bg

N = 48                # pictures of one stride


def face(q, hip, yaw):
    """All of it turned about the vertical by yaw (degrees)."""
    r = Rot.from_euler("y", yaw, degrees=True)
    out = np.stack([(r * Rot.from_quat(f)).as_quat() for f in q])
    return out, r.apply(hip)


def stride(clip, t0, t1):
    secs = t1 - t0
    q, hip = bg.build(clip, t0, t1 + 0.12, secs + 0.12)            # (a little over the end, for the loop)
    F = len(q)
    v = hip[-1] - hip[0]
    q, hip = face(q, hip, -np.degrees(np.arctan2(v[0], v[2])))      # forwards is z
    t = np.arange(F) / bg.FPS
    at = np.linspace(0, secs, N, endpoint=False)
    speed = (np.interp(secs, t, hip[:, 2]) - np.interp(0, t, hip[:, 2])) * bg.LEG / secs
    Q = np.zeros((N, len(bg.CORE), 4))
    for j in range(len(bg.CORE)):
        s = Slerp(t, Rot.from_quat(q[:, j]))
        a = s(at)
        # the last tenth of it goes over into what comes before its beginning ... that is, the end of the stride into the beginning of the next
        b = s(np.minimum(at + secs, t[-1]))
        w = np.clip((0.15 - at / secs) / 0.15, 0, 1) * 0.5
        a = Rot.from_quat([Slerp([0, 1], Rot.from_quat([x, y]))(u).as_quat() for x, y, u in zip(a.as_quat(), b.as_quat(), w)])
        Q[:, j] = a.as_quat()
        for f in range(1, N):
            if Q[f, j] @ Q[f - 1, j] < 0:
                Q[f, j] = -Q[f, j]
    h = np.stack([np.interp(at, t, hip[:, k]) for k in range(3)], 1)
    h[:, 2] -= at * speed / bg.LEG
    h[:, 0] -= h[:, 0].mean(); h[:, 2] -= h[:, 2].mean()
    # (what does not close is spread over all of it)
    return Q, h, speed, secs


def main():
    Q, h, speed, secs = stride("16_35", 0.04, 0.85)
    S, hs = bg.build("143_02", 1.2, 1.70, 0.5)
    v = Rot.from_quat(S[-1, 0]).apply([0, 0, 1])
    S, hs = face(S[-1:], hs[-1:] * 0 + hs[-1:], -np.degrees(np.arctan2(v[0], v[2])))
    hs[:, [0, 2]] = 0
    out = {"bones": bg.CORE, "clips": [
        {"name": "jog", "clip": "16_35", "n": N, "secs": round(secs, 3), "speed": round(speed, 3), "hip": np.round(h, 4).tolist(), "q": [np.round(f.reshape(-1), 4).tolist() for f in Q]},
        {"name": "stand", "clip": "143_02", "n": 1, "secs": 1.0, "speed": 0.0, "hip": np.round(hs, 4).tolist(), "q": [np.round(S[0].reshape(-1), 4).tolist()]}]}
    gap = np.degrees(2 * np.arccos(np.clip(np.abs(np.sum(Q[0] * Q[-1], 1)), 0, 1)))
    step = np.degrees(2 * np.arccos(np.clip(np.abs(np.sum(Q[1:] * Q[:-1], 2)), 0, 1)))
    print("jog: %.2f m/s, %.2f s a stride, hips %.2f m; from the last picture to the first at most %.1f degrees (%s), from one to the next %.1f" % (speed, secs, h[:, 1].mean() * bg.LEG, gap.max(), bg.CORE[int(gap.argmax())], step.max()))
    print("stand: hips %.2f m" % (hs[0, 1] * bg.LEG))
    OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "game", "anim", "run.json")
    json.dump(out, open(OUT, "w"), separators=(",", ":"))
    print(OUT, os.path.getsize(OUT) // 1000, "kB")


if __name__ == "__main__":
    main()
