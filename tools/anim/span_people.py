"""How far apart people's hands are in the air (research/track): wrist to wrist, as a share of what two straight arms and the shoulders would give.

    .venv/bin/python -I tools/anim/span_people.py [--rows]

From the pop to the touchdown, in five parts of it. Arms a track only guesses are left out.
"""
import json
import math
import os
import statistics as st
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
MOVES = ["ollie", "kickflip", "heelflip", "varial_kickflip", "shoveit"]


def guessed(d, joint, t):
    return any(a["t0"] - 1e-6 <= t <= a["t1"] + 1e-6 for a in d.get("arms", {}).get(joint, []))


moves = json.load(open(os.path.join(ROOT, "research/track/moves.json")))["moves"]
parts = [[] for _ in range(5)]
wide, seen = [], set()
for mv in MOVES:
    for c in moves[mv]:
        ev = c.get("events", {})
        a = next((ev[k] for k in ("wheels_off", "feet_off", "pop") if k in ev), None)
        b = next((ev[k] for k in ("touchdown", "land", "wheels_down") if k in ev), None)
        if a is None or b is None or (c["segment"], c["t0"]) in seen:
            continue
        seen.add((c["segment"], c["t0"]))
        d = json.load(open(os.path.join(ROOT, "research/track", c["segment"] + ".json")))
        v = []
        for f in d["frames"]:
            t = f["t"] - c["t0"]
            if not a <= t <= b or any(guessed(d, j, f["t"]) for j in ("wrist_l", "wrist_r", "elbow_l", "elbow_r")):
                continue
            J = f["joints"]
            full = math.dist(J["shoulder_l"], J["shoulder_r"]) + sum(math.dist(J["shoulder_" + s], J["elbow_" + s]) + math.dist(J["elbow_" + s], J["wrist_" + s]) for s in "lr")
            k = math.dist(J["wrist_l"], J["wrist_r"]) / full
            v.append(k)
            parts[min(4, int(5 * (t - a) / (b - a)))].append(k)
        if len(v) > 4:
            wide.append((c["segment"], mv, max(v), sum(x > 0.85 for x in v) / len(v), st.median(v)))
if "--rows" in sys.argv:
    for w in wide:
        print("%-16s %-16s most %.2f  over 0.85: %.0f %%  middle %.2f" % (w[0], w[1], w[2], 100 * w[3], w[4]))
print("cuts %d" % len(wide))
for i, p in enumerate(parts):
    p.sort()
    print("part %d of the air: n %3d middle %.2f  (a tenth under %.2f, a tenth over %.2f)" % (i + 1, len(p), st.median(p), p[len(p) // 10], p[9 * len(p) // 10]))
m = sorted(w[2] for w in wide)
s = sorted(w[3] for w in wide)
print("most of each air: middle %.2f, nine of ten under %.2f; share of the air over 0.85: middle %.2f, three of four under %.2f, nine of ten under %.2f" % (st.median(m), m[9 * len(m) // 10], st.median(s), s[3 * len(s) // 4], s[9 * len(s) // 10]))
