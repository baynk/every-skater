#!/usr/bin/env python3
"""Stage 4: the game meshes, in the bind pose, with weights and corrective shapes.

  .venv/bin/python -I tools/char/hero/compose.py PRESET

Reads the drapes, body, head and props from work/hero/<preset> and writes parts.npz there:
for every part  <p>_v <p>_n <p>_f <p>_uv <p>_W (dense, all bones) and morphs <p>_m_<name> (position) / <p>_mn_<name> (normal);
for the cloth parts also what paint.py needs to bake (fine mesh in the same UV space).
"""
import json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree
import cloth as C, patterns as PT, rigmath as R, meshutil as M, collide
preset = sys.argv[1]
OUT = collide.init(preset)
col = collide.Collider()
J, names = col.J, list(col.names); NB = len(names); ix = names.index
BONES = names + ["Jaw", "LeftEye", "RightEye"]
bind = R.BIND; broot = np.array([0, 0, R.ground_root(J, bind)]); GB = R.fk(J, bind, 1, broot)
body = R.skin(col.v, col.W, names, J, GB); bodyn = C.vertex_normals(body, col.t)
out = {"bones": np.array(BONES)}
H_TROUSERS, H_TEE = .0172, .0168
POSED = {}


def col_shift(pose, file):
    return 0.0


def pose_map(pose):
    """Per bone rotation and translation taking bind-pose points to the given pose."""
    root = np.array([0, 0, R.ground_root(J, pose)]); G = R.fk(J, pose, 1, root)
    A, T = [], []
    for n in names:
        Rm = G[n][0] @ GB[n][0].T; A.append(Rm); T.append(G[n][1] - Rm @ GB[n][1])
    return np.array(A), np.array(T), root


def lbs(v, W, pose):
    A, T, _ = pose_map(pose)
    B = np.einsum("vb,bij->vij", W[:, :NB], A); t = W[:, :NB] @ T
    return np.einsum("vij,vj->vi", B, v) + t, B, t


def unskin(x, n, W, pose, v0, clampd=.14):
    """Bind-pose positions and normals that skin to x, n in the given pose (regularised towards v0)."""
    A, T, _ = pose_map(pose)
    B = np.einsum("vb,bij->vij", W[:, :NB], A); t = W[:, :NB] @ T
    lam = .02
    BtB = np.einsum("vki,vkj->vij", B, B) + lam * np.eye(3)
    rhs = np.einsum("vki,vk->vi", B, x - t - np.einsum("vij,vj->vi", B, v0))
    d = np.linalg.solve(BtB, rhs[:, :, None])[:, :, 0]
    l = np.linalg.norm(d, axis=1, keepdims=True); d = d * np.minimum(1, clampd / np.maximum(l, 1e-9))
    U, _, Vt = np.linalg.svd(B); Rm = U @ Vt
    nb_ = np.einsum("vji,vj->vi", Rm, n)
    return d, nb_


def near_weights(x, allow, k=14):
    """Inverse-distance body weights using only body points that mostly belong to the allowed bones."""
    a = np.zeros(NB, bool); a[[ix(n) for n in allow]] = True
    ok = np.where(col.use & (col.W[:, a].sum(1) > .6))[0]
    d, i = cKDTree(body[ok]).query(x, k=k)
    w = 1 / (d + .004) ** 2; w /= w.sum(1, keepdims=True)
    W = np.einsum("vk,vkb->vb", w, col.W[ok][i]); W[:, ~a] = 0
    return W / W.sum(1, keepdims=True)


def cap(W, bone, mx, to):
    ex = np.maximum(W[:, ix(bone)] - mx, 0); W[:, ix(bone)] -= ex; W[:, ix(to)] += ex


def layout(g, rows, margin=.022):
    """Place panels in rows in a square; returns per-vertex uv (v up) and metres per unit."""
    pos, y, wmax = {}, margin, 0
    for r in rows:
        x, h = margin, 0
        for n in r:
            q = g.uv[g.pid == g.order.index(n)]; mn, mx = q.min(0), q.max(0)
            pos[n] = (x - mn[0], y + mx[1]); x += mx[0] - mn[0] + margin; h = max(h, mx[1] - mn[1])
        wmax = max(wmax, x); y += h + margin
    size = max(wmax, y)

    def f(uv, pid):
        o = np.array([pos[n] for n in g.order])[pid]
        return np.c_[(uv[:, 0] + o[:, 0]) / size, 1 - (o[:, 1] - uv[:, 1]) / size]
    return f, size


def seam_fade(g, near=.003, far=.026):
    """0 at seams and edges, 1 further in: creases die out into the stitching."""
    d = np.full(len(g.uv), 9.0)
    for n in g.order:
        m = g.pid == g.order.index(n)
        out_ = np.concatenate([C.resample(q, max(20, int(C.length(q) / .003))) for _, q in g.panels[n].edges])
        d[m] = cKDTree(out_).query(g.uv[m])[0]
    t = np.clip((d - near) / (far - near), 0, 1)
    return t * t * (3 - 2 * t)


def surface(x, tri):
    """Points and normals spread over a mesh."""
    n = M.normals(x, tri); c = x[tri].mean(1); cn = n[tri].mean(1); cn /= np.maximum(np.linalg.norm(cn, axis=1, keepdims=True), 1e-9)
    return np.r_[x, c], np.r_[n, cn]


def push_out(x, tri, A, sx, sn, clear, reach=.030, cap=.032, rounds=10, mask=None, tree=None):
    """Move cloth x outside a surface (points sx, normals sn) by at least clear, smoothly. Returns displacement."""
    tree = cKDTree(sx) if tree is None else tree; disp = np.zeros_like(x); tn = M.normals(x, tri)
    ztop = sx[:, 2].max()
    for _ in range(rounds):
        d, i = tree.query(x + disp, k=4)
        w_ = 1 / (d + .002) ** 2; w_ /= w_.sum(1, keepdims=True)
        n = (sn[i] * w_[:, :, None]).sum(1); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        agree = (n * tn).sum(1)
        n = n * .5 + tn * .5; n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        sd = ((x[:, None] + disp[:, None] - sx[i]) * sn[i]).sum(2)
        need = clear - (sd * w_).sum(1)
        bad = (need > 0) & (d[:, 0] < reach) & (agree > .10) & (x[:, 2] < ztop + .03)      # the two layers face the same way here
        if mask is not None:
            bad &= mask
        if not bad.any():
            break
        step = np.zeros_like(x); step[bad] = n[bad] * np.minimum(need[bad], .03)[:, None]
        sm = M.smooth_rows(A, step, 3, .5)
        l0, l1 = np.linalg.norm(step, axis=1), np.linalg.norm(sm, axis=1)
        disp = disp + np.where((l0 > l1)[:, None], step * .8 + sm * .2, sm)
        l = np.linalg.norm(disp, axis=1, keepdims=True); disp = disp * np.minimum(1, cap / np.maximum(l, 1e-9))
    return disp


