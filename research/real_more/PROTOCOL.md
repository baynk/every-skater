# More real numbers: what is read, how, and what it is compared with

Written on 2026-11-30 before any of these films was looked at for this. Our own numbers were known to the writer (rounds/04/measured_first); so
nothing here is chosen clip by clip: what is read is fixed below, every stretch that fits the rule is read and kept, and what is left out is
listed with its reason (`readings.csv`, `left_out.csv`). Which way is better stays as it is in `tools/measure/rows_all.py` (3bde9404).

Footage: `refs/clips/real`, `refs/clips/open`, `refs/clips/tricks`, and the tracks made of them (`research/track`). No number from a book or the
web. Not `refs/clips/games`. A stretch is one uncut piece of film. Slow motion is left out of every time and speed (told by: pictures that repeat,
or a fall that is slower than 9.81 m/s2 by more than a third).

Yardsticks and their errors. The board is 0.80 m (real boards 0.79 to 0.82: 2.5 %). A man is 1.78 m (1.70 to 1.86: 4.5 %). Where both can be
had the board is taken. Perspective: a length is only taken at the depth of the thing that is measured (board against board, man against the man
in the same picture); sideways motion only where the way lies within 30 degrees of the picture's plane (at 30 degrees 13 % too small), else it is
left out. Reading: one picture at each end (0.033 to 0.04 s at 24 to 30 pictures a second). The error of each reading is written beside it.

A row's range is the smallest to the largest reading of all stretches (a stretch is one reading: its mean). Its n is the number of stretches.

| row(s) | what is read on people | against |
|---|---|---|
| speed.cruise | speed of the board rolling on flat or nearly flat ground with no foot pushing in the stretch, 0.25 s and more, before a trick or after a landing: the world path of the tracks with a still camera (`origin_world`, board scale), and `real_speed.py` (board against the ground behind it) on other stretches seen from the side | games: median speed of rolling windows; ours: the same |
| speed.on_rail | the board's speed along the rail, ledge or coping between lock and leaving, 0.2 s and more, the same two ways | games' and ours: speed on the rail |
| speed.rolling_next_to_rail | rolling in the last second before those locks | the same |
| speed.in_manual | the board's speed in a manual of 0.3 s and more | the same |
| vert.apex_over_coping | airs out of a transition that leave the lip and come back into a ramp: the highest point of the board (or of the feet) over the lip, in board lengths or man's parts at the same depth; only where the lip is seen | games: feet over the coping; ours: the same |
| vert.air_coping_to_touchdown, air_coping_to_coping | the same airs: pictures from the board's passing the lip to the wheels' touching the ramp (to its passing the lip coming down) | the same |
| ollie.hip_drop_before_pop | is there (n = 4); more only if a track shows the start of the crouch | as it is |
| bail.loss_to_upright_on_board | falls: from the picture in which the board is lost (or the first part other than a foot touches the ground, if that is all there is) to the first picture in which he stands upright on his feet | games: to upright on the board; a person is on his feet before he is on his board: the note says so |
| bail.loss_to_control_clean | falls in which the film goes on until he rolls again on his board: from the loss to that picture | games: to clean rolling |
| grind.contact_to_settled_pose, manual.touchdown_to_settled_balance, manual.meter_to_settled_balance | on the tracks (joints in space, 24 to 30 a second, made 60 a second by a line between pictures): exactly the rule that ours is read with (`ours_all.settled`), from lock_in, from touchdown or manual_start; the rule asks for 0.8 s in the grind or manual: shorter ones cannot be read and are listed | ours by the same rule; games by eye |
| pace.seconds_between_obstacles, pace.seconds_between_obstacles_in_long_combos | uncut filmed lines and contest runs with two obstacles and more: seconds from the first touch of the first obstacle to the last touch of the last, over the number of obstacles less one; obstacles as in pace.py (grind, slide, lip trick, wallride, air out of a ramp) ; "long combos": lines with five tricks and more without a step off the board or a push more than two | games: play time over obstacles; in combos of five and more |
| pace.tricks_per_10s, pace.tricks_per_10s_in_long_combos | the same stretches: named tricks over seconds from the first trick's start to the last one's end | the same |
| picture_height.* | only a filmer who goes along with the rider (skating or running behind or beside him): highest to lowest point of the man (pose, as for the games) as a share of the picture's height; median of a stretch; rolling, rolling upright, street air, vert air, grind, manual. Wide lenses are named, the share is what is on the picture. Tripods and stands are not filmers here | games and ours: the same share |
| camera.distance_behind_cruise, distance_3d, height_above_ground_cruise, horizon_row, head_row, feet_row, lateral_offset, pitch | the same stretches. Rows of head and feet and the sideways place straight from the picture. Distance: only where the lens was measured (`lens.json`: the Paris film) or its maker's angle can be had from the film itself; else not measured. Height over the ground: from where the horizon (or the lines of the place that run level) cuts the man: his height over that line in shares of himself; only on flat ground and where that line can be read | games: from a camera solve; ours: exact |
| camera.yaw_time_constant_cruise, max_lag_angle | a filmer behind a rider who turns by 30 degrees and more inside an uncut follow stretch: lag of the picture's own turning (background motion) behind the rider's way. Only if such a stretch is there | games and ours: the regression of metrics.py |
| turning.*, push.*, camera.ollie_*, camera.vert_* | not looked for: no film here is solved for its camera | - |

