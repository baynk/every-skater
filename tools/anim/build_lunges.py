#!/usr/bin/env python3
"""Getting up after a fall the way people do it who have to go on: over one foot, never through a squat: game/anim/getups.json.

Keyed by hand. The people in the motion capture that is free (CMU 139_16-18, 140_01-04, 140_08-09: tools/anim/getup_audit.py) all go through a deep squat with their
knees 0.76 to 0.97 m apart and their thighs 114 to 152 degrees, which is what Ryan saw ("he does this really weird squat position where his knees go way out").
The keys are from a skater after a slam (refs/clips/real/raw-mayhem-2021.mp4, 32.7 to 34.9 s, 12 pictures a second; seen from the side, distances from his own
height): forearms down and one knee drawn under 0.42 to 0.50 s after he lies on his front, hands on the ground and the other leg far behind on its toes at 0.58,
hands off at 0.92, the back foot off at 1.25 to 1.40, upright and stepping at 1.5.

Every key says where hips, chest and head are and how they are turned, and where feet and hands are: on the ground (they stay there as long as the next key says
the same), on the way, or free. Legs and arms follow from that, on the game's own rig (tools/anim/rig_rest.json).

usage: .venv/bin/python -I tools/anim/build_lunges.py [OUT.json] [--sheet OUT.jpg]
"""
import json, os, sys
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation as Rot, Slerp

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RIG = json.load(open(os.path.join(ROOT, "tools", "anim", "rig_rest.json")))
CORE = ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand",
        "RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftToes",
        "RightUpperLeg", "RightLowerLeg", "RightFoot", "RightToes"]
REST = {n: np.array(RIG[n]) for n in CORE}
ANKLE = RIG["ankle_h"]
L1 = np.linalg.norm(REST["LeftUpperLeg"] - REST["LeftLowerLeg"]); L2 = np.linalg.norm(REST["LeftLowerLeg"] - REST["LeftFoot"])
A1 = np.linalg.norm(REST["LeftUpperArm"] - REST["LeftLowerArm"]); A2 = np.linalg.norm(REST["LeftLowerArm"] - REST["LeftHand"])
LEG = L1 + L2
FPS = 30.0
TOE = REST["LeftToes"] - REST["LeftFoot"]      # (its x is nothing)
BALL, TOE_Y = TOE[2], REST["LeftToes"][1]      # from under the ankle to the ball of the foot, and how high the joint there is
PALM = 0.055
UP = np.array([0, 1.0, 0])


def R(yaw=0, pitch=0, roll=0):
    """Turned about its own length (roll), bent forward (pitch: 90 is face down, head forward), and then about the vertical."""
    return Rot.from_euler("y", yaw, degrees=True) * Rot.from_euler("x", pitch, degrees=True) * Rot.from_euler("y", roll, degrees=True)


# ---- feet: (how, x, z, yaw[, pitch]); flat: the sole down; ball: on the ball of the foot, the heel up by pitch; top: the instep down, toes back; air: the ankle there, y and pitch
def foot(spec):
    how = spec[0]
    if how == "flat":
        _, x, z, yaw = spec
        q = R(yaw)
        return np.array([x, ANKLE, z]) , q, q
    if how == "ball":
        _, x, z, yaw, pitch = spec
        q = R(yaw, pitch); flat = R(yaw)
        return np.array([x, TOE_Y, z]) - q.apply([0, TOE[1], TOE[2]]), q, flat
    if how == "top":          # shin along the ground behind, the instep on it
        _, x, z, yaw = spec
        q = R(yaw, 150)
        return np.array([x, 0.075, z]), q, q
    if how == "rot":          # the ankle there, turned (yaw, pitch, roll)
        q = R(*spec[4:7])
        return np.array(spec[1:4], float), q, q
    if how == "air":
        _, x, y, z, yaw, pitch = spec
        q = R(yaw, pitch)
        return np.array([x, y, z]), q, q
    raise ValueError(spec)


def bone(d, hinge):
    y = -d / np.linalg.norm(d)
    x = hinge - y * (hinge @ y)
    x /= np.linalg.norm(x)
    return Rot.from_matrix(np.stack([x, y, np.cross(x, y)], 1))


def arm_bone(d, hinge, sg):
    x = d / np.linalg.norm(d) * sg
    y = hinge * -sg
    y = y - x * (y @ x); y /= np.linalg.norm(y)
    return Rot.from_matrix(np.stack([x, y, np.cross(x, y)], 1))


def two(a, b, l1, l2, pole):
    d = b - a
    D = np.clip(np.linalg.norm(d), abs(l1 - l2) + 0.03, (l1 + l2) * 0.998)
    n = d / np.linalg.norm(d)
    p = pole - n * (pole @ n)
    p /= max(np.linalg.norm(p), 1e-6)
    ca = np.clip((l1 * l1 + D * D - l2 * l2) / (2 * l1 * D), -1, 1)
    m = a + n * (l1 * ca) + p * (l1 * np.sqrt(1 - ca * ca))
    return m, a + n * D, p, n


def ease(u):
    return u * u * (3 - 2 * u)


