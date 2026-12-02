"""How people stand and move between tricks, in the measures of game/tests/stance.gd, from tracked skaters (research/track).

    .venv/bin/python -I tools/anim/stance_people.py [--json OUT.json] [--each]      how they stand
    .venv/bin/python -I tools/anim/stance_people.py --travel                        how far hands, shoulders and hips move within 0.35 and 0.7 s
    .venv/bin/python -I tools/anim/stance_people.py --works                         how much of them works while they "stand about" (tests/stance.gd works)
    .venv/bin/python -I tools/anim/stance_people.py --crouch                        how they crouch for a pop, at the lowest

The goals of game/tests/cases/t24_stance.gd come from here. Study-only footage is measured like the rest (it is marked); nothing of
it goes into the game. Tracked joints shake: everything is smoothed over 0.06 s before it is differentiated, as ours is.
"""
import argparse
import json
import math
import os

import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
if not os.path.isdir(os.path.join(ROOT, "research")):
    ROOT = os.path.abspath(os.path.join(ROOT, "..", ".."))
TRACK = os.path.join(ROOT, "research", "track")

UPRIGHT, STRAIGHT, HIP_CM, TRUNK_R, NEAR = 12.0, 160.0, 0.05, 0.15, 0.25
EYE_TRUNK, EYE_KNEES, EYE_HIP, EYE_HAND, EYE_NEAR = 40.0, 90.0, 0.70, 0.15, 0.45
HOLD_DEG, HOLD_T, AHEAD, AHEAD_T, SMOOTH = 4.0, 0.7, 25.0, 0.4, 0.06
HOOK_Y, HOOK_R = 0.22, 0.36
OUT, OUT_UP = 0.7, -35.0
REACH, REACH_UP, REACH_ELB = 0.7, -25.0, 140.0
HANDS_UP, ELBOWS_UP, ELBOW_UP = -25.0, -45.0, -40.0

# what is measured: (segment, from, to); 0, None: all of it
ROLL = [("pa2_easy", 0, None), ("man_easy", 0, None), ("rus_easy", 0, None), ("pa2_flip", 0, 0.6), ("pa2_flip", 2.52, None), ("oda_flip", 0.8, None), ("rus_heel", 1.2, 2.0),
        ("kenya_manual", 0, 0.3), ("kickflip_c", 1.33, None), ("man_vkf", 0, 0.4), ("man_vkf", 2.13, None), ("shoveit_c", 0, 0.4), ("vans_bs", 1.44, None), ("par_ledge_land", 0.84, None),
        ("gos_3shove", 1.93, None), ("gos_bs180rev", 2.13, None), ("gos_bsflip", 2.27, None), ("gos_fbs180", 1.67, None), ("gos_fs180", 2.0, None), ("gos_fs180b", 1.87, None),
        ("gos_fsflip", 1.47, None), ("gos_heel", 2.2, None), ("gos_indy", 2.07, None), ("gos_rev", 2.33, None), ("gos_tre", 2.47, None), ("ilo_hm", 0, 0.5),
        ("ele_rail_ollie", 0, 0.5), ("ele_tailslide", 2.4, None), ("may_carve_flat", 0, 0.88), ("may_pump_roll", 1.0, 1.5), ("may_relax_goofy", 0, None), ("may_lip_dropin", 2.17, None), ("may_stair_land", 1.29, None)]
# riding at something, or low and ready: the run-up, and the roll-in off a bank or a wall
READY = [("pa2_flip", 0.6, 1.0), ("ele_rail_ollie", 0.3, 0.8), ("may_carve_flat", 0, None), ("may_pump_roll", 0, None), ("dt96_ride", 0.06, None), ("may_lip_dropin", 1.8, None), ("ele_man_land", 0, None),
         ("tok_c_in", 0, 0.4), ("tok_a", 0, 0.4), ("rus_kf50", 0, 0.2), ("kenya_manual", 0, 0.7), ("ilo_hm", 0, 0.86), ("iso_carve", 1.4, None), ("fr_slide3", 0, 0.7), ("fr_slide1", 0, 0.45), ("gos_tre", 0, 1.0), ("gos_heel", 0, 0.7), ("gos_fs180", 0, 0.7)]
