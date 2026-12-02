"""Which way is better, for every target that was measured on the games. Read by tools/measure/compare_all.py.

Written on 2026-11-29 before this comparison's numbers of ours existed (the commit that brings this file brings no number of ours). What its
writer already knew of ours, from the reader's finding that asked for this comparison and from the list of work of round 4, and nothing else:
vert height over the coping mean 1.96 and most 4.83 m; vert air mean 1.20, least 0.375, most 2.1 s; cruise 5.5 m/s; grind contact to settled
0.625 s and manual 0.508 s; the camera comes round in 0.111 s; ten runs without a fall; 17 of the 20 rows of compare.py hold. Where one of
those is asked about, the direction below is the one that is harder for us, if there is a choice.

A row: id, words, how exactly theirs can be read (TOL), which way is better, why. Which way:
  "less", "more"   a smaller or a larger number is better. The reason is the brief (PROMPT.md), what players complain of
                   (research/complaints.md) or a weakness that was seen on the games (research/measure_games.md, section 5)
  "real"           nearer to the mean of real skaters than the games are (research/track; tools/measure/real_all.py). The brief asks for a
                   skater from real movement and for nothing cartoonish
  None             neither way is better by itself: the table says "same" or "differs", and nothing is won or lost by it
A row that cannot be measured on ours says why ("cannot"), and is counted as such. `derived` rows follow by arithmetic from others and are
counted apart. `draws`: of how many their smallest and largest are, where that is not n (pace: of films). `largest=False`: theirs are the tenth and
ninetieth in a hundred, not the smallest and the largest. `keys`: where the games' names of one thing differ (a box's height in its name), and the contrast games' names.
"""

# how exactly theirs are read (research/measure_games.md, section 1): the difference below which two numbers are called the same
FRAME = 1 / 59.94
TOL = {
    "time": ("s", FRAME),              # by eye, plus or minus 1 frame
    "time2": ("s", 2 * FRAME),         # vert airs and bails, 2 frames
    "metre": ("share", 0.08),          # metres and m/s, 6 to 8 %
    "vert": ("share", 0.12),           # heights over the coping measured directly, and gravity there
    "vert15": ("share", 0.15),         # ... from the air time
    "deg6": ("abs", 6.0),              # turns of the body in one picture
    "words": ("abs", 0.1),             # how long words stay (every tenth picture)
    "none": ("abs", 0.0),              # nothing is said about it: the numbers as they are
}

FAST = "PROMPT: a skater from real movement; the games' jump is a rocket (no wind-up, 4.9 g)"
BODY = "PROMPT: a skater who moves like a person, from real skating frame by frame"
JUMPS = "PROMPT: sudden jumps of the pose are to be measured and removed"
CLOSE = "PROMPT: a camera that is close and low"
PULL = "PROMPT: the board is never pulled in from a distance"
BIG = "PROMPT: big air"
SPEED = "PROMPT asks for speed by name, first of all"
QUICK = "complaints.md, first to fix: falls that are fair, named, heavy and quick; the time is the player's"
CHAIN = "PROMPT: tricks that chain into combos, one obstacle leads into the next"
HUD = "the picture is the skating: words that stand on it are in its way (measure_games.md 5.10)"
TOLD = "told sooner what it was"
HEAR = "PROMPT: every effect is real skating: it has to be heard over the music"
PLAY = "what is right depends on what is played (which gap, how long the button is held, who plays): neither way is better"
TASTE = "a choice, not a quality: neither way is better by itself"


def R(id_, words, tol, better, why, **kw):
    return dict(id=id_, words=words, tol=tol, better=better, why=why, **kw)


