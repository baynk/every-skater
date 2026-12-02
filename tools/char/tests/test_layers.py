#!/usr/bin/env python3
"""Does the trouser layer stay under the T-shirt? Skins the built parts in a set of poses with the engine's shape weights.

  .venv/bin/python -I tools/char/tests/test_layers.py [hero] [--motion]

--motion also tests frames of retargeted motion (work/hero/clips), which no shape was fitted to. It is the harder question and is not
part of the build.

For every T-shirt vertex below the waistband: is it inside the trousers? Passes if at most 1.5 % are, in every pose.
Also: at most 0.5 % of the shirt's area may be inside the solid the trousers enclose (a thigh coming through the shirt's side),
whichever way the cloth faces.
And the front of a shirt hangs: in the standing poses its hem may be at most 15 mm further in than the belly part above it (no bag
pulled in at the bottom), and, with the arms down, at most 25 mm of it may stand off in front of what holds it up (chest, belly, trousers).
And an elbow stays inside its sleeve: no arm skin more than 3 mm above the sleeve's hem may stand outside it by more than 1 mm.
And the shirt is not crumpled: of the edges where it is folded back on itself (over 110 degrees), at most 40 cm near the armpits and, in the
poses where he stands, at most 40 cm elsewhere. (As draped, 4 cm; a knot that can be seen at 3 m, about 70.)
"""
import os, sys
import numpy as np
from scipy.spatial import cKDTree
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
H = os.path.join(ROOT, "tools/char/hero"); sys.path.insert(0, H)
import rigmath as R, meshutil as M
preset = ([a for a in sys.argv[1:] if a[0] != "-"] + ["hero"])[0]
D = np.load(os.path.join(ROOT, "work/hero", preset, "parts.npz")); T = np.load(os.path.join(ROOT, "work/hero", preset, "rig_T.npz"))
names = [str(b) for b in D["bones"]][:-3]; J = {n: D["J"][i] for i, n in enumerate(names)}
GB = {n: (D["GB_R"][i], D["GB_x"][i]) for i, n in enumerate(names)}
RT = {n: T["RT"][i] for i, n in enumerate(names)}


def bones(pose):
    """Pose -> bone rotations (away from the A-pose body) and positions. None: T pose; dict: rotations; (clip, seconds): a retargeted frame."""
    if pose is None:
        return {n: (RT[n], T["XT"][i]) for i, n in enumerate(names)}
    if isinstance(pose, tuple):
        c = np.load(os.path.join(ROOT, "work/hero/clips", pose[0] + ".npz")); nb = [str(b) for b in c["bones"]]; i = int(np.abs(c["t"] - pose[1]).argmin())
        return {n: (c["Q"][i, nb.index(n)] @ RT[n], c["x"][i, nb.index(n)]) for n in names}
    return R.fk(J, pose, 1, (0, 0, R.ground_root(J, pose)))


def posed(part, pose, sh):
    v = D[part + "_v"].copy()
    for k in D.files:
        if k.startswith(part + "_m_"):
            v = v + sh.get(k[len(part) + 3:], 0) * D[k]
    W = D[part + "_W"][:, :len(names)]
    G = bones(pose)
    A = np.array([G[n][0] @ GB[n][0].T for n in names]); t = np.array([G[n][1] - a @ GB[n][1] for a, n in zip(A, names)])
    return np.einsum("vij,vj->vi", np.einsum("vb,bij->vij", W, A), v) + W @ t


def skin_test(te, tn, pose):
    """Shirt points that are inside the visible skin (neck, shoulders, upper arms)."""
    pts, nrm = [], []
    for part in ("skin", "head"):
        v = posed(part, pose, {}) if part == "skin" else posed_head(pose)
        f = D[part + "_f"]
        if part == "skin":
            f = f[np.isin(D["skin_kind"], (0, 1))[f].all(1)]
        n = M.normals(v, f, M.weld_by_pos(D[part + "_v"])); c = v[f].mean(1); cn = n[f].mean(1)
        pts.append(c); nrm.append(cn / np.maximum(np.linalg.norm(cn, axis=1, keepdims=True), 1e-9))
    sx, sn = np.concatenate(pts), np.concatenate(nrm)
    d, i = cKDTree(sx).query(te); sd = ((te - sx[i]) * sn[i]).sum(1)
    cov = (D["tshirt_lip"] < .5) & (d < .03) & ((sn[i] * tn).sum(1) > .2)
    return cov, cov & (sd < -.0005), sd


