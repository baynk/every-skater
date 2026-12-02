#!/usr/bin/env python3
"""What the moving cloth has to know about the garments: writes game/char/hero/cloth.bin, read by game/src/anim/cloth_sim.gd.

  .venv/bin/python -I tools/char/hero/cloth_data.py [PRESET] [--out FILE]

Needs the installed hero (game/char/hero/hero.glb), work/hero/PRESET/{parts,body}.npz, the meshes in the engine's own vertex order
(work/hero/PRESET/engine, by tools/char/godot/dump_engine.gd) and the bone poses of the game's moves (work/cloth/poses.bin, by
tools/char/godot/dump_game_poses.gd). tools/char/install_hero.sh runs all of it.

Particles, in this order: cloth (trousers, then shirt; vertices at one place are one particle), followers (the folded-in hems, which go
where the cloth beside them goes), body (points of the skin and the shoes that cloth may not pass; they move with the bones only).
"""
import json, os, struct, sys
import numpy as np
import scipy.sparse as sp
from scipy.sparse.csgraph import dijkstra
from scipy.spatial import cKDTree
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import engine_mesh as E, meshutil as M, rigmath as R
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
arg = [a for a in sys.argv[1:] if a[0] != "-"]
OUT = sys.argv[sys.argv.index("--out") + 1] if "--out" in sys.argv else os.path.join(ROOT, "game/char/hero/cloth.bin")
preset = next((a for a in arg if a != OUT), "hero")
WD = os.path.join(ROOT, "work/hero", preset)
P = np.load(os.path.join(WD, "parts.npz"), allow_pickle=True); BODY = np.load(os.path.join(WD, "body.npz"), allow_pickle=True); RIGT = np.load(os.path.join(WD, "rig_T.npz"))
G = E.Glb(os.path.join(ROOT, "game/char/hero/hero.glb")); C = E.C
SOLE = .022
names = [str(b) for b in P["bones"]][:-3]; J = {n: P["J"][i] for i, n in enumerate(names)}
GB = {n: (P["GB_R"][i], P["GB_x"][i]) for i, n in enumerate(names)}
RT = {n: RIGT["RT"][i] for i, n in enumerate(names)}; XT = {n: RIGT["XT"][i] for i, n in enumerate(names)}
JN = G.joints; JI = {n: i for i, n in enumerate(JN)}
unit = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-12)


# ------------------------------------------------------------------------------------------------ poses
def still_matrices(pose):
    """Skin matrices (joints, 3, 4) in engine axes for one of the still poses of test_layers.py."""
    g = {n: (RT[n], XT[n]) for n in names} if pose is None else R.fk(J, pose, 1, (0, 0, R.ground_root(J, pose)))
    out = np.zeros((len(JN), 3, 4)); out[:, :3, :3] = np.eye(3)
    for i, n in enumerate(JN):
        b = n if n in g else ("Head" if n in ("Jaw", "LeftEye", "RightEye") else None)
        if b is None:
            continue
        A = g[b][0] @ GB[b][0].T; t = g[b][1] - A @ GB[b][1]
        out[i, :, :3] = C @ A @ C.T; out[i, :, 3] = C @ t
    return out, R._drivers(J, {n: g[n][0] for n in g})


def game_poses(path):
    b = open(path, "rb").read(); n = struct.unpack("<I", b[:4])[0]; h = json.loads(b[4:4 + n]); a = np.frombuffer(b[4 + n:], "<f4").reshape(h["frames"], h["stride"])
    assert h["binds"] == JN, "poses.bin is of another skeleton"
    ns = len(h["shapes"])
    return h, a[:, 0], a[:, 1:13].reshape(-1, 3, 4), a[:, 13:13 + ns], a[:, 13 + ns:].reshape(len(a), -1, 3, 4)


def skin(v, jn, w, MM):
    B = np.einsum("vk,vkij->vij", w, MM[jn])
    return np.einsum("vij,vj->vi", B[:, :, :3], v) + B[:, :, 3], B[:, :, :3]


def top4(W):
    o = np.argsort(-W, axis=1)[:, :4]; w = np.take_along_axis(W, o, 1); return o, w / w.sum(1, keepdims=True)


# ------------------------------------------------------------------------------------------------ cloth particles
GARM = (("trousers", "TrousersMesh"), ("tshirt", "TshirtMesh"))
SHAPES = sorted({k for _, m in GARM for k in G.parts[m]["shapes"]})
parts = []                                                                    # per garment: dict
base = 0
for part, mesh in GARM:
    g = G.parts[mesh]; lip = P[part + "_lip"] > .5; v = g["v"]; f = g["f"]
    key = np.round(v * 1e5).astype(np.int64)
    uk, inv = np.unique(key[~lip], axis=0, return_inverse=True); inv = inv.ravel()
    pid = np.full(len(v), -1); pid[~lip] = inv
    rep = np.zeros(len(uk), int); rep[inv] = np.where(~lip)[0]
    fo = f[(~lip)[f].all(1)]; tf = pid[fo]
    tf = tf[(tf[:, 0] != tf[:, 1]) & (tf[:, 1] != tf[:, 2]) & (tf[:, 0] != tf[:, 2])]
    e = np.sort(np.r_[tf[:, [0, 1]], tf[:, [1, 2]], tf[:, [2, 0]]], axis=1); eu, cnt = np.unique(e, axis=0, return_counts=True)
    parts.append(dict(part=part, mesh=mesh, lip=lip, pid=pid, rep=rep, tf=tf, e=eu, rim=eu[cnt == 1], base=base, v=v, f=f, n=g["n"], uv=g["uv"], jn=g["jn"], w=g["w"], shapes=g["shapes"]))
    base += len(uk)
NC = base
x0 = np.concatenate([q["v"][q["rep"]] for q in parts]); n0 = np.zeros((NC, 3)); garment = np.concatenate([np.full(len(q["rep"]), k) for k, q in enumerate(parts)])
jn = np.concatenate([q["jn"][q["rep"]] for q in parts]); wt = np.concatenate([q["w"][q["rep"]] for q in parts])
EDGE = np.concatenate([q["e"] + q["base"] for q in parts]); TRI = np.concatenate([q["tf"] + q["base"] for q in parts])
rim = np.zeros(NC, bool)
for q in parts:
    rim[(q["rim"] + q["base"]).ravel()] = True
for k in range(3):
    np.add.at(n0, TRI[:, k], np.cross(x0[TRI[:, 1]] - x0[TRI[:, 0]], x0[TRI[:, 2]] - x0[TRI[:, 0]]))
n0 = unit(n0)
dshape = {k: np.zeros((NC, 3)) for k in SHAPES}
for q in parts:
    for k, (dv, dn) in q["shapes"].items():
        dshape[k][q["base"]:q["base"] + len(q["rep"])] = dv[q["rep"]]

