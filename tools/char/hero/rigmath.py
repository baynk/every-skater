"""Forward kinematics and skinning on the body.npz skeleton (world-axis rotations about joints)."""
import numpy as np
PARENT = {"Hips": None, "Spine": "Hips", "Chest": "Spine", "UpperChest": "Chest", "Neck": "UpperChest", "Head": "Neck"}
for s in ("Left", "Right"):
    PARENT.update({s + "Shoulder": "UpperChest", s + "UpperArm": s + "Shoulder", s + "LowerArm": s + "UpperArm", s + "Hand": s + "LowerArm",
                   s + "UpperLeg": "Hips", s + "LowerLeg": s + "UpperLeg", s + "Foot": s + "LowerLeg", s + "Toes": s + "Foot",
                   s + "ThumbMetacarpal": s + "Hand", s + "ThumbProximal": s + "ThumbMetacarpal", s + "ThumbDistal": s + "ThumbProximal"})
    for f in ("Index", "Middle", "Ring", "Little"):
        PARENT.update({s + f + "Proximal": s + "Hand", s + f + "Intermediate": s + f + "Proximal", s + f + "Distal": s + f + "Intermediate"})
ORDER = list(PARENT)


def rot(axis, deg):
    a = np.array(axis, float); a /= np.linalg.norm(a); t = np.radians(deg)
    K = np.array([[0, -a[2], a[1]], [a[2], 0, -a[0]], [-a[1], a[0], 0]])
    return np.eye(3) + np.sin(t) * K + (1 - np.cos(t)) * K @ K


def slerp(R, t):
    """Fraction t of rotation matrix R."""
    c = np.clip((np.trace(R) - 1) / 2, -1, 1); a = np.arccos(c)
    if a < 1e-8:
        return np.eye(3)
    ax = np.array([R[2, 1] - R[1, 2], R[0, 2] - R[2, 0], R[1, 0] - R[0, 1]]) / (2 * np.sin(a))
    return rot(ax, np.degrees(a) * t)


def fk(J, pose, t=1.0, root=(0, 0, 0)):
    """pose: bone -> 3x3 world-axis rotation (applied about the joint, in rest axes). Returns bone -> (R, joint position)."""
    G = {}
    for b in ORDER:
        p = PARENT[b]; R = slerp(pose[b], t) if b in pose else np.eye(3)
        if p is None:
            G[b] = (R, J[b] + np.array(root) * t)
        else:
            Rp, xp = G[p]
            G[b] = (Rp @ R, xp + Rp @ (J[b] - J[p]))
    return G


def skin(v, W, names, J, G):
    out = np.zeros_like(v)
    for k, n in enumerate(names):
        w = W[:, k]
        m = w > 1e-5
        if not m.any():
            continue
        R, x = G[n]
        out[m] += w[m, None] * ((v[m] - J[n]) @ R.T + x)
    return out


def skin_normals(nr, W, names, G):
    out = np.zeros_like(nr)
    for k, n in enumerate(names):
        w = W[:, k]; m = w > 1e-5
        if m.any():
            out[m] += w[m, None] * (nr[m] @ G[n][0].T)
    return out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-9)


X = (1, 0, 0); Y = (0, 1, 0); Z = (0, 0, 1)
# poses are world-axis rotations; character faces -Y, left is +X. Negative X rotation swings a hanging leg forward.


def legs(thigh, knee, ankle, out=0):
    p = {}
    for s, sg in (("Left", 1), ("Right", -1)):
        p[s + "UpperLeg"] = rot(Y, -sg * out) @ rot(X, -thigh)
        p[s + "LowerLeg"] = rot(X, knee)
        p[s + "Foot"] = rot(X, -ankle)
    return p


BIND = {**legs(20, 36, 16), "Spine": rot(X, 5), "Chest": rot(X, 3), "Neck": rot(X, -5)}


