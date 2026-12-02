#!/usr/bin/env python3
"""Our numbers beside the games' and beside real skating.

  compare.py [--ours research/measure_ours/ours.json] [--camera research/camera/after_04.json] [--out research/measure_ours/compare.md]

What each rule means:
  less / more      better than both games' means in that direction
  real             inside the range measured on real skaters (research/track/measures_real.md), where the games are not
  within           inside the two games' ranges put together, or between a game and real skating
  at most ...      a number from the brief, or one of ours (the row says which)
Every row says which rule it used. Exit code 1 if a row fails.

When the rules were written. Most were written before our numbers were read. Four were not, and the table marks them:
  "Ollie ... (shortest tap)", "Grind: contact to settled pose", "Manual: touchdown to settled balance" and "Vert ... (largest)"
were written or changed after our first numbers were seen, so a "yes" there says less. The grind and manual rows also
compare two different readings (theirs by eye, ours by joint distance); for a like-for-like reading see the by-eye report
named in NOTES.md (a fresh agent reads our film with the method of research/measure_games.md).
"""
import argparse
import json
import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))

# name, our key, games' key (after "thps34." / "thps12."), real (mean, min, max) or None, rule, why
# rows whose rule was written or changed after our first numbers were seen
LATE = {"Ollie: wheels off to touchdown, s (shortest tap)", "Grind: contact to settled pose, s", "Manual: touchdown to settled balance, s", "Vert: coping to wheels on ramp, s (largest)"}

ROWS = [
    ("Button let go to wheels off, drawn frames", "ollie: button let go to wheels off, drawn frames", None, None, ("at most", 2.0), "PROMPT: answers a button within two frames"),
    ("Ollie: wheels off to touchdown, s (shortest tap)", "ollie: wheels off to touchdown, s|min", "ollie.wheels_off_to_touchdown", (0.47, 0.40, 0.55), ("within",), "a tap should be as quick as theirs or as a real one"),
    ("Flip: board turning, s", "flip: board turning, s", "flip.flat_rotation_time", (0.38, 0.30, 0.45), ("within",), "real kickflips take 0.38 s to the catch"),
    ("Flip: feet back on board, share of air time", "flip: feet back on board, share of air time", "flip.catch_fraction_of_air", (0.70, 0.5, 0.85), ("within",), "caught after the middle of the air, as in both"),
    ("Landing: touchdown to lowest crouch, s", "landing: touchdown to lowest crouch, s", "landing.flat_touchdown_to_lowest", (0.23, 0.13, 0.34), ("real",), "the games go down in 4 frames, people in 0.23 s"),
    ("Landing: lowest to rolling stance, s", "landing: lowest to rolling stance, s", "landing.flat_lowest_to_rolling_stance", (0.47, 0.27, 0.87), ("real",), "people need 0.47 s, the games 0.21"),
    ("Landings with the pose replaced in one frame, share", "landings in which the pose is replaced in one frame, share", "landing.share_with_pose_replaced_in_one_frame", None, ("less",), "a quarter of theirs jump"),
    ("Grind: contact to settled pose, s", "grind: contact to settled pose, s", "grind.contact_to_settled_pose", None, ("at most", 0.45), "theirs read by eye, ours by joint distance (the harder reading); on real footage the lowest point is 0.14 s after the lock"),
    ("Grind: pulled onto the edge in three frames, board lengths", "grind: pull onto the edge in three frames, board lengths", "grind.pull_onto_rail_boards", None, ("less",), "PROMPT: never pulled from a distance"),
    ("Manual: touchdown to settled balance, s", "manual: touchdown to settled balance, s", "manual.touchdown_to_settled_balance", None, ("at most", 0.45), "as for grinds"),
    ("Push: share of the way the planted foot slides", "push: share of the board's way the planted foot slides (the ankle turns over it)", "push.foot_slides_share_of_travel", None, ("less",), "foot slip"),
    ("Cruise speed, m/s", "cruise speed, m/s", "speed.cruise", (5.5, 3.5, 8.0), ("real",), "theirs is a car's speed"),
    ("Carve: lean short of what balance needs, deg", "carve: lean short, deg", "carve.lean_short", None, ("less",), "theirs lean 10 where 76 are needed"),
    ("Vert: coping to wheels on ramp, s (largest)", "vert: coping to wheels on ramp, s|max", "vert.air_coping_to_touchdown", None, ("more",), "a big air is as long as theirs, at real gravity"),
    ("Camera: time to come round behind him, s", "camera: yaw_time_constant", "camera.yaw_time_constant_cruise", None, ("between", 0.15, 0.36), "as quick to follow as theirs, not so quick that it whips"),
    ("Camera behind, m", "camera: distance", "camera.distance_behind_cruise", None, ("less",), "PROMPT: close and low"),
    ("Camera above ground, m", "camera: height", "camera.height_above_ground_cruise", None, ("less",), "PROMPT: close and low"),
    ("Skater's height rolling, share of frame", "camera: picture_height_rolling", "picture_height.rolling", None, ("more",), "close"),
    ("Skater seen, share of frames", "camera: seen", None, None, ("at least", 0.999), "PROMPT: skater always visible"),
    ("Camera jumps, per minute", "camera: jumps", "camera.camera_jumps_per_minute", None, ("less",), "view somewhere else in the next picture"),
]