# ------------------------------------------------------------------------------------------------ followers (hem lips)
def closest_tri(p, v, f, near=24):
    """Nearest triangle to each point: its three corners and the weights of them."""
    cen = v[f].mean(1); _, cand_ = cKDTree(cen).query(p, k=min(near, len(f))); out_c, out_w = np.zeros((len(p), 3), int), np.zeros((len(p), 3)); far = np.zeros(len(p))
    for i in range(len(p)):
        t = f[cand_[i]]; a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]; ab, ac, ap = b - a, c - a, p[i] - a
        d00, d01, d11 = (ab * ab).sum(1), (ab * ac).sum(1), (ac * ac).sum(1); d20, d21 = (ap * ab).sum(1), (ap * ac).sum(1); den = np.maximum(d00 * d11 - d01 * d01, 1e-18)
        w1, w2 = (d11 * d20 - d01 * d21) / den, (d00 * d21 - d01 * d20) / den; w = np.stack([1 - w1 - w2, w1, w2], 1); ins = (w >= 0).all(1)
        # outside the triangle: the nearest point of its edges
        best = np.full(len(t), np.inf); bw = w.copy()
        q = (w[:, :, None] * np.stack([a, b, c], 1)).sum(1); best[ins] = np.linalg.norm(q[ins] - p[i], axis=1)
        for j, (e0, e1) in enumerate(((0, 1), (1, 2), (2, 0))):
            A_, B_ = v[t[:, e0]], v[t[:, e1]]; u = np.clip(((p[i] - A_) * (B_ - A_)).sum(1) / np.maximum(((B_ - A_) ** 2).sum(1), 1e-18), 0, 1); q = A_ + u[:, None] * (B_ - A_); d = np.linalg.norm(q - p[i], axis=1)
            up = ~ins & (d < best); best[up] = d[up]; z = np.zeros((len(t), 3)); z[:, e0], z[:, e1] = 1 - u, u; bw[up] = z[up]
        k = best.argmin(); out_c[i], out_w[i], far[i] = t[k], bw[k], best[k]
    return out_c, out_w, far


fx, fn, fj, fw, lead3, leadw, fshape = [], [], [], [], [], [], {k: [] for k in SHAPES}
for q in parts:
    li = np.where(q["lip"])[0]
    kk = np.round(np.c_[q["v"][li] * 1e5, q["n"][li] * 1e2]).astype(np.int64); u, inv = np.unique(kk, axis=0, return_inverse=True); inv = inv.ravel()
    r = np.zeros(len(u), int); r[inv] = li
    fid = np.full(len(q["v"]), -1); fid[li] = inv + sum(len(a) for a in fx); q["fid"] = fid
    c3, w3, far = closest_tri(q["v"][r], q["v"][q["rep"]], q["tf"]); print(f"{q['part']}: {len(q['rep'])} particles, {len(u)} hem followers, furthest from the cloth they follow {far.max()*1000:.1f} mm")
    fx.append(q["v"][r]); fn.append(q["n"][r]); lead3.append(c3 + q["base"]); leadw.append(w3); fj.append(q["jn"][r]); fw.append(q["w"][r])
    for k in SHAPES:
        fshape[k].append(q["shapes"][k][0][r] if k in q["shapes"] else np.zeros((len(r), 3)))
fx, fn, fj, fw, lead3, leadw = map(np.concatenate, (fx, fn, fj, fw, lead3, leadw)); NF = len(fx); lead = lead3[np.arange(NF), leadw.argmax(1)]
fshape = {k: np.concatenate(a) for k, a in fshape.items()}

# ------------------------------------------------------------------------------------------------ body points
rng = np.random.default_rng(7)


def thin(x, gap):
    """Indices of points at least `gap` apart, taken in random order."""
    t = cKDTree(x); gone = np.zeros(len(x), bool); keep = []
    for i in rng.permutation(len(x)):
        if not gone[i]:
            keep.append(i); gone[t.query_ball_point(x[i], gap)] = True
    return np.array(sorted(keep))


# the body was made standing straight, the garments were cut round it in the bind pose: bend it into that first
bA = BODY["v"] + [0, 0, SOLE]; bv = np.zeros_like(bA)
for i_, n_ in enumerate(str(b) for b in BODY["names"]):
    w_ = BODY["W"][:, i_:i_ + 1]
    bv += w_ * ((bA - J[n_]) @ GB[n_][0].T + GB[n_][1])
bv = bv @ C.T; bq = BODY["quads"]; bt = np.r_[bq[:, [0, 1, 2]], bq[:, [0, 2, 3]]]
bn = np.zeros_like(bv)
for k in range(3):
    np.add.at(bn, bt[:, k], np.cross(bv[bt[:, 1]] - bv[bt[:, 0]], bv[bt[:, 2]] - bv[bt[:, 0]]))
bn = unit(bn); bW = BODY["W"]; bnm = [str(b) for b in BODY["names"]]
if np.median(((bv - bv.mean(0)) * bn).sum(1)) < 0:
    bn = -bn
bad = bW[:, [i for i, n in enumerate(bnm) if any(k in n for k in ("Head", "Hand", "Thumb", "Index", "Middle", "Ring", "Little", "Toes", "Foot"))]].sum(1) > .4
near, _ = cKDTree(x0).query(bv); use = np.where(~bad & (near < .10))[0]
use = use[thin(bv[use], .017)]
# socks stand off the skin: their own points instead of the skin's
sv_ = P["skin_v"] @ C.T; sn_ = P["skin_n"] @ C.T; so_ = np.where(P["skin_kind"] == 3)[0]; so_ = so_[thin(sv_[so_], .014)]
use = use[cKDTree(sv_[P["skin_kind"] == 3]).query(bv[use])[0] > .012]
oj, ow = top4(np.r_[bW[use], P["skin_W"][so_][:, [names.index(n) for n in bnm]]]); bj = np.array([JI[n] for n in bnm])[oj]
bx_, bn_ = np.r_[bv[use], sv_[so_]], np.r_[bn[use], sn_[so_]]
sh = G.parts["ShoesMesh"]; sk, sinv = np.unique(np.round(sh["v"] * 1e5).astype(np.int64), axis=0, return_inverse=True); sr = np.zeros(len(sk), int); sr[sinv.ravel()] = np.arange(len(sh["v"]))
sx = sh["v"][sr]; stn = np.zeros_like(sx); sf = sinv.ravel()[sh["f"]]
for k in range(3):
    np.add.at(stn, sf[:, k], np.cross(sx[sf[:, 1]] - sx[sf[:, 0]], sx[sf[:, 2]] - sx[sf[:, 0]]))
stn = unit(stn); si = np.where((sx[:, 1] > .03) & (np.linalg.norm(stn, axis=1) > .5))[0]
# the outside of the shoe only: a lining looks at the other side of its own shoe
def sees_itself(x, n, v, f, far):
    """Which points, looking along their normals, see the mesh nearer than `far`."""
    a, e1, e2 = v[f[:, 0]], v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]; hit = np.zeros(len(x), bool)
    for i in range(len(x)):
        h = np.cross(n[i], e2); det = (e1 * h).sum(1); ok = np.abs(det) > 1e-14; inv = np.where(ok, 1 / np.where(ok, det, 1), 0); s_ = x[i] - a; u = (s_ * h).sum(1) * inv; q = np.cross(s_, e1)
        w_ = (q @ n[i]) * inv; t = (e2 * q).sum(1) * inv; hit[i] = (ok & (u > 0) & (w_ > 0) & (u + w_ < 1) & (t > .004) & (t < far)).any()
    return hit


