#!/usr/bin/env python3
"""Timings, heights and angles per move, gathered over every segment graded A or B (C: timings only).

  measures.py        writes research/track/measures_real.json and .md from the fits (same numbers as the exported JSON)
"""
import json
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np

YAW = {"shoulder_yaw", "hip_yaw", "board_yaw", "shoulder_yaw_travel", "head_yaw", "head_yaw_chest", "board_roll", "toe_l_yaw", "toe_r_yaw", "trunk_fwd", "trunk_along"}

# move -> [(segment, {event name in the move: event name in the segment})]
E = lambda *a, **k: dict({x: x for x in a}, **k)                                                        # noqa: E731
MOVES = {
    "ride": [("may_relax_goofy", E("relaxed")), ("may_lip_dropin", E(relaxed="upright")), ("may_pump_roll", E("relaxed")), ("ele_rail_ollie", E(relaxed=3026, rollaway=3122)),
             ("kickflip_c", E(rollaway=106)), ("ele_white_kfout", E(rollaway="upright")), ("shoveit_c", E(relaxed=36, rollaway=100)), ("kenya_manual", E(relaxed=46, rollaway=136))],
    "ride_fakie": [("ele_man_land", E(relaxed=5580))],
    "push": [("kenya_push", E("push_pass", "push_plant", "push_toe_off", "push_recover")), ("ele_rail_push", E("push_plant", "push_toe_off", "push_recover", "push_foot_on")),
             ("par_push2", E("push_plant", "push_toe_off", "push_recover", "push_plant2", "push_toe_off2")), ("h8_push3", E("push_plant", "push_toe_off", "push_recover", "push_foot_on"))],
    "crouch": [("ollie_c1", E("crouch_low", "extend_start", "pop")), ("ollie_c2", E("crouch_low", "extend_start", "pop")), ("kickflip_c", E("crouch_low", "extend_start", "pop")), ("shoveit_c", E("crouch_start", "crouch_low", "extend_start", "pop")),
               ("par_static_ledge", E("crouch_start", "crouch_low", "extend_start", "pop")), ("ele_ledge_man", E("crouch_low", "extend_start", "pop")), ("ele_rail_ollie", E("crouch_low", "extend_start", "pop")),
               ("ele_tailslide", E("crouch_start", "crouch_low", "extend_start", "pop")), ("ele_white_man", E("crouch_low", "extend_start", "pop")), ("kenya_manual", E("crouch_start", "crouch_low", "extend_start", "pop")),
               ("par_barrel1", E("crouch_low", "extend_start", "pop")), ("par_barrel2", E("crouch_low", "extend_start", "pop")), ("may_boardslide", E("crouch_low", "extend_start", "pop")), ("may_boardslide2", E("crouch_low", "extend_start", "pop"))],
    "ollie": [("ollie_c1", E("pop", "apex", "touchdown")), ("ollie_c2", E("pop", "apex", "touchdown")), ("par_barrel1", E("pop", "wheels_off", "apex")), ("par_barrel2", E("pop", "wheels_off", "apex", "touchdown")),
              ("ele_ledge_man", E("pop", "wheels_off", "apex", touch_up="touchdown")), ("ele_white_man", E("pop", "wheels_off", "apex", touch_up="touchdown")), ("ele_rail_ollie", E("pop", "wheels_off", "apex", touch_up="lock_in"))],
    "kickflip": [("kickflip_c", E("crouch_low", "pop", "feet_off", "apex", "catch", "touchdown")), ("may_white_kf50", E("pop", "feet_off", "apex", "catch", touch_up="lock_in")), ("ele_white_kfout", E("pop", "feet_off", "apex", "catch", "touchdown"))],
    "shoveit": [("shoveit_c", E("crouch_low", "pop", "feet_off", "apex", "catch", "touchdown", "back_foot_on", "low", "upright"))],
    "manual": [("ele_ledge_man", E("manual_start", "manual_end", manual_mid=5500)), ("ele_white_man", E("manual_start", "manual_end", manual_mid=466)), ("kenya_manual", E("manual_start", "manual_end", manual_mid=100))],
    "fifty_fifty": [("ele_rail_ollie", E("lock_in", "off", mid="grind_low")), ("may_white_kf50", E("lock_in", "off", mid="grind_mid")), ("par_static_ledge", E("lock_in", off="exit_pop", mid=2922))],
    "boardslide": [("may_boardslide", E("pop", "lock_in", "off", "touchdown", mid="slide_mid")), ("may_boardslide2", E("pop", "lock_in", "off", "touchdown", mid="slide_mid"))],
    "tailslide": [("ele_tailslide", E("pop", "lock_in", "off", "touchdown", mid=4897))],
    "landing": [("ollie_c1", E("touchdown", "low")), ("ollie_c2", E("touchdown", "low")), ("kickflip_c", E("touchdown", "low", "upright")), ("shoveit_c", E("touchdown", "low", "upright")), ("par_barrel2", E("touchdown", "low", "upright")),
                ("ele_rail_ollie", E("touchdown", "low", "upright")), ("par_ledge_land", E("touchdown", "low", "upright")), ("ele_tailslide", E("touchdown", "low", "upright")), ("may_boardslide", E("touchdown", "low", "upright")),
                ("ele_white_kfout", E("touchdown", "low", "upright")), ("kenya_manual", E("low", touchdown="drop_touchdown"))],
    "landing_big": [("may_stair_land", E("touchdown", "low", "upright"))],
    "landing_sketchy": [("may_white_dropin", E("touchdown", "low", "upright")), ("may_rail_fakie", E("touchdown", "low")), ("ilo_save", E(touchdown="hand_down", low="hand_up", upright="upright"))],
    "wall": [("may_carve_close", E("wall_enter", "vertical", "lip", "pivot", "reentry", "flat")), ("may_lip_dropin", E("wall_enter", "lip")), ("may_bowl_air1", E("wall_enter", "lip")), ("may_bowl_slam", E("wall_enter", "lip"))],
    "carve_heelside": [("may_carve_flat", E("carve_start", "carve_low", "carve_out", mid=2980))],
    "pump": [("may_pump_roll", E("pump_start", "pump_low", "extend", "relaxed"))],
    "drop_in": [("may_lip_dropin", E("stall", "drop_start", "vertical", "compress", "flat", "upright"))],
    "air_grab": [("may_bowl_air1", E("crouch_low", "wall_enter", "lip", "grab", "apex", "release", "reentry", "flat")), ("may_bowl_slam", E("crouch_low", "wall_enter", "lip", "grab", "apex", "release"))],
    "bail": [("may_slam_bail", E("board_lost", "first_foot", "hand_impact", "body_impact", "slide_end"))],
    "get_up": [("may_slam_bail", E("slide_end", "push_up", "one_foot_plant", "rise", "upright"))],
}
# move -> [(label, from event, to event)]
TIMES = {
    "push": [("foot on ground", "push_plant", "push_toe_off"), ("foot on ground (second push)", "push_plant2", "push_toe_off2"), ("toe off to furthest back/recover", "push_toe_off", "push_recover"), ("toe off to foot back on board", "push_toe_off", "push_foot_on"),
             ("pass the board to plant", "push_pass", "push_plant"), ("plant to next plant", "push_plant", "push_plant2")],
    "crouch": [("start of crouch to lowest", "crouch_start", "crouch_low"), ("lowest to start of extension", "crouch_low", "extend_start"), ("extension to pop", "extend_start", "pop"), ("lowest to pop", "crouch_low", "pop")],
    "ollie": [("pop to wheels off", "pop", "wheels_off"), ("pop to apex", "pop", "apex"), ("apex to touchdown", "apex", "touchdown"), ("pop to touchdown on flat", "pop", "touchdown"), ("pop to touchdown on something higher", "pop", "touch_up")],
    "kickflip": [("lowest to pop", "crouch_low", "pop"), ("pop to both feet off", "pop", "feet_off"), ("pop to apex", "pop", "apex"), ("pop to catch", "pop", "catch"), ("catch to touchdown", "catch", "touchdown"), ("pop to touchdown", "pop", "touchdown"),
                 ("pop to lock-in on fence", "pop", "touch_up")],
    "shoveit": [("lowest to pop", "crouch_low", "pop"), ("pop to apex", "pop", "apex"), ("pop to front foot catch", "pop", "catch"), ("pop to touchdown", "pop", "touchdown"), ("touchdown to back foot on", "touchdown", "back_foot_on"), ("touchdown to lowest", "touchdown", "low"), ("lowest to upright", "low", "upright")],
    "manual": [("length", "manual_start", "manual_end")],
    "fifty_fifty": [("length", "lock_in", "off")],
    "boardslide": [("pop to lock-in", "pop", "lock_in"), ("length", "lock_in", "off"), ("off to touchdown", "off", "touchdown")],
    "tailslide": [("pop to lock-in", "pop", "lock_in"), ("length", "lock_in", "off"), ("off to touchdown", "off", "touchdown")],
    "landing": [("touchdown to lowest", "touchdown", "low"), ("lowest to upright", "low", "upright")],
    "landing_big": [("touchdown to lowest", "touchdown", "low"), ("lowest to upright", "low", "upright")],
    "landing_sketchy": [("touchdown to lowest", "touchdown", "low"), ("lowest to upright", "low", "upright")],
    "wall": [("wheels on wall to lip", "wall_enter", "lip"), ("lip to pivot", "lip", "pivot"), ("pivot to re-entry", "pivot", "reentry"), ("re-entry to flat", "reentry", "flat")],
    "carve_heelside": [("start to lowest", "carve_start", "carve_low"), ("start to out", "carve_start", "carve_out")],
    "pump": [("start to lowest", "pump_start", "pump_low"), ("lowest to extended", "pump_low", "extend"), ("extended to relaxed", "extend", "relaxed")],
    "drop_in": [("sitting on the lip to tipping in", "stall", "drop_start"), ("tipping in to board on the wall, vertical", "drop_start", "vertical"), ("vertical to deepest compression", "vertical", "compress"), ("deepest to flat", "compress", "flat"), ("flat to upright", "flat", "upright")],
    "air_grab": [("wheels on wall to lip", "wall_enter", "lip"), ("lip to grab", "lip", "grab"), ("grab to apex", "grab", "apex"), ("apex to release", "apex", "release"), ("grab held", "grab", "release"), ("release to re-entry", "release", "reentry"), ("lip to re-entry", "lip", "reentry"), ("re-entry to flat", "reentry", "flat")],
    "bail": [("board lost to first foot", "board_lost", "first_foot"), ("first foot to hand", "first_foot", "hand_impact"), ("hand to body", "hand_impact", "body_impact"), ("body to end of slide", "body_impact", "slide_end")],
    "get_up": [("end of slide to push up", "slide_end", "push_up"), ("push up to one foot planted", "push_up", "one_foot_plant"), ("planted to rising", "one_foot_plant", "rise"), ("rising to upright", "rise", "upright"), ("end of slide to upright", "slide_end", "upright")],
}
import moves_open                                                  # noqa: E402
for _m, _rows in moves_open.MOVES.items():
    MOVES.setdefault(_m, [])
    MOVES[_m] = MOVES[_m] + _rows