What the footage does not give is said: not measured.

## What was changed while reading (2026-11-30), and why

Each change is one of method, made because a first reading showed that the way above does not give the thing; the directions, the rows and the rule are
as they were. Our numbers were known; what a change does to our verdict is said where it does something.

- Speeds: the tracks' exported path (`origin_world`) is not used: of a still camera it is 15 to 40 % too quick (the frame it is told in turns about the camera).
  Instead the board is its own ruler: two pictures of it, the ground's motion by it from the background (`real_speed.py`, its docstring), and the fit's
  metres beside it; only where the two agree within a third. The ends of the board have to be seen in half of the stretch's pictures: added when
  par_barrel2 (0.64 m/s), ele_ledge_man (0.56 m/s in a manual) and some others turned out to be read without them. It takes out slow readings and quick
  ones; it changes no verdict of ours.
- Speeds of the Tokyo bursts: they are photographs, ten a second by the times in them; `research/track/burst_clock.json` already had how far the rider's middle
  came from each to the next. Taken for the pieces that are seen from the side all along. It is the only quick street skating (4.7 to 5.8 m/s) that can be
  read from the side here. It brings speed.on_rail (5.1 and 5.6 m/s) to where ours lies inside (5.06); without it ours is outside.
- Heights over the coping: not a board's length at the top but the man's (shin and trunk of the 2D pose, as `heights.py` did on the games), the camera's motion
  from the background (`real_air.py`). What counts is said in `real_more.of_airs`. The first reading (`airs_first_reading.json`) had the pictures of leaving and coming back
  up to 20 off (read from every ninth to twelfth picture): all were read again from every fourth. That a height and its time have to agree with a fall at 9.81 within a third, else
  neither counts, was added when A3 (0.16 m, seen foreshortened from the deck) showed that a wrong height and a slowed film look the same; with all airs known. It takes out two times
  that would have been longer than ours (1.37 and 1.65 s: A1, A5): it is the harder choice for us. Eleven of 17 are left out (`real_more.py` prints why).
- The man in the picture: rows of head and feet by eye from pictures with a line at every tenth of the height (`pictures.csv`), not a pose model: fisheye
  pictures with a cut head break it. A stretch in which the head is out of the picture in half of the pictures or more is not read (it would be larger than the ones that are).
- Camera's distance: the angle that he fills, where the lens was measured (Paris only): `real_more.of_lens`.
- pace: bursts of photographs with gaps are not uncut: left out. A gap or stairs jumped is no obstacle (as in pace.py); a flat trick is not either.
- bail.loss_to_upright_on_board: runs on his feet are no falls: left out. A fall whose film ends before he stands is left out with how long it was at least: five
  of fifteen; so the range's upper end is too short, if anything.