si = si[thin(sx[si], .012)]; si = si[~sees_itself(sx[si], stn[si], sx, sf, .12)]
for s_ in (1, -1):
    c_ = sx[sx[:, 0] * s_ > 0].mean(0); o_ = ((sx[si] - c_)[:, [0, 2]] * stn[si][:, [0, 2]]).sum(1)
    si = si[~((sx[si][:, 0] * s_ > 0) & (o_ < 0) & (stn[si][:, 1] < .85))]
kx = np.r_[bx_, sx[si]]; kn = np.r_[bn_, stn[si]]; kj = np.r_[bj, sh["jn"][sr][si]]; kw = np.r_[ow, sh["w"][sr][si]]
NB = len(kx); KIND = np.r_[np.zeros(len(bx_), int), np.ones(len(si), int)]

# the cores of legs, feet and arms: strings of balls inside the skin, so that a limb that swings fast cannot pass through the cloth between
# two steps. Each ball is a particle that goes with the bones; segs: the balls that follow each other.
Jb = {n: C @ GB[n][1] for n in names}
full = lambda W, nm: np.stack([W[:, nm.index(n)] if n in nm else np.zeros(len(W)) for n in names], 1)
W_body = full(bW, bnm); px_ = np.r_[bv[~(cKDTree(sv_[P["skin_kind"] == 3]).query(bv)[0] < .012)], sv_[P["skin_kind"] == 3]]
pw_ = np.r_[W_body[~(cKDTree(sv_[P["skin_kind"] == 3]).query(bv)[0] < .012)], P["skin_W"][P["skin_kind"] == 3][:, :len(names)]]
core_x, core_r, core_w, segs, seg_limb = [], [], [], [], []


def ball(x, r, w):
    core_x.append(x); core_r.append(r); core_w.append(w); return len(core_x) - 1


def section(a, b, u, mine, pct=12, add=-.003, half=.014):
    """Middle and inner radius of the limb's section at u between joints a and b (by rays on the body's surface), and the mean skin weights there."""
    L_ = np.linalg.norm(b - a); ax = (b - a) / L_; e1 = unit(np.cross(ax, [.3, .2, .93])); e2 = np.cross(ax, e1); th_ = np.arange(32) / 32 * 2 * np.pi
    al = (px_ - a) @ ax; near_ = mine & (np.linalg.norm(px_ - a - al[:, None] * ax, axis=1) < .13); m = near_ & (np.abs(al - u * L_) < half)
    while m.sum() < 14:
        half += .003; m = near_ & (np.abs(al - u * L_) < half)
    q = np.c_[(px_[m] - a) @ e1, (px_[m] - a) @ e2]; c = (q.max(0) + q.min(0)) / 2
    for _ in range(4):                                                        # rays from the middle, then a better middle
        o = a + ax * (u * L_) + e1 * c[0] + e2 * c[1]; d_ = np.cos(th_)[:, None] * e1 + np.sin(th_)[:, None] * e2; va, v1, v2 = bv[bt[:, 0]], bv[bt[:, 1]] - bv[bt[:, 0]], bv[bt[:, 2]] - bv[bt[:, 0]]
        nr = np.linalg.norm(va - o, axis=1) < .2; va, v1, v2 = va[nr], v1[nr], v2[nr]; t_ = np.full(len(d_), .13)
        for i in range(len(d_)):
            h = np.cross(d_[i], v2); det = (v1 * h).sum(1); ok = np.abs(det) > 1e-14; inv = np.where(ok, 1 / np.where(ok, det, 1), 0); s__ = o - va; uu = (s__ * h).sum(1) * inv; qq = np.cross(s__, v1); ww = (qq @ d_[i]) * inv; t = (v2 * qq).sum(1) * inv
            hit = ok & (uu >= 0) & (ww >= 0) & (uu + ww <= 1) & (t > .005); t_[i] = min(t_[i], t[hit].min()) if hit.any() else t_[i]
        pq = t_[:, None] * np.c_[np.cos(th_), np.sin(th_)]; far = t_ < np.median(t_) * 1.5; c = c + .5 * (np.percentile(pq[far], 92, axis=0) + np.percentile(pq[far], 8, axis=0))
    return o, np.percentile(t_, pct) + add, pw_[m].mean(0)


for s_, sd_ in ((1, "Left"), (-1, "Right")):
    I_ = lambda n: names.index(sd_ + n)
    th, sn3 = pw_[:, I_("UpperLeg")] > .5, pw_[:, I_("LowerLeg")] > .5
    hip, kne, ank = Jb[sd_ + "UpperLeg"], Jb[sd_ + "LowerLeg"], Jb[sd_ + "Foot"]
    st = [ball(*section(hip, kne, u, th, 40, 0)) for u in (.38, .60, .82)]
    st += [ball(*section(hip, kne, .985, th | sn3, 25, 0))]
    st += [ball(*section(kne, ank, u, sn3 | (pw_[:, I_("Foot")] > .3), 60, 0)) for u in (.14, .30, .46)]
    st += [ball(*section(kne, ank, u, sn3 | (pw_[:, I_("Foot")] > .3), 60, .003)) for u in (.62, .78)] + [ball(*section(kne, ank, .90, sn3 | (pw_[:, I_("Foot")] > .3), 40, .003))]
    for a_, b_ in zip(st, st[1:]):
        segs.append((a_, b_)); seg_limb.append((s_, "leg"))
    # the shoe: from the ankle to the heel, and over the instep to the toes
    sm = sx[:, 0] * s_ > 0; q_ = sx[sm]; qw = sh["w"][sr][sm]; qj = sh["jn"][sr][sm]; hd = unit(np.array([*(np.linalg.svd(q_[:, [0, 2]] - q_[:, [0, 2]].mean(0), full_matrices=False)[2][0])])); hd = hd if hd[1] > 0 else -hd
    al_ = q_[:, [0, 2]] @ hd; lo_, hi_ = al_.min(), al_.max(); fb = []
    lat_ = np.array([-hd[1], hd[0]])

    def shoe_ball(u, off, r_, y_):
        """A ball in the shoe: u along it from the heel, off to the side and y_ up from the ground, metres."""
        m = np.abs(al_ - (lo_ + u * (hi_ - lo_))) < .016; lat = q_[m][:, [0, 2]] @ lat_; c2 = hd * (lo_ + u * (hi_ - lo_)) + lat_ * ((lat.max() + lat.min()) / 2 + off); ww = np.zeros(len(names))
        for k in range(4):
            np.add.at(ww, [names.index(JN[j]) for j in qj[m][:, k]], qw[m][:, k] / m.sum())
        return ball(np.array([c2[0], y_, c2[1]]), r_, ww)
    ridge = [shoe_ball(.13, 0, .036, .066), shoe_ball(.36, 0, .042, .064), shoe_ball(.52, 0, .034, .064), shoe_ball(.70, 0, .032, .042), shoe_ball(.86, 0, .026, .032)]
    strings = [[st[-1], ridge[1]], ridge] + [[shoe_ball(.50, z * .025, .026, .052), shoe_ball(.70, z * .029, .026, .040), shoe_ball(.84, z * .020, .024, .033)] for z in (1, -1)]
    for str_ in strings:
        for a_, b_ in zip(str_, str_[1:]):
            segs.append((a_, b_)); seg_limb.append((s_, "leg"))