CARVE = [("pe_carve1", 0, None), ("pe_carve2", 0, None), ("iso_carve", 0, None), ("may_carve_flat", 0.7, None)]
MANUAL = [("kenya_manual", 1.4, 2.5), ("ele_white_man", 1.07, 1.84), ("ele_ledge_man", 0.9, 2.0)]
NOSE = [("ilo_nm", 0, 1.64), ("dp_manual", 0.54, 1.8)]
GRIND = [("dt99_grind", 0.6, 1.08), ("par_static_ledge", 1.3, 2.16), ("ele_rail_ollie", 1.62, 2.09), ("may_white_kf50", 1.07, 1.5), ("oda_5050", 0.2, 0.56), ("rus_5050", 0, 0.5)]
SLIDE = [("may_boardslide", 0.67, 1.97), ("may_boardslide2", 0.79, 1.84), ("ele_tailslide", 1.33, 1.85), ("vans_bs", 0.52, 0.9), ("pa2_fsnose", 0.76, 1.04), ("pa2_ntail", 1.4, 1.69), ("fcrook", 0.28, 0.94), ("ore_red", 0.63, 1.17)]
PSLIDE = [("fr_slide1", 0.45, 1.8), ("fr_slide2", 0.17, 0.97), ("fr_slide3", 0.77, 1.6)]
PUSH = [("dp_push", 0, None), ("iso_push", 0, None), ("pa2_push", 0, None), ("par_push2", 0, None), ("kenya_push", 0, None), ("ele_rail_push", 0, None), ("h8_push3", 0, None)]


def unit(v):
    return v / max(np.linalg.norm(v), 1e-9)


def ang(a, b, c):
    u, v = unit(a - b), unit(c - b)
    return math.degrees(math.acos(max(-1.0, min(1.0, float(u @ v)))))


def seg(p, a, b):
    d = b - a
    u = max(0.0, min(1.0, float((p - a) @ d) / max(float(d @ d), 1e-9)))
    return float(np.linalg.norm(p - (a + d * u)))


def frame(y, x):
    xx = unit(x - y * float(x @ y))
    return np.stack([xx, y, np.cross(xx, y)], axis=1)


def measure(J, fps):
    """One tracked frame. Tracked space: X along travel, Y up, Z to his right (a regular rider's toes)."""
    P = {k: np.array(v, float) for k, v in J.items() if v is not None}
    up, ahead = np.array([0, 1.0, 0]), np.array([1.0, 0, 0])
    pel = (P["hip_l"] + P["hip_r"]) / 2
    tr = unit(P["neck"] - pel)
    f = {"trunk": math.degrees(math.acos(max(-1, min(1, float(tr @ up)))))}
    f["knee_l"], f["knee_r"] = ang(P["hip_l"], P["knee_l"], P["ankle_l"]), ang(P["hip_r"], P["knee_r"], P["ankle_r"])
    f["elb_l"], f["elb_r"] = ang(P["shoulder_l"], P["elbow_l"], P["wrist_l"]), ang(P["shoulder_r"], P["elbow_r"], P["wrist_r"])
    for s in "lr":
        f["hand_" + s] = float((P["wrist_" + s] - pel) @ up)
        f["off_" + s] = seg(P["wrist_" + s], pel, P["neck"]) - TRUNK_R
        f["over_" + s] = float((P["wrist_" + s] - P["head_top"]) @ up)
        w = P["wrist_" + s] - P["head_top"]
        f["hook_" + s] = w[1] > 0 or (w[1] > -HOOK_Y and math.hypot(w[0], w[2]) < HOOK_R)
        u = unit(P["elbow_" + s] - P["shoulder_" + s])
        f["ahead_" + s] = math.degrees(math.acos(max(-1, min(1, float(u @ ahead)))))
    front = unit(np.cross(P["shoulder_l"] - P["shoulder_r"], up))
    for s in "lr":
        u = unit(P["wrist_" + s] - P["shoulder_" + s])
        f["out_" + s] = float(u @ front)
        f["rise_" + s] = math.degrees(math.asin(max(-1.0, min(1.0, float(u @ up)))))
        f["fore_" + s] = float(u @ ahead)
        f["lift_" + s] = math.degrees(math.asin(max(-1.0, min(1.0, float(unit(P["elbow_" + s] - P["shoulder_" + s]) @ up)))))
    hb, cb = frame(tr, P["hip_r"] - P["hip_l"]), frame(tr, P["shoulder_r"] - P["shoulder_l"])
    d = lambda B, a, b: B.T @ unit(P[b] - P[a])
    f["dirs"] = [d(hb, "hip_l", "knee_l"), d(hb, "knee_l", "ankle_l"), d(hb, "hip_r", "knee_r"), d(hb, "knee_r", "ankle_r"), hb.T @ cb[:, 0],
                 d(cb, "shoulder_l", "elbow_l"), d(cb, "elbow_l", "wrist_l"), d(cb, "shoulder_r", "elbow_r"), d(cb, "elbow_r", "wrist_r")]
    f["tr"], f["cx"] = tr, cb[:, 0]
    return f


