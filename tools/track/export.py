#!/usr/bin/env python3
"""From a fit in camera axes to the skater frame, the standard skeleton, angles and events.

Skater frame: X travel, Y up, Z to the rider's right when facing travel; origin at the middle of the deck surface.
A regular rider's chest faces +Z. Goofy riders are mirrored.

  export.py NAME [NAME ...]        writes research/track/NAME.json
  export.py --table NAME           prints the per-frame measures used to read off events
"""
import json
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from scipy.ndimage import gaussian_filter1d, maximum_filter1d
from scipy.spatial.transform import Rotation
import segio
import open_sources
import skeleton as sk
import timing
from annot import ANN
from segs import SEGS

J, NJ = sk.J, sk.NJ
STAND_HIP = sk.ANK_H + sk.SHANK + sk.THIGH
OUT_NAMES = {"pelvis": "pelvis", "spine": "spine", "neck": "neck", "head": "head", "headtop": "head_top", "nose": "nose"}
for s, w in (("l", "_l"), ("r", "_r")):
    OUT_NAMES.update({s + "sho": "shoulder" + w, s + "elb": "elbow" + w, s + "wri": "wrist" + w, s + "hand": "hand" + w, s + "hip": "hip" + w,
                      s + "kne": "knee" + w, s + "ank": "ankle" + w, s + "heel": "heel" + w, s + "toe": "toe" + w})
SWAP = list(range(NJ))
for n in sk.NAMES:
    if n[0] in "lr" and n[1:] in ("ear", "sho", "elb", "wri", "hand", "hip", "kne", "ank", "heel", "toe"):
        SWAP[J[n]] = J[("r" if n[0] == "l" else "l") + n[1:]]


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def mirror(X):
    """Reflect across the vertical plane of travel and swap left and right."""
    return X[..., SWAP, :] * np.array([1.0, 1.0, -1.0])


def deck(X, mult=1.0, nrm=None):
    """Board axis, normal (as near vertical as the axis allows, or the one given) and middle of the deck surface, world axes (Y up)."""
    a = unit(X[..., J["nose_b"], :] - X[..., J["tail_b"], :])
    if nrm is None:
        up = np.zeros_like(a)
        up[..., 1] = 1
    else:
        up = nrm
    n = unit(up - (up * a).sum(-1, keepdims=True) * a)
    D = (X[..., J["nose_b"], :] + X[..., J["tail_b"], :]) / 2 - n * sk.DROP * mult
    return a, n, D


def body_origin(X):
    """Under the pelvis, at the height of the lowest part of the body (no board to measure from)."""
    o = X[:, J["pelvis"]].copy()
    o[:, 1] = X[:, sk.BODY, 1].min(1)
    if len(o) > 5:
        o[:, 1] = gaussian_filter1d(o[:, 1], 1.0, mode="nearest")
    return o


def travel_angle(X, g, rolling, static, smooth_frames=5.0, fixed=None):
    up = -g
    xc = np.array([1.0, 0, 0])
    e1 = unit(xc - (up @ xc)[:, None] * up)
    e3 = np.cross(e1, up)
    T = len(X)
    D = (X[:, J["nose_b"]] + X[:, J["tail_b"]]) / 2
    if fixed is not None:
        return np.radians(np.interp(np.arange(T), fixed[0], fixed[1])), e1, e3
    if static:
        t = np.arange(T) - T / 2
        p = np.stack([(D * e1).sum(1), (D * e3).sum(1)], 1)
        deg = 2 if T > 20 else 1
        c = [np.polyfit(t, p[:, k], deg) for k in (0, 1)]
        v = np.stack([np.polyval(np.polyder(q), t) for q in c], 1)
        return np.unwrap(np.arctan2(v[:, 1], v[:, 0])), e1, e3
    a = unit(X[:, J["nose_b"]] - X[:, J["tail_b"]])
    psi = np.unwrap(np.arctan2((a * e3).sum(1), (a * e1).sum(1)))
    if rolling.any():
        i = np.where(rolling)[0]
        q = np.unwrap(psi[i])
        psi = np.interp(np.arange(T), i, q)
        psi = gaussian_filter1d(psi, smooth_frames, mode="nearest") if T > 5 else psi
    return psi, e1, e3