ARM0 = []                                                                                 # first ball of each arm
for s_, sd_ in ((1, "Left"), (-1, "Right")):
    I_ = lambda n: names.index(sd_ + n); ARM0.append(len(core_x))
    ua, fa = pw_[:, I_("UpperArm")] > .5, pw_[:, I_("LowerArm")] > .5; sh_, elb, wri = Jb[sd_ + "UpperArm"], Jb[sd_ + "LowerArm"], Jb[sd_ + "Hand"]
    ha = pw_[:, I_("Hand")] > .3
    st = [ball(*section(sh_, elb, u, ua, 70, .001)) for u in (.30, .46, .62, .82)] + [ball(*section(sh_, elb, .985, ua | fa, 60, .001))] + [ball(*section(elb, wri, u, fa | ha, 70, .001)) for u in (.18, .42, .70, .97)]
    hd_ = unit(Jb[sd_ + "MiddleProximal"] - wri) if sd_ + "MiddleProximal" in Jb else unit(wri - elb); wh = np.zeros(len(names)); wh[I_("Hand")] = 1
    st += [ball(wri + hd_ * .055, .022, wh), ball(wri + hd_ * .105, .018, wh)]
    for a_, b_ in zip(st, st[1:]):
        segs.append((a_, b_)); seg_limb.append((s_, "arm"))
HIP = {}                                                                                  # the tops of the thighs: only the shirt lies on those
for s_, sd_ in ((1, "Left"), (-1, "Right")):
    I_ = lambda n: names.index(sd_ + n); hip, kne = Jb[sd_ + "UpperLeg"], Jb[sd_ + "LowerLeg"]; th = pw_[:, I_("UpperLeg")] > .4
    # a ball that comes to where the trousers do in front (the shirt's thigh is the trousers')
    o_ = hip + (kne - hip) * .10; q_ = x0[(garment == 0) & (np.abs(x0[:, 1] - o_[1]) < .02) & (np.abs(x0[:, 0] - o_[0]) < .02)]; r_ = .088; o_[2] = q_[:, 2].max() - r_ - .002; w_ = np.zeros(len(names)); w_[I_("UpperLeg")] = 1
    HIP[s_] = len(segs); a_ = ball(o_, r_, w_); segs.append((a_, next(q for q, l in zip(segs, seg_limb) if l == (s_, "leg"))[0])); seg_limb.append((s_, "hip"))
TRK0 = len(core_x)
for n_ in ("Hips", "Spine", "Chest", "UpperChest", "Neck"):                    # the trunk's own line: only tells which way is inwards
    w_ = np.zeros(len(names)); w_[names.index(n_)] = 1; ball(Jb[n_] if n_ != "Hips" else Jb["Hips"] + [0, -.10, 0], .05, w_)
NK = len(core_x); core_x, core_r, core_w = np.array(core_x), np.array(core_r), np.array(core_w)
kj_, kw_ = top4(core_w); kj_ = np.array([JI[n] for n in names])[kj_]
print("core balls", NK, "segments", len(segs), "radii mm", (core_r * 1000).round(0).astype(int).tolist())
kx = np.r_[kx, core_x]; kn = np.r_[kn, np.tile([0, 1.0, 0], (NK, 1))]; kj = np.r_[kj, kj_]; kw = np.r_[kw, kw_]; KIND = np.r_[KIND, np.full(NK, 2)]; NB += NK; NT = NC + NF + NB
segs = np.array(segs) + NT - NK; seg_limb = np.array([(a, {"leg": 0, "arm": 1, "hip": 2}[b]) for a, b in seg_limb])
print(f"cloth {NC} (trousers {len(parts[0]['rep'])}, shirt {len(parts[1]['rep'])}), followers {NF}, body {len(use)} + socks {len(so_)} + shoes {len(si)}, all {NT}; edges {len(EDGE)}, triangles {len(TRI)}")

# ------------------------------------------------------------------------------------------------ how free each bit of cloth is
el = np.linalg.norm(x0[EDGE[:, 0]] - x0[EDGE[:, 1]], axis=1)
graph = sp.coo_matrix((np.r_[el, el], (np.r_[EDGE[:, 0], EDGE[:, 1]], np.r_[EDGE[:, 1], EDGE[:, 0]])), shape=(NC, NC)).tocsr()
Wn = np.zeros((NC, len(JN)))
for k in range(4):
    np.add.at(Wn, (np.arange(NC), jn[:, k]), wt[:, k])
wb = lambda *b: Wn[:, [JI[n] for n in b]].sum(1)
tr, te = garment == 0, garment == 1
L, K0, WIND, DAMP = np.zeros(NC), np.zeros(NC), np.zeros(NC), np.zeros(NC)
# trousers: distance down from the belt
top = np.zeros(NC, bool); comp = sp.csgraph.connected_components(sp.coo_matrix((np.ones(len(parts[0]["rim"])), (parts[0]["rim"][:, 0], parts[0]["rim"][:, 1])), shape=(NC, NC)), directed=False)[1]
rr = np.where(rim & tr)[0]
for c in np.unique(comp[rr]):
    m = rr[comp[rr] == c]
    if x0[m, 1].mean() > .9:
        top[m] = True
dt, pre, src = dijkstra(graph, indices=np.where(top)[0], min_only=True, return_predecessors=True)
ip = lambda d, xs, ys: np.interp(d, xs, ys)
L[tr] = ip(dt[tr], [0, .05, .10, .20, .34, .47, .60, .75, .92, 1.1], [.0, .001, .004, .011, .022, .030, .042, .056, .070, .075])
K0[tr] = ip(dt[tr], [0, .10, .20, .34, .47, .60, .75, .92], [900, 500, 300, 200, 150, 95, 70, 55])
inner = np.clip((.055 - np.abs(x0[:, 0])) / .04, 0, 1) * np.clip((x0[:, 1] - .60) / .12, 0, 1)            # between the thighs there is no room
L[tr] *= 1 - .6 * inner[tr]
WIND[tr], DAMP[tr] = 1.4, 6.0
# shirt: distance from where it rests on the shoulders and the collar
ring = np.zeros(NC, bool); rr = np.where(rim & te)[0]
cm = {c: rr[comp2 == c] for comp2 in [sp.csgraph.connected_components(sp.coo_matrix((np.ones(len(parts[1]["rim"])), (parts[1]["rim"][:, 0] + parts[1]["base"], parts[1]["rim"][:, 1] + parts[1]["base"])), shape=(NC, NC)), directed=False)[1][rr]] for c in np.unique(comp2)}
collar = max(cm.values(), key=lambda m: x0[m, 1].mean()); hem = min(cm.values(), key=lambda m: x0[m, 1].mean())
db, _ = cKDTree(bv).query(x0)
shoulder = te & (n0[:, 1] > .45) & (x0[:, 1] > 1.36) & (db < .022) & (wb("LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm") < .55)
seed = shoulder.copy(); seed[collar] = True
ds, _, srcs = dijkstra(graph, indices=np.where(seed)[0], min_only=True, return_predecessors=True)
arm = np.clip((wb("LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm") - .35) / .4, 0, 1)
dsl = ds
Lb = ip(ds, [0, .04, .10, .20, .32, .45, .56, .64], [.002, .004, .010, .024, .044, .066, .082, .088]); Kb = ip(ds, [0, .05, .12, .22, .35, .5, .62], [900, 500, 280, 175, 115, 88, 75])
Ls = ip(ds, [0, .04, .10, .16, .22, .28], [.002, .005, .018, .038, .055, .060]); Ks = ip(ds, [0, .05, .12, .2, .28], [900, 450, 220, 130, 95])
L[te] = (Lb * (1 - arm) + Ls * arm)[te]; K0[te] = (Kb * (1 - arm) + Ks * arm)[te]
for m in (collar,):
    L[m] = 0