def games(T, key):
    out = []
    if key == "carve.lean_short":
        # the lean that balances speed times heading rate, minus the change of lean that is seen
        import math
        for g in ("thps34", "thps12"):
            a = T[g + ".speed.cruise"]["mean"] * math.radians(T[g + ".turning.heading_rate_in_carves"]["mean"])
            out.append((g, {"mean": math.degrees(math.atan(a / 9.81)) - T[g + ".turning.body_lean_change"]["mean"]}))
        return out
    for g in ("thps34", "thps12"):
        for k, v in T.items():
            if k == g + "." + key and v.get("mean") is not None:
                out.append((g, {"mean": v["mean"], "min": v.get("min") if v.get("min") is not None else v["mean"], "max": v.get("max") if v.get("max") is not None else v["mean"]}))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ours", default=os.path.join(ROOT, "research", "measure_ours", "ours.json"))
    ap.add_argument("--camera", default=os.path.join(ROOT, "research", "camera", "after_04.json"))
    ap.add_argument("--out", default=os.path.join(ROOT, "research", "measure_ours", "compare.md"))
    ap.add_argument("--keys", action="store_true", help="list the games' keys")
    a = ap.parse_args()
    T = json.load(open(os.path.join(ROOT, "research", "measure_games.json")))["targets"]
    if a.keys:
        for k, v in T.items():
            print(k, v.get("mean"), v.get("min"), v.get("max"), v.get("n"), v.get("unit"))
        return
    O = json.load(open(a.ours))
    C = json.load(open(a.camera))
    C = C.get("result", C)
    for k in ("distance", "height", "picture_height_rolling", "seen", "yaw_time_constant"):
        if k in C:
            O["camera: " + k] = {"mean": C[k], "n": 1}
    if "jumps_per_min" in C:
        O["camera: jumps"] = {"mean": C["jumps_per_min"], "n": 1}
    O["carve: lean short, deg"] = {"mean": max(0.0, O["carve: lean a balanced rider needs, deg"]["mean"] - O["carve: lean of the body, deg"]["mean"]), "n": 1}
    lines = ["# Ours beside theirs", "", "Made by `tools/measure/compare.py`; our numbers by `game/tests/measure_ours.gd` and `game/tests/camera_test.gd`,", "theirs from `research/measure_games.json`, real skating from `research/track/measures_real.md`.", "",
             "| | ours | THPS 3+4 | THPS 1+2 | real skating | rule | holds |", "|---|---|---|---|---|---|---|"]
    bad = 0
    for name, key, gk, real, rule, why in ROWS:
        k, _, part = key.partition("|")
        v = O.get(k)
        if v is None:
            lines.append("| %s | not measured | | | | %s | **no** |" % (name, rule[0]))
            bad += 1
            continue
        val = v[part] if part else v["mean"]
        gs = games(T, gk) if gk else []
        cells = {g: "%.3g (%.3g to %.3g)" % (x["mean"], x.get("min", x["mean"]), x.get("max", x["mean"])) for g, x in gs}
        ok = False
        if rule[0] == "at most":
            ok = val <= rule[1] + 1e-6
        elif rule[0] == "at least":
            ok = val >= rule[1]
        elif rule[0] == "between":
            ok = rule[1] <= val <= rule[2]
        elif rule[0] == "less":
            ok = bool(gs) and all(val <= x["mean"] for _, x in gs)
        elif rule[0] == "more":
            ok = bool(gs) and all(val >= x["mean"] for _, x in gs)
        elif rule[0] == "real":
            ok = real is not None and real[1] <= val <= real[2]
        elif rule[0] == "within":
            lo = min([x.get("min", x["mean"]) for _, x in gs] + ([real[1]] if real else []))
            hi = max([x.get("max", x["mean"]) for _, x in gs] + ([real[2]] if real else []))
            ok = lo <= val <= hi
        bad += 0 if ok else 1
        rng = " (%.3g to %.3g)" % (v["min"], v["max"]) if "min" in v and not part else ""
        lines.append("| %s | %.3g%s | %s | %s | %s | %s: %s | %s |" % (name, val, rng, cells.get("thps34", "-"), cells.get("thps12", "-"),
                     "%.3g (%.3g to %.3g)" % real if real else "-", " ".join(str(r) for r in rule), why + (" (rule written after our first numbers were seen)" if name in LATE else ""), "yes" if ok else "**no**"))
    lines += ["", "%d rows, %d do not hold." % (len(ROWS), bad)]
    open(a.out, "w").write("\n".join(lines) + "\n")
    print("\n".join(lines))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
