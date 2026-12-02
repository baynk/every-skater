#!/usr/bin/env python3
"""Cuts the segments up by move and writes the index.

  index.py        writes research/track/moves.json and research/track/INDEX.md from the exported segments (run after export.py, measures.py and poses.py)
"""
import glob
import json
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

# move: [(segment, from, to, remark)]   from and to: event name, frame number, or None for the end of the segment. Best first.
USE = {
    "ride": [("may_relax_goofy", None, None, "standing easy, arms hanging"), ("ele_rail_ollie", 3018, 3036, "easy roll before a trick"), ("ele_rail_ollie", 3108, None, "upright after landing"), ("kickflip_c", "upright", None, "low roll-away"),
             ("may_lip_dropin", "flat", None, "out of a bowl"), ("kenya_manual", None, "crouch_start", ""), ("shoveit_c", None, "crouch_start", "feet close together"), ("shoveit_c", "upright", None, ""), ("ele_white_kfout", "upright", None, "")],
    "ride_fakie": [("ele_man_land", 5556, None, "goofy rider rolling backwards")],
    "push": [("kenya_push", None, None, "one full push; best body"), ("ele_rail_push", None, None, "one push, foot back on the board"), ("par_push2", None, None, "two pushes, legs and hips only"), ("h8_push3", None, None, "timing only")],
    "carve": [("may_carve_flat", "flat", None, "easy roll, then heelside carve up a bank"), ("may_carve_close", "wall_enter", "flat", "carve up a bowl wall, kickturn at the lip, down")],
    "crouch": [("ollie_c2", None, "pop", ""), ("kickflip_c", None, "pop", ""), ("ele_rail_ollie", 3030, "pop", "from standing"), ("ele_ledge_man", None, "pop", ""), ("par_barrel2", None, "pop", "for a high ollie"), ("ollie_c1", None, "pop", ""), ("may_boardslide", None, "pop", "chest square to travel"),
               ("ele_tailslide", "crouch_start", "pop", "from standing, chest square to travel"), ("kenya_manual", "crouch_start", "pop", "from standing"), ("shoveit_c", "crouch_start", "pop", "from standing"), ("par_static_ledge", "crouch_start", "pop", "from standing; popped off the leading end"),
               ("ele_white_man", None, "pop", ""), ("par_barrel1", None, "pop", ""), ("may_boardslide2", None, "pop", "")],
    "ollie": [("ollie_c2", "crouch_low", "low", "board 0.50 m up"), ("par_barrel2", "crouch_low", "low", "0.60 m, over bollards, at speed"), ("ollie_c1", "crouch_low", "low", "0.53 m"), ("ele_rail_ollie", "crouch_low", "lock_in", "on to a handrail"),
              ("ele_ledge_man", "crouch_low", "touchdown", "up on to a block"), ("ele_white_man", "crouch_low", "touchdown", "up on to a block"), ("par_barrel1", "crouch_low", "apex", "not landed: up to the apex")],
    "kickflip": [("kickflip_c", "crouch_low", "upright", "flat ground, best"), ("ele_white_kfout", None, "upright", "out of a manual, down one block"), ("may_white_kf50", "crouch_low", "lock_in", "off a bank on to a fence")],
    "flip_to_manual": [("kenya_manual", "crouch_low", "manual_start", "on to a low pad; the board in the air is grade C")],
    "shoveit": [("shoveit_c", "crouch_start", "upright", "pop shove-it")],
    "landing": [("ollie_c2", "touchdown", None, ""), ("kickflip_c", "touchdown", "upright", ""), ("ele_rail_ollie", "touchdown", "upright", "drop from a rail"), ("par_barrel2", "touchdown", "upright", "looks back at the camera"), ("ollie_c1", "touchdown", None, ""),
                ("may_boardslide", "touchdown", "upright", ""), ("ele_white_kfout", "touchdown", "upright", ""), ("ele_tailslide", "touchdown", "upright", ""), ("shoveit_c", "touchdown", "upright", ""), ("kenya_manual", "drop_touchdown", None, "small drop"), ("par_ledge_land", "touchdown", "upright", "after a half turn")],
    "landing_big": [("may_stair_land", None, "upright", "down about eleven stairs, last metre of the fall included")],
    "landing_sketchy": [("may_white_dropin", "off", "upright", "back into a bank off a fence, feet side by side, then set right"), ("may_rail_fakie", "touchdown", None, "very low"), ("ilo_save", None, "upright", "hand down and up; rough")],
    "fifty_fifty": [("ele_rail_ollie", "lock_in", "off", "down a handrail"), ("may_white_kf50", "lock_in", "off", "along a fence"), ("par_static_ledge", "lock_in", "exit_pop", "along a ledge")],
    "boardslide": [("may_boardslide", "pop", "touchdown", "across a handrail, pop to landing"), ("may_boardslide2", "pop", "off", "down a handrail, pop to leaving it")],
    "tailslide": [("ele_tailslide", "pop", "touchdown", "frontside")],
    "manual": [("ele_ledge_man", "manual_start", "manual_end", ""), ("ele_white_man", "manual_start", "manual_end", ""), ("kenya_manual", "manual_start", "manual_end", "")],
    "wall": [("may_carve_close", "wall_enter", "lip", ""), ("may_lip_dropin", "wall_enter", "lip", ""), ("may_bowl_air1", "wall_enter", "lip", ""), ("may_bowl_slam", "wall_enter", "lip", "")],
    "pump": [("may_pump_roll", None, "relaxed", "through the bottom of a bowl")],
    "drop_in": [("may_lip_dropin", "stall", "upright", "sitting on the lip, tips in, rolls out")],
    "grab": [("may_bowl_air1", "wall_enter", "flat", "melon, wall to flat"), ("may_bowl_slam", "wall_enter", "release", "the same air that goes wrong")],
    "bail": [("may_slam_bail", None, "slide_end", "board lost in the air to the end of the slide")],
    "get_up": [("may_slam_bail", "slide_end", None, "slide to standing")],
}
KEY = ["ride", "ride_fakie", "push", "crouch", "ollie", "kickflip", "heelflip", "inward_heelflip", "varial_kickflip", "tre_flip", "shoveit", "shoveit_360", "bs180", "fs180", "bs_flip", "fs_flip", "nollie_fakie", "landing", "landing_big", "landing_sketchy", "stumble", "bail", "get_up",
       "boardslide", "fifty_fifty", "five_o", "feeble", "crooked", "nosegrind", "noseslide", "tailslide", "manual", "nose_manual", "powerslide", "revert", "carve_toeside", "carve_heelside", "carve", "wall", "pump", "air", "grab", "lip_turn", "lip_stall", "axle_stall", "drop_in", "wallride"]