dc, _ = cKDTree(x0[collar]).query(x0); L[te & (dc < .02)] = np.minimum(L[te & (dc < .02)], .0015)
WIND[te], DAMP[te] = 3.2, 5.0

# what hangs on what: a belt goes with the pelvis, whatever the thighs do
def less_thigh(jn_, wt_, f):
    """Share f (per point) of what hangs on the thighs hangs on the hips instead."""
    jn_, wt_ = jn_.copy(), wt_.copy(); hp, ths = JI["Hips"], (JI["LeftUpperLeg"], JI["RightUpperLeg"])
    for i in np.where(f > 1e-3)[0]:
        give = 0.0
        for k in range(4):
            if jn_[i, k] in ths:
                give += f[i] * wt_[i, k]; wt_[i, k] *= 1 - f[i]
        if give <= 0:
            continue
        k = next((k for k in range(4) if jn_[i, k] == hp and wt_[i, k] > 0), None)
        if k is None:
            k = int(wt_[i].argmin()); jn_[i, k] = hp if wt_[i, k] <= give else jn_[i, k]; wt_[i, k] = 0 if jn_[i, k] == hp else wt_[i, k]
        wt_[i, k] += give
        wt_[i] /= wt_[i].sum()
    return jn_, wt_


sm = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
FREE = np.where(tr & (x0[:, 1] > .80), 1 - sm(.02, .14, dt), 0); fF = (FREE[lead3] * leadw).sum(1)
jn, wt = less_thigh(jn, wt, FREE); fj, fw = less_thigh(fj, fw, fF)
# ... the sides and the back of the shirt let go of a thigh as it is lifted (how much of it, at most), and it makes no dents in them
az0 = np.abs(np.degrees(np.arctan2(x0[:, 0], x0[:, 2] - .03))); spread = lambda a: np.r_[a, (a[lead3] * leadw).sum(1)]
LETGO = spread(np.where(te, (1 - arm) * sm(float(os.environ.get("GO_A", "30")), float(os.environ.get("GO_B", "125")), az0), 0)); DENT = spread(np.where(te, 1 - (1 - arm) * sm(50, 80, az0), 1))
for k in SHAPES:                                                                          # ... and what the shapes did about it goes with it
    q_ = 1 - np.r_[FREE, fF] if k[:-1] in ("Crouch", "Straight") else DENT if k[:-1] in ("Lap", "Bend") else np.ones(NC + NF)
    dshape[k] = dshape[k] * q_[:NC, None]; fshape[k] = fshape[k] * q_[NC:, None]
# smooth what was painted along the cloth
A = sp.coo_matrix((np.ones(2 * len(EDGE)), (np.r_[EDGE[:, 0], EDGE[:, 1]], np.r_[EDGE[:, 1], EDGE[:, 0]])), shape=(NC, NC)).tocsr(); A = sp.diags(1 / np.asarray(A.sum(1)).ravel()) @ A
hard = L < .0005
for _ in range(6):
    L = np.where(hard, L, .5 * L + .5 * (A @ L)); K0 = np.exp(.5 * np.log(K0) + .5 * (A @ np.log(K0)))
L[top] = 0; L[collar] = 0
print("leash mm, trousers:", [round(float(np.percentile(L[tr], p)) * 1000 if False else float(np.percentile(L[tr], p)) * 1000, 1) for p in (5, 25, 50, 75, 100)], "shirt:", [round(float(np.percentile(L[te], p)) * 1000, 1) for p in (5, 25, 50, 75, 100)], "hem", round(float(L[hem].mean()) * 1000, 1), "pinned", int((L <= 0).sum()))

# tethers: cloth cannot get further from where it hangs than it is long
anchor = np.full(NC, -1)
tight = np.where(te & (L < .006))[0]
_, _, sa = dijkstra(graph, indices=tight, min_only=True, return_predecessors=True); anchor[te] = sa[te]
tight = np.where(tr & (L < .005))[0]
_, _, sa = dijkstra(graph, indices=tight, min_only=True, return_predecessors=True); anchor[tr] = sa[tr]
knee = np.where(tr & (np.abs(dt - .47) < .02))[0]
_, _, sa = dijkstra(graph, indices=knee, min_only=True, return_predecessors=True); low = tr & (dt > .52); anchor[low] = sa[low]
anchor[anchor == np.arange(NC)] = -1; anchor[anchor < -1] = -1

# ------------------------------------------------------------------------------------------------ poses to look for contact in
half = R.blend(R.BIND, R.CROUCH, .4)
still = [(n, *still_matrices(p)) for n, p in (("T pose", None), ("bind", R.BIND), ("half crouch", half), ("stance", R.STANCE), ("0.7 crouch", R.blend(R.BIND, R.CROUCH, .7)), ("crouch", R.CROUCH), ("arms up", R.ARMSUP), ("idle", R.IDLE), ("stance, arms up", {**R.STANCE, **{k: R.ARMSUP[k] for k in R.ARMSUP if "Arm" in k or "Shoulder" in k}}))]
poses = [(n, m, w) for n, m, w in still]
gp = os.path.join(ROOT, "work/cloth/poses.bin")
if os.path.exists(gp):
    h, gt, gs, gw, gm = game_poses(gp)
    for i in range(0, len(gm), 23):
        poses.append((f"game {i}", gm[i].astype(float), dict(zip(h["shapes"], gw[i]))))
AX = np.r_[x0, fx, kx]; AN = np.r_[n0, fn, kn]; AJ = np.r_[jn, fj, kj]; AWt = np.r_[wt, fw, kw]
AD = {k: np.r_[dshape[k], fshape[k], np.zeros((NB, 3))] for k in SHAPES}


def target(mm, w):
    v = AX.copy()
    for k in SHAPES:
        if w.get(k, 0.0):
            v += w[k] * AD[k]
    x, B = skin(v, AJ, AWt, mm); n = unit(np.einsum("vij,vj->vi", B, AN))
    c = np.zeros((NC, 3))
    for k in range(3):
        np.add.at(c, TRI[:, k], np.cross(x[TRI[:, 1]] - x[TRI[:, 0]], x[TRI[:, 2]] - x[TRI[:, 0]]))
    n[:NC] = unit(c)
    return x, n


