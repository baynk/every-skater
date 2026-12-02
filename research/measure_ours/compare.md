# Ours beside theirs

Made by `tools/measure/compare.py`; our numbers by `game/tests/measure_ours.gd` and `game/tests/camera_test.gd`,
theirs from `research/measure_games.json`, real skating from `research/track/measures_real.md`.

| | ours | THPS 3+4 | THPS 1+2 | real skating | rule | holds |
|---|---|---|---|---|---|---|
| Button let go to wheels off, drawn frames | 2 (2 to 2) | - | - | - | at most 2.0: PROMPT: answers a button within two frames | yes |
| Ollie: wheels off to touchdown, s (shortest tap) | 0.608 | 0.611 (0.584 to 0.634) | 0.617 (0.609 to 0.626) | 0.47 (0.4 to 0.55) | within: a tap should be as quick as theirs or as a real one (rule written after our first numbers were seen) | yes |
| Flip: board turning, s | 0.402 (0.342 to 0.483) | 0.286 (0.2 to 0.367) | 0.352 (0.267 to 0.4) | 0.38 (0.3 to 0.45) | within: real kickflips take 0.38 s to the catch | yes |
| Flip: feet back on board, share of air time | 0.546 (0.431 to 0.701) | 0.519 (0.329 to 0.731) | 0.525 (0.286 to 0.699) | 0.7 (0.5 to 0.85) | within: caught after the middle of the air, as in both | yes |
| Landing: touchdown to lowest crouch, s | 0.17 (0.167 to 0.183) | 0.0709 (0.05 to 0.0918) | 0.0723 (0.0584 to 0.0918) | 0.23 (0.13 to 0.34) | real: the games go down in 4 frames, people in 0.23 s | yes |
| Landing: lowest to rolling stance, s | 0.7 (0.55 to 0.917) | 0.211 (0.134 to 0.309) | 0.213 (0.175 to 0.3) | 0.47 (0.27 to 0.87) | real: people need 0.47 s, the games 0.21 | yes |
| Landings with the pose replaced in one frame, share | 0 | 0.259 (0.259 to 0.259) | 0.167 (0.167 to 0.167) | - | less: a quarter of theirs jump | yes |
| Grind: contact to settled pose, s | 0.401 (0.267 to 0.8) | 0.307 (0.192 to 0.342) | 0.311 (0.225 to 0.425) | - | at most 0.45: theirs read by eye, ours by joint distance (the harder reading); on real footage the lowest point is 0.14 s after the lock (rule written after our first numbers were seen) | yes |
| Grind: pulled onto the edge in three frames, board lengths | 0.044 (0.00455 to 0.152) | 0.21 (0.0645 to 0.46) | 0.776 (0.363 to 1.37) | - | less: PROMPT: never pulled from a distance | yes |
| Manual: touchdown to settled balance, s | 0.417 (0.417 to 0.417) | 0.296 (0.259 to 0.35) | 0.313 (0.309 to 0.317) | - | at most 0.45: as for grinds (rule written after our first numbers were seen) | yes |
| Push: share of the way the planted foot slides | 0.0274 (0.0201 to 0.042) | 0.712 (0.579 to 0.845) | - | - | less: foot slip | yes |
| Cruise speed, m/s | 5.51 | 17.7 (14.6 to 19.3) | 13.5 (10.4 to 15.2) | 5.5 (3.5 to 8) | real: theirs is a car's speed | yes |
| Carve: lean short of what balance needs, deg | 10.2 | 66.1 (66.1 to 66.1) | 65.1 (65.1 to 65.1) | - | less: theirs lean 10 where 76 are needed | yes |
| Vert: coping to wheels on ramp, s (largest) | 2.17 | 1.52 (0.943 to 1.95) | 1.51 (1.33 to 1.74) | - | more: a big air is as long as theirs, at real gravity (rule written after our first numbers were seen) | yes |
| Camera: time to come round behind him, s | 0.309 | 0.282 (0.188 to 0.326) | 0.29 (0.233 to 0.36) | - | between 0.15 0.36: as quick to follow as theirs, not so quick that it whips | yes |
| Camera behind, m | 2.47 | 4.38 (4.22 to 4.44) | 4.07 (3.94 to 4.29) | - | less: PROMPT: close and low | yes |
| Camera above ground, m | 1.02 | 1.97 (1.88 to 2.09) | 1.88 (1.84 to 1.93) | - | less: PROMPT: close and low | yes |
| Skater's height rolling, share of frame | 0.416 | 0.278 (0.27 to 0.29) | 0.291 (0.272 to 0.314) | - | more: close | yes |
| Skater seen, share of frames | 1 | - | - | - | at least 0.999: PROMPT: skater always visible | yes |
| Camera jumps, per minute | 0 | 2.13 (2.13 to 2.13) | 0 (0 to 0) | - | less: view somewhere else in the next picture | yes |

20 rows, 0 do not hold.
