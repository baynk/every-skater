#!/usr/bin/env python3
"""What the camera does during flat ollies and vert airs, from the camera solves (same scale as heights.py).

  camera_air.py [--out work/measure_games/camera_air.json]

Ollies: camera height above the ground and above the skater's feet at the first upward motion, at the top of
the jump, at touchdown and 10, 20 and 30 frames later, and the horizontal distance to him.
Verts: camera pitch (angle of the optical axis to the ground plane, negative looks down) and roll (tilt of the
picture's horizontal axis against the ground plane) frame by frame; frames from the board passing the coping
until the camera looks more than 45 degrees down, lowest pitch, largest roll while the pitch is above -60
degrees (looking straight down roll has no meaning), and the fastest pitch change.
"""
import argparse
import json
import os
import sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import heights as H  # noqa: E402

ROOT = H.ROOT


def pitch_roll(d, n):
    R = d["sol"]["R"]
    fw, right = R[:, 2, :], R[:, 0, :]
    pitch = np.degrees(np.arcsin(np.clip(fw @ n, -1, 1)))
    # tilt of the picture's horizontal axis, measured in the plane across the line of sight
    hor = np.cross(fw, n)
    hor /= np.maximum(np.linalg.norm(hor, axis=1, keepdims=True), 1e-9)
    up = np.cross(hor, fw)
    roll = np.degrees(np.arctan2(np.einsum("ni,ni->n", right, up), np.einsum("ni,ni->n", right, hor)))
    roll = (roll + 90.0) % 180.0 - 90.0
    return pitch, roll


def ollie(i, clip, solve, ground, rise, td):
    d = H.prepare(clip, solve)
    ps = H.plane_scale(d, ground) if d is not None else None
    if ps is None:
        return None
    n, c, s = ps[:3]
    camh = s * (d["C"] @ n - c)
    feeth = camh + d["Z"] * (d["qw"] @ n) - 0.11
    hv = d["Z"][:, None] * (d["qw"] - (d["qw"] @ n)[:, None] * n)
    dist = np.linalg.norm(hv, axis=1)
    pitch, roll = pitch_roll(d, n)
    fr = d["fr"]
    at = lambda v, f0, w=1.6: float(np.median(v[np.abs(fr - f0) <= w]))
    apex = int(fr[(fr >= rise) & (fr <= td)][np.argmax(feeth[(fr >= rise) & (fr <= td)])])
    out = dict(id=i, clip=clip, frames=[rise, td], apex_frame=apex, last_frame=int(fr[-1]),
               cam_up_at_rise=at(camh, rise), cam_up_at_apex=at(camh, apex), cam_up_at_touchdown=at(camh, td),
               cam_over_feet_at_apex=at(camh - feeth, apex), dist_at_rise=at(dist, rise), dist_at_apex=at(dist, apex), dist_at_touchdown=at(dist, td),
               pitch_at_rise=at(pitch, rise), pitch_at_apex=at(pitch, apex), pitch_at_touchdown=at(pitch, td))
    for k in (10, 20, 30):
        out[f"cam_up_at_touchdown_plus_{k}"] = at(camh, td + k) if (np.abs(fr - td - k) <= 1.6).any() else None
    return out


def vert(i, clip, solve, ground, leave, cop):
    d = H.prepare(clip, solve)
    ps = H.plane_scale(d, ground) if d is not None else None
    if ps is None:
        return None
    n = ps[0]
    pitch, roll = pitch_roll(d, n)
    fr, t = d["fr"], d["t"]
    air = (fr >= leave - 10) & (fr <= cop + 10)
    if air.sum() < 20:
        return None
    down = fr[(fr >= leave - 10) & (pitch < -45)]
    ok = (fr >= leave) & (fr <= cop) & (pitch > -60)
    rate = np.abs(np.gradient(pitch, t))
    k = int(np.argmax(np.where(air, rate, 0)))
    return dict(id=i, clip=clip, frames=[leave, cop], pitch_at_leave=float(np.median(pitch[np.abs(fr - leave) <= 1.6])), lowest_pitch=float(pitch[air].min()), lowest_pitch_frame=int(fr[air][np.argmin(pitch[air])]),
                frames_from_coping_to_45_down=(float(down[0] - leave) if len(down) else None), largest_roll=float(np.abs(roll[ok]).max()) if ok.any() else None, largest_roll_frame=int(fr[ok][np.argmax(np.abs(roll[ok]))]) if ok.any() else None,
                fastest_pitch_deg_s=float(rate[k]), fastest_pitch_frame=int(fr[k]), pitch_at_coping_down=float(np.median(pitch[np.abs(fr - cop) <= 1.6])) if (np.abs(fr - cop) <= 1.6).any() else None)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(ROOT, "work", "measure_games", "camera_air.json"))
    a = ap.parse_args()
    res = dict(ollie=[], vert=[])
    for k, v in H.OLLIES.items():
        r = ollie(k, *v)
        if r:
            res["ollie"].append(r)
            print(k, {q: (round(x, 2) if isinstance(x, float) else x) for q, x in r.items()})
    for k, v in H.VERTS.items():
        r = vert(k, *v)
        if r:
            res["vert"].append(r)
            print(k, {q: (round(x, 1) if isinstance(x, float) else x) for q, x in r.items()})
    json.dump(res, open(a.out, "w"), indent=1)


if __name__ == "__main__":
    main()
