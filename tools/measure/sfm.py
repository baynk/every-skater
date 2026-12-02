#!/usr/bin/env python3
"""Camera solve for a short window of game footage (structure from motion).

  sfm.py CLIPDIR --from 5000 --to 5060 --step 2 [--fov 60] [--out solve.npz]
         [--mask x,y,w,h ...]  fractions of the frame to ignore (HUD, skater)

What it does
  1. tracks corners through the window (pyramidal LK, forward-backward checked),
  2. solves camera poses and 3D points from a guessed focal length,
  3. bundle-adjusts poses, points and ONE shared focal length (own sparse LM,
     Schur complement, Huber weights), no lens distortion, centred optical axis,
  4. reports focal length / field of view with its 1-sigma from the normal
     matrix, reprojection error, and how much the camera turned (a pure forward
     move cannot fix the focal length; a turn can).
The solve is in arbitrary units. scale it with a known length (see world.py).
"""
import argparse
import os
import sys
import numpy as np
import cv2


def load_gray(d, n):
    im = cv2.imread(os.path.join(d, f"{n:06d}.jpg"), cv2.IMREAD_GRAYSCALE)
    return im


DEFAULT_MASKS = [  # HUD boxes in the THPS clips, plus the box the skater lives in
    (0.0, 0.0, 0.16, 0.14), (0.44, 0.0, 0.12, 0.10), (0.93, 0.0, 0.07, 0.2),
    (0.40, 0.30, 0.22, 0.62), (0.25, 0.78, 0.5, 0.17),
]


def make_mask(shape, rects):
    h, w = shape
    m = np.full((h, w), 255, np.uint8)
    for x, y, rw, rh in rects:
        m[int(y * h):int((y + rh) * h), int(x * w):int((x + rw) * w)] = 0
    b = 6
    m[:b] = 0
    m[-b:] = 0
    m[:, :b] = 0
    m[:, -b:] = 0
    return m


def track(d, frames, rects, max_feats=1500, verbose=True):
    g0 = load_gray(d, frames[0])
    if g0 is None:
        sys.exit("no frame %d" % frames[0])
    mask = make_mask(g0.shape, rects)
    obs = {}  # id -> list of (frame index, u, v)
    nid = 0

    def detect(gray, existing, need):
        nonlocal nid
        m = mask.copy()
        for p in existing:
            cv2.circle(m, (int(p[0]), int(p[1])), 9, 0, -1)
        c = cv2.goodFeaturesToTrack(gray, need, 0.004, 9, mask=m, blockSize=5)
        return np.zeros((0, 2), np.float32) if c is None else c.reshape(-1, 2)

    clahe = cv2.createCLAHE(2.0, (8, 8))
    prev = clahe.apply(g0)
    pts = detect(prev, [], max_feats)
    ids = np.arange(len(pts))
    nid = len(pts)
    for i, p in zip(ids, pts):
        obs[i] = [(0, float(p[0]), float(p[1]))]
    lk = dict(winSize=(21, 21), maxLevel=4,
              criteria=(cv2.TERM_CRITERIA_EPS | cv2.TERM_CRITERIA_COUNT, 30, 0.01))
    for k in range(1, len(frames)):
        cur = load_gray(d, frames[k])
        if cur is None:
            break
        cur = clahe.apply(cur)
        if len(pts) == 0:
            break
        p1, st, _ = cv2.calcOpticalFlowPyrLK(prev, cur, pts.astype(np.float32).reshape(-1, 1, 2), None, **lk)
        p0r, st2, _ = cv2.calcOpticalFlowPyrLK(cur, prev, p1, None, **lk)
        p1 = p1.reshape(-1, 2)
        fb = np.linalg.norm(p0r.reshape(-1, 2) - pts, axis=1)
        h, w = cur.shape
        inside = (p1[:, 0] > 4) & (p1[:, 0] < w - 5) & (p1[:, 1] > 4) & (p1[:, 1] < h - 5)
        ok = (st.ravel() == 1) & (st2.ravel() == 1) & (fb < 0.8) & inside
        xi = np.clip(p1[:, 0].astype(int), 0, w - 1)
        yi = np.clip(p1[:, 1].astype(int), 0, h - 1)
        ok &= mask[yi, xi] > 0
        # epipolar check between the two frames
        if ok.sum() > 30:
            F, inl = cv2.findFundamentalMat(pts[ok], p1[ok], cv2.USAC_MAGSAC, 1.2, 0.999, 2000)
            if inl is not None:
                idx = np.where(ok)[0]
                ok[idx[inl.ravel() == 0]] = False
        pts = p1[ok]
        ids = ids[ok]
        for i, p in zip(ids, pts):
            obs[i].append((k, float(p[0]), float(p[1])))
        if len(pts) < max_feats * 0.8:
            new = detect(cur, pts, max_feats - len(pts))
            nids = np.arange(nid, nid + len(new))
            nid += len(new)
            for i, p in zip(nids, new):
                obs[i] = [(k, float(p[0]), float(p[1]))]
            pts = np.vstack([pts, new]) if len(new) else pts
            ids = np.concatenate([ids, nids]) if len(new) else ids
        prev = cur
    obs = {i: o for i, o in obs.items() if len(o) >= 4}
    if verbose:
        ln = [len(o) for o in obs.values()]
        print("tracks", len(obs), "mean length", np.mean(ln) if ln else 0)
    return obs, g0.shape