def winding(p, v, f, ch=300):
    """How many times a surface goes round each point: 1 inside, 0 outside, in between near an open end."""
    w = np.zeros(len(p)); a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
    for i in range(0, len(p), ch):
        q = p[i:i + ch, None]; A_, B_, C_ = a - q, b - q, c - q
        la, lb, lc = [np.sqrt(np.einsum("pti,pti->pt", z, z)) for z in (A_, B_, C_)]
        num = np.einsum("pti,pti->pt", A_, np.cross(B_, C_)); den = la * lb * lc + np.einsum("pti,pti->pt", A_, B_) * lc + np.einsum("pti,pti->pt", B_, C_) * la + np.einsum("pti,pti->pt", C_, A_) * lb
        w[i:i + ch] = 2 * np.arctan2(num, den).sum(1) / (4 * np.pi)
    return w


def come_out(x, tri, A, tv, tf, clear=.006, step_max=.014, reach=.09, rounds=2):
    """Bring cloth that is inside a solid (the trouser legs) out through its nearest side, a little at a time and smoothly.
    Faces are tested at their middles too, so a knee cannot come through the middle of a face. Returns displacement."""
    sx = np.r_[tv, tv[tf].mean(1)]; tree = cKDTree(sx); disp = np.zeros_like(x); most = 0
    for _ in range(rounds):
        p = x + disp; q = np.r_[p, p[tri].mean(1)]
        d, i = tree.query(q); near = d < reach; ins = np.zeros(len(q), bool); ins[near] = winding(q[near], tv, tf) > .5
        if not ins.any():
            break
        most = max(most, d[ins].max())
        u = sx[i] - q; l = np.linalg.norm(u, axis=1); mv = np.zeros_like(q)
        mv[ins] = u[ins] / np.maximum(l[ins], 1e-6)[:, None] * np.minimum(l[ins] + clear, step_max)[:, None]
        S, c = mv[:len(x)].copy(), ins[:len(x)].astype(float)
        fi = ins[len(x):]
        for k in range(3):
            np.add.at(S, tri[fi][:, k], mv[len(x):][fi] * .5); np.add.at(c, tri[fi][:, k], .5)
        S = S / np.maximum(c, 1e-9)[:, None]; S[c == 0] = 0
        sm = M.smooth_rows(A, S, 6, .55)
        l0, l1 = np.linalg.norm(S, axis=1), np.linalg.norm(sm, axis=1)
        disp = disp + np.where((l0 > l1)[:, None], S * .55 + sm * .45, sm)
    return disp, most


def along_thigh(x, pose):
    """How far in front of the hip joints, along the thighs, each point is."""
    G = R.fk(J, pose, 1, (0, 0, R.ground_root(J, pose))); hl, hr, kl, kr = [G[b][1] for b in ("LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg")]
    lat = (hl - hr) / np.linalg.norm(hl - hr); th = (kl + kr - hl - hr) / 2; th -= lat * (th @ lat); th /= np.linalg.norm(th)
    return (x - (hl + hr) / 2) @ th


def lap_over(x, tri, A, front, tv, tW, pose, clear=.009, sag=.030, turn=.85):
    """Lay the front of a shirt over the lap: whatever hangs below the tops of the two thighs (bridged across the gap between them,
    a little slack) is turned up on to them and forward. front: 0..1 per vertex. Returns displacement."""
    from scipy.spatial import ConvexHull
    from scipy.interpolate import RegularGridInterpolator
    G = R.fk(J, pose, 1, (0, 0, R.ground_root(J, pose)))
    hl, hr, kl, kr = [G[b][1] for b in ("LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg")]
    o = (hl + hr) / 2; lat = hl - hr; lat /= np.linalg.norm(lat); th = (kl + kr) / 2 - o; th -= lat * (th @ lat); L = np.linalg.norm(th); th /= L; u = np.cross(th, lat)
    to = lambda q: np.c_[(q - o) @ lat, (q - o) @ th, (q - o) @ u]
    leg = tW[:, ix("LeftLowerLeg")] + tW[:, ix("RightLowerLeg")] < .45
    P = to(tv[leg]); ga = np.arange(-.34, .341, .01); gb = np.arange(-.06, L + .02, .01); H = np.full((len(gb), len(ga)), -1.0)
    for r_, b in enumerate(gb):
        q = P[np.abs(P[:, 1] - b) < .016][:, [0, 2]]
        if len(q) < 8:
            continue
        hv_ = q[ConvexHull(q).vertices]; top = np.full(len(ga), -1.0); hull = top.copy()
        for k in range(len(hv_)):                            # upper chain of the hull
            p0, p1 = hv_[k], hv_[(k + 1) % len(hv_)]
            if p0[0] > p1[0]:
                p0, p1 = p1, p0
            m = (ga >= p0[0]) & (ga <= p1[0])
            if m.any():
                hull[m] = np.maximum(hull[m], p0[1] + (p1[1] - p0[1]) * (ga[m] - p0[0]) / max(p1[0] - p0[0], 1e-9))
        k_ = np.clip(((q[:, 0] + .34) / .01).round().astype(int), 0, len(ga) - 1); np.maximum.at(top, k_, q[:, 1])
        top = np.maximum(top, np.maximum(np.roll(top, 1), np.roll(top, -1)))
        H[r_] = np.where(hull > -.9, np.maximum(top, hull - np.minimum(sag, .45 * np.maximum(hull - top, 0))), -1.0)
    ok = H > -.9; F_ = np.where(ok, H, 0); w_ = ndimage.gaussian_filter(ok.astype(float), 1.0); H = np.where(w_ > .3, ndimage.gaussian_filter(F_, 1.0) / np.maximum(w_, 1e-6), -1.0)
    at = RegularGridInterpolator((gb, ga), H, bounds_error=False, fill_value=-1.0)
    q = to(x); need = np.clip(at(q[:, [1, 0]]) + clear - q[:, 2], 0, .20) * front
    b1 = q[:, 1] + turn * need; h1 = at(np.c_[b1, q[:, 0]]); h1 = np.where(h1 < -.5, at(q[:, [1, 0]]), h1)
    d = (need > 0)[:, None] * (th * (turn * need)[:, None] + u * np.maximum(h1 + clear - q[:, 2], 0)[:, None] * np.clip(front, 0, 1)[:, None])
    sm = M.smooth_rows(A, d, 8, .5); l0, l1 = np.linalg.norm(d, axis=1), np.linalg.norm(sm, axis=1)
    return np.where((l0 > l1)[:, None], d * .45 + sm * .55, sm), float(need.max())


