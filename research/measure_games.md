# Skate games measured frame by frame

Written 2026-11-25. This measures how the Tony Hawk remakes move, picture by picture, so we know what to match and
what to beat. Every number comes from a script in `tools/measure/`, or from frames read by eye and listed in the CSV
files there (`events.csv`, `messages.csv`, `jumps.csv`, `obstructions.csv`). Machine-readable version:
`research/measure_games.json` (`targets`: name -> mean, min, max, n, unit, source frames). Pictures of the main claims:
`research/measure_games_evidence_1.jpg` to `_5.jpg` (rows E01 to E30); `_6.jpg` and `_7.jpg` show the skater at full resolution.

## 1. How to read and check this

**Films.** A34, B34, C34 = `refs/clips/games/thps34-pc-a/b/c.mp4` (Tony Hawk's Pro Skater 3+4, 2560x1440).
A12, B12 = `thps12-pc-a/b.mp4` (Tony Hawk's Pro Skater 1+2, 1920x1080). All run at 59.94 pictures per second, so one
frame is 16.7 ms. SK3 = Skate 3 (30 per second, 640x360), T2 = THPS2 on PlayStation, XL = Skater XL clip.

**Frame number.** Frame N is the Nth picture ffmpeg shows, counting from 0:
`ffmpeg -i CLIP -vf "select=eq(n\,N)" -frames:v 1 out.png`. Exact picture times are in
`research/measure_games_inputs/frames/<clip>/pts.csv`. A half frame (708.5) means "between two pictures"; 3121->3122
means "what changes between these two pictures". The full picture dumps were deleted to save disk space;
`tools/measure/extract_frames.py` makes them again.

**Reading error.** Plus or minus 1 frame by eye, 2 for vert airs and bails (read on every second or third picture).
Some pictures repeat the one before (A34 3.6 %, B34 3.3 %, C34 2.8 %, A12 0.6 %, B12 3.9 % of the moving pictures), which
can add a frame. Every landing said to change in ONE frame was checked for that (`landing_repeats.py`). The check took out
the landings O3 and V10 and four other jumps I had counted first (A34 4320->4321, A34 1361->1362, B34 3118->3119, and the
pull onto the rail in GR5).

**Metres.** There is no ruler in the picture. The yardstick is the skater: 1.80 m from sole to head top, as asked. His
longer shin (0.43 m) and neck-to-hip line (0.69 m), read on pictures where he stands straight, give his distance in every
picture. The camera's path comes from a camera solve (`sfm.py`), scaled so that his feet are 0.11 m above the ground plane
fitted to solved points near them. The field of view solved to 54.0 degrees vertical, 84.3 horizontal in both remakes and
was then held fixed. **All metres and m/s carry about 6 to 8 % from this and scale with the 1.80 m.** One independent check:
counting ground seams on B34 5027-5032 gave 16.2 m/s against 17.3 m/s from the solve, 7 % apart.

**How far to trust each group.** Times: good (1 to 2 frames). Picture sizes: good. Ollie height and gravity: good (four
THPS 3+4 heights agree within 6 %). Speeds and camera distances: fair. Vert heights: fair (four direct, the rest from air
time). Foot slide of the push, lean and sound: indicative only.

## 2. The numbers side by side

Mean (minimum to maximum), n = samples. Made by `tools/measure/headline.py` from the JSON.

<!-- BEGIN headline -->
| | THPS 3+4 | THPS 1+2 |
|---|---|---|
| **Flat ollie** | | |
| first upward motion to wheels off, s | 0.062 (0.042 to 0.083), n=5 | 0.037 (0.033 to 0.042), n=2 |
| wheels off to touchdown, s | 0.61 (0.58 to 0.63), n=5 | 0.62 (0.61 to 0.63), n=2 |
| first upward motion to touchdown, s | 0.67 (0.64 to 0.70), n=5 | 0.65 (0.64 to 0.67), n=2 |
| wheels off to board level under both feet, s | 0.29 (0.27 to 0.32), n=5 | 0.32 (0.30 to 0.34), n=2 |
| board height at apex, m | 2.51 (2.45 to 2.60), n=4 | 2.39, n=1 |
| board height at apex, skater heights | 1.40 (1.36 to 1.45), n=4 | 1.33, n=1 |
| gravity in a flat ollie, m/s2 | 48 (47 to 48), n=4 | 45, n=1 |
| hip drop before the pop, m | 0.11 (0.00 to 0.33), n=5 | 0.17 (0.06 to 0.27), n=2 |
| legs bend to legs straight, s | 0.11 (0.07 to 0.17), n=5 | 0.07 (0.07 to 0.08), n=2 |
| **Flip tricks** | | |
| wheels off to touchdown, flat flips only, s | 0.66 (0.56 to 0.72), n=9 | 0.70 (0.61 to 0.81), n=5 |
| wheels off to touchdown, all flips incl. gaps, s | 0.66 (0.56 to 0.72), n=9 | 0.88 (0.61 to 1.40), n=7 |
| board starts to turn after wheels off, s | 0.04 (0.02 to 0.10), n=9 | 0.05 (0.02 to 0.10), n=7 |
| board turning, flat flips only, s | 0.29 (0.20 to 0.37), n=8 | 0.35 (0.27 to 0.40), n=5 |
| board turning, all flips, s | 0.28 (0.20 to 0.37), n=9 | 0.37 (0.27 to 0.58), n=7 |
| feet back on board, share of air time | 0.52 (0.33 to 0.73), n=9 | 0.53 (0.29 to 0.70), n=7 |
| feet back on to touchdown, s | 0.31 (0.15 to 0.46), n=11 | 0.45 (0.18 to 1.00), n=7 |
| **Vert** | | |
| coping to wheels on ramp, s | 1.52 (0.94 to 1.95), n=10 | 1.51 (1.33 to 1.74), n=6 |
| coping going up to coping coming down, s | 1.40 (0.86 to 1.85), n=8 | - |
| coping coming down to wheels on the ramp, s | 0.077 (0.058 to 0.100), n=8 | - |
| height over coping, measured, m | 7.7 (6.0 to 8.7), n=3 | 6.9, n=1 |
| height over coping, from air time, m | 7.7 (2.7 to 12.6), n=9 | 7.6 (5.8 to 10.2), n=6 |
| gravity in a vert air, m/s2 | 29 (28 to 32), n=3 | 30, n=1 |
| **Landing** | | |
| flat: touchdown to lowest crouch, s | 0.071 (0.050 to 0.092), n=16 | 0.072 (0.058 to 0.092), n=9 |
| flat: lowest to rolling stance, s | 0.21 (0.13 to 0.31), n=7 | 0.21 (0.18 to 0.30), n=7 |
| flat: touchdown to rolling stance, s | 0.29 (0.19 to 0.40), n=7 | 0.29 (0.23 to 0.38), n=7 |
| flat: hip height just before touchdown, share of upright | 0.69 (0.50 to 0.85), n=16 | 0.77 (0.60 to 0.91), n=11 |
| flat: lowest hip height, share of upright | 0.47 (0.27 to 0.68), n=16 | 0.54 (0.37 to 0.70), n=10 |
| vert: touchdown to lowest crouch, s | 0.12 (0.05 to 0.18), n=7 | 0.13 (0.08 to 0.22), n=6 |
| vert: lowest to rolling stance, s | 0.23, n=1 | 0.24 (0.17 to 0.37), n=4 |
| landings in which the pose is replaced in one frame, share | 0.26, n=27 | 0.17, n=18 |
| landings with a fast first frame, share | 0.74, n=27 | 0.67, n=18 |
| body axis turned in one frame on slopes (worst cases), deg | 55 (37 to 79), n=3 | - |
| **Grinds** | | |
| contact to settled pose, s | 0.31 (0.19 to 0.34), n=6 | 0.31 (0.23 to 0.43), n=6 |
| contact to lowest crouch, s | 0.102 (0.075 to 0.142), n=5 | 0.125 (0.108 to 0.142), n=4 |
| contact to name on screen, s | 0.26 (0.24 to 0.28), n=6 | 0.27 (0.26 to 0.28), n=6 |
| pull onto the rail, board lengths | 0.21 (0.06 to 0.46), n=5 | 0.78 (0.36 to 1.37), n=4 |
| speed on rail, m/s | 17.2 (16.6 to 17.8), n=2 | 18.0 (16.6 to 19.4), n=2 |
| **Manual** | | |
| touchdown to settled balance, s | 0.30 (0.26 to 0.35), n=6 | 0.31 (0.31 to 0.32), n=2 |
| meter to name, s | 0.24 (0.23 to 0.24), n=2 | 0.24 (0.23 to 0.25), n=2 |
| ollie out: meter off to wheels off, s | 0.056 (0.017 to 0.083), n=3 | - |
| speed in manual, m/s | 16.2, n=1 | - |
| **Push (with both feet on the board he also gains speed)** | | |
| foot off to foot on, s | 0.37 (0.31 to 0.40), n=3 | - |
| share of the way the pushing foot slides | 0.71 (0.58 to 0.85), n=2 | - |
| **Speed and turning** | | |
| cruise speed, m/s | 17.7 (14.6 to 19.3), n=8 | 13.5 (10.4 to 15.2), n=4 |
| start of run, m/s2 | 31, n=1 | - |
| camera yaw rate in a hard carve, deg/s | 86 (69 to 121), n=6 | 76 (65 to 88), n=3 |
| heading rate in a hard carve, deg/s | 128 (101 to 180), n=5 | 138 (103 to 179), n=3 |
| lean change in a carve, deg | 10 (4 to 17), n=6 | 8 (6 to 10), n=2 |
| **Camera** | | |
| distance behind at cruise, m | 4.38 (4.22 to 4.44), n=8 | 4.07 (3.94 to 4.29), n=4 |
| height above ground at cruise, m | 1.97 (1.88 to 2.09), n=8 | 1.88 (1.84 to 1.93), n=4 |
| pitch at cruise, deg | -9.0 (-10.7 to -8.2), n=8 | -9.2 (-9.8 to -8.5), n=4 |
| horizon row, share of height from the top | 0.34 (0.31 to 0.36), n=8 | 0.34 (0.33 to 0.35), n=4 |
| head row, share of height from the top | 0.49 (0.47 to 0.50), n=8 | 0.44 (0.37 to 0.49), n=4 |
| feet row, share of height from the top | 0.77 (0.76 to 0.78), n=8 | 0.78 (0.77 to 0.78), n=4 |
| sideways offset, share of width | 0.003 (-0.032 to 0.023), n=8 | 0.008 (-0.010 to 0.017), n=4 |
| yaw catch-up time constant at cruise, s | 0.28 (0.19 to 0.33), n=7 | 0.29 (0.23 to 0.36), n=3 |
| largest angle between travel and camera (95th percentile in a window), deg | 25 (6 to 32), n=7 | 20 (1 to 34), n=4 |
| ollie: camera above the ground at the top, m | 4.23 (4.13 to 4.45), n=4 | 4.01, n=1 |
| ollie: camera above his feet at the top, m | 1.62 (1.55 to 1.72), n=4 | 1.57, n=1 |
| ollie: camera above the ground at touchdown, m | 2.83 (2.75 to 2.93), n=4 | 2.75, n=1 |
| ollie: camera above the ground 20 frames after touchdown, m | 2.34 (2.34 to 2.35), n=2 | 2.43, n=1 |
| ollie: pitch at touchdown, deg | -20 (-21 to -19), n=4 | -19, n=1 |
| vert: frames after the coping until it looks 45 deg down | 24 (22 to 26), n=3 | 24, n=1 |
| vert: steepest look down, deg | -82 (-86 to -75), n=3 | -67, n=1 |
| vert: largest horizon tilt, deg | 54 (41 to 61), n=3 | 33, n=1 |
| vert: fastest pitch change (swing at re-entry), deg/s | 307 (276 to 351), n=3 | 152, n=1 |
| camera jumps (view somewhere else in the next picture), per minute, at least | 2.1, n=15 | 0.0, n=0 |
| skater height, rolling tuck, share of frame | 0.278 (0.270 to 0.290), n=6 | 0.291 (0.272 to 0.314), n=5 |
| skater height, rolling upright, share of frame | 0.388 (0.377 to 0.400), n=2 | 0.398 (0.385 to 0.410), n=2 |
| skater height, street air, share of frame | 0.252 (0.232 to 0.294), n=14 | 0.248 (0.233 to 0.275), n=9 |
| skater height, vert air, share of frame | 0.341 (0.172 to 0.491), n=10 | 0.330 (0.295 to 0.367), n=6 |
| skater height, grind, share of frame | 0.358 (0.343 to 0.368), n=6 | 0.359 (0.342 to 0.383), n=6 |
| skater height, manual, share of frame | 0.359 (0.352 to 0.375), n=7 | 0.350 (0.338 to 0.365), n=3 |
| **Bails** | | |
| loss to upright on board, s | 1.31 (1.31 to 1.31), n=3 | 1.26 (1.26 to 1.26), n=2 |
| loss to clean rolling, s | 1.61 (1.61 to 1.61), n=3 | 1.56 (1.56 to 1.56), n=2 |
| **Pace** | | |
| named tricks per 10 s of play | 4.17 (3.73 to 5.00), n=176 | 3.93 (2.92 to 5.17), n=97 |
| seconds between obstacles | 4.80 (4.00 to 5.47), n=88 | 4.94 (4.08 to 5.95), n=50 |
| bails inside named combos, per minute of play | 0.57, n=4 | 1.70, n=7 |
| **Screen** | | |
| landed score on screen, s | 3.06 (2.32 to 4.39), n=31 | 2.85 (2.29 to 4.42), n=14 |
| touchdown to landed score, s | 0.335 (0.309 to 0.359), n=5 | - |
| goal banner on screen, s | 2.34 (2.34 to 2.34), n=3 | - |
| notice at the right on screen, s | 4.84 (4.84 to 4.84), n=2 | - |
| pickup text over the skater, s | 2.94 (2.90 to 2.97), n=3 | 2.87, n=1 |
| level-up card on screen, s | - | 2.00, n=1 |
| always-on HUD, % of the frame (boxes) | 4.4, n=3 | 2.6, n=3 |
| **Derived by arithmetic from the rows above (stats.py, derived())** | | |
| fall speed at a flat touchdown, m/s | 15.5, n=1 | 14.7, n=1 |
| fall in one frame at a flat touchdown, m | 0.26, n=1 | 0.25, n=1 |
| ollie gravity in g | 4.9, n=1 | 4.6, n=1 |
| cruise speed, km/h | 64, n=1 | 49, n=1 |
| lean a balanced rider needs, earth gravity, from the camera's yaw rate, deg | 70, n=1 | 61, n=1 |
| the same from the heading rate, deg | 76, n=1 | 73, n=1 |
| lean under the game's own gravity, from the camera's yaw rate, deg | 29, n=1 | 22, n=1 |
| the same from the heading rate, deg | 40, n=1 | 36, n=1 |
| turn radius from the camera's yaw rate, m | 11.9, n=1 | 10.2, n=1 |
| turn radius from the heading rate, m | 8.0, n=1 | 5.6, n=1 |
| camera has 63 % of a turn after, frames | 17, n=1 | 17, n=1 |
| camera has 90 % of a turn after, frames | 39, n=1 | 40, n=1 |
| time constant of the camera's height after an ollie, s | 0.40 (0.36 to 0.42), n=3 | - |
| landing compression, share of upright hip height | 0.22, n=1 | 0.22, n=1 |
| vert gravity / ollie gravity | 0.61, n=1 | - |
<!-- END headline -->

## 3. What each topic showed

### 3.1 Flat ollie (O1 to O5, P1, P2; table A1)

- **Hardly any wind-up.** First upward motion to wheels off: 0.062 s in THPS 3+4 (2.5 to 5 frames), 0.037 s in THPS 1+2 (2 and
  2.5 frames). A crouch before it (hips down by 0.08 m or more) shows in 2 of 5 THPS 3+4 ollies (O1: 0.33 m, 0.38 s, 681-704;
  O5: 0.17 m, 0.20 s, 6584-6596) and in 1 of 2 in THPS 1+2 (P1: 0.27 m, 0.27 s, 3944-3960). In O2, O3, O4 and P2 the hips
  drop 0 to 0.06 m. My guess is that the jump button was only tapped there; the button cannot be seen. The legs go from bent
  to straight in 0.11 s (THPS 1+2 0.075 s).
- Wheels off to touchdown 0.61 s; 0.67 s from the first motion. The board is level under both feet 0.29 s after the wheels leave.
- The board's height at the top is 2.51 m, 1.40 skater heights (O2 2.48, O3 2.60, O4 2.45, O5 2.53 m; P1 2.39 m). Gravity is
  48 m/s2, 4.9 times earth's. O1 and P2 have no height (no usable ground in the solve).
- Derived: from that height and gravity he comes down at about 15.5 m/s, 0.26 m per frame. Part of the hard landings is this
  physics, not bad animation.
- The board stands nose-up by 70 to 80 degrees (by eye) for 7 to 8 pictures: B34 6852-6858 (E09), C34 7208-7214 (E18),
  A12 3965-3972, B12 3396-3403.

### 3.2 Flip tricks (F1 to F12, G1 to G3, P3 to P6; table A2)

- Flat flips: 0.66 s in the air (0.56 to 0.72, n = 9); THPS 1+2 0.70 s (0.61 to 0.81, n = 5). Gaps run longer (P4 1.26, P5 1.40 s).
- The board starts to turn 0.04 s after the wheels leave (THPS 1+2 0.05). Turning time, THPS 3+4: Impossible 0.35 to 0.37 s (F1,
  F6, F10), kick-, heel- and hardflip 0.22 to 0.28 (F3, F4, F9, F11, F12), shove-it 0.20 (F5). THPS 1+2: Impossible 0.35 to 0.40
  (G1 to G3; P5 0.27), kickflip 0.38 (P6), heelflip 0.27 (P3), double Impossible 0.58 (P4).
- The feet are back on the board at 52 % of the air time (33 to 73 %); THPS 1+2 53 % (29 to 70 %).
- From there to touchdown he stands on a level board for 0.31 s (0.15 to 0.46, 9 to 27 frames); THPS 1+2 0.45 s (0.18 to 1.00).

### 3.3 Vert and quarter-pipe airs (V1 to V10, W1 to W6; table A3)

- Coping to wheels on the ramp 1.52 s (0.94 to 1.95, n = 10); THPS 1+2 1.51 s (n = 6). Coping up to coping down 1.40 s (n = 8). The
  wheels touch 3.5 to 6 frames (0.077 s) after the board passes the coping.
- Height over the coping, measured directly: V3 6.0 m, V7 8.7 m, V8 8.2 m, W1 6.9 m. Fitting height = k T^2 to these four gives
  k = 3.68 (3.45 to 3.91), so gravity in a vert air is about 29 m/s2, 61 % of the ollie's. From air time alone the other airs
  range from 2.7 m (V9, a low, slow air) to 12.6 m (V5, The 900), about 15 % error.
- **How re-entry looks.** Just before the wheels touch, the hips are at 0.43 to 0.88 of the upright height (often not a
  straight leg; the steep camera shortens these). Then the pose goes to a deep crouch in one to three frames: C34 6964->6965 (E06), A12 793->794 (E07),
  A12 2282->2284. A revert turns the view about 25 to 30 degrees in one frame (V6, B34 8512->8513) and about 40 degrees
  over 8512-8516 (both by eye). In V5 the arms-out pose is held from 8334 to 8346 and hardly changes until 8352 (E12).

### 3.4 Landings (table A4)

- Flat: touchdown to lowest crouch 0.071 s (3 to 5.5 frames, n = 16), lowest to rolling stance 0.21 s (n = 7). THPS 1+2: 0.072
  and 0.21 s. So a flat landing is over in 0.29 s (0.19 to 0.40), and bigger drops do not take longer: F8 off a high log 0.23 s, P4 over a roll-in
  gap 0.23 s, L1 from about 1 m 0.28 s, P5 over a gap 0.38 s.
- Vert: touchdown to lowest 0.12 s (n = 7), THPS 1+2 0.13 s (n = 6). Lowest to rolling stance 0.23 s (n = 1) and 0.24 s (n = 4).
- Depth: the lowest hip height is 47 % of the upright rolling hip height on flat (27 to 68 %, n = 16), THPS 1+2 54 %; on vert 45 %
  and 47 %. Just before touchdown it is 69 % and 77 %. So the landing takes out 22 % of the upright hip height in both games.
- **The pose is replaced in one frame** in 7 of 27 THPS 3+4 landings (26 %) and 3 of 18 in THPS 1+2 (17 %). Rule (`bodystats.py`):
  the largest one-frame change of shoulders, elbows, hips and knees relative to the feet near touchdown is 7 % of body height
  or more and 2.4 times both frames next to it, with no repeated picture before it. THPS 3+4: C34 6964->6965 (V8, 18 %),
  A34 4013->4014 (V9, 15 %), B34 5175->5176 (F3, 13 %), B34 5470->5471 (F5, 12 %; the arm jumps overhead, E04), A34 2630->2631
  (F9, 11 %, E05), B34 6636->6637 (O5, 8 %), A34 825->826 (MA1, 14 %). THPS 1+2: A12 793->794 (W1, 17 %), A12 8208->8209
  (P3, 12 %), A12 4551->4552 (W3, 11 %). In 74 % (67 %) the first frame at least is a fast step (over 5 % of body height and 3.5
  times the usual step). The largest single step of all is A12 2282->2283 (W2, 28 %), spread over two frames.
- **On slopes it is worse: the whole body turns in one frame, with the camera.** The worst cases found (`bodysnap.py`, the ankles-to-
  neck line between two successive pictures, 6 degrees error; the usual step is 1 to 2 degrees): C34 6108->6109, off a rail onto
  the pool wall, 79 degrees (E19); C34 5525->5526, onto a sloped deck, 48 degrees (E21); C34 1013->1014, kickflip onto the
  slide, 37 degrees (E22).
- B12 4858-4862 (MA4, E08): crouched in the air, upright two frames after touchdown. Nothing absorbs it.
- **Foot slides on landing: none seen.** On seven landings at the film's own resolution (F1, O2, F10, F11, G1, P1, MA4; `feet_strip.py`,
  sheets `feet_1.jpg`, `feet_2.jpg`) the feet keep their place on the deck. The camera is behind the board, so a slide along it would be
  hard to see, and I did not measure slides against the ground. The sliding foot I can show is the pushing foot (3.7).

### 3.5 Grinds and slides (GR1 to GR7, GH1 to GH6; table A5)

- Board touches the rail to settled pose: 0.31 s (THPS 3+4 0.19 to 0.34, n = 6; THPS 1+2 0.23 to 0.43, n = 6). Lowest crouch after
  0.10 and 0.13 s. The trick's name appears 0.26 to 0.27 s after contact (14.5 to 16.5 frames, n = 12).
- **Pulled in?** Yes, clearly in THPS 1+2 and sometimes in THPS 3+4. Distance of the board from its place on the rail that
  disappears in 1 to 3 frames: THPS 3+4 0.21 board lengths (0.06 to 0.46, n = 5), THPS 1+2 0.78 (0.36 to 1.37, n = 4; a board is
  0.80 m). One frame of natural motion is up to 0.3 board, so only the larger ones are visible pulls: GH3 B12 401-404 (1.37
  boards in 3 frames, E01), GH2 A12 7875->7876 (0.78), GH1 A12 233->234 (0.59), GR4 B34 3121->3122 (0.46 and the whole pose
  replaced, the head moves 107 px, E02).
- GR3 B34 2910-2914: body and board turn about 90 degrees in 4 frames (E03). GH6 A12 2840->2841: the body turns about 70
  degrees in one frame (both by eye). Lip and fence-rail snaps: A34 6320->6321 onto the bowl coping (30 degrees; 6320
  repeats 6319, so two frames of game time, E23); A34 2415->2416 (view lifted onto the fence rail), the body turns 60 degrees at 2416->2417.
- **Exits.** Out by flip: the flip starts 1 to 1.5 frames after the board leaves (F6, F9, G2, G3). Off the end: GH3 lands after a
  drop of about 1 m (L1, 473.5); from the School handrail the board turns back straight in 9 frames (8049-8058) and
  lands 3.5 frames later (L2). No pose pop in L1 and L2.
- **Speed on the rail:** 16.6 (GR5), 17.8 (GR7), 19.4 (GH1), 16.6 m/s (GH3), about what he rolled at beside them
  (GR5: 18.0 before; GR7: 15.0 after; GH3: 16.2 after). Error 8 % and 0.5 m/s. GH2 could not be measured.

### 3.6 Manuals (table A6)

- Entry from a landing: touchdown to settled balance 0.30 s (0.26 to 0.35, n = 6); THPS 1+2 0.31 s (n = 2). The balance meter
  appears 0.5 frame (MA4) and 2 frames (MA1) after touchdown. The name follows 0.24 s after the meter (14 to 15 frames, n = 4).
- Exit by ollie or flip: the meter goes 1 to 5 frames (0.02 to 0.08 s) before the wheels leave (C34 616, B34 6148, A34 853; n = 3).
  At B34 6148 and A34 853 the score stops counting in the same picture. At B34 5404 the meter goes and the rail meter is there 6
  frames later. A manual carried up a ramp ends before the board leaves it: 8 to 9 frames before the coping in B34 8777,
  about 6 frames in A12 2505.
- Speed in a manual: 16.2 m/s (B34 5180-5216), the same as rolling. n = 1.

### 3.7 Speeds, starting and pushing (tables A7, A8)

- Method: the solved camera path plus his distance (section 1) give his feet in metres for every picture; the speed is the slope of that path
  over the window. Error 6 to 8 % (scale), which also scales with the 1.80 m.
- Cruise: 17.7 m/s in THPS 3+4 (64 km/h; 14.6 to 19.3, n = 8 windows), 13.5 m/s in THPS 1+2 (A12 only, n = 4: 10.4 upright at 3590-3674, 13.8
  at 7690-7780, 14.8 at 8820-8900, 15.2 at 600-690). Rejected because the plane was wrong (the speed swings more than 60 % inside the
  window): B12 332-394, 696-776, 5820-5900, C34 7186-7202.
- A start: 0.5 m/s at B34 496, 17.3 m/s at about 538, 19.0 at the peak (530), with one push: 2.3 to 15.6 m/s in 0.43 s (500-526), 31 m/s2.
- Pushes seen: B34 about 40-61, 96-116, 322-343, 363.5-387.5, 510.5-529, 603-627; A34 about 5537-5563. Foot off to foot on
  0.37 s (0.31 to 0.40, n = 3: the last three in B34). PU7 (603-627) is at about 20 m/s, on a bridge.
- **The pushing foot slides.** In PU6 (B34 508-516, E10) the foot on the ground covers 58 % of the board's travel; in PU7 (B34
  604-614, curved bridge, weak) 85 %. A planted foot would be 0 %.
