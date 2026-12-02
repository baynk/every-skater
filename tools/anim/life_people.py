#!/usr/bin/env python3
"""How much people who ride move as a camera behind them sees it (research/track): hips, shoulders, head and knees over the feet, seen along the way they go.

    .venv/bin/python -I tools/anim/life_people.py [--json OUT.json]

Three judges (Nov 27, the second time): "he freezes between actions: rolling pictures are one pose slid along; a rider never stops making small corrections in
ankles, knees, hips and hands". A hand's travel is not seen from behind in five pictures a second; hips over the edge, shoulders, head and knees are. All of it
in the plane across his way (z to the side, y up), from the middle of his ankles; smoothed over 0.06 s, as ours is. Two measures: how far each goes within 0.6 s and
1.0 s (the range), and how far it is from one picture to the next at five a second (0.2 s): `step`, the middle and nine of ten.
Channels: hips z, hips y, shoulders z, shoulders y, head z, head y (m); the shoulders' line (deg off level), the head's tilt to the side and nod (deg), the knees' angle (the one that
goes further), the trunk's lean to the side and forward (deg), how far the knees are apart to the side (m).
"""
import argparse
import importlib.util
import json
import os

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sp = importlib.util.spec_from_file_location("sp", os.path.join(HERE, "stance_people.py"))
m = importlib.util.module_from_spec(sp)
sp.loader.exec_module(m)
KEYS = ("hip_l", "hip_r", "knee_l", "knee_r", "ankle_l", "ankle_r", "shoulder_l", "shoulder_r", "neck", "head_top")
CH = ("hips_z", "hips_y", "sho_z", "sho_y", "head_z", "head_y", "sho_line", "head_side", "head_nod", "knee", "lean_side", "lean_fwd", "knees_apart")
UNIT = np.array([1.0] * 6 + [1.0] * 7)


def deg(a):
    return float(np.degrees(a))


def channels(P):
    ank = (P["ankle_l"] + P["ankle_r"]) / 2
    pel = (P["hip_l"] + P["hip_r"]) / 2 - ank
    sh = (P["shoulder_l"] + P["shoulder_r"]) / 2 - ank
    hd = P["head_top"] - ank
    sl = P["shoulder_r"] - P["shoulder_l"]
    nk = P["head_top"] - P["neck"]
    tr = P["neck"] - (P["hip_l"] + P["hip_r"]) / 2
    return np.array([pel[2], pel[1], sh[2], sh[1], hd[2], hd[1], deg(np.arcsin(np.clip(sl[1] / np.linalg.norm(sl), -1, 1))), deg(np.arctan2(nk[2], nk[1])), deg(np.arctan2(nk[0], nk[1])),
                     0.0, deg(np.arctan2(tr[2], tr[1])), deg(np.arctan2(tr[0], tr[1])), abs(P["knee_l"][2] - P["knee_r"][2])])


def piece(name, a, b):
    d = json.load(open(os.path.join(m.TRACK, name + ".json")))
    L, K = [], []
    for fr in d["frames"]:
        if fr["t"] < a - 1e-6 or (b is not None and fr["t"] > b + 1e-6) or any(fr["joints"].get(k) is None for k in KEYS):
            continue
        P = {k: np.array(v, float) for k, v in fr["joints"].items() if v is not None}
        L.append(channels(P))
        K.append([m.ang(P["hip_" + s], P["knee_" + s], P["ankle_" + s]) for s in "lr"])
    return d["fps"], np.array(L), np.array(K)


def measure(lst):
    out = {}
    W = {0.6: {c: [] for c in CH}, 1.0: {c: [] for c in CH}}
    S = {c: [] for c in CH}
    for name, a, b in lst:
        fps, L, K = piece(name, a, b)
        if len(L) < 5:
            continue
        sm = np.array(m.smooth(L, fps))
        ks = np.array(m.smooth(K, fps))
        n = len(sm)
        for span in (0.6, 1.0):
            k = max(2, int(round(span * fps)))
            for i in range(0, n - k, max(1, int(0.1 * fps))):
                w = sm[i:i + k + 1]
                rg = w.max(0) - w.min(0)
                rg[9] = max(np.ptp(ks[i:i + k + 1, 0]), np.ptp(ks[i:i + k + 1, 1]))
                for c, v in zip(CH, rg):
                    W[span][c].append(float(v))
        k = max(1, int(round(0.2 * fps)))
        for i in range(0, n - k):
            st = np.abs(sm[i + k] - sm[i])
            st[9] = max(abs(ks[i + k, 0] - ks[i, 0]), abs(ks[i + k, 1] - ks[i, 1]))
            for c, v in zip(CH, st):
                S[c].append(float(v))
    for c in CH:
        out[c] = {"range06": [round(float(x), 3) for x in np.percentile(W[0.6][c], [25, 50, 75])] if W[0.6][c] else None,
                  "range10": [round(float(x), 3) for x in np.percentile(W[1.0][c], [25, 50, 75])] if W[1.0][c] else None,
                  "step": [round(float(x), 3) for x in np.percentile(S[c], [25, 50, 75])] if S[c] else None}
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--json")
    o = ap.parse_args()
    ease = [x for x in m.ROLL if x[1] < 0.01 or x[0] in ("pa2_easy", "man_easy", "rus_easy", "may_relax_goofy", "may_pump_roll")]
    res = {}
    for title, lst in (("ease", ease), ("roll", m.ROLL), ("carve", m.CARVE), ("push", m.PUSH), ("ready", m.READY)):
        res[title] = measure(lst)
        print(title)
        for c in CH:
            print("   %-12s within 0.6 s %s  within 1.0 s %s  in 0.2 s %s" % (c, res[title][c]["range06"], res[title][c]["range10"], res[title][c]["step"]))
    if o.json:
        json.dump(res, open(o.json, "w"), indent=1)


main()
