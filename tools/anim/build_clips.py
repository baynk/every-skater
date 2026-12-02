"""Tracked real skating -> pose curves the game can play (game/anim/clips.json).

    .venv/bin/python -I tools/anim/build_clips.py

Only footage with an open licence goes in (refs/clips/README.md); every clip carries its source and licence.
Rider space of the game: +X to the rider's right of travel (toe side for a regular rider), +Y up, -Z along travel.
The tracking has X along travel, Y up, Z to the right, so game = (z, y, -x). Index 0 is the front (left) side.

Per frame: hips = middle of the hip joints: x and z from the middle between the ankles, y above the ankle's height on
the deck (metres of a rider whose leg is LEG long); qh, qc, qd = hips, chest, head against a T-pose facing +Z;
ua, la = upper and lower arm directions in chest space, x outward; foot = sole centre x, height over the deck, z, toe
yaw (0 = toes to +X, + = toward the nose), pitch, roll in degrees; on = foot on the deck; board = pitch, yaw, roll,
height over rolling, flip, spin.
"""
import json
import os

import numpy as np
from scipy.interpolate import Akima1DInterpolator, PchipInterpolator
from scipy.ndimage import gaussian_filter1d, median_filter

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TRACK = os.path.join(ROOT, "research", "track")
OUT = os.path.join(ROOT, "game", "anim", "clips.json")
FPS = 60
LEG = 0.436 + 0.425          # thigh + shank of the tracked skeleton
ANK = 0.085
SOLE_SHIFT = 0.035           # the ankle sits this far behind the middle of the sole


def credit(seg):
    """(licence, source) as the segment carries them; footage without an open licence never gets in."""
    c = seg["source"].get("credit") or {}
    if seg["source"].get("open_licence") is not True or not c.get("licence"):
        raise SystemExit(seg["name"] + ": no open licence, not for the game")
    return c["licence"], "%s, %s, %s" % (c["title"], c["author"], c["page"])