def make(keys, secs):
    """keys: [{t, hips: (x, y, z), hr: (yaw, pitch, roll), cr: (yaw, pitch, roll), hd: (yaw, pitch), L, R: foot, lh, rh: hand, lk, rk: which way a knee points, le, re: an elbow}]"""
    T = np.array([k["t"] for k in keys])
    n = int(round(secs * FPS)) + 1
    tt = np.arange(n) / FPS
    P = PchipInterpolator(T, np.array([k["hips"] for k in keys]))(tt)
    def rots(name):
        return Slerp(T, Rot.concatenate([R(*k[name]) for k in keys]))
    def smooth_slerp(name):
        # (a slerp through the keys, eased over a few pictures at each)
        s = rots(name)(np.clip(tt, T[0], T[-1])).as_quat()
        for f in range(1, n):
            if s[f] @ s[f - 1] < 0: s[f] = -s[f]
        s = gaussian_filter1d(s, 1.8, axis=0, mode="nearest")
        return Rot.from_quat(s / np.linalg.norm(s, axis=1, keepdims=True))
    Hr, Cr, Hd = smooth_slerp("hr"), smooth_slerp("cr"), smooth_slerp("hd")
    q = np.zeros((n, len(CORE), 4)); hips = np.zeros((n, 3)); joints = np.zeros((n, len(CORE) , 3))
    ends = {}
    for s in ("L", "R"):
        pos = np.zeros((n, 3)); rot = []; toe = []
        for f in range(n):
            i = min(max(np.searchsorted(T, tt[f], side="right") - 1, 0), len(T) - 2)
            u = np.clip((tt[f] - T[i]) / (T[i + 1] - T[i]), 0, 1)
            a, b = keys[i][s], keys[i + 1][s]
            pa, qa, ta = foot(a); pb, qb, tb = foot(b)
            same = a[:3] == b[:3] and a[0] == b[0]
            e = ease(u)
            p = pa + (pb - pa) * e
            if a[0] == "ball" and b[0] == "ball" and a[1:3] == b[1:3] or {a[0], b[0]} == {"ball", "flat"} and np.hypot(*(np.array(ball_of(a)) - ball_of(b))) < 0.02:
                # the heel goes up or down about the ball of the foot
                bl = np.array(ball_of(a)); bl = bl + (np.array(ball_of(b)) - bl) * e
                qq = Slerp([0, 1], Rot.concatenate([qa, qb]))(e)
                p = np.array([bl[0], TOE_Y, bl[1]]) - qq.apply([0, TOE[1], TOE[2]])
            elif not same and a[0] != "top" or not same and b[0] != "top":
                lift = keys[i + 1].get("lift", {}).get(s, 0.05)
                p = p + UP * lift * np.sin(np.pi * e)
            pos[f] = p
            rot.append(Slerp([0, 1], Rot.concatenate([qa, qb]))(e))
            toe.append(Slerp([0, 1], Rot.concatenate([ta, tb]))(e))
        ends[s] = (pos, Rot.concatenate(rot), Rot.concatenate(toe))
    vec = lambda name, d: np.array([k.get(name, d) for k in keys], float)
    kp = {s: PchipInterpolator(T, vec(s.lower() + "k", (0.03 if s == "L" else -0.05, 0.25, 1.0)))(tt) for s in "LR"}
    ep = {s: PchipInterpolator(T, vec(s.lower() + "e", (0.9 if s == "L" else -0.9, 0.35, -0.6)))(tt) for s in "LR"}
    need = {k: np.zeros(n) for k in ("Lk", "Rk", "Le", "Re")}
    way = {k: np.zeros((n, 3)) for k in "LR"}
    down = {k: np.zeros(n) for k in "LR"}
    hit = {k: np.zeros((n, 3)) for k in "LR"}
    for pas in (0, 1):
      if pas == 1:
        from scipy.ndimage import maximum_filter1d
        for k in need: need[k] = gaussian_filter1d(maximum_filter1d(need[k], 5), 2.0, mode="nearest")
        for k in way:
            soft = gaussian_filter1d(way[k], 1.6, axis=0, mode="nearest")
            w = np.clip(down[k], 0, 1)[:, None]
            way[k] = way[k] * w + soft * (1 - w)
      for f in range(n):
        W = {}
        W["Hips"] = Hr[f]
        C = Cr[f]
        for nm, w in (("Spine", 0.30), ("Chest", 0.68)):
            W[nm] = Slerp([0, 1], Rot.concatenate([Hr[f], C]))(w)
        W["UpperChest"] = C
        W["Neck"] = Slerp([0, 1], Rot.concatenate([C, Hd[f]]))(0.45)
        W["Head"] = Hd[f]
        J = {"Hips": P[f]}
        def chain(nm, par):
            J[nm] = J[par] + W[par].apply(REST[nm] - REST[par])
        for nm, par in (("Spine", "Hips"), ("Chest", "Spine"), ("UpperChest", "Chest"), ("Neck", "UpperChest"), ("Head", "Neck")):
            chain(nm, par)
        for s, side in (("L", "Left"), ("R", "Right")):
            # leg
            chain(side + "UpperLeg", "Hips")
            an = ends[s][0][f]
            pole = kp[s][f]
            for w in (np.linspace(0, 1, 41) if pas == 0 else [need[s + "k"][f]]):            # (a knee is not in the ground: it goes out to the side along it)
                pl = pole / np.linalg.norm(pole) * (1 - w) + np.array([(1.0 if s == "L" else -1.0) if abs(pole[0]) < 0.012 else np.sign(pole[0]), 0.05, 0.1]) * w
                kn, an2, p, nn = two(J[side + "UpperLeg"], an, L1, L2, pl)
                if kn[1] > 0.065: break
            need[s + "k"][f] = w
            hinge = np.cross(p, nn)
            W[side + "UpperLeg"] = bone(kn - J[side + "UpperLeg"], hinge)
            W[side + "LowerLeg"] = bone(an2 - kn, hinge)
            J[side + "LowerLeg"] = kn; J[side + "Foot"] = an2
            W[side + "Foot"] = ends[s][1][f]; W[side + "Toes"] = ends[s][2][f]
            chain(side + "Toes", side + "Foot")
        for s, side in (("L", "Left"), ("R", "Right")):
            sg = 1.0 if s == "L" else -1.0
            # arm
            W[side + "Shoulder"] = C
            chain(side + "Shoulder", "UpperChest"); chain(side + "UpperArm", side + "Shoulder")
            i = min(max(np.searchsorted(T, tt[f], side="right") - 1, 0), len(T) - 2)
            u = ease(np.clip((tt[f] - T[i]) / (T[i + 1] - T[i]), 0, 1))
            def hand(spec):
                if spec[0] == "palm": return np.array([spec[1], PALM, spec[2]])
                if spec[0] == "at": return np.array(spec[1:4], float)
                if spec[0] == "free": return J[side + "UpperArm"] + C.apply(np.array(spec[1:4]) * [sg, 1, 1])
                if spec[0] == "hang":                   # arm hanging, swung forward by so many degrees, so much bent
                    d = Rot.from_euler("y", spec[3] if len(spec) > 3 else 0, degrees=True).apply([sg * 0.16, -np.cos(np.radians(spec[1])), np.sin(np.radians(spec[1]))])
                    return J[side + "UpperArm"] + d / np.linalg.norm(d) * (A1 + A2) * spec[2]
                if spec[0] == "knee": return J[spec[1] + "LowerLeg"] + np.array([spec[2] if len(spec) > 2 else 0, 0.085, -0.02])
                raise ValueError(spec)
            a, b = keys[i][s.lower() + "h"], keys[i + 1][s.lower() + "h"]
            ha, hb = hand(a), hand(b)
            hp = ha + (hb - ha) * u
            if a != b and (a[0] == "palm" or b[0] == "palm"): hp = hp + UP * 0.05 * np.sin(np.pi * u)
            if a[0] == "palm" and b[0] == "palm" and a != b: hp = hp + UP * 0.03 * np.sin(np.pi * u)
            if pas == 0:
                way[s][f] = hp
                hit[s][f] = hp
                down[s][f] = max((a[0] == "palm") * (1 - u), (b[0] == "palm") * u)
            else:
                hp = way[s][f]
            for w in (np.linspace(0, 1, 41) if pas == 0 else [need[s + "e"][f]]):
                pl = ep[s][f] / np.linalg.norm(ep[s][f]) * (1 - w) + np.array([sg, 0.4, -0.2]) * w
                el, wr, p, nn = two(J[side + "UpperArm"], hp, A1, A2, pl)
                if el[1] > 0.06: break
            need[s + "e"][f] = w
            hinge = np.cross(p, nn)
            W[side + "UpperArm"] = arm_bone(el - J[side + "UpperArm"], hinge, sg)
            W[side + "LowerArm"] = arm_bone(wr - el, hinge, sg)
            # (the hand lies flat on the ground where it is down: fingers forward and a little in)
            flat = lambda spec: spec[0] == "palm"
            hq = W[side + "LowerArm"]
            wa = (1 - u) * flat(a) + u * flat(b)
            if wa > 0.01:
                fw = Rot.from_euler("y", (spec_yaw(a if flat(a) else b)), degrees=True).apply([0, 0, 1.0])
                x = fw * sg; y = UP
                # T-pose hand points along x, palm down
                z = np.cross(x, y)
                g = Rot.from_matrix(np.stack([x, y, z], 1))
                hq = Slerp([0, 1], Rot.concatenate([hq, g]))(wa)
            W[side + "Hand"] = hq
            J[side + "LowerArm"] = el; J[side + "Hand"] = wr
        hips[f] = P[f]
        for j, nm in enumerate(CORE):
            q[f, j] = W[nm].as_quat(); joints[f, j] = J[nm]
            if f and q[f, j] @ q[f - 1, j] < 0: q[f, j] = -q[f, j]
    # (a leg that is folded under him is turned from key to key: hip and ankle are too near each other for the way between them to say where the knee is)
    for i, k in enumerate(keys[:-1]):
        for s in k.get("fold", ""):
            f0, f1 = int(round(T[i] * FPS)), int(round(T[i + 1] * FPS))
            for nm in ("UpperLeg", "LowerLeg", "Foot", "Toes"):
                j = CORE.index({"L": "Left", "R": "Right"}[s] + nm)
                sl = Slerp([0, 1], Rot.from_quat(q[[f0, f1], j]))
                for f in range(f0 + 1, f1): q[f, j] = sl(ease((f - f0) / (f1 - f0))).as_quat()
                for f in range(f0, n):
                    if f and q[f, j] @ q[f - 1, j] < 0: q[f, j] = -q[f, j]
    # eased joint by joint (a hinge that turns over in one picture does not)
    par = {"Hips": None, "Spine": "Hips", "Chest": "Spine", "UpperChest": "Chest", "Neck": "UpperChest", "Head": "Neck"}
    for sd in ("Left", "Right"):
        par.update({sd + "Shoulder": "UpperChest", sd + "UpperArm": sd + "Shoulder", sd + "LowerArm": sd + "UpperArm", sd + "Hand": sd + "LowerArm",
                    sd + "UpperLeg": "Hips", sd + "LowerLeg": sd + "UpperLeg", sd + "Foot": sd + "LowerLeg", sd + "Toes": sd + "Foot"})
    rel = {}
    for j, nm in enumerate(CORE):
        r = Rot.from_quat(q[:, j])
        if par[nm]: r = Rot.from_quat(q[:, CORE.index(par[nm])]).inv() * r
        a = r.as_quat()
        for f in range(1, n):
            if a[f] @ a[f - 1] < 0: a[f] = -a[f]
        a = gaussian_filter1d(a, 1.5 if "Arm" in nm or "Hand" in nm else (4.6 if "Toes" in nm else 0.9), axis=0, mode="nearest")
        rel[nm] = Rot.from_quat(a / np.linalg.norm(a, axis=1, keepdims=True))
    for j, nm in enumerate(CORE):
        r = rel[nm] if not par[nm] else Rot.from_quat(q[:, CORE.index(par[nm])]) * rel[nm]
        q[:, j] = r.as_quat()
        for f in range(1, n):
            if q[f, j] @ q[f - 1, j] < 0: q[f, j] = -q[f, j]
    def walk(names=CORE):
        for nm in names:
            j = CORE.index(nm)
            joints[:, j] = hips if not par[nm] else joints[:, CORE.index(par[nm])] + Rot.from_quat(q[:, CORE.index(par[nm])]).apply(REST[nm] - REST[par[nm]])
    walk()
    # (and a hand that is down is down: what the easing took off it is put back)
    for s, side in (("L", "Left"), ("R", "Right")):
        ua, la, ha = (CORE.index(side + x) for x in ("UpperArm", "LowerArm", "Hand"))
        for f in range(n):
            w = np.clip((down[s][f] - 0.55) / 0.40, 0, 1); w = w * w * (3 - 2 * w)
            if w <= 0: continue
            a, e, h = joints[f, ua], joints[f, la], joints[f, ha]
            to = h + (hit[s][f] - h) * w
            pole = e - a
            pole = pole - (to - a) * (pole @ (to - a)) / max((to - a) @ (to - a), 1e-9)
            el, wr, _, _ = two(a, to, A1, A2, pole)
            for j, v0, v1 in ((ua, e - a, el - a), (la, h - e, wr - el)):
                v0 = v0 / np.linalg.norm(v0); v1 = v1 / np.linalg.norm(v1)
                ax = np.cross(v0, v1); sn = np.linalg.norm(ax)
                if sn > 1e-9: q[f, j] = (Rot.from_rotvec(ax / sn * np.arctan2(sn, v0 @ v1)) * Rot.from_quat(q[f, j])).as_quat()
        for j in (ua, la):
            for f in range(1, n):
                if q[f, j] @ q[f - 1, j] < 0: q[f, j] = -q[f, j]
    walk()
    return tt, q, hips, joints