def support(pose, dr):
    """What can hold up the front of a hanging shirt: for a place (sideways, height) how far forward the chest, belly or trousers reach
    there or anywhere above. Returns the frame and the lookup."""
    from scipy.interpolate import RegularGridInterpolator
    from scipy.spatial import ConvexHull
    root = np.array([0, 0, R.ground_root(J, pose)]); G = R.fk(J, pose, 1, root); fw = G["Hips"][0] @ np.array([0, -1.0, 0]); fw[2] = 0; fw /= np.linalg.norm(fw)
    lat = np.cross([0, 0, 1.0], fw); o = G["Hips"][1]; to = lambda q: np.c_[(q - o) @ lat, (q - o) @ fw, (q - o)[:, 2]]
    b = R.skin(col.v, col.W, names, J, G); tb = col.W[:, [ix(k) for k in ("Hips", "Spine", "Chest", "UpperChest", "LeftUpperLeg", "RightUpperLeg")]].sum(1) > .6
    tk = tb[col.t].all(1); P = to(np.r_[b[tb], b[col.t[tk]].mean(1), trousers_in(pose, dr)[0]]); P = P[P[:, 1] > -.02]
    lc, zc = np.arange(-.24, .241, .01), np.arange(.46, -.24, -.01); F_ = np.full((len(zc), len(lc)), np.nan)
    for r_, z in enumerate(zc):
        q = P[np.abs(P[:, 2] - z) < .013]
        if len(q) < 8:
            continue
        h = q[ConvexHull(q[:, :2]).vertices][:, :2]; h = np.r_[h, h[:1]]                       # cloth spans hollows
        for p0, p1 in zip(h[:-1], h[1:]):
            if p0[0] > p1[0]:
                p0, p1 = p1, p0
            m = (lc >= p0[0]) & (lc <= p1[0])
            F_[r_, m] = np.fmax(F_[r_, m], p0[1] + (p1[1] - p0[1]) * (lc[m] - p0[0]) / max(p1[0] - p0[0], 1e-9))
    F_ = np.where(np.isnan(F_), -.5, F_); F_ = np.maximum.accumulate(F_, axis=0); F_ = ndimage.gaussian_filter(np.maximum(F_, -.05), (1.0, 1.5))
    return to, fw, RegularGridInterpolator((zc[::-1], lc), F_[::-1], bounds_error=False, fill_value=None)


def plumb(x, A, m, held, ease):
    """Let the front of a shirt hang from whatever holds it in this pose (held, from support), as far in front of it as it hung in the bind pose (ease)."""
    to, fw, S = held; q = to(x)
    d = (S(np.c_[q[:, 2], q[:, 0]]) + np.clip(ease, .006, .030) - q[:, 1]) * m * np.clip((.40 - q[:, 2]) / .12, 0, 1) * np.clip((.19 - np.abs(q[:, 0])) / .08, 0, 1)
    return fw * M.smooth_rows(A, d[:, None], 6, .5)


def arm_radii():
    """Thickness of each arm along its two bones, eight places each, from the body."""
    out_ = {}
    for s in ("Left", "Right"):
        m = col.W[:, [ix(s + b) for b in ("UpperArm", "LowerArm")]].sum(1) > .6
        for a, b in (("UpperArm", "LowerArm"), ("LowerArm", "Hand")):
            o, d = J[s + a], J[s + b] - J[s + a]; w_ = col.v[m] - o; t = w_ @ d / (d @ d); r = np.linalg.norm(w_ - t[:, None] * d, axis=1)
            q = [np.percentile(r[np.abs(t - c) < .12], 85) if (np.abs(t - c) < .12).any() else np.nan for c in np.linspace(.0625, .9375, 8)]
            q = np.array(q); out_[s + a] = np.minimum(np.where(np.isnan(q), np.nanmedian(q), q), .062)
    return out_


ARM_R = arm_radii()


def aside(x, A, pose, sleeve, inner=.012, gap=.022, rounds=3):
    """Hanging arms: the inner side of the sleeve lies on the arm, and the side of the shirt lies inside both. sleeve: 1 left, -1 right, 0 body."""
    G = R.fk(J, pose, 1, (0, 0, R.ground_root(J, pose))); disp = np.zeros_like(x); low, high = G["Hips"][1], G["UpperChest"][1]; up_ = (high - low) / (high - low)[2]
    for _ in range(rounds):
        D_ = np.zeros_like(x)
        for s, g in (("Left", 1), ("Right", -1)):
            best = np.full(len(x), 9.0); S_ = np.zeros(len(x)); T2 = S_.copy(); RR = S_.copy(); TT = S_.copy(); U_ = np.zeros_like(x)
            for k, (a, b) in enumerate((("UpperArm", "LowerArm"), ("LowerArm", "Hand"))):
                o, d = G[s + a][1], G[s + b][1] - G[s + a][1]; w_ = x + disp - o; t = np.clip(w_ @ d / (d @ d), 0, 1); c = o + t[:, None] * d; w_ = x + disp - c
                u = low + up_ * (c[:, 2] - low[2])[:, None] - c; u[:, 2] = 0; dn = d / np.linalg.norm(d); u -= (u @ dn)[:, None] * dn; u /= np.maximum(np.linalg.norm(u, axis=1, keepdims=True), 1e-9)
                dist = np.linalg.norm(w_, axis=1); m = dist < best; best[m] = dist[m]
                sm = (w_ * u).sum(1); rest = w_ - u * sm[:, None]; rest -= (rest @ dn)[:, None] * dn
                S_[m], T2[m], RR[m], TT[m], U_[m] = sm[m], np.linalg.norm(rest, axis=1)[m], np.interp(t, np.linspace(.0625, .9375, 8), ARM_R[s + a])[m], (k + t)[m], u[m]
            bd = (sleeve == 0) & (best < .12) & (S_ > -.06) & (TT > .3) & (TT < 1.97); Rg = RR + np.where(TT < 1.0, gap, .006)
            need = np.sqrt(np.maximum(Rg ** 2 - T2 ** 2, 0)) - S_; k = bd & (T2 < Rg) & (need > 0); D_[k] += U_[k] * (need * np.clip((TT - .40) / .30, 0, 1))[k][:, None]          # not in the armpit itself
            sl = (sleeve == g) & (S_ > RR + inner); D_[sl] -= U_[sl] * ((S_ - RR - inner) * np.clip((TT - .30) / .35, 0, 1))[sl][:, None]
        D_ *= np.minimum(1, .05 / np.maximum(np.linalg.norm(D_, axis=1, keepdims=True), 1e-9)); sm = M.smooth_rows(A, D_, 6, .5); l0, l1 = np.linalg.norm(D_, axis=1), np.linalg.norm(sm, axis=1)
        disp = disp + np.where((l0 > l1)[:, None], D_ * .5 + sm * .5, sm)
    return disp * np.minimum(1, .09 / np.maximum(np.linalg.norm(disp, axis=1, keepdims=True), 1e-9))


def hem_adjacency(tri, n):
    """Neighbours for smoothing that leaves the outline alone: inside, everyone; on an open edge, only along the edge."""
    A = M.adjacency(tri, n).tolil(); e = np.sort(np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]]), axis=1)
    u, c = np.unique(e, axis=0, return_counts=True); open_ = u[c == 1]; nb = {}
    for a, b in open_:
        nb.setdefault(a, []).append(b); nb.setdefault(b, []).append(a)
    for a, l in nb.items():
        A.rows[a] = sorted(l); A.data[a] = [1.0] * len(l)
    return A.tocsr()


def iron(x, Ah, m, rounds=30):
    """Take the narrow ridges out of cloth where m is 1 and keep its large shape (there and back smoothing, so it does not shrink)."""
    for _ in range(rounds):
        x = x + (M.smooth_rows(Ah, x, 1, .5) - x) * m[:, None]
        x = x - (M.smooth_rows(Ah, x, 1, .53) - x) * m[:, None]
    return x


def unfold(x, tri, A, rounds=24):
    """Relax folds too tight for the mesh: wherever a face turns against its neighbours, smooth the cloth around it."""
    for k in range(rounds + 1):
        fn = np.cross(x[tri[:, 1]] - x[tri[:, 0]], x[tri[:, 2]] - x[tri[:, 0]]); fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-12)
        bad = (fn[:, None] * M.normals(x, tri)[tri]).sum(2).min(1) < .15
        if k == 0:
            n0 = int(bad.sum())
        if not bad.any() or k == rounds:
            return x, n0, int(bad.sum())
        m = np.zeros(len(x)); m[tri[bad].ravel()] = 1
        m = np.clip(M.smooth_rows(A, m[:, None], 2, .5) * 1.8, 0, 1)
        x = x + (M.smooth_rows(A, x, 1, .6) - x) * m


