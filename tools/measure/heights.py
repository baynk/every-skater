#!/usr/bin/env python3
"""Heights of ollies and vert airs in metres, from a camera solve and the size of the body in the picture.

  heights.py [--out work/measure_games/heights.json] [--only id,id] [-v]

Method. The camera solve (sfm.py, focal length fixed at 707 px for 1280) gives camera positions in
arbitrary units. The skater's distance in every frame comes from his body: the longer shin is 0.43 m and
the neck-hip line 0.69 m (lengths read where the same character stands upright and is taken as 1.80 m),
averaged and smoothed over 5 frames. So his feet are at C + Z * ray.
Scale: on rolling frames the feet are 0.11 m above the ground plane fitted to solved points near them.
Ollie: height of the feet above that plane, parabola fitted between the first upward motion and touchdown.
Vert: height of the feet above the mean of the heights at the two coping crossings (take-off and
re-entry), which needs no knowledge of where the coping is; 'up' is the normal of the flat ground he rolls
on before the ramp.
Uncertainty: scale +-6 % (body length reading, 1.80 m assumption), vert +-0.4 m more (looking steeply
down, so distance errors go straight into height).
"""
import argparse
import json
import os
import sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import world as W  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
SOL = os.path.join(ROOT, "work", "measure_games", "solves")
POS = os.path.join(ROOT, "work", "measure_games", "pose")

# id: clip, solve, ground frames for plane and scale, first upward motion, touchdown
OLLIES = {
    "O2": ("thps34-pc-b", "thps34-pc-b_6842_f", [(6904, 6920)], 6845, 6886),
    "O3": ("thps34-pc-c", "thps34-pc-c_5590_f", [(5590, 5608)], 5609, 5651),
    "O4": ("thps34-pc-c", "thps34-pc-c_7186_f", [(7186, 7202)], 7203, 7241.5),
    "O5": ("thps34-pc-b", "thps34-pc-b_6590_f", [(6640, 6660)], 6598, 6637),
    "P1": ("thps12-pc-a", "thps12-pc-a_3930_f", [(3930, 3959)], 3960, 4000),
}
# id: clip, solve, ground frames (flat, for 'up' and scale), take-off at coping, coping coming down
VERTS = {
    "V1": ("thps34-pc-a", "thps34-pc-a_78_s1", [(78, 90)], 100.5, 170),
    "V3": ("thps34-pc-a", "thps34-pc-a_2232_s1", [(2232, 2244)], 2259.5, 2334),
    "V6": ("thps34-pc-b", "thps34-pc-b_8384_s1", [(8384, 8394)], 8404.5, 8509),
    "V7": ("thps34-pc-c", "thps34-pc-c_5246_s1", [(5246, 5252)], 5268.5, 5363),
    "V8": ("thps34-pc-c", "thps34-pc-c_6840_f", [(6840, 6852)], 6869.5, 6962),
    "W1": ("thps12-pc-a", "thps12-pc-a_676_f", [(676, 692)], 708, 791),
    "W4": ("thps12-pc-b", "thps12-pc-b_180_s1", [(180, 192)], 202.5, 305),
}
# V4 (thps34-pc-b 5200-5330), W5 (thps12-pc-b 530-676) and V2, V5, V9, V10, W2, W3, W6: the camera solve loses
# the ground before take-off (fast swing, plain ramp), so there is no scale and no direct height.


