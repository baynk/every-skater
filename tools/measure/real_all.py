"""Real skaters' numbers for the rows of rows_all.py, worked out from research/track (measures_real.json and the segments' own files).

Each is {mean, min, max, n, err, src, note}. `err`: what one number (n = 1) cannot tell, about a picture at 24 to 30 a second (0.04 s).
Where people were read from the pop and the games from the wheels' leaving, the time from pop to wheels off (0.043 s, five segments) is taken
off. Nothing here is a guess but what `note` says. No speeds, no distances of a filmer's camera and no heights over a coping were ever
measured on real skaters in this project: those rows have no real number (compare.py's 5.5 (3.5 to 8.0) m/s for a cruise has no source).
"""
import json
import os
import statistics

import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
TRACK = os.path.join(ROOT, "research", "track")
STATURE = 1.78                 # the normalised person of the tracks
STAND_HIP = 0.946              # his hip joints over the deck, standing straight (tools/track/export.py)
PICTURE = 0.04


def put(out, key, vals, src, note="", err=PICTURE):
    v = [float(x) for x in vals]
    if v:
        out[key] = {"mean": statistics.fmean(v), "min": min(v), "max": max(v), "n": len(v), "err": err, "src": "research/track/" + src, "note": note, "values": v}


def seg(name):
    return json.load(open(os.path.join(TRACK, name + ".json")))


def feet_path(name, off, td_key="touchdown"):
    """Height of the middle of both feet over time from the wheels' leaving (pop + off) to the touchdown, in real metres."""
    d = seg(name)
    k = 1.0 / d["person_scale"]["normalised_over_real"]
    t = np.array([f["t"] for f in d["frames"]])
    y = np.array([np.mean([f["joints"][j][1] for j in ("ankle_l", "ankle_r", "toe_l", "toe_r", "heel_l", "heel_r")]) + f["origin_world"][1] for f in d["frames"]]) * k
    a, b = d["events"]["pop"]["t"] + off, d["events"][td_key]["t"]
    m = (t >= a - 1e-6) & (t <= b + 1e-6)
    return t[m], y[m]


def gravity_of(t, y):
    """As heights.py reads the games': a parabola through the feet's heights."""
    A = np.stack([np.ones(len(t)), t, t * t], 1)
    x, *_ = np.linalg.lstsq(A, y, rcond=None)
    return float(-2 * x[2])


