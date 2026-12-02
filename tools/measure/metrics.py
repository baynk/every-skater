#!/usr/bin/env python3
"""Speed, turning, camera and lean numbers for every window in windows.csv.

  metrics.py [--out work/measure_games/metrics.json]

Per window: camera solve (sfm.py) + 2D pose (pose.py) -> world.analyse with the scale from the shin
length. Values are medians over the window with the 10-90 % range.
Camera yaw lag: the angle between the direction of travel and the way the camera looks, regressed on the
camera's yaw rate; the slope is the time constant (s) of a first-order follow camera.
Lean: line from the middle of the feet to the neck against the vertical of the picture, minus the same when
the skater rides straight (|yaw rate| < 12 deg/s in the same window).
"""
import argparse
import json
import os
import sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import world as W  # noqa: E402
import heights as Hh  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
SOL = os.path.join(ROOT, "work", "measure_games", "solves")
POS = os.path.join(ROOT, "work", "measure_games", "pose")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(ROOT, "work", "measure_games", "metrics.json"))
    a = ap.parse_args()
    out = []
    P = {}
    for l in open(os.path.join(HERE, "windows.csv")):
        l = l.strip()
        if not l or l.startswith("#"):
            continue
        clip, solve, gr, state, place = l.split("|")
        sp, pp = os.path.join(SOL, solve + ".npz"), os.path.join(POS, clip + ".npz")
        if not os.path.exists(sp) or not os.path.exists(pp):
            print("skip", solve, "(no solve or pose yet)")
            continue
        if clip not in P:
            P[clip] = W.load(pp)
        pose, sol, pts = P[clip], W.load(sp), W.load_pts(clip)
        ground = [tuple(int(v) for v in r.split("-")) for r in gr.split(",")]
        d0 = Hh.prepare(clip, solve)
        gs = np.array([W.in_ranges(int(k), ground) for k in d0["fr"]])
        chk = (d0["C"][gs], d0["Z"][gs][:, None] * d0["qw"][gs])
        plane = None
        for wn in ((420, 130), (640, 220)):
            for ck in (chk, None):      # first only planes on which his feet stay at one height; if there is none, any plane
                pl = W.fit_plane(sol, pose, ground=ground, win=wn, check=ck)
                if pl is not None and pl[2] >= 15:
                    plane = pl
                    break
            if plane is not None:
                break
        r = W.analyse(sol, pose, pts, None, None, 0.15, ground=ground, verbose=False, plane=plane) if plane is not None else None
        if r is None:
            print("no plane", solve)
            continue
        idx = {int(k): i for i, k in enumerate(pose["frames"])}
        kp = np.array([pose["kp"][idx[int(k)]] for k in r["frames"]])
        feet = kp[:, W.FOOT].mean(1)
        lean = np.degrees(np.arctan2(kp[:, 18, 0] - feet[:, 0], feet[:, 1] - kp[:, 18, 1]))
        ok = np.isfinite(r["speed"]) & (r["speed"] > 1.5) & np.isfinite(r["yaw_rate"]) & np.isfinite(r["cam_travel"])
        lag, yr = -r["cam_travel"][ok], r["yaw_rate"][ok]
        tau, corr, off = (np.nan,) * 3
        if ok.sum() > 12 and np.ptp(yr) > 25:
            A = np.stack([yr, np.ones(len(yr))], 1)
            x, *_ = np.linalg.lstsq(A, lag, rcond=None)
            tau, off, corr = float(x[0]), float(x[1]), float(np.corrcoef(yr, lag)[0, 1])
        straight = np.abs(r["yaw_rate"]) < 12
        base = float(np.median(lean[straight])) if straight.sum() >= 4 else np.nan
        turning = np.abs(r["yaw_rate"]) > 60
        dlean = float(np.median(np.abs(lean[turning] - base))) if turning.sum() >= 3 and np.isfinite(base) else np.nan
        hr = r["heading_rate"][np.isfinite(r["heading_rate"])]
        d = dict(clip=clip, solve=solve, frames=gr, state=state, place=place, n=len(r["frames"]), plane=f"{r['ninl']}/{r['ntot']}", unit=r["unit"])
        for k in ("speed", "cam_d", "cam_h", "cam3", "pitch", "px_h", "latx", "headrow", "footrow", "horizon"):
            d[k] = W.q(r[k])
        d["yaw_rate_p90abs"] = float(np.nanpercentile(np.abs(r["yaw_rate"]), 90))
        d["heading_rate_p90abs"] = float(np.percentile(np.abs(hr), 90)) if len(hr) else None
        d["lag_max"] = float(np.percentile(np.abs(lag), 95)) if len(lag) else None
        d["tau"], d["tau_r"], d["tau_offset"] = tau, corr, off
        d["lean_in_turns"], d["lean_straight"] = dlean, base
        d["check_plane"] = bool(ck is not None)
        # a believable ground plane: camera 1.7-2.4 m above it and looking 5-14 degrees down, and at cruise a steady speed
        # (the 10-90 % band no wider than 60 % of the median; a wrong plane makes the speed swing wildly)
        steady = state != "cruise" or (d["speed"]["p90"] - d["speed"]["p10"]) <= 0.6 * d["speed"]["median"]
        d["plane_ok"] = bool(1.7 <= d["cam_h"]["median"] <= 2.4 and -14.0 <= d["pitch"]["median"] <= -5.0 and steady and (d["speed"]["median"] < 3.0 or d["speed"]["p90"] < 3.0 * d["speed"]["median"]))
        out.append(d)
        print(f"{solve:22s} {gr:12s} {state:6s} speed {d['speed']['median']:5.1f} ({d['speed']['p10']:.1f}-{d['speed']['p90']:.1f}) cam back {d['cam_d']['median']:.2f} up {d['cam_h']['median']:.2f} pitch {d['pitch']['median']:.1f} "
              f"horizon {d['horizon']['median']:.0f} head {d['headrow']['median']:.0f} feet {d['footrow']['median']:.0f} px_h {d['px_h']['median']:.0f} latx {d['latx']['median']:+.3f} yaw p90 {d['yaw_rate_p90abs']:.0f} head p90 {d['heading_rate_p90abs'] or 0:.0f} tau {tau:.2f} r {corr:.2f} lean {dlean:.0f} plane {d['plane']}{'' if d['plane_ok'] else '  PLANE NOT BELIEVABLE'}{'' if d['check_plane'] else ' (unchecked)'}")
    json.dump(out, open(a.out, "w"), indent=1)


if __name__ == "__main__":
    main()
