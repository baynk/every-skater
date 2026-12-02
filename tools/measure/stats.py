#!/usr/bin/env python3
"""Collect every measured number into research/measure_games.json and print the tables.

  stats.py            (run after metrics.py, heights.py, bodystats.py, pace.py, sound.py)

Inputs: tools/measure/*.csv (frames read by eye), work/measure_games/frames/<clip>/pts.csv (exact picture
times) and the JSON results of the scripts above, all under work/measure_games or, if that folder is gone,
under research/measure_games_inputs (the same small files, kept in the repository).
Every target is {mean, min, max, n, unit, source}. source lists clip and frames (or the script's file).
"""
import json
import os
import sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
MG = os.path.join(ROOT, "work", "measure_games")
if not os.path.exists(os.path.join(MG, "heights.json")):
    MG = os.path.join(ROOT, "research", "measure_games_inputs")   # kept copy of the small results, in case work/ is gone
PTS = {}


def pts(clip):
    if clip not in PTS:
        PTS[clip] = {int(a): float(b) for a, b in (l.strip().split(",") for l in open(os.path.join(MG, "frames", clip, "pts.csv")))}
    return PTS[clip]


def tf(clip, x):
    p = pts(clip)
    a = int(np.floor(x))
    if a + 1 not in p:
        return p[a]
    return p[a] + (x - a) * (p[a + 1] - p[a])


def events():
    ev = []
    for l in open(os.path.join(HERE, "events.csv")):
        l = l.strip()
        if not l or l.startswith("#") or l.startswith("id|"):
            continue
        p = l.split("|")
        ev.append(dict(id=p[0], clip=p[1], kind=p[2], label=p[3], note=p[5] if len(p) > 5 else "",
                       m={k: float(v) for k, v in (q.split("=") for q in p[4].split())}))
    return ev


T = {}


def put(name, vals, unit, src, note=""):
    v = np.array([x for x in vals if x is not None and np.isfinite(x)], float)
    if len(v) == 0:
        return
    d = dict(mean=round(float(v.mean()), 4), min=round(float(v.min()), 4), max=round(float(v.max()), 4), n=int(len(v)), unit=unit, source=src)
    if len(v) > 2:
        d["sd"] = round(float(v.std(ddof=1)), 4)
    if note:
        d["note"] = note
    T[name] = d


def span(EV, kinds, a, b, games, ids=None, need=None):
    out, src = [], []
    for e in EV:
        if e["kind"] in kinds and any(e["clip"].startswith(g) for g in games) and a in e["m"] and b in e["m"]:
            if ids and e["id"] not in ids:
                continue
            out.append(tf(e["clip"], e["m"][b]) - tf(e["clip"], e["m"][a]))
            src.append(f"{e['id']} {e['clip']} {e['m'][a]:g}-{e['m'][b]:g}")
    return out, src


def jl(name):
    p = os.path.join(MG, name)
    return json.load(open(p)) if os.path.exists(p) else None


def vert_time(e):
    """coping to coping in s; where the coping was not read coming down, wheels on the ramp minus 0.077 s"""
    m = e["m"]
    if "leave" not in m:
        return None
    if "cop" in m:
        return tf(e["clip"], m["cop"]) - tf(e["clip"], m["leave"])
    if "td" in m:
        return tf(e["clip"], m["td"]) - tf(e["clip"], m["leave"]) - 0.077
    return None


def vert_coefficient(EV, H):
    """height over coping = k T^2, k from the airs whose height was measured directly"""
    ev = {e["id"]: e for e in EV}
    k = []
    for r in H["vert"]:
        T = vert_time(ev[r["id"]])
        k.append(r["apex_over_coping_fit_m"] / T ** 2)
    return (float(np.mean(k)) if k else float("nan"), len(k), [float(x) for x in k])