def load(name, t0, t1):
    d = json.load(open(os.path.join(TRACK, name + ".json")))
    out = []
    for fr in d["frames"]:
        t = fr["t"]
        if t < t0 - 1e-6 or (t1 is not None and t > t1 + 1e-6):
            continue
        if any(fr["joints"].get(k) is None for k in ("hip_l", "hip_r", "knee_l", "knee_r", "ankle_l", "ankle_r", "shoulder_l", "shoulder_r", "elbow_l", "elbow_r", "wrist_l", "wrist_r", "neck", "head_top")):
            continue
        f = measure(fr["joints"], d["fps"])
        f["hip"] = fr["angles"].get("hip_height") or 0.0
        out.append(f)
    return d, out


def smooth(v, fps):
    v = np.array(v)
    r = int(math.ceil(SMOOTH * 2.5 * fps))
    out = []
    for i in range(len(v)):
        s, w = 0, 0
        for k in range(-r, r + 1):
            if 0 <= i + k < len(v):
                q = math.exp(-0.5 * (k / fps / SMOOTH) ** 2)
                s, w = s + v[i + k] * q, w + q
        out.append(s / w)
    return out


def alive(L, fps):
    if len(L) < 5:
        return None
    col = [smooth([f["tr"] for f in L], fps), smooth([f["cx"] for f in L], fps)] + [smooth([f["dirs"][k] for f in L], fps) for k in (5, 6, 7, 8)]
    kn = smooth([np.array([(f["knee_l"] + f["knee_r"]) / 2]) for f in L], fps)
    a = lambda u, v: math.acos(max(-1, min(1, float(unit(u) @ unit(v)))))
    tr = [max(a(col[0][i], col[0][i - 1]), a(col[1][i], col[1][i - 1])) ** 2 for i in range(1, len(L))]
    ar = [sum(a(col[k][i], col[k][i - 1]) ** 2 for k in (2, 3, 4, 5)) / 4 for i in range(1, len(L))]
    ks = [float(kn[i][0] - kn[i - 1][0]) ** 2 for i in range(1, len(L))]
    q = lambda v: math.degrees(math.sqrt(sum(v) / len(v))) * fps
    return q(tr), q(ar), math.sqrt(sum(ks) / len(ks)) * fps


def held(L, fps):
    n, most, inside = len(L), 0.0, [0] * len(L)
    c = math.cos(math.radians(HOLD_DEG))
    same = lambda a, b: all(float(x @ y) >= c for x, y in zip(a["dirs"], b["dirs"]))
    need = int(round(HOLD_T * fps))
    # tracked points shake by more than a held pose moves: the smoothed directions are compared
    S = [smooth([f["dirs"][k] for f in L], fps) for k in range(9)] if L else []
    M = [{"dirs": [unit(S[k][i]) for k in range(9)]} for i in range(n)]
    for i in range(n):
        j = i
        while j + 1 < n and same(M[i], M[j + 1]):
            j += 1
        most = max(most, (j - i + 1) / fps)
        if j - i >= need:
            for k in range(i, j + 1):
                inside[k] = 1
    return (100.0 * sum(inside) / n if n else 0.0), most