def spec_yaw(s):
    return s[3] if len(s) > 3 else 0.0


def ball_of(s):
    if s[0] == "ball": return (s[1], s[2])
    if s[0] == "flat":
        p = R(s[3]).apply([0, 0, BALL]); return (s[1] + p[0], s[2] + p[2])
    return (99.0, 99.0)


def mirror_q(q, hip):
    M = {n: (n.replace("Left", "R#").replace("Right", "Left").replace("R#", "Right")) for n in CORE}
    qm = np.zeros_like(q)
    for j, n in enumerate(CORE):
        a = q[:, CORE.index(M[n])]
        qm[:, j] = np.stack([a[:, 0], -a[:, 1], -a[:, 2], a[:, 3]], 1)
    h = hip.copy(); h[:, 0] *= -1
    return qm, h


# ---- the keys ---------------------------------------------------------------------------------------------------
# the end of every one of them: over the right foot, the left leg far behind on its toes, up, and the left foot goes by and is put down before him (or
# he goes on walking from `go` on). x0, z0: where the right foot stands; back: where the ball of the left one is
HL, HR = (0.30, 0.05, -1.0), (-0.30, 0.05, -1.0)       # the elbows of arms that hang


def lunge(t, z0, back, first=0, lh=None, rh=None):
    f = ("flat", -0.12, z0, -4.0)
    ks = [
        {"t": 0.30, "hips": (-0.03, 0.61, z0 - 0.15), "hr": (0, 63, 0), "cr": (0, 59, 0), "hd": (0, 17, 0), "L": ("ball", 0.10, back, 2.0, 62.0), "R": f, "lh": ("hang", 26, 0.97), "rh": ("hang", 36, 0.97)},
        {"t": 0.45, "hips": (-0.035, 0.71, z0 - 0.11), "hr": (0, 46, 0), "cr": (0, 42, 0), "hd": (0, 10, 0), "L": ("ball", 0.10, back, 2.0, 72.0), "R": f, "lh": ("hang", 15, 0.975), "rh": ("hang", 28, 0.97)},
        {"t": 0.59, "hips": (-0.035, 0.82, z0 - 0.05), "hr": (0, 28, 0), "cr": (0, 26, 0), "hd": (0, 6, 0), "L": ("air", 0.10, 0.25, z0 - 0.66, 2.0, 74.0), "R": f, "lh": ("hang", 6, 0.98), "rh": ("hang", 18, 0.975), "lift": {"L": 0.0}},
        {"t": 0.73, "hips": (-0.03, 0.895, z0 + 0.03), "hr": (0, 15, 0), "cr": (0, 15, 0), "hd": (0, 3, 0), "L": ("air", 0.10, 0.22, z0 - 0.26, 2.0, 46.0), "R": f, "lh": ("hang", 4, 0.985), "rh": ("hang", 7, 0.985), "lift": {"L": 0.0}},
        {"t": 0.87, "hips": (-0.015, 0.93, z0 + 0.15), "hr": (0, 9, 0), "cr": (0, 10, 0), "hd": (0, 2, 0), "L": ("air", 0.10, 0.155, z0 + 0.12, 1.0, 2.0), "R": f, "lh": ("hang", 6, 0.985), "rh": ("hang", 0, 0.985), "lift": {"L": 0.0}},
        {"t": 1.03, "hips": (0.0, 0.925, z0 + 0.25), "hr": (0, 5, 0), "cr": (0, 5, 0), "hd": (0, 1, 0), "L": ("flat", 0.11, z0 + 0.34, 3.0), "R": ("ball", -0.12, z0 + BALL, -4.0, 14.0), "lh": ("hang", 2, 0.985), "rh": ("hang", 3, 0.985), "lift": {"L": 0.0}},
        {"t": 1.27, "hips": (0.0, 0.955, z0 + 0.34), "hr": (0, 3, 0), "cr": (0, 3, 0), "hd": (0, 0, 0), "L": ("flat", 0.11, z0 + 0.34, 3.0), "R": ("flat", -0.11, z0 + 0.30, -3.0), "lh": ("hang", 2, 0.985), "rh": ("hang", 2, 0.985)},
        {"t": 1.50, "hips": (0.0, 0.96, z0 + 0.33), "hr": (0, 2, 0), "cr": (0, 2, 0), "hd": (0, 0, 0), "L": ("flat", 0.11, z0 + 0.34, 3.0), "R": ("flat", -0.11, z0 + 0.30, -3.0), "lh": ("hang", 2, 0.985), "rh": ("hang", 2, 0.985)},
    ]
    return [dict({"le": HL, "re": HR}, **dict(k, t=k["t"] + t)) for k in ks[first:]]