def rodr(w):
    return cv2.Rodrigues(np.asarray(w, float).reshape(3, 1))[0]


def exp_so3(W):
    th = np.linalg.norm(W, axis=1)
    out = np.zeros((len(W), 3, 3))
    for i in range(len(W)):
        out[i] = rodr(W[i]) if th[i] > 0 else np.eye(3)
    return out


def skew(v):
    z = np.zeros(len(v))
    return np.stack([np.stack([z, -v[:, 2], v[:, 1]], 1),
                     np.stack([v[:, 2], z, -v[:, 0]], 1),
                     np.stack([-v[:, 1], v[:, 0], z], 1)], 1)


def bundle(R, t, X, f, ci, pi, uv, iters=40, huber=1.0, free_f=True, fixed_cam=0, verbose=False):
    """LM bundle adjustment. uv are centred pixel coords. returns updated values and stats."""
    nc, npt = len(R), len(X)
    lam = 1e-3

    def project(R, t, X, f):
        Xc = np.einsum('nij,nj->ni', R[ci], X[pi]) + t[ci]
        z = Xc[:, 2]
        z = np.where(np.abs(z) < 1e-6, 1e-6, z)
        pr = f * Xc[:, :2] / z[:, None]
        return Xc, z, pr

    def cost(R, t, X, f):
        Xc, z, pr = project(R, t, X, f)
        r = pr - uv
        e = np.linalg.norm(r, axis=1)
        w = np.where(e <= huber, 1.0, huber / np.maximum(e, 1e-9))
        c = np.where(e <= huber, 0.5 * e ** 2, huber * (e - 0.5 * huber)).sum()
        return c, r, e, w, Xc, z

    c, r, e, w, Xc, z = cost(R, t, X, f)
    for it in range(iters):
        RX = Xc - t[ci]
        N = len(ci)
        A = np.zeros((N, 2, 3))
        A[:, 0, 0] = f / z
        A[:, 0, 2] = -f * Xc[:, 0] / z ** 2
        A[:, 1, 1] = f / z
        A[:, 1, 2] = -f * Xc[:, 1] / z ** 2
        Jw = -np.einsum('nij,njk->nik', A, skew(RX))
        Jc = np.concatenate([Jw, A], axis=2)  # N,2,6
        Jp = np.einsum('nij,njk->nik', A, R[ci])  # N,2,3
        Jf = (Xc[:, :2] / z[:, None])[:, :, None]  # N,2,1
        sw = w[:, None, None]
        nC = 6 * nc + 1
        H = np.zeros((nC, nC))
        b = np.zeros(nC)
        JtJ = np.einsum('nij,nik->njk', Jc * sw, Jc)
        Jtr = np.einsum('nij,ni->nj', Jc * sw, r)
        Hcc = np.zeros((nc, 6, 6))
        np.add.at(Hcc, ci, JtJ)
        bc = np.zeros((nc, 6))
        np.add.at(bc, ci, Jtr)
        Hcf = np.zeros((nc, 6))
        np.add.at(Hcf, ci, np.einsum('nij,ni->nj', Jc * sw, Jf[:, :, 0]))
        Hff = (w[:, None] * Jf[:, :, 0] ** 2).sum()
        bf = (w[:, None] * Jf[:, :, 0] * r).sum()
        Hpp = np.zeros((npt, 3, 3))
        np.add.at(Hpp, pi, np.einsum('nij,nik->njk', Jp * sw, Jp))
        bp = np.zeros((npt, 3))
        np.add.at(bp, pi, np.einsum('nij,ni->nj', Jp * sw, r))
        Wcp = np.einsum('nij,nik->njk', Jc * sw, Jp)  # N,6,3
        Wfp = np.einsum('ni,nik->nk', Jf[:, :, 0] * w[:, None], Jp)  # N,3
        Fp = np.zeros((npt, 3))
        np.add.at(Fp, pi, Wfp)
        while True:
            Hl = Hpp.copy()
            for k in range(3):
                Hl[:, k, k] *= (1 + lam)
                Hl[:, k, k] += 1e-9
            Hi = np.linalg.inv(Hl)
            H[:] = 0
            for i in range(nc):
                H[6 * i:6 * i + 6, 6 * i:6 * i + 6] = Hcc[i]
                H[6 * i:6 * i + 6, -1] = Hcf[i]
                H[-1, 6 * i:6 * i + 6] = Hcf[i]
            H[-1, -1] = Hff
            dg = np.arange(nC)
            H[dg, dg] *= (1 + lam)
            H[dg, dg] += 1e-9
            b[:6 * nc] = bc.ravel()
            b[-1] = bf
            # dense W: cams x points blocks (one obs per cam/pt)
            Wd = np.zeros((nC, npt, 3))
            for k in range(6):
                np.add.at(Wd, (6 * ci + k, pi), Wcp[:, k, :])
            Wd[-1] = Fp
            WHi = np.einsum('apk,pkl->apl', Wd, Hi)
            S = H - np.einsum('apl,bpl->ab', WHi, Wd, optimize=True)
            rhs = b - np.einsum('apl,pl->a', WHi, bp)
            keep = np.ones(nC, bool)
            keep[6 * fixed_cam:6 * fixed_cam + 6] = False
            if not free_f:
                keep[-1] = False
            kk = np.where(keep)[0]
            try:
                d = np.zeros(nC)
                d[kk] = np.linalg.solve(S[np.ix_(kk, kk)], -rhs[kk])
            except np.linalg.LinAlgError:
                lam *= 10
                continue
            dp = -np.einsum('pij,pj->pi', Hi, bp + np.einsum('apk,a->pk', Wd, d))
            dc = d[:-1].reshape(nc, 6)
            Rn = np.einsum('nij,njk->nik', exp_so3(dc[:, :3]), R)
            tn = t + dc[:, 3:]
            Xn = X + dp
            fn = f + d[-1]
            if fn <= 50:
                lam *= 10
                if lam > 1e8:
                    break
                continue
            cn, rn, en, wn, Xcn, zn = cost(Rn, tn, Xn, fn)
            if cn < c:
                rel = (c - cn) / c
                R, t, X, f, c, r, e, w, Xc, z = Rn, tn, Xn, fn, cn, rn, en, wn, Xcn, zn
                lam = max(lam / 5, 1e-9)
                break
            lam *= 5
            if lam > 1e8:
                rel = 0
                break
        if verbose:
            print(it, c, f, lam, np.median(e))
        if lam > 1e8 or rel < 1e-7:
            break
    # covariance of f from the undamped Schur system
    Hl = Hpp + np.eye(3) * 1e-9
    Hi = np.linalg.inv(Hl)
    H[:] = 0
    for i in range(nc):
        H[6 * i:6 * i + 6, 6 * i:6 * i + 6] = Hcc[i]
        H[6 * i:6 * i + 6, -1] = Hcf[i]
        H[-1, 6 * i:6 * i + 6] = Hcf[i]
    H[-1, -1] = Hff
    WHi = np.einsum('apk,pkl->apl', Wd, Hi)
    S = H - np.einsum('apl,bpl->ab', WHi, Wd, optimize=True)
    keep = np.ones(nC, bool)
    keep[6 * fixed_cam:6 * fixed_cam + 6] = False
    kk = np.where(keep)[0]
    sig2 = float((w * e ** 2).sum() / max(1, 2 * len(ci) - 6 * nc - 3 * npt))
    try:
        Cv = np.linalg.pinv(S[np.ix_(kk, kk)])
        sf = float(np.sqrt(max(0, Cv[-1, -1]) * sig2))
    except np.linalg.LinAlgError:
        sf = float('nan')
    return R, t, X, f, e, sf