REJECTS = {"may_hip_ollie": "the board was not followed on the banks and in the air (the feet end up below it), and the last frames break", "may_pump_crouch": "seen from behind with the board end on; the feet come out in the wrong order along the board",
           "may_sit": "somebody sitting on a kerb; the depth of the legs is wrong"}

import moves_open                                                  # noqa: E402
for _m, (_at, _rows) in moves_open.USE.items():
    USE.setdefault(_m, [])
    USE[_m][_at:_at] = _rows


def cut(rec, a, b, grade=None):
    """The frames of a segment between two marks: the first frame at or before the one, to the first at or after the other."""
    fr = rec["frames"]
    num = lambda m: m if isinstance(m, (int, float)) else rec["events"][m]["frame"]                   # noqa: E731
    i = 0 if a is None else max([k for k, f in enumerate(fr) if f["n"] <= num(a)] or [0])
    j = len(fr) - 1 if b is None else min([k for k, f in enumerate(fr) if f["n"] >= num(b)] or [len(fr) - 1])
    t0, t1 = fr[i]["t"], fr[j]["t"]
    guess = {k: round(sum(r["t1"] >= t0 - 1e-6 and r["t0"] <= t1 + 1e-6 for r in rec["arms"][k]) and
                      sum(any(r["t0"] - 1e-6 <= f["t"] <= r["t1"] + 1e-6 for r in rec["arms"][k]) for f in fr[i:j + 1]) / (j - i + 1), 2) for k in ("elbow_l", "wrist_l", "elbow_r", "wrist_r")}
    return dict(segment=rec["name"], open=rec["source"]["open_licence"], grade=rec["grade"], cut_grade=grade or rec["grade"], credit=rec["source"].get("credit"), arms={k: v for k, v in guess.items() if v}, frame0=fr[i]["n"], frame1=fr[j]["n"], t0=t0, t1=t1, seconds=round(t1 - t0, 3), frames=j - i + 1,
                events={e: round(v["t"] - t0, 4) for e, v in rec["events"].items() if t0 - 0.02 <= v["t"] <= t1 + 0.02})