for _m, _rows in moves_open.TIMES.items():
    TIMES[_m] = TIMES.get(_m, []) + _rows
KEYS = ["hip_height", "knee_l", "knee_r", "hipflex_l", "hipflex_r", "trunk_lean", "trunk_fwd", "trunk_along", "shoulder_yaw", "hip_yaw", "elbow_l", "elbow_r", "hand_l_hip", "hand_r_hip", "hand_l_head", "hand_r_head",
        "head_pitch", "head_yaw", "head_yaw_chest", "board_pitch", "board_yaw", "board_roll", "com_x", "com_y", "com_z", "foot_l_x", "foot_r_x", "foot_l_h", "foot_r_h", "toe_l_yaw", "toe_r_yaw"]
BODY_KEYS = [k for k in KEYS if not k.startswith(("board", "com", "foot", "toe"))]
NICE = dict(hip_height="hip height (of standing)", knee_l="front knee", knee_r="back knee", hipflex_l="front hip", hipflex_r="back hip", trunk_lean="trunk lean", trunk_fwd="lean to toes", trunk_along="lean to nose", shoulder_yaw="shoulders vs board",
            hip_yaw="hips vs board", elbow_l="front elbow", elbow_r="back elbow", hand_l_hip="front hand over hips (m)", hand_r_hip="back hand over hips (m)", hand_l_head="front hand over head (m)", hand_r_head="back hand over head (m)",
            head_pitch="head pitch", head_yaw="head yaw vs travel", board_pitch="board pitch", board_yaw="board yaw vs travel", com_x="mass along board (m)", com_z="mass toward toes (m)", foot_l_x="front foot along board (m)", foot_r_x="back foot along board (m)")