# name: (segment, t0, t1, {event: time in the segment}, options)
CUTS = {
    "ollie_a": ("ollie_c2", 0.0, 1.5417, {"low": 0.1667, "extend": 0.2917, "pop": 0.5417, "apex": 0.80, "touch": 0.9792, "land_low": 1.2083}, {}),
    "ollie_hi": ("par_barrel2", 0.0, 1.44, {"low": 0.06, "extend": 0.14, "pop": 0.34, "apex": 0.60, "touch": 0.88, "land_low": 1.12, "up": 1.44}, {}),
    "kickflip": ("kickflip_c", 0.0, 1.9583, {"low": 0.0417, "extend": 0.1667, "pop": 0.4167, "feet_off": 0.50, "apex": 0.667, "catch": 0.7917, "touch": 0.8958, "land_low": 1.0417, "up": 1.3333}, {}),
    "shove": ("shoveit_c", 0.34, 2.48, {"start": 0.36, "low": 0.88, "extend": 1.0, "pop": 1.22, "feet_off": 1.24, "apex": 1.40, "catch": 1.52, "touch": 1.60, "land_low": 1.80, "up": 2.20}, {}),
    "push": ("kenya_push", 0.0, 0.9, {"swing": 0.2, "pass": 0.4, "plant": 0.55, "toe_off": 0.7167, "recover": 0.9}, {}),
    "manual": ("kenya_manual", 1.4, 2.5, {"start": 1.4, "lock": 1.5, "hold": 1.85, "end": 2.4}, {}),
    "flip_manual": ("kenya_manual", 0.7, 1.43, {"low": 0.70, "extend": 0.80, "pop": 0.95, "feet_off": 1.033, "catch": 1.317, "touch": 1.367}, {}),
    "drop_land": ("kenya_manual", 2.5, 3.2, {"touch": 2.70, "land_low": 2.8333}, {}),
    "grind50": ("par_static_ledge", 1.22, 2.16, {"lock": 1.30, "low": 1.44, "hold": 1.62, "end": 2.06}, {"lean_fix": True}),
    "land_turn": ("par_ledge_land", 0.0, 1.24, {"touch": 0.02, "land_low": 0.24, "up": 0.84}, {"lean_fix": True}),
    "roll": ("kickflip_c", 1.2917, 1.9583, {}, {}),
    "crouch": ("kenya_manual", 0.0, 0.80, {"start": 0.267, "low": 0.70}, {}),
    "ollie_b": ("ollie_c1", 0.28, 1.12, {"pop": 0.37, "apex": 0.60, "touch": 0.81, "land_low": 1.00}, {}),
    "kick_b": ("man_kf", 0.85, 1.83, {"low": 0.93, "extend": 1.13, "pop": 1.25, "feet_off": 1.33, "apex": 1.46, "catch": 1.70, "touch": 1.75}, {"smooth": 0.03}),
    "heel": ("nis5_heel", 0.0, 1.46, {"low": 0.10, "pop": 0.43, "feet_off": 0.50, "apex": 0.70, "catch": 0.90, "touch": 1.18, "land_low": 1.40}, {"smooth": 0.03}),
    "varial": ("man_vkf", 0.80, 2.20, {"low": 0.87, "extend": 1.04, "pop": 1.17, "feet_off": 1.24, "apex": 1.40, "catch": 1.57, "touch": 1.64, "land_low": 1.74, "up": 2.14}, {"smooth": 0.03}),
    "tre": ("gos_tre", 1.00, 2.60, {"low": 1.13, "extend": 1.33, "pop": 1.55, "feet_off": 1.60, "apex": 1.76, "catch": 1.96, "touch": 2.00, "land_low": 2.13, "up": 2.46}, {"smooth": 0.03}),
    # on an edge. `yaw: hold` turns the whole body back by what the board is turned against the travel there, so that the
    # game can turn it by what its own board is turned; what is twisted between feet, hips and shoulders stays in it
    "g_rus50": ("rus_kf50", 1.12, 1.52, {"lock": 1.18, "hold": 1.30, "end": 1.46}, {"smooth": 0.03}),
    "g_dt50": ("dt99_grind", 0.56, 1.10, {"lock": 0.60, "hold": 0.84, "end": 1.08}, {"smooth": 0.03}),
    "g_oda50": ("oda_5050", 0.14, 0.60, {"lock": 0.20, "hold": 0.36, "end": 0.56}, {"smooth": 0.03}),
    "g_feeble": ("tok_a", 1.00, 1.38, {"lock": 1.06, "hold": 1.20, "end": 1.32}, {"smooth": 0.03, "yaw": "hold"}),
    "g_crook": ("fcrook", 0.24, 1.00, {"lock": 0.28, "hold": 0.63, "end": 0.94}, {"smooth": 0.04, "yaw": "hold"}),
    "s_tail": ("rus_tail", 0.0, 0.34, {"lock": 0.0, "hold": 0.06, "end": 0.30}, {"smooth": 0.03, "yaw": "hold"}),
    "s_board": ("vans_bs", 0.46, 0.94, {"lock": 0.52, "hold": 0.66, "end": 0.90}, {"smooth": 0.05, "yaw": "hold"}),
    "s_power": ("fr_slide3", 0.80, 1.60, {"lock": 0.97, "hold": 1.17, "end": 1.37}, {"smooth": 0.05, "yaw": "hold"}),
    "s_power_b": ("fr_slide2", 0.20, 0.80, {"lock": 0.30, "hold": 0.47, "end": 0.74}, {"smooth": 0.05, "yaw": "hold"}),
    # other bodies for the things he does all day: two more pushes, a nose manual, and an edge on the nose and on the tail of the board
    "push_b": ("dp_push", 0.80, 1.80, {"swing": 0.84, "plant": 1.00, "toe_off": 1.30, "recover": 1.72}, {"smooth": 0.03}),
    "push_c": ("iso_push", 0.0, 0.96, {"plant": 0.02, "toe_off": 0.38, "recover": 0.88}, {"smooth": 0.03}),
    "n_man": ("ilo_nm", 0.0, 1.64, {"start": 0.0, "lock": 0.06, "hold": 0.76, "end": 1.58}, {"smooth": 0.03}),
    "g_five": ("rus_5050", 0.0, 0.34, {"lock": 0.02, "hold": 0.16, "end": 0.32}, {"smooth": 0.03, "yaw": "hold"}),
    "g_nose": ("tok_c_grind", 0.14, 0.50, {"lock": 0.18, "hold": 0.30, "end": 0.48}, {"smooth": 0.03, "yaw": "hold"}),
    "s_nose": ("pa2_fsnose", 0.70, 1.06, {"lock": 0.76, "hold": 0.88, "end": 1.02}, {"smooth": 0.03, "yaw": "hold"}),
}