def to_world(X, g, rolling, static=False, fixed=None):
    psi, e1, e3 = travel_angle(X, g, np.asarray(rolling, bool), static, fixed=fixed)
    up = -g
    Xa = np.cos(psi)[:, None] * e1 + np.sin(psi)[:, None] * e3
    Z = np.cross(Xa, up)
    R = np.stack([Xa, up, Z], 1)                                 # rows
    W = np.einsum("tij,tkj->tki", R, X)
    return dict(X=W, R=R, psi=psi)


def ik2v(A, C, l1, l2, bend):
    d = C - A
    n = np.linalg.norm(d, axis=-1, keepdims=True)
    n2 = np.minimum(n, (l1 + l2) * 0.9998)
    u = d / np.maximum(n, 1e-9)
    b = bend - (bend * u).sum(-1, keepdims=True) * u
    b = unit(b)
    x = (l1 ** 2 - l2 ** 2 + n2 ** 2) / (2 * n2)
    y = np.sqrt(np.maximum(l1 ** 2 - x ** 2, 0))
    return A + u * x + b * y, A + u * n2


def retarget(X, mult):
    """Same pose on the standard skeleton: toes stay where they are, directions and knee bend are kept."""
    Y = X.copy()
    # feet
    a, b, c = sk.HEEL_B + sk.TOE_F, float(np.hypot(sk.HEEL_B, sk.ANK_H - sk.HEEL_H)), float(np.hypot(sk.TOE_F, sk.ANK_H - sk.TOE_H))
    xa = (b * b + a * a - c * c) / (2 * a)
    ya = np.sqrt(b * b - xa * xa)
    for s in "lr":
        h, o, k = X[:, J[s + "heel"]], X[:, J[s + "toe"]], X[:, J[s + "ank"]]
        f = unit(o - h)
        u = k - h
        u = unit(u - (u * f).sum(1, keepdims=True) * f)
        Y[:, J[s + "toe"]] = o
        Y[:, J[s + "heel"]] = o - f * a
        Y[:, J[s + "ank"]] = o - f * (a - xa) + u * ya
    r = (sk.THIGH + sk.SHANK) / (sk.THIGH * mult["thigh"] + sk.SHANK * mult["shank"])
    m0 = (X[:, J["lank"]] + X[:, J["rank"]]) / 2
    m1 = (Y[:, J["lank"]] + Y[:, J["rank"]]) / 2
    pel = m1 + (X[:, J["pelvis"]] - m0) * r
    hd = unit(X[:, J["lhip"]] - X[:, J["rhip"]])
    # keep both legs within reach without stretching: lower the pelvis a touch if a leg would be straighter than straight
    for _ in range(6):
        worst = np.zeros(len(X))
        dirn = np.zeros((len(X), 3))
        for s, sg in (("l", 1), ("r", -1)):
            H = pel + sg * hd * sk.HIP_HALF
            d = H - Y[:, J[s + "ank"]]
            L = np.linalg.norm(d, axis=1)
            ex = L - (sk.THIGH + sk.SHANK) * 0.998
            m = ex > worst
            worst = np.where(m, ex, worst)
            dirn[m] = unit(d)[m]
        pel = pel - dirn * np.maximum(worst, 0)[:, None]
    Y[:, J["pelvis"]] = pel
    for s, sg in (("l", 1), ("r", -1)):
        H = pel + sg * hd * sk.HIP_HALF
        Y[:, J[s + "hip"]] = H
        bend = X[:, J[s + "kne"]] - (X[:, J[s + "hip"]] + X[:, J[s + "ank"]]) / 2
        K, A = ik2v(H, Y[:, J[s + "ank"]], sk.THIGH, sk.SHANK, bend)
        Y[:, J[s + "kne"]] = K
        moved = A - Y[:, J[s + "ank"]]
        for q in ("ank", "heel"):                       # only if still out of reach after the pelvis has given way
            Y[:, J[s + q]] += moved
    Y[:, J["spine"]] = pel + unit(X[:, J["spine"]] - X[:, J["pelvis"]]) * sk.PEL_SPI
    Y[:, J["neck"]] = Y[:, J["spine"]] + unit(X[:, J["neck"]] - X[:, J["spine"]]) * sk.SPI_NECK
    for s in "lr":
        Y[:, J[s + "sho"]] = Y[:, J["neck"]] + unit(X[:, J[s + "sho"]] - X[:, J["neck"]]) * sk.SHO_HALF
        for p, q, L in (("sho", "elb", sk.UARM), ("elb", "wri", sk.FARM), ("wri", "hand", sk.WRI_HAND)):
            Y[:, J[s + q]] = Y[:, J[s + p]] + unit(X[:, J[s + q]] - X[:, J[s + p]]) * L
    Y[:, J["head"]] = Y[:, J["neck"]] + unit(X[:, J["head"]] - X[:, J["neck"]]) * sk.NECK_HEAD
    f = unit(X[:, J["nose"]] - X[:, J["head"]])
    le = X[:, J["lear"]] - X[:, J["rear"]]
    le = unit(le - (le * f).sum(1, keepdims=True) * f)
    u = np.cross(f, le)
    Y[:, J["nose"]] = Y[:, J["head"]] + f * sk.HEAD_NOSE
    Y[:, J["lear"]] = Y[:, J["head"]] + le * sk.EAR_HALF
    Y[:, J["rear"]] = Y[:, J["head"]] - le * sk.EAR_HALF
    ht = unit(X[:, J["headtop"]] - X[:, J["head"]])
    Y[:, J["headtop"]] = Y[:, J["head"]] + unit(0.5 * ht + 0.5 * u) * sk.HEAD_TOP
    return Y