def tidy_waist(g, px, hide=.034, root=.052, gap=.03):
    """The drape's waist edge is free, so in front it rolls over. A worn one is held by its band: rebuild the top strip as a
    smooth continuation of the cloth just below it."""
    new = px.copy()
    for pn in g.order:
        m = np.where(g.pid == g.order.index(pn))[0]
        line = C.resample([q for n, q in g.panels[pn].edges if n == "waist"][0], 160)
        tg = np.gradient(line, axis=0); tg /= np.linalg.norm(tg, axis=1, keepdims=True); inn = np.c_[-tg[:, 1], tg[:, 0]]
        inn *= np.sign(((g.uv[m].mean(0) - line) * inn).sum(1).mean())
        d, i = cKDTree(line).query(g.uv[m]); k = d < root; d, i, m = d[k], i[k], m[k]
        P0 = C.transfer(g, px, _pts(g, pn, line[i] + inn[i] * root)); P1 = C.transfer(g, px, _pts(g, pn, line[i] + inn[i] * (root + gap)))
        u = P0 - P1; u /= np.linalg.norm(u, axis=1, keepdims=True)
        w_ = np.clip((root - d) / (root - hide), 0, 1); w_ = (w_ * w_ * (3 - 2 * w_))[:, None]
        new[m] = px[m] * (1 - w_) + (P0 + u * (root - d)[:, None]) * w_
    return new


