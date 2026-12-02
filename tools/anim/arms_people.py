#!/usr/bin/env python3
"""Where people's arms are while they ride and do nothing else (research/track), as game/tests/cases/t67_plain.gd measures it of ours.

    .venv/bin/python -I tools/anim/arms_people.py [--json OUT.json] [--each]

Ryan (Nov 27, the game): "the guy looks a little bit weird as he rides with his arms up in the air for some reason ... I just don't think that people
really skate like that."
The waist: 0.30 of the way from between the hip joints up to the neck. (Drillis and Contini's body: hip joint 0.53 of the stature, navel 0.60, elbow of an
arm that hangs 0.63, shoulders 0.82: 0.30 of hip to shoulder lies between the navel and the hanging elbow.) A hand (its wrist) is above the waist when it is
higher than that point, straight up: a man bent over a bent knee with his hands by his knees has them down. An upper arm is off the trunk by the angle
between shoulder to elbow and the line from the neck down to the hips. Height is told in units of his own trunk too (hip joints to neck = 1).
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
WAIST, OFF = 0.30, 35.0
KEYS = ("hip_l", "hip_r", "shoulder_l", "shoulder_r", "elbow_l", "elbow_r", "wrist_l", "wrist_r", "neck")


def pictures(name, a, b):
    d = json.load(open(os.path.join(m.TRACK, name + ".json")))
    L = []
    for fr in d["frames"]:
        if fr["t"] < a - 1e-6 or (b is not None and fr["t"] > b + 1e-6) or any(fr["joints"].get(k) is None for k in KEYS):
            continue
        P = {k: np.array(v, float) for k, v in fr["joints"].items() if v is not None}
        pel = (P["hip_l"] + P["hip_r"]) / 2
        tr = P["neck"] - pel
        w = pel + tr * WAIST
        n = float(np.linalg.norm(tr))
        off = []
        for s in "lr":
            u = m.unit(P["elbow_" + s] - P["shoulder_" + s])
            off.append(float(np.degrees(np.arccos(np.clip(u @ -m.unit(tr), -1, 1)))))
        L.append({"up": max(P["wrist_l"][1], P["wrist_r"][1]) - w[1], "each": [P["wrist_l"][1] - w[1], P["wrist_r"][1] - w[1]], "trunk": n, "off": off})
    return d["fps"], L


SPAN = 0.7


def life(name, a, b):
    """What lives of the arms in a piece: elbows, how far they open and close within 0.7 s, how far the hands go within 0.7 s in the chest and about the hips,
    how far they are from the trunk's line, and how much the two arms differ."""
    d = json.load(open(os.path.join(m.TRACK, name + ".json")))
    fps = d["fps"]
    el, ch, pe, off, dif, ey = [[], []], [[], []], [[], []], [], [], []
    for fr in d["frames"]:
        if fr["t"] < a - 1e-6 or (b is not None and fr["t"] > b + 1e-6) or any(fr["joints"].get(k) is None for k in KEYS):
            continue
        P = {k: np.array(v, float) for k, v in fr["joints"].items() if v is not None}
        pel = (P["hip_l"] + P["hip_r"]) / 2
        tr = P["neck"] - pel
        B = m.frame(m.unit(tr), P["shoulder_r"] - P["shoulder_l"])
        mid = (P["shoulder_l"] + P["shoulder_r"]) / 2
        for i, s in enumerate("lr"):
            el[i].append(np.array([m.ang(P["shoulder_" + s], P["elbow_" + s], P["wrist_" + s])]))
            ch[i].append(B.T @ (P["wrist_" + s] - mid))
            pe[i].append(P["wrist_" + s] - pel)
        off.append([m.seg(P["wrist_" + s], pel, P["neck"]) for s in "lr"])
        dif.append(abs(P["wrist_l"][1] - P["wrist_r"][1]))
        ey.append([B.T @ (P["elbow_" + s] - P["shoulder_" + s]) for s in "lr"])
    n = len(el[0])
    if n < 4:
        return None
    sm = lambda v: np.array(m.smooth(v, fps))
    k = max(2, int(round(SPAN * fps)))
    out = {"elbow": np.concatenate([np.array(el[0]), np.array(el[1])]).ravel(), "off": np.array(off).ravel(), "dif": np.array(dif), "fps": fps, "range": [], "chest": [], "hips": []}
    for i in range(2):
        E, C, H = sm(el[i]), sm(ch[i]), sm(pe[i])
        for q in range(0, n - k, max(1, int(0.05 * fps))):
            w = slice(q, q + k + 1)
            out["range"].append(float(E[w].max() - E[w].min()))
            for nm, V in (("chest", C), ("hips", H)):
                W = V[w]
                out[nm].append(float(max(np.linalg.norm(W - W[j], axis=1).max() for j in range(len(W)))))
    return out