UPPER = [J[q] for q in ("spine", "neck", "head", "headtop", "nose", "lear", "rear", "lsho", "rsho", "lelb", "relb", "lwri", "rwri", "lhand", "rhand")]


def regrip(Y, X, hold):
    """Hands on the board (hold: frames by left, right) stay where they were in the fit X when the body Y has been brought to the standard
    size: the trunk turns a little about the pelvis if the arm does not reach, the elbow does the rest; eased in and out over some frames."""
    Y = Y.copy()
    for k, s in enumerate("lr"):
        if not hold[:, k].any():
            continue
        w = gaussian_filter1d(maximum_filter1d(hold[:, k].astype(float), 3, mode="nearest"), 1.0, mode="nearest")
        t = np.flatnonzero(w > 1e-9)
        sho, elb, wri, hand = (J[s + q] for q in ("sho", "elb", "wri", "hand"))
        along = unit(Y[t, hand] - Y[t, wri])
        want = Y[t, hand] + w[t, None] * (X[t, hand] - Y[t, hand]) - along * sk.WRI_HAND
        bend = Y[t, elb] - (Y[t, sho] + Y[t, wri]) / 2
        for _ in range(8):
            v = want - Y[t, sho]
            far = np.linalg.norm(v, axis=1)
            short = np.maximum(far - (sk.UARM + sk.FARM) * 0.995, 0)
            if short.max() < 1e-4:
                break
            r = Y[t, sho] - Y[t, J["pelvis"]]
            d = v / far[:, None] * short[:, None]
            d = d - (d * r).sum(1, keepdims=True) * r / (r * r).sum(1, keepdims=True)
            ax = np.cross(r, d) / (r * r).sum(1, keepdims=True)            # small turn (rad) that moves the shoulder by d
            R = Rotation.from_rotvec(ax)
            for j in UPPER:
                Y[t, j] = Y[t, J["pelvis"]] + R.apply(Y[t, j] - Y[t, J["pelvis"]])
        Y[t, elb], Y[t, wri] = ik2v(Y[t, sho], want, sk.UARM, sk.FARM, bend)
        Y[t, hand] = Y[t, wri] + along * sk.WRI_HAND
    return Y


def holds(ns, ann, mirrored):
    """Frames by exported (left, right) hand: hand on an edge of the board, read by eye ("grip" in the annotation)."""
    h = np.zeros((len(ns), 2), bool)
    for hand, _, (a, b) in ann.get("grip", []):
        k = "lr".index(hand)
        h[[a <= n <= b for n in ns], 1 - k if mirrored else k] = True
    return h


