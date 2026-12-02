# Blind listening, round 2

Written by `tools/audio/listening_round2.py` (what is heard, which clips and why: its first lines). Ten seconds each, unlabelled, in random order, heard by the model of
`research/listening_model.md`. `p` is what it gives to "a recording of real skateboarding" (the rest goes to other real sounds, synthetic, video game); `held` is the same
by a classifier that was fitted without the 51 recordists in our library (ours), without that tape (tapes) or without any of the games (games).

| | clips | p, middle | p, lowest | under 0.5 | held, middle | held, lowest | under 0.5 |
|---|---|---|---|---|---|---|---|
| ours, music on, as in the game | 49 | 0.96 | 0.59 | 0 | 0.97 | 0.67 | 0 |
| ours, music off | 49 | 0.98 | 0.33 | 1 | 0.98 | 0.36 | 1 |
| the sound before, music on, same runs | 10 | 0.51 | 0.23 | 4 | 0.66 | 0.40 | 3 |
| the games | 18 | 0.00 | 0.00 | 18 | 0.68 | 0.01 | 8 |
| tapes of real skating | 16 | 0.99 | 0.92 | 0 | 0.98 | 0.59 | 0 |

The rows of ours above are the first hand-over of the round; as the sound is now, music on: 52 clips, middle 0.99, lowest 0.70, 0 under 0.5 ("Heard once more", below).

## Ours, clip by clip