def med(x, k=5):
    y = x.copy()
    for i in range(len(x)):
        a, b = max(0, i - k // 2), min(len(x), i + k // 2 + 1)
        y[i] = np.median(x[a:b])
    return y


def prepare(clip, solve):
    sp, pp = os.path.join(SOL, solve + ".npz"), os.path.join(POS, clip + ".npz")
    if not (os.path.exists(sp) and os.path.exists(pp)):
        return None
    sol, pose, pts = W.load(sp), W.load(pp), W.load_pts(clip)
    idx = {int(a): k for k, a in enumerate(pose["frames"])}
    fr = np.array([int(x) for x in sol["frames"]])
    kp = np.array([pose["kp"][idx[k]] for k in fr])
    f, w, h = float(sol["f"]), float(sol["w"]), float(sol["h"])
    zs, zt = W.bone_depth(kp, f)
    # a limb that points towards or away from the camera looks short and gives too large a distance, so when the
    # two lengths disagree by more than 30 % the nearer estimate is used, otherwise their mean
    Z = med(np.where(np.maximum(zs, zt) / np.minimum(zs, zt) > 1.3, np.minimum(zs, zt), (zs + zt) / 2))
    foot = kp[:, W.FOOT].mean(1)
    q = np.stack([(foot[:, 0] - w / 2) / f, (foot[:, 1] - h / 2) / f, np.ones(len(fr))], 1)
    qw = np.einsum("ni,nij->nj", q, sol["R"])
    return dict(sol=sol, pose=pose, pts=pts, fr=fr, kp=kp, Z=Z, zs=zs, zt=zt, qw=qw, C=W.centers(sol), t=np.array([pts[k] for k in fr]))


def plane_scale(d, ground, win=((420, 130), (640, 220)), check=True):
    gs = np.array([W.in_ranges(int(k), ground) for k in d["fr"]])
    if not gs.any():
        return None
    chk = (d["C"][gs], d["Z"][gs][:, None] * d["qw"][gs])
    for wn in win:
        pl = W.fit_plane(d["sol"], d["pose"], ground=ground, win=wn, check=chk if check else None)
        if pl is not None and pl[2] >= 20:
            break
    if pl is None or pl[2] < 10:
        return None
    n, c = pl[0], pl[1]
    g = np.array([W.in_ranges(k, ground) for k in d["fr"]])
    s_each = (W.DECK - d["Z"][g] * (d["qw"][g] @ n)) / (d["C"][g] @ n - c)
    return n, c, float(np.median(s_each)), s_each, pl[2], pl[3]


def ollie(i, clip, solve, ground, rise, td, verbose=False):
    d = prepare(clip, solve)
    if d is None:
        return None
    ps = plane_scale(d, ground)
    if ps is None:
        return None
    n, c, s, each, k, N = ps
    H = s * (d["C"] @ n - c) + d["Z"] * (d["qw"] @ n) - W.DECK
    m = (d["fr"] >= rise + 1) & (d["fr"] <= td - 1)
    A = np.stack([np.ones(m.sum()), d["t"][m], d["t"][m] ** 2], 1)
    x, *_ = np.linalg.lstsq(A, H[m], rcond=None)
    tap = -x[1] / (2 * x[2])
    apex = float(x[0] + x[1] * tap + x[2] * tap ** 2)
    if verbose:
        for j in range(len(d["fr"])):
            print(f"   {d['fr'][j]} Z={d['Z'][j]:.2f} h={H[j]:.2f}")
    return dict(id=i, clip=clip, frames=[rise, td], apex_m=apex, apex_skater_heights=apex / W.STAND, gravity=float(-2 * x[2]), resid_m=float((H[m] - A @ x).std()),
                apex_frame=float(np.interp(tap, d["t"], d["fr"])), inliers=f"{k}/{N}", scale_spread=[float(each.min() / s), float(each.max() / s)], n=int(m.sum()))


def vert(i, clip, solve, ground, leave, cop, verbose=False):
    d = prepare(clip, solve)
    if d is None:
        return None
    ps = plane_scale(d, ground)
    if ps is None:
        return None
    n, c, s, each, k, N = ps
    P = s * d["C"] + d["Z"][:, None] * d["qw"]
    Y = P @ n - s * c - W.DECK
    at = lambda f0: float(np.median(Y[np.abs(d["fr"] - f0) <= 2.6]))
    y0, y1 = at(leave), at(cop)
    m = (d["fr"] >= leave) & (d["fr"] <= cop)
    A = np.stack([np.ones(m.sum()), d["t"][m], d["t"][m] ** 2], 1)
    ok = np.ones(m.sum(), bool)
    for _ in range(4):              # drop frames whose body-size distance is off (curled body): over 2.5 robust deviations
        x, *_ = np.linalg.lstsq(A[ok], Y[m][ok], rcond=None)
        r = Y[m] - A @ x
        mad = np.median(np.abs(r[ok])) * 1.4826 + 1e-6
        ok = np.abs(r) < 2.5 * max(mad, 0.1)
    tap = -x[1] / (2 * x[2])
    apex = float(x[0] + x[1] * tap + x[2] * tap ** 2)
    if verbose:
        for j in range(len(d["fr"])):
            print(f"   {d['fr'][j]} Z={d['Z'][j]:.2f} (shin {d['zs'][j]:.2f} torso {d['zt'][j]:.2f}) y={Y[j]:.2f}")
    return dict(id=i, clip=clip, frames=[leave, cop], coping_height_m=0.5 * (y0 + y1), y_leave=y0, y_cop=y1, apex_over_coping_fit_m=apex - 0.5 * (y0 + y1), apex_over_coping_sample_m=float(np.percentile(Y[m], 92)) - 0.5 * (y0 + y1),
                gravity=float(-2 * x[2]), resid_m=float((Y[m] - A @ x)[ok].std()), used=f"{int(ok.sum())}/{int(m.sum())}", inliers=f"{k}/{N}", scale_spread=[float(each.min() / s), float(each.max() / s)], n=int(m.sum()))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(ROOT, "work", "measure_games", "heights.json"))
    ap.add_argument("--only")
    ap.add_argument("-v", action="store_true")
    a = ap.parse_args()
    only = a.only.split(",") if a.only else None
    res = {"ollie": [], "vert": []}
    for k, v in OLLIES.items():
        if only and k not in only:
            continue
        r = ollie(k, *v, verbose=a.v)
        if r:
            res["ollie"].append(r)
            print(f"{k} {r['clip']} {r['frames']} apex {r['apex_m']:.2f} m = {r['apex_skater_heights']:.2f} skater heights, g {r['gravity']:.1f} m/s2, resid {r['resid_m']:.2f} m, plane {r['inliers']}, scale spread {r['scale_spread'][0]:.2f}-{r['scale_spread'][1]:.2f}")
        else:
            print(k, "no result")
    for k, v in VERTS.items():
        if only and k not in only:
            continue
        r = vert(k, *v, verbose=a.v)
        if r and (r["resid_m"] > 0.5 or abs(r["y_leave"] - r["y_cop"]) > 2.0):
            print(k, "rejected: track not smooth or take-off and re-entry heights disagree", {q: r[q] for q in ("resid_m", "y_leave", "y_cop")})
            r = None
        if r:
            res["vert"].append(r)
            print(f"{k} {r['clip']} {r['frames']} coping {r['coping_height_m']:.2f} m (leave {r['y_leave']:.2f}, cop {r['y_cop']:.2f}), apex over coping {r['apex_over_coping_fit_m']:.2f} m (fit) {r['apex_over_coping_sample_m']:.2f} m (samples), g {r['gravity']:.1f}, resid {r['resid_m']:.2f} m, plane {r['inliers']}, scale spread {r['scale_spread'][0]:.2f}-{r['scale_spread'][1]:.2f}")
        else:
            print(k, "no result")
    if not only:
        json.dump(res, open(a.out, "w"), indent=1)


if __name__ == "__main__":
    main()