BI = np.arange(NC + NF, NT - NK); TI = np.where(tr)[0]; inner_t = np.where(tr)[0]
limbs = np.array([0] * NT); side = np.zeros(NT)
for s, b in ((1, "Left"), (-1, "Right")):
    for n_ in ("UpperLeg", "LowerLeg", "Foot", "Toes"):
        for k in range(4):
            side += s * AWt[:, k] * (AJ[:, k] == JI[b + n_])
# what the trousers cover is nothing to the shirt: caught between them and the skin it must find its way out, not settle
az = lambda p: np.arctan2(p[:, 0], p[:, 2] - .03); rimt = np.where(top)[0]; bare = []
for b_ in BI[KIND[:-NK] == 0]:
    d_ = np.abs(np.angle(np.exp(1j * (az(x0[rimt]) - az(AX[b_:b_ + 1]))))); bare.append(AX[b_, 1] > x0[rimt[d_ < .25], 1].mean() - .004)
BARE = BI[KIND[:-NK] == 0][np.array(bare)]; print("body under the shirt and not under the trousers:", len(BARE), "of", int((KIND[:-NK] == 0).sum()))
votes = {}
MAXC, NEAR = 14, .075
for pi, (nm, mm, w) in enumerate(poses):
    x, n = target(mm, w)
    for who, idx in ((np.where(tr)[0], BI), (np.where(te)[0], np.r_[BARE, inner_t])):
        d, i = cKDTree(x[idx]).query(x[who], k=8, distance_upper_bound=NEAR)
        for k in range(8):
            ok = d[:, k] < NEAR; a, c = who[ok], idx[i[ok, k]]
            ok2 = (n[a] * n[c]).sum(1) > -.15; a, c, dd = a[ok2], c[ok2], d[ok, k][ok2]
            opp = (side[a] * side[c] < -.15); a, c, dd = a[~opp], c[~opp], dd[~opp]          # one leg's cloth does not look for the other leg
            for p_, q_, r_ in zip(a, c, dd):
                votes[(int(p_), int(q_))] = votes.get((int(p_), int(q_)), 0) + (3 if pi < len(still) else 1) / (k + 1)
cand = [[] for _ in range(NC)]
for (p_, q_), s in votes.items():
    cand[p_].append((-s, q_))
cand = [[q for _, q in sorted(c)[:MAXC]] for c in cand]
print("contact candidates per particle:", np.percentile([len(c) for c in cand], [0, 5, 50, 95, 100]))
cs = np.r_[0, np.cumsum([len(c) for c in cand])]; cl = np.array([q for c in cand for q in c], int)

EPS, REACH = .006, .040


def depth(x, n):
    """Distance of every cloth particle from the body under it, with the same weighting of its candidates as the shader: near ones count most,
    and only those that face the way the cloth does (the calf behind a bent knee is not under the cloth of the thigh)."""
    own = np.repeat(np.arange(NC), np.diff(cs)); d = x[own] - x[cl]; d2 = (d * d).sum(1); ag = np.clip((n[own] * n[cl]).sum(1), 0, 1)
    wq = ag * ag / (d2 + EPS * EPS) ** 2; s = (d * n[cl]).sum(1)
    sw = np.bincount(own, wq, NC); sd = np.bincount(own, wq * s, NC) / np.maximum(sw, 1e-30); dm = np.full(NC, 9.0); np.minimum.at(dm, own, np.where(ag > .15, d2, 9.0))
    sd[(np.sqrt(dm) > REACH) | (sd < -.028)] = .05
    return sd


mar = np.full(NC, 1.0)
# where the still target of the shirt in a deep crouch is inside the trousers, that is no reason to let it in there in every other pose
# as well: the shader puts such places right by a little (CURE), frame by frame, from how far the target of that very frame is inside
# (not so for the trousers: one place by the ankle then has two ways to rest, 3.5 mm apart)
for nm, mm, w in still:
    x, n = target(mm, w); dp = depth(x, n); print("  %-16s inside by over 4 mm: shirt %d, trousers %d" % (nm, (dp[te & (L > 0)] < -.004).sum(), (dp[tr & (L > 0)] < -.004).sum()))
    mar = np.minimum(mar, np.where(te, np.maximum(dp, -.0035), dp) if "crouch" in nm else dp)
print("rest distance from the body, mm, shirt:", (np.percentile(mar[te], [0, 5, 25, 50, 75]) * 1000).round(1), "trousers:", (np.percentile(mar[tr], [0, 5, 25, 50, 75]) * 1000).round(1))
waist = te & (x0[:, 1] > .86) & (x0[:, 1] < 1.10)
margin = np.clip(mar - .0005, -.028, np.where(tr, .0045, np.where(waist, .0065, .0030)))
worst = [(nm, float((depth(*target(mm, w)) - margin)[L > 0].min()) * 1000, int(((depth(*target(mm, w)) - margin)[L > 0] < -.002).sum())) for nm, mm, w in poses[len(still)::12]]
print("targets in the game's poses, deepest inside and how many by over 2 mm:", [(a, round(b, 1), c) for a, b, c in worst][:14])

# which of the limb cores: those round the nearest one of its own limb; the last three and the whole shoe for what is near the foot.
# Records: first segment | how many << 16 | kind << 28 (0: a core inside the garment; 1: an arm, which presses on the shirt from outside;
# 2: a thigh under the shirt; 3: a leg beside a sleeve)
seg_x = AX[segs]; recs = [[] for _ in range(NC)]                                          # (segments, 2, 3)


def seg_dist(p, sg):
    a, b = seg_x[sg, 0], seg_x[sg, 1]; ab = b - a; u = np.clip(((p[:, None] - a) * ab).sum(2) / (ab * ab).sum(1), 0, 1); return np.linalg.norm(p[:, None] - a - u[..., None] * ab, axis=2)


NLEG = 9                                                                                  # leg segments, thigh to ankle; the shoe's come after
arm_side = np.sign(x0[:, 0]); hard_seg = np.zeros(len(segs), np.int64)                     # shoes and lower shins: the cloth stays out even where its target is inside
for s_ in (1, -1):
    ids = np.where((seg_limb[:, 0] == s_) & (seg_limb[:, 1] == 0))[0]; hard_seg[ids[6:]] = 1; foot_ = ids[0] + NLEG
    who = np.where(tr & (side[:NC] * s_ > .5) & (dt > .12))[0]; k_ = ids[seg_dist(x0[who], ids[:NLEG]).argmin(1)]; lowd = x0[who, 1] < .24
    for i, k, lw in zip(who, k_, lowd):
        lo_, hi_ = max(k - 2, ids[0]), min(k + 2, foot_ - 1); recs[i].append(lo_ | (hi_ - lo_ + 1) << 16)
        if lw:
            recs[i].append(foot_ | (ids[-1] - foot_ + 1) << 16)
    thigh = ids[:4]                                                                       # for the shirt: hip to knee
    for i in np.where(te & (arm < .25) & (L > .03) & (x0[:, 0] * s_ > -.05) & (x0[:, 1] < 1.12))[0]:
        recs[i].append(ids[0] | 4 << 16 | 2 << 28)
        recs[i].append(HIP[s_] | 1 << 16 | 2 << 28)
    ids = np.where((seg_limb[:, 0] == s_) & (seg_limb[:, 1] == 1))[0]
    for i in np.where(te & (arm > .5) & (arm_side == s_))[0]:
        recs[i].append(ids[0] | 6 << 16)
    # the body of the shirt: the same arm from just above the elbow down, as something that presses on it from outside
    for i in np.where(te & (arm < .25) & (L > .02) & (x0[:, 0] * s_ > -.03) & (x0[:, 1] < 1.20))[0]:
        recs[i].append((ids[0] + 2) | (len(ids) - 2) << 16 | 1 << 28)