# deep skating crouch: knees 120 degrees, chest down between them, feet flat
CROUCH = {**legs(96, 120, 24, 10), "Hips": rot(X, 18), "Spine": rot(X, 12), "Chest": rot(X, 10), "UpperChest": rot(X, 6), "Neck": rot(X, -22), "Head": rot(X, -12)}
for _s, _g in (("Left", 1), ("Right", -1)):
    CROUCH[_s + "UpperLeg"] = rot(X, -18) @ CROUCH[_s + "UpperLeg"]       # thigh angle is to the ground, not to the tipped pelvis
    CROUCH[_s + "UpperArm"] = rot(Y, -_g * 12) @ rot(X, 0)


# both arms thrown up, as in a held grind
ARMSUP = {**BIND}
for _s, _g in (("Left", 1), ("Right", -1)):
    ARMSUP[_s + "Shoulder"] = rot(Y, -_g * 20)
    ARMSUP[_s + "UpperArm"] = rot(Y, -_g * 82)
    ARMSUP[_s + "LowerArm"] = rot(Y, -_g * 14)


# standing about: legs nearly straight, chest a little behind the hips, arms hanging (measured off the CMU idles)
IDLE = {**legs(1, 11, 10), "Spine": rot(X, -2), "Chest": rot(X, -1), "Neck": rot(X, 2)}
for _s, _g in (("Left", 1), ("Right", -1)):
    IDLE[_s + "UpperArm"] = rot(Y, _g * 36)


# riding: sideways on the board (board along X), left foot forward, knees soft, shoulders opened to the front, looking ahead
STANCE = {"Hips": rot(Z, 8) @ rot(X, 10), "Spine": rot(Z, 8) @ rot(X, 6), "Chest": rot(Z, 8) @ rot(X, 5), "UpperChest": rot(Z, 6), "Neck": rot(Z, 18) @ rot(X, -8), "Head": rot(Z, 26) @ rot(X, -4)}
for _s, _g in (("Left", 1), ("Right", -1)):
    STANCE[_s + "UpperLeg"] = rot(Z, -8) @ rot(Y, -_g * 15) @ rot(X, -36) @ rot(Y, 0)
    STANCE[_s + "LowerLeg"] = rot(X, 52)
    STANCE[_s + "Foot"] = rot(Y, _g * 15) @ rot(X, -26)
    STANCE[_s + "UpperArm"] = rot(Z, _g * (14 if _g > 0 else 24)) @ rot(Y, -_g * (6 if _g > 0 else 2)) @ rot(Z, 0)
    STANCE[_s + "LowerArm"] = rot(Z, -_g * 34)


def real(name):
    """One of the poses taken from real motion (real_poses.json)."""
    import json, os
    q = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "real_poses.json")))[name]["bones"]
    return {b: np.array(v).reshape(3, 3) for b, v in q.items()}


def blend(p0, p1, k):
    """Pose between two poses."""
    I = np.eye(3)
    return {b: slerp(p1.get(b, I) @ p0.get(b, I).T, k) @ p0.get(b, I) for b in {**p0, **p1}}


def ground_root(J, pose, t=1.0):
    """Vertical root shift that keeps the lower foot's joint at its rest height."""
    G = fk(J, pose, t)
    return min(J["LeftFoot"][2] - G["LeftFoot"][1][2], J["RightFoot"][2] - G["RightFoot"][1][2])


def drivers(J, RT, pose):
    """Corrective shape weights the engine should set, from bone directions only. pose None = T pose.
    knee = angle between thigh and shin; raise = upper-arm elevation relative to the chest, above where it hung in the A pose."""
    G = {n: (RT[n], None) for n in RT} if pose is None else fk(J, pose, 1, (0, 0, 0))
    return _drivers(J, {n: G[n][0] for n in G})


def drivers_q(J, RT, Q):
    """The same from world rotations away from the T pose (bone -> (rotation, position)), which is what an engine has."""
    return _drivers(J, {n: Q[n][0] @ RT[n] for n in Q})


