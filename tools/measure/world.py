#!/usr/bin/env python3
"""Metric numbers from one camera solve (sfm.py) plus the 2D pose of the skater (pose.py).

  world.py SOLVE.npz POSE.npz [--upright a-b] [--step-fit 12] [--json out.json]

What it does
  1. ground plane: RANSAC on the solved points whose picture position is near the
     skater's feet, normal kept within 8 degrees of perpendicular to the camera's
     horizontal axis (the game camera does not roll when the skater is on flat ground);
  2. where the skater is: the ray through the middle of his six foot keypoints
     (soles and deck are about 0.11 m above the ground) meets the plane raised by 0.11 m;
  3. scale: in --upright frames he stands straight, so the top of his head is
     1.80 m + 0.11 m above the plane on the vertical line through his feet.
     Without --upright the scale comes from his bone lengths in the picture
     (bone_scale), calibrated once on upright frames, see BONES below;
  4. prints ground speed, heading rate, camera distance, camera height, where the
     horizon is compared with his head, lateral offset.
All of it is per frame; the summary lines give median and 10-90 % range.
"""
import argparse
import json
import os
import sys
import numpy as np

FOOT = [20, 21, 22, 23, 24, 25]
DECK = 0.11      # soles above the ground, m
STAND = 1.80     # sole to top of head, m
SHIN, TORSO = 0.43, 0.69   # knee-ankle and neck-hip lengths of that skater, m

# picture length of a bone divided by the upright picture height (head top to sole), measured on
# upright frames of the same character and camera (see bone_table.json, made by --calibrate)
BONES = [(13, 15), (14, 16), (11, 13), (12, 14), (5, 11), (6, 12), (5, 7), (6, 8), (7, 9), (8, 10), (5, 6), (18, 19)]


def load(path):
    d = np.load(path)
    return {k: d[k] for k in d.files}


def rays(sol, i, uv):
    """unit-less world ray directions for pixel positions (n,2) in frame index i"""
    f = float(sol['f'])
    w, h = float(sol['w']), float(sol['h'])
    q = np.stack([(uv[:, 0] - w / 2) / f, (uv[:, 1] - h / 2) / f, np.ones(len(uv))], 1)
    return q @ sol['R'][i]          # R^T q  ==  q @ R


def centers(sol):
    return -np.einsum('nji,nj->ni', sol['R'], sol['t'])


def in_ranges(x, R):
    return R is None or any(a <= x <= b for a, b in R)


def fit_plane(sol, pose, win=(420, 130), iters=4000, seed=3, tol_deg=8.0, ground=None, thr_rel=0.006, check=None):
    """plane n.x = c near the feet. returns n (pointing to the cameras), c, inliers.
    ground = list of (a, b) frame ranges in which he rolls on that plane
    check = (camera centres, distance * ray to the feet) of those frames: reject planes on which his feet do not stay"""
    rng = np.random.default_rng(seed)
    C = centers(sol)
    gsel = np.array([in_ranges(int(n), ground) for n in sol['frames']])
    if not gsel.any():
        return None
    xax = sol['R'][gsel, 0, :]      # only frames on the ground: in vert airs the camera rolls
    up_cam = -sol['R'][gsel, 1, :].mean(0)
    up_cam /= np.linalg.norm(up_cam)
    idx = {int(n): k for k, n in enumerate(pose['frames'])}
    w, h = float(sol['w']), float(sol['h'])
    # points seen near the feet in at least one frame
    feet = {}
    for i, n in enumerate(sol['frames']):
        k = idx.get(int(n))
        if k is None or not in_ranges(int(n), ground):
            continue
        feet[i] = pose['kp'][k][FOOT].mean(0)
    use = np.zeros(len(sol['X']), bool)
    for c, p, uv in zip(sol['obs_c'], sol['obs_p'], sol['obs_uv']):
        if c in feet:
            u, v = uv[0] + w / 2, uv[1] + h / 2
            if abs(u - feet[c][0]) < win[0] and abs(v - feet[c][1]) < win[1]:
                use[p] = True
    P = sol['X'][use]
    if len(P) < 14:
        return None
    Cm = C[gsel].mean(0)
    # scale of the scene for the inlier distance: median distance camera -> points
    D = np.median(np.linalg.norm(P - Cm, axis=1))
    thr = thr_rel * D
    best = None
    for _ in range(iters):
        a, b, c = P[rng.choice(len(P), 3, replace=False)]
        n = np.cross(b - a, c - a)
        L = np.linalg.norm(n)
        if L < 1e-9:
            continue
        n /= L
        if n @ (Cm - a) < 0:
            n = -n
        if np.percentile(np.abs(xax @ n), 90) > np.sin(np.radians(tol_deg)):
            continue
        if n @ up_cam < 0.75:       # not a wall: within 41 degrees of the camera's up direction
            continue
        if check is not None:       # the scale that puts the feet on this plane must be the same in all frames
            sc = (DECK - check[1] @ n) / (check[0] @ n - n @ a)
            lo, mi, hi = np.percentile(sc, [10, 50, 90])
            if mi <= 0 or (hi - lo) / mi > 0.25:
                continue
        d = np.abs((P - a) @ n)
        k = int((d < thr).sum())
        if best is None or k > best[0]:
            best = (k, n, n @ a)
    if best is None:
        return None
    k, n, c = best
    for _ in range(5):
        inl = np.abs(P @ n - c) < thr
        Q = P[inl]
        m = Q.mean(0)
        _, _, Vt = np.linalg.svd(Q - m)
        n2 = Vt[-1]
        if n2 @ (Cm - m) < 0:
            n2 = -n2
        n, c = n2, n2 @ m
    inl = np.abs(P @ n - c) < thr
    return n, c, int(inl.sum()), len(P), thr


