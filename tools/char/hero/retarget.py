#!/usr/bin/env python3
"""Put a mocap clip on the hero skeleton (numpy only).

  .venv/bin/python -I tools/char/hero/retarget.py PRESET GLB CLIP.bvh OUT.npz [--fps 30] [--t0 S --t1 S] [--glb OUT.glb] [--air]

The clip's first frame must be a T pose (CMU cgspeed files) or --tframe must say which frame is closest to one.
World rotations relative to that T pose are copied to the matching hero bone; hips height and travel scale with leg length;
fingers take the hero's relaxed curl; the body is then set on the ground frame by frame (measured on the skinned mesh,
smoothed), unless --air says the clip leaves the ground.
OUT.npz: t, bones, Q (frames, bones, 3, 3: world rotation away from the T pose, Blender axes), x (joint positions), shape weights.
--glb also writes a skeleton-only GLB with the clip as an animation, which Godot imports onto SkeletonProfileHumanoid names.
"""
import os, sys
import numpy as np
from scipy.ndimage import gaussian_filter1d
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); sys.path.insert(0, os.path.join(HERE, ".."))
import rigmath as R, engine_mesh as EM, meshutil as M
from bvh import load, fk
a = sys.argv[1:]
preset, glb, clip, dst = a[:4]
opt = lambda k, d: a[a.index(k) + 1] if k in a else d
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
d = np.load(os.path.join(ROOT, "work/hero", preset, "rig_T.npz")); names = [str(n) for n in d["names"]]
RT = {n: d["RT"][i] for i, n in enumerate(names)}; XT = {n: d["XT"][i] for i, n in enumerate(names)}; J = {n: d["J"][i] for i, n in enumerate(names)}
g = EM.Glb(glb); C = EM.C
MAPS = [                                                            # hero bone -> candidates in the source, first one present wins
    ("Hips", ["Hips", "hip", "Root"]), ("Spine", ["LowerBack", "Spine", "Chest", "abdomen"]), ("Chest", ["Spine", "Spine1", "Chest2", "Chest", "chest"]),
    ("UpperChest", ["Spine1", "Spine2", "Spine3", "Chest4", "Chest3", "Chest2", "Chest"]), ("Neck", ["Neck1", "Neck", "neck"]), ("Head", ["Head", "head"])]
for s, l in (("Left", "L"), ("Right", "R")):
    MAPS += [(s + "Shoulder", [s + "Shoulder", s + "Collar"]), (s + "UpperArm", [s + "Arm", s + "Shoulder"]), (s + "LowerArm", [s + "ForeArm", s + "Elbow"]), (s + "Hand", [s + "Hand", s + "Wrist"]),
             (s + "UpperLeg", [s + "UpLeg", s + "Hip"]), (s + "LowerLeg", [s + "Leg", s + "Knee"]), (s + "Foot", [s + "Foot", s + "Ankle"]), (s + "Toes", [s + "ToeBase", s + "Toe"])]
b = load(clip); step = max(1, int(round(1 / b["dt"] / float(opt("--fps", 30))))); fps = 1 / b["dt"] / step
Xa, Ra = fk(b, 1); N = b["names"]
tf = int(opt("--tframe", 0)); X0, R0 = Xa[tf], Ra[tf]
i0 = int(float(opt("--t0", 1 / 120 if tf == 0 else 0)) / b["dt"]); i1 = int(float(opt("--t1", 1e9)) / b["dt"])
sel = np.arange(max(i0, 1 if tf == 0 else 0), min(i1, b["n"]), step); Xs, Rs = Xa[sel], Ra[sel]
S = C.T                                                             # file axes (Y up, facing +Z in the T pose) -> Blender axes
src = {}
for h, cand in MAPS:
    k = next((c for c in cand if c in N), None)
    if k is None:
        sys.exit(f"no source joint for {h}: {N}")
    src[h] = N.index(k)