def longest(L, fps, yes):
    best = run = 0
    for f in L:
        run = run + 1 if yes(f) else 0
        best = max(best, run)
    return best / fps


def hangs(f, near=NEAR, high=HIP_CM):
    return f["hand_l"] < high and f["hand_r"] < high and f["off_l"] < near and f["off_r"] < near


def sleepwalks(f):
    """Both hands straight out before the chest, higher than half-way down."""
    return min(f["out_l"], f["out_r"]) > OUT and min(f["rise_l"], f["rise_r"]) > OUT_UP


def reaches(f):
    """One arm stretched out to where he goes."""
    return any(f["fore_" + s] > REACH and f["rise_" + s] > REACH_UP and f["elb_" + s] > REACH_ELB for s in "lr")


def hands_up(f):
    """Both hands less than so many degrees under their shoulders."""
    return min(f["rise_l"], f["rise_r"]) > HANDS_UP


def elbows_up(f):
    """Both elbows less than so many degrees under their shoulders."""
    return min(f["lift_l"], f["lift_r"]) > ELBOWS_UP


def elbow_up(f):
    """The higher elbow of the two less than so many degrees under its shoulder."""
    return max(f["lift_l"], f["lift_r"]) > ELBOW_UP


def stands(f):
    return f["trunk"] < UPRIGHT and min(f["knee_l"], f["knee_r"]) > STRAIGHT and hangs(f)


def about(f):
    return f["trunk"] < EYE_TRUNK and (f["knee_l"] + f["knee_r"]) / 2 > EYE_KNEES and f["hip"] > EYE_HIP and hangs(f, EYE_NEAR, EYE_HAND)


