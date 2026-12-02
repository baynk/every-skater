#!/usr/bin/env python3
"""Getting up after a fall, from motion capture: game/anim/getups.json.

Source: CMU Graphics Lab Motion Capture Database (mocap.cs.cmu.edu), BVH conversion by Bruce Hahne; free for any use
(research/mocap.md). Each clip is cut to the getting up itself, put on a T pose like the game's (x left, y up, z forward),
set on the floor by the lowest part of the body, and stored at 30 frames a second with the speed it is to be played at.

usage: .venv/bin/python -I tools/anim/build_getups.py [OUT.json]            (writes the file and prints what it made)
"""
import json, os, sys

import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation as Rot

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools", "char"))
from bvh import load, fk

SRC = os.path.join(ROOT, "assets_src", "mocap", "cmu_bvh")
# clip, from, to (s), seconds it should take in the game: these people took their time; he is in a hurry, but no more than a man can be
# (sitting up 0.7 to 1.1 s; they were once twice as fast as recorded, "as if pulled by a string")
PICK = [("140_09", 1.1, 4.55, 2.50), ("140_08", 1.5, 5.20, 2.60), ("140_01", 1.2, 4.45, 2.40), ("139_16", 1.2, 3.55, 2.10), ("139_18", 0.9, 4.70, 3.15)]
CORE = ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand",
        "RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftToes",
        "RightUpperLeg", "RightLowerLeg", "RightFoot", "RightToes"]
MAP = {"Hips": "Hips", "Spine": "LowerBack", "Chest": "Spine", "UpperChest": "Spine1", "Neck": "Neck1", "Head": "Head"}
for s in ("Left", "Right"):
    MAP.update({s + "Shoulder": s + "Shoulder", s + "UpperArm": s + "Arm", s + "LowerArm": s + "ForeArm", s + "Hand": s + "Hand",
                s + "UpperLeg": s + "UpLeg", s + "LowerLeg": s + "Leg", s + "Foot": s + "Foot", s + "Toes": s + "ToeBase"})
AIM = {}
for s, sg in (("Left", 1.0), ("Right", -1.0)):
    AIM.update({s + "UpperArm": (s + "Arm", s + "ForeArm", [sg, 0, 0]), s + "LowerArm": (s + "ForeArm", s + "Hand", [sg, 0, 0]), s + "Hand": (s + "ForeArm", s + "Hand", [sg, 0, 0]),
                s + "UpperLeg": (s + "UpLeg", s + "Leg", [0, -1, 0]), s + "LowerLeg": (s + "Leg", s + "Foot", [0, -1, 0])})
PARENT = {"Hips": None, "Spine": "Hips", "Chest": "Spine", "UpperChest": "Chest", "Neck": "UpperChest", "Head": "Neck"}
for s in ("Left", "Right"):
    PARENT.update({s + "Shoulder": "UpperChest", s + "UpperArm": "UpperChest", s + "LowerArm": s + "UpperArm", s + "Hand": s + "LowerArm",
                   s + "UpperLeg": "Hips", s + "LowerLeg": s + "UpperLeg", s + "Foot": s + "LowerLeg", s + "Toes": s + "Foot"})
MIRROR = {n: (n.replace("Left", "R#").replace("Right", "Left").replace("R#", "Right")) for n in CORE}
FPS = 30.0
# body for setting it on the floor: joint, radius (m), in a body whose leg (hip to ankle) is 0.86 m
RADII = {"Hips": 0.105, "Spine1": 0.115, "Head": 0.095, "LeftForeArm": 0.045, "RightForeArm": 0.045, "LeftHand": 0.03, "RightHand": 0.03, "LeftLeg": 0.055, "RightLeg": 0.055,
         "LeftFoot": 0.085, "RightFoot": 0.085, "LeftToeBase": 0.03, "RightToeBase": 0.03}
LEG = 0.86


def between(v, u):
    v = v / np.linalg.norm(v); u = u / np.linalg.norm(u)
    ax = np.cross(v, u); s = np.linalg.norm(ax); c = v @ u
    if s < 1e-9:
        return np.eye(3)
    return Rot.from_rotvec(ax / s * np.arctan2(s, c)).as_matrix()