PL, PR = ("palm", 0.25, 0.46, -14.0), ("palm", -0.25, 0.46, 14.0)
EL, ER = (1.0, 0.25, -0.7), (-1.0, 0.25, -0.7)
FR = ("flat", -0.12, 0.18, -4.0)
DOWN_L, DOWN_R = (0.12, -1.0, 0.5), (-0.12, -1.0, 0.5)
BACK_L = ("ball", 0.10, -0.72, 2.0, 60.0)
LOW = [   # hands down, one foot forward under him, the other leg far behind
    {"t": 0.58, "hips": (0.0, 0.41, -0.08), "hr": (0, 82, 0), "cr": (0, 80, 0), "hd": (0, 42, 0), "L": ("ball", 0.10, -0.76, 2.0, 62.0), "R": ("air", -0.14, 0.17, -0.14, -6.0, 34.0), "lh": PL, "rh": PR, "lk": (0.06, -0.6, 1.0), "rk": (-0.28, -0.05, 1.0), "le": EL, "re": ER, "lift": {"L": 0.02, "R": 0.0}},
    {"t": 0.78, "hips": (-0.01, 0.48, -0.05), "hr": (0, 78, 0), "cr": (0, 78, 0), "hd": (0, 28, 0), "L": BACK_L, "R": FR, "lh": PL, "rh": PR, "lk": (0.04, -0.3, 1.0), "rk": (-0.08, 0.3, 1.0), "le": EL, "re": ER, "lift": {"R": 0.02, "L": 0.01}},
    {"t": 0.83, "hips": (-0.012, 0.492, -0.04), "hr": (0, 77, 0), "cr": (0, 78, 0), "hd": (0, 26, 0), "L": BACK_L, "R": FR, "lh": PL, "rh": PR, "lk": (0.03, -0.2, 1.0), "rk": (-0.08, 0.3, 1.0), "le": EL, "re": ER},
    {"t": 0.95, "hips": (-0.02, 0.54, -0.01), "hr": (0, 72, 0), "cr": (0, 70, 0), "hd": (0, 20, 0), "L": BACK_L, "R": FR, "lh": ("free", 0.0, -0.06, 0.47), "rh": ("free", 0.0, -0.06, 0.47), "le": EL, "re": ER},
]
FRONT = [
    {"t": 0.0, "hips": (0, 0.125, 0), "hr": (0, 89, 0), "cr": (0, 84, 0), "hd": (0, 60, 0), "L": ("top", 0.10, -0.885, 0.0), "R": ("top", -0.10, -0.885, 0.0), "lh": PL, "rh": PR, "le": (1.0, 0.8, -0.5), "re": (-1.0, 0.8, -0.5), "lk": DOWN_L, "rk": DOWN_R},
    {"t": 0.28, "hips": (0, 0.19, -0.02), "hr": (0, 84, -8), "cr": (0, 60, -4), "hd": (0, 26, 0), "L": ("ball", 0.10, -0.95, 0.0, 74.0), "R": ("ball", -0.11, -0.94, 0.0, 74.0), "lh": PL, "rh": PR, "le": (1.0, 0.5, -0.7), "re": (-1.0, 0.5, -0.7), "lk": DOWN_L, "rk": DOWN_R},
    {"t": 0.43, "hips": (0.02, 0.30, -0.06), "hr": (0, 85, -20), "cr": (0, 70, -8), "hd": (0, 34, 0), "L": ("ball", 0.10, -0.88, 0.0, 68.0), "R": ("air", -0.20, 0.19, -0.50, -8.0, 58.0), "lh": PL, "rh": PR, "le": (1.0, 0.4, -0.7), "re": (-1.0, 0.4, -0.7), "lk": DOWN_L, "rk": (-0.7, -0.3, 0.8), "lift": {"L": 0.0, "R": 0.0}},
] + LOW + lunge(0.78, 0.18, -0.72)