| run | from | moves in it | LUFS | p | held | p without music | p before |
|---|---|---|---|---|---|---|---|
| 00_start | 2 s | 4 pop, 3 flip, 5 land, 1 lock, 1 manual, 3 push, 1 bump | -27.0 | 0.99 | 0.99 | 1.00 |  |
| 00_start | 24 s | 1 flip, 4 land, 7 push | -28.6 | 0.80 | 0.81 | 0.80 |  |
| 01_head_of_the_steps | 2 s | 3 pop, 3 flip, 4 land, 4 push, 1 pump | -27.1 | 0.98 | 0.97 | 0.99 |  |
| 01_head_of_the_steps | 24 s | 5 pop, 4 flip, 5 land, 2 lock, 4 push, 1 bump | -28.0 | 0.85 | 0.80 | 0.60 |  |
| 02_the_wave | 2 s | 4 pop, 4 flip, 4 land, 1 manual, 5 push, 1 bump | -28.8 | 0.98 | 0.98 | 0.98 |  |
| 02_the_wave | 24 s | 3 pop, 2 flip, 4 land, 1 manual, 1 bail, 1 push | -27.9 | 0.99 | 0.99 | 0.99 |  |
| 03_basin_rim | 2 s | 3 pop, 1 flip, 3 land, 1 lock, 1 manual, 3 push | -28.1 | 0.99 | 0.99 | 1.00 |  |
| 03_basin_rim | 24 s | 4 pop, 3 flip, 3 land, 2 manual, 3 push, 1 bump | -30.2 | 0.87 | 0.92 | 0.91 |  |
| 04_basin_floor | 2 s | 1 pop, 2 flip, 2 land, 2 push | -28.6 | 0.99 | 0.99 | 0.99 |  |
| 04_basin_floor | 24 s | 3 pop, 1 flip, 3 land, 2 lock, 3 push, 1 bump | -27.1 | 0.99 | 0.99 | 0.98 |  |
| 05_west_door | 2 s | 3 pop, 2 flip, 3 land, 1 lock, 2 manual, 5 push, 1 bump | -26.7 | 0.97 | 0.96 | 0.98 |  |
| 05_west_door | 24 s | 4 pop, 3 flip, 7 land, 1 grab, 5 push | -26.3 | 0.95 | 0.92 | 0.89 |  |
| 06_turbine_hall | 2 s | 2 pop, 2 flip, 4 land, 5 push | -28.1 | 0.91 | 0.86 | 1.00 |  |
| 06_turbine_hall | 24 s | 5 pop, 2 flip, 4 land, 1 lock, 3 push | -27.8 | 0.93 | 0.93 | 0.98 |  |
| 07_control_balcony | 2 s | 4 pop, 2 flip, 3 land, 1 lock, 1 push, 1 bump | -26.9 | 0.96 | 0.94 | 0.99 |  |
| 07_control_balcony | 24 s | 1 flip, 2 land, 6 push | -29.0 | 0.99 | 0.99 | 0.97 |  |
| 08_terrace | 2 s | 4 pop, 4 flip, 4 land, 2 manual, 1 bail, 2 push, 2 bump | -27.1 | 0.96 | 0.96 | 0.94 |  |
| 08_terrace | 24 s | 5 pop, 4 flip, 5 land, 1 lock, 1 manual, 4 push | -27.6 | 0.98 | 0.99 | 0.99 |  |
| 09_forecourt | 2 s | 2 pop, 2 flip, 2 land, 1 lock, 1 manual, 1 bail, 4 push | -27.5 | 1.00 | 1.00 | 1.00 |  |
| 09_forecourt | 24 s | 1 pop, 1 flip, 5 land, 2 manual, 5 push, 1 bump | -28.3 | 0.99 | 0.98 | 0.98 |  |
| 10_outfall | 2 s | 4 pop, 3 flip, 3 land, 2 lock, 1 manual, 5 push | -27.2 | 0.99 | 0.99 | 0.99 |  |
| 10_outfall | 24 s | 6 pop, 3 flip, 5 land, 2 lock, 1 push | -27.2 | 0.99 | 0.99 | 0.99 |  |
| 11_channel_west | 2 s | 3 pop, 2 flip, 4 land, 1 manual, 1 grab, 5 push | -27.6 | 0.99 | 0.99 | 0.99 |  |
| 11_channel_west | 24 s | 5 pop, 3 flip, 5 land, 1 manual, 1 grab, 4 push, 1 bump | -28.6 | 0.98 | 0.98 | 0.94 |  |
| 12_crest | 2 s | 5 pop, 2 flip, 3 land, 2 lock, 4 push | -27.7 | 0.87 | 0.93 | 0.91 |  |
| 12_crest | 24 s | 2 pop, 2 flip, 4 land, 3 push | -28.1 | 1.00 | 1.00 | 1.00 |  |
| 13_foot_of_the_haul_road | 2 s | 5 pop, 4 flip, 3 land, 1 lock, 1 manual, 6 push, 3 bump | -27.8 | 0.96 | 0.97 | 0.98 |  |
| 13_foot_of_the_haul_road | 24 s | 3 pop, 3 flip, 5 land, 1 bail, 3 push | -27.6 | 0.92 | 0.94 | 0.98 |  |
| 14_head_of_the_fish_ladder | 2 s | 3 pop, 2 flip, 4 land, 1 lock, 1 grab, 4 push | -26.7 | 0.99 | 1.00 | 1.00 |  |
| 14_head_of_the_fish_ladder | 24 s | 4 pop, 3 flip, 3 land, 1 lock, 4 push, 1 bump | -27.3 | 0.99 | 0.99 | 1.00 |  |
| 15_foot_of_the_towpath | 2 s | 5 pop, 3 flip, 3 land, 2 lock, 6 push | -28.2 | 0.94 | 0.91 | 0.98 |  |
| 15_foot_of_the_towpath | 24 s | 4 pop, 2 flip, 4 land, 2 lock, 2 push, 1 bump | -27.6 | 0.96 | 0.97 | 0.99 |  |
| 16_undercroft | 2 s | 4 pop, 4 flip, 5 land, 4 push, 1 pump | -26.7 | 0.93 | 0.92 | 0.91 |  |
| 16_undercroft | 24 s | 3 pop, 2 flip, 3 land, 1 manual, 3 push, 1 bump | -29.6 | 0.59 | 0.72 | 0.33 |  |
| 17_levee_path | 2 s | 4 pop, 3 flip, 2 land, 1 lock, 1 bail, 4 push, 1 bump | -28.3 | 0.94 | 0.96 | 0.84 |  |
| 17_levee_path | 24 s | 2 pop, 2 flip, 5 land, 1 grab, 4 push | -26.7 | 0.99 | 1.00 | 0.99 |  |
| p00_pump_basin_south_west_corner | 2 s | 2 pop, 3 land, 1 grab, 4 pump | -28.4 | 0.98 | 0.99 | 0.96 |  |
| p02_pump_basin_north_wall | 2 s | 3 pop, 2 land, 1 grab, 3 pump | -30.0 | 0.87 | 0.92 | 0.70 |  |
| p04_pump_east_mouth | 2 s | 2 pop, 3 land, 3 grab, 3 pump | -28.5 | 1.00 | 1.00 | 1.00 |  |
| run_03 | 0.6 s | p04: 5 pop, 2 flip, 4 land, 1 lock, 4 manual, 3 push | -27.9 | 0.93 | 0.92 | 0.96 | 0.23 |
| run_03 | 79.6 s | p06: 1 pop, 3 land, 1 bail, 1 grab, 2 push | -28.8 | 0.99 | 0.99 | 0.98 | 0.76 |
| run_03 | 95.6 s | p09: 4 pop, 3 flip, 4 land, 2 manual, 1 bail, 2 push | -26.8 | 0.96 | 0.98 | 0.90 | 0.73 |
| run_12 | 2.9 s | p10: 3 pop, 2 flip, 3 land, 3 manual, 1 bail, 2 push | -28.5 | 0.98 | 0.97 | 0.99 | 0.70 |
| run_12 | 36.6 s | p01: 6 pop, 3 flip, 7 land, 5 manual, 3 push | -28.0 | 0.80 | 0.67 | 0.93 | 0.37 |
| run_21 | 93.4 s | p03: 1 bail, 8 push | -28.1 | 0.92 | 0.90 | 0.99 | 0.51 |
| run_21 | 103 s | p07: 1 bail, 7 push | -28.5 | 0.89 | 0.94 | 0.97 | 0.69 |
| run_24 | 50.3 s | p08: 5 pop, 3 flip, 4 land, 1 lock, 1 manual, 5 push, 1 bump | -28.5 | 0.71 | 0.80 | 0.68 | 0.28 |
| run_26 | 9.6 s | p02: 4 pop, 4 flip, 5 land, 7 push | -27.7 | 0.72 | 0.83 | 0.87 | 0.51 |
| run_26 | 24.2 s | p05: 3 pop, 3 flip, 2 land, 2 bail, 5 push, 2 bump | -28.2 | 0.92 | 0.93 | 0.99 | 0.33 |