- He also gains speed with both feet on the board and no push: 10.6 to 19.8 m/s between A34 1106 and 1154 (E11; a slight slope
  cannot be ruled out).

### 3.8 Turning (table A7)

- In a carve at cruise the camera turns 86 deg/s (69 to 121, n = 6); THPS 1+2 76 (65 to 88, n = 3). The heading turns 128 deg/s
  (101 to 180, n = 5); THPS 1+2 138 (103 to 179, n = 3). The maximum heading rate is in B34 5688-5730. The pool carve B34 1440-1530 has a
  camera rate of 157 deg/s (90th percentile). At low speed he turns faster: C34 1230-1340 camera 179, heading 245 deg/s at 4.6 m/s
  median; A12 8250-8340 camera 123, heading 166 at 13.5 m/s.
- **The body hardly leans:** the feet-to-neck line changes by 10 degrees (4 to 17, n = 6; THPS 1+2 8, n = 2) between straight and
  turning. At 17.7 m/s and 86 deg/s a balanced rider leans 70 degrees under earth gravity, 29 degrees under the game's own
  48 m/s2 (76 and 40 degrees from the heading rate). The turn radius is 8 to 12 m. E13 (B34 5694-5724) shows it; the lean there is by eye.

### 3.9 Camera (table A7; `camera_air.py`)