def posed_head(pose):
    W = D["head_W"][:, :len(names)].copy(); W[:, names.index("Head")] += D["head_W"][:, len(names):].sum(1)
    G = bones(pose)
    A = np.array([G[n][0] @ GB[n][0].T for n in names]); t = np.array([G[n][1] - a @ GB[n][1] for a, n in zip(A, names)])
    return np.einsum("vij,vj->vi", np.einsum("vb,bij->vij", W, A), D["head_v"]) + W @ t


def hang_test(te, pose):
    """Worst tuck (hem behind the cloth above it) and worst stand-off (cloth in front of everything that could hold it), metres."""
    G = bones(pose)
    fw = G["Hips"][0] @ np.array([0, -1.0, 0]); fw[2] = 0; fw /= np.linalg.norm(fw); lat = np.cross([0, 0, 1.0], fw); o = G["Hips"][1]
    to = lambda q: np.c_[(q - o) @ lat, (q - o) @ fw, (q - o)[:, 2]]
    b = np.load(os.path.join(ROOT, "work/hero", preset, "body.npz")); import collide
    bv = R.skin(b["v"] + [0, 0, collide.SOLE], b["W"], names, J, {n: (G[n][0], G[n][1]) for n in names}) if pose is not None else None
    if bv is None:
        bv = sum(b["W"][:, k:k + 1] * ((b["v"] + [0, 0, collide.SOLE] - J[n]) @ G[n][0].T + G[n][1]) for k, n in enumerate(names))
    f = D["tshirt_f"]; ok = D["tshirt_lip"] < .5; f = f[ok[f].all(1)]; q = to(te[f].reshape(-1, 3).reshape(len(f), 3, 3).mean(1)); n = np.cross(te[f[:, 1]] - te[f[:, 0]], te[f[:, 2]] - te[f[:, 0]]); front = n @ fw > 0
    keep = front & (np.abs(q[:, 0]) < .12); q = q[keep]
    tb = b["W"][:, [names.index(k) for k in ("Hips", "Spine", "Chest", "UpperChest", "LeftUpperLeg", "RightUpperLeg")]].sum(1) > .6
    sup = np.r_[to(bv[tb]), to(posed("trousers", pose, R._drivers(J, {n: G[n][0] for n in names})))]
    tuck = off = 0.0
    for c in np.arange(-.09, .091, .03):
        m = np.abs(q[:, 0] - c) < .02
        if m.sum() < 8:
            continue
        a, z = q[m, 1], q[m, 2]; z0 = z.min(); hem = a[z < z0 + .025].mean(); belly = [a[(z >= h) & (z < h + .03)].mean() for h in np.arange(z0 + .05, z0 + .23, .03) if ((z >= h) & (z < h + .03)).any()]
        tuck = max(tuck, max(belly) - hem)
        sm = np.abs(sup[:, 0] - c) < .02; sa, sz = sup[sm, 1], sup[sm, 2]
        for h in np.arange(z0 + .02, z0 + .26, .03):
            k = (z >= h) & (z < h + .03); hold = sa[(sz >= h - .02) & (sz < z0 + .46)]
            if k.any() and len(hold):
                off = max(off, a[k].mean() - hold.max())
    return tuck, off


def elbow_test(te, tn, pose):
    """Upper-arm skin outside its sleeve above the hem, on the elbow end (further up it is inside the shirt): how many points, how far out."""
    G = bones(pose); sv = posed("skin", pose, {}); lip = D["tshirt_lip"] > .5; F = D["tshirt_f"]; W = D["tshirt_W"]; many, most = 0, 0.0
    for s, g in (("Left", 1), ("Right", -1)):
        o = G[s + "UpperArm"][1]; ax = G[s + "LowerArm"][1] - o; L = np.linalg.norm(ax); ax = ax / L
        e1 = np.cross(ax, [.3, .2, 1.0]); e1 /= np.linalg.norm(e1); e2 = np.cross(ax, e1)
        cyl = lambda p: ((p - o) @ ax, np.arctan2((p - o) @ e2, (p - o) @ e1), np.hypot((p - o) @ e1, (p - o) @ e2))
        sl = (W[:, names.index(s + "UpperArm")] + W[:, names.index(s + "LowerArm")] > .8) & ~lip; a, th, _ = cyl(te[sl]); f = F[sl[F].all(1)]
        cn = np.cross(te[f[:, 1]] - te[f[:, 0]], te[f[:, 2]] - te[f[:, 0]]); P = np.r_[te[sl], te[f].mean(1)]; N = np.r_[tn[sl], cn / np.maximum(np.linalg.norm(cn, axis=1, keepdims=True), 1e-12)]
        k = np.where((D["skin_kind"] == 0) & (np.sign(D["skin_rest"][:, 0]) == g))[0]; h, ths, r = cyl(sv[k]); ra = J[s + "LowerArm"] - J[s + "UpperArm"]; up = (D["skin_rest"][k] - J[s + "UpperArm"]) @ ra / (ra @ ra)
        m = (h > .5 * L) & (h < 1.25 * L) & (r < .09) & (up < 1) & (up > .62); k, h, ths = k[m], h[m], ths[m]         # not the forearm, which comes out below and may be bent up past the hem; nor the armpit, where the nearest cloth is the shirt's side, not the sleeve
        hem = np.array([a[np.abs(np.angle(np.exp(1j * (th - t)))) < .35].max() for t in ths]); d, i = cKDTree(P).query(sv[k]); sd = ((sv[k] - P[i]) * N[i]).sum(1)
        bad = (h < hem - .003) & (sd > .001) & (d < .025); many += int(bad.sum()); most = max(most, float(sd[bad].max()) if bad.any() else 0)
    return many, most