def group(title, rows, each, out):
    secs = 0.0
    acc = {k: 0.0 for k in ("stands", "about", "hang", "knees", "over", "hook", "held", "sleep", "reach", "hands", "elbows", "elbow")}
    lng = {k: 0.0 for k in ("about", "hang", "held", "ahead", "hook", "sleep", "reach", "hands", "elbows", "elbow")}
    al, alw, med = [0.0, 0.0, 0.0], 0.0, []
    names = []
    for n, a, b in rows:
        d, L = load(n, a, b)
        fps = d["fps"]
        if len(L) < 2:
            continue
        s = len(L) / fps
        secs += s
        names.append(n)
        for k, fn in (("stands", stands), ("about", about), ("hang", hangs), ("knees", lambda f: 100 < f["knee_l"] < 150 and 100 < f["knee_r"] < 150), ("over", lambda f: f["over_l"] > 0 or f["over_r"] > 0), ("sleep", sleepwalks), ("reach", reaches), ("hands", hands_up), ("elbows", elbows_up), ("elbow", elbow_up), ("hook", lambda f: f["hook_l"] or f["hook_r"])):
            acc[k] += sum(1 for f in L if fn(f)) / fps
        lng["about"] = max(lng["about"], longest(L, fps, about))
        lng["hang"] = max(lng["hang"], longest(L, fps, hangs))
        lng["sleep"] = max(lng["sleep"], longest(L, fps, sleepwalks))
        lng["reach"] = max(lng["reach"], longest(L, fps, reaches))
        lng["hands"] = max(lng["hands"], longest(L, fps, hands_up))
        lng["elbows"] = max(lng["elbows"], longest(L, fps, elbows_up))
        for sd in "lr":
            lng["ahead"] = max(lng["ahead"], longest(L, fps, lambda f: f["ahead_" + sd] < AHEAD))
            lng["hook"] = max(lng["hook"], longest(L, fps, lambda f: f["hook_" + sd]))
            lng["elbow"] = max(lng["elbow"], longest(L, fps, lambda f: f["lift_" + sd] > ELBOW_UP))
        h = held(L, fps) if fps > 18 and s > 0.4 else None
        if h:
            acc["held"] += s * h[0] / 100
            lng["held"] = max(lng["held"], h[1])
        q = alive(L, fps) if fps > 18 and s > 0.4 else None
        if q:
            for k in range(3):
                al[k] += q[k] ** 2 * s
            alw += s
        med += [(f["trunk"], f["knee_l"], f["knee_r"], f["hip"], f["hand_l"], f["hand_r"], f["off_l"], f["off_r"], f["elb_l"], f["elb_r"]) for f in L for _ in range(max(1, int(round(60 / fps))))]
        if each:
            print("   %-16s %s %5.2f s  about %3.0f %%  hang %3.0f %%  knees %3.0f %%  %s %s  medians trunk %.0f knees %.0f %.0f hip %.2f hands %+.2f %+.2f off %.2f %.2f elbows %.0f %.0f" % (n, "    " if d["source"]["open_licence"] else "(st)", s,
                  100 * sum(map(about, L)) / len(L), 100 * sum(map(hangs, L)) / len(L), 100 * sum(1 for f in L if 100 < f["knee_l"] < 150 and 100 < f["knee_r"] < 150) / len(L),
                  "held %3.0f %% longest %.2f" % h if h else "", "trunk %3.0f arms %3.0f knees %3.0f deg/s" % q if q else "", *np.median(np.array(med[-len(L) * max(1, int(round(60 / fps))):]), axis=0)))
    m = np.median(np.array(med), axis=0)
    r = {"secs": secs, "stands_pc": 100 * acc["stands"] / secs, "about_pc": 100 * acc["about"] / secs, "about_longest": lng["about"], "hang_pc": 100 * acc["hang"] / secs, "hang_longest": lng["hang"], "knees_pc": 100 * acc["knees"] / secs,
         "over_pc": 100 * acc["over"] / secs, "hook_pc": 100 * acc["hook"] / secs, "hook_longest": lng["hook"], "sleep_pc": 100 * acc["sleep"] / secs, "sleep_longest": lng["sleep"], "reach_pc": 100 * acc["reach"] / secs, "reach_longest": lng["reach"], "hands_pc": 100 * acc["hands"] / secs, "hands_longest": lng["hands"], "elbows_pc": 100 * acc["elbows"] / secs, "elbows_longest": lng["elbows"], "elbow_pc": 100 * acc["elbow"] / secs, "elbow_longest": lng["elbow"], "held_pc": 100 * acc["held"] / max(alw, 1e-6), "held_longest": lng["held"], "ahead_longest": lng["ahead"], "alive": [math.sqrt(x / max(alw, 1e-6)) for x in al], "medians": [round(float(x), 3) for x in m]}
    out[title] = r
    print("%-14s %5.1f s of %d pieces: upright, straight, hanging %4.1f %%; as the eye counts %4.1f %% (longest %.2f s); both hands hanging %4.1f %%; knees 100-150 %4.1f %%; a hand over the head %4.1f %%, over or round it %4.1f %% (longest %.2f s); held %4.1f %% (longest %.2f s); arm ahead longest %.2f s; both arms out before him %4.1f %% (longest %.2f s); one stretched out ahead %4.1f %% (longest %.2f s); both hands up %4.1f %% (longest %.2f s), both elbows up %4.1f %% (longest %.2f s), one elbow up %4.1f %% (longest %.2f s); trunk %3.0f, arms %3.0f, knees %3.0f deg/s" % (
        title, secs, len(names), r["stands_pc"], r["about_pc"], r["about_longest"], r["hang_pc"], r["knees_pc"], r["over_pc"], r["hook_pc"], r["hook_longest"], r["held_pc"], r["held_longest"], r["ahead_longest"], r["sleep_pc"], r["sleep_longest"], r["reach_pc"], r["reach_longest"], r["hands_pc"], r["hands_longest"], r["elbows_pc"], r["elbows_longest"], r["elbow_pc"], r["elbow_longest"], *r["alive"]))
    print("               medians: trunk %.0f, knees %.0f %.0f, hip %.2f, hands %+.2f %+.2f, off the trunk %.2f %.2f, elbows %.0f %.0f" % tuple(m))