# ... the hard way: on to one knee first, both hands on the other, and up over it
KN = ("ball", 0.12, -0.34, 4.0, 80.0)
KNEEL = [
    FRONT[0], FRONT[1], FRONT[2],
    {"t": 0.58, "hips": (0.02, 0.48, -0.12), "hr": (0, 84, 0), "cr": (0, 78, 0), "hd": (0, 40, 0), "L": ("ball", 0.11, -0.60, 2.0, 78.0), "R": ("air", -0.14, 0.17, -0.18, -6.0, 34.0), "lh": PL, "rh": PR, "lk": (0.14, -0.8, 1.0), "rk": (-0.32, -0.05, 1.0), "le": EL, "re": ER, "lift": {"L": 0.02, "R": 0.0}},
    {"t": 0.66, "hips": (0.015, 0.48, -0.10), "hr": (0, 80, 0), "cr": (0, 80, 0), "hd": (0, 40, 0), "L": ("ball", 0.115, -0.50, 2.0, 80.0), "R": ("air", -0.14, 0.14, 0.06, -6.0, 14.0), "lh": PL, "rh": PR, "lk": (0.10, -0.7, 1.0), "rk": (-0.20, 0.1, 1.0), "le": EL, "re": ER, "lift": {"L": 0.015, "R": 0.0}},
    {"t": 0.82, "hips": (0.01, 0.50, -0.03), "hr": (0, 64, 0), "cr": (0, 68, 0), "hd": (0, 34, 0), "L": KN, "R": ("flat", -0.14, 0.24, -5.0), "lh": ("free", -0.06, -0.10, 0.44), "rh": ("free", -0.02, -0.10, 0.44), "lk": (0.04, -0.5, 1.0), "rk": (-0.08, 0.3, 1.0), "le": EL, "re": ER, "lift": {"L": 0.02, "R": 0.0}},
    {"t": 1.00, "hips": (0.0, 0.53, 0.05), "hr": (0, 40, 0), "cr": (0, 46, 0), "hd": (0, 22, 0), "L": KN, "R": ("flat", -0.14, 0.24, -5.0), "lh": ("knee", "Right", 0.06), "rh": ("knee", "Right", -0.04), "lk": (0.04, -0.2, 1.0), "rk": (-0.08, 0.3, 1.0), "le": EL, "re": ER},
    {"t": 1.17, "hips": (-0.02, 0.63, 0.09), "hr": (0, 42, 0), "cr": (0, 48, 0), "hd": (0, 14, 0), "L": ("ball", 0.12, -0.34, 4.0, 74.0), "R": ("flat", -0.14, 0.24, -5.0), "lh": ("hang", 22, 0.95), "rh": ("knee", "Right", -0.04), "le": EL, "re": ER},
    {"t": 1.32, "hips": (-0.03, 0.745, 0.13), "hr": (0, 38, 0), "cr": (0, 40, 0), "hd": (0, 9, 0), "L": ("ball", 0.12, -0.34, 4.0, 72.0), "R": ("flat", -0.14, 0.24, -5.0), "lh": ("hang", 12, 0.975), "rh": ("knee", "Right", -0.04), "le": HL, "re": ER},
] + [dict(k, R=("flat", -0.14, 0.24, -5.0)) if k["R"][0] == "flat" and k["R"][2] < 0.4 else (dict(k, R=("ball", -0.14, 0.24 + BALL, -5.0, 14.0)) if k["R"][0] == "ball" else k) for k in lunge(0.87, 0.24, -0.34, 2)]