# sleeves lie on knees and thighs, not in them: both legs, thigh to the middle of the shin
NSLV = 6
for s_ in (1, -1):
    ids = np.where((seg_limb[:, 0] == s_) & (seg_limb[:, 1] == 0))[0]
    for i in np.where(te & (arm > .35))[0]:
        recs[i].append(ids[0] | NSLV << 16 | 3 << 28)
rs = np.r_[0, np.cumsum([len(r) for r in recs])]; rl = np.array([r for q in recs for r in q], np.int64)
# how thick the trousers are round the thigh: the shirt's thigh is the trousers', not the skin's
thick = np.zeros(NT)
for s_ in (1, -1):
    ids = np.where((seg_limb[:, 0] == s_) & (seg_limb[:, 1] == 0))[0][:NSLV]
    for b_ in np.unique(segs[ids]):
        sg = ids[(segs[ids] == b_).any(1)]; w_ = np.where(tr & (side[:NC] * s_ > .5))[0]; d_ = np.linalg.norm(x0[w_] - AX[b_], axis=1); n_ = np.argsort(d_)[:60]; thick[b_] = np.percentile(seg_dist(x0[w_[n_]], sg).min(1), 40)
    b_ = segs[HIP[s_], 0]; thick[b_] = core_r[b_ - (NT - NK)]; print("top of a thigh", AX[b_].round(3).tolist(), "in the trousers", round(thick[b_] * 1000), "mm; the next", AX[segs[HIP[s_], 1]].round(3).tolist())
print("records of limb cores:", len(rl), "kinds", np.bincount(rl >> 28).tolist(), "trousers' thigh radii mm", (thick[thick > 0] * 1000).round(0).astype(int).tolist())
ROUND = np.where(tr, np.where(side[:NC] != 0, np.interp(dt, [.15, .4], [7.0, 11.0]), 5.0), np.where(arm > .5, 12.0, 4.0))          # 1/(2 R) of the ball behind it

# hems are sewn double
edge = np.where(rim & (L > .02))[0]; de = dijkstra(graph, indices=edge, min_only=True); BEND = 1 + 3.0 * np.clip(1 - de / .035, 0, 1)

# ------------------------------------------------------------------------------------------------ what lies over what, for the picture
# how far each bit of the shirt is from the shirt's own hem, along the cloth
deh = np.full(NC, 9.0); dh_ = dijkstra(graph, indices=hem, min_only=True); deh[te] = dh_[te]
# the middle of the shirt's front: between two lifted thighs that are apart it hangs, it does not go up with them
MID_W = float(os.environ.get("MID_W", ".115"))
mid = np.where(te, np.clip((MID_W - np.abs(x0[:, 0])) / (MID_W - .03), 0, 1) * np.clip((x0[:, 2] - .05) / .06, 0, 1), 0.0); mid = mid * mid * (3 - 2 * mid)
# how far each bit of cloth stands off the middle of its neighbours as it was cut
hard_ = sp.coo_matrix((np.ones(len(EDGE)), (EDGE[:, 0], EDGE[:, 1])), shape=(NC, NC)); hard_ = (hard_ + hard_.T).tocsr()
keep_ = hard_.tocoo(); m_ = ~(rim[keep_.row] & ~rim[keep_.col]); hard_ = sp.coo_matrix((np.ones(m_.sum()), (keep_.row[m_], keep_.col[m_])), shape=(NC, NC)).tocsr()
lap0 = np.linalg.norm((hard_ @ x0) / np.maximum(np.asarray(hard_.sum(1)), 1) - x0, axis=1)
print("cloth as cut stands off its neighbours' middle, mm: trousers", (np.percentile(lap0[tr], [50, 90, 99]) * 1000).round(1).tolist(), "shirt", (np.percentile(lap0[te], [50, 90, 99]) * 1000).round(1).tolist())
# places of a garment spread over it, and the bits of cloth round each: the nearest one is found by looking at all of them, the rest among those round it
def patches(who, gap, reach, most):
    ld = who[thin(x0[who], gap)]; t_ = cKDTree(x0[who]); out = []
    for l in ld:
        j = who[t_.query_ball_point(x0[l], reach)]; j = j[(n0[j] @ n0[l]) > -.1]; out.append(j[np.argsort(np.linalg.norm(x0[j] - x0[l], axis=1))][:most])
    return ld, out


ld_s, pt_s = patches(np.where(te & (arm < .5) & (x0[:, 1] < 1.32))[0], .030, .048, 40)
ld_t, pt_t = patches(np.where(tr & (x0[:, 1] > .46))[0], .034, .050, 40)
pat = pt_s + pt_t; pstart = np.r_[0, np.cumsum([len(a) for a in pat])]; plist = np.concatenate(pat)
print("for the picture: shirt places", len(ld_s), "trousers places", len(ld_t), "round them", np.percentile([len(a) for a in pat], [0, 50, 100]).tolist(), "shirt near its hem", int((deh < .07).sum()))

# ------------------------------------------------------------------------------------------------ tables
used = sorted(set(AJ[AWt > 0].tolist())); loc = {b: i for i, b in enumerate(used)}
bl = np.vectorize(lambda j, w: loc[j] if w > 0 else 0)(AJ, AWt)
packed = (bl[:, 0] | bl[:, 1] << 8 | bl[:, 2] << 16 | bl[:, 3] << 24).astype(np.uint32)
nb = [[] for _ in range(NC)]
for a, b in EDGE:
    nb[a].append(b); nb[b].append(a)
ns = np.r_[0, np.cumsum([len(a) for a in nb])]; nl = np.array([b for a in nb for b in a], int)
own = np.repeat(np.arange(NC), np.diff(ns)); soft = (rim[own] & ~rim[nl]).astype(int)          # bending is not felt across the open edge
nl = nl | soft << 31
tv = [[] for _ in range(NC)]
for a, b, c in TRI:
    tv[a].append((b, c)); tv[b].append((c, a)); tv[c].append((a, b))
ts = np.r_[0, np.cumsum([len(a) for a in tv])]; tl = np.array([b | c << 16 for a in tv for b, c in a], np.int64)
sst = [0]; sv = []
for i in range(NC + NF):
    for k, nme in enumerate(SHAPES):
        d = AD[nme][i]
        if np.abs(d).max() > 5e-5:
            sv.append([*d, k])
    sst.append(len(sv))