def hit_plane(C, d, n, c):
    s = (c - n @ C) / (d @ n)
    return C + s[..., None] * d if np.ndim(s) else C + s * d


def skater_track(sol, pose, n, c, unit, frames=None):
    """foot position on the (raised) plane per solved frame; unit = metres per solve unit (guess ok)"""
    C = centers(sol)
    idx = {int(a): k for k, a in enumerate(pose['frames'])}
    out = {}
    for i, fr in enumerate(sol['frames']):
        k = idx.get(int(fr))
        if k is None:
            continue
        kp, sc = pose['kp'][k], pose['score'][k]
        if sc[FOOT].mean() < 0.3:
            continue
        d = rays(sol, i, kp[FOOT].mean(0)[None])[0]
        out[int(fr)] = (i, hit_plane(C[i], d, n, c + DECK / unit))
    return out


def upright_unit(sol, pose, n, c, frames, unit0=1.0):
    """metres per solve unit from frames where the skater stands straight"""
    C = centers(sol)
    idx = {int(a): k for k, a in enumerate(pose['frames'])}
    unit = unit0
    vals = []
    for _ in range(4):
        vals = []
        for i, fr in enumerate(sol['frames']):
            if not (frames[0] <= fr <= frames[1]):
                continue
            kp = pose['kp'][idx[int(fr)]]
            d = rays(sol, i, kp[FOOT].mean(0)[None])[0]
            P = hit_plane(C[i], d, n, c + DECK / unit)
            # head ray meets the vertical line through P (closest approach)
            e = rays(sol, i, kp[17][None])[0]
            A = np.stack([n, -e], 1)
            s, *_ = np.linalg.lstsq(A, C[i] - P, rcond=None)
            vals.append(STAND / s[0])
        unit = float(np.median(vals))
    return unit, np.array(vals)


def bone_depth(kp, f):
    """depth (m) along the optical axis from the longer shin (0.43 m) and the neck-hip line (0.69 m).
    Both lengths were read on frames where the same character stands straight and is 1.80 m tall
    (thps34-pc-b 6656-6668), so they carry the same yardstick."""
    L = lambda i, j: np.linalg.norm(kp[:, i] - kp[:, j], axis=1)
    zs = f * SHIN / np.maximum(L(13, 15), L(14, 16))
    zt = f * TORSO / L(18, 19)
    return zs, zt


def bone_unit(sol, pose, n, c, frames=None, shin=True):
    """metres per solve unit from the size of the body in the picture (shin length) on ground frames"""
    C = centers(sol)
    idx = {int(a): k for k, a in enumerate(pose['frames'])}
    f, w, h = float(sol['f']), float(sol['w']), float(sol['h'])
    vals = []
    for i, fr in enumerate(sol['frames']):
        k = idx.get(int(fr))
        if k is None or not in_ranges(int(fr), frames):
            continue
        kp = pose['kp'][k][None]
        zs, zt = bone_depth(kp, f)
        Z = zs[0] if shin else 0.5 * (zs[0] + zt[0])
        foot = kp[0][FOOT].mean(0)
        qd = np.array([(foot[0] - w / 2) / f, (foot[1] - h / 2) / f, 1.0]) @ sol['R'][i]
        vals.append((DECK - Z * (qd @ n)) / (n @ C[i] - c))
    vals = np.array(vals)
    return float(np.median(vals)), vals


def smooth_fit(t, P, half):
    """local quadratic fit of positions -> position, velocity"""
    V = np.full_like(P, np.nan)
    Q = np.full_like(P, np.nan)
    for i in range(len(t)):
        m = np.abs(t - t[i]) <= half
        if m.sum() < 5:
            continue
        A = np.stack([np.ones(m.sum()), t[m] - t[i], (t[m] - t[i]) ** 2], 1)
        x, *_ = np.linalg.lstsq(A, P[m], rcond=None)
        Q[i], V[i] = x[0], x[1]
    return Q, V