def garment(part, make, h_fine, h_lo, rows, weights, shapes, lips, shape_h, creases=None, under=None, over=None, fix=(), tidy=None, nplan=(), follow=None):
    """under(g, x) -> inward shift where another layer covers it; over: dict pose name -> (pose, surface points, normals, clearance)."""
    gf, gl = make().build(h_fine), make().build(h_lo)
    d = dict(np.load(f"{OUT}/{part}_bind.npz"))
    assert np.allclose(gf.uv, d["uv"]), part + ": drape is not from this pattern"
    px = d["px"]; w = gl.weld; nw = gl.nw
    if tidy is not None:
        px = tidy(gf, px); X0 = np.zeros((gf.nw, 3)); c0 = np.zeros(gf.nw); np.add.at(X0, gf.weld, px); np.add.at(c0, gf.weld, 1); d["v"] = X0 / c0[:, None]; px = d["v"][gf.weld]
    if creases is not None:                                             # big creases become real geometry
        nf0 = M.normals(d["v"], d["f"]); hh = creases(gf) * seam_fade(gf)
        px = px + nf0[gf.weld] * hh[:, None]
        X0 = np.zeros((gf.nw, 3)); c0 = np.zeros(gf.nw); np.add.at(X0, gf.weld, px); np.add.at(c0, gf.weld, 1); X0 /= c0[:, None]
        d["v"] = X0; px = X0[gf.weld]
    # the game mesh follows a slightly smoothed drape, the normal map carries the rest
    Af0 = M.adjacency(d["f"], len(d["v"])); px = M.smooth_rows(Af0, d["v"], 5, .5)[gf.weld]

    def wavg(x):
        X = np.zeros((nw, x.shape[1])); c = np.zeros(nw); np.add.at(X, w, x); np.add.at(c, w, 1); return X / c[:, None]
    X = wavg(C.transfer(gf, px, gl))
    tw = w[gl.tri]; tw = tw[(tw[:, 0] != tw[:, 1]) & (tw[:, 1] != tw[:, 2]) & (tw[:, 0] != tw[:, 2])]
    n = M.normals(X, tw)
    A = M.adjacency(tw, nw)
    us = wavg(under(gl, X[w])[:, None]) if under is not None else np.zeros((nw, 1))
    X = X - n * us; n = M.normals(X, tw)
    if over and "bind" in over:
        _, sx, sn, cl, *lim = over["bind"]; dd = push_out(X, tw, A, sx, sn, cl, *lim); X = X + dd; n = M.normals(X, tw)
        print(f"  {part} lifted off the layer below in the bind pose: {(np.linalg.norm(dd,axis=1)>.0005).mean()*100:.1f} % of vertices, most {np.linalg.norm(dd,axis=1).max()*1000:.0f} mm")
    f, size = layout(gf, rows)
    # weights
    Wp = weights(gl, X[w])
    W = wavg(Wp)
    W = M.smooth_rows(A, W, 24); W /= W.sum(1, keepdims=True)
    # corrective shapes from the coarse pose drapes
    morph = {}
    for nm, (file, pose, split) in shapes.items():
        lb0, B0, _ = lbs(X, W, pose)
        if file is None:                                    # no drape for this pose: skin it, and only keep the layers apart
            xs = lb0
        else:
            gs = make().build(shape_h); ds = np.load(f"{OUT}/{file}.npz")
            assert np.allclose(gs.uv, ds["uv"]), file
            xs = wavg(C.transfer(gs, tidy(gs, ds["px"]) if tidy is not None else ds["px"], gl)) + (np.array([0, 0, col_shift(pose, file)]))
            xs = xs - M.normals(xs, tw) * (wavg(under(gl, xs[w], pose, X[w])[:, None]) if under is not None else 0)
        if follow is not None:                              # the collar sits on the neck: no drape, just skinning
            k_ = wavg(follow(gl)[:, None]); xs = lb0 * k_ + xs * (1 - k_)
        xs, n0, n1 = unfold(xs, tw, A); print(f"  {part} shape {nm}: {n0} folded faces, {n1} after relaxing")
        if over and nm in over:
            _, sx, sn, cl, *lim = over[nm]; dd = push_out(xs, tw, A, sx, sn, cl, *lim); xs = xs + dd
            print(f"  {part} lifted in {nm}: {(np.linalg.norm(dd,axis=1)>.0005).mean()*100:.1f} % of vertices, most {np.linalg.norm(dd,axis=1).max()*1000:.0f} mm")
        ns = M.normals(xs, tw)
        dv, nb_ = unskin(xs, ns, W, pose, X)
        for _ in range(2):
            dv = M.smooth_rows(A, dv, 1, .35)
        lb, _, _ = lbs(X + dv, W, pose)
        print(f"  {part} shape {nm}: max {np.linalg.norm(dv,axis=1).max():.3f} m, mean {np.linalg.norm(dv,axis=1).mean():.4f}, residual after skinning mean {np.linalg.norm(lb-xs,axis=1).mean()*1000:.1f} mm; plain skinning was off by {np.linalg.norm(lbs(X,W,pose)[0]-xs,axis=1).mean()*1000:.1f} mm")
        nb_ = M.smooth_rows(A, nb_, 1, .3); nb_ /= np.linalg.norm(nb_, axis=1, keepdims=True)
        if split:
            s = np.clip(X[:, 0] / .05 * .5 + .5, 0, 1)
            s = M.smooth_rows(A, s[:, None], 6)[:, 0]
            morph[nm + "L"] = (dv * s[:, None], (nb_ - n) * s[:, None]); morph[nm + "R"] = (dv * (1 - s)[:, None], (nb_ - n) * (1 - s)[:, None])
        else:
            morph[nm] = (dv, nb_ - n)
    s_ = M.smooth_rows(A, np.clip(X[:, 0] / .05 * .5 + .5, 0, 1)[:, None], 6)
    Ah = hem_adjacency(tw, nw); by_arm = (wavg(np.isin(gl.pid, [gl.order.index(q) for q in ("SL", "SR") if q in gl.order]).astype(float)[:, None])[:, 0] > .5) | (X[:, 2] > GB["LeftUpperArm"][1][2] - .14)
    if any("aside" in f_ for f_ in fix):
        side_of = np.round(wavg(((gl.pid == gl.order.index("SL")) * 1.0 - (gl.pid == gl.order.index("SR")) * 1.0)[:, None])[:, 0])
    if any("plumb" in f_ for f_ in fix):
        to_, _, S_ = support(bind, R.drivers(J, dict.fromkeys(names), bind)); q_ = to_(X); ease = q_[:, 1] - S_(np.c_[q_[:, 2], q_[:, 0]])
        fr = (wavg(front_panel(gl)[:, None])[:, 0] > .5) & (np.abs(q_[:, 0]) < .13); print(f"  {part}: in the bind pose the front hangs {np.percentile(ease[fr & (q_[:, 2] < .3)], [5, 50, 95]) * 1000} mm (5, 50, 95 %) off what holds it")
    still = []                                                      # what does not change from sweep to sweep: the pose, and the layers under this one
    for nm, pose, reach, capd, *opt in fix:
        dr = R.drivers(J, dict.fromkeys(names), pose); surf = [trousers_in(pose, dr), skin_in(pose, False), skin_in(pose, True)]
        still.append(dict(dr=dr, surf=[(*q, cKDTree(q[0])) for q in surf], mesh=trousers_mesh(pose, dr), held=support(pose, dr) if "plumb" in opt else None, front=wavg(opt[1](gl)[:, None])[:, 0] if len(opt) > 1 else np.zeros(nw)))
    for sweep in range(8 if fix else 0):                            # keep the layers apart in real poses, with the weights the engine will set
        for k in [k for k in morph if k[:-1] in ("Lap", "Down")]:                  # and the cloth smooth: lifts are evened out before the next round checks them
            morph[k] = (M.smooth_rows(A, morph[k][0], 3, .5), morph[k][1])
        for (nm, pose, reach, capd, *opt), c_ in zip(fix, still):
            dr = c_["dr"]; x0 = X + sum(v * morph[k][0] for k, v in dr.items() if k in morph)
            xp, B, _ = lbs(x0, W, pose); how = opt[0] if opt else ""
            front = c_["front"]; lapped = front * (how == "lap"); dd = np.zeros_like(xp); over_, skin_, arm_ = c_["surf"]
            if how == "plumb" and sweep < 5:                        # the last sweeps only keep the layers apart
                dd = plumb(xp, A, front, c_["held"], ease)
            if how == "aside" and sweep < 5:
                dd = aside(xp, A, pose, side_of)
            if how == "iron":
                dd = iron(xp, Ah, front * np.clip((.34 - (X[:, 2] - X[:, 2].min())) / .10, 0, 1)) - xp
            dd = dd + push_out(xp + dd, tw, A, *over_[:2], .010 if nm in ("Hang", "Back", "Down") else .006, reach, capd, rounds=5, mask=(lapped < .35) | (along_thigh(xp, pose) < .05), tree=over_[2])
            if how in ("lap", "iron"):
                tp, tf_ = c_["mesh"]; msg = ""
                if how == "lap":
                    dl, most = lap_over(xp + dd, tw, A, lapped, tp, POSED["trousers"]["W"], pose); dd = dd + dl; msg = f"lap {most*1000:.0f} mm, "
                ds, most = come_out(xp + dd, tw, A, tp, tf_, reach=.06, rounds=2 if sweep < 7 else 5); dd = dd + ds
                if sweep in (0, 7):
                    print(f"  {part} {nm}: sweep {sweep}, {msg}deepest inside the legs {most*1000:.0f} mm")
            if how == "aside":
                dd = unfold(xp + dd, tw, A, 16)[0] - xp
            dd = dd + push_out(xp + dd, tw, A, *skin_[:2], .0045, .03, .03, rounds=4, tree=skin_[2])
            dd = dd + push_out(xp + dd, tw, A, *arm_[:2], .0045, .03, .03, rounds=4, mask=by_arm, tree=arm_[2])          # a hanging arm lies on the shirt's side: it does not go inside it
            db = np.linalg.solve(B + .02 * np.eye(3), dd[:, :, None])[:, :, 0]
            if nm in ("Hang", "Back"):                              # legs and gravity have no business in the armpits: raised arms, too, stand on straight legs
                db = db * np.maximum(np.clip((GB["LeftUpperArm"][1][2] - .13 - X[:, 2]) / .08, 0, 1), np.clip((.14 - np.abs(X[:, 0])) / .04, 0, 1))[:, None]
            for side, sw in (("L", s_), ("R", 1 - s_)):
                k = nm + side; wt = dr.get(k, 0)
                a0, b0 = morph.get(k, (np.zeros_like(X), np.zeros_like(X))); morph[k] = (a0 + db * sw / max(wt, .25) * np.clip((wt - .05) / .20, 0, 1), b0)
            if sweep == 7:
                print(f"  {part} {nm}: last lift {(np.linalg.norm(dd,axis=1)>.0005).mean()*100:.1f} % of vertices, most {np.linalg.norm(dd,axis=1).max()*1000:.0f} mm", flush=True)
    if nplan:                                                       # shading normals of every shape, fitted to the posed surfaces it has to make
        ks = sorted({k[:-1] for k in morph}); rows_, rhs = [], []
        for pose, pw in nplan:
            dr = R.drivers(J, dict.fromkeys(names), pose)
            xp, B, _ = lbs(X + sum(v * morph[k][0] for k, v in dr.items() if k in morph), W, pose)
            nb_ = np.linalg.solve(B + 1e-3 * np.eye(3), M.normals(xp, tw)[:, :, None])[:, :, 0]; nb_ /= np.maximum(np.linalg.norm(nb_, axis=1, keepdims=True), 1e-9)
            rows_.append(pw * np.hstack([s_ * dr.get(k + "L", 0) + (1 - s_) * dr.get(k + "R", 0) for k in ks])); rhs.append(pw * (nb_ - n))
        Wk, tk = np.stack(rows_, 1), np.stack(rhs, 1)               # (verts, poses, shapes), (verts, poses, 3)
        b_ = np.linalg.solve(np.einsum("vpk,vpl->vkl", Wk, Wk) + 1e-3 * np.eye(len(ks)), np.einsum("vpk,vpc->vkc", Wk, tk))
        for q_, k in enumerate(ks):
            morph[k + "L"] = (morph[k + "L"][0], b_[:, q_] * s_); morph[k + "R"] = (morph[k + "R"][0], b_[:, q_] * (1 - s_))
    POSED[part] = dict(X=X, tri=tw, W=W, n=n, morph=morph)
    # panel vertices
    V, N, T, UV, WW = X[w], n[w], gl.tri.copy(), f(gl.uv, gl.pid), W[w]
    mm = {k: (a[w], b[w]) for k, (a, b) in morph.items()}
    quv = gl.uv.copy(); pid = gl.pid.copy(); lip = np.zeros(len(V))
    # folded-in hems so the edge has thickness and an inside
    V0, N0, m0 = V, unit_(N), dict(mm)                                            # the cloth alone: every lip is rebuilt on it, in the bind pose and in every shape
    unit = unit_
    for runs, th, dep in lips:
        for pn, en in runs:
            e = gl.edge_verts(pn, en)
            tg = np.gradient(gl.uv[e], axis=0); tg /= np.linalg.norm(tg, axis=1, keepdims=True)
            inn = np.c_[-tg[:, 1], tg[:, 0]]                       # panel outlines are anticlockwise, so inside is to the left

            def rows4(Vx, Nx):
                p, nn = Vx[e], Nx[e]
                fi = C.transfer(gl, Vx, _pts(gl, pn, gl.uv[e] + inn * .02)) - p
                fi = unit(fi - nn * (fi * nn).sum(1, keepdims=True))
                r1, r2 = p - nn * th - fi * .0005, p - nn * (th * 1.3) + fi * dep
                return np.r_[p, r1, r1, r2], np.r_[unit(-fi * .8 + nn * .6), unit(-fi * .8 - nn * .6), -nn, -nn]
            lv, ln_ = rows4(V0, N0)
            k = len(V); m = len(e)
            V = np.r_[V, lv]; N = np.r_[N, ln_]
            uo = f(gl.uv[e] - inn * .004, gl.pid[e]); ui = f(gl.uv[e] + inn * dep, gl.pid[e]); u0 = f(gl.uv[e], gl.pid[e])
            UV = np.r_[UV, u0, uo, u0, ui]
            WW = np.r_[WW, np.tile(WW[e], (4, 1))]
            for q, (a, b) in m0.items():
                qv, qn = rows4(V0 + a, unit(N0 + b)); mm[q] = (np.r_[mm[q][0], qv - lv], np.r_[mm[q][1], qn - ln_])
            lip = np.r_[lip, np.ones(4 * m)]
            i = np.arange(m - 1)
            for a, b in ((0, 1), (2, 3)):
                q0, q1 = k + a * m, k + b * m
                T = np.r_[T, np.c_[q0 + i, q1 + i, q0 + i + 1], np.c_[q0 + i + 1, q1 + i, q1 + i + 1]]
    N /= np.linalg.norm(N, axis=1, keepdims=True)
    P = part
    out.update({P + "_v": V, P + "_n": N, P + "_f": T, P + "_uv": UV, P + "_W": np.c_[WW, np.zeros((len(WW), 3))], P + "_lip": lip, P + "_size": size})
    for k, (a, b) in mm.items():
        out[P + "_m_" + k] = a; out[P + "_mn_" + k] = b
    # fine mesh for baking
    xf = d["v"]; tf = d["f"]; nf = M.normals(xf, tf); wf = d["weld"]
    Af = M.adjacency(tf, len(xf)); rel = []
    xs = xf.copy()
    for it in (6, 30):
        xs = M.smooth_rows(Af, xf, it, .6); rel.append(((xf - xs) * nf).sum(1))
    out.update({P + "_bake_uv": f(gf.uv, gf.pid), P + "_bake_f": gf.tri, P + "_bake_x": xf[wf], P + "_bake_n": nf[wf], P + "_bake_rel": np.array(rel).T[wf], P + "_bake_q": gf.uv, P + "_bake_pid": gf.pid,
                P + "_occ_v": xf, P + "_occ_f": tf})
    print(part, len(V), "verts", len(T), "tris; texture covers", round(size, 2), "m")
    return gl