def wrap(a):
    return (np.asarray(a) + 180) % 360 - 180


def sample(A, ns, v, slack=0.6):
    """All measures at (fractional) video frame v, or None when v lies outside the frames kept."""
    ns = np.asarray(ns, float)
    if v < ns[0] - slack or v > ns[-1] + slack:
        return None
    k = np.arange(len(ns), dtype=float)
    i = float(np.interp(v, ns, k))
    out = {}
    for m, a in A.items():
        a = np.asarray(a, float)
        if m in YAW:
            a = np.degrees(np.unwrap(np.radians(a)))
            out[m] = float(wrap(np.interp(i, k, a)))
        else:
            out[m] = float(np.interp(i, k, a))
    return out


def stats(values):
    v = {k: x for k, x in values.items() if x is not None and np.isfinite(x)}
    if not v:
        return None
    x = np.array(list(v.values()), float)
    return dict(mean=round(float(x.mean()), 4), min=round(float(x.min()), 4), max=round(float(x.max()), 4), n=len(x), values={k: round(float(q), 4) for k, q in v.items()})


def without(row, prefixes):
    return {k: v for k, v in row.items() if not any(k.startswith(p) for p in prefixes or [])}


def unsure_for(ann, move, event=None):
    """Measures not to be trusted in this segment, in this move of it, and at this event of the move ("move:event")."""
    u = ann.get("unsure_in", {})
    return list(ann.get("unsure", [])) + list(u.get(move, [])) + list(u.get(f"{move}:{event}", []))