def moves(recs):
    out = {}
    for mv, rows in USE.items():
        out[mv] = [dict(cut(recs[r[0]], r[1], r[2], *r[4:]), note=r[3]) for r in rows]
    return out


TOP = """# Motion tracked from real footage

Board-relative 3D body poses over time, with event timings, for {nseg} pieces of real skating ({frames} frames, {secs:.0f} seconds), plus {npose} named key poses and statistics per move.
**{nopen} of the pieces are openly licensed** (`open: true`, {openframes} frames): only these may go into the game, with the credit in `credit` (see `OPEN_SOURCES.md`). The others are for study: measures only.
This file is written by `tools/track/index.py`. Do not edit it by hand.

| file | what it is |
|---|---|
| `<segment>.json` | one piece of footage: joints, angles, board and foot contact per frame, events |
| `moves.json` | which frames of which segment show each move, best first, with the event times from the start of the cut. `open` is true where the motion may ship; `cut_grade` is the grade of the cut alone; `arms` is the share of its pictures in which an elbow or wrist is a guess; `credit` says whom to name |
| `burst_clock.json` | the clock of the Tokyo 2023 photo bursts: slow-down of the three films, free fall, spacing of every photograph |
| `lens.json` | the wide lens of the Paris film (`pa2_*`), as measured (`lens.py`); not a segment (no `frames`) |
| `OPEN_SOURCES.md`, `open_sources.json` | every openly licensed film and burst: page, author, licence, what was taken from it; what each page said, word for word |
| `poses.json` | {npose} named key poses, each one frame of a segment ({pg}) |
| `measures_real.json`, `measures_real.md` | timings, heights and angles per move: mean, min, max, n and every value by segment |
| `check/*.jpg` | source frames beside the redrawn skeleton (openly licensed clips), and `check/poses.jpg`, `check/poses_open.jpg`: every key pose as a stick figure (second file: the second round's) |
| `work/track/check/*.jpg` | the same for clips without a confirmed open licence. Not in git; only numbers leave those clips. `sheets.py` makes them again |

## Loading it

```python
import json
seg = json.load(open("research/track/ollie_c2.json"))
for f in seg["frames"]:
    f["t"], f["joints"]["pelvis"], f["angles"]["knee_l"], f["board"]["pitch"], f["foot_contact"]["front"]
for c in json.load(open("research/track/moves.json"))["moves"]["ollie"]:      # best first
    if not c["open"]:
        continue                                                             # study footage: not for the game
    frames = [f for f in json.load(open(f"research/track/{{c['segment']}}.json"))["frames"] if c["t0"] - 1e-6 <= f["t"] <= c["t1"] + 1e-6]
```

```gdscript
var seg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
var p: Array = seg.frames[0].joints.pelvis
var pelvis := Vector3(p[0], p[1], p[2])      # right-handed, Y up, as in Godot; the nose of the board is +X here
```

Use `t`, not the frame number, as the clock (repeated pictures have been dropped, see below). For motion between frames interpolate joints, then put the bones back to length.

## Frame and signs

- X = direction of travel, Y = up, Z = to the rider's right when facing travel. Metres of a 1.78 m rider. Right-handed.
- Origin: the middle of the top of the deck, so it moves with the board. With no board (`board: null`: `may_slam_bail`, `br4_*`, `bak_getup`, `gos_fall_body`, `ilo_j*`, `ilo_nb_*` and so on): on the ground under the pelvis. The ground under a rolling board is `board.deck_height_rolling` below the origin.
- Every rider is shown left foot forward (regular), so the chest faces +Z. Goofy riders were mirrored (Z to -Z, left and right swapped): `mirrored: true`. `_l` is always the front side, `_r` the back side.
- Board: `pitch` + = nose up; `yaw` + = nose turned anticlockwise from above, against travel; `roll` + = toe edge down. `flip` and `spin` are degrees of rotation about the long axis and about the vertical, read off the film by eye (30 degrees either way): a kickflip runs 0 to -360, a heelflip 0 to +360; `spin` + = anticlockwise from above for the left-foot-forward rider shown, so a backside shove-it runs 0 to -180. (Until the second round `shoveit_c` had its spin written as the goofy rider rode it; its sign is now turned round to this rule.)
- Angles: knees, elbows, hip bend: 180 = straight. `trunk_lean` from upright; `trunk_fwd` + = towards the toes; `trunk_along` + = towards the nose. `shoulder_yaw`, `hip_yaw` against the board: 0 = in line with it, + = chest opened towards the nose (`shoulder_yaw_travel`: the same against travel). `head_pitch` + = up; `head_yaw` against travel (0 = looking where he goes, - = towards the toe side); `head_yaw_chest` against the chest. `hip_height` = hip joints above the deck over the same standing straight (0.946 m). `hand_*_hip`, `hand_*_head` = wrist above the hips, the head (m). `com_*` = centre of mass from the origin (m). `foot_*_x` = middle of the foot along the board from its middle. `toe_*_yaw` = toes against the board: -90 = straight across towards the toe side.
- A fakie or switch trick by a regular rider is filmed with his right foot leading: the file says goofy (mirrored) and the pose is the one of a nollie (popped off the leading end). Use the fakie cuts for nollies too.
- On walls and the bank (`bowl_wall`, `carve_wall`, `drop_in`, `air_grab`, `carve`, `lip_*`, `axle_stall`) heights are along the deck's normal, not straight up.

## What is in a segment

```
name, fps, moves, grade, stance_filmed, mirrored, view, camera, notes
source   {{file, start, end (s), video_fps, frame_start, frame_end, open_licence, credit {{title, author, licence, licence_url, page}}}}
arms     {{elbow_l, wrist_l, elbow_r, wrist_r: [{{t0, t1, frames}}] where that joint is a guess, share_guessed, note}}
burst    {{photos_per_second, film_seconds_per_real_second}} (photo bursts)
person_scale  normalised_over_real: lengths were multiplied by this to make the rider 1.78 m (from a board taken as 0.80 m; null without a board or with a longboard)
board    {{length, deck_height_rolling}}
frames[] {{t, n (video frame),
          joints {{pelvis spine chest neck head head_top nose shoulder_l/r elbow_l/r wrist_l/r hand_l/r hip_l/r knee_l/r ankle_l/r heel_l/r toe_l/r: [x, y, z]}},
          joint_conf {{same names: 0 to 1}}, conf, angles {{...}}, foot_contact {{front, back}},
          board {{pitch, yaw, roll, height (static cameras: above rolling), nose, tail, flip?, spin?}} or null,
          ground_contact [names] (no board), origin_world (static cameras: where the origin is, so the whole path can be replayed)}}
events   {{name: {{frame, t}}}}
hands_on_board [{{hand, edge (toe or heel), t0, t1, frames}}] (grabs: where the hand was held to the edge in the fit)
fit      {{reprojection_cm_median, reprojection_cm_p95, mean_2d_conf, bone_multipliers}}
```

`arms` says where an elbow or wrist is a guess: `joint_conf` below 0.3, or told by eye. The statistics leave such arms out.
A wrist that is never in the list was seen in every picture; its depth towards the camera is still good to 5 to 10 cm only.

`joint_conf` is how sure the 2D trackers were times how close the 3D point lands on them in the picture. It says nothing about depth: a wrist can be 1.0 and still be 10 cm wrong towards the camera. The grade and the notes speak for depth.

Skeleton: constant bone lengths of a 1.78 m adult (thigh {thigh}, shank {shank}, upper arm {uarm}, forearm {farm}; the rest in `tools/track/skeleton.py`). `foot_contact` was set by eye per range of frames and drives the fit.

## How it was made

1. Person and board boxes: RT-DETRv2-R101. Masks from SAM 2.1 for part of the clips.
2. 2D joints incl. heels and toes: RTMPose-x (Halpe-26) and RTMW-x-l, each plain and mirrored at two crop sizes, and RTMW3D-x: 5 votes a frame, fused. `ollie_c1`, `ollie_c2` and `kickflip_c` used 14 votes incl. ViTPose++-H, `shoveit_c` 6; that was slow and gained little, so the rest did without. Left and right legs swapped back where a rule said so.
3. Depth: MotionBERT for the body, RTMW3D for head and hands, used as a soft hint (8 cm). Camera tilt and focal length: GeoCalib, or by hand.
4. Board ends: from the board's box when side on and level, otherwise read by eye (`annot.py`, `annot_open.py`). A box knows nothing of perspective: in the second round its ends are used only within 15 degrees of side on and are laid along the known travel (`build.box_ends`).
5. One fit over the whole clip (`fit.py`): constant bone lengths, 2D within about 1 cm, feet on the deck without slip while in contact, rigid board, knees bending towards the toes, balance over the board while rolling, free flight left alone. Direction of travel against the camera set per clip by eye.
6. Smoothing is a penalty on acceleration inside that fit, which is zero-phase. Its equivalent cut-off at 24 pictures a second is about 10 Hz for limbs and 6 Hz for the trunk. It is let go for the frames round each pop and touchdown, so the pop is not blunted.
7. Clock: the Mayhem film (`may_*`) repeats every fifth frame and the shove-it every sixth; repeats are dropped and `t` runs at the true 23.976 and 25.
8. Second round: the same steps. While the board rolls it is held to its direction of travel (`build.heading_lock`), except where it skids (`skid`: reverts, slides, crooked landings); `TestRolling` in `test_fit.py` checks that no rolling board points more than 25 degrees off. Where a limb is hidden it is left out of the fit (`ignore` in `annot_open.py`) or only marked as a guess (`guess` in `meta_open.py`). Where a film or burst is at an unusual rate the kept pictures are spaced as measured (`burst.py`, `timing.py`). A hand seen to hold an edge of the board is held to it (`grip` in the annotation), and stays there when the body is brought to the standard size (`export.regrip`). A rider who faces the camera is sometimes taken for one seen from behind: his shoulders with the arms, hips and ears are put on the side read off by eye (`sides`), and arms read off every few pictures are filled in between in straight lines (`between`, `ilo_nm`).
9. The Moscow films (`dt22_*`, `dt96_*`) zoom. How much they zoom was measured against the background behind the rider; how long the lens is at one moment is a guess, good to a fifth or so. It changes depth a little and sizes hardly (those come from the rider's bones).

Checks: 2D reprojection error per segment is in the table. Free fall of the centre of mass against 9.81 m/s2 (a check on time and scale together) is at the end of `measures_real.md`: {fall}. Tests: `tools/track/tests/`.

By judgement rather than measurement: in side views joints are good to 2 to 4 cm in the picture plane and 5 to 10 cm in depth. Weak everywhere: head pitch and yaw (noisy, 20 degrees or more), direction of the toes, hands when blurred, and the board's yaw while it is in the air.

## The clock of the Tokyo films and bursts

The three films `commons-tokyo-2023-a/b/c.webm` are photo bursts shown as slow motion: every photograph stands for 29 (a) or 24 (b, c) film frames of 1/24 s. There are ten photographs a real second, no more: 60 to 120 real pictures a second do not exist in them.

{clock}

The same camera's other bursts (`tokyo-burst-*`, one photograph per file) are used as they are, ten a second. Times of events between two photographs are read by eye and good to about 0.03 s.
"""