## The others, clip by clip

| side | clip | p real | p game | held real | held game |
|---|---|---|---|---|---|
| game | p01: thps34-pc-c.mp4 @49 s | 0.00 | 0.90 | 0.01 | - |
| game | p02: thps34-pc-c.mp4 @126 s | 0.19 | 0.80 | 0.98 | - |
| game | p03: thps34-pc-b.mp4 @137 s | 0.00 | 0.97 | 0.14 | - |
| game | p04: thps34-pc-a.mp4 @58 s | 0.12 | 0.87 | 0.84 | - |
| game | p05: skater-xl-trailer.mp4 @40 s | 0.01 | 0.69 | 0.01 | - |
| game | p06: thps34-pc-c.mp4 @31 s | 0.00 | 0.98 | 0.06 | - |
| game | p07: thps34-pc-b.mp4 @38 s | 0.00 | 0.90 | 0.02 | - |
| game | p08: thps34-pc-b.mp4 @49 s | 0.02 | 0.97 | 0.76 | - |
| game | p09: thps12-pc-a.mp4 @45 s | 0.00 | 0.99 | 0.64 | - |
| game | p10: thps34-pc-b.mp4 @58 s | 0.01 | 0.92 | 0.23 | - |
| game | skate3-x360-360p.mp4 @0 s | 0.01 | 0.99 | 1.00 | - |
| game | skate3-x360-360p.mp4 @10 s | 0.01 | 0.99 | 0.97 | - |
| game | skate3-x360-360p.mp4 @130 s | 0.00 | 1.00 | 0.01 | - |
| game | skate3-x360-360p.mp4 @140 s | 0.00 | 1.00 | 0.95 | - |
| game | skate3-x360-360p.mp4 @160 s | 0.00 | 1.00 | 0.73 | - |
| game | skate3-x360-360p.mp4 @20 s | 0.05 | 0.95 | 1.00 | - |
| game | thps34-pc-a.mp4 @40 s | 0.00 | 0.99 | 0.71 | - |
| game | thrasher-ps1.mp4 @0 s | 0.00 | 0.99 | 0.28 | - |
| tape | raw-element-spain-2008.mp4 @0 s | 1.00 | 0.00 | 1.00 | 0.00 |
| tape | raw-element-spain-2008.mp4 @125 s | 0.99 | 0.01 | 0.98 | 0.01 |
| tape | raw-element-spain-2008.mp4 @145 s | 0.99 | 0.01 | 0.98 | 0.01 |
| tape | raw-element-spain-2008.mp4 @175 s | 0.99 | 0.01 | 0.98 | 0.01 |
| tape | raw-hi8-late90s-a.mp4 @0 s | 0.92 | 0.06 | 0.59 | 0.30 |
| tape | raw-hi8-late90s-a.mp4 @100 s | 0.99 | 0.01 | 0.97 | 0.03 |
| tape | raw-hi8-late90s-a.mp4 @120 s | 0.99 | 0.01 | 0.99 | 0.01 |
| tape | raw-hi8-late90s-a.mp4 @165 s | 1.00 | 0.00 | 0.98 | 0.01 |
| tape | raw-hi8-late90s-a.mp4 @200 s | 0.99 | 0.01 | 0.99 | 0.01 |
| tape | raw-hi8-late90s-b.mp4 @0 s | 0.98 | 0.01 | 0.69 | 0.06 |
| tape | raw-hi8-late90s-b.mp4 @30 s | 0.98 | 0.02 | 0.92 | 0.07 |
| tape | raw-hi8-late90s-b.mp4 @65 s | 1.00 | 0.00 | 0.99 | 0.01 |
| tape | raw-mayhem-2021.mp4 @115 s | 0.94 | 0.04 | 0.59 | 0.32 |
| tape | raw-mayhem-2021.mp4 @175 s | 0.97 | 0.03 | 0.91 | 0.09 |
| tape | raw-mayhem-2021.mp4 @40 s | 0.97 | 0.03 | 0.79 | 0.20 |
| tape | raw-mayhem-2021.mp4 @60 s | 0.93 | 0.07 | 0.61 | 0.38 |