def grips(ns, ts, ann, mirrored):
    """The same for the file: which hand (as exported) holds which edge, from when to when."""
    out = []
    for hand, edge, (a, b) in ann.get("grip", []):
        i = [k for k, n in enumerate(ns) if a <= n <= b]
        if i:
            out.append(dict(hand="hand_" + ({"l": "r", "r": "l"}[hand] if mirrored else hand), edge=edge, t0=ts[i[0]], t1=ts[i[-1]], frames=[int(ns[i[0]]), int(ns[i[-1]])]))
    return out


def ang(a, b, c):
    u, v = unit(a - b), unit(c - b)
    return np.degrees(np.arccos(np.clip((u * v).sum(-1), -1, 1)))


def yaw_of(v, ref):
    """Signed angle about +Y from ref to v (both projected on the level), degrees, positive anticlockwise from above."""
    return np.degrees(np.arctan2(v[..., 0] * ref[..., 2] - v[..., 2] * ref[..., 0], v[..., 0] * ref[..., 0] + v[..., 2] * ref[..., 2]))


def wrap(a):
    return (a + 180) % 360 - 180


def angles(P, mult=1.0, nrm=None, tilt=None):
    """Measures per frame from world-frame joints (Y up, X travel). Where tilt > 0.5 the deck normal nrm is used for heights."""
    a, n, D = deck(P, mult, nrm)
    _, n0, _ = deck(P, mult)
    upr = np.tile([0, 1.0, 0], (len(P), 1))
    if tilt is not None and nrm is not None:
        upr = np.where((np.asarray(tilt) > 0.5)[:, None], n, upr)
    roll = np.degrees(np.arctan2((n * np.cross(a, n0)).sum(1), (n * n0).sum(1)))
    tr = P[:, J["neck"]] - P[:, J["pelvis"]]
    xw = np.tile([1.0, 0, 0], (len(P), 1))
    hf = P[:, J["nose"]] - P[:, J["head"]]
    sh = P[:, J["lsho"]] - P[:, J["rsho"]]
    hp = P[:, J["lhip"]] - P[:, J["rhip"]]
    ah = a.copy()
    ah[:, 1] = 0
    ok = np.linalg.norm(ah, axis=1) > 0.2
    ah = np.where(ok[:, None], ah, xw)
    com = sum(P[:, J[k]] * w for k, w in _COM.items())
    out = dict(
        hip_height=((P[:, J["pelvis"]] - D) * upr).sum(1) / STAND_HIP,
        head_height=((P[:, J["head"]] - D) * upr).sum(1),
        board_roll=roll,
        trunk_lean=np.degrees(np.arctan2(np.hypot(tr[:, 0], tr[:, 2]), tr[:, 1])),
        trunk_fwd=np.degrees(np.arctan2(tr[:, 2], tr[:, 1])),                # towards the toes (+) or heels (-)
        trunk_along=np.degrees(np.arctan2(tr[:, 0], tr[:, 1])),              # towards the nose (+) or tail (-)
        shoulder_yaw=yaw_of(sh, ah), hip_yaw=yaw_of(hp, ah), board_yaw=yaw_of(ah, xw),
        shoulder_yaw_travel=yaw_of(sh, xw),
        board_pitch=np.degrees(np.arcsin(np.clip(a[:, 1], -1, 1))),
        knee_l=ang(P[:, J["lhip"]], P[:, J["lkne"]], P[:, J["lank"]]), knee_r=ang(P[:, J["rhip"]], P[:, J["rkne"]], P[:, J["rank"]]),
        hipflex_l=ang(P[:, J["neck"]], P[:, J["lhip"]], P[:, J["lkne"]]), hipflex_r=ang(P[:, J["neck"]], P[:, J["rhip"]], P[:, J["rkne"]]),
        elbow_l=ang(P[:, J["lsho"]], P[:, J["lelb"]], P[:, J["lwri"]]), elbow_r=ang(P[:, J["rsho"]], P[:, J["relb"]], P[:, J["rwri"]]),
        hand_l_hip=P[:, J["lwri"], 1] - P[:, J["pelvis"], 1], hand_r_hip=P[:, J["rwri"], 1] - P[:, J["pelvis"], 1],
        hand_l_head=P[:, J["lwri"], 1] - P[:, J["head"], 1], hand_r_head=P[:, J["rwri"], 1] - P[:, J["head"], 1],
        head_pitch=np.degrees(np.arcsin(np.clip(unit(hf)[:, 1], -1, 1))), head_yaw=yaw_of(hf, xw),
        head_yaw_chest=wrap(yaw_of(hf, xw) - (yaw_of(sh, xw) - 90)),
        com_x=((com - D) * np.where(ok[:, None], unit(ah), xw)).sum(1), com_y=com[:, 1] - D[:, 1], com_z=com[:, 2] - D[:, 2],
        foot_l_x=((P[:, J["ltoe"]] + P[:, J["lheel"]]) / 2 - D) @ np.eye(3)[0] if False else (((P[:, J["ltoe"]] + P[:, J["lheel"]]) / 2 - D) * a).sum(1),
        foot_r_x=(((P[:, J["rtoe"]] + P[:, J["rheel"]]) / 2 - D) * a).sum(1),
        foot_l_h=(((P[:, J["ltoe"]] - D) * n).sum(1)), foot_r_h=(((P[:, J["rtoe"]] - D) * n).sum(1)),
        toe_l_yaw=yaw_of(P[:, J["ltoe"]] - P[:, J["lheel"]], ah), toe_r_yaw=yaw_of(P[:, J["rtoe"]] - P[:, J["rheel"]], ah))
    return out