def real():
    J = json.load(open(os.path.join(TRACK, "measures_real.json")))
    M, PS = J["moves"], J["per_segment"]
    tm = lambda move, name: M[move]["timings"].get(name, {}).get("values", {})
    MR = "measures_real.json: "
    out = {}

    off = tm("ollie", "pop to wheels off")
    OFF = statistics.fmean(off.values())
    ext, low_pop = tm("crouch", "extension to pop"), tm("crouch", "lowest to pop")
    flat = tm("ollie", "pop to touchdown on flat")
    put(out, "ollie.rise_to_wheels_off", [ext[s] + off[s] for s in off if s in ext], MR + "crouch, extension to pop + ollie, pop to wheels off, the same segments")
    put(out, "ollie.wheels_off_to_touchdown", [flat[s] - off.get(s, OFF) for s in flat], MR + "ollie, pop to touchdown on flat, less pop to wheels off")
    put(out, "ollie.rise_to_touchdown", [flat[s] + ext[s] for s in flat if s in ext], MR + "crouch, extension to pop + ollie, pop to touchdown on flat")
    pops = [s for s in J["static_camera_pops"] if not s.startswith("kickflip")]
    h = {s: J["static_camera_pops"][s]["board_height_max_m"] for s in pops}
    put(out, "ollie.apex_height", h.values(), MR + "static_camera_pops", "over rolling height; a person of 1.78 m")
    put(out, "ollie.apex_skater_heights", [x / STATURE for x in h.values()], MR + "static_camera_pops over 1.78 m")
    grav = [gravity_of(*feet_path(s, off.get(s, OFF))) for s in pops]
    put(out, "ollie.gravity", grav, ", ".join(p + ".json" for p in pops) + ": a parabola through the feet's heights from wheels off to touchdown (the games': from the first upward motion, 0.04 to 0.06 s earlier)",
        "feet that are drawn up under a body rise and fall faster than the body does: people are over 9.81 by that")
    put(out, "derived.ollie_gravity_in_g", [g / 9.81 for g in grav], "the row above over 9.81")
    v = [np.sqrt(2 * g * a) for g, a in zip(grav, h.values())]
    put(out, "derived.fall_speed_at_flat_touchdown", v, "sqrt(2 g h) of the same four, as for the games")
    put(out, "derived.fall_per_frame_at_flat_touchdown", [x / 59.94 for x in v], "the row above at 59.94 pictures a second")
    cs = [s for s in PS if "crouch_start" in PS[s] and "crouch_low" in PS[s]]
    put(out, "ollie.hip_drop_before_pop", [(PS[s]["crouch_start"]["hip_height"] - PS[s]["crouch_low"]["hip_height"]) * STAND_HIP for s in cs],
        MR + "hip height at crouch_start less at crouch_low, times 0.946 m", "only the segments that show the start of the crouch")
    st, se = tm("crouch", "start of crouch to lowest"), tm("crouch", "lowest to start of extension")
    put(out, "ollie.visible_crouch_time", [st[s] + se[s] for s in st if s in se], MR + "crouch, start to lowest + lowest to start of extension", "from its very start; the games' from a fifth of the way down")
    put(out, "ollie.leg_extension_time", low_pop.values(), MR + "crouch, lowest to pop")

    FL = ["kickflip", "shoveit", "heelflip", "inward_heelflip", "varial_kickflip", "tre_flip", "bs_flip", "fs_flip", "shoveit_360"]
    td, catch, c2t = {}, {}, {}
    for m in FL:
        td.update(tm(m, "pop to touchdown"))
        catch.update(tm(m, "pop to catch"))
        catch.update(tm(m, "pop to front foot catch"))
        c2t.update(tm(m, "catch to touchdown"))
    put(out, "flip.flat_wheels_off_to_touchdown", [x - OFF for x in td.values()], MR + "pop to touchdown of all flips on flat, less pop to wheels off (0.043)")
    stairs = [x for m in FL for x in tm(m, "pop to touchdown down stairs").values()]
    put(out, "flip.wheels_off_to_touchdown", [x - OFF for x in list(td.values()) + stairs], MR + "the same with the ones down stairs")
    rot = [d["rotation_seconds"] for d in J["flips"].values()] + [J["spins"][s]["rotation_seconds"] for s in ("shoveit_c", "gos_3shove", "gos_rev")]
    put(out, "flip.flat_rotation_time", rot, MR + "flips, and spins of the three shove-its")
    put(out, "flip.rotation_time", rot, MR + "flips, and spins of the three shove-its")
    put(out, "flip.wheels_off_to_catch", [x - OFF for x in catch.values()], MR + "pop to catch of all flips, less pop to wheels off")
    put(out, "flip.catch_to_touchdown", c2t.values(), MR + "catch to touchdown of flips on flat")
    put(out, "flip.catch_fraction_of_air", [(catch[s] - OFF) / (td[s] - OFF) for s in td if s in catch], MR + "pop to catch over pop to touchdown, the same segments, both less pop to wheels off")

    airs = list(tm("air_grab", "lip to re-entry").values()) + list(tm("air", "pop to touchdown").values())
    put(out, "vert.air_coping_to_touchdown", airs, MR + "air_grab, lip to re-entry (a bowl) + air, pop to touchdown (two mini ramps, a bowl's corner)", "small ramps and one bowl; nobody was measured on a vert ramp")
    P = J["static_camera_pops"]
    g = [9.81 * P[s]["fall_m_s2"] / P[s]["fall_expected"] for s in P]
    put(out, "vert.gravity", g, MR + "static_camera_pops: how fast the middle of mass falls while nobody touches the ground", "the fits' own scatter about 9.81; read on ollies, as a body in the air is the same everywhere")
    put(out, "vert.height_coefficient", [x / 8 for x in g], "the row above over 8")

    low, up = tm("landing", "touchdown to lowest"), tm("landing", "lowest to upright")
    put(out, "landing.flat_touchdown_to_lowest", low.values(), MR + "landing, touchdown to lowest")
    put(out, "landing.flat_lowest_to_rolling_stance", up.values(), MR + "landing, lowest to upright")
    put(out, "landing.flat_touchdown_to_rolling_stance", [low[s] + up[s] for s in low if s in up], MR + "landing, the two together, the same segments")
    L = [s for s in low if s in PS and "low" in PS[s] and "upright" in PS[s] and "touchdown" in PS[s]]
    hh = lambda s, e: PS[s][e].get("hip_height")
    L = [s for s in L if None not in (hh(s, "low"), hh(s, "upright"), hh(s, "touchdown"))]
    put(out, "landing.flat_lowest_hip_height", [hh(s, "low") / hh(s, "upright") for s in L], MR + "landing, hip height at low over upright, the same segments")
    put(out, "landing.flat_hip_height_just_before_touchdown", [hh(s, "touchdown") / hh(s, "upright") for s in L], MR + "landing, hip height at touchdown over upright, the same segments")
    put(out, "derived.landing_compression_share_of_hip_height", [(hh(s, "touchdown") - hh(s, "low")) / hh(s, "upright") for s in L], MR + "the two above, the one less the other")

    ev = lambda s: {k: e["t"] for k, e in seg(s)["events"].items()}
    lo = []
    for s in ("ele_rail_ollie", "par_static_ledge"):
        e = ev(s)
        lo.append(e["grind_low"] - e["lock_in"])
    put(out, "grind.contact_to_lowest", lo, "ele_rail_ollie.json, par_static_ledge.json: lock_in to grind_low")
    lock = []
    for m, n in (("boardslide", "pop to lock-in"), ("tailslide", "pop to lock-in"), ("crooked", "pop to lock-in"), ("noseslide", "pop to lock-in"), ("kickflip", "pop to lock-in on fence")):
        lock += list(tm(m, n).values())
    put(out, "grind.wheels_off_to_contact", [x - OFF for x in lock], MR + "pop to lock-in of slides, crooked grinds and kickflips on to a fence, less pop to wheels off")

    e = ev("may_slam_bail")
    put(out, "bail.loss_to_upright_on_board", [e["upright"] - e["board_lost"]], "may_slam_bail.json: board_lost to upright", "upright on his feet; his board is not under them yet")

    p = [tm("push", n) for n in ("pass the board to plant", "foot on ground", "toe off to foot back on board")]
    put(out, "push.foot_off_to_foot_on", [sum(statistics.fmean(x.values()) for x in p)], MR + "push, pass the board to plant + foot on ground + toe off to foot back on board", "three means added: no segment shows all three")
    x = out["push.foot_off_to_foot_on"]
    x["min"], x["max"], x["n"] = sum(min(q.values()) for q in p), sum(max(q.values()) for q in p), min(len(q) for q in p)
    return out


if __name__ == "__main__":
    for k, v in real().items():
        print("%-50s %.3f (%.3f to %.3f), n=%d   %s" % (k, v["mean"], v["min"], v["max"], v["n"], v["src"]))