AIR = [("low", 30, 22), ("extend", 32, 24), ("pop", 42, 36), ("apex", 50, 48), ("touch", 42, 38), ("land_low", 28, 24)]
GAZE = {
    "ollie_a": AIR + [(1.5417, 18, 12)],
    "ollie_hi": AIR + [("up", 16, 10)],
    "kickflip": [("low", 32, 24), ("pop", 44, 38), ("apex", 52, 52), ("catch", 50, 50), ("touch", 42, 38), ("land_low", 28, 26), ("up", 18, 12)],
    "shove": [("start", 18, 10), ("low", 32, 24), ("pop", 44, 38), ("apex", 52, 52), ("catch", 50, 50), ("touch", 42, 38), ("land_low", 28, 26), ("up", 18, 12)],
    "push": [("swing", 8, 5), ("plant", 10, 9), ("toe_off", 8, 6), ("recover", 10, 5)],
    "manual": [("start", 16, 22), (2.5, 12, 18)],
    "flip_manual": [("low", 30, 24), ("pop", 44, 40), ("catch", 46, 46), ("touch", 30, 34)],
    "drop_land": [(2.5, 16, 24), ("touch", 24, 30), ("land_low", 24, 24), (3.2, 18, 12)],
    "grind50": [("lock", 24, 32), ("low", 18, 24), ("end", 14, 20)],
    "land_turn": [("touch", 36, 34), ("land_low", 28, 24), ("up", 16, 10)],
    "roll": [(1.2917, 20, 14), (1.9583, 14, 9)],
    "crouch": [("start", 14, 9), ("low", 30, 22)],
    "ollie_b": AIR[2:],
    "kick_b": [("low", 32, 24), ("pop", 44, 38), ("apex", 52, 52), ("catch", 48, 48), ("touch", 40, 36)],
    "heel": [("low", 30, 22), ("pop", 44, 36), ("apex", 52, 50), ("catch", 46, 46), ("touch", 34, 32), ("land_low", 24, 20)],
    "varial": [("low", 32, 24), ("pop", 44, 38), ("apex", 52, 52), ("catch", 50, 50), ("touch", 42, 38), ("land_low", 28, 26), ("up", 18, 12)],
    "tre": [("low", 32, 24), ("pop", 44, 38), ("apex", 54, 52), ("catch", 50, 50), ("touch", 42, 38), ("land_low", 28, 26), ("up", 18, 12)],
    "g_rus50": [("lock", 22, 30), ("hold", 14, 22), ("end", 12, 24)],
    "g_dt50": [("lock", 22, 30), ("hold", 14, 22), ("end", 12, 24)],
    "g_oda50": [("lock", 22, 30), ("hold", 14, 22), ("end", 12, 24)],
    "g_feeble": [("lock", 24, 30), ("hold", 16, 24), ("end", 12, 24)],
    "g_crook": [("lock", 24, 34), ("hold", 16, 28), ("end", 12, 26)],
    "s_tail": [("lock", 8, 24), ("hold", 6, 20), ("end", 10, 22)],
    "s_board": [("lock", 6, 28), ("hold", 2, 20), ("end", 8, 24)],
    "s_power": [("lock", 8, 16), ("hold", 2, 14), ("end", 6, 12)],
    "s_power_b": [("lock", 8, 16), ("hold", 2, 14), ("end", 6, 12)],
    "push_b": [("swing", 8, 6), ("plant", 10, 9), ("toe_off", 8, 6), ("recover", 10, 5)],
    "push_c": [("plant", 10, 8), ("toe_off", 8, 6), ("recover", 12, 5)],
    "n_man": [("start", 14, 24), ("hold", 12, 18), ("end", 10, 22)],
    "g_five": [("lock", 22, 30), ("hold", 16, 22), ("end", 12, 24)],
    "g_nose": [("lock", 22, 32), ("hold", 16, 26), ("end", 12, 24)],
    "s_nose": [("lock", 8, 26), ("hold", 4, 20), ("end", 8, 22)],
}