import fit as _fit                                                  # noqa: E402
_COM = _fit.COM_W


def load(name):
    z = np.load(segio.d(name, "fit.npz"))
    ann = ANN[name]
    X, g = z["X"], z["g"]
    mult = {k: float(v) for k, v in zip(sk.GROUPS, z["mult"])}
    static = SEGS[name]["cam"] == "static"
    fixed = None
    ns = z["ns"].tolist()
    if "travel" in ann:                                             # {frame: degrees}: 0 = picture right, 90 = towards the camera
        k = sorted(ann["travel"])
        fixed = ([ns.index(n) if n in ns else (0 if n < ns[0] else len(ns) - 1) for n in k], [ann["travel"][n] for n in k])
    W = to_world(X, g, z["rolling"], static and not ann.get("moving"), fixed)
    Xw = W["X"]
    contact = z["contact"].copy()
    conf = z["conf"].copy()
    mir = ann["stance"] == "goofy"
    if mir:
        Xw = mirror(Xw)
        contact = contact[:, ::-1]
        conf = conf[:, SWAP]
    nrm = None
    if "normal" in z.files:
        nrm = np.einsum("tij,tj->ti", W["R"], z["normal"])
        if mir:
            nrm = nrm * np.array([1.0, 1.0, -1.0])
    tilt = z["tilt"] if "tilt" in z.files else np.zeros(len(Xw))
    a, n, D = deck(Xw, mult["board"], nrm)
    R = retarget(Xw, mult)
    if ann.get("grip"):
        R = regrip(R, Xw, holds(ns, ann, mir))
    if ann.get("noboard"):
        D = body_origin(R)
        nrm = None
    up0 = z["y0"]
    path = D.copy()
    height = None
    if static:
        ground = float(up0) - sk.DROP * mult["board"]               # deck height while rolling
        height = D[:, 1] - ground
    return dict(name=name, ns=ns, fps=float(z["fps"]), X=R - D[:, None], raw=Xw - D[:, None], D=D, contact=contact, conf=conf, mult=mult, mirrored=mir,
                height=height, psi=W["psi"], nrm=nrm, tilt=tilt, noboard=bool(ann.get("noboard")), err=z["err"][:, SWAP] if mir else z["err"], rolling=z["rolling"], ann=ann, static=static)