SIDE = [
    {"t": 0.0, "hips": (0, 0.165, 0), "hr": (0, 90, -82), "cr": (0, 84, -76), "hd": (0, 78, -70), "L": ("rot", -0.22, 0.06, -0.74, -25.0, 90.0, -90.0), "R": ("rot", -0.30, 0.15, -0.66, -25.0, 84.0, -84.0), "lh": ("palm", -0.10, 0.64, 40.0), "rh": ("palm", -0.36, 0.36, 60.0),
     "lk": (-1, 0.15, 0.4), "rk": (-1, 0.3, 0.5), "le": (0.9, 0.65, -0.2), "re": (-0.5, 1.0, -0.4)},
    {"t": 0.32, "hips": (0.03, 0.22, -0.03), "hr": (0, 86, -42), "cr": (0, 66, -34), "hd": (0, 44, -18), "L": ("ball", 0.08, -0.78, -14.0, 82.0), "R": ("air", -0.24, 0.17, -0.52, -20.0, 66.0), "lh": ("palm", 0.18, 0.50, 0.0), "rh": ("palm", -0.30, 0.46, 25.0),
     "lk": (-0.6, -0.2, 1.0), "rk": (-0.8, 0.1, 1.0), "le": (1.0, 0.4, -0.5), "re": (-1.0, 0.6, -0.5)},
] + [dict(LOW[0], lk=(-0.12, -0.5, 1.0))] + [dict(LOW[1], lk=(-0.03, -0.3, 1.0))] + LOW[2:] + lunge(0.78, 0.18, -0.72)