def points(name, t0, t1):
    """Hands from the hips, trunk, hips from the ankles, shoulders: a frame each."""
    d = json.load(open(os.path.join(TRACK, name + ".json")))
    out = []
    for fr in d["frames"]:
        if fr["t"] < t0 - 1e-6 or (t1 is not None and fr["t"] > t1 + 1e-6):
            continue
        J = fr["joints"]
        if any(J.get(k) is None for k in ("hip_l", "hip_r", "shoulder_l", "shoulder_r", "wrist_l", "wrist_r", "neck", "ankle_l", "ankle_r")):
            continue
        P = {k: np.array(v, float) for k, v in J.items() if v is not None}
        pel = (P["hip_l"] + P["hip_r"]) / 2
        out.append((P["wrist_l"] - pel, P["wrist_r"] - pel, unit(P["neck"] - pel), pel - (P["ankle_l"] + P["ankle_r"]) / 2, unit(P["shoulder_r"] - P["shoulder_l"])))
    return d["fps"], out


def across(v):
    v = np.array(v)
    return max(float(np.max(np.linalg.norm(v - v[i], axis=1))) for i in range(len(v)))


def widest(v):
    u = [unit(x) for x in v]
    return max(math.degrees(math.acos(max(-1, min(1, float(u[a] @ u[b]))))) for a in range(len(u)) for b in range(a))


def travels(out):
    """Every window of so many seconds: the hand that moves more, the other (m, against the hips), trunk, shoulders (deg), hips over the feet (m)."""
    for title, rows in (("manual", MANUAL), ("nose manual", NOSE), ("grind", GRIND), ("slide", SLIDE), ("rolling", ROLL), ("ready", READY), ("carve", CARVE)):
        for secs in (0.35, 0.7):
            A = []
            for n, a, b in rows:
                fps, L = points(n, a, b)
                k = int(round(secs * fps))
                if len(L) < k + 1:
                    continue
                col = [np.array(smooth([f[c] for f in L], fps)) for c in range(5)]
                for i in range(len(L) - k):
                    w = slice(i, i + k + 1)
                    hl, hr = across(col[0][w]), across(col[1][w])
                    A.append((max(hl, hr), min(hl, hr), widest(col[2][w]), widest(col[4][w]), across(col[3][w])))
            if A:
                A = np.array(A)
                out["travel %s %.2f" % (title, secs)] = [round(float(x), 3) for x in A.mean(axis=0)]
                print("%-12s within %.2f s (%4d windows): the hand that moves more %.2f m (10 to 90 %%: %.2f to %.2f), the other %.2f m, trunk %.0f deg, shoulders %.0f deg, hips over the feet %.2f m" % (
                    title, secs, len(A), A[:, 0].mean(), np.percentile(A[:, 0], 10), np.percentile(A[:, 0], 90), A[:, 1].mean(), A[:, 2].mean(), A[:, 3].mean(), A[:, 4].mean()))


CROUCH = ("ollie_c2 kickflip_c pa2_flip rus_kf50 gos_tre gos_heel gos_fsflip gos_bsflip gos_fs180 gos_fs180b gos_bs180rev gos_fbs180 gos_3shove gos_rev gos_indy man_vkf man_kf man_sketchy man_side tok_a "
          "tok_c_in oda_crook nis5_heel brc_stair_kf pa2_fsnose ilo_hm ilo_h3 high_ollie ele_rail_ollie ele_ledge_man par_barrel2 ollie_c1 may_boardslide ele_tailslide kenya_manual shoveit_c par_static_ledge "
          "ele_white_man par_barrel1 may_boardslide2").split()


WORK_T = 0.7
WORK_MEAN = np.array([0.231, 0.155, 12.96, 21.9, 0.224, 12.3])     # tests/stance.gd has the same; --works prints them anew
WORK_LEAST = 0.50