leg = lambda X, u, l, f: np.linalg.norm(X[u] - X[l]) + np.linalg.norm(X[l] - X[f])
scale = np.mean([np.linalg.norm(J[s + "UpperLeg"] - J[s + "LowerLeg"]) + np.linalg.norm(J[s + "LowerLeg"] - J[s + "Foot"]) for s in ("Left", "Right")]) / \
    np.mean([leg(X0, src[s + "UpperLeg"], src[s + "LowerLeg"], src[s + "Foot"]) for s in ("Left", "Right")])
F = len(sel); ix = names.index
Q = np.zeros((F, len(names), 3, 3)); x = np.zeros((F, len(names), 3))
CH = {}                                                             # aim bones at the same child, so a T pose that is not quite the hero's does not tilt the limb
for s in ("Left", "Right"):
    CH.update({s + "UpperLeg": (s + "UpperLeg", s + "LowerLeg"), s + "LowerLeg": (s + "LowerLeg", s + "Foot"), s + "UpperArm": (s + "UpperArm", s + "LowerArm"), s + "LowerArm": (s + "LowerArm", s + "Hand"), s + "Foot": (s + "Foot", s + "Toes")})
CH.update({h: ("Hips", "Neck") for h in ("Spine", "Chest", "UpperChest")}); CH["Neck"] = ("Neck", "Head")
for h in src:
    B = np.eye(3)
    if h in CH:
        p0, p1 = CH[h]; u = S @ (X0[src[p1]] - X0[src[p0]]); v = XT[p1] - XT[p0]
        if h.endswith("Foot"):                                      # both are flat on the floor in the T pose: heading only
            u, v = u * [1, 1, 0], v * [1, 1, 0]
        if h in ("Spine", "Chest", "UpperChest", "Neck"):           # only lean, never sideways
            u, v = u * [0, 1, 1], v * [0, 1, 1]
        B = R.between(v, u)
        print(f"  {h}: source T pose {np.degrees(np.arccos(np.clip(u @ v / np.linalg.norm(u) / np.linalg.norm(v), -1, 1))):.1f} deg from the hero's") if not h.startswith("Right") else None
    Q[:, ix(h)] = np.einsum("ij,fjk,kl->fil", S, Rs[:, src[h]] @ R0[src[h]].T, S.T) @ B
for n in names:                                                     # fingers: the hand's rotation with the relaxed curl of the rest body
    if n not in src:
        hnd = ("Left" if n.startswith("Left") else "Right") + "Hand"
        Q[:, ix(n)] = Q[:, ix(hnd)] @ (RT[hnd] @ RT[n].T)
# where the hero's hip centre sits in the source pelvis: level with its hip joints, but no further forward of the root than FWD
# (the CMU skeletons carry the hip joints 8 cm in front of the spine, which would float the back off the ground when lying)
FWD = float(opt("--fwd", .03)); h0 = S @ (.5 * (X0[src["LeftUpperLeg"]] + X0[src["RightUpperLeg"]]) - X0[src["Hips"]]) * scale
off = np.array([0, np.clip(h0[1], -FWD, FWD), h0[2]]); print("  hip centre in the source pelvis (m)", h0.round(3), "used", off.round(3))
mid = Xs[:, src["Hips"]] @ S.T * scale + np.einsum("fij,j->fi", np.einsum("ij,fjk,kl->fil", S, Rs[:, src["Hips"]] @ R0[src["Hips"]].T, S.T), off)
org = np.array([mid[0, 0], mid[0, 1], 0]); mid = mid - org
m0 = .5 * (XT["LeftUpperLeg"] + XT["RightUpperLeg"])


def fk_all():
    for n in R.ORDER:
        p = R.PARENT[n]
        x[:, ix(n)] = mid - np.einsum("fij,j->fi", Q[:, ix(n)], m0 - XT[n]) if p is None else x[:, ix(p)] + np.einsum("fij,j->fi", Q[:, ix(p)], XT[n] - XT[p])