SF = D["tshirt_f"][~(D["tshirt_lip"] > .5)[D["tshirt_f"]].any(1)]; SW = M.weld_by_pos(D["tshirt_v"])
_e = np.sort(np.r_[SW[SF][:, [0, 1]], SW[SF][:, [1, 2]], SW[SF][:, [2, 0]]], axis=1); _o = np.lexsort((_e[:, 1], _e[:, 0])); _e = _e[_o]; _fi = np.tile(np.arange(len(SF)), 3)[_o]
_a = np.where((_e[1:] == _e[:-1]).all(1))[0]; EDGE, PAIR = _e[_a], np.c_[_fi[_a], _fi[_a + 1]]; REP = np.zeros(SW.max() + 1, int); REP[SW] = np.arange(len(SW))


def fold_test(te, pose):
    """Length of cloth folded back on itself near the armpits, and elsewhere, metres."""
    G = bones(pose); n = np.cross(te[SF[:, 1]] - te[SF[:, 0]], te[SF[:, 2]] - te[SF[:, 0]]); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    a, b = te[REP[EDGE[:, 0]]], te[REP[EDGE[:, 1]]]; sharp = (n[PAIR[:, 0]] * n[PAIR[:, 1]]).sum(1) < np.cos(np.radians(110)); L = np.linalg.norm(a - b, axis=1) * sharp
    pit = np.minimum(*[np.linalg.norm((a + b) / 2 - G[s + "UpperArm"][1], axis=1) for s in ("Left", "Right")]) < .20
    return L[pit].sum(), L[~pit].sum()


def winding(p, v, f, ch=400):
    """How many times the surface goes round each point: 1 inside, 0 outside, in between near an open end."""
    w = np.zeros(len(p)); a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
    for i in range(0, len(p), ch):
        q = p[i:i + ch, None]; A, B, Cc = a - q, b - q, c - q
        la, lb, lc = [np.linalg.norm(z, axis=2) for z in (A, B, Cc)]
        num = np.einsum("pti,pti->pt", A, np.cross(B, Cc)); den = la * lb * lc + (A * B).sum(2) * lc + (B * Cc).sum(2) * la + (Cc * A).sum(2) * lb
        w[i:i + ch] = 2 * np.arctan2(num, den).sum(1) / (4 * np.pi)
    return w