def table(name, every=1):
    L = load(name)
    m = angles(L["X"], L["mult"]["board"], L["nrm"], L["tilt"])
    keys = ["hip_height", "board_pitch", "board_roll", "board_yaw", "trunk_fwd", "trunk_along", "shoulder_yaw", "hip_yaw", "knee_l", "knee_r", "hand_l_hip", "hand_r_hip", "head_pitch", "head_yaw",
            "com_x", "com_z", "foot_l_x", "foot_r_x", "foot_l_h", "foot_r_h", "toe_l_yaw", "toe_r_yaw"]
    print(name, "fps", L["fps"], "mirrored", L["mirrored"], {k: round(v, 2) for k, v in L["mult"].items()})
    print("frame  h  " + " ".join(f"{k[:9]:>9s}" for k in keys) + "  L R")
    for i in range(0, len(L["ns"]), every):
        h = f"{L['height'][i]:5.2f}" if L["height"] is not None else "  -  "
        print(f"{L['ns'][i]:5d} {h} " + " ".join(f"{m[k][i]:9.2f}" if abs(m[k][i]) < 9.95 else f"{m[k][i]:9.0f}" for k in keys) + f"  {int(L['contact'][i, 0])} {int(L['contact'][i, 1])}")


def r3(v):
    return [round(float(x), 4) for x in v]


ANGLES = ["hip_height", "head_height", "knee_l", "knee_r", "hipflex_l", "hipflex_r", "elbow_l", "elbow_r", "trunk_lean", "trunk_fwd", "trunk_along", "shoulder_yaw", "hip_yaw", "shoulder_yaw_travel", "head_pitch", "head_yaw",
          "head_yaw_chest", "hand_l_hip", "hand_r_hip", "hand_l_head", "hand_r_head", "com_x", "com_y", "com_z", "foot_l_x", "foot_r_x", "toe_l_yaw", "toe_r_yaw"]
NEEDS_BOARD = {"shoulder_yaw", "hip_yaw", "com_x", "com_z", "foot_l_x", "foot_r_x", "toe_l_yaw", "toe_r_yaw"}


def frame_angles(A, i, noboard=False):
    return {k: round(float(A[k][i]), 3 if k.endswith(("height", "_hip", "_head", "_x", "_y", "_z")) else 1) for k in ANGLES if not (noboard and k in NEEDS_BOARD)}


def joint_conf(conf, err):
    """0 to 1 per named joint: how sure the 2D tracker was, times how close the 3D lands on it (6 cm = 0.37). Says nothing about depth."""
    q = np.clip(conf, 0, 1) * np.exp(-np.nan_to_num(err, nan=1.0) / 0.06)
    c = {k: float(q[J[k]]) for k in OUT_NAMES}
    c["pelvis"] = min(c["lhip"], c["rhip"])
    c["head"] = (c["nose"] + max(float(q[J["lear"]]), float(q[J["rear"]]))) / 2
    c["spine"] = (c["pelvis"] + c["neck"]) / 2
    out = {w: round(c[k], 2) for k, w in OUT_NAMES.items()}
    out["chest"] = out["spine"]
    return out


ARM = {"lelb": "elbow_l", "lwri": "wrist_l", "relb": "elbow_r", "rwri": "wrist_r"}
GUESS = 0.3                                                # joint_conf below this: the hand or elbow was not really seen


def arms(frames, ignored):
    """Where an elbow or wrist is a guess: not seen (joint_conf below 0.3), or told by eye to be ignored [(name, (from, to))]."""
    out = {}
    for k in ("elbow_l", "wrist_l", "elbow_r", "wrist_r"):
        bad = [f["joint_conf"][k] < GUESS or any(k == q and a <= f["n"] <= b for q, (a, b) in ignored) for f in frames]
        runs, i = [], 0
        while i < len(bad):
            if bad[i]:
                j = i
                while j + 1 < len(bad) and bad[j + 1]:
                    j += 1
                runs.append(dict(t0=frames[i]["t"], t1=frames[j]["t"], frames=[frames[i]["n"], frames[j]["n"]]))
                i = j
            i += 1
        out[k] = runs
    out["share_guessed"] = {k: round(sum(f["joint_conf"][k] < GUESS or any(k == q and a <= f["n"] <= b for q, (a, b) in ignored) for f in frames) / len(frames), 3)
                            for k in ("elbow_l", "wrist_l", "elbow_r", "wrist_r")}
    return out