def where(src):
    """A place in a film (seconds) or in a row of photographs (numbers)."""
    f = src["file"].replace("refs/clips/", "")
    return f"{f} photographs {src['frame_start']}-{src['frame_end']}" if src["start"] is None else f"{f} {src['start']:.2f}-{src['end']:.2f}"


def arm_words(share):
    """How much of an arm is a guess, in words: {"elbow_l": share of the pictures, ...}."""
    out = []
    for s, w in (("l", "front"), ("r", "back")):
        e, h = share["elbow_" + s], share["wrist_" + s]
        if e >= 0.05 and h >= 0.05 and abs(e - h) <= 0.1:
            out.append(f"{w} arm {100 * max(e, h):.0f} %")
        else:
            out += [f"{w} {k} {100 * v:.0f} %" for k, v in (("wrist", h), ("elbow", e)) if v >= 0.05]
    return ", ".join(out) or "seen"


def table(recs):
    out = ["| segment | grade | source (seconds) | pictures | true fps | filmed | view | shows | 2D error cm (median, 95 %) | arms that are guesses (share of the pictures) | flaws and notes |", "|---|---|---|---|---|---|---|---|---|---|---|"]
    for n, r in sorted(recs.items(), key=lambda kv: (not kv[1]["source"]["open_licence"], kv[1]["grade"], kv[0])):
        s = r["source"]
        out.append(f"| `{n}` | {r['grade']} | {where(s)}{'' if s['open_licence'] else ' (study only)'} | {len(r['frames'])} | {r['fps']:.2f} | {r['stance_filmed']}{', mirrored' if r['mirrored'] else ''} | {r['view']} | "
                   f"{', '.join(r['moves'])} | {r['fit']['reprojection_cm_median']:.1f}, {r['fit']['reprojection_cm_p95']:.1f} | {arm_words(r['arms']['share_guessed'])}{' (' + r['arms']['note'] + ')' if r['arms']['note'] else ''} | {r['notes']} |")
    return out


