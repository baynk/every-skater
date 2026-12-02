#!/usr/bin/env python3
"""A library of named key poses, each one frame of a published segment.

  poses.py            writes research/track/poses.json and research/track/check/poses.jpg, poses_open.jpg (second round; skeletons only, no pictures)
"""
import json
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np

# name: (segment, video frame, extras)     extras: grade="C" to mark a pose down, side=True when the feet are side by side or across the board, note="..."
P = {
    # riding
    "ride_relaxed": ("may_relax_goofy", 2210, {}),
    "ride_relaxed_b": ("may_lip_dropin", 1562, {}),
    "ride_easy": ("ele_rail_ollie", 3026, {}),
    "ride_upright": ("ele_rail_ollie", 3122, {}),
    "ride_low": ("may_pump_roll", 1474, {}),
    "ride_carve_exit": ("may_carve_flat", 2950, {}),
    "rollaway": ("kickflip_c", 107, {}),
    "ride_fakie": ("ele_man_land", 5580, dict(note="rolling backwards: the left foot leads but the rider is goofy, so the chest is closed")),
    # pushing
    "push_follow": ("kenya_push", 6, dict(note="pushing leg still behind after the push before")),
    "push_swing": ("kenya_push", 12, {}),
    "push_pass": ("kenya_push", 18, {}),
    "push_plant": ("kenya_push", 23, {}),
    "push_drive": ("kenya_push", 25, {}),
    "push_extend": ("kenya_push", 28, {}),
    "push_plant_b": ("ele_rail_push", 3000, dict(note="lower arms and shins partly behind railings")),
    "push_extend_b": ("ele_rail_push", 3005, {}),
    "push_recover": ("ele_rail_push", 3012, {}),
    "push_foot_on": ("ele_rail_push", 3018, {}),
    "push_plant_c": ("par_push2", 1110, dict(note="legs and hips only")),
    # crouch and pop
    "crouch_start": ("ele_rail_ollie", 3036, {}),
    "crouch_low": ("ollie_c2", 42, {}),
    "crouch_low_b": ("ele_rail_ollie", 3043, {}),
    "crouch_low_deep": ("par_barrel2", 2479, {}),
    "crouch_low_square": ("ele_tailslide", 4871, dict(note="chest square to travel, before a frontside tailslide")),
    "crouch_extend": ("ollie_c2", 48, {}),
    "pop_extend": ("ollie_c2", 51, {}),
    "pop_extend_high": ("par_barrel2", 2488, {}),
    # ollie
    "ollie_mid45": ("ollie_c2", 54, {}),
    "ollie_mid45_b": ("ollie_c1", 34, {}),
    "ollie_level_apex": ("ollie_c2", 57, {}),
    "ollie_apex_high": ("par_barrel2", 2493, {}),
    "ollie_descend": ("ollie_c1", 39, {}),
    # landing
    "land_touch": ("ollie_c2", 62, {}),
    "land_low": ("ollie_c2", 67, {}),
    "land_touch_drop": ("ele_rail_ollie", 3086, dict(note="off a handrail to flat")),
    "land_low_drop": ("ele_rail_ollie", 3092, {}),
    "land_touch_big": ("may_stair_land", 570, dict(note="down about eleven stairs")),
    "land_low_big": ("may_stair_land", 578, dict(note="right knee and foot lost in dust", grade="C")),
    "land_low_ledge": ("par_ledge_land", 2951, {}),
    "land_sketchy_low": ("may_white_dropin", 3686, dict(side=True)),
    "land_sketchy_set": ("may_white_dropin", 3702, dict(side=True)),
    "land_fakie_low": ("may_rail_fakie", 5681, {}),
    "hand_down_save": ("ilo_save", 2990, dict(side=True)),
    "drop_off_low": ("kenya_manual", 127, {}),
    # flips
    "kick_crouch": ("kickflip_c", 66, {}),
    "kick_pop": ("kickflip_c", 75, {}),
    "flick_peak": ("kickflip_c", 78, {}),
    "flip_float": ("kickflip_c", 81, {}),
    "flip_float_b": ("may_white_kf50", 3642, {}),
    "catch_high": ("kickflip_c", 84, {}),
    "kick_touch": ("kickflip_c", 87, {}),
    "kick_low": ("kickflip_c", 90, {}),
    "shoveit_pop": ("shoveit_c", 67, {}),
    "shoveit_float": ("shoveit_c", 72, {}),
    "shoveit_catch": ("shoveit_c", 75, {}),
    # grinds, slides, manuals
    "manual": ("ele_ledge_man", 5500, {}),
    "manual_b": ("ele_white_man", 466, {}),
    "manual_c": ("kenya_manual", 100, {}),
    "fifty_fifty": ("ele_rail_ollie", 3072, dict(note="down a handrail, weight on the back truck; board yaw uncertain")),
    "fifty_fifty_fence": ("may_white_kf50", 3653, {}),
    "ledge_grind": ("par_static_ledge", 2920, dict(note="lean along the board reads too far back")),
    "boardslide": ("may_boardslide", 5922, dict(side=True)),
    "boardslide_b": ("may_boardslide2", 5647, dict(side=True)),
    "tailslide": ("ele_tailslide", 4897, {}),
    # transition
    "carve_heelside": ("may_carve_flat", 2977, {}),
    "carve_heelside_out": ("may_carve_flat", 2990, {}),
    "wall_up": ("may_carve_close", 2898, {}),
    "wall_vertical": ("may_carve_close", 2903, {}),
    "lip_kickturn": ("may_carve_close", 2923, {}),
    "wall_down": ("may_carve_close", 2936, {}),
    "pump_low": ("may_pump_roll", 1457, {}),
    "pump_extend": ("may_pump_roll", 1466, {}),
    "air_reach": ("may_bowl_air1", 1166, {}),
    "air_grab": ("may_bowl_air1", 1178, dict(note="front hand on the heel edge (melon)")),
    "air_release": ("may_bowl_air1", 1187, {}),
    "air_reentry": ("may_bowl_air1", 1198, {}),
    "bowl_land": ("may_bowl_air1", 1205, {}),
    "lip_stall": ("may_lip_dropin", 1513, {}),
    "drop_in": ("may_lip_dropin", 1525, {}),
    "drop_in_vertical": ("may_lip_dropin", 1535, {}),
    "drop_in_compress": ("may_lip_dropin", 1542, {}),
    "drop_in_flat": ("may_lip_dropin", 1551, {}),
    # falling
    "bail_air": ("may_slam_bail", 961, {}),
    "bail_foot_down": ("may_slam_bail", 967, {}),
    "bail_reach": ("may_slam_bail", 974, {}),
    "bail_roll": ("may_slam_bail", 981, {}),
    "bail_slide": ("may_slam_bail", 990, {}),
    "get_up_push": ("may_slam_bail", 1000, {}),
    "get_up_plant": ("may_slam_bail", 1008, {}),
    "get_up_rise": ("may_slam_bail", 1016, {}),
    "stand_idle": ("may_slam_bail", 1040, {}),
}
import moves_open                                                  # noqa: E402
P.update(moves_open.P)
# what no footage with a known open licence shows
MISSING = ["smith", "lipslide", "a whole nosegrind (only the end of a backwards one)", "a noseslide of more than a quarter of a second", "mute and stalefish airs", "rock to fakie", "pumping in a large clear picture (the open film is small and from 1980)",
           "a manual on the back wheels seen from the side with both arms (the open one, `kenya_manual`, is from the side and behind)", "a big stair landing with a clean roll-away filmed at 24 pictures a second or more from the side (the ones at 50 end in a fall or a save)",
           "a roll-in or drop-in from standing on the deck", "an ollie, kickflip or flip-in grind filmed at more than 50 real pictures a second"]