def build(clip, t0, t1, secs):
    b = load(os.path.join(SRC, clip + ".bvh"))
    X, R = fk(b, 1); N = b["names"]; ix = N.index
    leg = np.linalg.norm(X[0, ix("LeftUpLeg")] - X[0, ix("LeftLeg")]) + np.linalg.norm(X[0, ix("LeftLeg")] - X[0, ix("LeftFoot")])
    k = LEG / leg
    i0, i1 = int(t0 / b["dt"]), int(t1 / b["dt"])
    step = (i1 - i0) / (secs * FPS)
    sel = np.clip(np.round(np.arange(int(secs * FPS) + 1) * step + i0).astype(int), 1, b["n"] - 1)
    # a little smoothing over the 1/120 s noise of old optical capture
    F = len(sel)
    Q = np.zeros((F, len(CORE), 3, 3))
    for j, n in enumerate(CORE):
        s = ix(MAP[n])
        B = np.eye(3)
        if n in AIM:
            p0, p1, v = AIM[n]
            B = between(np.array(v, float), X[0, ix(p1)] - X[0, ix(p0)])
        D = R[sel, s] @ R[0, s].T @ B
        Q[:, j] = D
    P = X[sel] * k
    low = np.min(np.stack([P[:, ix(n), 1] - r for n, r in RADII.items()], 1), 1)
    low = gaussian_filter1d(np.minimum(low, low[np.clip(np.arange(F) + 1, 0, F - 1)]), 1.2)
    # hips as the game's rig means them: level with the hip joints, under the spine
    mid = 0.5 * (P[:, ix("LeftUpLeg")] + P[:, ix("RightUpLeg")])
    back = np.einsum("fij,j->fi", Q[:, 0], np.array([0, 0.0, -0.045]))
    hip = mid + back
    hip[:, 1] -= low
    q = Rot.from_matrix(Q.reshape(-1, 3, 3)).as_quat().reshape(F, len(CORE), 4)
    for j in range(len(CORE)):
        for f in range(1, F):
            if q[f, j] @ q[f - 1, j] < 0:
                q[f, j] = -q[f, j]
    # eased joint by joint: a straight arm does not say how it is turned about itself, and old captures jump there
    par = {n: p for n, p in PARENT.items()}
    rel = np.zeros_like(q)
    for j, n in enumerate(CORE):
        r = Rot.from_quat(q[:, j])
        if par[n]:
            r = Rot.from_quat(q[:, CORE.index(par[n])]).inv() * r
        rel[:, j] = r.as_quat()
        for f in range(1, F):
            if rel[f, j] @ rel[f - 1, j] < 0:
                rel[f, j] = -rel[f, j]
        rel[:, j] = gaussian_filter1d(rel[:, j], 2.4 if "Arm" in n or "Hand" in n or "Toes" in n else 0.8, axis=0, mode="nearest")
        rel[:, j] /= np.linalg.norm(rel[:, j], axis=1, keepdims=True)
    for j, n in enumerate(CORE):
        r = Rot.from_quat(rel[:, j])
        if par[n]:
            r = Rot.from_quat(q[:, CORE.index(par[n])]) * r
        q[:, j] = r.as_quat()
        for f in range(1, F):
            if q[f, j] @ q[f - 1, j] < 0:
                q[f, j] = -q[f, j]
    hip = gaussian_filter1d(hip, 0.8, axis=0)
    hip[:, [0, 2]] -= hip[0, [0, 2]]
    return q, hip / LEG


def mirror(q, hip):
    qm = np.zeros_like(q)
    for j, n in enumerate(CORE):
        a = q[:, CORE.index(MIRROR[n])]
        qm[:, j] = np.stack([a[:, 0], -a[:, 1], -a[:, 2], a[:, 3]], 1)
    h = hip.copy(); h[:, 0] *= -1
    return qm, h


def main():
    out = []
    for clip, t0, t1, secs in PICK:
        q, hip = build(clip, t0, t1, secs)
        for tag, (qq, hh) in (("", (q, hip)), ("_m", mirror(q, hip))):
            out.append({"name": clip + tag, "fps": FPS, "n": len(qq), "hip": np.round(hh, 4).tolist(), "q": [np.round(f.reshape(-1), 4).tolist() for f in qq]})
        d = np.degrees(2 * np.arccos(np.clip(np.abs(np.sum(q[1:] * q[:-1], 2)), 0, 1))) * FPS
        top = sorted(((d[:, j].max(), CORE[j], int(d[:, j].argmax())) for j in range(len(CORE))), reverse=True)[:5]
        print("   ", ["%s %.0f @%d" % (n, v, f) for v, n, f in top])
        print(f"{clip}: {len(q)} frames, hips {hip[0, 1] * LEG:.2f} -> {hip[-1, 1] * LEG:.2f} m, fastest part {d.max():.0f} deg/s, hips {np.abs(np.diff(hip[:, 1])).max() * LEG * FPS:.2f} m/s")
    OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "game", "anim", "getups.json")
    json.dump({"bones": CORE, "clips": out}, open(OUT, "w"), separators=(",", ":"))
    print(len(out), "clips,", os.path.getsize(OUT) // 1000, "kB")


if __name__ == "__main__":
    main()