## Single kinds, as they sound in the game

0.9 s around the moment (real single events of other people's: 87 % recognised, research/listening_model.md), at most 6 of a kind, spread over the runs.

| kind | heard | with music: p middle | over 0.5 | without music: p middle | over 0.5 | held, without music: middle |
|---|---|---|---|---|---|---|
| pop | 6 | 0.72 | 67% | 0.81 | 67% | 0.80 |
| land, flat | 6 | 0.71 | 83% | 0.75 | 67% | 0.70 |
| land, transition | 6 | 0.64 | 83% | 0.89 | 100% | 0.67 |
| lock on metal | 6 | 0.49 | 33% | 0.80 | 83% | 0.87 |
| lock on stone | 6 | 0.55 | 50% | 0.71 | 83% | 0.86 |
| grind, metal | 2 | 0.92 | 100% | 0.95 | 100% | 0.92 |
| grind, stone | 6 | 0.54 | 50% | 0.60 | 50% | 0.74 |
| slide, metal | 2 | 0.47 | 0% | 0.59 | 100% | 0.46 |
| slide, stone | 4 | 0.28 | 0% | 0.42 | 25% | 0.63 |
| grind, coping | 4 | 0.22 | 25% | 0.77 | 75% | 0.90 |
| catch | 6 | 0.58 | 50% | 0.85 | 67% | 0.85 |
| push | 6 | 0.41 | 17% | 0.81 | 67% | 0.83 |
| powerslide | 1 | 0.19 | 0% | 0.46 | 0% | 0.61 |
| bump | 6 | 0.70 | 67% | 0.96 | 100% | 0.92 |
| rolling: smooth | 6 | 0.13 | 33% | 0.24 | 17% | 0.27 |
| rolling: concrete | 6 | 0.23 | 17% | 0.33 | 50% | 0.37 |
| rolling: brick | 5 | 0.27 | 20% | 0.55 | 60% | 0.48 |
| rolling: granite | 1 | 0.66 | 100% | 0.88 | 100% | 0.70 |
| fall | 6 | 0.84 | 83% | 0.88 | 83% | 0.74 |

## The same moments before and now

0.9 s each, without music, the same moment of the same run in the render of before and in the one of now (`tools/audio/paired_kinds.py`): what changed is the sound, not the windows.

| kind | moments | before, middle | now, middle | difference, mean | difference, middle |
|---|---|---|---|---|---|
| pop | 10 | 0.45 | 0.54 | +0.10 | +0.11 |
| lock on stone | 6 | 0.82 | 0.89 | +0.04 | -0.01 |
| slide, stone | 2 | 0.42 | 0.41 | -0.01 | -0.01 |
| fall | 10 | 0.89 | 0.88 | -0.04 | +0.00 |
| push | 10 | 0.63 | 0.75 | +0.06 | +0.05 |
| catch | 10 | 0.72 | 0.78 | +0.01 | -0.03 |
| land, flat | 10 | 0.62 | 0.60 | +0.07 | +0.09 |
| lock on metal | 1 | 0.30 | 0.89 | +0.58 | +0.58 |
| grind, coping | 1 | 0.28 | 0.50 | +0.22 | +0.22 |
| grind, stone | 1 | 0.35 | 0.06 | -0.29 | -0.29 |
| bump | 10 | 0.46 | 0.53 | -0.03 | +0.09 |
| powerslide | 1 | 0.46 | 0.81 | +0.35 | +0.35 |
| rolling: smooth | 3 | 0.15 | 0.08 | -0.13 | -0.07 |
| land, transition | 7 | 0.52 | 0.66 | +0.06 | +0.05 |
| rolling: brick | 1 | 0.88 | 0.99 | +0.12 | +0.12 |
| rolling: concrete | 1 | 0.61 | 0.93 | +0.31 | +0.31 |

## Heard once more: the sound as it is now (two takes of cruiser wheels and two of smooth ground out; wheels as bright as in films of real skating). Rendered live, without a window; the tracks of the radio are others

| run | from | music on: first | then | music off: first | then |
|---|---|---|---|---|---|
| 00_start | 2 s | 0.99 | 1.00 | 1.00 | 0.99 |
| 00_start | 24 s | 0.80 | 0.99 | 0.80 | 0.99 |
| 01_head_of_the_steps | 2 s | 0.98 | 0.99 | 0.99 | 1.00 |
| 01_head_of_the_steps | 24 s | 0.85 | 0.91 | 0.60 | 0.94 |
| 02_the_wave | 2 s | 0.98 | 0.99 | 0.98 | 0.99 |
| 02_the_wave | 24 s | 0.99 | 0.98 | 0.99 | 0.99 |
| 03_basin_rim | 2 s | 0.99 | 1.00 | 1.00 | 1.00 |
| 03_basin_rim | 24 s | 0.87 | 0.94 | 0.91 | 0.94 |
| 04_basin_floor | 2 s | 0.99 | 1.00 | 0.99 | 1.00 |
| 04_basin_floor | 24 s | 0.99 | 0.99 | 0.98 | 1.00 |
| 05_west_door | 2 s | 0.97 | 0.95 | 0.98 | 0.99 |
| 05_west_door | 24 s | 0.95 | 0.97 | 0.89 | 0.99 |
| 06_turbine_hall | 2 s | 0.91 | 0.95 | 1.00 | 0.95 |
| 06_turbine_hall | 24 s | 0.93 | 0.93 | 0.98 | 0.99 |
| 07_control_balcony | 2 s | 0.96 | 1.00 | 0.99 | 1.00 |
| 07_control_balcony | 24 s | 0.99 | 1.00 | 0.97 | 1.00 |
| 08_terrace | 2 s | 0.96 | 1.00 | 0.94 | 0.99 |
| 08_terrace | 24 s | 0.98 | 1.00 | 0.99 | 1.00 |
| 09_forecourt | 2 s | 1.00 | 1.00 | 1.00 | 1.00 |
| 09_forecourt | 24 s | 0.99 | 1.00 | 0.98 | 1.00 |
| 10_outfall | 2 s | 0.99 | 0.99 | 0.99 | 1.00 |
| 10_outfall | 24 s | 0.99 | 1.00 | 0.99 | 1.00 |
| 11_channel_west | 2 s | 0.99 | 0.99 | 0.99 | 0.99 |
| 11_channel_west | 24 s | 0.98 | 0.99 | 0.94 | 0.99 |
| 12_crest | 2 s | 0.87 | 0.97 | 0.91 | 0.99 |
| 12_crest | 24 s | 1.00 | 0.97 | 1.00 | 1.00 |
| 13_foot_of_the_haul_road | 2 s | 0.96 | 0.98 | 0.98 | 0.99 |
| 13_foot_of_the_haul_road | 24 s | 0.92 | 0.99 | 0.98 | 1.00 |
| 14_head_of_the_fish_ladder | 2 s | 0.99 | 1.00 | 1.00 | 1.00 |
| 14_head_of_the_fish_ladder | 24 s | 0.99 | 1.00 | 1.00 | 1.00 |
| 15_foot_of_the_towpath | 2 s | 0.94 | 0.89 | 0.98 | 0.94 |
| 15_foot_of_the_towpath | 24 s | 0.96 | 1.00 | 0.99 | 1.00 |
| 16_undercroft | 2 s | 0.93 | 0.99 | 0.91 | 0.99 |
| 16_undercroft | 24 s | 0.59 | 0.96 | 0.33 | 0.97 |
| 17_levee_path | 2 s | 0.94 | 0.95 | 0.84 | 0.96 |
| 17_levee_path | 24 s | 0.99 | 0.99 | 0.99 | 0.99 |
| p00_pump_basin_south_west_corner | 2 s | 0.98 | 0.99 | 0.96 | 0.99 |
| p01_pump_basin_hip | 2 s | - | 0.95 | - | 0.98 |
| p02_pump_basin_north_wall | 2 s | 0.87 | 0.98 | 0.70 | 0.98 |
| p03_pump_basin_north_east_corner | 2 s | - | 0.99 | - | 0.98 |
| p04_pump_east_mouth | 2 s | 1.00 | 0.99 | 1.00 | 0.99 |
| p05_pump_gate_pier | 2 s | - | 0.70 | - | 0.67 |
| run_03 | 0.6 s | 0.93 | 0.93 | 0.96 | 0.94 |
| run_03 | 79.6 s | 0.99 | 0.98 | 0.98 | 0.99 |
| run_03 | 95.6 s | 0.96 | 0.97 | 0.90 | 0.98 |
| run_12 | 2.9 s | 0.98 | 0.97 | 0.99 | 1.00 |
| run_12 | 36.6 s | 0.80 | 0.84 | 0.93 | 0.94 |
| run_21 | 93.4 s | 0.92 | 0.99 | 0.99 | 0.99 |
| run_21 | 103 s | 0.89 | 0.99 | 0.97 | 0.99 |
| run_24 | 50.3 s | 0.71 | 0.80 | 0.68 | 0.94 |
| run_26 | 9.6 s | 0.72 | 0.93 | 0.87 | 0.81 |
| run_26 | 24.2 s | 0.92 | 0.99 | 0.99 | 0.99 |
| middle of the 49 heard both times | | 0.96 | 0.99 | 0.98 | 0.99 |
| lowest of them | | 0.59 | 0.80 | 0.33 | 0.81 |
| all 52: middle, lowest, under 0.5 | | | 0.99, 0.70, 0 | | 0.99, 0.67, 0 |

| single kind (0.9 s), middle | music on: first | then | music off: first | then |
|---|---|---|---|---|
| pop | 0.72 | 0.93 | 0.81 | 0.98 |
| land, flat | 0.71 | 0.60 | 0.75 | 0.75 |
| land, transition | 0.64 | 0.43 | 0.89 | 0.72 |
| lock on metal | 0.49 | 0.67 | 0.80 | 0.70 |
| lock on stone | 0.55 | 0.80 | 0.71 | 0.87 |
| grind, metal | 0.92 | 0.82 | 0.95 | 0.84 |
| grind, stone | 0.54 | 0.51 | 0.60 | 0.90 |
| slide, metal | 0.47 | 0.76 | 0.59 | 0.85 |
| slide, stone | 0.28 | 0.89 | 0.42 | 0.93 |
| grind, coping | 0.22 | 0.54 | 0.77 | 0.79 |
| catch | 0.58 | 0.63 | 0.85 | 0.71 |
| push | 0.41 | 0.54 | 0.81 | 0.83 |
| powerslide | 0.19 | 0.49 | 0.46 | 0.43 |
| bump | 0.70 | 0.58 | 0.96 | 0.62 |
| rolling: smooth | 0.13 | 0.79 | 0.24 | 0.91 |
| rolling: concrete | 0.23 | 0.53 | 0.33 | 0.62 |
| rolling: brick | 0.27 | 0.74 | 0.55 | 0.95 |
| rolling: granite | 0.66 | 0.77 | 0.88 | 0.67 |
| fall | 0.84 | 0.28 | 0.88 | 0.79 |

## Heard once more: the five critic runs as exact films (drawn without a window, every event to the picture; everything 2 dB up with the limiter)

| run | from | music on: first | then | music off: first | then |
|---|---|---|---|---|---|
| run_03 | 0.6 s | 0.93 | 0.94 | 0.96 | 0.97 |
| run_03 | 79.6 s | 0.99 | 0.95 | 0.98 | 0.98 |
| run_03 | 95.6 s | 0.96 | 0.99 | 0.90 | 1.00 |
| run_12 | 2.9 s | 0.98 | 0.98 | 0.99 | 0.97 |
| run_12 | 36.6 s | 0.80 | 0.88 | 0.93 | 0.94 |
| run_21 | 93.4 s | 0.92 | 0.97 | 0.99 | 1.00 |
| run_21 | 103 s | 0.89 | 0.82 | 0.97 | 0.98 |
| run_24 | 50.3 s | 0.71 | 0.44 | 0.68 | 0.80 |
| run_26 | 9.6 s | 0.72 | 0.94 | 0.87 | 0.86 |
| run_26 | 24.2 s | 0.92 | 1.00 | 0.99 | 0.99 |
| middle of the 10 heard both times | | 0.92 | 0.95 | 0.97 | 0.97 |
| lowest of them | | 0.71 | 0.44 | 0.68 | 0.80 |
| all 10: middle, lowest, under 0.5 | | | 0.95, 0.44, 1 | | 0.97, 0.80, 0 |

| single kind (0.9 s), middle | music on: first | then | music off: first | then |
|---|---|---|---|---|
| pop | 0.72 | 0.25 | 0.81 | 0.57 |
| land, flat | 0.71 | 0.57 | 0.75 | 0.86 |
| land, transition | 0.64 | 0.63 | 0.89 | 0.77 |
| lock on metal | 0.49 | 0.82 | 0.80 | 0.89 |
| lock on stone | 0.55 | 0.60 | 0.71 | 0.89 |
| grind, stone | 0.54 | 0.01 | 0.60 | 0.06 |
| slide, stone | 0.28 | 0.33 | 0.42 | 0.41 |
| grind, coping | 0.22 | 0.23 | 0.77 | 0.50 |
| catch | 0.58 | 0.64 | 0.85 | 0.89 |
| push | 0.41 | 0.63 | 0.81 | 0.71 |
| powerslide | 0.19 | 0.52 | 0.46 | 0.81 |
| bump | 0.70 | 0.43 | 0.96 | 0.63 |
| rolling: smooth | 0.13 | 0.03 | 0.24 | 0.08 |
| rolling: concrete | 0.23 | 0.35 | 0.33 | 0.93 |
| rolling: brick | 0.27 | 0.97 | 0.55 | 0.99 |
| fall | 0.84 | 0.64 | 0.88 | 0.94 |

## Levels beside films of real skating

dB, the middle of all that were measured (10 to 90 % of them, how many). Films: `tools/audio/real_events.py` (refs/clips, study only); ours, as heard with music:
`tools/audio/mix_check.py films DIR --json FILE`. Bands: how far the same moment stands over the wheels in that band.

| | real films | ours before | ours now |
|---|---|---|---|
| a pop over the wheels before it | 18.8 (5.0 to 24.2, 21) | 9.0 (6.2 to 13.4, 96) | 17.0 (13.6 to 20.8, 96) |
| a landing over what is heard in the air | 22.3 (14.2 to 25.4, 24) | 4.2 (2.2 to 8.4, 101) | 19.8 (15.6 to 22.8, 101) |
| a landing over the wheels before the jump | 24.3 (14.9 to 28.2, 18) | 3.7 (1.9 to 7.4, 68) | 17.5 (13.1 to 21.3, 68) |
| a landing over the wheels after it | 19.0 (7.6 to 26.8, 24) | 4.3 (1.9 to 7.8, 63) | 18.0 (12.7 to 21.2, 63) |
| a lock over the air before it | 19.1 (14.9 to 20.3, 5) | 7.2 (4.7 to 10.1, 5) | 16.7 (14.9 to 17.1, 5) |
| a grind over the wheels | 1.7 (-0.5 to 11.1, 5) | 2.9 (0.7 to 9.7, 5) | 4.9 (3.4 to 6.3, 5) |
| how far it falls when the wheels leave the ground | 2.1 (-3.8 to 5.5, 18) | 2.3 (0.5 to 4.1, 68) | 5.8 (2.2 to 8.4, 68) |
| a push over the wheels | 3.1 (2.9 to 5.5, 3) | 3.9 (2.0 to 6.6, 96) | 6.8 (3.2 to 10.2, 96) |
| a pop, 1.2 to 4 kHz | 27.2 (12.0 to 32.1, 21) | 13.0 (9.1 to 22.3, 78) | 23.1 (18.1 to 29.3, 78) |
| a pop, 4 to 11 kHz | 31.4 (14.0 to 34.9, 21) | 15.7 (7.7 to 20.0, 78) | 24.4 (16.4 to 32.9, 78) |
| a landing, 1.2 to 4 kHz | 27.9 (21.2 to 36.2, 18) | 6.1 (1.9 to 14.0, 68) | 21.3 (17.9 to 29.5, 68) |
| a landing, 4 to 11 kHz | 30.5 (23.0 to 36.6, 18) | 6.2 (3.2 to 12.8, 68) | 21.4 (15.2 to 29.0, 68) |
| a grind, 1.2 to 4 kHz | 7.1 (2.8 to 15.3, 5) | 4.3 (3.7 to 13.7, 5) | 11.0 (9.2 to 12.1, 5) |
| a grind, 4 to 11 kHz | 8.1 (6.5 to 15.3, 5) | 5.5 (3.3 to 14.2, 5) | 12.8 (9.6 to 13.5, 5) |
| the wheels, 1.2 to 4 kHz against all of their sound | -11.2 (-14.4 to -8.8, 21) | -10.0 (-15.1 to -7.9, 78) | -11.5 (-16.2 to -9.1, 78) |
| the wheels, 4 to 11 kHz against all of their sound | -21.3 (-32.9 to -15.5, 21) | -18.3 (-21.2 to -15.6, 78) | -19.6 (-24.6 to -16.2, 78) |
| everything, LUFS | | -25.6 | -26.1 |
| the skating alone (before the volume settings), LUFS | | -29.4 | -26.7 |
| the place alone (before the volume settings), LUFS | | -43.2 | -39.0 |
| the music alone (before the volume settings), LUFS | | -20.5 | -31.4 |