def nearest(frames, n):
    return min(frames, key=lambda f: abs(f["n"] - n))


def build():
    import segio
    recs, out = {}, {}
    for name, (seg, n, more) in P.items():
        r = recs.setdefault(seg, json.load(open(os.path.join(segio.OUT, seg + ".json"))))
        f = nearest(r["frames"], n)
        if abs(f["n"] - n) > 2:
            raise ValueError(f"{name}: frame {n} is not near a kept frame of {seg}")
        q = dict(grade=max(r["grade"], more.get("grade", "A")), open=r["source"]["open_licence"], source=dict(file=r["source"]["file"], frame=f["n"], segment=seg, t=f["t"], video_seconds=segio.place(seg, f["n"]).get("start")),
                 mirrored=r["mirrored"], joints=f["joints"], joint_conf=f["joint_conf"], conf=f["conf"], foot_contact=f["foot_contact"], board=f["board"], angles=f["angles"], notes=more.get("note", ""))
        if more.get("side"):
            q["feet_side_by_side"] = True
        out[name] = q
    return out


def draw(poses, file="poses.jpg"):
    """Contact sheets of the poses, drawn from the numbers only."""
    import cv2
    import segio
    import skeleton as sk
    import sheets
    import export
    inv = {w: k for k, w in export.OUT_NAMES.items()}
    tiles = []
    sz = 170
    for name, q in poses.items():
        X = np.zeros((sk.NJ, 3))
        for w, v in q["joints"].items():
            if w in inv:
                X[sk.J[inv[w]]] = v
        h = X[sk.J["head"]]
        X[sk.J["lear"]] = X[sk.J["rear"]] = h
        if q["board"]:
            X[sk.J["nose_b"]], X[sk.J["tail_b"]] = q["board"]["nose"], q["board"]["tail"]
        used = X[[sk.J[m] for m in ("head", "lhand", "rhand", "lhip", "rhip", "lkne", "rkne", "ltoe", "rtoe", "lheel", "rheel")] + ([sk.J["nose_b"], sk.J["tail_b"]] if q["board"] else [])]
        mid = (used.min(0) + used.max(0)) / 2
        ctr, k = np.array([mid[0], 0.7, mid[2]]), sz / 2.2
        a = sheets.draw(X, np.array([1., 0, 0]), np.array([0, 1., 0]), np.array([0, 0, 1.]), sz, k, ctr, q["board"] is not None)
        b = sheets.draw(X, np.array([0, 0, -1.]), np.array([0, 1., 0]), np.array([1., 0, 0]), sz, k, ctr, q["board"] is not None)
        t = np.hstack([a, b])
        cv2.putText(t, f"{name} {q['grade']}", (3, 12), 0, 0.38, (0, 255, 255), 1, cv2.LINE_AA)
        cv2.rectangle(t, (0, 0), (2 * sz - 1, sz - 1), (70, 70, 70), 1)
        tiles.append(t)
    cols = 6
    while len(tiles) % cols:
        tiles.append(np.zeros_like(tiles[0]))
    S = np.vstack([np.hstack(tiles[i:i + cols]) for i in range(0, len(tiles), cols)])
    out = os.path.join(segio.OUT, "check", file)
    for q in (80, 70, 60, 50, 40, 30):
        cv2.imwrite(out, S, [cv2.IMWRITE_JPEG_QUALITY, q])
        if os.path.getsize(out) < 400_000:
            break
    print(out, S.shape, os.path.getsize(out) // 1000, "KB")


def main():
    import segio
    out = build()
    segio.jsave(os.path.join(segio.OUT, "poses.json"), dict(about="Named key poses. Joints in metres of a 1.78 m rider; X travel, Y up, Z to the rider's right facing travel; origin at the middle of the deck surface (no board: on the ground under the pelvis). "
                "Every pose is for a left-foot-forward rider; mirrored = true when the rider filmed was goofy. See INDEX.md.", missing=MISSING, poses=out), indent=None)
    print(len(out), "poses", {g: sum(q["grade"] == g for q in out.values()) for g in "ABC"})
    draw({k: q for k, q in out.items() if k not in moves_open.P})
    draw({k: q for k, q in out.items() if k in moves_open.P}, "poses_open.jpg")


if __name__ == "__main__":
    main()