- At cruise: 4.38 m behind (4.22 to 4.44), 1.97 m above the ground, looking 9 degrees down. The horizon is at 0.34 of the frame
  height from the top, his head at 0.49, his feet at 0.77, so the horizon is above his head. Sideways offset nothing (within
  3 % of the width). THPS 1+2: 4.07 m, 1.88 m, 9 degrees.
- Skater height as a share of the frame height: rolling tuck 28 % (THPS 1+2 29 %), upright 39 % (40 %), street air 25 % (25 %), vert
  air 34 % (33 %; 17 to 49 %), grind 36 % (36 %), manual 36 % (35 %). Skate 3 about 53 %, plus or minus 5 points.
- Distance grows with speed: 3.4 m standing still, 3.8 at 5 m/s, 4.2 at 14, 4.35 to 4.45 at 17 to 19.
- **Catching up after a turn.** The camera's yaw lags like a first-order follow with a time constant of 0.28 s (0.19 to 0.33, n = 7);
  THPS 1+2 0.29 (0.23 to 0.36, n = 3); slower when slow (0.41, n = 2). So it is 63 % there after 17 frames and 90 % after 39 frames. The
  angle between travel and camera reaches 25 degrees (95th percentile in a window, 6 to 32).
- In an ollie it rises with him: 4.2 m above the ground and 1.6 m above his feet at the top, looking 13 degrees down; at
  touchdown still 2.8 m up and 20 degrees down. Then 2.55 m after 10 frames, 2.34 after 20, 2.19 after 30, which is a height
  time constant of about 0.40 s (0.36 to 0.42). The distance behind stays 4.4 m.
- On vert it swings from level to 75 to 86 degrees straight down (THPS 1+2 67), 45 degrees down 24 frames after the board passes the
  coping. The horizon tilts to 41 to 61 degrees (V3 2285, V7 5303, V8 6900; THPS 1+2 33). At re-entry it swings back at 280 to 350 deg/s.
- **Cuts in play:** none, except four times the level moves the player through a dark doorway and the picture is replaced (C34
  875->876, 1793->1794, 4317->4318, B34 2858->2859, E28).
- **Camera jumps** (the view is somewhere else in the next picture): at least 15 in 7.0 minutes of THPS 3+4 play, 2.1 per
  minute (`camera_jumps.py` lists 111 candidates, each looked at; it misses jumps inside fast swings). In 4.1 minutes of THPS 1+2 I found
  none, only flashes, pulls onto rails and geometry passing in front. List below. Some of these happen together with the body
  turns of 3.4 and 3.5.

<!-- BEGIN jumps -->
| clip | between frames | kind | what |
|---|---|---|---|
| A34 | 1036 -> 1037 | effect pop | the white burst clears in one picture |
| A34 | 2087 -> 2088 | bail start | falls off a lip grind |
| A34 | 2415 -> 2416 | camera jump | onto the fence rail above the bowl: skater and camera lifted in one picture |
| A34 | 6320 -> 6321 | camera jump | onto the bowl coping: board below the coping, then standing on it, camera lifted (6320 repeats 6319, so two frames of game time) |
| A34 | 7797 -> 7800 | camera jump | close in one picture (7798), inside a wooden beam for one picture (7799), out at 7800 |
| B34 | 1729 -> 1730 | camera jump | out of a pillar it was inside (black 1727-1729) |
| B34 | 2207 -> 2208 | camera jump | about twice as close, past a ledge |
| B34 | 2858 -> 2859 | doorway | Waterpark |
| B34 | 6069 -> 6070 | effect pop | white smoke over the whole picture is gone in one picture |
| B34 | 7788 -> 7792 | camera jump | to his back for three pictures (7789-7791) and out again (7792), then he is hidden behind the edge of a ramp |
| B34 | 8011 -> 8012 | camera jump | to his back, close-up until 8023 |
| B34 | 8023 -> 8027 | camera jump | inside a wooden floor for one picture (8024), then a dark roof edge flickers (8025 on, 8026 off, 8027 on) |
| B34 | 8512 -> 8513 | camera jump | revert: the view turns strongly in one picture |
| C34 | 875 -> 876 | doorway | Waterpark |
| C34 | 1013 -> 1014 | camera jump | landing on the slide, body turned 37 degrees in the same picture |
| C34 | 1793 -> 1794 | doorway | Waterpark |
| C34 | 1935 -> 1936 | bail start | kickflip lands wrong on the slide |
| C34 | 2550 -> 2551 | bail start | hardflip lands wrong on the slide |
| C34 | 4317 -> 4318 | doorway | Waterpark |
| C34 | 4559 -> 4560 | camera jump | about twice as close, past a pillar |
| C34 | 5525 -> 5526 | camera jump | landing on a sloped deck beside the pool, body turned 48 degrees in the same picture |
| C34 | 6108 -> 6109 | camera jump | off the pool-edge rail onto the pool wall, body turned 79 degrees in the same picture |
| C34 | 6449 -> 6450 | bail start | at the pool edge beside a pillar, body turned 72 degrees in the same picture |
| C34 | 7147 -> 7148 | camera jump | past the pillar that hid half of him |
| C34 | 8764 -> 8765 | camera jump | through the pool rail; at 8767 the camera is in a dark wall on the right |
<!-- END jumps -->