def bymove(mv):
    out = ["| move | cuts, best first: segment (grade) frames, seconds |", "|---|---|"]
    for m in KEY + [k for k in mv if k not in KEY]:
        out.append(f"| **{m}** | " + "; ".join(f"{'' if c['open'] else '(study) '}`{c['segment']}` ({c['cut_grade']}) {c['frame0']}-{c['frame1']}, {c['seconds']:.2f} s{' ' + c['note'] if c['note'] else ''}" for c in mv[m]) + " |")
    return out


def thin(mv):
    """Moves by how well open footage covers them: no open cut, one or two only, graded C only, graded A (with the segments), and those in which
    a wrist is a guess in more than half of every open cut."""
    out = dict(none=[], few=[], poor=[], best=[], arms=[])
    for m, cuts in mv.items():
        op = [c for c in cuts if c["open"]]
        segs = lambda q: ", ".join(dict.fromkeys(f"`{c['segment']}`" for c in q))
        if not op:
            out["none"].append(m)
            continue
        if len(op) <= 2:
            out["few"].append(f"{m} ({segs(op)})")
        if all(c["cut_grade"] == "C" for c in op):
            out["poor"].append(m)
        a = [c for c in op if c["cut_grade"] == "A"]
        if a:
            out["best"].append(f"{m} ({segs(a)})")
        if all(max(c["arms"].get("wrist_l", 0), c["arms"].get("wrist_r", 0)) > .5 for c in op):
            out["arms"].append(m)
    return out