def reach(f, root, mid_, end, tgt, hint, weight=1.0):
    """Two-bone reach for one frame: turns root and mid_ so that end lands on tgt, the middle joint towards hint."""
    l1, l2 = np.linalg.norm(XT[mid_] - XT[root]), np.linalg.norm(XT[end] - XT[mid_]); o = x[f, ix(root)]
    dv = tgt - o; dl = max(np.linalg.norm(dv), 1e-6); dh = dv / dl; dl = np.clip(dl, abs(l1 - l2) + .02, (l1 + l2) * .9985)
    bend = hint - (hint @ dh) * dh; bend /= max(np.linalg.norm(bend), 1e-9)
    q = (l1 * l1 - l2 * l2 + dl * dl) / (2 * dl); kn = o + q * dh + np.sqrt(max(l1 * l1 - q * q, 0)) * bend; an_ = o + dl * dh
    for bn, c0, d1 in ((root, mid_, kn - o), (mid_, end, an_ - kn)):
        Q[f, ix(bn)] = R.between(Q[f, ix(bn)] @ (XT[c0] - XT[bn]), d1) @ Q[f, ix(bn)]


def legs_reach(tgt):
    for s in ("Left", "Right"):
        U, L, A_ = s + "UpperLeg", s + "LowerLeg", s + "Foot"
        for f in range(F):
            th = (Xs[f, src[L]] - Xs[f, src[U]]) @ S.T; dh = tgt[s][f] - x[f, ix(U)]; dh = dh / np.linalg.norm(dh); b_ = th - (th @ dh) * dh
            if np.linalg.norm(b_) < .04 * np.linalg.norm(th):       # nearly straight: bend the way the toes point
                t_ = Q[f, ix(A_)] @ np.array([0, -1.0, 0]); b_ = b_ + .1 * np.linalg.norm(th) * (t_ - (t_ @ dh) * dh)
            reach(f, U, L, A_, tgt[s][f], b_)


def frame(f):
    return {n: (Q[f, i], x[f, i]) for i, n in enumerate(names)}


GROUP = {}                                                          # which vertices can touch the ground, by what carries them
for k, p_ in g.parts.items():
    dom = np.array(g.joints)[p_["jn"][np.arange(len(p_["w"])), p_["w"].argmax(1)]]
    lab = np.array(["torso"] * len(dom), dtype=object)
    for s in ("Left", "Right"):
        hand = np.array([b_.startswith(s) and (b_.endswith("Hand") or any(q in b_ for q in ("Thumb", "Index", "Middle", "Ring", "Little"))) for b_ in dom])
        lab[hand] = s + "Hand"; lab[(dom == s + "LowerArm") | (dom == s + "UpperArm")] = s + "Elbow"
        lab[(dom == s + "Foot") | (dom == s + "Toes")] = s + "Foot"; lab[dom == s + "LowerLeg"] = s + "Shin"
    lab[np.isin(dom, ["Head", "Jaw", "LeftEye", "RightEye", "Neck"])] = "head"
    GROUP[k] = lab


def lows():
    """Lowest height of each group in every frame, with the shapes the engine would set."""
    out = {q: np.full(F, 9.0) for q in ("torso", "head", "LeftHand", "RightHand", "LeftElbow", "RightElbow", "LeftFoot", "RightFoot", "LeftShin", "RightShin")}
    for f in range(F):
        fr = frame(f); Mx = g.matrices(fr); w = R.drivers_q(J, RT, fr)
        for k in g.parts:
            z = g.skin(k, Mx, w)[0][:, 2]
            for q in out:
                m = GROUP[k] == q
                if m.any():
                    out[q][f] = min(out[q][f], z[m].min())
    return out