- **Where he cannot be read.** Read by eye on strips, so a list of examples, not a count. hidden = body not readable, partly =
  part of the body covered, washed = outline still there through a flash or smoke, close = camera so close that the legs are out of the picture.

<!-- BEGIN obstructions -->
| clip | frames | kind | what |
|---|---|---|---|
| A34 | 1026-1032 | hidden | white burst (snowman), only the head shows; washed out 1018-1024 and 1034-1036, clear at 1038 |
| A34 | 1249-1252 | hidden | cyan pickup burst; partly 1248, 1253, 1254 |
| A34 | 1365-1368 | hidden | cyan pickup burst; partly 1364, 1369, 1370 |
| A34 | 144-156 | washed | gold goal flash |
| A34 | 5511-5536 | close | standing still in the bowl, legs out of the picture |
| B34 | 1726-1729 | hidden | pillar between camera and skater, black picture 1727-1729, camera past it at 1730 |
| B34 | 2205-2207 | partly | ledge covers the legs, camera jumps in at 2208 |
| B34 | 2110-2140 | partly | low wall covers the legs |
| B34 | 6061-6069 | washed | white smoke over the whole picture, gone in one frame at 6070 |
| B34 | 7789-7791 | close | camera jumps to his back for three pictures (7788->7789) and out again (7791->7792) |
| B34 | 7792-7798 | hidden | edge of a ramp, only the cap shows; partly 7786-7788 and 7800-7804 |
| B34 | 8012-8023 | close | camera jumps to his back (8011->8012) |
| B34 | 8024-8024 | hidden | camera inside a wooden floor for one picture (8023->8024->8025) |
| C34 | 463-466 | partly | cyan pickup burst |
| C34 | 958-962 | partly | cyan pickup burst |
| C34 | 1401-1403 | hidden | cyan pickup burst; partly 1399, 1400, 1404 |
| C34 | 1559-1563 | hidden | edge of a ledge, at most the head shows |
| C34 | 1878-1881 | partly | cyan pickup burst |
| C34 | 3006-3009 | partly | cyan pickup burst |
| C34 | 3105-3108 | partly | cyan pickup burst |
| C34 | 3310-3313 | hidden | cyan pickup burst; partly 3309, 3314, 3315 |
| C34 | 3838-3847 | partly | paint splash |
| C34 | 3956-3957 | hidden | cyan pickup burst; partly 3958-3961 |
| C34 | 4406-4409 | partly | cyan pickup burst |
| C34 | 4560-4564 | close | camera jumps in (4559->4560) |
| C34 | 7144-7147 | partly | pillar covers half of him, camera jumps past it (7147->7148) |
| A12 | 0-18 | close | start of the film, his back fills the picture |
| A12 | 80-92 | partly | crate debris |
| A12 | 2057-2062 | partly | cyan pickup burst |
| A12 | 2074-2088 | hidden | gold goal flash and falling beams; partly 2071 and 2089-2095 |
| A12 | 2098-2098 | hidden | planks |
| A12 | 5218-5224 | hidden | box debris and dust; partly 5214-5216 (then he bails) |
| A12 | 8096-8104 | washed | gold level-up flash |
| B12 | 952-960 | washed | gold flash |
| B12 | 2007-2019 | partly | glass shards |
| B12 | 3768-3788 | partly | glass shards |
| B12 | 6104-6116 | partly | glass shards and a pipe in front |
<!-- END obstructions -->

### 3.10 Bails (table A6)

- Loss of control to the skater standing upright on the board: 1.31 s in THPS 3+4 (n = 3, equal within a frame), 1.26 s in THPS 1+2
  (n = 2). To clean rolling, effect gone: 1.61 s and 1.56 s. It is a fixed timer.
- Look: the pose and the view change in one picture when it starts (A34 2087->2088, C34 1935->1936, 2550->2551, 6449->6450; at 6449 the body
  axis turns 72 degrees, E20). The body goes limp and slides or tumbles; the board is beside him at A34 2100, not seen at 2130-2160,
  under him again at 2168. A picture-tearing effect covers the body from about 0.8 s (A34 2137, C34 2599, C34 5143, B12 5318, A12 2623),
  and after 1.3 s he simply stands on the board. There is no getting up (E14). The red text of the lost score stays over him
  (A34 2110-2168).

### 3.11 Pace (`pace.py`; tricks counted in `pace.csv`)

- 4.17 named tricks per 10 s in THPS 3+4 (3.73 to 5.00 by film; 176 tricks in 422 s of play), 3.93 in THPS 1+2 (2.92 to 5.17; 97 in 247 s).
- Seconds between obstacles (grind, slide, lip, wallride, wallie, spine, vert air): 4.80 (4.00 to 5.47) and 4.94 (4.08 to 5.95).
- In 14 combos of at least five tricks: 10.5 tricks per 10 s (7.6 to 14.9) and one obstacle every 2.26 s (1.57 to 3.06).
- Bails inside named combos: 0.57 per minute of play in THPS 3+4 (4), 1.7 in THPS 1+2 (7). These are good players' captures, not average players.

### 3.12 Presentation (rectangles in section 6)

- On screen all the time: score and special meter top left, timer top middle, stance icon top right: 4.4 % of the frame in THPS
  3+4, 2.6 % in THPS 1+2 (boxes around each, so an upper bound). During a combo the string: one line 4.6 %, three lines 10.7 %
  (THPS 1+2 3.5 % for one); a balance arc about 2 %; a goal banner 3.7 %; notices 2.0 %; pickup text in the middle of the picture 0.6 %;
  collectible letters 2.1 %.
- The landed score appears 0.335 s after touchdown (0.31 to 0.36, n = 5) and stays 3.06 s (2.32 to 4.39, n = 31; THPS 1+2 2.85 s, n = 14).
- A goal banner stays 2.34 s (n = 3, read on every tenth picture, plus or minus 0.1 s; A34 1001-1141, 1151-1291, 1301-1441), the next follows after about 10 frames, so
  four goals completed together keep a banner up from 1001 to beyond 1586. A notice at the right stays 4.84 s (n = 2). Pickup text
  ("Stat Points") lies over the skater for 2.9 s (A34 1245-1423, 1961-2139, 7207-7381; B12 573-745; n = 4). A THPS 1+2 level-up card stays
  2.0 s (A12 8071-8191) and the whole screen flashes gold (8093-8105).
- A trick name appears 0.26 s after a grind starts (3.5).

### 3.13 Sound (nobody listened; arithmetic on the mix)

- Loudness of the films: A34 -21.0, B34 -20.2, C34 -21.4, A12 -20.1, B12 -19.5 LUFS; loudness range 4.4 to 7.3 LU.
- Skate effects over the music bed, peak in dB (in brackets: what random moments of the same play give, n = 996). Pop, n = 24: 250 Hz-2 kHz
  6.9 (4.9), 2-8 kHz 8.9 (5.1), 8-16 kHz 12.1 (6.9). Landing, n = 45: 11.4 (4.9), 8.0 (5.1), 14.0 (6.9). Grind contact, n = 12: 9.5 (4.9),
  10.5 (5.1), 15.2 (6.9). So they stand above what the music does by itself by 2.0/3.8/5.2 dB (pop), 6.5/2.9/7.1 (landing), 4.6/5.4/8.3 (grind). Pops are
  brightest high up, landings are strongest in the middle and the top, grinds are bright.
- Wheel roll: 250 Hz-2 kHz is 2.1 dB louder while rolling than while airborne (standard error 0.9, 13 of 16 pairs), the other bands are
  0 to 3 dB the other way. The roll is hardly measurable under the music. How often a listener hears it cannot be said from this.

## 4. Contrast games

One or two events per game, so a direction only. The Session trailer and the Skater XL trailer are edited or show no clean take-off and
landing, so no timings came from them. Thrasher (PlayStation) was not used.

| | Skate 3 (30 fps, 360p) | THPS2 (PlayStation) | Skater XL clip (user replay, playback speed unknown) | THPS 3+4 / 1+2 |
|---|---|---|---|---|
| street air, wheels off to touchdown | 0.85 s (SK1 666-691.5) | 0.84 s (T2 8961-9011) | 5.2 s (mega ramp gap 141-454) | 0.61 / 0.62 s |
| touchdown to lowest crouch | 0.12 and 0.37 s (n = 2) | 0.19 s (n = 1) | 0.17 s (n = 2) | 0.07 / 0.07 s |
| lowest to rolling stance | 0.33 and 0.37 s (n = 2) | - | 0.50 s (n = 1) | 0.21 / 0.21 s |
| grind contact to settled | 0.27 s (1040-1048); no pull seen at 360p | 0.22 s (8895-8908) | - | 0.31 / 0.31 s |
| bail, loss to standing | 2.42 s (screen cut at 533.5, fade back 538-556) | 2.46 s, he pushes himself up 10412-10440 | - | 1.31 / 1.26 s, no get-up |
| skater height in frame, rolling | about 53 % | - | - | 28 / 29 % tuck, 39 / 40 % upright |

Skate 3 and THPS2 take about 1.7 to 5 times as long to absorb a landing (n = 1 to 2 each) and about twice as long to get up.

## 5. Visible weaknesses to beat, strongest first

Evidence sheets: `research/measure_games_evidence_1.jpg` to `_7.jpg`. Frames without an E number are in no sheet.

1. **The whole body and the view are replaced in one frame on slopes, lips and at the start of a bail.** 79 degrees C34 6108->6109 (E19), 48 C34
   5525->5526 (E21), 37 C34 1013->1014 (E22), 72 at a bail C34 6449->6450 (E20), onto the coping A34 6320->6321 (E23), A34 2415->2417, bail A34
   2087->2088.
2. **The landing pose is replaced in one frame**: 26 % of THPS 3+4 and 17 % of THPS 1+2 landings (first frame a fast step in 74 and 67 %). B34
   5470->5471 (E04), A34 2630->2631 (E05), C34 6964->6965 (E06), A12 793->794 (E07).
3. **Teleports onto rails**: B12 401-404, 1.37 boards in three frames (E01); A12 7875->7876, 0.78; A12 233->234, 0.59; B34 3121->3122, whole pose (E02); spins
   onto the rail B34 2910-2914, 90 degrees in 4 frames (E03).
4. **The camera jumps and goes inside walls**: 2.1 jumps per minute in THPS 3+4. Black picture B34 1727-1729 (E27), his back B34 7789-7791 and again 8012 (E24, E25), inside a
   floor 8024 and a beam A34 7799 (E30), past a pillar C34 7147->7148 (E26). Doorways replace the picture C34 875->876 (E28).
5. **No wind-up and a rocket board.** Ollie up in 2 to 5 frames, mostly without a crouch; 2.5 m high under 4.9 g; the board stands on its tail
   for 7 to 8 pictures (E09 B34 6852-6858, E18 C34 7208-7214).