def q(v):
    v = np.asarray(v, float)
    v = v[np.isfinite(v)]
    if len(v) == 0:
        return dict(median=None, p10=None, p90=None, n=0)
    return dict(median=float(np.median(v)), p10=float(np.percentile(v, 10)), p90=float(np.percentile(v, 90)), n=int(len(v)))


def analyse(sol, pose, pts, upright=None, unit=None, half=0.15, plane=None, verbose=True, ground=None, bones=False):
    pl = plane if plane is not None else fit_plane(sol, pose, ground=ground)
    if pl is None:
        return None
    n, c, ninl, ntot, thr = pl
    if unit is None:
        if upright is not None and not bones:
            unit, vals = upright_unit(sol, pose, n, c, upright)
        else:
            unit, vals = bone_unit(sol, pose, n, c, ground)
    C = centers(sol)
    tr = skater_track(sol, pose, n, c, unit)
    fr = np.array([k for k in sorted(tr) if in_ranges(k, ground)])
    t = np.array([pts[int(k)] for k in fr])
    P = np.array([tr[int(k)][1] for k in fr]) * unit
    ii = np.array([tr[int(k)][0] for k in fr])
    Q, V = smooth_fit(t, P, half)
    speed = np.linalg.norm(V - (V @ n)[:, None] * n, axis=1)
    # ground axes
    e1 = np.cross(n, [0.3, 0.5, 0.81])
    e1 /= np.linalg.norm(e1)
    e2 = np.cross(n, e1)
    head = np.arctan2(V @ e2, V @ e1)
    ok = np.isfinite(head)
    head[ok] = np.unwrap(head[ok])
    hr = np.full(len(t), np.nan)
    if ok.sum() > 6:
        _, dh = smooth_fit(t[ok], head[ok][:, None], half)
        hr[ok] = np.degrees(dh[:, 0])
    Cm = C[ii] * unit
    foot = P - DECK * n          # on the ground
    dv = Cm - foot
    camh = dv @ n                # camera above the ground under the skater
    hv = dv - camh[:, None] * n
    camd = np.linalg.norm(hv, axis=1)
    # lateral: skater offset from the optical axis, as picture x of his feet and hips
    idx = {int(a): k for k, a in enumerate(pose['frames'])}
    kps = np.array([pose['kp'][idx[int(k)]] for k in fr])
    w, h = float(sol['w']), float(sol['h'])
    px_h = kps[:, FOOT, 1].max(1) - kps[:, 17, 1]
    latx = (kps[:, 19, 0] - w / 2) / w
    # camera forward, horizon row, yaw and pitch
    fw = sol['R'][ii][:, 2, :]
    pitch = np.degrees(np.arcsin(np.clip(fw @ n, -1, 1)))   # negative looks down
    f = float(sol['f'])
    hor = h / 2 + f * np.tan(np.radians(pitch))            # picture row of the horizon
    headrow = kps[:, 17, 1]
    yaw = np.unwrap(np.arctan2(fw @ e2, fw @ e1))
    _, dy = smooth_fit(t, yaw[:, None], half)
    # angle between camera forward (ground) and direction of travel
    ang = np.degrees((yaw - head + np.pi) % (2 * np.pi) - np.pi)
    # camera distance along the travel direction vs sideways
    vd = V / np.linalg.norm(V, axis=1, keepdims=True)
    behind = -np.einsum('ni,ni->n', hv, vd)
    side = np.einsum('ni,ni->n', hv, np.cross(n, vd))
    res = dict(frames=fr, t=t, P=P, Q=Q, V=V, speed=speed, heading=np.degrees(head), heading_rate=hr, cam_h=camh, cam_d=camd,
               px_h=px_h, latx=latx, pitch=pitch, horizon=hor, headrow=headrow, yaw=np.degrees(yaw), yaw_rate=np.degrees(dy[:, 0]),
               cam_travel=ang, behind=behind, side=side, unit=unit, n=n, c=c, ninl=ninl, ntot=ntot, e1=e1, e2=e2,
               footrow=kps[:, FOOT, 1].max(1), cam3=np.linalg.norm(Cm - (foot + 0.95 * n), axis=1), C=Cm)
    if verbose:
        print(f"plane inliers {ninl}/{ntot}, unit {unit:.4f} m, frames {fr[0]}-{fr[-1]} ({len(fr)})")
        for k in ('speed', 'heading_rate', 'cam_d', 'cam_h', 'cam3', 'pitch', 'horizon', 'headrow', 'footrow', 'px_h', 'latx', 'yaw_rate', 'cam_travel', 'behind', 'side'):
            s = q(res[k])
            if s['n']:
                print(f"  {k:13s} median {s['median']:8.3f}   p10 {s['p10']:8.3f}   p90 {s['p90']:8.3f}")
    return res