def worked(n, a, b):
    """For each frame of a piece the ranges of the WORK_T about it (the nearest whole one): hand that goes further, other hand, trunk, shoulders, hips over the feet, knees."""
    fps, P = points(n, a, b)
    d, F = load(n, a, b)
    k = int(round(WORK_T * fps))
    if len(P) != len(F) or len(P) < k + 1:
        return None
    col = [np.array(smooth([f[c] for f in P], fps)) for c in range(5)]
    kn = np.array(smooth([np.array([(f["knee_l"] + f["knee_r"]) / 2, 0.0, 0.0]) for f in F], fps))[:, 0]
    R = []
    for i in range(len(P) - k):
        w = slice(i, i + k + 1)
        hl, hr = across(col[0][w]), across(col[1][w])
        R.append((max(hl, hr), min(hl, hr), widest(col[2][w]), widest(col[4][w]), across(col[3][w]), kn[w].max() - kn[w].min()))
    R = np.array(R)
    return fps, F, np.array([R[min(max(i - k // 2, 0), len(R) - 1)] for i in range(len(P))]), R


def works(out):
    """People who 'stand about' as the eye counts it: how much of them works meanwhile, and how often nothing much does."""
    A = []
    for rows in (ROLL, CARVE, PUSH):
        for n, a, b in rows:
            r = worked(n, a, b)
            if r is None:
                continue
            fps, F, _, R = r
            k = int(round(WORK_T * fps))
            for i in range(len(R)):
                if sum(1 for f in F[i:i + k + 1] if about(f)) >= 0.9 * (k + 1):
                    A.append(R[i])
    A = np.array(A)
    W = (A / A.mean(axis=0)).mean(axis=1)
    out["works mean"] = [round(float(x), 3) for x in A.mean(axis=0)]
    out["works pc"] = [round(float(np.percentile(W, q)), 3) for q in (5, 10, 25, 50)]
    print("%d stretches of %.1f s in which they stand about: hand %.3f m, other hand %.3f m, trunk %.2f deg, shoulders %.1f deg, hips over the feet %.3f m, knees %.1f deg (means); all six over their means 5, 10, 25, 50 of 100: %s" % ((len(A), WORK_T) + tuple(A.mean(axis=0)) + (" ".join("%.2f" % x for x in out["works pc"]),)))
    for title, rows in (("rolling", ROLL), ("rolling, without man_easy", [r for r in ROLL if r[0] != "man_easy"]), ("carve", CARVE), ("push", PUSH), ("ready", READY)):
        secs, got, most, who = 0.0, 0.0, 0.0, ""
        for n, a, b in rows:
            r = worked(n, a, b)
            if r is None:
                continue
            fps, F, w, _ = r
            secs += len(F) / fps
            yes = [about(f) and (w[i] / WORK_MEAN).mean() < WORK_LEAST for i, f in enumerate(F)]
            run = best = 0
            for y in yes:
                run = run + 1 if y else 0
                best = max(best, run)
            got += sum(yes) / fps
            if best / fps > most:
                most, who = best / fps, n
        out["works " + title] = [round(secs, 1), round(100 * got / max(secs, 1e-6), 1), round(most, 2)]
        print("   %-26s %5.1f s: stands about with less than %.2f of that %4.1f %%, %.2f s at the longest %s" % (title, secs, WORK_LEAST, 100 * got / max(secs, 1e-6), most, who))


def crouches(out):
    """The lowest moment within the second before a pop."""
    rows = []
    deg = lambda a, b: math.degrees(math.acos(max(-1, min(1, float(unit(a) @ unit(b))))))
    for n in CROUCH:
        d = json.load(open(os.path.join(TRACK, n + ".json")))
        pop = next((d["events"][k]["t"] for k in ("pop", "tail_hit", "takeoff", "off") if d["events"].get(k)), None)
        if pop is None:
            continue
        L = []
        for fr in d["frames"]:
            J = fr["joints"]
            if fr["t"] > pop - 0.02 or fr["t"] < pop - 1.0 or any(J.get(k) is None for k in ("hip_l", "hip_r", "knee_l", "knee_r", "ankle_l", "ankle_r", "shoulder_l", "shoulder_r", "neck", "head_top")):
                continue
            P = {k: np.array(v, float) for k, v in J.items() if v is not None}
            pel, kn = (P["hip_l"] + P["hip_r"]) / 2, (P["knee_l"] + P["knee_r"]) / 2
            tr = unit(P["neck"] - pel)
            hands = [float(P["wrist_" + s][1] - pel[1]) for s in "lr" if P.get("wrist_" + s) is not None]
            knee = (ang(P["hip_l"], P["knee_l"], P["ankle_l"]) + ang(P["hip_r"], P["knee_r"], P["ankle_r"])) / 2
            L.append((fr["angles"].get("hip_height") or 0.0, deg(tr, np.array([0, 1.0, 0])), deg(tr, kn - pel), knee, min(hands) if hands else 0.0, max(hands) if hands else 0.0, pop - fr["t"]))
        if len(L) >= 2:
            rows.append((n,) + min(L))
    A = np.array([r[1:] for r in rows])
    for r in rows:
        print("   %-18s hips %.2f, trunk %.0f deg over, %.0f to the thighs, knees %.0f, the lower hand %+.2f from the hips, the higher %+.2f; %.2f s before the pop" % r)
    print("%d crouches at their lowest:" % len(rows))
    for k, nm in enumerate(("hips over the board", "trunk over (deg)", "trunk to thighs (deg)", "knees (deg)", "lower hand from the hips", "higher hand from the hips")):
        q = [float(np.percentile(A[:, k], v)) for v in (0, 10, 50, 90, 100)]
        out["crouch " + nm] = [round(x, 3) for x in q]
        print("   %-26s the middle %.2f, 10 to 90 %%: %.2f to %.2f, all: %.2f to %.2f" % (nm, q[2], q[1], q[3], q[0], q[4]))


def landings(out):
    rows = []
    for f in sorted(os.listdir(TRACK)):
        if not f.endswith(".json"):
            continue
        d = json.load(open(os.path.join(TRACK, f)))
        if "frames" not in d or d["fps"] < 18:
            continue
        ev = {k: v["t"] for k, v in d["events"].items()}
        if not all(k in ev for k in ("touchdown", "low", "upright")):
            continue
        hip = {round(fr["t"], 3): fr["angles"].get("hip_height") for fr in d["frames"] if fr["angles"].get("hip_height")}
        ts = sorted(hip)
        if not ts:
            continue
        a = [t for t in ts if t >= ev["touchdown"] - 0.02]
        if len(a) < 5:
            continue
        low = min((t for t in a if t <= ev["touchdown"] + 0.7), key=lambda t: hip[t])
        end = float(np.mean([hip[t] for t in ts[-4:]]))
        up = next((t for t in a if t >= low and hip[t] >= hip[low] + 0.85 * (end - hip[low])), None)
        if up is None:
            continue
        rows.append((f[:-5], low - ev["touchdown"], up - low, hip[low], end))
    for r in rows:
        print("   %-16s to the lowest %.2f s, up again in %.2f s, hips %.2f then %.2f" % r)
    m = np.median(np.array([r[1:] for r in rows]), axis=0)
    out["landing"] = {"n": len(rows), "down": float(m[0]), "rise": float(m[1]), "low": float(m[2]), "end": float(m[3])}
    print("%d landings: to the lowest %.2f s, up again in %.2f s; hips %.2f at the lowest, %.2f afterwards" % (len(rows), *m))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--json", default="")
    ap.add_argument("--each", action="store_true")
    ap.add_argument("--travel", action="store_true")
    ap.add_argument("--crouch", action="store_true")
    ap.add_argument("--works", action="store_true")
    a = ap.parse_args()
    out = {}
    if a.travel or a.crouch or a.works:
        if a.travel:
            travels(out)
        if a.crouch:
            crouches(out)
        if a.works:
            works(out)
        if a.json:
            json.dump(out, open(a.json, "w"), indent=1)
        return
    for t, rows in (("rolling", ROLL), ("ready", READY), ("carve", CARVE), ("push", PUSH), ("manual", MANUAL), ("nose manual", NOSE), ("grind", GRIND), ("slide", SLIDE), ("powerslide", PSLIDE)):
        group(t, rows, a.each, out)
    landings(out)
    if a.json:
        json.dump(out, open(a.json, "w"), indent=1)


if __name__ == "__main__":
    main()