6. **Physics the body does not show.** Starts at 31 m/s2 (B34 500-526), gains speed without pushing (A34 1106-1154, E11), the pushing foot slides 58 to 85 % of the way
   (B34 508-516, E10), turns 128 deg/s with a 10 degree lean (B34 5694-5724, E13).
7. **Landings are over in 0.29 s and do not grow with the drop** (F8 off a high log 0.23 s). In B12 4858-4862 nothing absorbs the landing (E08).
8. **Bails on a fixed timer** (1.31 s): the body goes limp, the board leaves and returns, a tearing effect stands in for getting up (A34 2087-2168, E14).
9. **Static poses.** The 900 holds one pose 8334-8346 (E12); after a flip he stands on the board for 0.31 s.
10. **Effects and text cover the skater**: cyan pickup bursts A34 1249-1252, 1365-1368, C34 1401-1403, 3310-3313; white burst A34 1026-1032; gold flash and beams A12 2074-2088; debris A12
    5218-5224; smoke over the whole picture B34 6061-6069, gone in one frame (E15, E16, E17, E29). Pickup text over him 2.9 s; three-line string 10.7 %.
11. **Looks** (by eye, full resolution; sheets 6 and 7). The shirt is a smooth, inflated shape with almost no folds in every pose (B34 530, 5030, 6280, C34 5600, 7200, A34
    6450), and its back edge smears into the ground behind it (B34 5030, A34 6450). Hands stay open with stiff, spread fingers while rolling (B34 5030, C34 5600,
    7200). THPS 1+2: in shade shirt, pads and shorts merge into one dark mass and there is hardly a shadow under the board, so he seems to float (A12 660, 7720,
    8860, B12 5860; E17); in hard sun the outline is jagged and the skin burns out (A12 640). The score sits on a dark box right under the wheels and hides where they touch
    the ground (A34 6440, 6450).
12. **Vert camera** looks straight down (75 to 86 degrees) with the horizon tilted 41 to 61 degrees, so the height is hard to read. [a judgement, not a measurement]

## 6. Comparison moments

Ten-second pieces for blind comparison. They show the games at their best and have no menu, pause, cutscene or cut inside (seen on every-30th-picture
overview sheets, `moment_sheets.py`, and with `cuts.sh`). Some contain a camera jump or an effect; the last column says so.

<!-- BEGIN moments -->
| id | file | frames | seconds | what it shows | watch out |
|---|---|---|---|---|---|
| M01 | thps34-pc-b.mp4 | 5035-5635 | 84.00-94.01 | Kona, sun: kinked rail 50-50, hardflip to manual, varial McTwist in the quarter, shove-it to manual (flat tricks + rail + vert in one line) | red smoke passes at the left 5544-5596, skater visible |
| M02 | thps34-pc-b.mp4 | 695-1295 | 11.59-21.60 | Waterpark: flat ollie over a rail, thin pool-lip 50-50, kickflip, teal pool in golden light | few tricks after 900 |
| M03 | thps34-pc-b.mp4 | 3070-3670 | 51.22-61.23 | Waterpark alley: wallride, wallie to ledge 50-50, shove-it, tight walls | pose and view change in one picture at 3104->3105 and 3121->3122 |
| M04 | thps34-pc-b.mp4 | 2256-2856 | 37.64-47.65 | Waterpark: shade and golden sun, boneless into the neon arcade, curved rail 50-50 among the machines, out into the sun again (light interior to exterior) | few tricks; the skater is moved through a doorway at 2859, so stop at 2856 |
| M05 | thps34-pc-b.mp4 | 6072-6672 | 101.30-111.31 | Kona grass: revert, manual, Impossible, cruise and carve, flat ollie over a pad | starts just after white smoke that fills the picture until 6069 |
| M06 | thps34-pc-b.mp4 | 8230-8830 | 137.30-147.31 | Kona quarter: The 900, 720 Japan, 540 (big vert) | held pose 8334-8346, view turns in one picture 8512->8513, timer runs out (red, then Overtime! text) |
| M07 | thps34-pc-a.mp4 | 404-1004 | 6.74-16.75 | Canada snow: long rail line, big drop, manual, log grind, two flips to the ground | starts on the rail (contact is near 375); notice box at the right from about 768; log hides the take-off near 930 |
| M08 | thps34-pc-a.mp4 | 2248-2848 | 37.50-47.51 | Canada bowl: 360 Indy air, manual, funbox flip, lip slide | red text of the last bail at the start, camera jump 2415->2416 |
| M09 | thps34-pc-a.mp4 | 3476-4076 | 57.99-68.00 | Canada: spine transfer, long manual line, hardflip to manual, low bowl air | fast pose change 3784->3785, green money box at the right until about 3670 |
| M10 | thps34-pc-a.mp4 | 1860-2460 | 31.03-41.04 | Canada bowl: lip 50-50, bail at frame 2087, reset, 360 Indy (bail) | limp body from 2088, tearing effect 2137-2184, text over him, camera jump 2415->2416 |
| M11 | thps34-pc-c.mp4 | 274-874 | 4.57-14.58 | Waterpark pier: plaza, 50-50 on a tube under a roof, Impossible to manual, second tube, shove-it to pool-ledge 50-50, kickflip (camera in a tight space) | cyan burst over the skater 464; the skater is moved through a doorway at 876, so stop at 874 |
| M12 | thps34-pc-c.mp4 | 7160-7760 | 119.45-129.46 | Waterpark plaza: flat ollies over rails, pool carve in golden light | skater half behind a pillar and camera jump 7144-7149, so start at 7160 |
| M13 | thps12-pc-a.mp4 | 230-830 | 3.84-13.85 | Warehouse: big rail 50-50, 540 Melon, revert, The 900 | pulled onto the rail 233->234, cyan burst beside him near 440, goal text at the top |
| M14 | thps12-pc-a.mp4 | 2698-3298 | 45.01-55.02 | Warehouse, dim: lip grind, Impossible to manual, ledges (dark interior) | skater close to black in shade |
| M15 | thps12-pc-a.mp4 | 7560-8160 | 126.13-136.14 | School: handrail nosegrind and noseblunt slides, flat ground line (street) | pulled onto the rail 7875->7876, level-up card from 8071, gold flash 8093-8106 |
| M16 | thps12-pc-b.mp4 | 4780-5380 | 79.75-89.76 | Hangar: roll-in, Impossible to manual, beam grind, under-rotated 900 bail | no compression at 4858-4862 |
| M17 | thps12-pc-b.mp4 | 6720-7320 | 112.11-122.12 | Hangar halfpipe: vert combo with reverts and manuals | red text of the last bail at the start, skater dark |
| M18 | thps12-pc-b.mp4 | 1040-1640 | 17.35-27.36 | Hangar: purple-lit tunnel and grinds (coloured interior light) | dark, level-up card at the start, goal text until about 1160 |
| X01 | skater-xl-clip.mp4 | 0-505 | 0.00-8.42 | Skater XL replay, mega ramp gap, no HUD (8.4 s, the whole clip) | one trick, replay camera, playback speed unknown |
| X02 | skater-xl-trailer.mp4 | 1019-1319 | 34.03-44.04 | Skater XL trailer, street lines, IGN watermark bottom right | edited, slow motion possible |
| X03 | skate3-x360-360p.mp4 | 840-1140 | 28.00-38.00 | Skate 3 plaza: ledge 50-50 and flat ground; 360p | low resolution, HUD bottom |
<!-- END moments -->

### What to crop

<!-- BEGIN rects -->
| film | what | x, y, w, h in the file's own pixels | read on |
|---|---|---|---|
| THPS 3+4 (2560x1440) | total score and special meter (always) | 56, 36, 636, 168 | thps34-pc-b 5430 |
| THPS 3+4 (2560x1440) | timer (always) | 1164, 52, 216, 104 | thps34-pc-b 5430 |
| THPS 3+4 (2560x1440) | stance icon (always) | 2392, 36, 160, 196 | thps34-pc-b 5430 |
| THPS 3+4 (2560x1440) | trick score and string, up to 3 lines (combo) | 450, 1120, 1650, 240 | thps34-pc-c 470 |
| THPS 3+4 (2560x1440) | trick score and string, 1 line | 600, 1120, 1360, 124 | thps34-pc-a 1260 |
| THPS 3+4 (2560x1440) | goal banner | 960, 180, 620, 220 | thps34-pc-a 1260 |
| THPS 3+4 (2560x1440) | notices at right | 1840, 132, 720, 100 | thps34-pc-a 1260 |
| THPS 3+4 (2560x1440) | COMBO letters at right | 2400, 470, 120, 640 | thps34-pc-c 4600 |
| THPS 3+4 (2560x1440) | pickup text in the centre | 1110, 756, 340, 64 | thps34-pc-c 470 |
| THPS 3+4 (2560x1440) | grind balance arc above the skater | 1040, 396, 484, 164 | thps34-pc-b 5430 |
| THPS 3+4 (2560x1440) | manual balance arc left of the skater | 864, 540, 168, 492 | thps34-pc-b 5200 |
| THPS 3+4 (2560x1440) | voice subtitle | 840, 1344, 880, 48 | thps34-pc-a 4500 |
| THPS 1+2 (1920x1080) | total score and special meter (always) | 54, 33, 423, 84 | thps12-pc-a 2990 |
| THPS 1+2 (1920x1080) | timer (always) | 900, 51, 114, 54 | thps12-pc-a 2990 |
| THPS 1+2 (1920x1080) | stance icon (always) | 1808, 15, 100, 128 | thps12-pc-a 2990 |
| THPS 1+2 (1920x1080) | trick score and string, 1 line (2-3 lines reach y 675) | 428, 878, 1065, 68 | thps12-pc-a 2990 |
| THPS 1+2 (1920x1080) | manual balance arc left of the skater | 668, 417, 98, 348 | thps12-pc-a 2990 |
| THPS 1+2 (1920x1080) | grind balance arc above the skater | 772, 309, 375, 117 | thps12-pc-a 270 |
| THPS 1+2 (1920x1080) | goal progress text | 698, 168, 525, 63 | thps12-pc-a 7700 |
| THPS 1+2 (1920x1080) | level-up card | 1710, 285, 210, 532 | thps12-pc-a 8100 |
| Skate 3 (640x360) | watermark BENEDICT (whole clip) | 580, 0, 60, 20 | skate3-x360-360p 840-1140 |
| Skate 3 (640x360) | stick diagram (during the challenge) | 534, 25, 60, 60 | skate3-x360-360p 930 |
| Skate 3 (640x360) | challenge box | 488, 300, 112, 40 | skate3-x360-360p 840 |
| Skate 3 (640x360) | distance text over the skater's feet | 293, 308, 56, 24 | skate3-x360-360p 930 |
| Skate 3 (640x360) | trick name, multiplier and score | 20, 255, 190, 75 | skate3-x360-360p 1125 |
| Skater XL trailer (1280x720) | IGN watermark (whole clip) | 1050, 590, 215, 100 | skater-xl-trailer 1019-1319 |

Crop that keeps the skater and drops score, timer, stance icon, notices and trick string (16:9):

