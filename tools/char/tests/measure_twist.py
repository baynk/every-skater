#!/usr/bin/env python3
"""Do shoulders, sleeves and thighs collapse where a limb is turned about its own axis? Measures, no pass or fail.

  .venv/bin/python -I tools/char/tests/measure_twist.py DUMP.bin        (what game/tests/cloth_audit.gd --dump keeps)

For rings of the shirt's sleeve and of the trouser leg: their mean radius about the bone against that of the rest pose, over all kept frames
(the first half second of every play left out: the animator's start). Then how far the upper arm is turned about its own axis.
"""
import os, sys
import numpy as np
from scipy.spatial.transform import Rotation
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import test_cloth_motion as T

h, a = T.load(sys.argv[1]); B = T.H["bones"]; nb = len(B); n = h["frames"]
names = np.empty(n, object)
for nm, at, cnt, *fs in h["index"]:
    for k in range(cnt):
        names[at + k] = f"{nm}:{fs[0][k] if fs else k}"
late = np.array([int(str(q).rsplit(":", 1)[1]) >= 32 for q in names])
M = np.array(a[:, T.NT * 8:]).reshape(n, -1, 4)[:, 24:24 + 3 * nb].reshape(n, nb, 3, 4).astype(float)


def weight(p, j):
    return (p["w"] * (np.array(T.G.joints)[p["jn"]] == j)).sum(1)


def ring(part, bone, end, parent, bins):
    p = T.G.parts[part]; o = T.J0[bone]; d = T.J0[end] - o; length = np.linalg.norm(d); d /= length; v = p["v"]; u = ((v - o) @ d) / length
    off = np.linalg.norm((v - o) - ((v - o) @ d)[:, None] * d, axis=1); w = weight(p, bone) + weight(p, end) + weight(p, parent); k = B.index(bone)
    for lo, hi in bins:
        idx = np.where((u >= lo) & (u < hi) & (w > .4) & (off < .16))[0]
        if len(idx) < 8:
            continue
        r = np.zeros(n)
        for f in range(n):
            oo = M[f, k, :, :3] @ o + M[f, k, :, 3]; dd = M[f, k, :, :3] @ d; dd /= np.linalg.norm(dd); q = T.skin(p, M[f], idx) - oo
            r[f] = np.linalg.norm(q - (q @ dd)[:, None] * dd, axis=1).mean()
        r /= off[idx].mean(); g = r[late]; worst = [i for i in np.argsort(r) if late[i]][:4]
        print(f"{part} {bone} at {lo:.2f} to {hi:.2f} of its length ({len(idx)} points, {off[idx].mean()*1000:.0f} mm): p1 {np.percentile(g, 1):.2f} p5 {np.percentile(g, 5):.2f} median {np.median(g):.2f}; "
              f"under 0.8 in {100*(g < .8).mean():.1f} % of {late.sum()} frames; smallest " + ", ".join(f"{names[i]} {r[i]:.2f}" for i in worst))


def ortho(m):
    u, s, v = np.linalg.svd(m); u[:, :, 2] *= np.sign(np.linalg.det(u @ v))[:, None]; return u @ v


def roll(parent, bone, end):
    """Turn about the bone's own axis, after the shortest swing from the rest direction (degrees)."""
    d = T.J0[end] - T.J0[bone]; d /= np.linalg.norm(d); rel = np.einsum("fji,fjk->fik", ortho(M[:, B.index(parent), :, :3]), ortho(M[:, B.index(bone), :, :3]))
    e = rel @ d; s = np.arccos(np.clip(e @ d, -1, 1)); ax = np.cross(d, e); ax /= np.maximum(np.linalg.norm(ax, axis=1, keepdims=True), 1e-9)
    return np.degrees((Rotation.from_rotvec(ax * s[:, None]).inv() * Rotation.from_matrix(rel)).as_rotvec() @ d), np.degrees(s)


for s in ("Left", "Right"):
    ring("TshirtMesh", s + "UpperArm", s + "LowerArm", s + "Shoulder", ((-.05, .1), (.1, .25), (.25, .4)))
    ring("TrousersMesh", s + "UpperLeg", s + "LowerLeg", "Hips", ((.1, .25),))
for s in ("Left", "Right"):
    t, sw = roll(s + "Shoulder", s + "UpperArm", s + "LowerArm"); q = late & (sw < 150)
    print(f"{s} upper arm, turned about its own axis: p1 {np.percentile(t[q], 1):.0f} p50 {np.median(t[q]):.0f} p99 {np.percentile(t[q], 99):.0f} degrees; over 90 in {100*(np.abs(t[q]) > 90).mean():.1f} % of frames; "
          + ", ".join(sorted({str(names[i]).rsplit(':', 1)[0] for i in np.where(q & (np.abs(t) > 90))[0]})[:12]))