def unit_(q):
    return q / np.maximum(np.linalg.norm(q, axis=1, keepdims=True), 1e-9)


class _pts:
    """Minimal garment-like holder so C.transfer can place arbitrary pattern points of one panel."""

    def __init__(self, g, pn, q):
        self.uv = q; self.pid = np.full(len(q), g.order.index(pn)); self.order = g.order; self.tri = None


# ---------------------------------------------------------------- trousers
kw, _ = collide.trouser_kw(preset, col.at({}))


def w_trousers(g, x):
    W = np.zeros((len(x), NB))
    for s, ps in (("Left", ("FL", "BL")), ("Right", ("FR", "BR"))):
        m = np.isin(g.pid, [g.order.index(p) for p in ps])
        W[m] = near_weights(x[m], ["Hips", "Spine", s + "UpperLeg", s + "LowerLeg", s + "Foot"])
        cap(W, s + "Foot", .35, s + "LowerLeg")
    cap(W, "Spine", .3, "Hips")
    return W


hems = [("FL", "hem"), ("BL", "hem"), ("FR", "hem"), ("BR", "hem")]
tee_hem = float(np.load(OUT + "/tshirt_bind.npz")["v"][:, 2].min())


def under_tee(g, x, pose=None, xb=None):
    """Pull the trousers in where the shirt always covers them, and the loose waistband right in to the body.
    x: cloth in the given pose (None = bind), xb: the same cloth in the bind pose."""
    z = (x if xb is None else xb)[:, 2]
    t = np.clip((z - (tee_hem + .015)) / .09, 0, 1); a = .012 * t * t * (3 - 2 * t)
    bx, bn = body, bodyn
    if pose is not None:
        bx = R.skin(col.v, col.W, names, J, R.fk(J, pose, 1, (0, 0, R.ground_root(J, pose)))); bn = C.vertex_normals(bx, col.t)
    d, i = cKDTree(bx).query(x, k=6); sd = ((x[:, None] - bx[i]) * bn[i]).sum(2).mean(1)
    w_ = np.clip((.125 - g.edge_dist([(q, "waist") for q in g.order])) / .075, 0, 1)
    return np.maximum(a, np.clip(sd - .007, 0, .07) * w_ * w_ * (3 - 2 * w_))


APOSE = {}
garment("trousers", lambda: PT.trousers(**kw), .0080, H_TROUSERS, [["FR", "FL", "BL", "BR"]], w_trousers,
        {"Crouch": ("trousers_crouch", R.CROUCH, True), "Straight": ("trousers_A", APOSE, True)}, [(hems, .0022, .016), ([(p, "waist") for p in ("FL", "FR", "BL", "BR")], .0022, .022)], .018,
        creases=lambda g: PT.trouser_creases(g, 1.0, "big"), under=under_tee, tidy=tidy_waist, nplan=[(R.CROUCH, 1), (APOSE, 1), (R.tpose(J), 1), (R.blend(bind, R.CROUCH, .4), 1), (R.STANCE, 1), (R.blend(bind, R.CROUCH, .7), .5)])


def trousers_mesh(pose, shapes):
    t = POSED["trousers"]; x = t["X"] + sum(k * t["morph"][n][0] for n, k in shapes.items() if n in t["morph"])
    return lbs(x, t["W"], pose)[0], t["tri"]


def trousers_in(pose, shapes):
    t = POSED["trousers"]; x = t["X"] + sum(k * t["morph"][n][0] for n, k in shapes.items() if n in t["morph"])
    p, _, _ = lbs(x, t["W"], pose)
    return surface(p, t["tri"])


# ---------------------------------------------------------------- T-shirt
kt, _ = collide.tshirt_kw(preset)