- thps34 (2560x1440): x 482, y 234, w 1596, h 898
- thps12 (1920x1080): x 293, y 120, w 1333, h 750
- sxl-trailer (1280x720): x 0, y 0, w 1045, h 588
- skater-xl-clip (1920x1080): x 0, y 0, w 1920, h 1080

free of the score, timer, stance icon, notices and trick string. Still inside: grind arc, manual arc, goal text and pickup text while they show; mask those rectangles in both films. The THPS 3+4 crop ends at the wheels (the score text starts 566 px down in 1280x720). Skate 3 has no clean crop: text lies over the board.
<!-- END rects -->

## 7. Not measured, weak or not met

- Session and the Skater XL trailer gave no timings. Thrasher was not used. The contrast numbers have n = 1 or 2.
- THPS 1+2 flat ollies: n = 2, one height. The films have few.
- Vert heights: only V3, V7, V8 and W1 are direct; the others come from air time with one coefficient (about 15 %). V1, V6 and W4 have solves that lose
  the ground before take-off; V2, V5, V9, V10, W2, W3, W5 and W6 had no usable solve.
- Speed on rails: n = 4 over both games. GH2 and GH5 not measurable. The School rail and several Hangar windows had no ground points. Cruise in THPS 1+2
  comes from one film only (A12).
- Lean, push slide and the roll sound are indicative only. Foot slides on landing were looked for and not seen, not measured.
- Manual entry by meter: n = 1 to 2. Exit by ollie: n = 3 (THPS 3+4 only). Bails: 5 clean samples; in BA4 the first contact is hidden.
- Camera jumps and obstructions are lists of what I saw on strips. The finder only sees fast changes; a slow obstruction, or one in a fast swing, can be missing.
- No unit tests were written for these measurement scripts. The checks are: the repeated-picture test, the seam count (7 % apart), the spread of the scale over
  rolling frames (column in A8), a rebuild of the JSON from the copied inputs that comes out identical, and my own look at the pictures.
- Nobody listened to the sound.

## 8. How to rerun

`work/measure_games/` (not in git) holds the camera solves, poses and sheets; the small results are copied to `research/measure_games_inputs/`.

1. Pictures (about 5 GB for all films): `.venv/bin/python -I tools/measure/extract_frames.py refs/clips/games/CLIP.mp4 work/measure_games/frames/CLIP`
   (`work/measure_games/run_extract.sh`).
2. Poses: `pose.py` (RTMPose-x, 26 points; `run_pose.sh`). Camera solves: `sfm.py` (`run_solves1.sh` to `run_solves9.sh`). HUD text: `hud_text.py` (`run_hud.sh`).
3. Numbers: `metrics.py`, `heights.py`, `bodystats.py`, `bodysnap.py`, `railspeed.py`, `popcrouch.py`, `pushslide.py`, `camera_air.py`,
   `landing_repeats.py`, `pace.py`, `sound.py`, `dups.py`, `camera_jumps.py` (sheets to look at: `jump_sheet.py`).
4. `stats.py` writes the JSON. `refresh_report.py` fills the tables of this file. `evidence.py` cuts the evidence sheets, `moment_sheets.py` the moment overviews,
   `feet_strip.py` the foot strips, `native_crops.py` sheets 6 and 7; `cuts.sh` lists hard picture changes.

By-eye data files: `events.csv`, `messages.csv`, `jumps.csv`, `obstructions.csv`, `bodysnap.csv`, `pace.csv`, `segments.csv`, `windows.csv`, `moments.csv`, `hud_rects.csv`, `hud_delay.csv`,
`evidence.csv`.

## Appendix: every sample

<!-- BEGIN tables -->
#### A1. Ollies on flat

| id | clip | what | first upward motion | wheels off | board level | touchdown | rise to wheels off s | wheels off to touchdown s | rise to touchdown s | apex m | apex / 1.80 m | gravity m/s2 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| O1 | B34 | flat ollie over a rail | 705 | 708 | 727 | 746 | 0.050 | 0.63 | 0.68 | - | - | - |
| O2 | B34 | ollie over a low ledge on grass | 6845 | 6850 | 6866 | 6886 | 0.083 | 0.60 | 0.68 | 2.48 | 1.38 | 48.0 |
| O3 | C34 | flat ollie over a rail | 5609 | 5613 | 5631 | 5651 | 0.067 | 0.63 | 0.70 | 2.60 | 1.45 | 47.6 |
| O4 | C34 | flat ollie over a rail | 7203 | 7205.5 | 7222 | 7241.5 | 0.042 | 0.60 | 0.64 | 2.45 | 1.36 | 46.9 |
| O5 | B34 | flat ollie over a pad corner | 6598 | 6602 | 6618 | 6637 | 0.067 | 0.58 | 0.65 | 2.53 | 1.40 | 48.4 |
| P1 | A12 | ollie over the rail, Warehouse | 3960 | 3962.5 | 3983 | 4000 | 0.042 | 0.63 | 0.67 | 2.39 | 1.33 | 45.5 |
| P2 | B12 | ollie over a low rail, night snow | 3393 | 3395 | 3413 | 3431.5 | 0.033 | 0.61 | 0.64 | - | - | - |
| SK1 | SK3 | pop on flat plaza tiles | - | 666 | - | 691.5 | - | 0.85 | - | - | - | - |

#### A2. Flip tricks

| id | clip | what | wheels off | flip starts | flip ends | feet back on | touchdown | air s | flip s | catch, share of air | catch to touchdown s |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| F1 | B34 | Impossible out of a manual, flat grass, lands rolling | 6152 | 6153 | 6174 | 6174 | 6190 | 0.63 | 0.35 | 0.58 | 0.27 |
| F2 | A34 | Hardflip off a rail into a manual | 3743.5 | - | 3765 | 3766 | 3785 | 0.69 | - | 0.54 | 0.32 |
| F3 | B34 | Hardflip off a low edge into a manual | 5133 | 5136 | 5151 | 5152.5 | 5176 | 0.72 | 0.25 | 0.45 | 0.39 |
| F4 | C34 | Kickflip off a low ledge into a manual | 4196.5 | 4200 | 4216 | 4216.5 | 4239.5 | 0.72 | 0.27 | 0.47 | 0.38 |
| F5 | B34 | Pop shove-it off a small box rail into a manual | 5430 | 5431 | 5443 | 5443.5 | 5471 | 0.68 | 0.20 | 0.33 | 0.46 |
| F6 | A34 | Impossible off a bluntslide into a manual | 4284.5 | 4286 | 4307 | 4308 | 4321 | 0.61 | 0.35 | 0.64 | 0.22 |
| F7 | A34 | Kickflip (second of two flips) off a log to ice | - | - | - | 970.5 | 985.5 | - | - | - | 0.25 |
| G1 | A12 | Impossible on flat, School, lands rolling | 8600 | 8601 | 8625 | 8625.5 | 8636.5 | 0.61 | 0.40 | 0.70 | 0.18 |
| G2 | A12 | Impossible off a lip grind into a manual | 2910 | 2911 | 2933 | 2933.5 | 2949 | 0.65 | 0.37 | 0.60 | 0.26 |
| G3 | A12 | Impossible off a ledge grind into a manual | 5075 | 5076 | 5097 | 5097.5 | 5119.5 | 0.74 | 0.35 | 0.51 | 0.37 |
| F8 | A34 | Impossible off a high log, drop to ground | - | - | 1307 | 1308 | 1324 | - | - | - | 0.27 |
| F9 | A34 | flip out of a lip slide, into manual (named 2608) | 2596 | 2597 | 2610 | 2611.5 | 2631 | 0.58 | 0.22 | 0.44 | 0.33 |
| F10 | A34 | Impossible off a low funbox lip to flat | 6341 | 6342 | 6364 | 6365.5 | 6374.5 | 0.56 | 0.37 | 0.73 | 0.15 |
| F11 | C34 | Kickflip off a ledge to wet floor | 757.5 | 760 | 777 | 778 | 799.5 | 0.70 | 0.28 | 0.49 | 0.36 |
| F12 | A34 | Heelflip off a log into a long drop | 6683 | 6689 | 6702 | 6703 | - | - | 0.22 | - | - |
| P3 | A12 | Heelflip off a kicker, gap (named 8178) | 8162 | 8167 | 8183 | 8184 | 8210.5 | 0.81 | 0.27 | 0.45 | 0.44 |
| P4 | B12 | Double Impossible off a roll-in, gap (named 2483) | 2459.5 | 2462 | 2497 | 2498 | 2535 | 1.26 | 0.58 | 0.51 | 0.62 |
| P5 | B12 | Impossible after a boneless, gap (named 8048) | 8033 | 8039 | 8055 | 8057 | 8117 | 1.40 | 0.27 | 0.29 | 1.00 |
| P6 | A12 | 180 Kickflip through a window onto a deck (named 2030) | 2014 | 2016.5 | 2039 | 2040 | 2056 | 0.70 | 0.38 | 0.62 | 0.27 |

#### A3. Vert airs

Height from the air time uses height = 3.68 x T^2 (T from coping to coping in s), fitted on the 4 airs measured directly.

| id | clip | what | board passes coping | coming down | wheels on ramp | coping to coping s | coping to wheels s | height over coping m (direct) | height from air time m | gravity m/s2 (direct) | lowest crouch |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| V1 | A34 | 360 Indy, Canada quarter | 100.5 | 170 | 175 | 1.16 | 1.24 | - | 4.9 | - | 185 |
| V2 | A34 | 540 Indy into coping 50-50, Canada | 1946.5 | - | 2043 | - | 1.61 | - | 8.6 | - | - |
| V3 | A34 | 360 Indy, Canada bowl | 2259.5 | 2334 | 2339 | 1.24 | 1.33 | 6.0 | 5.7 | 31.6 | - |
| V4 | B34 | 360 Varial McTwist, Kona | 5237 | 5312 | 5317 | 1.25 | 1.33 | - | 5.8 | - | 5324 |
| V5 | B34 | The 900, Kona (after a boneless) | 8240 | 8351 | 8357 | 1.85 | 1.95 | - | 12.6 | - | 8368 |
| V6 | B34 | 720 Japan, Kona | 8404.5 | 8509 | 8512.5 | 1.74 | 1.80 | - | 11.2 | - | - |
| V7 | C34 | 540 Cannonball, Waterpark pool | 5268.5 | 5363 | 5367 | 1.58 | 1.64 | 8.7 | 9.1 | 27.9 | 5374 |
| V8 | C34 | 540 Japan, Waterpark pool | 6869.5 | 6962 | 6965.5 | 1.54 | 1.60 | 8.2 | 8.8 | 27.8 | 6970 |
| V9 | A34 | 180 grab into revert, Canada bowl | 3952.5 | 4004 | 4009 | 0.86 | 0.94 | - | 2.7 | - | 4018 |
| V10 | A34 | 540 Indy transfer between two quarters | 6904 | - | 7007 | - | 1.72 | - | 9.9 | - | 7010 |
| W1 | A12 | The 900, Warehouse | 708 | - | 793 | - | 1.42 | 6.9 | 6.6 | 29.8 | 800 |
| W2 | A12 | The 900, Warehouse back room | 2198 | - | 2283 | - | 1.42 | - | 6.6 | - | 2292 |
| W3 | A12 | Indy, Warehouse channel | 4468.5 | - | 4552.5 | - | 1.40 | - | 6.5 | - | 4560 |
| W4 | B12 | 360 Shove-it, Hangar | 202.5 | - | 307 | - | 1.74 | - | 10.2 | - | 312 |
| W5 | B12 | 540 Indy, Hangar | 559.5 | - | 663 | - | 1.73 | - | 10.0 | - | 670 |
| W6 | B12 | 540 Melon, Hangar | 2281 | - | 2361 | - | 1.33 | - | 5.8 | - | 2374 |