def ground_range(sol, pose, n, c, unit, a, b, pts):
    tr = skater_track(sol, pose, n, c, unit)
    fr = np.array([k for k in sorted(tr) if a <= k <= b])
    if len(fr) == 0:
        return fr, np.zeros(0), np.zeros((0, 3))
    return fr, np.array([pts[int(k)] for k in fr]), np.array([tr[int(k)][1] for k in fr])


def air_heights(sol, pose, pts, plane, unit, leave, td, pre=14, post=14):
    """height of the board above the ground plane while he is in the air.

    Straight path at constant speed between the take-off and landing points on the
    plane (both extrapolated from the rolling frames next to them); for each frame
    the height is where the ray through his feet passes the vertical line over that
    point. Units: metres."""
    n, c = plane[0], plane[1]
    C = centers(sol)
    idx = {int(a): k for k, a in enumerate(pose['frames'])}
    fa, ta, Pa = ground_range(sol, pose, n, c, unit, leave - pre, leave - 1, pts)
    fb, tb, Pb = ground_range(sol, pose, n, c, unit, td + 1, td + post, pts)

    def tf(x):
        a = int(np.floor(x))
        return pts[a] + (x - a) * (pts[a + 1] - pts[a])
    tl, tt = tf(leave), tf(td)

    def at(t, P, t0):
        if len(t) >= 3:
            A = np.stack([np.ones(len(t)), t - t0], 1)
            x, *_ = np.linalg.lstsq(A, P, rcond=None)
            return x[0]
        return P.mean(0)
    P0, P1 = at(ta, Pa, tl), at(tb, Pb, tt)
    out = []
    for i, fr in enumerate(sol['frames']):
        fr = int(fr)
        if fr < leave - 8 or fr > td + 8:
            continue
        s = (pts[fr] - tl) / (tt - tl)
        B = P0 + s * (P1 - P0)
        kp, sc = pose['kp'][idx[fr]], pose['score'][idx[fr]]
        e = rays(sol, i, kp[FOOT].mean(0)[None])[0]
        A = np.stack([n, -e], 1)
        x, *_ = np.linalg.lstsq(A, C[i] - B, rcond=None)
        miss = np.linalg.norm(B + x[0] * n - (C[i] + x[1] * e)) * unit
        # separately the two ankles, for the pitch of the board
        out.append((fr, x[0] * unit, miss, np.dot(C[i] - B, n) * unit))
    L = np.linalg.norm(P1 - P0) * unit
    return np.array(out), dict(dist=L, speed=L / (tt - tl), n_before=len(ta), n_after=len(tb))


def load_pts(clip):
    here = os.path.dirname(os.path.abspath(__file__))
    p = os.path.join(here, '..', '..', 'work', 'measure_games', 'frames', clip, 'pts.csv')
    return {int(a): float(b) for a, b in (l.strip().split(',') for l in open(p))}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("solve")
    ap.add_argument("pose")
    ap.add_argument("--upright", help="a-b frames where he stands straight (sets the scale)")
    ap.add_argument("--unit", type=float, help="metres per solve unit, if known")
    ap.add_argument("--half", type=float, default=0.15, help="half window of the local fit, s")
    ap.add_argument("--csv")
    ap.add_argument("--ground", help="a-b,c-d frames in which he rolls on one plane (default all)")
    ap.add_argument("--bones", action="store_true", help="scale from the shin length instead of --upright")
    a = ap.parse_args()
    sol, pose = load(a.solve), load(a.pose)
    clip = os.path.splitext(os.path.basename(a.pose))[0]
    pts = load_pts(clip)
    up = tuple(int(v) for v in a.upright.split('-')) if a.upright else None
    gr = [tuple(int(v) for v in r.split('-')) for r in a.ground.split(',')] if a.ground else None
    r = analyse(sol, pose, pts, up, a.unit, a.half, ground=gr, bones=a.bones)
    if r is None:
        sys.exit("no plane")
    if a.csv:
        with open(a.csv, 'w') as f:
            ks = ['frames', 't', 'speed', 'heading', 'heading_rate', 'cam_d', 'cam_h', 'pitch', 'horizon', 'headrow', 'px_h', 'latx', 'yaw', 'yaw_rate', 'cam_travel']
            f.write(','.join(ks) + '\n')
            for i in range(len(r['frames'])):
                f.write(','.join(f"{r[k][i]:.4f}" for k in ks) + '\n')


if __name__ == "__main__":
    main()