def game(v):
    v = np.asarray(v, float)
    return np.stack([v[..., 2], v[..., 1], -v[..., 0]], -1)


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def mat_to_quat(M):
    """Rotation matrices (n,3,3) to x,y,z,w, sign kept continuous."""
    out = []
    for m in M:
        t = np.trace(m)
        if t > 0:
            s = np.sqrt(t + 1.0) * 2
            q = [(m[2, 1] - m[1, 2]) / s, (m[0, 2] - m[2, 0]) / s, (m[1, 0] - m[0, 1]) / s, 0.25 * s]
        else:
            i = int(np.argmax(np.diag(m)))
            j, k = (i + 1) % 3, (i + 2) % 3
            s = np.sqrt(max(1e-12, 1.0 + m[i, i] - m[j, j] - m[k, k])) * 2
            q = [0, 0, 0, 0]
            q[i] = 0.25 * s
            q[j] = (m[j, i] + m[i, j]) / s
            q[k] = (m[k, i] + m[i, k]) / s
            q[3] = (m[k, j] - m[j, k]) / s
        q = np.array(q)
        q /= np.linalg.norm(q)
        if out and np.dot(out[-1], q) < 0:
            q = -q
        out.append(q)
    return np.array(out)


def qrot(q, v):
    """Rotate v by q (x,y,z,w), both (n,·)."""
    u, w = q[..., :3], q[..., 3:]
    t = 2 * np.cross(u, v)
    return v + w * t + np.cross(u, t)


def qconj(q):
    return q * np.array([-1, -1, -1, 1.0])


def frame(left, up):
    x = unit(left)
    z = unit(np.cross(x, up))
    y = np.cross(z, x)
    return np.stack([x, y, z], -1)          # columns


def smooth(a, sigma_s):
    return a if sigma_s <= 0 else gaussian_filter1d(a, sigma_s * FPS, axis=0, mode="nearest")


def trunk(J):
    """Hips and chest. From the side the bend of the back in depth is a guess of the fit, the lean from hips to neck is
    not: each gets half of its own measured direction and half of that lean, the chest a little more of it."""
    lean = unit(J["neck"] - J["pelvis"])
    up_h = unit(unit(J["spine"] - J["pelvis"]) * 0.55 + lean * 0.45)
    up_c = unit(unit(J["neck"] - J["spine"]) * 0.45 + lean * 0.55)
    qh = mat_to_quat(frame(J["hip_l"] - J["hip_r"], up_h))
    qc = mat_to_quat(frame(J["shoulder_l"] - J["shoulder_r"], up_c))
    return qh, qc


def gaze(keys, ev, t0, tt):
    """Where the rider looks: (event or time, degrees off the travel direction toward the toe side, degrees down).
    The tracked heads are too noisy (20 degrees and more), and looking is a decision, not a measurement."""
    ts, yaw, pit = [], [], []
    for k, y, p in keys:
        ts.append(ev[k] if isinstance(k, str) else k)
        yaw.append(y)
        pit.append(p)
    if len(ts) == 1:
        ts.append(ts[0] + 1.0)
        yaw.append(yaw[0])
        pit.append(pit[0])
    t = np.clip(tt, ts[0], ts[-1])
    y = smooth(PchipInterpolator(ts, yaw)(t), 0.03)
    p = smooth(PchipInterpolator(ts, pit)(t), 0.03)
    a, b = np.radians(180.0 - y) / 2, np.radians(p) / 2
    z = 0 * a
    q = qmul(np.stack([z, np.sin(a), z, np.cos(a)], -1), np.stack([np.sin(b), z, z, np.cos(b)], -1))
    for n in range(1, len(q)):
        if np.dot(q[n], q[n - 1]) < 0:
            q[n] = -q[n]
    return q


def qmul(a, b):
    av, aw, bv, bw = a[..., :3], a[..., 3:], b[..., :3], b[..., 3:]
    return np.concatenate([aw * bv + bw * av + np.cross(av, bv), aw * bw - np.sum(av * bv, -1, keepdims=True)], -1)