def derived():
    """Numbers that follow from measured ones by arithmetic; source names what they are computed from."""
    def one(name, value, unit, src, note=""):
        T[name] = dict(mean=round(float(value), 4), min=None, max=None, n=1, unit=unit, source=["computed from " + src])
        if note:
            T[name]["note"] = note
    for tag in ("thps34", "thps12"):
        m = lambda k: T[f"{tag}.{k}"]["mean"]
        g, h, v = m("ollie.gravity"), m("ollie.apex_height"), m("speed.cruise")
        fall = float(np.sqrt(2 * g * h))
        one(f"{tag}.derived.fall_speed_at_flat_touchdown", fall, "m/s", f"{tag}.ollie.gravity and {tag}.ollie.apex_height, sqrt(2 g h)")
        one(f"{tag}.derived.fall_per_frame_at_flat_touchdown", fall / 59.94, "m per frame", f"{tag}.derived.fall_speed_at_flat_touchdown at 59.94 frames per second")
        one(f"{tag}.derived.ollie_gravity_in_g", g / 9.81, "g (9.81 m/s^2)", f"{tag}.ollie.gravity")
        one(f"{tag}.derived.cruise_speed_kmh", v * 3.6, "km/h", f"{tag}.speed.cruise")
        for nm, key in (("camera_rate", "turning.camera_yaw_rate_in_carves"), ("heading_rate", "turning.heading_rate_in_carves")):
            w = np.radians(m(key))
            one(f"{tag}.derived.balanced_lean_earth_gravity_{nm}", np.degrees(np.arctan(v * w / 9.81)), "deg", f"{tag}.speed.cruise and {tag}.{key}, atan(v w / 9.81)")
            one(f"{tag}.derived.balanced_lean_game_gravity_{nm}", np.degrees(np.arctan(v * w / g)), "deg", f"{tag}.speed.cruise, {tag}.{key} and {tag}.ollie.gravity, atan(v w / g)")
            one(f"{tag}.derived.turn_radius_{nm}", v / w, "m", f"{tag}.speed.cruise and {tag}.{key}, v / w")
        tau = m("camera.yaw_time_constant_cruise")
        one(f"{tag}.derived.camera_catchup_63_frames", tau * 59.94, "frames", f"{tag}.camera.yaw_time_constant_cruise")
        one(f"{tag}.derived.camera_catchup_90_frames", tau * np.log(10) * 59.94, "frames", f"{tag}.camera.yaw_time_constant_cruise, tau ln 10")
        one(f"{tag}.derived.landing_compression_share_of_hip_height", m("landing.flat_hip_height_just_before_touchdown") - m("landing.flat_lowest_hip_height"), "fraction of upright rolling hip height", f"{tag}.landing.flat_hip_height_just_before_touchdown minus {tag}.landing.flat_lowest_hip_height")
    k = "thps34.camera."
    up0, base = T[k + "ollie_cam_up_at_touchdown"]["mean"], T[k + "height_above_ground_cruise"]["mean"]
    taus = [-n / np.log((T[f"{k}ollie_height_{n}_frames_after_touchdown"]["mean"] - base) / (up0 - base)) / 59.94 for n in (10, 20, 30)]
    T["thps34.derived.camera_height_settle_time_constant"] = dict(mean=round(float(np.mean(taus)), 3), min=round(float(min(taus)), 3), max=round(float(max(taus)), 3), n=3, unit="s", source=["computed from thps34.camera.ollie_cam_up_at_touchdown, ollie_height_10/20/30_frames_after_touchdown and height_above_ground_cruise"], note="exponential to the cruise height; the 10-, 20- and 30-frame points have n = 3, 2 and 1 samples")
    T["thps34.derived.vert_gravity_share_of_ollie_gravity"] = dict(mean=round(T["thps34.vert.gravity"]["mean"] / T["thps34.ollie.gravity"]["mean"], 3), min=None, max=None, n=1, unit="ratio", source=["computed from thps34.vert.gravity and thps34.ollie.gravity"])