ROWS = [
    # --- flat ollie
    R("ollie.rise_to_wheels_off", "ollie: first upward motion to wheels off", "time", "real", FAST),
    R("ollie.wheels_off_to_touchdown", "ollie: wheels off to touchdown", "time", "real", BODY + "; real gravity"),
    R("ollie.rise_to_touchdown", "ollie: first upward motion to touchdown", "time", "real", BODY),
    R("ollie.wheels_off_to_board_level", "ollie: wheels off to board level under both feet", "time", None, "not read on real skaters; " + TASTE),
    R("ollie.apex_height", "ollie: board height at the top", "metre", "real", FAST + "; big air is asked for on ramps, a 2.5 m ollie on flat is cartoonish"),
    R("ollie.apex_skater_heights", "ollie: board height at the top, in skaters", "metre", "real", FAST),
    R("ollie.gravity", "ollie: gravity of the feet's path", "metre", "real", FAST),
    R("ollie.hip_drop_before_pop", "ollie: how far the hips go down before it", "none", "real", BODY + ": he has to load before he pops"),
    R("ollie.visible_crouch_time", "ollie: how long the crouch lasts", "time", None, PLAY),
    R("ollie.leg_extension_time", "ollie: legs bent to legs straight", "time", "real", BODY),
    # --- flips
    R("flip.flat_wheels_off_to_touchdown", "flip (0.9 s of air at most): wheels off to touchdown", "time", "real", BODY + "; real gravity"),
    R("flip.flat_rotation_time", "flip (0.9 s of air at most): board turning", "time", "real", BODY),
    R("flip.wheels_off_to_touchdown", "flip, all: wheels off to touchdown", "time", None, PLAY),
    R("flip.start_delay_after_wheels_off", "flip: board starts to turn after wheels off", "time", None, "not read on real skaters; when FLIP is pressed is the player's"),
    R("flip.rotation_time", "flip, all: board turning", "time", "real", BODY),
    R("flip.wheels_off_to_catch", "flip: wheels off to feet back on board", "time", "real", BODY),
    R("flip.catch_to_touchdown", "flip: feet back on to touchdown", "time", "real", "standing on a level board in the air is a weakness (measure_games.md 5.9); people catch late"),
    R("flip.catch_fraction_of_air", "flip: feet back on board, share of the air", "none", "real", "people catch late; standing on a level board in the air is a weakness (measure_games.md 5.9)"),
    # --- other airs of the contrast games
    R("air.wheels_off_to_touchdown", "contrast games: any air, wheels off to touchdown", "time", None, PLAY),
    # --- vert
    R("vert.air_coping_to_touchdown", "vert: coping to wheels on ramp", "time2", "more", BIG),
    R("vert.air_coping_to_coping", "vert: coping going up to coping coming down", "time2", "more", BIG),
    R("vert.coping_to_wheels_down", "vert: coping coming down to wheels on ramp", "time2", None, "not read on real skaters; " + TASTE),
    R("vert.apex_over_coping", "vert: height over the coping, measured", "vert", "more", BIG),
    R("vert.apex_over_coping_from_air_time", "vert: height over the coping, from the air time", "vert15", "more", BIG),
    R("vert.gravity", "vert: gravity in the air", "vert", "real", "complaints.md 11: floaty or weightless; 9.81"),
    R("vert.height_coefficient", "vert: height = k T squared, k", "vert", "real", "gravity once more (8 k)", derived=True),
    # --- landings
    R("landing.flat_touchdown_to_lowest", "landing, flat: touchdown to lowest crouch", "time", "real", "the games go down in 4 frames (measure_games.md 5.7): no weight",
      keys={"skate3": "landing.touchdown_to_lowest", "thps2": "landing.touchdown_to_lowest", "skaterxl": "landing.touchdown_to_lowest"}),
    R("landing.flat_lowest_to_rolling_stance", "landing, flat: lowest to rolling stance", "time", "real", "a landing that is over in 0.29 s has no weight (measure_games.md 5.7)",
      keys={"skate3": "landing.lowest_to_rolling_stance", "skaterxl": "landing.lowest_to_rolling_stance"}),
    R("landing.flat_touchdown_to_rolling_stance", "landing, flat: touchdown to rolling stance", "time", "real", "a landing that is over in 0.29 s has no weight (measure_games.md 5.7)"),
    R("landing.vert_touchdown_to_lowest", "landing, vert: touchdown to lowest crouch", "time2", None, "not read on real skaters; " + TASTE),
    R("landing.vert_lowest_to_rolling_stance", "landing, vert: lowest to rolling stance", "time2", None, "not read on real skaters; " + TASTE),
    R("landing.flat_lowest_hip_height", "landing, flat: lowest hip height, share of rolling", "none", "real", BODY),
    R("landing.flat_hip_height_just_before_touchdown", "landing, flat: hip height just before, share of rolling", "none", "real", BODY),
    R("landing.vert_lowest_hip_height", "landing, vert: lowest hip height, share of rolling", "none", None, "not read on real skaters; theirs suffer from a steep camera"),
    R("landing.vert_hip_height_just_before_touchdown", "landing, vert: hip height just before, share of rolling", "none", None, "not read on real skaters; theirs suffer from a steep camera"),
    R("landing.share_with_pose_replaced_in_one_frame", "landings with the pose replaced in one frame, share", "none", "less", JUMPS),
    R("landing.share_with_fast_first_frames", "landings with a fast first frame, share", "none", "less", JUMPS),
    R("landing.body_turn_in_one_frame_on_slopes", "landing on slopes: body turned in one picture (worst cases)", "deg6", "less", JUMPS),
    # --- grinds
    R("grind.contact_to_lowest", "grind: contact to lowest crouch", "time", "real", BODY),
    R("grind.contact_to_settled_pose", "grind: contact to settled pose", "time", "less",
      "sooner is he seen to have it; that it does not snap is asked in the rows of the pull and of the body's turn. Theirs by eye, ours by the joints' distances: the harder reading for us"),
    R("grind.contact_to_name_shown", "grind: contact to its name on the screen", "time", "less", TOLD),
    R("grind.pull_onto_rail", "grind: board's way to its place on the edge, in 1 to 3 frames", "none", "less", PULL),
    R("grind.pull_onto_rail_boards", "grind: the same in board lengths", "none", "less", PULL),
    R("grind.body_turn_in_one_picture_onto_coping_or_rail", "grind: body turned in one picture (worst cases)", "deg6", "less", JUMPS),
    R("grind.wheels_off_to_contact", "contrast games: wheels off to contact with the edge", "time", "real", BODY),
    # --- manuals
    R("manual.touchdown_to_settled_balance", "manual: touchdown to settled balance", "time", "less", "sooner is he seen to have it; theirs by eye, ours by the joints' distances: the harder reading for us"),
    R("manual.meter_to_settled_balance", "manual: balance meter to settled balance", "time", "less", "sooner is he seen to have it; theirs by eye, ours by the joints' distances"),
    R("manual.meter_to_name_shown", "manual: balance meter to its name on the screen", "time", "less", TOLD),
    R("manual.meter_off_to_wheels_off", "manual: meter off to wheels off (ollie out)", "time", "less", "PROMPT: answers a button within two frames"),
    # --- bails
    R("bail.loss_to_upright_on_board", "bail: loss to upright on the board", "time2", "less", QUICK),
    R("bail.loss_to_control_clean", "bail: loss to clean rolling under control", "time2", "less", QUICK),
    R("bail.loss_to_glitch", "bail: loss to the picture-tearing effect", "time2", None, TASTE,
      cannot="ours has no such effect: he falls, lies and gets up, and nothing covers it"),
    R("bail.body_turn_in_one_picture_at_start", "bail: body turned in one picture at its start", "deg6", "less", JUMPS),
    # --- speed
    R("speed.cruise", "cruise speed", "metre", "more", SPEED),
    R("speed.slow_windows", "speed in slow stretches", "metre", None, PLAY),
    R("speed.on_rail", "speed on a rail", "metre", "more", SPEED),
    R("speed.rolling_next_to_rail", "speed rolling beside those rails", "metre", "more", SPEED),
    R("speed.in_manual", "speed in a manual", "metre", "more", SPEED),
    R("speed.start_acceleration", "start of a run: acceleration", "metre", None, "quick to start is good to play, 3 g is what no push does (measure_games.md 5.6): neither way"),
    # --- push
    R("push.foot_off_to_foot_on", "push: foot off the board to foot on", "time", "real", BODY),
    R("push.foot_slides_share_of_travel", "push: share of the way the pushing foot slides", "none", "less", "PROMPT: measure foot slip and remove it"),
    # --- turning
    R("turning.camera_yaw_rate_in_carves", "camera's yaw rate in a hard carve", "none", None, "follows from the speed and the turn: neither way"),
    R("turning.heading_rate_in_carves", "heading rate in a hard carve", "none", None, "follows from the speed and the wheels' hold: neither way"),
    R("turning.body_lean_change", "lean change in a carve", "none", None, "what is right follows from speed and turn: see the row of the lean that is short"),
    # --- camera, rolling
    R("camera.distance_behind_cruise", "camera: behind him at cruise", "metre", "less", CLOSE),
    R("camera.distance_3d_cruise", "camera: to his middle at cruise", "metre", "less", CLOSE),
    R("camera.distance_behind_slow", "camera: behind him when slow", "metre", "less", CLOSE),
    R("camera.height_above_ground_cruise", "camera: above the ground at cruise", "metre", "less", CLOSE),
    R("camera.pitch_cruise", "camera: pitch at cruise", "none", None, TASTE),
    R("camera.horizon_row", "camera: the horizon's row", "none", None, TASTE),
    R("camera.head_row", "camera: his head's row", "none", None, TASTE),
    R("camera.feet_row", "camera: his feet's row", "none", None, TASTE),
    R("camera.lateral_offset", "camera: he is beside the middle, share of the width", "none", None, TASTE),
    R("camera.yaw_time_constant_cruise", "camera: time to come round at cruise", "none", None,
      "quicker shows what is ahead sooner, slower is calmer, and no filmer was measured: neither way. Told as a difference from theirs"),
    R("camera.yaw_time_constant_slow", "camera: time to come round when slow", "none", None, "as for the row at cruise: neither way"),
    R("camera.max_lag_angle", "camera: largest angle between his way and its look", "none", None, "as for the time to come round: neither way"),
    R("camera.camera_jumps_per_minute", "camera: jumps per minute (the view is somewhere else in the next picture)", "none", "less", "PROMPT: follows the way a filmer does; a filmer does not jump"),
    R("camera.doorways_per_minute", "picture replaced by the level (doorways), per minute", "none", "less", "a filmer does not jump"),
    R("camera.effect_pops_per_minute", "flashes and smoke that go in one picture, per minute", "none", "less", "they cover the skater (measure_games.md 5.10)",
      cannot="read on drawn pictures by eye; the replays here are not drawn. Ours has dust and sparks, no full-picture flash: that is said, not measured"),
    # --- camera, ollies
    R("camera.ollie_cam_up_at_apex", "ollie: camera above the ground at the top", "metre", None, "follows from how high the ollie is (theirs 2.5 m)"),
    R("camera.ollie_cam_up_at_touchdown", "ollie: camera above the ground at touchdown", "metre", None, "follows from how high the ollie is"),
    R("camera.ollie_cam_over_feet_at_apex", "ollie: camera above his feet at the top", "metre", "less", CLOSE),
    R("camera.ollie_dist_at_apex", "ollie: camera behind him at the top", "metre", "less", CLOSE),
    R("camera.ollie_dist_at_touchdown", "ollie: camera behind him at touchdown", "metre", "less", CLOSE),
    R("camera.ollie_height_10_frames_after_touchdown", "ollie: camera above the ground 10 frames after", "metre", None, "follows from how high the ollie is"),
    R("camera.ollie_height_20_frames_after_touchdown", "ollie: ... 20 frames after", "metre", None, "follows from how high the ollie is"),
    R("camera.ollie_height_30_frames_after_touchdown", "ollie: ... 30 frames after", "metre", None, "follows from how high the ollie is"),
    R("camera.ollie_pitch_at_apex", "ollie: camera's pitch at the top", "none", None, TASTE),
    R("camera.ollie_pitch_at_touchdown", "ollie: camera's pitch at touchdown", "none", None, TASTE),
    # --- camera, vert
    R("camera.vert_pitch_at_takeoff", "vert: pitch at the coping", "none", None, TASTE),
    R("camera.vert_lowest_pitch", "vert: steepest look down", "none", None, "the report calls the look straight down hard to read, and says itself that this is a judgement: neither way"),
    R("camera.vert_pitch_at_reentry", "vert: pitch at re-entry", "none", None, TASTE),
    R("camera.vert_frames_to_45_down", "vert: frames after the coping until it looks 45 deg down", "none", None, TASTE),
    R("camera.vert_largest_roll", "vert: largest tilt of the horizon", "none", "less", "complaints.md 10: the horizon within 3 degrees"),
    R("camera.vert_fastest_pitch", "vert: fastest change of pitch", "none", "less", "complaints.md 10: at most 120 deg/s; a whip makes unwell"),
    # --- size in the picture
    R("picture_height.rolling", "his height in the picture, rolling tucked", "none", "more", CLOSE),
    R("picture_height.rolling_upright", "... rolling upright", "none", "more", CLOSE),
    R("picture_height.street_air_middle", "... middle of a street air", "none", "more", CLOSE),
    R("picture_height.vert_air_middle", "... middle of a vert air", "none", "more", CLOSE),
    R("picture_height.grind_settled", "... in a grind", "none", "more", CLOSE),
    R("picture_height.manual_settled", "... in a manual", "none", "more", CLOSE),
    # --- pace
    R("pace.tricks_per_10s", "named tricks per 10 s of play", "none", "more", CHAIN + ". Theirs: good players' captures; ours: a program's ten runs", draws={"thps34": 3, "thps12": 2}),
    R("pace.seconds_between_obstacles", "seconds between obstacles", "none", "less", CHAIN + ". Players as above", draws={"thps34": 3, "thps12": 2}),
    R("pace.bails_per_minute", "bails per minute of play", "none", None, PLAY + " (a program searched the ten runs until nothing fell)"),
    R("pace.tricks_per_10s_in_long_combos", "named tricks per 10 s in combos of five and more", "none", "more", CHAIN + ". Players as above"),
    R("pace.seconds_between_obstacles_in_long_combos", "seconds between obstacles in those", "none", "less", CHAIN + ". Players as above"),
    # --- words on the screen
    R("hud.landed_score_on_screen", "landed score on the screen", "words", None, "long enough to be read, short enough to be gone: neither way"),
    R("hud.touchdown_to_landed_score", "touchdown to the landed score", "time", "less", TOLD),
    R("hud.goal_banner_on_screen", "goal banner on the screen", "words", "less", HUD),
    R("hud.notice_on_screen", "notice on the screen", "words", "less", HUD),
    R("hud.pickup_text_on_screen", "pickup text over the skater", "words", "less", HUD, cannot="ours has nothing to pick up, and no text over the skater"),
    R("hud.level_up_card_on_screen", "level-up card", "words", "less", HUD, cannot="ours has no levels to go up and no such card"),
    R("hud.coverage_idle", "always on the screen, % of the picture (boxes)", "none", "less", HUD),
    R("hud.coverage_trick_line", "trick score and string, 1 line, % of the picture", "none", "less", HUD,
      keys={"thps34": "hud.coverage_trick_score_and_string_62px", "thps12": "hud.coverage_trick_score_and_string_45px"}),
    R("hud.coverage_trick_3_lines", "trick score and string, 3 lines, % of the picture", "none", "less", HUD,
      keys={"thps34": "hud.coverage_trick_score_and_string_120px"}, cannot="ours never shows more than the last trick and the sum: there is nothing of three lines (the one-line row is the largest there is)"),
    R("hud.coverage_goal_banner", "goal banner, % of the picture", "none", "less", HUD, keys={"thps34": "hud.coverage_goal_banner_110px", "thps12": "hud.coverage_goal_progress_text_42px"}),
    R("hud.coverage_notice", "notice at the right, % of the picture", "none", "less", HUD, keys={"thps34": "hud.coverage_notices_at_right_50px"}),
    R("hud.coverage_COMBO_letters", "COMBO letters, % of the picture", "none", "less", HUD, keys={"thps34": "hud.coverage_COMBO_letters_at_right_320px"}, cannot="ours has nothing to collect"),
    R("hud.coverage_pickup_text", "pickup text, % of the picture", "none", "less", HUD, keys={"thps34": "hud.coverage_pickup_text_in_the_centre_32px"}, cannot="ours has nothing to pick up"),
    R("hud.coverage_grind_arc", "grind balance arc, % of the picture", "none", "less", HUD,
      keys={"thps34": "hud.coverage_grind_balance_arc_above_the_skater_82px", "thps12": "hud.coverage_grind_balance_arc_above_the_skater_78px"}),
    R("hud.coverage_manual_arc", "manual balance arc, % of the picture", "none", "less", HUD,
      keys={"thps34": "hud.coverage_manual_balance_arc_left_of_the_skater_246px", "thps12": "hud.coverage_manual_balance_arc_left_of_the_skater_232px"}),
    R("hud.coverage_voice_subtitle", "voice subtitle, % of the picture", "none", "less", HUD, keys={"thps34": "hud.coverage_voice_subtitle_24px"}, cannot="ours has no voices and no subtitles"),
    R("hud.coverage_level_up_card", "level-up card, % of the picture", "none", "less", HUD, keys={"thps12": "hud.coverage_level-up_card_355px"}, cannot="ours has no such card"),
    # --- sound (the film of one whole run of ours, sound.py's arithmetic)
    R("sound.pop_over_bed_mid_250-2k", "pop over the bed, 250 Hz to 2 kHz", "none", "more", HEAR, largest=False),
    R("sound.pop_over_bed_2-8k", "pop over the bed, 2 to 8 kHz", "none", "more", HEAR, largest=False),
    R("sound.pop_over_bed_8-16k", "pop over the bed, 8 to 16 kHz", "none", "more", HEAR, largest=False),
    R("sound.landing_over_bed_mid_250-2k", "landing over the bed, 250 Hz to 2 kHz", "none", "more", HEAR, largest=False),
    R("sound.landing_over_bed_2-8k", "landing over the bed, 2 to 8 kHz", "none", "more", HEAR, largest=False),
    R("sound.landing_over_bed_8-16k", "landing over the bed, 8 to 16 kHz", "none", "more", HEAR, largest=False),
    R("sound.grind_contact_over_bed_mid_250-2k", "grind contact over the bed, 250 Hz to 2 kHz", "none", "more", HEAR, largest=False),
    R("sound.grind_contact_over_bed_2-8k", "grind contact over the bed, 2 to 8 kHz", "none", "more", HEAR, largest=False),
    R("sound.grind_contact_over_bed_8-16k", "grind contact over the bed, 8 to 16 kHz", "none", "more", HEAR, largest=False),
    R("sound.rolling_minus_airborne_full", "rolling minus airborne, all of it", "none", "more", HEAR + ": the wheels too", largest=False),
    R("sound.rolling_minus_airborne_low_60-250", "rolling minus airborne, 60 to 250 Hz", "none", None, "where the wheels' sound lies is not the same on every ground: the row of all of it says how much there is", largest=False),
    R("sound.rolling_minus_airborne_mid_250-2k", "rolling minus airborne, 250 Hz to 2 kHz", "none", "more", HEAR + ": the wheels too", largest=False),
    R("sound.rolling_minus_airborne_2-8k", "rolling minus airborne, 2 to 8 kHz", "none", "more", HEAR + ": the wheels too", largest=False),
    R("sound.rolling_minus_airborne_8-16k", "rolling minus airborne, 8 to 16 kHz", "none", None, "as for the low band: what the ground is made of decides", largest=False),
    R("sound.loudness", "loudness of the film", "none", None, TASTE + " (theirs are five captures)"),
    # --- by arithmetic from the rows above
    R("derived.fall_speed_at_flat_touchdown", "fall speed at a flat touchdown", "metre", "real", FAST, derived=True),
    R("derived.fall_per_frame_at_flat_touchdown", "fall in one frame at a flat touchdown", "metre", "real", FAST, derived=True),
    R("derived.ollie_gravity_in_g", "ollie gravity in g", "metre", "real", FAST, derived=True),
    R("derived.cruise_speed_kmh", "cruise speed in km/h", "metre", "more", SPEED, derived=True),
    R("derived.balanced_lean_earth_gravity_camera_rate", "lean a balanced rider needs (9.81, camera's rate)", "none", None, "follows from speed and turn", derived=True),
    R("derived.balanced_lean_earth_gravity_heading_rate", "... (9.81, heading rate)", "none", None, "follows from speed and turn", derived=True),
    R("derived.balanced_lean_game_gravity_camera_rate", "... (the game's own gravity, camera's rate)", "none", None, "follows from speed and turn", derived=True),
    R("derived.balanced_lean_game_gravity_heading_rate", "... (the game's own gravity, heading rate)", "none", None, "follows from speed and turn", derived=True),
    R("derived.turn_radius_camera_rate", "turn radius from the camera's rate", "none", None, "follows from speed and turn", derived=True),
    R("derived.turn_radius_heading_rate", "turn radius from the heading rate", "none", None, "follows from speed and turn", derived=True),
    R("derived.camera_catchup_63_frames", "camera has 63 % of a turn after, frames", "none", None, "the camera's time to come round once more", derived=True),
    R("derived.camera_catchup_90_frames", "camera has 90 % of a turn after, frames", "none", None, "the camera's time to come round once more", derived=True),
    R("derived.camera_height_settle_time_constant", "time constant of the camera's height after an ollie", "none", None, TASTE, derived=True),
    R("derived.landing_compression_share_of_hip_height", "landing compression, share of rolling hip height", "none", "real", BODY, derived=True),
    R("derived.vert_gravity_share_of_ollie_gravity", "vert gravity / ollie gravity", "none", None, "a person has one gravity, but a board rises faster than a body under which it is brought up: neither way", derived=True),
]

# Rows that are not targets of measure_games.json but follow from them, and were in compare.py: kept so that nothing is lost.
EXTRA = [
    R("carve.lean_short", "carve: lean short of what balance needs (heading rate)", "none", "less", "measure_games.md 5.6: turns 128 deg/s with a lean of 10: physics the body does not show", derived=True),
]