KNEE_L = ("ball", 0.12, 0.07, 4.0, 78.0)
FB = ("flat", -0.15, 0.60, -5.0)
BL = ("palm", 0.42, -0.20, -50.0)
BH = ("palm", 0.36, 0.38, -20.0)
KH = ("knee", "Right", 0.0)
# (cr: leaning over the left hand: the lean's way, how far, and turned back to where he looks)
BACK = [
    {"t": 0.0, "hips": (0, 0.12, 0), "hr": (0, -88, 0), "cr": (0, -84, 0), "hd": (0, -72, 0), "L": ("flat", 0.14, 0.60, 6.0), "R": ("flat", -0.15, 0.60, -6.0), "lh": ("palm", 0.40, -0.18, -60.0), "rh": ("palm", -0.40, -0.10, 60.0),
     "lk": (0.15, 1.0, 0.5), "rk": (-0.15, 1.0, 0.5), "le": (1.0, 0.4, -0.2), "re": (-1.0, 0.4, -0.2)},
    {"t": 0.54, "hips": (0.01, 0.12, 0.01), "hr": (-4, -58, 6), "cr": (-8, -24, 8), "hd": (-4, 6, 0), "L": ("rot", 0.12, 0.10, 0.46, 24.0, -8.0, 0.0), "R": FB, "lh": BL, "rh": ("free", 0.06, -0.10, 0.45),
     "lk": (0.35, 1.0, 0.4), "rk": (-0.15, 1.0, 0.5), "le": (0.8, 0.0, -0.8), "re": (-0.6, -0.5, -0.4)},
    {"t": 0.9667, "fold": "L", "hips": (0.03, 0.14, 0.09), "hr": (-10, -8, 4), "cr": (30, 26, -42), "hd": (-6, 18, 0), "L": ("rot", 0.00, 0.10, 0.18, 50.0, 20.0, -50.0), "R": FB, "lh": BH, "rh": ("at", -0.24, 0.47, 0.68),
     "lk": (0.22, 0.60, 0.8), "rk": (-0.1, 1.0, 0.5), "le": (1.0, 0.1, -0.5), "re": (-0.8, -0.35, -0.5), "lift": {"L": 0.03}},
    {"t": 1.20, "fold": "L", "hips": (0.04, 0.255, 0.22), "hr": (-4, 14, 0), "cr": (16, 50, -24), "hd": (-5, 28, 0), "L": ("rot", 0.08, 0.14, 0.22, 34.0, 33.0, -32.0), "R": FB, "lh": BH, "rh": ("at", -0.24, 0.43, 0.90),
     "lk": (-0.24, -0.50, 1.0), "rk": (-0.1, 0.9, 0.7), "le": (1.0, 0.15, -0.5), "re": (-0.8, -0.35, -0.5), "lift": {"L": 0.02}},
    {"t": 1.3667, "hips": (0.02, 0.425, 0.36), "hr": (-4, 34, 0), "cr": (2, 58, -8), "hd": (-4, 32, 0), "L": ("rot", 0.11, 0.18, 0.16, 12.0, 61.0, -8.0), "R": FB, "lh": ("free", 0.04, -0.12, 0.45), "rh": ("at", -0.22, 0.52, 0.90),
     "lk": (0.10, -0.45, 0.85), "rk": (-0.10, 0.6, 1.0), "le": (1.0, 0.2, -0.5), "re": (-0.8, -0.35, -0.5), "lift": {"L": 0.01}},
    {"t": 1.50, "hips": (0.01, 0.52, 0.41), "hr": (-3, 42, 0), "cr": (-4, 58, 0), "hd": (-2, 22, 0), "L": KNEE_L, "R": FB, "lh": ("hang", 14, 0.96), "rh": KH, "lk": (0.06, -0.2, 1.0), "rk": (-0.08, 0.4, 1.0), "le": HL, "re": ER},
    {"t": 1.61, "hips": (-0.02, 0.63, 0.46), "hr": (0, 43, 0), "cr": (0, 50, 0), "hd": (0, 12, 0), "L": KNEE_L, "R": FB, "lh": ("hang", 10, 0.97), "rh": KH, "le": HL, "re": ER},
    {"t": 1.72, "hips": (-0.03, 0.735, 0.485), "hr": (0, 38, 0), "cr": (0, 41, 0), "hd": (0, 8, 0), "L": ("ball", 0.12, 0.07, 4.0, 72.0), "R": FB, "lh": ("hang", 8, 0.975), "rh": ("hang", 30, 0.95), "le": HL, "re": HR},
] + [dict(k, R=FB) if k["R"][0] == "flat" and k["R"][2] < 0.8 else (dict(k, R=("ball", -0.15, 0.60 + BALL, -5.0, 14.0)) if k["R"][0] == "ball" else k) for k in lunge(1.25, 0.60, 0.07, 2)]
# (people take 0.7 to 1.1 s to sit up)