def hidden(ann, flip):
    """[(name in the file, (from, to))]: elbows and wrists that the film does not show, whether left out of the fit ("ignore") or only noted ("guess").
    The annotations name them as filmed; a mirrored rider's right arm is the file's left (front) one."""
    side = {"l": "r", "r": "l"} if flip else {"l": "l", "r": "r"}
    return [(ARM[j][:-1] + side[ARM[j][-1]], r) for j, r in list(ann.get("ignore", [])) + list(ann.get("guess", [])) if j in ARM]


CAMERA = {"static": "static camera", "pan": "moving camera", "follow": "moving camera", "still": "photographs ten a second"}


def view_of(travel, stance, cam):
    """Words for how the camera sees the rider. travel: degrees, 0 = to the right of the picture, 90 = at the camera, at the start, in the middle and at the end."""
    out = []
    for a in np.radians(np.asarray(travel, float)):
        s, c = np.sin(a), np.cos(a) * (1 if stance == "regular" else -1)                 # towards the camera: the travel, the chest
        w = "from ahead" if s > 0.94 else "three quarter from ahead" if s > 0.38 else "side on" if s > -0.38 else "three quarter from behind" if s > -0.94 else "from behind"
        w += "" if abs(s) > 0.94 else ", toe side" if c > 0 else ", heel side"
        if not out or out[-1] != w:
            out.append(w)
    return ", then ".join(out) + ", " + CAMERA.get(cam, cam)


def board_turn(ann, n, mirrored):
    """Degrees the board has turned about its long axis (flip) and about the vertical (spin) at picture n, read off the film by eye.
    flip: 0 to -360 in a kickflip. spin: + = anticlockwise from above, as everything else in the file, so a mirrored rider's is turned round."""
    out = {}
    for key, sign in (("flip", 1), ("spin_deg", -1 if mirrored else 1)):
        if key in ann:
            k = sorted(ann[key])
            out[key.split("_")[0]] = sign * round(float(np.interp(n, k, [ann[key][q] for q in k])), 0) + 0.0
    return out


def person_scale(mult, ann):
    """How much smaller or bigger the real rider is than the 1.78 m one, from a board taken as 0.80 m; not told without a board or with another sort of board."""
    why = "no board to measure by" if ann.get("noboard") else ann.get("noscale")
    return dict(normalised_height=1.78, normalised_over_real=None if why else round(mult, 3), real_height_if_board_is_0_80=None if why else round(1.78 / mult, 2), **(dict(why_none=why) if why else {}))


