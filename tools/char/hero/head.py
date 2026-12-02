#!/usr/bin/env python3
"""Stage 3: put the Rocketbox head on the body (rest pose).

  .venv/bin/python -I tools/char/hero/head.py PRESET

Reads rbhead.npz and body.npz from work/hero/<preset>, writes head_fit.npz:
  v, f, uv (per corner), n (per corner), W (humanoid bones + Jaw, LeftEye, RightEye), names, hair (0..1 per vertex),
  s_NAME (how far each vertex moves in the face shape NAME)
The face is untouched apart from a small scale. The hair shell is drawn in to a close crop so a hat can go over it,
and the neck is eased on to the body's own neck so it meets the collar the clothes were draped on.
"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
preset = sys.argv[1]; OUT = os.path.join(ROOT, "work/hero", preset); SOLE = .022
import presets
cfg = presets.PRESETS[preset]["head"]
d = np.load(OUT + "/rbhead.npz"); b = np.load(OUT + "/body.npz")
J = {k: p + [0, 0, SOLE] for k, p in zip(b["jn"], b["jp"])}; names = list(b["names"])
bv = b["v"] + [0, 0, SOLE]; bW = b["W"]; q = b["quads"]; bt = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])

used, inv = np.unique(d["head_f"], return_inverse=True); f = inv.reshape(-1, 3)
v = d["head_v"][used].copy(); rW = d["head_W"][used]; rg = list(d["head_g"]); uv = d["head_uv"]; n = d["head_n"]
jr = {k: p for k, p in zip(d["jn"], d["jp"])}
eye_r = (jr["Bip01 LEye"] + jr["Bip01 REye"]) / 2; eye_b = (J["LeftEye"] + J["RightEye"]) / 2
S = cfg["scale"]; off = np.array(cfg["offset"])
T = lambda p: (p - eye_r) * S + eye_b + off
v = T(v)
eyeL, eyeR = T(jr["Bip01 LEye"]), T(jr["Bip01 REye"]); jaw = T(jr["Bip01 MJaw"])


def surf(v, t, n_sub=3):
    """Dense point samples of a triangle mesh with normals."""
    P, N = [], []
    fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-12)
    for i in range(n_sub + 1):
        for j in range(n_sub + 1 - i):
            a, b_ = i / n_sub, j / n_sub
            P.append(v[t[:, 0]] * (1 - a - b_) + v[t[:, 1]] * a + v[t[:, 2]] * b_); N.append(fn)
    return np.concatenate(P), np.concatenate(N)


# ---- skull proxy: the body's own head, widened to this face
hd = bW[:, names.index("Head")]
ht = bt[(hd[bt] > .5).all(1)]
k = cfg["skull"]; c0 = np.array([0, J["Head"][1] - .02, eye_b[2]])
sk = (bv - c0) * k + c0 + off * [0, 1, 1]
SP, SN = surf(sk, ht, 2)
ear = np.abs(SP[:, 0]) > .5 * np.ptp(SP[:, 0]) * .88          # drop the ears from the proxy
SP, SN = SP[~ear], SN[~ear]
tr = cKDTree(SP)
dist, i = tr.query(v, k=8)
sd = ((v[:, None] - SP[i]) * SN[i]).sum(2).mean(1)
near = SP[i].mean(1); nn = SN[i].mean(1); nn /= np.linalg.norm(nn, axis=1, keepdims=True)
# hair mask from the texture: dark and outside the skull
import glob
img = np.array(Image.open(glob.glob(os.path.join(ROOT, "assets_src/characters/rocketbox", cfg["avatar"], "Textures", "*head_color.*"))[0]).convert("RGB")).astype(float) / 255
H, Wd = img.shape[:2]
vuv = np.zeros((len(v), 2)); vuv[f.ravel()] = uv.reshape(-1, 2)
px = img[np.clip(((1 - vuv[:, 1]) * H).astype(int), 0, H - 1), np.clip((vuv[:, 0] * Wd).astype(int), 0, Wd - 1)]
lum = px @ [.3, .59, .11]
hair = ((lum < cfg["hair_lum"]) & (sd > .004) & ((v[:, 1] > eyeL[1] + .035) | (v[:, 2] > eyeL[2] + .035))).astype(float)
# a few rounds of smoothing over the mesh
import scipy.sparse as sp
e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
A = sp.coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (len(v), len(v))).tocsr(); A = ((A + A.T) > 0).astype(float)
# weld duplicates (UV seams) for the smoothing
_, w = np.unique(v.round(5), axis=0, return_inverse=True); w = w.ravel()
M = sp.coo_matrix((np.ones(len(v)), (w, np.arange(len(v)))), (w.max() + 1, len(v))).tocsr(); Aw = ((M @ A @ M.T) > 0).astype(float); Aw.setdiag(0); D = np.maximum(np.asarray(Aw.sum(1)).ravel(), 1)
cnt = np.asarray(M.sum(1)).ravel()
sm = lambda x: (Aw @ x) / (D if x.ndim == 1 else D[:, None])
hw = (M @ hair) / cnt
hw = np.maximum(hw, 0)
for _ in range(2):
    hw = .5 * hw + .5 * sm(hw)
hairv = np.clip(hw[w] * 1.3, 0, 1)
crop = near + nn * cfg["crop"]
pull = np.clip((sd - cfg["crop"]) / .01, 0, 1) * hairv
v2 = v + (crop - v) * pull[:, None]
# ---- neck: ease on to the body's neck and shoulders
torso = bt[(hd[bt] < .6).all(1)]
BP, BN = surf(bv, torso, 2)
m = (BP[:, 2] > 1.36) & (np.abs(BP[:, 0]) < .2); BP, BN = BP[m], BN[m]
tb = cKDTree(BP); di, ii = tb.query(v2, k=10)
wt = 1 / (di + 1e-4) ** 2; wt /= wt.sum(1, keepdims=True)
tgt = (BP[ii] * wt[:, :, None]).sum(1)
z1, z0 = eye_b[2] - cfg["neck_top"], eye_b[2] - cfg["neck_bot"]
front = np.clip((eyeL[1] + .07 - v2[:, 1]) / .05, 0, 1)            # keep the chin out of it
t = np.clip((z1 - .0 * front - v2[:, 2]) / (z1 - z0), 0, 1); t = t * t * (3 - 2 * t)
chin = (np.linalg.norm(v2 - np.array([0, eyeL[1] - .02, eye_b[2] - .125]), axis=1) < .05)
t[chin & (v2[:, 2] > z0)] *= 0
tw = (M @ t) / cnt
for _ in range(3):
    tw = .4 * tw + .6 * sm(tw)
t = np.maximum(tw[w], np.where(v2[:, 2] < z0, 1, 0))
v3 = v2 + (tgt - v2) * t[:, None]
dmove = (M @ (v3 - v)) / cnt[:, None]
for _ in range(3):                                                    # smooth the displacement, not the face
    s2 = sm(dmove); act = np.linalg.norm(dmove, axis=1) > 1e-5
    dmove = np.where(act[:, None], .5 * dmove + .5 * s2, dmove)
v3 = v + dmove[w]
# ---- the nape: short hair lies close there and runs out into the neck; the shell must not end in a ledge
zl = eye_b[2] - cfg["nape"]; TP, TN = np.concatenate([SP, BP]), np.concatenate([SN, BN])
di, ii = cKDTree(TP).query(v3, k=8); nn2 = TN[ii].mean(1); nn2 /= np.linalg.norm(nn2, axis=1, keepdims=True)
sd2 = ((v3[:, None] - TP[ii]) * TN[ii]).sum(2).mean(1)
ss = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))
win = ss((v3[:, 1] - (eyeL[1] + .085)) / .03) * ss((v3[:, 2] - (zl - .022)) / .016) * ss((zl + .065 - v3[:, 2]) / .03)
low = np.interp(v3[:, 2], [zl - .004, zl + .05], [.0008, cfg["crop"] + .002])
dmove = -(nn2 * (np.clip(sd2 - low, 0, .012) * win)[:, None]); dmove = (M @ dmove) / cnt[:, None]
for _ in range(2):
    s2 = sm(dmove); act = np.linalg.norm(dmove, axis=1) > 1e-5
    dmove = np.where(act[:, None], .6 * dmove + .4 * s2, dmove)
v3 = v3 + dmove[w]
print("nape drawn in by at most %.1f mm" % (np.linalg.norm(dmove, axis=1).max() * 1000), "points", int((np.linalg.norm(dmove, axis=1) > .0005).sum()))
# ---- weights
tv = cKDTree(bv); _, i4 = tv.query(v3, k=6); dd = np.linalg.norm(v3[:, None] - bv[i4], axis=2); ww = 1 / (dd + 1e-4) ** 2; ww /= ww.sum(1, keepdims=True)
Wb = (bW[i4] * ww[:, :, None]).sum(1)
keep = np.array([nm in ("Head", "Neck", "UpperChest", "LeftShoulder", "RightShoulder", "Chest") for nm in names]); Wb[:, ~keep] = 0
face = np.clip((v3[:, 2] - (eye_b[2] - .115)) / .03, 0, 1) * np.clip((J["Head"][1] + .0 - v3[:, 1]) / .03 + 1, 0, 1)
hi = np.clip((v3[:, 2] - (eye_b[2] - .06)) / .04, 0, 1)
fw = np.maximum(face, hi); fw[chin] = 1
Wb = Wb / np.maximum(Wb.sum(1, keepdims=True), 1e-9)
Wb *= (1 - fw)[:, None]; Wb[:, names.index("Head")] += fw
for _ in range(2):
    x = (M @ Wb) / cnt[:, None]; x = .5 * x + .5 * sm(x); Wb = x[w]
Wb /= Wb.sum(1, keepdims=True)
gi = lambda *ks: sum((rW[:, rg.index(x)] for x in ks if x in rg), np.zeros(len(v)))
wjaw = np.clip(gi("Bip01 MJaw", "Bip01 MBottomLip", "Bip01 LMouthBottom", "Bip01 RMouthBottom", "Bip01 MTongue"), 0, 1)
wl, wr = np.clip(gi("Bip01 LEye"), 0, 1), np.clip(gi("Bip01 REye"), 0, 1)
Wx = np.c_[Wb, np.zeros((len(v), 3))]; Wx *= (1 - np.clip(wjaw + wl + wr, 0, 1))[:, None]
Wx[:, -3], Wx[:, -2], Wx[:, -1] = wjaw, wl, wr
# ---- face shapes: mixes of the avatar's own, on the face only; the eyes turn with their bones
SHAPES = {
    "BlinkLeft": {"AK_09_EyeBlinkLeft": 1.08}, "BlinkRight": {"AK_10_EyeBlinkRight": 1.08},
    "LookDown": {"AK_11_EyeLookDownLeft": 1, "AK_12_EyeLookDownRight": 1}, "LookUp": {"AK_17_EyeLookUpLeft": 1, "AK_18_EyeLookUpRight": 1},
    "Squint": {"AK_19_EyeSquintLeft": 1, "AK_20_EyeSquintRight": 1, "AK_07_CheekSquintLeft": .6, "AK_08_CheekSquintRight": .6},
    "Wide": {"AK_21_EyeWideLeft": 1, "AK_22_EyeWideRight": 1},
    "BrowUp": {"AK_03_BrowInnerUp": .7, "AK_04_BrowOuterUpLeft": .7, "AK_05_BrowOuterUpRight": .7}, "BrowDown": {"AK_01_BrowDownLeft": 1, "AK_02_BrowDownRight": 1},
    "JawOpen": {"AK_25_JawOpen": 1}, "Stretch": {"AK_46_MouthStretchLeft": 1, "AK_47_MouthStretchRight": 1},
    "Sneer": {"AK_50_NoseSneerLeft": 1, "AK_51_NoseSneerRight": 1}, "Press": {"AK_36_MouthPressLeft": 1, "AK_37_MouthPressRight": 1},
    "Smile": {"AK_44_MouthSmileLeft": 1, "AK_45_MouthSmileRight": 1},
}
F = np.load(OUT + "/rbface.npz"); shapes = {}
for nm, mix in SHAPES.items():
    s_ = sum(k * F[a][used].astype(float) for a, k in mix.items()) * S * (1 - t)[:, None]
    s_[np.maximum(wl, wr) > .5] = 0; s_[np.linalg.norm(s_, axis=1) < 5e-5] = 0
    shapes["s_" + nm] = s_
    print("shape", nm, "moves", int((s_ != 0).any(1).sum()), "most %.1f mm" % (np.linalg.norm(s_, axis=1).max() * 1000))
np.savez_compressed(OUT + "/head_fit.npz", **shapes, v=v3, f=f, uv=uv, n=n, W=Wx, names=np.array(names + ["Jaw", "LeftEye", "RightEye"]), hair=hairv, moved=np.linalg.norm(v3 - v, axis=1), v0=v,
                    eyes=np.array([eyeL, eyeR]), jaw=jaw, skull_v=sk, skull_f=ht)
print("head", len(v), "verts", len(f), "tris; hair verts", int((hairv > .5).sum()), "max pull", np.linalg.norm(v3 - v, axis=1).max().round(3), "bounds", v3.min(0).round(3), v3.max(0).round(3), "eyes", eyeL.round(3))