def unseen(arms, ns, v):
    """Measures of an arm that the film does not show at (fractional) picture v: the elbow or wrist is a guess in the picture before it or after it."""
    i = float(np.interp(v, ns, np.arange(len(ns), dtype=float)))
    near = {ns[k] for k in (int(np.floor(i)), int(np.ceil(i)))}
    out = []
    for s in "lr":
        if any(r["frames"][0] <= n <= r["frames"][1] for k in ("wrist_", "elbow_") for r in arms[k + s] for n in near):
            out += [f"elbow_{s}", f"hand_{s}"]
    return out


def turning(keys, seconds):
    """How long the board took over a flip or a spin {picture: degrees}, and how it was spread over that time."""
    ks = sorted(keys)
    t = np.array([seconds(k) for k in ks])
    r = np.abs(np.array([keys[k] for k in ks], float))
    w = np.gradient(r, t)
    turn = float(r[-1] - r[0])
    half = float(np.interp(r[0] + turn / 2, r, t))
    return dict(degrees=round(turn), rotation_seconds=round(float(t[-1] - t[0]), 3), mean_turns_per_second=round(float(turn / 360 / (t[-1] - t[0])), 2),
                fastest_turns_per_second=round(float(np.abs(w).max() / 360), 2), half_turn_share_of_time=round((half - float(t[0])) / float(t[-1] - t[0]), 2))


def gravity(t, y):
    """Acceleration downwards of a free fall seen at times t."""
    return float(-2 * np.polyfit(t, y, 2)[0])


def frame_of(ann, ref):
    return ref if isinstance(ref, (int, float)) else ann.get("ev", {}).get(ref)