def triangulate(R, t, f, obs_list):
    """obs_list: list of (cam, u, v) centred. linear DLT."""
    A = []
    for c, u, v in obs_list:
        P = np.hstack([R[c], t[c][:, None]])
        A.append(u / f * P[2] - P[0])
        A.append(v / f * P[2] - P[1])
    _, _, Vt = np.linalg.svd(np.asarray(A))
    X = Vt[-1]
    if abs(X[3]) < 1e-12:
        return None
    return X[:3] / X[3]


def solve(d, frames, rects, fov=60.0, max_feats=1500, verbose=True, obs_shape=None, fixed_f=None):
    obs, shape = obs_shape if obs_shape else track(d, frames, rects, max_feats, verbose)
    h, w = shape
    cx, cy = w / 2.0, h / 2.0
    f = fixed_f if fixed_f else 0.5 * h / np.tan(np.radians(fov) / 2)
    n = len(frames)
    # per-frame lookup
    per = [dict() for _ in range(n)]
    for i, o in obs.items():
        for k, u, v in o:
            per[k][i] = (u - cx, v - cy)
    # choose init pair: frame 0 with the farthest frame that still shares many tracks
    best = None
    for a in range(0, max(1, n - 4), max(1, n // 8)):
        for b in range(a + 3, n):
            common = [i for i in per[a] if i in per[b]]
            if len(common) < 60:
                break
            pa = np.array([per[a][i] for i in common])
            pb = np.array([per[b][i] for i in common])
            par = np.median(np.linalg.norm(pa - pb, axis=1))
            K = np.array([[f, 0, 0], [0, f, 0], [0, 0, 1.0]])
            # parallax beyond a homography = real depth information
            Hm, inl = cv2.findHomography(pa, pb, cv2.RANSAC, 2.0)
            ratio = 1 - (inl.sum() / len(common) if inl is not None else 1)
            score = len(common) ** 0.5 * min(par, 80) * (0.05 + ratio)
            if best is None or score > best[0]:
                best = (score, a, b, common)
    if best is None:
        return None
    _, a, b, common = best
    K = np.array([[f, 0, 0], [0, f, 0], [0, 0, 1.0]])
    pa = np.array([per[a][i] for i in common])
    pb = np.array([per[b][i] for i in common])
    E, inl = cv2.findEssentialMat(pa, pb, K, cv2.USAC_MAGSAC, 0.9999, 1.0)
    if E is None:
        return None
    E = E[:3]
    _, Rr, tr, m2 = cv2.recoverPose(E, pa, pb, K, mask=inl.copy())
    R = [None] * n
    t = [None] * n
    R[a], t[a] = np.eye(3), np.zeros(3)
    R[b], t[b] = Rr, tr.ravel()
    X = {}

    def try_tri():
        for i, o in obs.items():
            if i in X:
                continue
            ol = [(k, u - cx, v - cy) for k, u, v in o if R[k] is not None]
            if len(ol) < 2:
                continue
            p = triangulate(R, t, f, ol)
            if p is None:
                continue
            ok = True
            errs = []
            for k, u, v in ol:
                q = R[k] @ p + t[k]
                if q[2] <= 1e-4:
                    ok = False
                    break
                errs.append(np.hypot(f * q[0] / q[2] - u, f * q[1] / q[2] - v))
            if ok and np.mean(errs) < 3.0:
                X[i] = p

    try_tri()
    if len(X) < 25:
        return None
    order = sorted([k for k in range(n) if k not in (a, b)], key=lambda k: min(abs(k - a), abs(k - b)) if not (a < k < b) else 0)
    for k in order:
        common = [i for i in per[k] if i in X]
        if len(common) < 12:
            continue
        P3 = np.array([X[i] for i in common])
        P2 = np.array([per[k][i] for i in common])
        ok, rv, tv, inl = cv2.solvePnPRansac(P3, P2, K, None, reprojectionError=4.0, iterationsCount=500, flags=cv2.SOLVEPNP_EPNP)
        if not ok or inl is None or len(inl) < 10:
            continue
        ok, rv, tv = cv2.solvePnP(P3[inl.ravel()], P2[inl.ravel()], K, None, rv, tv, True)
        R[k], t[k] = rodr(rv), tv.ravel()
        try_tri()
    posed = [k for k in range(n) if R[k] is not None]
    remap = {k: j for j, k in enumerate(posed)}
    pid = list(X.keys())
    pmap = {i: j for j, i in enumerate(pid)}

    def gather(R, t, X, f, thr):
        ci, pi, uv = [], [], []
        for i in pid:
            for k, u, v in obs[i]:
                if k not in remap:
                    continue
                q = R[remap[k]] @ X[pmap[i]] + t[remap[k]]
                if q[2] <= 1e-4:
                    continue
                er = np.hypot(f * q[0] / q[2] - (u - cx), f * q[1] / q[2] - (v - cy))
                if er < thr:
                    ci.append(remap[k])
                    pi.append(pmap[i])
                    uv.append((u - cx, v - cy))
        ci, pi, uv = np.array(ci), np.array(pi), np.array(uv)
        # points need >= 4 observations
        cnt = np.bincount(pi, minlength=len(pid))
        good = cnt[pi] >= 4
        return ci[good], pi[good], uv[good]

    Ra = np.array([R[k] for k in posed])
    ta = np.array([t[k] for k in posed])
    Xa = np.array([X[i] for i in pid])
    for thr, iters in ((8.0, 15), (3.0, 20), (1.8, 30)):
        ci, pi, uv = gather(Ra, ta, Xa, f, thr)
        if len(ci) < 200:
            return None
        used = np.unique(pi)
        m = -np.ones(len(Xa), int)
        m[used] = np.arange(len(used))
        Xs = Xa[used]
        Ra, ta, Xs, f, e, sf = bundle(Ra, ta, Xs, f, ci, m[pi], uv, iters=iters, free_f=(fixed_f is None))
        Xa[used] = Xs
        # normalise scale: mean camera step = fixed
        C = -np.einsum('nji,nj->ni', Ra, ta)
        sc = np.linalg.norm(C[-1] - C[0])
        if sc > 1e-9:
            s = 10.0 / sc
            Xa *= s
            ta *= s
    ci, pi, uv = gather(Ra, ta, Xa, f, 1.8)
    used = np.unique(pi)
    Xc = np.einsum('nij,nj->ni', Ra[ci], Xa[pi]) + ta[ci]
    err = np.linalg.norm(f * Xc[:, :2] / Xc[:, 2:3] - uv, axis=1)
    # camera turn
    rel = Ra[-1] @ Ra[0].T
    turn = np.degrees(np.arccos(np.clip((np.trace(rel) - 1) / 2, -1, 1)))
    res = dict(frames=np.array([frames[k] for k in posed]), R=Ra, t=ta, X=Xa[used], f=f, sf=sf,
               w=w, h=h, rms=float(np.sqrt((err ** 2).mean())), npts=len(used), nobs=len(ci), turn=float(turn),
               vfov=float(2 * np.degrees(np.arctan(h / 2 / f))), hfov=float(2 * np.degrees(np.arctan(w / 2 / f))))
    # mean image position of each used point, for picking ground points later
    uvm = {}
    for c, p, q in zip(ci, pi, uv):
        uvm.setdefault(p, []).append((c, q[0], q[1]))
    res['obs_c'] = ci
    res['obs_p'] = np.searchsorted(used, pi)
    res['obs_uv'] = uv
    if verbose:
        dv = np.degrees(2 * np.arctan(h / 2 / (f - sf)) - 2 * np.arctan(h / 2 / (f + sf))) / 2 if sf == sf and sf < f else float('nan')
        print(f"frames {frames[0]}-{frames[-1]} posed {len(posed)}/{n}  f={f:.0f}px sf={sf:.1f}  vFOV={res['vfov']:.1f} (+-{dv:.1f})  hFOV={res['hfov']:.1f}  rms={res['rms']:.2f}px  pts={len(used)} obs={len(ci)} turn={turn:.1f}deg")
    return res


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("dir")
    ap.add_argument("--from", dest="a", type=int, required=True)
    ap.add_argument("--to", dest="b", type=int, required=True)
    ap.add_argument("--step", type=int, default=2)
    ap.add_argument("--fov", type=float, default=60.0)
    ap.add_argument("--fixf", type=float, help="fix the focal length (px at 1280 wide)")
    ap.add_argument("--single", action="store_true", help="one start (--fov) only, focal length still free")
    ap.add_argument("--feats", type=int, default=1200)
    ap.add_argument("--mask", action="append", default=[])
    ap.add_argument("--nomask", action="store_true")
    ap.add_argument("--out")
    a = ap.parse_args()
    rects = [] if a.nomask else list(DEFAULT_MASKS)
    for m in a.mask:
        rects.append(tuple(float(v) for v in m.split(",")))
    cv2.setNumThreads(2)
    cv2.setRNGSeed(7)
    frames = list(range(a.a, a.b + 1, a.step))
    obs_shape = track(a.dir, frames, rects, a.feats)
    best = None
    for fov in ([a.fov] if (a.fixf or a.single) else [a.fov, a.fov - 15, a.fov + 15]):
        r = solve(a.dir, frames, rects, fov, obs_shape=obs_shape, fixed_f=a.fixf)
        if r is None:
            print("start fov", fov, "failed")
            continue
        score = (-r['npts'] * len(r['frames']), r['rms'])
        if best is None or score < best[0]:
            best = (score, r)
    if best and a.out:
        os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
        np.savez(a.out, **best[1])
        print("saved", a.out)


if __name__ == "__main__":
    main()
