#!/usr/bin/env python3
"""How people get up (motion capture): is there a squat in it, when do the feet come under, how long from the last hand to upright.
   .venv/bin/python -I tools/anim/getup_audit.py CLIP[:T0:T1] ...      (CMU names; or a path to a .bvh)"""
import os, sys
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools", "char")); sys.path.insert(0, os.path.join(ROOT, "tools", "anim"))
from bvh import load, fk
import build_getups as bg


def audit(clip, t0=None, t1=None):
    path = clip if clip.endswith(".bvh") else os.path.join(bg.SRC, clip + ".bvh")
    b = load(path); X, R = fk(b, 1); N = b["names"]; ix = N.index
    leg = np.linalg.norm(X[0, ix("LeftUpLeg")] - X[0, ix("LeftLeg")]) + np.linalg.norm(X[0, ix("LeftLeg")] - X[0, ix("LeftFoot")])
    k = bg.LEG / leg
    step = max(1, int(round(1 / 30 / b["dt"])))
    P = X[1:][::step] * k
    t = np.arange(len(P)) * step * b["dt"]
    g = lambda n: P[:, ix(n)]
    floor = np.percentile(np.minimum(g("LeftToeBase")[:, 1], g("RightToeBase")[:, 1]), 5) - 0.03
    hipw = np.linalg.norm(X[0, ix("LeftUpLeg")] - X[0, ix("RightUpLeg")]) * k
    mid = 0.5 * (g("LeftUpLeg") + g("RightUpLeg"))
    H = mid[:, 1] - floor
    th = [g(s + "Leg") - g(s + "UpLeg") for s in ("Left", "Right")]
    ang = np.degrees(np.arccos(np.clip(np.sum(th[0] * th[1], 1) / np.linalg.norm(th[0], axis=1) / np.linalg.norm(th[1], axis=1), -1, 1)))
    lr = g("LeftUpLeg") - g("RightUpLeg"); lr[:, 1] = 0; lr /= np.linalg.norm(lr, axis=1, keepdims=True)
    fw = np.cross(lr, [0, 1, 0])
    knee = np.abs(np.sum((g("LeftLeg") - g("RightLeg")) * lr, 1))
    # thighs apart seen from the front: the angle between their projections on the plane through both hips
    foot = np.sum((g("LeftFoot") - g("RightFoot")) * fw, 1)
    flat = np.maximum(g("LeftFoot")[:, 1], g("RightFoot")[:, 1]) - floor
    fp = np.maximum(np.minimum(g("LeftFoot")[:, 1], g("LeftToeBase")[:, 1]), np.minimum(g("RightFoot")[:, 1], g("RightToeBase")[:, 1])) - floor
    hand = np.minimum(g("LeftHand")[:, 1], g("RightHand")[:, 1]) - floor
    ch = g("Spine1") - mid; up = ch[:, 1] / np.linalg.norm(ch, axis=1)
    kn = np.minimum(g("LeftLeg")[:, 1], g("RightLeg")[:, 1]) - floor
    return t, H, hipw, knee, ang, foot, flat, hand, up, kn


if __name__ == "__main__":
    for a in sys.argv[1:]:
        c = a.split(":")
        t, H, hipw, knee, ang, foot, flat, hand, up, kn = audit(c[0])
        lo, hi = (float(c[1]), float(c[2])) if len(c) > 2 else (0, t[-1])
        print("== %s  hips' width %.2f" % (a, hipw))
        for i in range(0, len(t), 3):
            if lo <= t[i] <= hi:
                print("  %.2f hips %.2f knees %.2f apart (lowest %.2f) thighs %3.0f deg feet fore %.2f highest ankle %.2f hand %.2f trunk up %.2f" % (t[i], H[i], knee[i], kn[i], ang[i], foot[i], flat[i], hand[i], up[i]))