CLIPS = [("front", FRONT, 1.38), ("kneel", KNEEL, 1.48), ("side", SIDE, 1.38), ("back", BACK, 1.86)]


def sheet(path):
    from PIL import Image, ImageDraw
    W, H, S = 150, 150, 105
    rows = []
    for name, keys, go in CLIPS:
        tt, q, hip, J = make(keys, keys[-1]["t"])
        for view in ("side", "front"):
            im = Image.new("RGB", (W * 14, H), (245, 245, 240)); d = ImageDraw.Draw(im)
            for k in range(14):
                f = int(round(k * 0.15 * FPS))
                if f >= len(tt): break
                o = np.array([0, 0, 0.0])
                def pt(p):
                    u = (p[2] - 0.0) if view == "side" else -p[0]
                    return (k * W + W / 2 + (u - (0.0 if view == "front" else 0.0)) * S * 0.82, H - 14 - p[1] * S * 1.05)
                d.line([(k * W, H - 14), (k * W + W, H - 14)], fill=(180, 180, 180))
                g = lambda n: J[f, CORE.index(n)]
                for a, b, c in [("Hips", "UpperChest", (40, 40, 40)), ("UpperChest", "Head", (40, 40, 40))] + [(s + x, s + y, (200, 60, 40) if s == "Left" else (40, 90, 200)) for s in ("Left", "Right") for x, y in
                        (("UpperArm", "LowerArm"), ("LowerArm", "Hand"), ("UpperLeg", "LowerLeg"), ("LowerLeg", "Foot"), ("Foot", "Toes"))] + [("LeftUpperLeg", "RightUpperLeg", (90, 90, 90)), ("LeftUpperArm", "RightUpperArm", (90, 90, 90))]:
                    d.line([pt(g(a)), pt(g(b))], fill=c, width=4 if a in ("Hips",) else 3)
                h = g("Head") + Rot.from_quat(q[f, CORE.index("Head")]).apply([0, 0.09, 0.03]); x, y = pt(h); d.ellipse([x - 9, y - 9, x + 9, y + 9], outline=(40, 40, 40), width=2)
                d.text((k * W + 3, 2), "%s %.2f%s" % (name, k * 0.15, " go" if abs(tt[f] - go) < 0.08 else ""), fill=(0, 0, 0))
            rows.append(im)
    out = Image.new("RGB", (W * 14, H * len(rows)))
    for i, r in enumerate(rows): out.paste(r, (0, i * H))
    out.save(path, quality=88)
    print(path, out.size)


def main():
    a = sys.argv[1:]
    if "--sheet" in a:
        i = a.index("--sheet"); sheet(a[i + 1]); del a[i:i + 2]
        if not a: return
    out = []
    for name, keys, go in CLIPS:
        tt, q, hip, J = make(keys, keys[-1]["t"])
        for tag in ("", "_m"):
            qq, hh = (q, hip / LEG) if tag == "" else mirror_q(q, hip / LEG)
            out.append({"name": name + tag, "fps": FPS, "n": len(qq), "go": int(round(go * FPS)), "hip": np.round(hh, 4).tolist(), "q": [np.round(f.reshape(-1), 4).tolist() for f in qq]})
        d = np.degrees(2 * np.arccos(np.clip(np.abs(np.sum(q[1:] * q[:-1], 2)), 0, 1))) * FPS
        top = sorted(((d[:, j].max(), CORE[j], int(d[:, j].argmax())) for j in range(len(CORE))), reverse=True)[:5]
        kn = np.linalg.norm((J[:, CORE.index("LeftLowerLeg")] - J[:, CORE.index("RightLowerLeg")])[:, [0]], axis=1)
        print("%s: %d pictures, fastest %s; knees apart at most %.2f while the hips are 0.3 to 0.6 m up" % (name, len(q), ["%s %.0f @%.2f" % (n, v, f / FPS) for v, n, f in top], kn[(hip[:, 1] > .3) & (hip[:, 1] < .6)].max()))
    OUT = a[0] if a else os.path.join(ROOT, "game", "anim", "getups.json")
    json.dump({"bones": CORE, "clips": out}, open(OUT, "w"), separators=(",", ":"))
    print(len(out), "clips,", os.path.getsize(OUT) // 1000, "kB")


if __name__ == "__main__":
    main()