def w_tee(g, x):
    W = np.zeros((len(x), NB))
    tor = ["Hips", "Spine", "Chest", "UpperChest", "Neck", "LeftShoulder", "RightShoulder", "LeftUpperArm", "RightUpperArm", "LeftUpperLeg", "RightUpperLeg"]
    m = np.isin(g.pid, [g.order.index(p) for p in ("F", "B", "RF", "RB")])
    W[m] = near_weights(x[m], tor, 20)
    for s, p in (("Left", "SL"), ("Right", "SR")):
        m = g.pid == g.order.index(p)
        W[m] = near_weights(x[m], ["UpperChest", s + "Shoulder", s + "UpperArm", s + "LowerArm"], 20); cap(W, s + "LowerArm", .38, s + "UpperArm")      # the hem gives a little to a bent elbow
        k = np.clip((g.edge_dist([(p, "capA"), (p, "capB")])[m] - .015) / .085, 0, 1); k = k * k * (3 - 2 * k)      # the open end of the sleeve goes with the arm, however near the ribs it hung
        for b_ in ("UpperChest", s + "Shoulder"):
            ex = W[m][:, ix(b_)] * k; q = np.where(m)[0]; W[q, ix(b_)] -= ex; W[q, ix(s + "UpperArm")] += ex
    for s in ("Left", "Right"):
        u = W[:, ix(s + "UpperLeg")] * np.where(x[:, 1] > J["Hips"][1], .20, .0); W[:, ix(s + "UpperLeg")] -= u; W[:, ix("Hips")] += u
    u = W[:, ix("Neck")] * .6; W[:, ix("Neck")] -= u; W[:, ix("UpperChest")] += u
    return W


def body_top():
    """Skin of the trunk, neck and upper arms (the parts a shirt touches), in the rest pose, with weights."""
    b_ = np.load(OUT + "/body.npz"); v = b_["v"] + [0, 0, collide.SOLE]; W_ = b_["W"]; t = collide.tris_of(b_["quads"])
    keep = sum(W_[:, ix(n)] for n in ("Spine", "Chest", "UpperChest", "Neck", "LeftShoulder", "RightShoulder", "LeftUpperArm", "RightUpperArm")) > .5
    hd = np.load(OUT + "/head_fit.npz"); hw = hd["W"][:, :NB].copy(); hw[:, ix("Head")] += hd["W"][:, NB:].sum(1); low = hd["v"][:, 2] < J["Head"][2] + .01
    k = len(v); hf_ = hd["f"]
    return np.r_[v, hd["v"]], np.r_[t[keep[t].all(1)], hf_[low[hf_].all(1)] + k], np.r_[W_, hw]


BT = body_top()


def skin_in(pose, arms=None):
    """That skin in a pose: all of it, or only the arms (True), or all but the arms (False)."""
    G = R.fk(J, pose, 1, np.array([0, 0, R.ground_root(J, pose)])); p = R.skin(BT[0], BT[2], names, J, G)
    u = np.unique(BT[1]); mp = np.zeros(len(p), int); mp[u] = np.arange(len(u)); w_ = M.weld_by_pos(BT[0])[u]
    n = M.normals(p[u], mp[BT[1]], np.unique(w_, return_inverse=True)[1]); c = p[BT[1]].mean(1); cn = n[mp[BT[1]]].mean(1); cn /= np.maximum(np.linalg.norm(cn, axis=1, keepdims=True), 1e-9)
    aw = BT[2][:, [ix(s + b) for s in ("Left", "Right") for b in ("UpperArm", "LowerArm")]].sum(1); ka, fa = aw[u] > .6, aw[BT[1]].mean(1) > .6
    kv, kf = (np.ones(len(u), bool), np.ones(len(c), bool)) if arms is None else (ka, fa) if arms else (~ka, ~fa)
    return np.r_[p[u][kv], c[kf]], np.r_[n[kv], cn[kf]]


def collar(g):
    """1 on the ribbing, fading to 0 seven centimetres below the neckline."""
    k = 1 - np.clip((g.edge_dist([("F", "neck"), ("B", "neck")]) - .008) / .065, 0, 1); k = k * k * (3 - 2 * k)
    k[np.isin(g.pid, [g.order.index("RF"), g.order.index("RB")])] = 1
    return k


def front_panel(g):
    """1 on the front of the shirt, fading to 0 at the side seams."""
    d = g.edge_dist([("F", "sideL"), ("F", "sideR")]); k = np.clip(d / .05, 0, 1)
    return np.where(g.pid == g.order.index("F"), k * k * (3 - 2 * k), 0.0)


T_ = R.tpose(J); HALF = R.blend(bind, R.CROUCH, .4); STAND = {**bind, **{k: T_[k] for k in T_ if "Leg" in k or "Foot" in k}}; SA = {**R.STANCE, **{k: R.ARMSUP[k] for k in R.ARMSUP if "Arm" in k or "Shoulder" in k}}
garment("tshirt", lambda: PT.tshirt(**kt), .0072, H_TEE, [["F", "B"], ["SL", "SR"], ["RF"], ["RB"]], w_tee,
        {"ArmsUp": ("tshirt_armsup", R.ARMSUP, True)},
        [([("F", "hem"), ("B", "hem")], .0016, .016), ([("SL", "hem"), ("SR", "hem")], .0016, .016), ([("RF", "top"), ("RB", "top")], .0016, .014)], .016,
        creases=lambda g: PT.tshirt_creases(g, 1.0, "big"), over={"bind": (None, *trousers_in(bind, {}), .010)},
        fix=[("ArmsUp", R.ARMSUP, .05, .05), ("Hang", STAND, .04, .04, "plumb", front_panel), ("Back", R.IDLE, .04, .04, "plumb", front_panel), ("Down", R.IDLE, .04, .04, "aside"), ("Down", R.real("idle_a"), .04, .04, "aside"), ("Down", R.real("idle_c"), .04, .04, "aside"),
             ("Hang", T_, .04, .04), ("Bend", HALF, .05, .05, "iron", front_panel), ("Bend", R.STANCE, .08, .07, "iron", front_panel), 
             ("Lap", R.blend(bind, R.CROUCH, .7), .085, .075, "lap", front_panel), ("Lap", R.CROUCH, .085, .075, "lap", front_panel), ("ArmsUp", SA, .05, .05)],
        follow=collar, nplan=[(R.ARMSUP, 1), (T_, 1), (R.CROUCH, 1), (R.STANCE, 1), (HALF, 1), (SA, .7), (R.blend(bind, R.CROUCH, .7), .5), (R.IDLE, 1), (STAND, 1)])
# ---------------------------------------------------------------- head
d = np.load(OUT + "/head_fit.npz")
hv, hf, huv = d["v"], d["f"], d["uv"]
key = np.c_[hf.ravel(), (huv.reshape(-1, 2) * 1e5).round().astype(int)]
u, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
inv = inv.ravel(); vi = hf.ravel()[first]; HF = inv.reshape(-1, 3); HUV = huv.reshape(-1, 2)[first]
Wh = d["W"]; W0 = Wh[:, :NB].copy(); W0[:, ix("Head")] += Wh[:, NB:].sum(1)      # jaw and eyes ride on the head in the body poses
wb = R.skin(hv, W0, names, J, GB)
hn = M.normals(wb, hf, M.weld_by_pos(hv))
# the file's own normals where the mesh was not changed
fn = d["n"].reshape(-1, 3)[first]; RH = GB["Head"][0]; fn = fn @ RH.T; keepn = (d["moved"][vi] < .0015)
Nn = np.where(keepn[:, None], fn, hn[vi])
out.update(head_v=wb[vi], head_n=Nn / np.linalg.norm(Nn, axis=1, keepdims=True), head_f=HF, head_uv=HUV, head_W=Wh[vi], head_hair=d["hair"][vi])
for k_ in d.files:
    if k_.startswith("s_"):
        ws = R.skin(hv + d[k_], W0, names, J, GB); out["head_m_" + k_[2:]] = (ws - wb)[vi]; out["head_mn_" + k_[2:]] = (M.normals(ws, hf, M.weld_by_pos(hv)) - hn)[vi]