sst += [len(sv)] * NB
# engine vertices
ED = os.path.join(WD, "engine"); info = json.load(open(os.path.join(ED, "info.json")))
vmap, tst, tix, tco, mesh_at = [], [0], [], [], {}
for q in parts:
    m = q["mesh"]; rd = lambda ext, dt, c: np.fromfile(os.path.join(ED, m + ext), dt).reshape(-1, c)
    v, uv, n, idx, tan = rd(".v", "<f4", 3), rd(".uv", "<f4", 2), rd(".n", "<f4", 3), rd(".idx", "<i4", 3), rd(".tan", "<f4", 4)
    key = lambda v, uv: [tuple(r) for r in np.round(np.c_[v * 1e5, uv * 1e5]).astype(np.int64)]
    tab = {}
    for i, k in enumerate(key(q["v"], q["uv"])):
        tab.setdefault(k, []).append(i)
    src = np.array([min(tab[k], key=lambda i: ((q["n"][i] - n[e]) ** 2).sum()) for e, k in enumerate(key(v.astype(float), uv.astype(float)))])
    assert np.abs(q["n"][src] - n).max() < .02, m
    part_of = np.where(q["lip"][src], NC + q["fid"][src], q["base"] + q["pid"][src])
    mesh_at[m] = [len(vmap), len(v)]
    # tangents: which neighbours' places make the direction of u
    acc = [dict() for _ in v]; flip = np.where(tan[:, 3] < 0, 1, 0)
    for t in idx:
        X = v[t].astype(float); U = uv[t].astype(float)
        d1, d2 = U[1] - U[0], U[2] - U[0]; det = d1[0] * d2[1] - d1[1] * d2[0]
        if abs(det) < 1e-12:
            continue
        # dP/du = (d2v e1 - d1v e2)/det: as weights of the three corners, normalised by the triangle's area
        ar = np.linalg.norm(np.cross(X[1] - X[0], X[2] - X[0])) / 2; c1, c2 = d2[1] / det, -d1[1] / det; w = np.array([-(c1 + c2), c1, c2])
        g_ = np.linalg.norm(w @ X); w = w / max(g_, 1e-9) * ar
        for a in t:
            for b, wb_ in zip(t, w):
                acc[a][part_of[b]] = acc[a].get(part_of[b], 0.0) + wb_
    for a in range(len(v)):
        s = sum(abs(z) for z in acc[a].values()) or 1.0
        for b, z in acc[a].items():
            tix.append(int(b)); tco.append(z / s)
        tst.append(len(tix))
    # direction of v against the normal and u, as the engine's own tangents have it
    vmap += [int(a) | int(b) << 31 for a, b in zip(part_of, flip)]
    tc = np.array([sum(np.array(tco[tst[mesh_at[m][0] + a]:tst[mesh_at[m][0] + a + 1]])[:, None] * AX[tix[tst[mesh_at[m][0] + a]:tst[mesh_at[m][0] + a + 1]]]) for a in range(0, len(v), 37)])
    tc = unit(tc - (tc * n[::37]).sum(1, keepdims=True) * n[::37]); print(m, "tangents against the engine's, cosine: median %.4f, worst of every 37th %.3f" % (np.median((tc * tan[::37, :3]).sum(1)), (tc * tan[::37, :3]).sum(1).min()))
NR = len(vmap)

stat = np.zeros((NT, 4, 4), "<f4")
stat[:, 0, :3] = AX; stat[:NC, 0, 3] = L; stat[NC:, 0, 3] = -1
stat[:, 1, :3] = AN; stat[:NC, 1, :3] = 0; stat[:NC, 1, 0] = ROUND; stat[:NC, 1, 1] = BEND; stat[:NC, 1, 2] = mid; stat[:NC, 1, 3] = margin
# hems that are folded in go with the cloth they are folded from in this as well
stat[NC:NC + NF, 0, 3] = -1 - (mid[lead3] * leadw).sum(1)
stat[:, 2] = AWt
# 0 trousers; 1 a sleeve .. 2 the body of the shirt
stat[:NC, 3] = np.c_[K0, WIND, DAMP, np.where(te, 2 - arm, 0)]; stat[NC:NC + NF, 3, 3] = garment[lead]; stat[NC:NC + NF, 3, 0] = .0018 * np.clip(cKDTree(x0[rim]).query(fx)[0] / .008, 0, 1)
stat[NT - NK:, 3, 0] = core_r; stat[:, 3, 1] = np.where(thick > 0, thick, stat[:, 3, 1])
leader = np.r_[anchor, lead, np.full(NB, -1)].astype(np.int32)
I = [("bones", packed), ("link", leader.view(np.uint32)), ("ns", ns), ("nl", nl), ("ts", ts), ("tl", tl), ("cs", cs), ("cl", cl), ("rs", rs), ("rl", rl), ("sg", segs[:, 0] | hard_seg << 15 | segs[:, 1] << 16), ("fl", (lead3 | np.round(leadw * 65535).astype(np.int64) << 16).ravel()), ("ss", sst), ("vm", vmap), ("gs", tst), ("gl", tix),
     ("de", deh.astype("<f4").view("<u4")), ("ld", np.r_[ld_s, ld_t]), ("ps", pstart), ("pl", plist), ("lp", lap0.astype("<f4").view("<u4")), ("fe", LETGO.astype("<f4").view("<u4"))]
off, pos, blob = {}, 0, []
for k, a in I:
    a = np.asarray(a).astype(np.int64) & 0xffffffff; off[k] = pos; pos += len(a); blob.append(a.astype("<u4").tobytes())
data = {"stat": stat.tobytes(), "idx": b"".join(blob), "shp": np.array(sv, "<f4").tobytes(), "tan": np.array(tco, "<f4").tobytes()}
head = {"cloth": NC, "follow": NF, "body": NB, "core": NK, "trunk": NT - NK + TRK0, "all": NT, "render": NR, "trousers": len(parts[0]["rep"]), "lead_s": len(ld_s), "lead_t": len(ld_t), "arm_l": int(NT - NK + ARM0[0]), "arm_r": int(NT - NK + ARM0[1]), "leg_l": int(segs[HIP[1], 0]), "leg_r": int(segs[HIP[-1], 0]), "b_hips": used.index(JI["Hips"]), "b_thl": used.index(JI["LeftUpperLeg"]), "b_thr": used.index(JI["RightUpperLeg"]), "shapes": SHAPES, "bones": [JN[b] for b in used], "bind": used, "idx_at": off, "mesh_at": mesh_at,
        "check": {m: float(np.abs(np.fromfile(os.path.join(ED, m + ".v"), "<f4")).sum()) for m in mesh_at}, "sizes": {k: len(b) for k, b in data.items()}}
hb = json.dumps(head).encode(); hb += b" " * (-len(hb) % 4)
with open(OUT, "wb") as f_:
    f_.write(struct.pack("<I", len(hb))); f_.write(hb)
    for b in data.values():
        f_.write(b)
np.savez_compressed(os.path.join(WD, "cloth_data.npz"), x0=x0, n0=n0, L=L, K0=K0, garment=garment, anchor=anchor, margin=margin, rest=mar, TRI=TRI, EDGE=EDGE, dt=dt, ds=ds, rim=rim, kx=kx, kn=kn, cs=cs, cl=cl, lead=lead, rs=rs, rl=rl, segs=segs, core_r=core_r, core_x=core_x)
print("wrote", OUT, os.path.getsize(OUT) // 1024, "KB; used bones", len(used), [JN[b] for b in used], "render", NR, "nbr", len(nl), "cand", len(cl), "shape entries", len(sv), "tangent entries", len(tix))