def collect():
    import export
    import skeleton as sk
    import timing
    from annot import ANN
    from segs import SEGS
    cache, arms = {}, {}

    def seg(name):
        if name not in cache:
            L = export.load(name)
            A = export.angles(L["X"], L["mult"]["board"], L["nrm"], L["tilt"])
            J = sk.J
            # the pushing foot in the skater frame (X along travel, Z to the right)
            f = (L["X"][:, J["rheel"]] + L["X"][:, J["rtoe"]]) / 2
            A["push_foot_x"], A["push_foot_y"], A["push_foot_z"] = f[:, 0], f[:, 1], f[:, 2]
            cache[name] = (L, A, ANN[name])
            arms[name] = export.record(name)["arms"]
        return cache[name]

    res, per = {}, {}
    for move, rows in MOVES.items():
        M = dict(timings={}, events={}, segments=[])
        ev_rows, times = {}, {}
        for name, evs in rows:
            L, A, ann = seg(name)
            grade = ann.get("grade", "B")
            M["segments"].append(dict(name=name, grade=grade, open=bool(SEGS[name]["open"])))
            at = {e: frame_of(ann, r) for e, r in evs.items()}
            for lab, a, b in TIMES.get(move, []):
                if at.get(a) is not None and at.get(b) is not None:
                    times.setdefault(lab, {})[name] = timing.seconds(L["ns"], L["fps"], at[b]) - timing.seconds(L["ns"], L["fps"], at[a])
            if grade == "C":
                continue
            for e, v in at.items():
                if v is None:
                    continue
                row = sample(A, L["ns"], v)
                if row is None:
                    continue
                keys = BODY_KEYS if L["noboard"] else KEYS + (["push_foot_x", "push_foot_y", "push_foot_z"] if move == "push" else [])
                row = {k: row[k] for k in keys if k in row}
                if L["noboard"]:
                    row.pop("shoulder_yaw", None), row.pop("hip_yaw", None)
                if L["height"] is not None:
                    row["board_height"] = float(np.interp(v, L["ns"], L["height"]))
                row = without(row, unsure_for(ann, move, e) + ([] if v is None else unseen(arms[name], L["ns"], v)))
                ev_rows.setdefault(e, {})[name] = row
                per.setdefault(name, {})[e] = {k: round(x, 4) for k, x in row.items()}
        for lab, vals in times.items():
            M["timings"][lab] = stats(vals)
        for e, by in ev_rows.items():
            keys = sorted({k for r in by.values() for k in r})
            M["events"][e] = {k: stats({n: r.get(k) for n, r in by.items()}) for k in keys}
            M["events"][e] = {k: v for k, v in M["events"][e].items() if v}
        res[move] = M

    # ranges that are not tied to one event
    extra = {}
    for name in ("ollie_c1", "ollie_c2", "kickflip_c", "par_barrel2", "high_ollie"):
        L, A, ann = seg(name)
        a, b = ann["ev"]["pop"], ann["ev"]["touchdown"]
        k = [i for i, n in enumerate(L["ns"]) if a <= n <= b]
        up = [i for i in k if L["height"][i] == max(L["height"][j] for j in k)][0]
        pit = A["board_pitch"][k]
        extra[name] = dict(board_height_max_m=round(float(L["height"][up]), 3), at_seconds_after_pop=round(timing.seconds(L["ns"], L["fps"], L["ns"][up]) - timing.seconds(L["ns"], L["fps"], a), 3),
                           board_pitch_max=round(float(pit.max()), 1), board_pitch_min=round(float(pit.min()), 1), hip_height_max=round(float(A["hip_height"][k].max()), 3), hip_height_min=round(float(A["hip_height"][k].min()), 3))
        com = L["D"][:, 1] + A["com_y"]
        fl = [i for i in k if a + 1.5 <= L["ns"][i] <= b - 0.5]
        if len(fl) >= 5:
            g = gravity(np.array([timing.seconds(L["ns"], L["fps"], L["ns"][i]) for i in fl]), com[fl])
            extra[name].update(fall_m_s2=round(g, 2), fall_expected=round(9.81 * L["mult"]["board"], 2), fall_frames=len(fl))
    res["_checks"] = extra
    flips, spins = {}, {}
    for name in ("kickflip_c", "may_white_kf50", "ele_white_kfout", "gos_tre", "gos_heel", "gos_bsflip", "gos_fsflip", "gos_fall", "man_vkf", "man_kf", "man_sketchy", "man_side", "vans_bs", "brc_stair_kf", "rus_kf50", "nis_heel", "nis5_heel"):
        L, A, ann = seg(name)
        for key, out in (("flip", flips), ("spin_deg", spins)):
            if key in ann:
                out[name] = turning(ann[key], lambda v: timing.seconds(L["ns"], L["fps"], v))
    for name in ("shoveit_c", "gos_3shove", "gos_rev", "dp_manual"):
        L, A, ann = seg(name)
        spins[name] = turning(ann["spin_deg"], lambda v: timing.seconds(L["ns"], L["fps"], v))
    res["_spins"] = spins
    res["_flips"] = flips
    return res, per


def fmt(k, s):
    if s is None:
        return ""
    d = 2 if k in ("hip_height",) or "(m)" in NICE.get(k, "") or k.startswith(("hand", "com", "foot", "push_foot", "board_height")) else 0
    f = lambda x: f"{x:.{d}f}"                                                                          # noqa: E731
    return f"{f(s['mean'])}" if s["n"] == 1 else f"{f(s['mean'])} ({f(s['min'])} to {f(s['max'])})"