print("head", len(vi), "verts", len(HF), "tris", "shapes", [k_[2:] for k_ in d.files if k_.startswith("s_")])
np.savez_compressed(OUT + "/head_bind.npz", v=wb, f=hf)
# ---------------------------------------------------------------- arms, hands, and the strips of body that can show
b = np.load(OUT + "/body.npz")
bv = b["v"] + [0, 0, collide.SOLE]; bW = b["W"]; q = b["quads"]; buv = b["uv"]
arm = sum(bW[:, ix(s + k)] for s in ("Left", "Right") for k in ("UpperArm", "LowerArm", "Hand"))
arm = arm + sum(bW[:, k] for k, n in enumerate(names) if any(f in n for f in ("Thumb", "Index", "Middle", "Ring", "Little")))
xw = R.skin(bv, bW, names, J, GB)
selv = arm > .35
# under the sleeve the arm is cut away near the shoulder and drawn in, so no pose can push it through the cloth
at = np.full(len(bv), 9.0)
for s_n in ("Left", "Right"):
    ax_ = J[s_n + "LowerArm"] - J[s_n + "UpperArm"]; m_ = np.sign(bv[:, 0]) == np.sign(ax_[0])
    at[m_] = ((bv[m_] - J[s_n + "UpperArm"]) @ ax_) / (ax_ @ ax_)
selv &= at > .14
asink = -.014 * np.clip((.62 - at) / .30, 0, 1)
for s_n, g_ in (("Left", 1), ("Right", -1)):                        # and a little just above the hem, where a bent elbow would come through
    o_ = GB[s_n + "UpperArm"][1]; ax_ = GB[s_n + "LowerArm"][1] - o_; ax_ = ax_ / np.linalg.norm(ax_); e1 = np.cross(ax_, [.3, .2, 1.0]); e1 /= np.linalg.norm(e1); e2 = np.cross(ax_, e1)
    tee_ = POSED["tshirt"]; sl = tee_["W"][:, [ix(s_n + "UpperArm"), ix(s_n + "LowerArm")]].sum(1) > .8; p_ = tee_["X"][sl] - o_; th_ = np.arctan2(p_ @ e2, p_ @ e1)
    m_ = np.where((np.sign(bv[:, 0]) == g_) & selv)[0]; w_ = xw[m_] - o_
    hem_ = np.array([(p_ @ ax_)[np.abs(np.angle(np.exp(1j * (th_ - t)))) < .35].max() for t in np.arctan2(w_ @ e2, w_ @ e1)])
    asink[m_] -= .006 * np.clip((hem_ - w_ @ ax_) / .014, 0, 1)
# yoke: shoulders and chest that can be seen down the collar, just under the head's own neck skin
neckd = np.linalg.norm((bv - J["Neck"])[:, :2], axis=1)
yoke = (bv[:, 2] > 1.40) & (bv[:, 2] < 1.60) & (neckd < .128) & (arm < .5) & (bW[:, ix("Head")] < .5)
col_top = collide.trouser_kw(preset, col.at({}))[1]
band = (bv[:, 2] > col_top - .040) & (bv[:, 2] < 1.16) & (arm < .2)      # no deeper into the trousers than the eye can see: bent over, what is further down comes out through the seat
sock = np.zeros(len(bv), bool)
for s in ("Left", "Right"):
    leg = bW[:, ix(s + "LowerLeg")] + bW[:, ix(s + "Foot")]
    sock |= (leg > .6) & (bv[:, 2] > .075) & (bv[:, 2] < .33)
parts = []
bn0 = M.normals(xw, np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]]))


def take(sel, inflate, kind):
    k = sel[q].all(1); qq, uu = q[k], buv[k]
    t = np.concatenate([qq[:, [0, 1, 2]], qq[:, [0, 2, 3]]]); tu = np.concatenate([uu[:, [0, 1, 2]], uu[:, [0, 2, 3]]])
    ok = (t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 2] != t[:, 0]); t, tu = t[ok], tu[ok]
    key = np.c_[t.ravel(), (tu.reshape(-1, 2) * 1e5).round().astype(int)]
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    vi = t.ravel()[first]
    return dict(v=(xw + bn0 * inflate)[vi], n=bn0[vi], f=inv.ravel().reshape(-1, 3), uv=tu.reshape(-1, 2)[first], W=bW[vi], kind=kind, rest=bv[vi])


hb = d["v"]; dn_ = cKDTree(hb).query(bv)[0]
ysink = -.003 - .006 * np.clip((.030 - dn_) / .02, 0, 1) - .014 * np.clip((neckd - .075) / .045, 0, 1)                   # under the head's own neck skin
for sel, inf, kind in ((selv, asink[:, None], "arm"), (yoke, ysink[:, None], "yoke"), (band, (-.004 - .018 * np.clip((col_top - bv[:, 2] + .006) / .03, 0, 1))[:, None], "band"), (sock, (.003 - .010 * np.clip((bv[:, 2] - .12) / .06, 0, 1))[:, None], "sock")):                       # full at the shoe, drawn in under the trouser leg, where wind and knees press the cloth on it
    p = take(sel, inf, kind); parts.append(p); print(" skin", kind, len(p["v"]), "verts", len(p["f"]), "tris")
k = 0; V, N, F, UV, WW, KD, RS = [], [], [], [], [], [], []
for i, p in enumerate(parts):
    V.append(p["v"]); N.append(p["n"]); F.append(p["f"] + k); UV.append(p["uv"]); WW.append(p["W"]); KD.append(np.full(len(p["v"]), i)); RS.append(p["rest"]); k += len(p["v"])
out.update(skin_v=np.concatenate(V), skin_n=np.concatenate(N), skin_f=np.concatenate(F), skin_mhuv=np.concatenate(UV), skin_W=np.c_[np.concatenate(WW), np.zeros((k, 3))], skin_kind=np.concatenate(KD), skin_rest=np.concatenate(RS))
# ---------------------------------------------------------------- rig data
out["J"] = np.array([J[n] for n in names]); out["GB_R"] = np.array([GB[n][0] for n in names]); out["GB_x"] = np.array([GB[n][1] for n in names])
for e in ("HeadEnd", "LeftEye", "RightEye"):
    out["J_" + e] = J[e]
out["eyes"] = d["eyes"]; out["jaw"] = d["jaw"]
out["J_ends"] = np.array([J[n] for n in sorted(J) if n.endswith("End")]); out["J_endn"] = np.array([n for n in sorted(J) if n.endswith("End")])
np.savez_compressed(OUT + "/parts.npz", **out)
print("saved parts.npz")