END = """## Thrown out

{rej}
- `refs/clips/real/commons-fredrik-andersson.webm`: inline skating, not skateboarding.
- Films of the second round that were downloaded and looked at but gave no segment are listed in `OPEN_SOURCES.md`.
- The Tony Hawk menu film clips (`thps12-menu-real-skate-films.mp4`) were not used: their timing cannot be trusted.

## What is missing

Among the OPEN footage (study footage has some of it; `(study)` in the table by move): {missing}.
Open cuts graded A: {best}. All other open cuts are graded B or C.

In the list of moves but in study footage only: {none}.

One or two open cuts only: {few}.

Open cuts graded C only: {poor}. A wrist is a guess in more than half of every open cut of: {arms}.

By eye: `rus_tail` shows the end of its tailslide only and `pa2_ntail` is popped from the leading end; `pa2_fsnose` slides for a quarter of a second, between the nose and the middle of the board; the wallride gives its legs only; powerslides are on longboards; drop-ins start from stalls on the lip; the pumping is small and of 1980 and crosses a half pipe, it does not go round a bowl. Falls and getting up (`ilo_j*`, `ilo_nb_*`) are 25 pictures a second and have no board. `ilo_hm` is the same save as `ilo_save` of the first round, whose direction is wrong; use `ilo_hm`.

## Making it again

```
zsh tools/track/get_models.sh                              # weights into work/models (about 2.2 GB); not needed for the steps below
.venv/bin/python -I tools/track/quick.py NAME              # boxes, 2D votes, fusion -> work/track/seg/NAME/fused.npz (needs the weights)
.venv/bin/python -I tools/track/cam.py NAME                # camera tilt (needs the weights)
.venv/bin/python -I tools/track/build.py NAME              # the fit -> fit.npz
.venv/bin/python -I tools/track/export.py                  # <segment>.json
.venv/bin/python -I tools/track/sheets.py                  # check sheets
.venv/bin/python -I tools/track/measures.py
.venv/bin/python -I tools/track/poses.py
.venv/bin/python -I tools/track/index.py
.venv/bin/python -I tools/track/burst.py                   # burst_clock.json (the photo bursts' clock)
.venv/bin/python -I tools/track/open_sources.py            # OPEN_SOURCES.md, open_sources.json and refs/clips/open/README.md
.venv/bin/python -I tools/track/prune.py                   # throws away decoded pictures (they come back when asked for); lists them in work/track/pruned_N.txt
for t in test_time test_fit test_export test_measures test_burst test_sources test_lens test_prune; do .venv/bin/python -I tools/track/tests/$t.py; done
```

What each clip shows and the event frames are in `tools/track/annot.py` and `annot_open.py`, grades and notes in `meta.py` and `meta_open.py`, the second round's cuts, statistics rows and poses in `moves_open.py`. `work/track/seg/NAME/` keeps the fused 2D points and the fit, so everything from `build.py` down reruns without the weights.
"""