fail = tried = 0
CLIPS = [(f"{c} {t:.1f} s", (c, t)) for c, ts in (("139_02", (0, 2, 4, 6)), ("140_06", (0, 8, 16)), ("137_28", (0, 10, 20)), ("140_08", (2.7, 3.5, 5.4))) for t in ts] if "--motion" in sys.argv else []
for nm, pose in [*(("T pose", None), ("bind", R.BIND), ("half crouch", R.blend(R.BIND, R.CROUCH, .4)), ("stance", R.STANCE), ("0.7 crouch", R.blend(R.BIND, R.CROUCH, .7)), ("crouch", R.CROUCH), ("arms up", R.ARMSUP), ("idle", R.IDLE), ("stance, arms up", {**R.STANCE, **{k: R.ARMSUP[k] for k in R.ARMSUP if "Arm" in k or "Shoulder" in k}})), *CLIPS]:
    sh = R._drivers(J, {n: g[0] for n, g in bones(pose).items()})
    tr = posed("trousers", pose, sh); te = posed("tshirt", pose, sh)
    ok = D["trousers_lip"] < .5
    f = D["trousers_f"]; f = f[ok[f].all(1)]                             # the folded-in hems face the other way: they must not tilt the outside normals
    weld = M.weld_by_pos(D["trousers_v"]); weld[~ok] += weld.max() + 1; n = M.normals(tr, f, weld)
    sx, sn = np.r_[tr[ok], tr[f].mean(1)], np.r_[n[ok], n[f].mean(1)]; sn /= np.maximum(np.linalg.norm(sn, axis=1, keepdims=True), 1e-9)
    tn = M.normals(te, D["tshirt_f"], M.weld_by_pos(D["tshirt_v"]))
    d, i = cKDTree(sx).query(te, k=4); w = 1 / (d + .002) ** 2; w /= w.sum(1, keepdims=True)
    sd = (((te[:, None] - sx[i]) * sn[i]).sum(2) * w).sum(1); agree = ((sn[i] * w[:, :, None]).sum(1) * tn).sum(1)
    # a shirt point further than 3 cm off whose nearest trouser point is mostly sideways along the cloth is above the open waist rim, not over or in the trousers
    above = (d[:, 0] > .03) & (np.abs(((te - sx[i[:, 0]]) * sn[i[:, 0]]).sum(1)) < .5 * d[:, 0])
    cov = (D["tshirt_lip"] < .5) & ~above & (d[:, 0] < .08) & (te[:, 2] < tr[:, 2].max() + .015) & (agree > .2)
    bad = cov & (sd < -.001)
    # the nearest trouser surface may be the far side of a fold, which faces inwards; whether the point is inside is settled by how far the
    # trousers go round it: just inside the cloth that is at least 0.5 even at the open waist, outside a fold it is close to 0
    q_ = np.where(bad)[0]; bad[q_[winding(te[q_], tr, f) < .25]] = False
    pc = 100 * bad.sum() / max(cov.sum(), 1); fail += pc > 1.5; tried += 1
    print(("ok   " if pc <= 1.5 else "FAIL "), f"{nm:16s} {bad.sum():4d} of {cov.sum():5d} covered shirt points inside the trousers = {pc:.1f} %, deepest {-sd[bad].min()*1000 if bad.any() else 0:.0f} mm  weights {({k: round(v, 2) for k, v in sh.items() if v > .01})}")
    tf = D["tshirt_f"]; tf = tf[(D["tshirt_lip"] < .5)[tf].all(1)]; cen = te[tf].mean(1); ar = np.linalg.norm(np.cross(te[tf[:, 1]] - te[tf[:, 0]], te[tf[:, 2]] - te[tf[:, 0]]), axis=1)
    ins = cKDTree(sx).query(cen)[0] < .15; ins[ins] = winding(cen[ins], tr, f) > .5; pc = 100 * ar[ins].sum() / ar.sum(); fail += pc > .5; tried += 1
    dep = cKDTree(sx).query(cen[ins])[0].max() * 1000 if ins.any() else 0
    print(("ok   " if pc <= .5 else "FAIL "), f"{'':16s} {pc:.2f} % of the shirt's area is inside the trouser legs, deepest {dep:.0f} mm")
    c2, b2, s2 = skin_test(te, tn, pose); pc = 100 * b2.sum() / max(c2.sum(), 1); fail += pc > 1.5; tried += 1
    print(("ok   " if pc <= 1.5 else "FAIL "), f"{'':16s} {b2.sum():4d} of {c2.sum():5d} shirt points over skin are inside it = {pc:.1f} %, deepest {-s2[b2].min()*1000 if b2.any() else 0:.0f} mm")
    many, most = elbow_test(te, tn, pose); fail += many > 0; tried += 1
    print("FAIL " if many else "ok   ", f"{'':16s} {many} points of arm skin outside the sleeve above its hem, furthest {most*1000:.1f} mm")
    pit, els = fold_test(te, pose); bad = pit > .40 or (els > .40 and "crouch" not in nm and "140_08" not in nm); fail += bad; tried += 1
    print("FAIL " if bad else "ok   ", f"{'':16s} folded back on itself: {pit*100:.0f} cm near the armpits (at most 40), {els*100:.0f} cm elsewhere")
    if nm in ("T pose", "bind", "idle"):
        tuck, off = hang_test(te, pose); bad = tuck > .015 or (off > .025 and nm != "T pose"); fail += bad; tried += 1
        print("FAIL " if bad else "ok   ", f"{'':16s} shirt front hangs: hem tucked in {tuck*1000:.0f} mm (at most 15), stands off {off*1000:.0f} mm (at most 25)")
print("failed", fail, f"of {tried} checks")
sys.exit(int(fail > 0))