def load(seg):
    return json.load(open(os.path.join(TRACK, seg + ".json")))


def resample(seg, t0, t1, opts):
    fr = seg["frames"]
    t = np.array([f["t"] for f in fr])
    tt = np.arange(int(np.ceil((t1 - t0) * FPS - 1e-6)) + 1) / FPS + t0
    tt = np.minimum(tt, t[-1])
    names = list(fr[0]["joints"].keys())
    J = {}
    for n in names:
        p = game([f["joints"][n] for f in fr])
        J[n] = Akima1DInterpolator(t, p, axis=0)(np.clip(tt, t[0], t[-1]))
        J[n] = smooth(J[n], opts.get("smooth", 0.0 if seg["grade"] == "A" else 0.022))
    B = {}
    for k in ("pitch", "yaw", "roll", "height", "flip", "spin"):
        v = np.array([float((f["board"] or {}).get(k) or 0.0) for f in fr])
        B[k] = PchipInterpolator(t, v)(np.clip(tt, t[0], t[-1]))
    on = {}
    for side, key in ((0, "front"), (1, "back")):
        v = np.array([1.0 if f["foot_contact"].get(key) else 0.0 for f in fr])
        on[side] = (np.interp(tt, t, v) > 0.5).astype(int)
    return tt, J, B, on


def unturn(J, yaw, tt, ev, opts):
    """The body as it stands on the board, whatever the board's yaw against the travel: `hold` takes one yaw for the whole
    cut (a board on an edge does not turn), `follow` the yaw of every moment (a board that turns in the air)."""
    y = np.unwrap(np.radians(yaw))
    if opts["yaw"] == "hold":
        k = np.abs(tt - ev["hold"]) < 0.06
        y = np.full(len(tt), np.mean(y[k]))
    else:
        y = smooth(y, 0.04)
    c, s = np.cos(-y), np.sin(-y)
    out = {}
    for n, p in J.items():
        out[n] = np.stack([p[:, 0] * c + p[:, 2] * s, p[:, 1], -p[:, 0] * s + p[:, 2] * c], -1)
    return out


def build(name):
    segname, t0, t1, ev, opts = CUTS[name]
    seg = load(segname)
    tt, J, B, on = resample(seg, t0, t1, opts)
    if opts.get("lean_fix"):
        # this camera reads the trunk leaning 36 degrees to the tail: turn everything above the hips back toward upright
        lean = np.radians(22.0)
        c, s = np.cos(lean), np.sin(lean)
        R = np.array([[1, 0, 0], [0, c, -s], [0, s, c]])      # about game X: +z (tail) back toward -z
        up_names = ["spine", "chest", "neck", "head", "head_top", "nose", "shoulder_l", "elbow_l", "wrist_l", "hand_l", "shoulder_r", "elbow_r", "wrist_r", "hand_r"]
        tilt = np.mean((J["neck"] - J["pelvis"])[:, 2])
        R2 = R if tilt < 0 else R.T
        for n in up_names:
            J[n] = J["pelvis"] + (J[n] - J["pelvis"]) @ R2.T
    if opts.get("yaw"):
        J = unturn(J, B["yaw"], tt, ev, opts)
    qh, qc = trunk(J)
    qd = gaze(GAZE[name], ev, t0, tt)
    mid = 0.5 * (J["ankle_l"] + J["ankle_r"])
    pel = 0.5 * (J["hip_l"] + J["hip_r"])
    hips = np.stack([pel[:, 0] - mid[:, 0], pel[:, 1] - ANK, pel[:, 2] - mid[:, 2]], -1)
    arms = {}
    for i, s in enumerate(("l", "r")):
        sg = np.array([1.0 if s == "l" else -1.0, 1.0, 1.0])
        arms["ua%d" % i] = unit(qrot(qconj(qc), J["elbow_" + s] - J["shoulder_" + s])) * sg
        arms["la%d" % i] = unit(qrot(qconj(qc), J["wrist_" + s] - J["elbow_" + s])) * sg
    feet = {}
    for i, s in enumerate(("l", "r")):
        f = unit(J["toe_" + s] - J["heel_" + s])
        yaw = np.degrees(np.arctan2(f[:, 0], f[:, 2])) - 90.0          # turn about Y that takes +Z to the toes, less 90
        yaw = (yaw + 180.0) % 360.0 - 180.0
        pitch = np.degrees(np.arcsin(np.clip(f[:, 1], -1, 1)))
        up = unit(J["ankle_" + s] - J["heel_" + s])
        sole = J["ankle_" + s] - np.array([0, ANK, 0]) + np.stack([f[:, 0], 0 * f[:, 0], f[:, 2]], -1) * SOLE_SHIFT
        feet["foot%d" % i] = np.stack([sole[:, 0], sole[:, 1], sole[:, 2], yaw, pitch, 0 * yaw], -1)
    lic, src = credit(seg)
    r = lambda a, k=4: np.round(a, k).tolist()
    return {
        "segment": segname, "grade": seg["grade"], "licence": lic, "source": src, "mirrored": bool(seg["mirrored"]),
        "t0": t0, "t1": t1, "events": {k: round(v - t0, 4) for k, v in ev.items()},
        "hips": r(hips), "qh": r(qh, 5), "qc": r(qc, 5), "qd": r(qd, 5),
        "ua0": r(arms["ua0"]), "la0": r(arms["la0"]), "ua1": r(arms["ua1"]), "la1": r(arms["la1"]),
        "foot0": r(feet["foot0"], 3), "foot1": r(feet["foot1"], 3), "on0": on[0].tolist(), "on1": on[1].tolist(),
        "board": r(np.stack([B[k] for k in ("pitch", "yaw", "roll", "height", "flip", "spin")], -1), 3),
        "body": not opts.get("lean_fix", False) and not opts.get("smooth"),
    }