#### A4. Landings

Hip height is the picture distance hip to feet, as a share of the same distance when rolling upright. 'One-frame jump' is the largest one-frame change of the pose near touchdown, as a share of body height, how many times the usual step it is, and how many times both its neighbours (2.4 or more: the pose is replaced in one frame, not compressed; '(first one is a repeat)' means the picture before the jump repeats the one before it, so the jump covers two frames and is not counted). Vert values are affected by the steep camera.

| id | clip | what | touchdown | lowest | back up | td to lowest s | lowest to up s | lowest hip height | before touchdown | one-frame jump | x usual | x both neighbours |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| O1 | B34 | flat ollie over a rail | 746 | 749 | - | 0.050 | - | 0.40 | 0.76 | 747->748 10 % | 3.9 | 1.7 |
| O2 | B34 | ollie over a low ledge on grass | 6886 | 6891.5 | 6910 | 0.092 | 0.309 | 0.48 | 0.82 | 6885->6886 7 % | 4.1 | 1.4 |
| O3 | C34 | flat ollie over a rail | 5651 | 5654 | - | 0.050 | - | 0.68 | 0.50 | 5650->5651 14 % (first one is a repeat) | 6.2 | 4.0 |
| O4 | C34 | flat ollie over a rail | 7241.5 | 7245 | - | 0.058 | - | 0.44 | 0.81 | 7242->7243 8 % | 3.6 | 1.5 |
| O5 | B34 | flat ollie over a pad corner | 6637 | 6641.5 | 6654 | 0.075 | 0.209 | 0.50 | 0.85 | 6636->6637 8 % | 4.9 | 2.6 |
| F1 | B34 | Impossible out of a manual, flat grass, lands rolling | 6190 | 6195 | 6210 | 0.083 | 0.250 | 0.50 | 0.60 | 6192->6193 8 % | 4.5 | 1.6 |
| F2 | A34 | Hardflip off a rail into a manual | 3785 | 3789 | - | 0.067 | - | 0.51 | 0.70 | 3784->3785 6 % | 4.0 | 2.0 |
| F3 | B34 | Hardflip off a low edge into a manual | 5176 | 5181 | - | 0.083 | - | 0.41 | 0.70 | 5175->5176 13 % | 9.7 | 4.0 |
| F4 | C34 | Kickflip off a low ledge into a manual | 4239.5 | 4244 | - | 0.075 | - | 0.40 | 0.78 | 4240->4241 6 % | 3.9 | 1.2 |
| F5 | B34 | Pop shove-it off a small box rail into a manual | 5471 | 5476 | - | 0.083 | - | 0.45 | 0.72 | 5470->5471 12 % | 5.4 | 5.1 |
| F6 | A34 | Impossible off a bluntslide into a manual | 4321 | 4324 | - | 0.050 | - | 0.58 | 0.60 | 4321->4322 4 % | 3.6 | 1.0 |
| F7 | A34 | Kickflip (second of two flips) off a log to ice | 985.5 | 990.5 | 1004 | 0.083 | 0.225 | 0.42 | 0.64 | 985->986 6 % | 3.3 | 2.0 |
| P1 | A12 | ollie over the rail, Warehouse | 4000 | 4003.5 | 4017 | 0.058 | 0.225 | 0.49 | 0.80 | 4004->4005 7 % | 4.8 | 1.8 |
| P2 | B12 | ollie over a low rail, night snow | 3431.5 | 3435.5 | - | 0.067 | - | 0.70 | 0.90 | 3437->3438 10 % | 3.3 | 1.6 |
| G1 | A12 | Impossible on flat, School, lands rolling | 8636.5 | 8642 | 8653 | 0.092 | 0.184 | 0.52 | 0.60 | 8640->8641 4 % | 3.2 | 1.9 |
| G3 | A12 | Impossible off a ledge grind into a manual | 5119.5 | 5123.5 | - | 0.067 | - | 0.51 | 0.76 | 5119->5120 8 % | 3.9 | 1.8 |
| V1 | A34 | 360 Indy, Canada quarter | 175 | 185 | 199 | 0.167 | 0.234 | 0.32 | 0.62 | 175->176 7 % | 3.4 | 1.8 |
| V4 | B34 | 360 Varial McTwist, Kona | 5317 | 5324 | - | 0.117 | - | 0.49 | 0.61 | 5323->5324 9 % (first one is a repeat) | 3.7 | 2.0 |
| V5 | B34 | The 900, Kona (after a boneless) | 8357 | 8368 | - | 0.184 | - | 0.52 | 0.68 | 8357->8358 12 % | 4.3 | 1.7 |
| V7 | C34 | 540 Cannonball, Waterpark pool | 5367 | 5374 | - | 0.117 | - | 0.55 | 0.55 | 5364->5365 11 % | 6.1 | 1.9 |
| V8 | C34 | 540 Japan, Waterpark pool | 6965.5 | 6970 | - | 0.075 | - | 0.43 | 0.85 | 6964->6965 18 % | 9.0 | 2.6 |
| V9 | A34 | 180 grab into revert, Canada bowl | 4009 | 4018 | - | 0.150 | - | 0.45 | 0.49 | 4013->4014 15 % | 3.8 | 3.6 |
| V10 | A34 | 540 Indy transfer between two quarters | 7007 | 7010 | - | 0.050 | - | 0.45 | 0.70 | 7005->7006 19 % (first one is a repeat) | 12.0 | 2.7 |
| W1 | A12 | The 900, Warehouse | 793 | 800 | 814 | 0.117 | 0.234 | 0.47 | 0.65 | 793->794 17 % | 7.8 | 3.6 |
| W2 | A12 | The 900, Warehouse back room | 2283 | 2292 | - | 0.150 | - | 0.53 | 0.50 | 2282->2283 28 % | 8.4 | 1.9 |
| W3 | A12 | Indy, Warehouse channel | 4552.5 | 4560 | 4570 | 0.125 | 0.167 | 0.39 | 0.84 | 4551->4552 11 % | 8.3 | 2.6 |
| W4 | B12 | 360 Shove-it, Hangar | 307 | 312 | 324 | 0.083 | 0.200 | 0.50 | 0.88 | 304->305 15 % | 8.0 | 1.9 |
| W5 | B12 | 540 Indy, Hangar | 663 | 670 | 692 | 0.117 | 0.367 | 0.45 | 0.51 | 660->661 9 % | 3.7 | 1.4 |
| W6 | B12 | 540 Melon, Hangar | 2361 | 2374 | - | 0.217 | - | - | 0.43 | 2361->2362 14 % | 4.6 | 1.2 |
| L1 | B12 | off the end of a nosegrind, about 1 m drop, Hangar | 473.5 | 477.5 | 490 | 0.067 | 0.209 | 0.62 | 0.71 | 474->475 3 % | 2.2 | 1.1 |
| L2 | A12 | noseblunt off the end of the School handrail | 8061.5 | 8065.5 | 8076.5 | 0.067 | 0.184 | 0.59 | 0.74 | 8066->8067 4 % | 2.1 | 1.7 |
| F8 | A34 | Impossible off a high log, drop to ground | 1324 | 1328 | 1338 | 0.067 | 0.167 | 0.49 | 0.68 | 1326->1327 9 % | 6.5 | 2.0 |
| F9 | A34 | flip out of a lip slide, into manual (named 2608) | 2631 | 2635.5 | - | 0.075 | - | 0.41 | 0.59 | 2630->2631 11 % | 5.6 | 3.8 |
| F10 | A34 | Impossible off a low funbox lip to flat | 6374.5 | 6378 | 6386 | 0.058 | 0.133 | 0.54 | 0.55 | 6375->6376 6 % | 4.5 | 1.7 |
| F11 | C34 | Kickflip off a ledge to wet floor | 799.5 | 804.5 | 815.5 | 0.083 | 0.184 | 0.27 | 0.69 | 801->802 7 % | 4.3 | 1.4 |
| P3 | A12 | Heelflip off a kicker, gap (named 8178) | 8210.5 | 8216 | 8229 | 0.092 | 0.217 | 0.50 | 0.81 | 8208->8209 12 % | 7.5 | 2.4 |
| P4 | B12 | Double Impossible off a roll-in, gap (named 2483) | 2535 | 2538.5 | 2549 | 0.058 | 0.175 | 0.45 | 0.91 | 2533->2534 12 % | 6.8 | 2.1 |
| P5 | B12 | Impossible after a boneless, gap (named 8048) | 8117 | 8122 | 8140 | 0.083 | 0.300 | 0.37 | 0.72 | 8118->8119 9 % | 4.7 | 1.5 |

#### A5. Grinds and slides

| id | clip | what | contact between frames | name shown | lowest | settled | contact to name s | contact to settled s | pulled onto rail in frames | px | m | boards |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| GR1 | B34 | ollie to BS 50-50 on a thin pool rail | 784.5 | 800 | 790 | 805 | 0.259 | 0.342 | 784->785 | 14 | 0.09 | 0.11 |
| GR2 | A34 | big drop to BS nosegrind on a log | 1228.5 | 1244 | - | 1240 | 0.259 | 0.192 | 1228->1229 | 19 | 0.12 | 0.15 |
| GR3 | B34 | ollie to FS boardslide on slide edge | 2910.5 | 2927 | 2915 | 2930 | 0.275 | 0.325 | 2910->2911 | 8 | 0.05 | 0.06 |
| GR4 | B34 | wallride, wallie to FS 50-50 | 3121.5 | 3138 | 3129 | 3142 | 0.275 | 0.342 | 3121->3122 | 57 | 0.37 | 0.46 |
| GR5 | B34 | ollie to BS 50-50 on the kinked box rail, Kona | 5057.5 | 5072 | 5062 | 5077.5 | 0.242 | 0.334 | - | - | - | - |
| GR6 | C34 | pop shove-it to FS 50-50 on a pool ledge | 730.5 | 747 | 739 | 749 | 0.275 | 0.309 | 730->731 | 32 | 0.21 | 0.26 |
| GH1 | A12 | ollie to BS 50-50 on the big rail, Warehouse | 233.5 | 249 | 240 | 259 | 0.259 | 0.425 | 233->234 | 73 | 0.47 | 0.59 |
| GH2 | A12 | ollie to BS nosegrind, School handrail | 7875.5 | 7892 | 7883 | 7891 | 0.275 | 0.259 | 7875->7876 | 97 | 0.63 | 0.78 |
| GH3 | B12 | ollie to FS nosegrind on a helicopter blade | 401.5 | 418 | - | 415 | 0.275 | 0.225 | 401->404 | 170 | 1.10 | 1.37 |
| GH4 | B12 | from a vert wall to FS nosegrind on a beam | 4959.5 | 4975 | - | 4973 | 0.259 | 0.225 | 4959->4960 | 45 | 0.29 | 0.36 |
| GH5 | B12 | boneless to grind on the light pipe | 6116.5 | 6132 | 6125 | 6137.5 | 0.259 | 0.350 | - | - | - | - |
| GH6 | A12 | quarter pipe to lip FS 50-50 | 2840.5 | 2857 | 2848 | 2863.5 | 0.275 | 0.384 | - | - | - | - |