def markdown(res):
    out = ["# Measured from real footage", "",
           "Made by `tools/track/measures.py` from the fits behind `research/track/*.json`. Do not edit by hand.", "",
           "Each cell is the mean, with the smallest and largest in brackets when there is more than one example. Times are in seconds (24 to 30 pictures a second, so one event can be off by about 0.02 to 0.04 s; photo bursts (`tok_*`, `nis*`, `rus_*`, `oda_*`) have 10 a second: 0.05 s). "
           "A segment with a star is openly licensed. Elbows and hands are left out at an event whose picture, or either picture round it, does not show that arm (below 0.3 in `joint_conf`, or told by eye). Segments graded C give timings only. "
           "Heights are for a 1.78 m person. Hip height is the height of the hip joints above the deck over the same height when standing straight. Knee, hip and elbow angles: 180 = straight. "
           "Lean to toes: + is towards the toe side. Lean to nose: + is forwards. Shoulders and hips against the board: 0 = in line with it (left side towards the nose), + = chest opened towards the nose. Board pitch: + = nose up.", ""]
    show = ["hip_height", "knee_l", "knee_r", "trunk_fwd", "trunk_along", "shoulder_yaw", "hip_yaw", "elbow_l", "elbow_r", "hand_l_hip", "hand_r_hip", "head_pitch", "board_pitch"]
    for move, M in res.items():
        if move.startswith("_"):
            continue
        out += [f"## {move}", "", "From: " + ", ".join(f"{s['name']}{'*' if s['open'] else ''} ({s['grade']})" for s in M["segments"]), ""]
        if M["timings"]:
            out += ["| time | mean | shortest | longest | n |", "|---|---|---|---|---|"]
            for lab, s in M["timings"].items():
                out.append(f"| {lab} | {s['mean']:.2f} | {s['min']:.2f} | {s['max']:.2f} | {s['n']} |")
            out.append("")
        if M["events"]:
            ev = list(M["events"])
            keys = [k for k in show if any(k in M["events"][e] for e in ev)]
            if move == "push":
                keys += ["push_foot_x", "push_foot_z"]
            if any("board_height" in M["events"][e] for e in ev) and move in ("ollie", "kickflip"):
                keys += ["board_height"]
            out += ["| | " + " | ".join(ev) + " |", "|---|" + "---|" * len(ev)]
            for k in keys:
                name = NICE.get(k, {"push_foot_x": "pushing foot along travel from board middle (m)", "push_foot_z": "pushing foot to the right (m)", "board_height": "board height over rolling (m, static cameras)"}.get(k, k))
                out.append(f"| {name} | " + " | ".join(fmt(k, M["events"][e].get(k)) for e in ev) + " |")
            out += ["", "Examples per event: " + ", ".join(f"{e} {max(s['n'] for s in M['events'][e].values())}" for e in ev), ""]
    for title, key, what in (("Flips", "_flips", "about its long axis"), ("Spins", "_spins", "about the vertical")):
        out += [f"## {title}", "", f"Board rotation {what}, read off by eye picture by picture (30 degrees either way).", "", "| segment | degrees | seconds | mean turns/s | fastest turns/s | share of the time used by the first half of the turn |", "|---|---|---|---|---|---|"]
        for n, f in res[key].items():
            out.append(f"| {n} | {f['degrees']} | {f['rotation_seconds']:.2f} | {f['mean_turns_per_second']:.1f} | {f['fastest_turns_per_second']:.1f} | {f['half_turn_share_of_time']:.2f} |")
        out.append("")
    out += ["## Pops with a still camera, and a check on time and scale", "",
            "While nobody touches the ground the middle of mass must fall at 9.81 m/s2 times the scale we applied (normalised over real). The last two columns compare that with what the fit gives.", "",
            "| segment | highest board (m) | seconds after pop | steepest nose up | steepest nose down | hips highest | hips lowest | fall measured | fall expected |", "|---|---|---|---|---|---|---|---|---|"]
    for n, c in res["_checks"].items():
        out.append(f"| {n} | {c['board_height_max_m']:.2f} | {c['at_seconds_after_pop']:.2f} | {c['board_pitch_max']:.0f} | {c['board_pitch_min']:.0f} | {c['hip_height_max']:.2f} | {c['hip_height_min']:.2f} | {c.get('fall_m_s2', '')} | {c.get('fall_expected', '')} |")
    return "\n".join(out) + "\n"


def main():
    import segio
    res, per = collect()
    segio.jsave(os.path.join(segio.OUT, "measures_real.json"), dict(moves={k: v for k, v in res.items() if not k.startswith("_")}, flips=res["_flips"], spins=res["_spins"], static_camera_pops=res["_checks"], per_segment=per), indent=1)
    open(os.path.join(segio.OUT, "measures_real.md"), "w").write(markdown(res))
    print(len(res), "moves")


if __name__ == "__main__":
    main()