def main():
    EV = events()
    G34, G12 = ("thps34",), ("thps12",)
    # flips on flat or off something low (air 0.9 s at most), without the long gaps
    for tag, G in (("thps34", G34), ("thps12", G12), ("thps", ("thps34", "thps12"))):
        v, s = span(EV, ("flip",), "leave", "td", G)
        k = [i for i, x in enumerate(v) if x <= 0.9]
        put(f"{tag}.flip.flat_wheels_off_to_touchdown", [v[i] for i in k], "s", [s[i] for i in k], "flips with at most 0.9 s in the air; the longer ones are gaps")
        v2, s2 = [], []
        for e in EV:
            m = e["m"]
            if e["kind"] == "flip" and any(e["clip"].startswith(g) for g in G) and all(x in m for x in ("leave", "flip0", "flip1", "td")) and tf(e["clip"], m["td"]) - tf(e["clip"], m["leave"]) <= 0.9:
                v2.append(tf(e["clip"], m["flip1"]) - tf(e["clip"], m["flip0"]))
                s2.append(f"{e['id']} {e['clip']} {m['flip0']:g}-{m['flip1']:g}")
        put(f"{tag}.flip.flat_rotation_time", v2, "s", s2)
    for tag, G in (("thps34", G34), ("thps12", G12), ("thps", ("thps34", "thps12"))):
        def add(name, kinds, a, b, **kw):
            v, s = span(EV, kinds, a, b, G, **kw)
            put(f"{tag}.{name}", v, "s", s)
        add("ollie.rise_to_wheels_off", ("ollie",), "rise", "leave")
        add("ollie.wheels_off_to_touchdown", ("ollie",), "leave", "td")
        add("ollie.rise_to_touchdown", ("ollie",), "rise", "td")
        add("ollie.wheels_off_to_board_level", ("ollie",), "leave", "level")
        add("flip.wheels_off_to_touchdown", ("flip",), "leave", "td")
        add("flip.start_delay_after_wheels_off", ("flip",), "leave", "flip0")
        add("flip.rotation_time", ("flip",), "flip0", "flip1")
        add("flip.wheels_off_to_catch", ("flip",), "leave", "catch")
        add("flip.catch_to_touchdown", ("flip",), "catch", "td")
        v, s = [], []
        for e in EV:
            m = e["m"]
            if e["kind"] == "flip" and any(e["clip"].startswith(g) for g in G) and all(k in m for k in ("leave", "catch", "td")):
                v.append((m["catch"] - m["leave"]) / (m["td"] - m["leave"]))
                s.append(f"{e['id']} {e['clip']} {m['leave']:g}/{m['catch']:g}/{m['td']:g}")
        put(f"{tag}.flip.catch_fraction_of_air", v, "fraction", s)
        add("vert.air_coping_to_touchdown", ("vert",), "leave", "td")
        add("vert.air_coping_to_coping", ("vert",), "leave", "cop")
        add("vert.coping_to_wheels_down", ("vert",), "cop", "td")
        add("landing.flat_touchdown_to_lowest", ("ollie", "flip", "landing"), "td", "low")
        add("landing.flat_lowest_to_rolling_stance", ("ollie", "flip", "landing"), "low", "up")
        add("landing.flat_touchdown_to_rolling_stance", ("ollie", "flip", "landing"), "td", "up")
        add("landing.vert_touchdown_to_lowest", ("vert",), "td", "low")
        add("landing.vert_lowest_to_rolling_stance", ("vert",), "low", "up")
        add("grind.contact_to_lowest", ("grind",), "snap", "low")
        add("grind.contact_to_settled_pose", ("grind",), "snap", "settled")
        add("grind.contact_to_name_shown", ("grind",), "snap", "named")
        add("manual.touchdown_to_settled_balance", ("flip",), "td", "man")
        add("manual.meter_to_settled_balance", ("manual",), "meter", "settled")
        add("manual.meter_to_name_shown", ("manual",), "meter", "named")
        add("manual.meter_off_to_wheels_off", ("manual_exit",), "meter", "leave")
        add("bail.loss_to_upright_on_board", ("bail",), "loss", "up")
        add("bail.loss_to_control_clean", ("bail",), "loss", "clean")
        add("bail.loss_to_glitch", ("bail",), "loss", "glitch")
    for tag, G in (("skate3", ("skate3",)), ("thps2", ("thps2",)), ("skaterxl", ("skater-xl",))):
        for nm, kinds, a, b in (("ollie.wheels_off_to_touchdown", ("ollie",), "leave", "td"), ("landing.touchdown_to_lowest", ("ollie", "landing", "vert"), "td", "low"),
                                ("landing.lowest_to_rolling_stance", ("ollie", "landing"), "low", "up"), ("grind.contact_to_settled_pose", ("grind",), "snap", "settled"),
                                ("grind.wheels_off_to_contact", ("grind",), "leave", "snap"), ("bail.loss_to_upright_on_board", ("bail",), "loss", "up"),
                                ("air.wheels_off_to_touchdown", ("vert", "landing"), "leave", "td")):
            v, s = span(EV, kinds, a, b, G)
            put(f"{tag}.{nm}", v, "s", s)
    # rail pull
    for tag, pre in (("thps34", "thps34"), ("thps12", "thps12"), ("thps", "thps")):
        px, s = [], []
        for l in open(os.path.join(HERE, "railpull.csv")):
            if l.startswith("#") or l.startswith("id|") or not l.strip():
                continue
            p = l.strip().split("|")
            if p[1].startswith(pre):
                px.append(float(p[5]) / 155.0)
                s.append(f"{p[0]} {p[1]} {p[2]}->{p[3]} ({p[5]} px)")
        put(f"{tag}.grind.pull_onto_rail", px, "m", s, "board centre to its place on the rail, removed in 1 to 3 frames")
        put(f"{tag}.grind.pull_onto_rail_boards", [x / 0.80 for x in px], "board lengths (0.80 m)", s)
    # metric windows
    M = jl("metrics.json")
    if M:
        for tag, pre in (("thps34", "thps34"), ("thps12", "thps12")):
            R = [d for d in M if d["clip"].startswith(pre) and d.get("plane_ok", True)]
            C = [d for d in R if d["state"] == "cruise" and d["n"] >= 8]
            S = [d for d in R if d["state"] == "slow"]
            src = lambda L: [f"{d['clip']} {d['frames']}" for d in L]
            g = lambda L, k: [d[k]["median"] for d in L]
            put(f"{tag}.speed.cruise", g(C, "speed"), "m/s", src(C), "median of each window; scale +-6 %")
            put(f"{tag}.speed.slow_windows", g(S, "speed"), "m/s", src(S))
            put(f"{tag}.camera.distance_behind_cruise", g(C, "cam_d"), "m", src(C), "horizontal, camera to feet")
            put(f"{tag}.camera.distance_3d_cruise", g(C, "cam3"), "m", src(C), "camera to body centre")
            put(f"{tag}.camera.height_above_ground_cruise", g(C, "cam_h"), "m", src(C))
            put(f"{tag}.camera.pitch_cruise", g(C, "pitch"), "deg (negative looks down)", src(C))
            put(f"{tag}.camera.distance_behind_slow", g(S, "cam_d"), "m", src(S))
            put(f"{tag}.camera.horizon_row", [x / 720 for x in g(C, "horizon")], "fraction of frame height from top", src(C))
            put(f"{tag}.camera.head_row", [x / 720 for x in g(C, "headrow")], "fraction of frame height from top", src(C))
            put(f"{tag}.camera.feet_row", [x / 720 for x in g(C, "footrow")], "fraction of frame height from top", src(C))
            put(f"{tag}.camera.lateral_offset", [d["latx"]["median"] for d in C], "fraction of frame width, + = skater right of centre", src(C))
            K = [d for d in R if d.get("tau_r") is not None and np.isfinite(d["tau_r"]) and d["tau_r"] > 0.85 and d["state"] != "pool"]
            KC = [d for d in K if d["state"] == "cruise"]
            KS = [d for d in K if d["state"] == "slow"]
            put(f"{tag}.camera.yaw_time_constant_cruise", [d["tau"] for d in KC], "s", src(KC), "slope of (travel direction - camera yaw) on camera yaw rate; correlation above 0.85")
            put(f"{tag}.camera.yaw_time_constant_slow", [d["tau"] for d in KS], "s", src(KS))
            put(f"{tag}.camera.max_lag_angle", [d["lag_max"] for d in C if d["lag_max"] and d["n"] >= 20], "deg", src([d for d in C if d["lag_max"] and d["n"] >= 20]), "95th percentile in the window of the angle between travel and camera direction")
            TT = [d for d in C if d["yaw_rate_p90abs"] > 60]
            put(f"{tag}.turning.camera_yaw_rate_in_carves", [d["yaw_rate_p90abs"] for d in TT], "deg/s", src(TT), "90th percentile of the camera's yaw rate in windows with a carve; the heading itself is noisier and 10-60 % higher for short bursts")
            put(f"{tag}.turning.heading_rate_in_carves", [d["heading_rate_p90abs"] for d in TT if d["n"] >= 20], "deg/s", src([d for d in TT if d["n"] >= 20]))
            LL = [d for d in R if d.get("lean_in_turns") is not None and np.isfinite(d["lean_in_turns"]) and d["state"] != "slow"]
            put(f"{tag}.turning.body_lean_change", [d["lean_in_turns"] for d in LL], "deg", src(LL), "feet-neck line against the picture vertical, turning above 60 deg/s minus straight")
    H = jl("heights.json")
    if H:
        for tag, pre in (("thps34", "thps34"), ("thps12", "thps12")):
            O = [d for d in H["ollie"] if d["clip"].startswith(pre)]
            V = [d for d in H["vert"] if d["clip"].startswith(pre) and d.get("use", True)]
            so = [f"{d['id']} {d['clip']} {d['frames'][0]:g}-{d['frames'][1]:g}" for d in O]
            sv = [f"{d['id']} {d['clip']} {d['frames'][0]:g}-{d['frames'][1]:g}" for d in V]
            put(f"{tag}.ollie.apex_height", [d["apex_m"] for d in O], "m", so, "board above the landing ground; scale +-6 %")
            put(f"{tag}.ollie.apex_skater_heights", [d["apex_skater_heights"] for d in O], "skater heights (1.80 m)", so)
            put(f"{tag}.ollie.gravity", [d["gravity"] for d in O], "m/s^2", so)
            put(f"{tag}.vert.apex_over_coping", [d["apex_over_coping_fit_m"] for d in V], "m", sv, "+-12 %")
            put(f"{tag}.vert.gravity", [d["gravity"] for d in V], "m/s^2", sv, "+-12 %")
    if H:
        kc = vert_coefficient(EV, H)
        if kc[1]:
            T["thps.vert.height_coefficient"] = dict(mean=round(kc[0], 3), min=round(min(kc[2]), 3), max=round(max(kc[2]), 3), n=kc[1], unit="m/s^2 (height over coping = k T^2, T coping to coping)", source=[r["id"] for r in H["vert"]], note="gravity in the air = 8 k")
            for tag, pre in (("thps34", "thps34"), ("thps12", "thps12")):
                v, sr = [], []
                for e in EV:
                    if e["kind"] == "vert" and e["clip"].startswith(pre) and "transfer" not in e["label"]:
                        t = vert_time(e)
                        if t:
                            v.append(kc[0] * t * t)
                            sr.append(f"{e['id']} {e['clip']} {e['m']['leave']:g}-{e['m'].get('cop', e['m'].get('td')):g}")
                put(f"{tag}.vert.apex_over_coping_from_air_time", v, "m", sr, "k T^2 with k from the directly measured airs; +-15 %")
    B = jl("bodystats.json")
    if B:
        for k, d in B["state"].items():
            T[k.replace("thps34 ", "thps34.picture_height.").replace("thps12 ", "thps12.picture_height.").replace(", ", "_").replace(" ", "_")] = dict(mean=round(d["mean"], 4), min=round(d["min"], 4), max=round(d["max"], 4), n=d["n"], unit="fraction of frame height", source=[s for s, _ in d["samples"]])
        for tag, pre in (("thps34", "thps34"), ("thps12", "thps12")):
            for kinds, nm in ((("ollie", "flip", "landing"), "flat"), (("vert",), "vert")):
                L = [q for q in B["landing"] if q["clip"].startswith(pre) and q["kind"] in kinds and q["score"] > 0.5]
                put(f"{tag}.landing.{nm}_lowest_hip_height", [q["low"] for q in L if q["low"] > 0.15], "fraction of upright rolling hip height", [f"{q['id']} {q['clip']} {q['low_frame']}" for q in L if q["low"] > 0.15])
                put(f"{tag}.landing.{nm}_hip_height_just_before_touchdown", [q["before"] for q in L], "fraction of upright rolling hip height", [f"{q['id']} {q['clip']}" for q in L])
            PP = [q for q in B["pops"] if q["clip"].startswith(pre)]
            rep = {r["id"] for r in (jl("landing_repeats.json") or []) if r["from_is_repeat"]}     # the picture before the jump is a repeat, so the jump covers two frames
            big = [q for q in PP if q["iso"] >= 2.4 and q["step"] >= 0.07 and q["id"] not in rep]
            fast = [q for q in PP if q["ratio"] > 3.5 and q["step"] > 0.05 and q["id"] not in rep]
            T[f"{tag}.landing.share_with_pose_replaced_in_one_frame"] = dict(mean=round(len(big) / max(len(PP), 1), 3), min=None, max=None, n=len(PP), unit="share of landings (one-frame pose change of at least 7 % of body height and at least 2.4 times both neighbouring frames, the picture before it not a repeat)",
                                                                           source=[f"{q['id']} {q['clip']} {q['frame_from']}->{q['frame_to']} ({100 * q['step']:.0f} %, {q['iso']:.1f}x both neighbours)" for q in sorted(big, key=lambda q: -q["step"])])
            T[f"{tag}.landing.share_with_fast_first_frames"] = dict(mean=round(len(fast) / max(len(PP), 1), 3), min=None, max=None, n=len(PP), unit="share of landings (largest one-frame pose change over 5 % of body height and over 3.5 times the usual step)", source=[f"{q['id']} {q['clip']} {q['frame_from']}->{q['frame_to']} ({100 * q['step']:.0f} %)" for q in sorted(fast, key=lambda q: -q["step"])])
    P = jl("pace.json")
    if P:
        for tag in ("thps34", "thps12"):
            per = [P[c]["tricks_per_10s"] for c in P if c.startswith(tag + "-")]
            T[f"{tag}.pace.tricks_per_10s"] = dict(mean=P[tag]["tricks_per_10s"], min=min(per), max=max(per), n=P[tag]["tricks"], unit="named tricks per 10 s of play", source=["tools/measure/pace.csv", f"{P[tag]['play_s']} s of play"])
            per = [P[c]["s_per_obstacle"] for c in P if c.startswith(tag + "-")]
            T[f"{tag}.pace.seconds_between_obstacles"] = dict(mean=P[tag]["s_per_obstacle"], min=min(per), max=max(per), n=P[tag]["obstacles"], unit="s", source=["tools/measure/pace.csv"])
            T[f"{tag}.pace.bails_per_minute"] = dict(mean=round(60 * P[tag]["bails"] / P[tag]["play_s"], 2), min=None, max=None, n=P[tag]["bails"], unit="1/min", source=["tools/measure/pace.csv (bails inside named combos only)"])
        d = P["dense"]
        T["thps.pace.tricks_per_10s_in_long_combos"] = dict(d["tricks_per_10s"], unit="named tricks per 10 s", source=[f"{x[0]} {x[1]}-{x[2]}" for x in d["list"]])
        T["thps.pace.seconds_between_obstacles_in_long_combos"] = dict(d["s_per_obstacle"], unit="s", source=[f"{x[0]} {x[1]}-{x[2]}" for x in d["list"]])
    # how long the landed score stays (hud_text.py, log); runs cut short by the next combo are left out
    hp = os.path.join(MG, "hud_text.log")
    if os.path.exists(hp):
        for tag, minpk in (("thps34", 700), ("thps12", 250)):
            v, sr = [], []
            for l in open(hp):
                q = l.split()
                if not l.startswith(tag):
                    continue
                sec, pk = float(q[4]), int(q[7])
                a0 = int(q[1].split("-")[0])
                if sec >= 2.25 and pk >= minpk and a0 > 5:
                    v.append(sec)
                    sr.append(f"{q[0]} {q[1]}")
            put(f"{tag}.hud.landed_score_on_screen", v, "s", sr, "from the pop-in to the end of the count-down; runs of at least 2.25 s (shorter ones are cut by the next combo)")
        v, sr = [], []
        for l in open(os.path.join(HERE, "hud_delay.csv")):
            if l.startswith("#") or not l.strip():
                continue
            e, clip, td, on = l.strip().split("|")[:4]
            v.append(tf(clip, float(on)) - tf(clip, float(td)))
            sr.append(f"{e} {clip} {td}->{on}")
        put("thps34.hud.touchdown_to_landed_score", v, "s", sr)
    # how long other messages stay (messages.csv)
    G = {}
    for l in open(os.path.join(HERE, "messages.csv")):
        if l.startswith("#") or not l.strip():
            continue
        g, clip, kind, a0, b0, err, what = l.strip().split("|")
        G.setdefault((g, kind), []).append((tf(clip, float(b0)) - tf(clip, float(a0)), f"{clip} {a0}-{b0} (+-{err} each end) {what}"))
    for (g, kind), L in G.items():
        put(f"{g}.hud.{kind.replace(' ', '_').replace('-', '_')}_on_screen", [x[0] for x in L], "s", [x[1] for x in L])
    CA = jl("camera_air.json")
    if CA:
        for tag, pre in (("thps34", "thps34"), ("thps12", "thps12")):
            O = [r for r in CA["ollie"] if r["clip"].startswith(pre)]
            so = [f"{r['id']} {r['clip']} {r['frames'][0]:g}-{r['frames'][1]:g}" for r in O]
            for k, unit in (("cam_up_at_apex", "m"), ("cam_up_at_touchdown", "m"), ("cam_over_feet_at_apex", "m"), ("dist_at_apex", "m"), ("dist_at_touchdown", "m"), ("pitch_at_apex", "deg"), ("pitch_at_touchdown", "deg")):
                put(f"{tag}.camera.ollie_{k}", [r[k] for r in O], unit, so)
            for k in (10, 20, 30):       # O4 lands at the edge of a pool, the ground falls away
                L = [r for r in O if r.get(f"cam_up_at_touchdown_plus_{k}") is not None and r["id"] != "O4"]
                put(f"{tag}.camera.ollie_height_{k}_frames_after_touchdown", [r[f"cam_up_at_touchdown_plus_{k}"] for r in L], "m", [f"{r['id']} {r['clip']} {r['frames'][1]:g}+{k}" for r in L])
            V = [r for r in CA["vert"] if r["clip"].startswith(pre)]
            sv = [f"{r['id']} {r['clip']} {r['frames'][0]:g}-{r['frames'][1]:g}" for r in V]
            put(f"{tag}.camera.vert_pitch_at_takeoff", [r["pitch_at_leave"] for r in V], "deg (negative looks down)", sv)
            put(f"{tag}.camera.vert_lowest_pitch", [r["lowest_pitch"] for r in V], "deg (negative looks down)", sv)
            put(f"{tag}.camera.vert_pitch_at_reentry", [r["pitch_at_coping_down"] for r in V if r["pitch_at_coping_down"] is not None], "deg (negative looks down)", sv)
            put(f"{tag}.camera.vert_frames_to_45_down", [r["frames_from_coping_to_45_down"] for r in V if r["frames_from_coping_to_45_down"] is not None], "frames after the board passes the coping", sv)
            put(f"{tag}.camera.vert_largest_roll", [r["largest_roll"] for r in V if r["largest_roll"] is not None], "deg", [f"{r['id']} {r['clip']} {r['largest_roll_frame']}" for r in V if r["largest_roll"] is not None], "horizon tilt while the pitch is above -60 deg")
            put(f"{tag}.camera.vert_fastest_pitch", [r["fastest_pitch_deg_s"] for r in V], "deg/s", [f"{r['id']} {r['clip']} {r['fastest_pitch_frame']}" for r in V])
    Q = jl("railspeed.json")
    if Q:
        for tag, pre in (("thps34", "thps34"), ("thps12", "thps12")):
            g = [r for r in Q if r["clip"].startswith(pre)]
            rr = [r for r in g if r["id"].startswith(("GR", "GH")) and not r["id"].endswith("roll")]
            put(f"{tag}.speed.on_rail", [r["speed"] for r in rr], "m/s", [f"{r['id']} {r['clip']} {r['frames']} ({r['what']})" for r in rr], "+-8 % and +-0.5 m/s; straight-line fit, so a curved rail reads low")
            rr = [r for r in g if r["id"].endswith("roll")]
            put(f"{tag}.speed.rolling_next_to_rail", [r["speed"] for r in rr], "m/s", [f"{r['id']} {r['clip']} {r['frames']} ({r['what']})" for r in rr])
            rr = [r for r in g if r["id"].startswith("MA")]
            put(f"{tag}.speed.in_manual", [r["speed"] for r in rr], "m/s", [f"{r['id']} {r['clip']} {r['frames']}" for r in rr])
    K = jl("popcrouch.json")
    if K:
        for tag, pre in (("thps34", "thps34"), ("thps12", "thps12")):
            g = [r for r in K if r["clip"].startswith(pre)]
            put(f"{tag}.ollie.hip_drop_before_pop", [r["drop"] for r in g], "m", [f"{r['id']} {r['clip']} rise {r['rise']}" for r in g], "0.08 m or more counts as a visible crouch")
            put(f"{tag}.ollie.visible_crouch_time", [r["crouch_s"] for r in g if r["visible"]], "s", [f"{r['id']} {r['clip']} {r['crouch_frames'][0]}-{r['crouch_frames'][1]}" for r in g if r["visible"]], "only ollies with a visible crouch (button held)")
            put(f"{tag}.ollie.leg_extension_time", [r["extension_s"] for r in g], "s", [f"{r['id']} {r['clip']} {r['extension_frames'][0]}-{r['extension_frames'][1]}" for r in g])
    U = jl("pushslide.json")
    if U:
        put("thps34.push.foot_slides_share_of_travel", [r["share"] for r in U["push"]], "share of the distance (0 = planted)", [f"{r['id']} {r['clip']} {r['frames']}" for r in U["push"]])
        if U.get("start"):
            st = U["start"]
            put("thps34.speed.start_acceleration", [st["accel"]], "m/s^2", [f"{st['clip']} {st['from_frame']}-{st['to_frame']}"], f"{st['v0']:.1f} to {st['v1']:.1f} m/s in {st['seconds']:.2f} s with one push")
    for tag, G in (("thps34", G34),):
        v, s = span(EV, ("push",), "off", "on", G)
        put(f"{tag}.push.foot_off_to_foot_on", v, "s", s)
    S = jl("sound.json")
    if S:
        for k in ("pop", "landing", "grind contact"):
            for b in ("mid 250-2k", "2-8k", "8-16k"):
                e, c = S["events"][k][b], S["events"]["control"][b]
                T[f"thps.sound.{k.replace(' ', '_')}_over_bed_{b.replace(' ', '_')}"] = dict(mean=round(e["mean"], 2), min=round(e["p10"], 2), max=round(e["p90"], 2), n=e["n"], unit="dB (min/max are 10th/90th percentile)", source=["tools/measure/sound.py"], note=f"music alone at random moments gives {c['mean']:.1f} dB (n={c['n']})")
        for b, e in S["roll"].items():
            T[f"thps.sound.rolling_minus_airborne_{b.replace(' ', '_')}"] = dict(mean=round(e["mean"], 2), min=None, max=None, n=e["n"], unit="dB", source=["tools/measure/sound.py, vert airs"], note=f"standard error {e['se']:.2f}; positive in {e['positive']} of {e['n']}")
        for c, d in S["clips"].items():
            T[f"{c}.sound.loudness"] = dict(mean=d["I"], min=None, max=None, n=1, unit="LUFS integrated", source=[c], note=f"range {d['LRA']} LU, peak {d['peak']} dBFS")
    MO = []
    for l in open(os.path.join(HERE, "moments.csv")):
        if l.startswith("#") or not l.strip():
            continue
        i, clip, a, b, shows, watch = l.rstrip("\n").split("|")
        p = pts(clip) if os.path.exists(os.path.join(MG, "frames", clip, "pts.csv")) else None
        MO.append(dict(id=i, file=f"refs/clips/games/{clip}" + (".webm" if clip == "session-trailer" else ".mp4"), frames=[int(a), int(b)], seconds=[round(p[int(a)], 2), round(p.get(int(b), p[max(p)]), 2)] if p else None, shows=shows, watch_out=watch))
    HR = []
    for l in open(os.path.join(HERE, "hud_rects.csv")):
        if l.startswith("#") or not l.strip():
            continue
        g, what, x, y, w, h, on = l.strip().split("|")
        k, size = {"thps34": (2.0, "2560x1440"), "thps12": (1.5, "1920x1080"), "skate3": (0.5, "640x360"), "sxl-trailer": (1.0, "1280x720")}[g]
        HR.append(dict(game=g, what=what, rect_1280x720=[int(x), int(y), int(w), int(h)], rect_source=[int(round(float(v) * k)) for v in (x, y, w, h)], source_size=size, read_on=on))
    for tag in ("thps34", "thps12"):
        area = lambda q: 100.0 * q["rect_1280x720"][2] * q["rect_1280x720"][3] / (1280 * 720)
        idle = [q for q in HR if q["game"] == tag and "(always)" in q["what"]]
        T[f"{tag}.hud.coverage_idle"] = dict(mean=round(sum(area(q) for q in idle), 2), min=None, max=None, n=len(idle), unit="% of the frame (bounding boxes, upper bound)", source=["tools/measure/hud_rects.csv"] + [q["read_on"] for q in idle])
        for q in HR:
            if q["game"] == tag and "(always)" not in q["what"]:
                T[f"{tag}.hud.coverage_{q['what'].split(',')[0].split('(')[0].strip().replace(' ', '_')}_{q['rect_1280x720'][3]}px"] = dict(mean=round(area(q), 2), min=None, max=None, n=1, unit="% of the frame (bounding box)", source=[q["read_on"]])
    derived()
    BS = jl("bodysnap.json")
    if BS:
        slope = [r for r in BS if r["id"] in ("S1", "S3", "S4") and not r["from_is_repeat"]]
        put("thps34.landing.body_turn_in_one_frame_on_slopes", [abs(r["turn_deg"]) for r in slope], "deg", [f"{r['id']} {r['clip']} {r['frames'][0]}->{r['frames'][1]} ({r['what']}; usual step {r['usual_step_deg']} deg)" for r in slope], "ankles-to-neck line in the picture, between two successive pictures; the worst cases found, not a share of all landings; +-6 deg")
        bs = [r for r in BS if r["id"] == "S2"]
        put("thps34.bail.body_turn_in_one_picture_at_start", [abs(r["turn_deg"]) for r in bs], "deg", [f"{r['id']} {r['clip']} {r['frames'][0]}->{r['frames'][1]} ({r['what']})" for r in bs], "+-6 deg")
        lip = [r for r in BS if r["id"] in ("S5", "S6")]
        put("thps34.grind.body_turn_in_one_picture_onto_coping_or_rail", [abs(r["turn_deg"]) for r in lip], "deg", [f"{r['id']} {r['clip']} {r['frames'][0]}->{r['frames'][1]} ({r['what']})" for r in lip], "S5 covers two frames of game time")
    OB = []
    for l in open(os.path.join(HERE, "obstructions.csv")):
        if l.startswith("#") or not l.strip():
            continue
        clip, a, b, step, kind, what = l.strip().split("|")
        OB.append(dict(file=f"refs/clips/games/{clip}.mp4", frames=[int(a), int(b)], read_every=int(step), kind=kind, what=what))
    JU = []
    jp, mp = os.path.join(HERE, "jumps.csv"), jl("camera_jumps.json")
    if os.path.exists(jp):
        for l in open(jp):
            if l.startswith("#") or not l.strip():
                continue
            clip, a, b, kind, what = l.strip().split("|")
            JU.append(dict(file=f"refs/clips/games/{clip}.mp4", frames=[int(a), int(b)], kind=kind, what=what))
        if mp:
            for tag in ("thps34", "thps12"):
                mi = sum(v for k, v in mp["minutes"].items() if k.startswith(tag))
                for kind in ("camera jump", "doorway", "effect pop"):
                    L = [j for j in JU if f"/{tag}-" in j["file"] and j["kind"] == kind]
                    T[f"{tag}.camera.{kind.replace(' ', '_')}s_per_minute"] = dict(mean=round(len(L) / mi, 2), min=None, max=None, n=len(L), unit=f"per minute of play ({mi:.1f} min searched)", source=[f"{os.path.basename(j['file'])[:-4]} {j['frames'][0]}->{j['frames'][1]}" for j in L] or ["none found among the candidates of camera_jumps.py in " + ", ".join(k for k in mp["minutes"] if k.startswith(tag))], note="candidates from camera_jumps.py, each looked at; jumps.csv")
    out = dict(moments=MO, hud_rects=HR, obstructions=OB, jumps=JU, safe_crop_16_9={"thps34 (2560x1440)": [482, 234, 1596, 898], "thps12 (1920x1080)": [293, 120, 1333, 750], "sxl-trailer (1280x720)": [0, 0, 1045, 588], "skater-xl-clip (1920x1080)": [0, 0, 1920, 1080],
                                                               "note": "free of the score, timer, stance icon, notices and trick string. Still inside: grind arc, manual arc, goal text and pickup text while they show; mask those rectangles in both films. The THPS 3+4 crop ends at the wheels (the score text starts 566 px down in 1280x720). Skate 3 has no clean crop: text lies over the board."}, meta=dict(frame_numbers="0-based picture number in ffmpeg order: ffmpeg -i CLIP -vf \"select=eq(n\\,N)\" -frames:v 1 out.png. Exact picture times: research/measure_games_inputs/frames/<clip>/pts.csv. tools/measure/extract_frames.py CLIP work/measure_games/frames/<clip> makes the full JPEG dump again (it was deleted to save space).",
                         evidence_pictures=[f"research/measure_games_evidence_{i}.jpg" for i in range(1, 8)],
                         fps={"thps34-pc-*": 59.94, "thps12-pc-*": 59.94, "skate3-x360-360p": 30, "thps2-ps1": 59.29, "skater-xl-clip": 60, "skater-xl-trailer": 29.97},
                         yardstick="skater 1.80 m sole to top of head when rolling upright; board 0.80 m; all metres and m/s carry +-6 to 8 % from this and from the body-length reading", reading_error="+-1 frame by eye unless a note says otherwise; 0.6-3.9 % of the frames of a clip are repeats of the one before",
                         written_by="tools/measure/stats.py"), targets=T)
    os.makedirs(os.path.join(ROOT, "research"), exist_ok=True)
    json.dump(out, open(os.path.join(ROOT, "research", "measure_games.json"), "w"), indent=1)
    w = sys.stdout.write
    for k in sorted(T):
        d = T[k]
        f = lambda x: "-" if x is None else f"{x:.3g}"
        w(f"{k:62s} mean {f(d['mean']):>7s}  {f(d['min'])}..{f(d['max'])}  n={d['n']}  {d['unit']}\n")


if __name__ == "__main__":
    main()