def _drivers(J, G):
    ang = lambda a, b: np.degrees(np.arccos(np.clip(a @ b / np.linalg.norm(a) / np.linalg.norm(b), -1, 1)))
    out = {}
    for s in ("Left", "Right"):
        th = G[s + "UpperLeg"] @ (J[s + "LowerLeg"] - J[s + "UpperLeg"]); sh = G[s + "LowerLeg"] @ (J[s + "Foot"] - J[s + "LowerLeg"])
        k = ang(th, sh)
        out["Crouch" + s[0]] = float(np.clip((k - 36) / 84, 0, 1.1)); out["Straight" + s[0]] = float(np.clip((36 - k) / 36, 0, 1))
        u = G[s + "UpperArm"] @ (J[s + "LowerArm"] - J[s + "UpperArm"]); up = G["UpperChest"] @ np.array([0, 0, 1.0])
        u0 = J[s + "LowerArm"] - J[s + "UpperArm"]
        out["ArmsUp" + s[0]] = float(np.clip((ang(u0, np.array([0, 0, 1.0])) - ang(u, up)) / 100, 0, 1.1))
        out["Down" + s[0]] = float(np.clip((ang(u, up) - ang(u0, np.array([0, 0, 1.0]))) / 36, 0, 1))
        hp = G["Hips"] @ np.array([0, 0, -1.0]); fl = ang(th, hp)
        spread = 90 - ang(th, G["Hips"] @ np.array([1.0 if s == "Left" else -1.0, 0, 0]))
        lean = 90 - ang(G["UpperChest"] @ np.array([0, -1.0, 0]), np.array([0, 0, 1.0]))          # chest facing the sky: against gravity, not against the hips
        v = G["Hips"].T @ up; back = max(np.degrees(np.arctan2(v[1], max(v[2], .2))), 0)          # the chest bent back over the hips: so much less do his thighs come up under the shirt
        out["Bend" + s[0]] = float(np.clip(min((fl - 22) / 24, (92 - fl) / 46), 0, 1))
        out["Lap" + s[0]] = float(np.clip((fl - .6 * back - 46) / 68, 0, 1.1) * np.clip((62 - spread) / 27, 0, 1))
        out["Hang" + s[0]] = float(np.clip((25.4 - fl) / 25.4, 0, 1))
        out["Back" + s[0]] = float(np.clip((lean + 8) / 10.6, 0, 1) * np.clip((20 - fl) / 11, 0, 1))          # a lifted thigh holds the hem away
    return out


def between(a, b):
    a = a / np.linalg.norm(a); b = b / np.linalg.norm(b); v = np.cross(a, b); s = np.linalg.norm(v)
    return np.eye(3) if s < 1e-9 else rot(v, np.degrees(np.arctan2(s, a @ b)))


def tpose(J):
    """The T pose as rotations away from the A-pose body (arms, legs and feet; fingers left alone)."""
    p = {}; dn = np.array([0, 0, -1.0])
    for s, g in (("Left", 1), ("Right", -1)):
        out = np.array([g, 0, 0.0])
        ua, la = between(J[s + "LowerArm"] - J[s + "UpperArm"], out), between(J[s + "Hand"] - J[s + "LowerArm"], out)
        p[s + "UpperArm"], p[s + "LowerArm"] = ua, ua.T @ la
        ul, ll = between(J[s + "LowerLeg"] - J[s + "UpperLeg"], dn), between(J[s + "Foot"] - J[s + "LowerLeg"], dn)
        f = J[s + "Toes"] - J[s + "Foot"]; ft = between(np.array([f[0], f[1], 0]), np.array([0, -1.0, 0]))
        p[s + "UpperLeg"], p[s + "LowerLeg"], p[s + "Foot"] = ul, ul.T @ ll, ll.T @ ft
    return p