def spells(L, fps, yes):
    out, run = [], 0
    for f in L + [None]:
        if f is not None and yes(f):
            run += 1
        elif run:
            out.append(run / fps)
            run = 0
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--json")
    ap.add_argument("--each", action="store_true")
    o = ap.parse_args()
    res = {}
    # rolling: at the beginning of a piece, before he does anything, and after a trick, on his way out of it
    ease = [x for x in m.ROLL if x[1] < 0.01 or x[0] in ("pa2_easy", "man_easy", "rus_easy", "may_relax_goofy", "may_pump_roll")]
    after = [x for x in m.ROLL if x not in ease]
    for title, lst in (("roll, at his ease", ease), ("roll, after a trick", after), ("roll", m.ROLL), ("carve", m.CARVE), ("push", m.PUSH), ("ready", m.READY), ("all", m.ROLL + m.CARVE + m.PUSH + m.READY)):
        n = up = off = both = t = 0
        long, sp_all, hs = [], [], []
        for name, a, b in lst:
            fps, L = pictures(name, a, b)
            if len(L) < 4:
                continue
            t += len(L) / fps
            n += len(L)
            up += sum(f["up"] > 0 for f in L)
            both += sum(min(f["each"]) > 0 for f in L)
            off += sum(max(f["off"]) > OFF for f in L)
            hs += [f["up"] / f["trunk"] for f in L]
            s = spells(L, fps, lambda f: f["up"] > 0)
            sp_all += s
            # one hand: the spell of each by itself
            one = max([0.0] + spells(L, fps, lambda f: f["each"][0] > 0) + spells(L, fps, lambda f: f["each"][1] > 0))
            long.append((one, len(L) / fps, name))
            if o.each:
                print("   %-18s %.2f s: higher hand above the waist %3.0f %%, one hand for %.2f s, an upper arm more than %.0f deg off %3.0f %%" % (name, len(L) / fps, 100 * np.mean([f["up"] > 0 for f in L]), one, OFF, 100 * np.mean([max(f["off"]) > OFF for f in L])))
        long.sort(reverse=True)
        res[title] = {"pieces": len(long), "seconds": round(t, 1), "up": round(100 * up / n, 1), "both_up": round(100 * both / n, 1), "off35": round(100 * off / n, 1), "longest_p90": round(float(np.percentile([x[0] for x in long], 90)), 2), "longest": [round(long[0][0], 2), long[0][2]], "spells_p90": round(float(np.percentile(sp_all, 90)), 2) if sp_all else 0.0,
                      "higher_hand_trunks_10_50_90": [round(float(x), 2) for x in np.percentile(hs, [10, 50, 90])]}
        fs = [x for x in (life(*q) for q in lst) if x]
        pc = lambda v: [round(float(x), 2) for x in np.percentile(v, [10, 50, 90])] if len(v) else None
        cat = lambda key: np.concatenate([np.array(f[key]).ravel() for f in fs if len(f[key])])
        res[title].update({"elbow_10_50_90": pc(cat("elbow")), "elbow_range_in_0.7s": pc(cat("range")), "hand_travel_in_0.7s_chest": pc(cat("chest")), "hand_travel_in_0.7s_hips": pc(cat("hips")), "hand_off_trunk_line": pc(cat("off")), "hands_differ_in_height": pc(cat("dif"))})
        print(title, json.dumps(res[title]))
    if o.json:
        json.dump(res, open(o.json, "w"), indent=1)


main()
