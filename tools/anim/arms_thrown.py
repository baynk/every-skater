#!/usr/bin/env python3
"""arms_thrown.py   how people's hands fly up with a pop and come down by the catch: for every arm that is seen in a tracked ollie, flip or turn on the flat (research/track), the wrist
over the shoulder (m) at its highest, when that is (s after the pop, and as a share of the air), how long it is over the shoulder and how long within 5 cm of its highest (is it held?),
how fast it goes up and comes down at most (m/s), and where it is at the pop, half way, at the touchdown and 0.2 s after."""
import json
import math
import os

T = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "research", "track")
cuts = json.load(open(os.path.join(T, "moves.json")))["moves"]
rows = []
seen = set()
for mv in ("ollie", "kickflip", "heelflip", "tre_flip", "shoveit", "varial_kickflip", "fs180", "bs180", "shoveit_360", "bs_flip", "fs_flip", "inward_heelflip", "crooked", "boardslide", "fifty_fifty", "tailslide", "feeble"):
    for c in cuts[mv]:
        ev = c["events"]
        end = ev.get("touchdown", ev.get("lock_in"))
        if "pop" not in ev or end is None or (c["segment"], round(c["t0"] + ev["pop"], 2)) in seen:
            continue
        seen.add((c["segment"], round(c["t0"] + ev["pop"], 2)))
        s = json.load(open(os.path.join(T, c["segment"] + ".json")))
        p, e = c["t0"] + ev["pop"], c["t0"] + end
        for side, nm in (("l", "front"), ("r", "back")):
            if c["arms"].get("wrist_" + side, 0) > 0.34 or c["arms"].get("elbow_" + side, 0) > 0.5:
                continue
            w = [(f["t"] - p, f["joints"]["wrist_" + side][1] - f["joints"]["shoulder_" + side][1], f["joints"]["wrist_" + side][1] - f["joints"]["pelvis"][1], f["joints"]["wrist_" + side][1] - f["joints"]["head_top"][1])
                 for f in s["frames"] if p - 0.30 <= f["t"] <= e + 0.30]
            air = [x for x in w if -0.05 <= x[0] <= e - p]
            if len(air) < 5:
                continue
            top = max(air, key=lambda x: x[1])

            def at(t):
                return min(w, key=lambda x: abs(x[0] - t))
            over = held = 0.0
            for a, b in zip(w, w[1:]):
                d = min(b[0] - a[0], 0.1)
                over += d if a[1] > 0 else 0
                held += d if a[1] > top[1] - 0.05 and a[0] >= -0.1 and a[0] <= e - p + 0.1 else 0
            v = [(b[1] - a[1]) / (b[0] - a[0]) for a, b in zip(w, w[1:]) if 0.005 < b[0] - a[0] < 0.09]
            if not v:
                continue
            rows.append((mv, c["segment"], nm, e - p, top[1], top[0], top[0] / (e - p), over, held, max(v), min(v), at(-0.2)[2], at(0)[2], at((e - p) / 2)[2], at(e - p)[2], at(e - p + 0.2)[2], top[3]))
            r = rows[-1]
            print("%-10s %-16s %-5s air %.2f top %+.2f over the shoulder (%+.2f over the head) %.2f s after the pop (%.2f of it), over it for %.2f s, near the top %.2f s, up %.1f down %.1f m/s; over the hips -0.2 s %.2f pop %.2f half %.2f touch %.2f +0.2 %.2f"
                  % (r[0], r[1], r[2], r[3], r[4], r[16], r[5], r[6], r[7], r[8], r[9], r[10], r[11], r[12], r[13], r[14], r[15]))


def q(v, p):
    v = sorted(v)
    return v[int(round(p * (len(v) - 1)))]


for nm in ("front", "back"):
    for what, f in (("on the flat", lambda r: r[0] not in ("crooked", "boardslide", "fifty_fifty", "tailslide", "feeble")), ("on to an edge", lambda r: r[0] in ("crooked", "boardslide", "fifty_fifty", "tailslide", "feeble"))):
        R = [r for r in rows if r[2] == nm and f(r)]
        if len(R) > 3:
            print("%s, %s (%d): " % (nm, what, len(R)) + "; ".join("%s %.2f %.2f %.2f" % (n, q([r[k] for r in R], .15), q([r[k] for r in R], .5), q([r[k] for r in R], .85)) for n, k in (("top", 4), ("when", 5), ("share", 6), ("over", 7), ("held", 8), ("up", 9), ("down", 10), ("hips -0.2", 11), ("pop", 12), ("half", 13), ("touch", 14), ("+0.2", 15))))