smooth = lambda v, sec: gaussian_filter1d(v, max(sec * fps, .01), mode="nearest", axis=0)
tgt = {s: Xs[:, src[s + "Foot"]] @ S.T * scale - org for s in ("Left", "Right")}
Q0 = Q.copy(); hand0 = {}
fk_all(); legs_reach(tgt); fk_all()
if "--air" not in a:
    hs = np.min([Xs[:, src[k], 1] for k in ("Hips", "UpperChest", "Head")], 0) * scale; lying = np.clip((.26 - hs) / .12, 0, 1)      # the source's trunk is on the floor: so is the hero's
    up = np.zeros(F)
    for it in range(2):                                             # 1. trunk on the floor when lying, never in it; knees never in it
        L0 = lows(); t_ = L0["torso"]; du = np.where(t_ < 0, -t_, -t_ * lying)
        if it == 1:
            du = np.maximum(du, np.maximum(-np.minimum(L0["LeftShin"], L0["RightShin"]) - .02, 0) + np.minimum(du, 0))
        du = smooth(du, .12); up += du; mid = mid + np.array([0, 0, 1.0]) * du[:, None]; Q[:] = Q0; fk_all(); legs_reach(tgt); fk_all()
    L0 = lows()
    for it in range(2):                                             # the head comes up off the floor by bending the neck
        hl = smooth(np.maximum(-lows()["head"] - .002, 0), .06); up3 = np.array([0, 0, 1.0])
        for f in np.where(hl > 5e-4)[0]:
            dr = x[f, ix("Head")] - x[f, ix("Neck")]; ax = np.cross(dr, up3)
            if np.linalg.norm(ax) > 1e-3:
                r_ = R.rot(ax, np.degrees(hl[f] / .26)); Q[f, ix("Neck")] = r_ @ Q[f, ix("Neck")]; Q[f, ix("Head")] = r_ @ Q[f, ix("Head")]
        for n_ in ("Neck", "Head"):
            Q0[:, ix(n_)] = Q[:, ix(n_)]
        fk_all()
    for s in ("Left", "Right"):                                     # 2. feet out of the ground
        tgt[s] = tgt[s] + np.array([0, 0, 1.0]) * smooth(np.maximum(-L0[s + "Foot"], 0), .08)[:, None]
    Q[:] = Q0; fk_all(); legs_reach(tgt); fk_all()
    for it in range(3):                                             # 3. hands and elbows out of the ground
        L1 = lows()
        for s in ("Left", "Right"):
            h_, e_ = smooth(np.maximum(-L1[s + "Hand"] - .002, 0), .06), smooth(np.maximum(-L1[s + "Elbow"] - .002, 0), .06)
            for f in np.where((h_ > 5e-4) | (e_ > 5e-4))[0]:
                U, E_, H_ = s + "UpperArm", s + "LowerArm", s + "Hand"; up3 = np.array([0, 0, 1.0])
                reach(f, U, E_, H_, x[f, ix(H_)] + up3 * max(h_[f], e_[f] * .5), x[f, ix(E_)] + up3 * (e_[f] * 2 + h_[f]) - x[f, ix(U)])
        fk_all()
    L1 = lows(); low_all = np.min([L1[k] for k in L1], 0)
    dz = -smooth(low_all, .12); x[:, :, 2] += dz[:, None]           # 4. settle: nothing floats
    low = low_all; print("  lifts mm: trunk", (up.min() * 1000).round(), (up.max() * 1000).round(), "settle", (dz.min() * 1000).round(), (dz.max() * 1000).round())
else:
    L1 = lows(); low = np.min([L1[k] for k in L1], 0); dz = np.full(F, -np.percentile(low, 5)); x[:, :, 2] += dz[:, None]
W = [R.drivers_q(J, RT, frame(f)) for f in range(F)]
slip = {}
for s in ("Left", "Right"):
    p = x[:, ix(s + "Foot")]; v = np.linalg.norm(np.diff(p[:, :2], axis=0), axis=1) * fps; still = (p[1:, 2] < J[s + "Foot"][2] + .02)
    slip[s] = float(np.median(v[still])) if still.any() else float("nan")
print(os.path.basename(clip), F, "frames at", round(fps, 1), "fps; scale", round(scale, 4), "; ground correction mm: mean", (dz.mean() * 1000).round(1), "range", (dz.min() * 1000).round(), (dz.max() * 1000).round(),
      "; after: lowest", ((low + dz).min() * 1000).round(1), "highest low point", ((low + dz).max() * 1000).round(1), "; planted-foot speed m/s", {k: round(v, 3) for k, v in slip.items()})