#### A6. Manuals, bails, pushes

| id | clip | what | marks (frames) | durations s |
| --- | --- | --- | --- | --- |
| ME1 | B34 | manual to ollie to rail, Kona | meter=5404 rail=5410 | meter to rail 0.10 |
| ME2 | C34 | manual to ollie onto a tube | meter=616 leave=617 | meter to leave 0.02 |
| ME3 | B34 | manual to Impossible on grass, Kona (same trick as F1) | meter=6148 leave=6152 | meter to leave 0.07 |
| ME4 | A34 | manual to ollie off a snow edge, Canada | meter=853 leave=858 | meter to leave 0.08 |
| ME5 | B34 | manual carried up a quarter pipe, Kona | meter=8777 |  |
| ME6 | A12 | nose manual carried up a quarter pipe, Warehouse | meter=2505 |  |
| MA1 | A34 | big drop into manual on snow | td=825.5 meter=827.5 named=842 settled=846 off=853 | td to meter 0.03, meter to named 0.24, meter to settled 0.31 |
| MA2 | B34 | rolling (after revert) into manual, flat | meter=8703 named=8717 off=8777 | meter to named 0.23 |
| MA3 | A12 | revert into nose manual | meter=2485 named=2500 off=2505 | meter to named 0.25 |
| MA4 | B12 | roll-in drop, Impossible into manual | td=4859.5 meter=4860 named=4874 settled=4886 | td to meter 0.01, meter to named 0.23, meter to settled 0.43 |
| BA1 | A34 | falls off a lip grind into the bowl | loss=2087.5 glitch=2137 up=2166 clean=2184 | loss to glitch 0.83, loss to up 1.31, loss to clean 1.61 |
| BA2 | C34 | hardflip lands wrong on a ramp edge | loss=2550.5 glitch=2599 up=2629 clean=2647 | loss to glitch 0.81, loss to up 1.31, loss to clean 1.61 |
| BA3 | C34 | falls forward onto the pool floor | loss=5094.5 glitch=5143 up=5173 clean=5191 | loss to glitch 0.81, loss to up 1.31, loss to clean 1.61 |
| BA5 | B12 | 900 under-rotated, sits down on the transition | loss=5272.5 glitch=5318 up=5348 clean=5366 | loss to glitch 0.76, loss to up 1.26, loss to clean 1.56 |
| BA6 | A12 | lands on his back on the transition | loss=2577.5 glitch=2623 up=2653 clean=2671 | loss to glitch 0.76, loss to up 1.26, loss to clean 1.56 |
| BA4 | A12 | 360 double impossible into a wall | glitch=1041 up=1071 clean=1092 |  |
| T2c | T2 | hits the barrel | loss=10304 up=10450 | loss to up 2.46 |
| PU2 | B34 | slow-speed push, Waterpark | on=116.5 |  |
| PU4 | B34 | push from slow speed, Waterpark | off=363.5 on=387.5 | off to on 0.40 |
| PU6 | B34 | first push after standing still, Waterpark | off=510.5 on=529 | off to on 0.31 |
| PU7 | B34 | push at about 20 m/s on the bridge, Waterpark | off=603 on=627 | off to on 0.40 |
| PU8 | A34 | push after a stop, Canada | on=5563 |  |

#### A7. Rolling windows: speed and camera

| clip | frames | state, place | speed m/s (median, 10-90 %) | camera behind m | camera up m | pitch deg | horizon row | head row | feet row | skater px high | offset sideways | camera yaw p90 deg/s | time constant s (r) | plane points | used in the means |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A34 | 6400-6500 | cruise, Canada, skate park floor | 18.5 (18.2-19.1) | 4.43 | 1.94 | -8.6 | 253 | 350 | 548 | 199 | -2.4 % | 69 | 0.28 (0.97) | 43/80 | yes |
| A34 | 7316-7400 | cruise, Canada, dirt and ice | 17.5 (17.1-18.5) | 4.34 | 1.93 | -8.8 | 251 | 350 | 552 | 201 | +2.3 % | 17 | 0.29 (0.90) | 66/105 | yes |
| A34 | 7964-8060 | cruise, Canada, street | 17.5 (14.7-18.0) | 4.38 | 1.91 | -8.3 | 257 | 349 | 553 | 208 | +1.7 % | 53 | 0.32 (0.99) | 147/261 | yes |
| A34 | 1100-1150 | slow, Canada, after a stop | 14.0 (10.9-17.9) | 4.34 | 2.21 | -11.4 | 218 | 274 | 560 | 287 | -1.1 % | 157 | 0.39 (0.99) | 68/244 | yes |
| B34 | 6642-6730 | cruise, Kona | 18.8 (18.3-19.1) | 4.43 | 2.06 | -9.8 | 238 | 346 | 549 | 203 | +1.7 % | 72 | 0.27 (0.95) | 122/167 | yes |
| B34 | 5004-5048 | cruise, Kona | 17.3 (17.0-17.7) | 4.35 | 1.88 | -8.2 | 258 | 360 | 553 | 196 | -3.2 % | 70 | 0.33 (0.95) | 44/50 | yes |
| B34 | 5688-5730 | cruise, Kona | 18.1 (17.8-19.1) | 4.44 | 1.97 | -9.0 | 248 | 337 | 550 | 213 | -1.5 % | 121 | 0.19 (0.99) | 21/21 | yes |
| B34 | 6262-6330 | cruise, Kona, grass | 19.3 (19.1-19.6) | 4.43 | 1.99 | -8.7 | 252 | 362 | 556 | 194 | +2.0 % | 95 | 0.30 (0.99) | 170/326 | yes |
| B34 | 1440-1530 | pool, Waterpark pool | 18.6 (17.9-19.1) | 4.42 | 1.87 | -7.8 | 263 | 360 | 555 | 194 | -0.8 % | 157 | -0.08 (-0.43) | 32/93 | yes |
| B34 | 400-480 | slow, Waterpark, start of run | 0.4 (0.1-4.7) | 3.42 | 1.89 | -11.3 | 219 | 326 | 597 | 273 | -2.0 % | 75 | - | 43/104 | yes |
| C34 | 1230-1340 | slow, Waterpark, turning round on a deck | 4.6 (2.6-13.1) | 3.84 | 2.07 | -11.1 | 222 | 283 | 572 | 286 | -1.6 % | 179 | 0.44 (0.98) | 104/835 | yes |
| C34 | 7186-7202 | cruise, Waterpark plaza | 14.1 (12.8-23.3) | 4.05 | 1.96 | -10.5 | 229 | 283 | 549 | 266 | -1.7 % | 116 | - | 73/103 | no: plane not believable |
| C34 | 5590-5608 | cruise, Waterpark plaza | 14.6 (12.8-15.5) | 4.22 | 2.09 | -10.7 | 227 | 356 | 562 | 207 | +1.6 % | 86 | - | 32/88 | yes |
| A12 | 3590-3674 | cruise, Warehouse floor, upright | 10.4 (9.7-10.7) | 3.94 | 1.84 | -9.2 | 245 | 265 | 559 | 294 | +0.9 % | 88 | 0.36 (0.99) | 26/51 | yes |
| A12 | 600-690 | cruise, Warehouse | 15.2 (14.9-18.7) | 4.29 | 1.93 | -8.5 | 254 | 356 | 561 | 205 | +1.6 % | 74 | 0.28 (0.96) | 158/422 | yes |
| A12 | 7690-7780 | cruise, School | 13.8 (13.5-14.3) | 3.97 | 1.86 | -9.2 | 246 | 341 | 560 | 220 | +1.7 % | 3 | - | 71/87 | yes |
| A12 | 8820-8900 | cruise, School | 14.8 (13.9-16.1) | 4.10 | 1.92 | -9.8 | 238 | 300 | 554 | 247 | -1.0 % | 65 | 0.23 (0.89) | 49/146 | yes |
| A12 | 8250-8340 | slow, School, turning round | 13.5 (12.7-16.5) | 4.62 | 2.21 | -10.0 | 236 | 272 | 561 | 290 | -1.9 % | 123 | 0.29 (0.98) | 47/53 | yes |
| B12 | 332-394 | cruise, Hangar | 19.2 (18.6-39.9) | 4.17 | 2.12 | -11.3 | 218 | 350 | 550 | 200 | +2.1 % | 33 | 0.24 (0.93) | 61/190 | no: plane not believable |
| B12 | 696-776 | cruise, Hangar, upright | 10.2 (7.9-14.6) | 4.15 | 2.25 | -13.5 | 191 | 272 | 551 | 275 | -0.8 % | 118 | 0.41 (0.96) | 41/153 | no: plane not believable |
| B12 | 5820-5900 | cruise, Hangar, plane wrong (speed swings 1 to 50 m/s), kept only to show the rejection | 7.9 (1.3-50.4) | 4.51 | 1.56 | -4.8 | 301 | 361 | 555 | 192 | -1.8 % | 82 | 1.19 (0.96) | 42/52 | no: plane not believable |

#### A8. Speed on rails and in manuals

| id | clip | frames | what | speed m/s | first third | last third | camera speed | residual m | scale spread |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| GR5 | B34 | 5060-5128 | grind, kinked pole, Kona | 16.6 | 15.3 | 15.0 | 16.5 | 0.49 | 0.98-1.05 |
| GR5roll | B34 | 5008-5046 | rolling just before that grind | 18.0 | - | - | 17.8 | 0.44 | 0.98-1.05 |
| GR7 | B34 | 2592-2636 | grind, arcade rail (curved) | 17.8 | 19.1 | 19.4 | 14.4 | 0.90 | 1.00-1.03 |
| GR7roll | B34 | 2658-2680 | rolling after it | 15.0 | - | - | 13.4 | 0.22 | 1.00-1.03 |
| MA-B5180 | B34 | 5180-5216 | manual, flat ground | 16.2 | - | - | 16.0 | 0.19 | 0.95-1.06 |
| GH1 | A12 | 240-308 | grind, Warehouse rail | 19.4 | 18.0 | 19.1 | 19.5 | 0.19 | 0.93-1.04 |
| GH3 | B12 | 440-470 | nosegrind on a helicopter blade, Hangar | 16.6 | - | - | 17.7 | 0.31 | 0.96-1.01 |
| GH3roll | B12 | 480-500 | rolling after it | 16.2 | - | - | 14.3 | 0.29 | 0.96-1.01 |
<!-- END tables -->
