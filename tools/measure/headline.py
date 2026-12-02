#!/usr/bin/env python3
"""Headline table (Markdown) from research/measure_games.json: THPS 3+4 and THPS 1+2 side by side.

  headline.py > work/measure_games/headline.md
"""
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
ROWS = [
    ("Flat ollie", None),
    ("first upward motion to wheels off, s", "ollie.rise_to_wheels_off", 3),
    ("wheels off to touchdown, s", "ollie.wheels_off_to_touchdown", 2),
    ("first upward motion to touchdown, s", "ollie.rise_to_touchdown", 2),
    ("wheels off to board level under both feet, s", "ollie.wheels_off_to_board_level", 2),
    ("board height at apex, m", "ollie.apex_height", 2),
    ("board height at apex, skater heights", "ollie.apex_skater_heights", 2),
    ("gravity in a flat ollie, m/s2", "ollie.gravity", 0),
    ("hip drop before the pop, m", "ollie.hip_drop_before_pop", 2),
    ("legs bend to legs straight, s", "ollie.leg_extension_time", 2),
    ("Flip tricks", None),
    ("wheels off to touchdown, flat flips only, s", "flip.flat_wheels_off_to_touchdown", 2),
    ("wheels off to touchdown, all flips incl. gaps, s", "flip.wheels_off_to_touchdown", 2),
    ("board starts to turn after wheels off, s", "flip.start_delay_after_wheels_off", 2),
    ("board turning, flat flips only, s", "flip.flat_rotation_time", 2),
    ("board turning, all flips, s", "flip.rotation_time", 2),
    ("feet back on board, share of air time", "flip.catch_fraction_of_air", 2),
    ("feet back on to touchdown, s", "flip.catch_to_touchdown", 2),
    ("Vert", None),
    ("coping to wheels on ramp, s", "vert.air_coping_to_touchdown", 2),
    ("coping going up to coping coming down, s", "vert.air_coping_to_coping", 2),
    ("coping coming down to wheels on the ramp, s", "vert.coping_to_wheels_down", 3),
    ("height over coping, measured, m", "vert.apex_over_coping", 1),
    ("height over coping, from air time, m", "vert.apex_over_coping_from_air_time", 1),
    ("gravity in a vert air, m/s2", "vert.gravity", 0),
    ("Landing", None),
    ("flat: touchdown to lowest crouch, s", "landing.flat_touchdown_to_lowest", 3),
    ("flat: lowest to rolling stance, s", "landing.flat_lowest_to_rolling_stance", 2),
    ("flat: touchdown to rolling stance, s", "landing.flat_touchdown_to_rolling_stance", 2),
    ("flat: hip height just before touchdown, share of upright", "landing.flat_hip_height_just_before_touchdown", 2),
    ("flat: lowest hip height, share of upright", "landing.flat_lowest_hip_height", 2),
    ("vert: touchdown to lowest crouch, s", "landing.vert_touchdown_to_lowest", 2),
    ("vert: lowest to rolling stance, s", "landing.vert_lowest_to_rolling_stance", 2),
    ("landings in which the pose is replaced in one frame, share", "landing.share_with_pose_replaced_in_one_frame", 2),
    ("landings with a fast first frame, share", "landing.share_with_fast_first_frames", 2),
    ("body axis turned in one frame on slopes (worst cases), deg", "landing.body_turn_in_one_frame_on_slopes", 0),
    ("Grinds", None),
    ("contact to settled pose, s", "grind.contact_to_settled_pose", 2),
    ("contact to lowest crouch, s", "grind.contact_to_lowest", 3),
    ("contact to name on screen, s", "grind.contact_to_name_shown", 2),
    ("pull onto the rail, board lengths", "grind.pull_onto_rail_boards", 2),
    ("speed on rail, m/s", "speed.on_rail", 1),
    ("Manual", None),
    ("touchdown to settled balance, s", "manual.touchdown_to_settled_balance", 2),
    ("meter to name, s", "manual.meter_to_name_shown", 2),
    ("ollie out: meter off to wheels off, s", "manual.meter_off_to_wheels_off", 3),
    ("speed in manual, m/s", "speed.in_manual", 1),
    ("Push (with both feet on the board he also gains speed)", None),
    ("foot off to foot on, s", "push.foot_off_to_foot_on", 2),
    ("share of the way the pushing foot slides", "push.foot_slides_share_of_travel", 2),
    ("Speed and turning", None),
    ("cruise speed, m/s", "speed.cruise", 1),
    ("start of run, m/s2", "speed.start_acceleration", 0),
    ("camera yaw rate in a hard carve, deg/s", "turning.camera_yaw_rate_in_carves", 0),
    ("heading rate in a hard carve, deg/s", "turning.heading_rate_in_carves", 0),
    ("lean change in a carve, deg", "turning.body_lean_change", 0),
    ("Camera", None),
    ("distance behind at cruise, m", "camera.distance_behind_cruise", 2),
    ("height above ground at cruise, m", "camera.height_above_ground_cruise", 2),
    ("pitch at cruise, deg", "camera.pitch_cruise", 1),
    ("horizon row, share of height from the top", "camera.horizon_row", 2),
    ("head row, share of height from the top", "camera.head_row", 2),
    ("feet row, share of height from the top", "camera.feet_row", 2),
    ("sideways offset, share of width", "camera.lateral_offset", 3),
    ("yaw catch-up time constant at cruise, s", "camera.yaw_time_constant_cruise", 2),
    ("largest angle between travel and camera (95th percentile in a window), deg", "camera.max_lag_angle", 0),
    ("ollie: camera above the ground at the top, m", "camera.ollie_cam_up_at_apex", 2),
    ("ollie: camera above his feet at the top, m", "camera.ollie_cam_over_feet_at_apex", 2),
    ("ollie: camera above the ground at touchdown, m", "camera.ollie_cam_up_at_touchdown", 2),
    ("ollie: camera above the ground 20 frames after touchdown, m", "camera.ollie_height_20_frames_after_touchdown", 2),
    ("ollie: pitch at touchdown, deg", "camera.ollie_pitch_at_touchdown", 0),
    ("vert: frames after the coping until it looks 45 deg down", "camera.vert_frames_to_45_down", 0),
    ("vert: steepest look down, deg", "camera.vert_lowest_pitch", 0),
    ("vert: largest horizon tilt, deg", "camera.vert_largest_roll", 0),
    ("vert: fastest pitch change (swing at re-entry), deg/s", "camera.vert_fastest_pitch", 0),
    ("camera jumps (view somewhere else in the next picture), per minute, at least", "camera.camera_jumps_per_minute", 1),
    ("skater height, rolling tuck, share of frame", "picture_height.rolling", 3),
    ("skater height, rolling upright, share of frame", "picture_height.rolling_upright", 3),
    ("skater height, street air, share of frame", "picture_height.street_air_middle", 3),
    ("skater height, vert air, share of frame", "picture_height.vert_air_middle", 3),
    ("skater height, grind, share of frame", "picture_height.grind_settled", 3),
    ("skater height, manual, share of frame", "picture_height.manual_settled", 3),
    ("Bails", None),
    ("loss to upright on board, s", "bail.loss_to_upright_on_board", 2),
    ("loss to clean rolling, s", "bail.loss_to_control_clean", 2),
    ("Pace", None),
    ("named tricks per 10 s of play", "pace.tricks_per_10s", 2),
    ("seconds between obstacles", "pace.seconds_between_obstacles", 2),
    ("bails inside named combos, per minute of play", "pace.bails_per_minute", 2),
    ("Screen", None),
    ("landed score on screen, s", "hud.landed_score_on_screen", 2),
    ("touchdown to landed score, s", "hud.touchdown_to_landed_score", 3),
    ("goal banner on screen, s", "hud.goal_banner_on_screen", 2),
    ("notice at the right on screen, s", "hud.notice_on_screen", 2),
    ("pickup text over the skater, s", "hud.pickup_text_on_screen", 2),
    ("level-up card on screen, s", "hud.level_up_card_on_screen", 2),
    ("always-on HUD, % of the frame (boxes)", "hud.coverage_idle", 1),
    ("Derived by arithmetic from the rows above (stats.py, derived())", None),
    ("fall speed at a flat touchdown, m/s", "derived.fall_speed_at_flat_touchdown", 1),
    ("fall in one frame at a flat touchdown, m", "derived.fall_per_frame_at_flat_touchdown", 2),
    ("ollie gravity in g", "derived.ollie_gravity_in_g", 1),
    ("cruise speed, km/h", "derived.cruise_speed_kmh", 0),
    ("lean a balanced rider needs, earth gravity, from the camera's yaw rate, deg", "derived.balanced_lean_earth_gravity_camera_rate", 0),
    ("the same from the heading rate, deg", "derived.balanced_lean_earth_gravity_heading_rate", 0),
    ("lean under the game's own gravity, from the camera's yaw rate, deg", "derived.balanced_lean_game_gravity_camera_rate", 0),
    ("the same from the heading rate, deg", "derived.balanced_lean_game_gravity_heading_rate", 0),
    ("turn radius from the camera's yaw rate, m", "derived.turn_radius_camera_rate", 1),
    ("turn radius from the heading rate, m", "derived.turn_radius_heading_rate", 1),
    ("camera has 63 % of a turn after, frames", "derived.camera_catchup_63_frames", 0),
    ("camera has 90 % of a turn after, frames", "derived.camera_catchup_90_frames", 0),
    ("time constant of the camera's height after an ollie, s", "derived.camera_height_settle_time_constant", 2),
    ("landing compression, share of upright hip height", "derived.landing_compression_share_of_hip_height", 2),
    ("vert gravity / ollie gravity", "derived.vert_gravity_share_of_ollie_gravity", 2),
]


def main():
    T = json.load(open(os.path.join(ROOT, "research", "measure_games.json")))["targets"]

    def cell(tag, key, n):
        d = T.get(f"{tag}.{key}")
        if d is None or d["mean"] is None:
            return "-"
        mm = f" ({d['min']:.{n}f} to {d['max']:.{n}f})" if d["min"] is not None and d["n"] > 1 else ""
        return f"{d['mean']:.{n}f}{mm}, n={d['n']}"

    print("| | THPS 3+4 | THPS 1+2 |\n|---|---|---|")
    for r in ROWS:
        if r[1] is None:
            print(f"| **{r[0]}** | | |")
        else:
            print(f"| {r[0]} | {cell('thps34', r[1], r[2])} | {cell('thps12', r[1], r[2])} |")


if __name__ == "__main__":
    main()
