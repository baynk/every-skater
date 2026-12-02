"""How people stand on an edge (research/track): arms over the horizon, elbows, knees, hips, trunk, and how much of it moves.

    .venv/bin/python -I tools/anim/edges_people.py [--rows]

From 0.12 s after the lock to 0.06 s before the end. Arms a track only guesses (its `arms` list) are left out.
"""
import json
import math
import os
import statistics as st
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
MOVES = ["fifty_fifty", "five_o", "feeble", "crooked", "nosegrind", "boardslide", "tailslide", "noseslide"]


def sub(a, b): return [a[i] - b[i] for i in range(3)]
def dot(a, b): return sum(x * y for x, y in zip(a, b))
def norm(a):
    l = math.sqrt(dot(a, a)) or 1e-9
    return [x / l for x in a]
def ang(a, b): return math.degrees(math.acos(max(-1.0, min(1.0, dot(norm(a), norm(b))))))


def guessed(d, joint, t):
    return any(a["t0"] - 1e-6 <= t <= a["t1"] + 1e-6 for a in d.get("arms", {}).get(joint, []))


rows = []
moves = json.load(open(os.path.join(ROOT, "research/track/moves.json")))["moves"]
for mv in MOVES:
    for c in moves[mv]:
        d = json.load(open(os.path.join(ROOT, "research/track", c["segment"] + ".json")))
        fr = [f for f in d["frames"] if c["t0"] - 1e-6 <= f["t"] <= c["t1"] + 1e-6]
        ev = c.get("events", {})
        lock = next((ev[k] for k in ("lock_in",) if k in ev), None)
        end = next((ev[k] for k in ("off", "exit_pop", "nose_lift", "turn_out") if k in ev and (lock is None or ev[k] > lock)), None)
        t0 = c["t0"] + (lock if lock is not None else -0.12) + 0.12
        t1 = c["t0"] + end - 0.06 if end is not None else c["t1"] - 0.06
        g = [f for f in fr if t0 <= f["t"] <= t1]
        if len(g) < 4:
            print("%-12s %-16s too short (lock %s end %s)" % (mv, c["segment"], lock, end))
            continue
        o = {"mv": mv, "seg": c["segment"], "T": g[-1]["t"] - g[0]["t"], "open": c["open"]}
        for s, k in (("l", "f"), ("r", "b")):
            up, el, lev = [], [], 0
            for f in g:
                J = f["joints"]
                if guessed(d, "elbow_" + s, f["t"]) or guessed(d, "wrist_" + s, f["t"]):
                    continue
                u = norm(sub(J["elbow_" + s], J["shoulder_" + s]))
                a = math.degrees(math.asin(u[1]))
                e = f["angles"]["elbow_" + s]
                up.append(a)
                el.append(e)
                lev += e > 155 and abs(a) < 25
            o["up_" + k] = st.median(up) if len(up) > 3 else None
            o["el_" + k] = st.median(el) if len(el) > 3 else None
            o["lev_" + k] = lev / len(el) if len(el) > 3 else None
        for j in ("knee_l", "knee_r"):
            v = [f["angles"][j] for f in g]
            o[j] = st.median(v)
            o[j + "_s"] = sum(abs(v[i + 1] - v[i]) for i in range(len(v) - 1)) / max(o["T"], 1e-3)
        y = [f["joints"]["pelvis"] for f in g]
        o["hip"] = st.median([p[1] for p in y])
        o["hip_s"] = sum(math.dist(y[i], y[i + 1]) for i in range(len(y) - 1)) / max(o["T"], 1e-3)
        tr = [norm(sub(f["joints"]["neck"], f["joints"]["pelvis"])) for f in g]
        o["trunk_s"] = sum(ang(tr[i], tr[i + 1]) for i in range(len(tr) - 1)) / max(o["T"], 1e-3)
        o["trunk"] = st.median([ang(t, [0, 1, 0]) for t in tr])
        # how much of him changes in four tenths of a second, at the least and in the middle
        W = 0.40
        rk, rh, rt, rhy = [], [], [], []
        for i in range(len(g)):
            w = [f for f in g if g[i]["t"] - 1e-6 <= f["t"] <= g[i]["t"] + W + 1e-6]
            if w[-1]["t"] - w[0]["t"] < W - 0.06:
                break
            rk.append(sum(max(f["angles"][k] for f in w) - min(f["angles"][k] for f in w) for k in ("knee_l", "knee_r")))
            rh.append(max(f["joints"]["pelvis"][1] for f in w) - min(f["joints"]["pelvis"][1] for f in w))
            hx = [(f["joints"]["pelvis"][0], f["joints"]["pelvis"][2]) for f in w]
            rhy.append(max(math.dist(hx[0], q) for q in hx))
            u = [norm(sub(f["joints"]["neck"], f["joints"]["pelvis"])) for f in w]
            rt.append(max(ang(u[0], q) for q in u))
        o["win"] = (min(rk), st.median(rk), min(rh), st.median(rh), min(rhy), st.median(rhy), min(rt), st.median(rt), len(rk)) if rk else None
        rows.append(o)
n = lambda v, f="%4.0f": f % v if v is not None else "   -"
print("%-12s %-16s  T    arm up f b   elbow f b   level f b  knees f b (deg/s)     hip m (m/s) trunk (deg/s)" % ("move", "cut"))
for o in rows:
    print("%-12s %-16s %.2f  %s %s  %s %s  %s %s  %3.0f %3.0f (%3.0f %3.0f)  %.2f (%.2f)  %2.0f (%3.0f)" % (o["mv"], o["seg"], o["T"], n(o["up_f"]), n(o["up_b"]), n(o["el_f"]), n(o["el_b"]), n(o["lev_f"], "%.2f"), n(o["lev_b"], "%.2f"), o["knee_l"], o["knee_r"], o["knee_l_s"], o["knee_r_s"], o["hip"], o["hip_s"], o["trunk"], o["trunk_s"]))
print("in 0.40 s: both knees' range (deg), hips up and down (m), hips about (m), trunk (deg): least, middle")
for o in rows:
    if o["win"]:
        print("%-12s %-16s knees %3.0f %3.0f  hips %.3f %.3f  about %.3f %.3f  trunk %2.0f %2.0f  (%d)" % ((o["mv"], o["seg"]) + o["win"]))
for k in ("up_f", "up_b", "el_f", "el_b", "lev_f", "lev_b", "knee_l", "knee_r", "knee_l_s", "knee_r_s", "hip", "hip_s", "trunk", "trunk_s"):
    v = sorted(o[k] for o in rows if o[k] is not None)
    print("%-9s n %2d  middle %6.2f  (quarter %6.2f, three quarters %6.2f, least %6.2f, most %6.2f)" % (k, len(v), st.median(v), v[len(v) // 4], v[3 * len(v) // 4], v[0], v[-1]))
