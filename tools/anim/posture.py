"""Our rider's posture beside tracked skaters', move by move.

    godot --headless --path game -s res://tests/posture.gd -- --json $PWD/work/posture/NAME.json
    .venv/bin/python -I tools/anim/posture.py work/posture/NAME.json [--only grind]

Ours is the median over the steady part of the move; the tracked ones are single pictures (research/track/poses.json).
Study-only footage may be measured; it is marked "study". Nothing of it goes into the game.
"""
import argparse
import json
import os
import statistics as st

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
KEYS = ["hip_height", "knee_l", "knee_r", "hipflex_l", "hipflex_r", "trunk_lean", "trunk_fwd", "trunk_along", "shoulder_yaw", "hip_yaw", "elbow_l", "elbow_r", "hand_l_hip", "hand_r_hip",
        "foot_l_x", "foot_r_x"]

# ours: (move, how to find the steady part), tracked poses to lay beside it
ROWS = [
    ("grind 50-50", ("ledge 5050", "grind", "5050"), ["fifty_fifty_b", "fifty_fifty_bs", "fifty_fifty_ledge", "fifty_back", "ledge_grind", "rail_5050", "rail_grind"]),
    ("grind 5-0", ("ledge 5-0", "grind", "50"), ["five_o", "five_o_coping"]),
    ("nosegrind", ("ledge nosegrind", "grind", "nose"), ["nosegrind_back"]),
    ("crooked", ("ledge crook", "grind", "crook"), ["crooked", "crooked_b"]),
    ("smith", ("ledge smith", "grind", "smith"), []),
    ("feeble", ("ledge smith", "grind", "feeble"), ["feeble_lock", "feeble", "feeble_low"]),
    ("boardslide", ("ledge board", "grind", "board"), ["boardslide_pivot", "boardslide_bar", "boardslide", "boardslide_mid", "rail_boardslide"]),
    ("lipslide", ("ledge lip", "grind", "lip"), ["lipslide"]),
    ("noseslide", ("ledge noseslide", "grind", "noseslide"), ["noseslide"]),
    ("tailslide", ("ledge tailslide", "grind", "tailslide"), ["tailslide_b", "tailslide", "tailslide_mid"]),
    ("manual", ("manual", "manual", 1), ["manual_c", "manual_a", "manual", "manual_b"]),
    ("nose manual", ("nose manual", "manual", -1), ["manual_nose"]),
    ("indy", ("grab indy", "grab", "indy"), ["grab_indy", "air_indy"]),
    ("melon", ("grab melon", "grab", "melon"), ["grab_melon", "air_melon"]),
    ("mute", ("grab mute", "grab", "mute"), []),
    ("stale", ("grab stale", "grab", "stale"), []),
    ("nosegrab", ("grab nose", "grab", "nose"), []),
    ("tailgrab", ("grab tail", "grab", "tail"), []),
    ("method", ("grab method", "grab", "method"), []),
    ("crail", ("grab crail", "grab", "crail"), []),
]


def steady(frames, key, val):
    fr = [f for f in frames if f[key] == val]
    if key == "grab":
        fr = fr[len(fr) // 2:]
    elif len(fr) > 40:
        fr = fr[27:-6]
    return fr


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("ours")
    ap.add_argument("--only", default="")
    a = ap.parse_args()
    ours = {m["name"]: m for m in json.load(open(a.ours))["moves"]}
    poses = json.load(open(os.path.join(ROOT, "research", "track", "poses.json")))["poses"]
    print("%-22s" % "" + " ".join("%10s" % k[:10] for k in KEYS))
    for title, (move, key, val), names in ROWS:
        if a.only not in title or move not in ours:
            continue
        fr = steady(ours[move]["frames"], key, val)
        if fr:
            print("%-22s" % ("OURS " + title) + " ".join("%10.2f" % st.median(f[k] for f in fr) for k in KEYS) + "   n=%d" % len(fr))
        else:
            print("%-22s" % ("OURS " + title) + "   (never in it)")
        for n in names:
            if n in poses:
                p = poses[n]
                print("%-22s" % ("  " + n[:17] + ("" if p["open"] else " st")) + " ".join("%10.2f" % (p["angles"].get(k) if p["angles"].get(k) is not None else float("nan")) for k in KEYS) + "   " + p["grade"])


if __name__ == "__main__":
    main()