def record(name):
    """Everything we publish for one segment, as a plain dict."""
    L = load(name)
    ann, seg = L["ann"], SEGS[name]
    X, ns, fps = L["X"], L["ns"], L["fps"]
    mult = L["mult"]["board"]
    A = angles(X, mult, L["nrm"], L["tilt"])
    t0 = ns[0]
    out = dict(name=name, fps=round(fps, 4), moves=ann.get("moves", []), grade=ann.get("grade", "B"), stance_filmed=ann["stance"], mirrored=bool(L["mirrored"]),
               source=dict(file="refs/clips/" + seg["file"], start=segio.place(name, ns[0]).get("start"), end=segio.place(name, ns[-1]).get("start"), video_fps=round(segio.film_fps(name), 3) if segio.film_fps(name) else None,
                           frame_start=ns[0], frame_end=ns[-1], open_licence=bool(seg["open"]), credit=open_sources.credit(seg["file"]) if seg["open"] else None),
               view=ann.get("view_text") or view_of(np.degrees(L["psi"][np.linspace(0, len(ns) - 1, min(len(ns), 3)).round().astype(int)]), ann["stance"], seg["cam"]), camera=seg["cam"], person_scale=person_scale(mult, ann),
               board=None if ann.get("noboard") else dict(length=round(sk.BOARD_L * mult, 3), deck_height_rolling=round(sk.DECK_H * mult, 3)))
    ch = np.maximum(L["contact"], 0)
    psi_ok = True
    frames = []
    cj = L["conf"]
    body = [J[k] for k in ("lsho", "rsho", "lelb", "relb", "lwri", "rwri", "lhip", "rhip", "lkne", "rkne", "lank", "rank")]
    step = seg.get("time_scale", 1.0)
    for i, n in enumerate(ns):
        e = L["err"][i, body]
        c = float(np.clip(cj[i, body].mean(), 0, 1) * np.exp(-np.median(e) / 0.06))
        fr = dict(t=round(timing.seconds(ns, fps, n) * step, 4), n=int(n), joints={w: r3(X[i, J[k]]) for k, w in OUT_NAMES.items()})
        sp, nk = X[i, J["spine"]], X[i, J["neck"]]
        fr["joints"]["chest"] = r3(sp + 0.62 * (nk - sp))
        fr["conf"] = round(c, 3)
        fr["joint_conf"] = joint_conf(cj[i], L["err"][i])
        fr["angles"] = frame_angles(A, i, L["noboard"])
        fr["foot_contact"] = dict(front=bool(ch[i, 0]), back=bool(ch[i, 1]))
        if L["noboard"]:
            fr["board"] = None
            fr["ground_contact"] = [w for k, w in OUT_NAMES.items() if X[i, J[k], 1] < 0.07] if not any(a <= n <= b for a, b in ann.get("air", [])) else []
        else:
            fr["board"] = dict(pitch=round(float(A["board_pitch"][i]), 1), yaw=round(float(A["board_yaw"][i]), 1), roll=round(float(A["board_roll"][i]), 1),
                               height=None if L["height"] is None else round(float(L["height"][i]), 3),
                               nose=r3(X[i, J["nose_b"]]), tail=r3(X[i, J["tail_b"]]))
            fr["board"].update(board_turn(ann, n, bool(L["mirrored"])))
        fr["origin_world"] = r3(L["D"][i] - L["D"][0] * [1, 0, 1] - [0, (L["D"][0, 1] - (L["height"][0] if L["height"] is not None else 0)), 0]) if L["static"] else None
        frames.append(fr)
    out["frames"] = frames
    if segio.SEGS[name]["cam"] == "still":
        out["burst"] = dict(photos_per_second=segio.fps(name), film_seconds_per_real_second=round(segio.slowdown(name), 3) if not seg.get("photos") else None,
                            what="photographs taken ten a second; t is real time (see burst_clock.json), n is the " + ("photograph's number" if seg.get("photos") else "film frame in the middle of the photograph's hold"))
    out["arms"] = dict(arms(frames, hidden(ann, bool(L["mirrored"]))), note=ann.get("arms", ""))
    if ann.get("grip"):
        out["hands_on_board"] = grips([f["n"] for f in frames], [f["t"] for f in frames], ann, bool(L["mirrored"]))
    out["events"] = {k: dict(frame=v, t=round(timing.seconds(ns, fps, v) * step, 4)) for k, v in ann.get("ev", {}).items()}
    body2 = [j for j in sk.BODY]
    ok = cj[:, body2] > .4
    er = L["err"][:, body2][ok]
    out["fit"] = dict(reprojection_cm_median=round(100 * float(np.median(er)), 2), reprojection_cm_p95=round(100 * float(np.percentile(er, 95)), 2),
                      mean_2d_conf=round(float(cj[:, body].mean()), 3), bone_multipliers={k: round(v, 3) for k, v in L["mult"].items()})
    out["notes"] = ann.get("notes", "")
    return out


def main(names):
    for nm in names:
        if nm not in ANN or not os.path.exists(segio.d(nm, "fit.npz")) or ANN[nm].get("grade") == "reject":
            continue
        rec = record(nm)
        with open(os.path.join(segio.OUT, nm + ".json"), "w") as f:
            f.write(json.dumps(rec, separators=(",", ":")))
        print(nm, rec["grade"], len(rec["frames"]), "frames", rec["fit"]["reprojection_cm_median"], rec["fit"]["reprojection_cm_p95"])


if __name__ == "__main__":
    if sys.argv[1:2] == ["--table"]:
        for nm in sys.argv[2:]:
            table(nm)
    else:
        os.makedirs(segio.OUT, exist_ok=True)
        main(sys.argv[1:] or list(ANN))