def rebuild_error(c, seg, fps):
    """The neck put back over the hips from the stored rotations, and each hand against its own shoulder, against the
    tracked joints (m). Shoulders are left out: they slide on the chest, and the game's rig moves its collar bones by its
    own rule."""
    opts = CUTS[[k for k, v in CUTS.items() if v[0] == c["segment"] and abs(v[1] - c["t0"]) < 1e-6][0]][4]
    tt, J, B, _ = resample(seg, c["t0"], c["t1"], opts)
    if opts.get("yaw"):
        J = unturn(J, B["yaw"], tt, {k: v + c["t0"] for k, v in c["events"].items()}, opts)
    qh, qc = np.array(c["qh"]), np.array(c["qc"])
    n = len(qh)
    ln = lambda a, b: np.mean(np.linalg.norm(J[a] - J[b], axis=1))
    pel = 0.5 * (J["hip_l"] + J["hip_r"])
    neck = pel + qrot(qh, np.tile([0, ln("pelvis", "spine"), 0.0], (n, 1))) + qrot(qc, np.tile([0, ln("spine", "neck"), 0.0], (n, 1)))
    off = neck - J["neck"]
    if "side" in seg["view"].split(",")[0] and "three quarter" not in seg["view"]:
        off = off[:, 1:]                      # seen from the side: what lies in depth was a guess to begin with
    errs = [np.linalg.norm(off, axis=1)]
    for i, s in enumerate(("l", "r")):
        m = np.array([1.0 if s == "l" else -1.0, 1, 1])
        e = qrot(qc, np.array(c["ua%d" % i]) * m) * ln("shoulder_" + s, "elbow_" + s)
        w = e + qrot(qc, np.array(c["la%d" % i]) * m) * ln("elbow_" + s, "wrist_" + s)
        errs.append(np.linalg.norm(e - (J["elbow_" + s] - J["shoulder_" + s]), axis=1))
        errs.append(np.linalg.norm(w - (J["wrist_" + s] - J["shoulder_" + s]), axis=1))
    return np.concatenate(errs)


def main():
    out = {"fps": FPS, "leg": LEG, "clips": {}}
    for name in CUTS:
        out["clips"][name] = build(name)
    with open(OUT, "w") as f:
        json.dump(out, f, separators=(",", ":"))
    print("wrote", OUT, os.path.getsize(OUT) // 1024, "kB,", len(out["clips"]), "clips")


if __name__ == "__main__":
    main()