def main():
    import segio
    import skeleton as sk
    from poses import MISSING
    recs = {}
    for p in sorted(glob.glob(os.path.join(segio.OUT, "*.json"))):
        r = json.load(open(p))
        if "frames" in r:
            recs[r["name"]] = r
    mv = moves(recs)
    segio.jsave(os.path.join(segio.OUT, "moves.json"), dict(about="Cuts of the segments by move, best first. open: true when the footage is openly licensed, so the motion may go into the game; false is for study only. t0, t1: clock of the segment. events: seconds from t0. arms: share of the frames in which that elbow or wrist is a guess (left out when none).", moves=mv), indent=1)
    meas = json.load(open(os.path.join(segio.OUT, "measures_real.json")))
    ck = json.load(open(os.path.join(segio.OUT, "burst_clock.json")))
    film = ck["films"]
    clock = "\n".join(f"- Film {k} (`{'commons-tokyo-2023-' + k}.webm`): each photograph is on the screen for {film[k]['holds_frames'][0]} frames of the film, {film[k]['film_seconds_per_photo']:.4f} s; slowed down **{film[k]['slow_down']:.2f} times** "
                      f"({film[k]['slow_down_if_the_rate_is_at_its_bounds'][0]:.2f} to {film[k]['slow_down_if_the_rate_is_at_its_bounds'][1]:.2f} at the bounds of the camera's rate)." for k in "abc")
    ex, al, fi = ck["exif"], ck["free_fall_all"], ck["free_fall_films"]
    clock += (f"\n- The camera wrote whole seconds into every photograph of the same day's bursts: only rates of {ex['all_low']:.2f} to {ex['all_high']:.2f} photographs a second fit them. Film c's photographs are numbered consecutively (checked against the photographs on Commons)."
              f"\n- Cross-check by free fall of the centre of mass: {al['flights']} flights over all the bursts give {al['seconds_per_photo']:.4f} s a photograph (standard error {al['standard_error']:.4f}), which is {100 * (1 - al['seconds_per_photo'] * 10):.0f} % less than a tenth of a second (the scale of the rider comes from a board taken as 0.80 m, a likely cause); "
              f"the {fi['flights']} flights in the films alone give {fi['seconds_per_photo']:.4f} s (standard error {fi['standard_error']:.4f}).")
    poses = json.load(open(os.path.join(segio.OUT, "poses.json")))["poses"]
    fall = ", ".join(f"{n} {c['fall_m_s2']:.1f} measured, {c['fall_expected']:.1f} expected" for n, c in meas["static_camera_pops"].items() if "fall_m_s2" in c)
    nf = sum(len(r["frames"]) for r in recs.values())
    secs = sum(r["frames"][-1]["t"] - r["frames"][0]["t"] for r in recs.values())
    pg = ", ".join(f"{sum(q['grade'] == g for q in poses.values())} {g}" for g in "ABC")
    s = TOP.format(thigh=round(sk.THIGH, 3), shank=round(sk.SHANK, 3), uarm=round(sk.UARM, 3), farm=round(sk.FARM, 3), nseg=len(recs), frames=nf, secs=secs, npose=len(poses), pg=pg, fall=fall, clock=clock, nopen=sum(r["source"]["open_licence"] for r in recs.values()), openframes=sum(len(r["frames"]) for r in recs.values() if r["source"]["open_licence"]))
    ng = ", ".join(f"{sum(r['grade'] == g for r in recs.values())} graded {g}" for g in "ABC")
    s += "\n## Segments\n\n" + f"{ng}. A: the 2D overlay is right on every frame looked at and the 3D looks right from all sides. B: the overlay is right but some depth is a best guess. C: timing, or the idea of one pose, only. Every A and B sheet was looked at.\n\n"
    s += "\n".join(table(recs)) + "\n\n## By move\n\n" + "\n".join(bymove(mv)) + "\n\n"
    th = {k: ", ".join(v) or "none" for k, v in thin(mv).items()}
    s += END.format(**th, rej="\n".join(f"- `{n}`: {w}." for n, w in REJECTS.items()), missing="; ".join(MISSING))
    open(os.path.join(segio.OUT, "INDEX.md"), "w").write(s)
    print(len(recs), "segments,", nf, "frames,", sum(len(v) for v in mv.values()), "cuts,", len(s) // 1000, "KB index")


if __name__ == "__main__":
    main()