ks = sorted(W[0]); np.savez_compressed(dst, t=np.arange(F) / fps, bones=np.array(names), Q=Q, x=x, shape_names=np.array(ks), shapes=np.array([[w[k] for k in ks] for w in W]), fps=fps, clip=os.path.basename(clip))
if "--glb" in a:
    G = M.GLB(); j = G.j; nid = {}
    for bn in g.joints:
        r = g.rest[bn]; pa = g.parent[bn]; L = np.linalg.inv(g.rest[pa]) @ r if pa in g.rest else r
        nid[bn] = len(j["nodes"]); j["nodes"].append({"name": bn, "translation": [float(v) for v in L[:3, 3]], "rotation": [float(v) for v in M.quat(L[:3, :3])]})
        if pa in nid:
            j["nodes"][nid[pa]].setdefault("children", []).append(nid[bn])
    j["scenes"][0]["nodes"].append(nid["Root"])
    ib = np.array([np.linalg.inv(g.rest[bn]) for bn in g.joints]).transpose(0, 2, 1).reshape(-1, 16)
    j["skins"].append({"name": "Skeleton", "skeleton": nid["Root"], "joints": [nid[bn] for bn in g.joints], "inverseBindMatrices": G.acc(ib, 5126, "MAT4")})
    j["materials"].append({"name": "none"})
    tri = np.zeros((3, 3)); tri[1, 0] = tri[2, 1] = 1e-4               # a speck, only so the importer makes a skeleton
    j["meshes"].append({"name": "_rig", "primitives": [{"attributes": {"POSITION": G.acc(tri, 5126, "VEC3", 34962, True), "NORMAL": G.acc(np.tile([0, 0, 1.0], (3, 1)), 5126, "VEC3", 34962), "JOINTS_0": G.acc(np.zeros((3, 4), int), 5121, "VEC4", 34962), "WEIGHTS_0": G.acc(np.tile([1.0, 0, 0, 0], (3, 1)), 5126, "VEC4", 34962)}, "indices": G.acc(np.arange(3), 5123, "SCALAR", 34963), "material": 0, "mode": 4}]})
    j["nodes"].append({"name": "_rig", "mesh": 0, "skin": 0}); j["scenes"][0]["nodes"].append(len(j["nodes"]) - 1)
    tacc = G.acc((np.arange(F) / fps)[:, None], 5126, "SCALAR", None, True); an = {"name": os.path.splitext(os.path.basename(clip))[0], "samplers": [], "channels": []}
    for bn in names:
        i = ix(bn); pa = R.PARENT[bn]
        Wm = np.einsum("ij,fjk,kl->fil", C, Q[:, i], C.T) @ g.rest[bn][:3, :3]
        if pa is None:
            L = Wm
        else:
            L = np.einsum("fji,fjk->fik", np.einsum("ij,fjk,kl->fil", C, Q[:, ix(pa)], C.T) @ g.rest[pa][:3, :3], Wm)
        q = np.array([M.quat(m) for m in L])
        for f in range(1, F):
            if (q[f] * q[f - 1]).sum() < 0:
                q[f] = -q[f]
        ch = [("rotation", q, "VEC4")] + ([("translation", x[:, i] @ C.T, "VEC3")] if pa is None else [])
        for path, v, ty in ch:
            an["samplers"].append({"input": tacc, "output": G.acc(v, 5126, ty), "interpolation": "LINEAR"}); an["channels"].append({"sampler": len(an["samplers"]) - 1, "target": {"node": nid[bn], "path": path}})
    j.setdefault("animations", []).append(an)
    os.makedirs(os.path.dirname(os.path.abspath(opt("--glb", ""))), exist_ok=True); G.save(opt("--glb", "")); print("wrote", opt("--glb", ""), os.path.getsize(opt("--glb", "")) // 1024, "KB")
