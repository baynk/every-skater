# Measured from real footage

Made by `tools/track/measures.py` from the fits behind `research/track/*.json`. Do not edit by hand.

Each cell is the mean, with the smallest and largest in brackets when there is more than one example. Times are in seconds (24 to 30 pictures a second, so one event can be off by about 0.02 to 0.04 s; photo bursts (`tok_*`, `nis*`, `rus_*`, `oda_*`) have 10 a second: 0.05 s). A segment with a star is openly licensed. Elbows and hands are left out at an event whose picture, or either picture round it, does not show that arm (below 0.3 in `joint_conf`, or told by eye). Segments graded C give timings only. Heights are for a 1.78 m person. Hip height is the height of the hip joints above the deck over the same height when standing straight. Knee, hip and elbow angles: 180 = straight. Lean to toes: + is towards the toe side. Lean to nose: + is forwards. Shoulders and hips against the board: 0 = in line with it (left side towards the nose), + = chest opened towards the nose. Board pitch: + = nose up.

## ride

From: may_relax_goofy (A), may_lip_dropin (B), may_pump_roll (B), ele_rail_ollie (A), kickflip_c* (A), ele_white_kfout (B), shoveit_c* (B), kenya_manual* (B), pa2_easy* (B), man_easy* (B), rus_easy* (B), oda_flip* (B), rus_heel* (B)

| | relaxed | rollaway |
|---|---|---|
| hip height (of standing) | 0.94 (0.81 to 1.00) | 0.93 (0.82 to 1.01) |
| front knee | 139 (108 to 169) | 139 (97 to 166) |
| back knee | 138 (95 to 171) | 140 (106 to 173) |
| lean to toes | 18 (-4 to 35) | 11 (-5 to 29) |
| lean to nose | 14 (-3 to 38) | 14 (-14 to 29) |
| shoulders vs board | 23 (-5 to 42) | 35 (-16 to 81) |
| hips vs board | 18 (-17 to 44) | 36 (11 to 69) |
| front elbow | 141 (116 to 155) | 121 (76 to 166) |
| back elbow | 134 (108 to 161) | 132 (111 to 154) |
| front hand over hips (m) | -0.13 (-0.27 to -0.01) | -0.06 (-0.20 to 0.06) |
| back hand over hips (m) | -0.05 (-0.20 to 0.07) | 0.01 (-0.25 to 0.43) |
| head pitch | -37 (-71 to 21) | -39 (-65 to -11) |
| board pitch | 0 (-0 to 2) | -0 (-0 to 0) |

Examples per event: relaxed 11, rollaway 5

## ride_fakie

From: ele_man_land (B)

| | relaxed |
|---|---|
| hip height (of standing) | 1.00 |
| front knee | 169 |
| back knee | 173 |
| lean to toes | -1 |
| lean to nose | -3 |
| shoulders vs board | -25 |
| hips vs board | -28 |
| front elbow | 131 |
| back elbow | 165 |
| front hand over hips (m) | 0.01 |
| back hand over hips (m) | -0.10 |
| head pitch | -13 |
| board pitch | -0 |

Examples per event: relaxed 1

## push

From: kenya_push* (A), ele_rail_push (B), par_push2* (B), h8_push3 (C), iso_push* (B), rus_360shove* (B), pa2_push* (B), dp_push* (B), rus_5050* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| foot on ground | 0.22 | 0.17 | 0.36 | 9 |
| toe off to furthest back/recover | 0.17 | 0.05 | 0.28 | 8 |
| pass the board to plant | 0.15 | 0.15 | 0.15 | 1 |
| toe off to foot back on board | 0.46 | 0.40 | 0.57 | 4 |
| foot on ground (second push) | 0.26 | 0.24 | 0.28 | 2 |
| plant to next plant | 0.73 | 0.66 | 0.80 | 2 |

| | push_pass | push_plant | push_toe_off | push_recover | push_foot_on | push_plant2 | push_toe_off2 |
|---|---|---|---|---|---|---|---|
| hip height (of standing) | 0.86 | 0.87 (0.82 to 0.93) | 0.78 (0.67 to 0.86) | 0.85 (0.77 to 0.89) | 0.96 (0.94 to 0.97) | 0.89 (0.83 to 0.94) | 0.77 (0.76 to 0.79) |
| front knee | 132 | 128 (113 to 146) | 111 (81 to 144) | 124 (102 to 154) | 138 (132 to 143) | 145 (137 to 154) | 126 (97 to 155) |
| back knee | 114 | 145 (135 to 168) | 151 (123 to 173) | 109 (83 to 140) | 137 (128 to 148) | 153 (153 to 154) | 157 (142 to 171) |
| lean to toes | 9 | 6 (-15 to 17) | -0 (-22 to 27) | -1 (-23 to 28) | 16 (2 to 42) | -6 | 3 |
| lean to nose | 29 | 36 (19 to 55) | 35 (21 to 52) | 33 (18 to 47) | 23 (-1 to 56) | 30 | 36 |
| shoulders vs board | 47 | 77 (41 to 102) | 93 (63 to 114) | 83 (54 to 116) | 55 (41 to 63) | 80 | 104 |
| hips vs board | 69 | 67 (47 to 86) | 66 (43 to 88) | 62 (31 to 90) | 40 (31 to 52) | 79 (77 to 80) | 71 (48 to 93) |
| front elbow | 141 | 130 (117 to 142) | 103 (79 to 130) | 109 (77 to 141) | 135 (127 to 141) | 128 | 108 |
| back elbow | 111 | 124 (113 to 141) | 118 (66 to 167) | 120 (72 to 159) | 114 (83 to 137) | 102 | 88 |
| front hand over hips (m) | -0.16 | -0.17 (-0.27 to -0.07) | 0.01 (-0.09 to 0.11) | -0.03 (-0.12 to 0.17) | -0.15 (-0.40 to 0.02) | -0.21 | -0.05 |
| back hand over hips (m) | -0.00 | -0.11 (-0.15 to -0.06) | 0.07 (-0.11 to 0.25) | 0.06 (-0.08 to 0.27) | 0.01 (-0.23 to 0.13) | 0.25 | 0.06 |
| head pitch | -72 | -45 (-70 to 5) | -39 (-54 to -24) | -37 (-55 to -23) | -37 (-52 to -27) | -8 | -52 |
| board pitch | -0 | 0 (-0 to 0) | 0 (-0 to 0) | 0 (-0 to 2) | 5 (0 to 14) | -0 (-0 to 0) | -0 (-1 to 0) |
| pushing foot along travel from board middle (m) | 0.04 | -0.19 (-0.36 to 0.03) | -0.74 (-0.94 to -0.49) | -0.55 (-0.74 to -0.24) | -0.26 (-0.30 to -0.22) | 0.02 (-0.06 to 0.10) | -0.80 (-0.82 to -0.78) |
| pushing foot to the right (m) | 0.07 | 0.13 (-0.02 to 0.31) | 0.21 (-0.12 to 0.51) | 0.10 (-0.19 to 0.50) | 0.02 (-0.04 to 0.06) | 0.18 (0.08 to 0.28) | 0.18 (-0.02 to 0.37) |

Examples per event: push_pass 1, push_plant 8, push_toe_off 8, push_recover 7, push_foot_on 3, push_plant2 2, push_toe_off2 2

## crouch

From: ollie_c1* (A), ollie_c2* (A), kickflip_c* (A), shoveit_c* (B), par_static_ledge* (B), ele_ledge_man (A), ele_rail_ollie (A), ele_tailslide (B), ele_white_man (B), kenya_manual* (B), par_barrel1* (B), par_barrel2* (A), may_boardslide (A), may_boardslide2 (B), rus_kf50* (B), gos_tre* (B), gos_heel* (B), gos_fsflip* (B), gos_bsflip* (B), gos_fs180* (B), gos_fs180b* (B), gos_bs180rev* (B), gos_3shove* (B), gos_rev* (B), gos_indy* (B), man_vkf* (B), man_kf* (B), man_sketchy* (B), man_side* (B), tok_a* (B), tok_c_in* (B), oda_crook* (B), brc_stair_kf* (B), high_ollie* (B), pa2_flip* (A), pa2_fsnose* (B), ilo_hm* (B), ilo_h3* (B), gos_fbs180* (B), man_step* (B), nis5_heel* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| lowest to start of extension | 0.15 | 0.04 | 0.25 | 40 |
| extension to pop | 0.19 | 0.10 | 0.27 | 40 |
| lowest to pop | 0.34 | 0.20 | 0.50 | 41 |
| start of crouch to lowest | 0.54 | 0.43 | 0.63 | 4 |

| | crouch_low | extend_start | pop | crouch_start |
|---|---|---|---|---|
| hip height (of standing) | 0.62 (0.43 to 0.78) | 0.68 (0.53 to 0.81) | 0.91 (0.81 to 1.06) | 0.95 (0.89 to 1.02) |
| front knee | 73 (51 to 100) | 82 (55 to 112) | 109 (83 to 144) | 131 (120 to 159) |
| back knee | 69 (44 to 98) | 78 (53 to 99) | 138 (82 to 173) | 137 (111 to 163) |
| lean to toes | 42 (-25 to 69) | 34 (-12 to 57) | 20 (-10 to 53) | 30 (7 to 44) |
| lean to nose | 19 (-46 to 58) | 13 (-28 to 45) | 6 (-29 to 34) | 26 (25 to 26) |
| shoulders vs board | 25 (-65 to 118) | 24 (-43 to 109) | 24 (-59 to 89) | 40 (5 to 94) |
| hips vs board | 22 (-52 to 113) | 20 (-37 to 110) | 19 (-45 to 83) | 35 (5 to 79) |
| front elbow | 144 (103 to 164) | 136 (92 to 173) | 121 (31 to 172) | 143 (126 to 154) |
| back elbow | 139 (61 to 168) | 132 (76 to 170) | 114 (34 to 178) | 132 (107 to 162) |
| front hand over hips (m) | -0.25 (-0.37 to -0.12) | -0.12 (-0.33 to 0.05) | 0.42 (-0.04 to 0.81) | -0.15 (-0.28 to -0.05) |
| back hand over hips (m) | -0.21 (-0.35 to 0.17) | -0.12 (-0.32 to 0.32) | 0.44 (-0.19 to 0.78) | -0.17 (-0.25 to -0.04) |
| head pitch | -45 (-79 to -10) | -45 (-88 to -11) | -52 (-82 to -11) | -42 (-69 to -14) |
| board pitch | 0 (-1 to 2) | 0 (-1 to 2) | 14 (-33 to 47) | 1 (0 to 2) |

Examples per event: crouch_low 41, extend_start 40, pop 41, crouch_start 4

## ollie

From: ollie_c1* (A), ollie_c2* (A), par_barrel1* (B), par_barrel2* (A), ele_ledge_man (A), ele_white_man (B), ele_rail_ollie (A), high_ollie* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| pop to apex | 0.22 | 0.15 | 0.27 | 8 |
| apex to touchdown | 0.23 | 0.17 | 0.28 | 4 |
| pop to touchdown on flat | 0.47 | 0.44 | 0.54 | 4 |
| pop to wheels off | 0.04 | 0.03 | 0.05 | 5 |
| pop to touchdown on something higher | 0.32 | 0.22 | 0.43 | 3 |

| | pop | apex | touchdown | wheels_off | touch_up |
|---|---|---|---|---|---|
| hip height (of standing) | 0.90 (0.82 to 1.01) | 0.71 (0.57 to 0.88) | 0.89 (0.82 to 0.98) | 0.91 (0.80 to 1.00) | 0.84 (0.74 to 1.02) |
| front knee | 106 (83 to 135) | 74 (65 to 87) | 134 (118 to 170) | 95 (67 to 124) | 113 (82 to 155) |
| back knee | 145 (108 to 173) | 90 (48 to 134) | 115 (92 to 145) | 155 (121 to 173) | 115 (103 to 134) |
| lean to toes | 21 (1 to 30) | 41 (-2 to 66) | 41 (27 to 55) | 20 (-0 to 35) | 22 (-5 to 50) |
| lean to nose | 10 (-11 to 19) | 16 (-10 to 45) | 8 (-16 to 18) | 5 (-10 to 12) | 1 (-9 to 19) |
| shoulders vs board | 39 (14 to 74) | 21 (0 to 47) | -7 (-56 to 24) | 31 (4 to 77) | 19 (14 to 23) |
| hips vs board | 33 (9 to 51) | 5 (-38 to 35) | -1 (-43 to 15) | 20 (2 to 54) | 14 (9 to 20) |
| front elbow | 126 (79 to 164) | 138 (64 to 172) | 149 (132 to 166) | 148 (118 to 173) | 119 (47 to 158) |
| back elbow | 111 (48 to 170) | 127 (91 to 165) | 121 (91 to 165) | 111 (94 to 129) | 107 (91 to 123) |
| front hand over hips (m) | 0.49 (0.42 to 0.58) | 0.20 (-0.15 to 0.44) | 0.02 (-0.17 to 0.29) | 0.59 (0.41 to 0.82) | 0.07 (-0.00 to 0.17) |
| back hand over hips (m) | 0.50 (0.35 to 0.78) | 0.24 (-0.33 to 0.65) | 0.18 (-0.33 to 0.77) | 0.62 (0.57 to 0.76) | 0.35 (0.31 to 0.40) |
| head pitch | -50 (-73 to -11) | -57 (-78 to -15) | -67 (-72 to -58) | -49 (-69 to -7) | -41 (-62 to -2) |
| board pitch | 18 (4 to 34) | 19 (2 to 39) | -4 (-9 to -1) | 28 (13 to 42) | 4 (-17 to 14) |
| board height over rolling (m, static cameras) | 0.06 (0.03 to 0.12) | 0.49 (0.36 to 0.60) | 0.02 (-0.01 to 0.03) | 0.10 (0.06 to 0.14) |  |

Examples per event: pop 8, apex 8, touchdown 4, wheels_off 5, touch_up 3

## kickflip

From: kickflip_c* (A), may_white_kf50 (B), ele_white_kfout (B), brc_stair_kf* (B), rus_kf50* (B), tok_a* (B), gos_fall* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| lowest to pop | 0.36 | 0.25 | 0.48 | 4 |
| pop to both feet off | 0.06 | 0.03 | 0.08 | 7 |
| pop to apex | 0.24 | 0.18 | 0.27 | 7 |
| pop to catch | 0.40 | 0.33 | 0.45 | 7 |
| catch to touchdown | 0.11 | 0.08 | 0.13 | 3 |
| pop to touchdown | 0.50 | 0.48 | 0.53 | 3 |
| pop to lock-in on fence | 0.47 | 0.41 | 0.51 | 3 |
| pop to touchdown down stairs | 0.79 | 0.79 | 0.79 | 1 |

| | crouch_low | pop | feet_off | apex | catch | touchdown | touch_up | touch_down |
|---|---|---|---|---|---|---|---|---|
| hip height (of standing) | 0.59 (0.48 to 0.67) | 0.85 (0.73 to 0.96) | 0.85 (0.63 to 0.99) | 0.82 (0.59 to 0.93) | 0.78 (0.53 to 0.97) | 0.82 (0.74 to 0.92) | 0.85 (0.66 to 0.97) | 0.99 |
| front knee | 67 (51 to 82) | 108 (95 to 128) | 97 (78 to 126) | 93 (46 to 134) | 112 (71 to 151) | 107 (79 to 136) | 144 (101 to 167) | 146 |
| back knee | 62 (46 to 77) | 128 (87 to 160) | 131 (76 to 166) | 71 (43 to 146) | 89 (54 to 147) | 107 (94 to 127) | 117 (79 to 152) | 155 |
| lean to toes | 31 (13 to 54) | 19 (10 to 38) | 18 (9 to 41) | 27 (9 to 65) | 30 (4 to 65) | 25 (4 to 54) | 23 (7 to 52) | 9 |
| lean to nose | 36 (27 to 58) | 14 (-10 to 31) | 15 (-14 to 36) | 26 (-16 to 54) | 25 (-25 to 52) | 31 (18 to 57) | 6 (-28 to 25) | 11 |
| shoulders vs board | 47 (36 to 61) | 49 (30 to 122) | 49 (19 to 119) | 33 (-49 to 70) | 23 (-14 to 52) | 34 (21 to 49) | 14 (-12 to 33) | 53 |
| hips vs board | 44 (19 to 68) | 42 (11 to 98) | 42 (13 to 98) | 24 (-70 to 77) | 18 (-47 to 71) | 25 (23 to 27) | 8 (-20 to 22) | 25 |
| front elbow | 142 (111 to 160) | 100 (31 to 135) | 114 (19 to 168) | 127 (72 to 164) | 123 (73 to 175) | 105 (89 to 121) | 123 (100 to 137) | 127 |
| back elbow | 115 (112 to 118) | 138 (66 to 170) | 136 (68 to 171) | 119 (57 to 166) | 110 (80 to 155) | 139 (125 to 154) | 104 (81 to 143) |  |
| front hand over hips (m) | -0.27 (-0.36 to -0.20) | 0.36 (0.21 to 0.63) | 0.43 (0.18 to 0.73) | 0.09 (-0.15 to 0.32) | 0.11 (-0.27 to 0.38) | 0.02 (-0.38 to 0.42) | 0.29 (0.22 to 0.40) | 0.39 |
| back hand over hips (m) | -0.09 (-0.25 to 0.07) | 0.41 (-0.07 to 0.64) | 0.50 (0.01 to 0.76) | 0.31 (-0.16 to 0.79) | 0.38 (-0.23 to 0.71) | 0.51 (0.45 to 0.59) | 0.44 (0.10 to 0.61) |  |
| head pitch | -38 (-48 to -32) | -59 (-82 to -45) | -59 (-76 to -45) | -63 (-89 to -42) | -54 (-65 to -28) | -49 (-59 to -42) | -47 (-55 to -35) | -70 |
| board pitch | -0 (-0 to -0) | 10 (-16 to 34) | 20 (-21 to 54) | 0 (-30 to 15) | -4 (-14 to 1) | 0 (0 to 1) | -10 (-20 to -0) |  |
| board height over rolling (m, static cameras) | -0.01 | 0.03 | 0.20 | 0.31 | 0.27 | 0.01 |  |  |

Examples per event: crouch_low 4, pop 7, feet_off 7, apex 7, catch 7, touchdown 3, touch_up 3, touch_down 1

## shoveit

From: shoveit_c* (B), gos_rev* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| lowest to pop | 0.36 | 0.34 | 0.38 | 2 |
| pop to apex | 0.17 | 0.15 | 0.18 | 2 |
| pop to front foot catch | 0.31 | 0.30 | 0.32 | 2 |
| pop to touchdown | 0.36 | 0.35 | 0.38 | 2 |
| touchdown to back foot on | 0.06 | 0.06 | 0.06 | 1 |
| touchdown to lowest | 0.20 | 0.20 | 0.20 | 1 |
| lowest to upright | 0.40 | 0.40 | 0.40 | 1 |

| | crouch_low | pop | feet_off | apex | catch | touchdown | back_foot_on | low | upright |
|---|---|---|---|---|---|---|---|---|---|
| hip height (of standing) | 0.73 (0.73 to 0.74) | 0.97 (0.93 to 1.01) | 0.98 (0.94 to 1.01) | 0.96 (0.92 to 0.99) | 0.95 (0.95 to 0.95) | 0.99 (0.97 to 1.01) | 0.94 | 0.86 | 0.92 |
| front knee | 85 (79 to 91) | 121 (114 to 128) | 106 (103 to 110) | 105 (89 to 120) | 147 (145 to 150) | 162 (160 to 165) | 141 | 112 | 149 |
| back knee | 82 (82 to 83) | 162 (152 to 173) | 169 (165 to 173) | 103 (97 to 109) | 116 (104 to 128) | 131 (131 to 132) | 147 | 116 | 162 |
| lean to toes | 40 (37 to 44) | 9 (-10 to 29) | 7 (-13 to 28) | 7 (-15 to 28) | 9 (-12 to 29) | 7 (-12 to 27) | 24 | 21 | -1 |
| lean to nose | 23 (9 to 36) | 11 (6 to 16) | 13 (10 to 16) | 20 (18 to 23) | 26 (24 to 28) | 25 (20 to 30) | 18 | 20 | 15 |
| shoulders vs board | 36 (32 to 41) | 30 (-1 to 61) | 38 (2 to 73) | 63 (33 to 94) | 66 (59 to 74) | 62 (39 to 84) | 41 | 49 | 64 |
| hips vs board | 27 (4 to 49) | 31 (-3 to 66) | 36 (-5 to 77) | 68 (35 to 100) | 77 (60 to 94) | 71 (42 to 100) | 39 | 50 | 62 |
| front elbow | 151 (147 to 154) | 163 (158 to 169) | 165 (162 to 167) | 167 (165 to 170) | 136 (109 to 164) | 127 (93 to 160) | 159 | 147 | 141 |
| back elbow | 158 (156 to 161) | 128 | 109 | 115 (103 to 128) | 142 (141 to 144) | 133 (128 to 139) | 136 | 144 | 159 |
| front hand over hips (m) | -0.23 (-0.23 to -0.22) | 0.35 (0.19 to 0.51) | 0.33 (0.20 to 0.46) | 0.19 (0.18 to 0.20) | 0.07 (-0.07 to 0.20) | 0.07 (-0.04 to 0.18) | 0.11 | -0.08 | -0.10 |
| back hand over hips (m) | -0.21 (-0.22 to -0.20) | 0.49 | 0.42 | 0.28 (0.24 to 0.33) | 0.11 (0.09 to 0.14) | 0.08 (0.03 to 0.14) | -0.01 | -0.09 | -0.06 |
| head pitch | -57 (-69 to -45) | -52 (-54 to -50) | -37 (-54 to -21) | -40 (-72 to -8) | -41 (-72 to -10) | -38 (-70 to -6) | -68 | -58 | -40 |
| board pitch | 1 (-0 to 2) | 27 (25 to 29) | 40 (35 to 45) | 45 (43 to 46) | 13 (8 to 18) | -2 (-5 to 0) | -0 | 2 | 1 |

Examples per event: crouch_low 2, pop 2, feet_off 2, apex 2, catch 2, touchdown 2, back_foot_on 1, low 1, upright 1

## manual

From: ele_ledge_man (A), ele_white_man (B), kenya_manual* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| length | 0.99 | 0.77 | 1.10 | 3 |

| | manual_start | manual_end | manual_mid |
|---|---|---|---|
| hip height (of standing) | 0.81 (0.76 to 0.88) | 0.84 (0.79 to 0.87) | 0.83 (0.76 to 0.90) |
| front knee | 112 (91 to 140) | 113 (99 to 128) | 124 (98 to 157) |
| back knee | 114 (103 to 125) | 132 (129 to 135) | 128 (108 to 148) |
| lean to toes | 13 (-6 to 24) | 8 (-8 to 21) | 12 (-12 to 25) |
| lean to nose | 5 (-8 to 19) | -4 (-21 to 16) | 5 (-10 to 19) |
| shoulders vs board | 20 (6 to 31) | 6 (-11 to 31) | 28 (12 to 37) |
| hips vs board | 19 (9 to 26) | 1 (-8 to 17) | 17 (4 to 26) |
| front elbow | 151 (145 to 158) | 147 (124 to 170) | 150 (134 to 166) |
| back elbow | 109 (93 to 118) | 151 (132 to 163) | 163 (153 to 172) |
| front hand over hips (m) | -0.01 (-0.04 to 0.02) | 0.35 (0.20 to 0.51) | 0.29 (0.19 to 0.39) |
| back hand over hips (m) | 0.39 (0.29 to 0.54) | 0.28 (0.18 to 0.38) | 0.37 (0.31 to 0.43) |
| head pitch | -39 (-63 to -4) | -60 (-89 to -31) | -49 (-82 to -22) |
| board pitch | 10 (3 to 14) | 10 (4 to 17) | 15 (13 to 17) |

Examples per event: manual_start 3, manual_end 3, manual_mid 3

## fifty_fifty

From: ele_rail_ollie (A), may_white_kf50 (B), par_static_ledge* (B), rus_kf50* (B), oda_5050* (B), dt99_grind* (B), rus_5050* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| length | 0.48 | 0.28 | 0.86 | 6 |

| | lock_in | off | mid |
|---|---|---|---|
| hip height (of standing) | 0.87 (0.66 to 1.02) | 0.83 (0.52 to 0.95) | 0.81 (0.40 to 0.97) |
| front knee | 147 (109 to 167) | 127 (89 to 159) | 129 (70 to 173) |
| back knee | 120 (88 to 152) | 117 (92 to 140) | 113 (64 to 150) |
| lean to toes | 27 (9 to 52) | 16 (-17 to 49) | 17 (-18 to 47) |
| lean to nose | 8 (-28 to 33) | 0 (-65 to 30) | 7 (-39 to 34) |
| shoulders vs board | 4 (-47 to 70) | 19 (-65 to 134) | 27 (-48 to 119) |
| hips vs board | 2 (-20 to 37) | 6 (-71 to 93) | 9 (-47 to 39) |
| front elbow | 119 (47 to 163) | 129 (113 to 159) | 117 (63 to 165) |
| back elbow | 114 (81 to 147) | 121 (74 to 177) | 102 (85 to 120) |
| front hand over hips (m) | 0.19 (0.13 to 0.26) | 0.24 (0.05 to 0.43) | 0.23 (-0.13 to 0.64) |
| back hand over hips (m) | 0.33 (0.00 to 0.60) | 0.37 (0.05 to 0.69) | 0.41 (-0.04 to 0.77) |
| head pitch | -58 (-71 to -35) | -56 (-86 to 9) | -53 (-77 to 6) |
| board pitch | -6 (-20 to 8) | 2 (-16 to 31) | -1 (-20 to 22) |

Examples per event: lock_in 6, off 7, mid 7

## boardslide

From: may_boardslide (A), may_boardslide2 (B), tok_b_slide* (B), vans_bs* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| pop to lock-in | 0.31 | 0.18 | 0.46 | 3 |
| length | 0.91 | 0.38 | 1.30 | 3 |
| off to touchdown | 0.25 | 0.08 | 0.33 | 3 |

| | pop | lock_in | off | touchdown | mid |
|---|---|---|---|---|---|
| hip height (of standing) | 0.91 (0.89 to 0.92) | 0.82 (0.63 to 0.94) | 0.83 (0.68 to 0.90) | 1.00 (0.97 to 1.02) | 0.81 (0.68 to 0.91) |
| front knee | 104 (90 to 112) | 102 (63 to 127) | 125 (79 to 163) | 155 (153 to 156) | 107 (70 to 138) |
| back knee | 145 (142 to 148) | 102 (81 to 119) | 119 (104 to 135) | 145 (139 to 151) | 110 (88 to 123) |
| lean to toes | 2 (-5 to 10) | 7 (-15 to 28) | 9 (-2 to 19) | 4 | 0 (-9 to 12) |
| lean to nose | 21 (18 to 23) | 50 (43 to 56) | 24 (2 to 47) | 46 | 22 (2 to 38) |
| shoulders vs board | 70 (64 to 75) | 46 (22 to 70) | 46 (5 to 68) | 94 | -2 (-78 to 47) |
| hips vs board | -12 (-127 to 53) | 34 (23 to 49) | 34 (19 to 46) | 44 (35 to 53) | 3 (-55 to 26) |
| front elbow | 111 (98 to 125) | 166 (164 to 168) | 136 (62 to 174) | 137 | 136 (106 to 165) |
| back elbow | 102 (63 to 142) | 119 (108 to 131) | 105 (69 to 145) | 131 | 111 (97 to 138) |
| front hand over hips (m) | 0.76 (0.70 to 0.81) | 0.01 (-0.20 to 0.23) | 0.49 (0.31 to 0.65) | 0.07 | 0.78 (0.65 to 0.84) |
| back hand over hips (m) | 0.50 (0.48 to 0.51) | -0.02 (-0.04 to -0.01) | 0.32 (-0.02 to 0.63) | -0.24 | 0.43 (0.04 to 0.67) |
| head pitch | -46 (-47 to -46) | -46 (-51 to -41) | -43 (-48 to -39) | -60 | -41 (-50 to -35) |
| board pitch | 24 (5 to 36) | 14 (6 to 24) | -1 (-17 to 18) | 1 (0 to 1) | 10 (-7 to 29) |

Examples per event: pop 3, lock_in 3, off 4, touchdown 2, mid 4

## tailslide

From: ele_tailslide (B), pa2_ntail* (B), rus_tail* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| pop to lock-in | 0.26 | 0.22 | 0.30 | 2 |
| length | 0.40 | 0.29 | 0.52 | 2 |
| off to touchdown | 0.15 | 0.10 | 0.20 | 3 |

| | pop | lock_in | off | touchdown | mid |
|---|---|---|---|---|---|
| hip height (of standing) | 0.92 (0.89 to 0.96) | 0.80 (0.74 to 0.87) | 0.82 (0.65 to 1.05) | 0.93 (0.84 to 0.99) | 0.87 (0.84 to 0.89) |
| front knee | 135 (121 to 150) | 105 (104 to 106) | 115 (76 to 173) | 148 (123 to 173) | 122 (108 to 145) |
| back knee | 133 (108 to 157) | 109 (109 to 109) | 108 (67 to 158) | 134 (109 to 150) | 139 (125 to 157) |
| lean to toes | 6 (5 to 7) | 3 (-11 to 17) | 15 (-6 to 56) | 22 (-12 to 69) | 10 (-13 to 36) |
| lean to nose | -5 (-16 to 6) | 5 (-11 to 20) | -4 (-18 to 22) | -19 (-45 to 8) | 1 (-14 to 9) |
| shoulders vs board | 16 (-38 to 70) | 20 (20 to 21) | 14 (12 to 18) | 14 (-39 to 73) | 43 (11 to 101) |
| hips vs board | 3 (-32 to 38) | 26 (15 to 38) | 30 (10 to 51) | 19 (-19 to 79) | 49 (29 to 87) |
| front elbow | 151 (150 to 152) | 155 (138 to 172) | 130 (116 to 139) | 136 (123 to 146) | 168 (162 to 171) |
| back elbow | 119 (63 to 174) | 107 (96 to 119) | 77 (64 to 89) | 117 | 105 (58 to 131) |
| front hand over hips (m) | 0.45 (0.43 to 0.47) | 0.43 (0.23 to 0.63) | 0.50 (0.20 to 0.69) | 0.40 (-0.04 to 0.75) | 0.52 (0.41 to 0.58) |
| back hand over hips (m) | 0.50 (0.34 to 0.66) | 0.28 (0.10 to 0.46) | 0.13 (0.08 to 0.18) | -0.33 | 0.20 (0.14 to 0.28) |
| head pitch | -40 (-44 to -36) | -55 (-56 to -54) | -63 (-70 to -50) | -60 (-70 to -54) | -56 (-67 to -48) |
| board pitch | -13 | 1 | -7 (-20 to 6) | -8 (-13 to -2) | 13 (12 to 15) |

Examples per event: pop 2, lock_in 2, off 3, touchdown 3, mid 3

## landing

From: ollie_c1* (A), ollie_c2* (A), kickflip_c* (A), shoveit_c* (B), par_barrel2* (A), ele_rail_ollie (A), par_ledge_land* (B), ele_tailslide (B), may_boardslide (A), ele_white_kfout (B), kenya_manual* (B), pa2_flip* (A), pa2_ntail* (B), pa2_fsnose* (B), man_vkf* (B), gos_tre* (B), gos_heel* (B), gos_fsflip* (B), gos_bsflip* (B), gos_fs180* (B), gos_fs180b* (B), gos_fbs180* (B), gos_3shove* (B), gos_indy* (B), oda_5050* (B), oda_crook* (B), rus_5050* (B), rus_heel* (B), rus_tail* (B), oda_flip* (B), vans_bs* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| touchdown to lowest | 0.20 | 0.10 | 0.40 | 31 |
| lowest to upright | 0.41 | 0.20 | 0.87 | 28 |

| | touchdown | low | upright |
|---|---|---|---|
| hip height (of standing) | 0.93 (0.70 to 1.04) | 0.79 (0.46 to 0.90) | 0.91 (0.68 to 1.02) |
| front knee | 141 (97 to 173) | 107 (58 to 147) | 135 (84 to 173) |
| back knee | 130 (89 to 157) | 102 (47 to 141) | 132 (84 to 173) |
| lean to toes | 15 (-13 to 69) | 18 (-59 to 114) | 3 (-43 to 25) |
| lean to nose | 4 (-45 to 46) | 3 (-148 to 63) | 6 (-25 to 38) |
| shoulders vs board | 7 (-115 to 124) | 12 (-114 to 117) | 18 (-135 to 105) |
| hips vs board | 10 (-75 to 79) | 12 (-76 to 90) | 14 (-103 to 104) |
| front elbow | 125 (31 to 172) | 131 (94 to 170) | 126 (50 to 168) |
| back elbow | 133 (53 to 169) | 134 (88 to 162) | 127 (72 to 160) |
| front hand over hips (m) | 0.22 (-0.17 to 0.75) | -0.07 (-0.61 to 0.43) | 0.08 (-0.23 to 0.58) |
| back hand over hips (m) | 0.20 (-0.33 to 0.77) | 0.03 (-0.35 to 0.47) | 0.07 (-0.13 to 0.56) |
| head pitch | -55 (-86 to 12) | -51 (-78 to -11) | -36 (-77 to 39) |
| board pitch | -2 (-18 to 3) | -1 (-17 to 2) | 0 (-1 to 1) |

Examples per event: touchdown 31, low 31, upright 28

## landing_big

From: may_stair_land (B), tok_a* (B), tok_c_out* (B), rus_kf50* (B), rus_360shove* (B), oda_land* (B), oda_stair* (B), tok_b_out* (B), nis5_heel* (B), brc_stair_kf* (B), ilo_nm* (B), ilo_h3* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| touchdown to lowest | 0.27 | 0.20 | 0.37 | 10 |
| lowest to upright | 0.58 | 0.35 | 1.18 | 8 |

| | touchdown | low | upright |
|---|---|---|---|
| hip height (of standing) | 0.88 (0.68 to 1.00) | 0.50 (0.29 to 0.75) | 0.87 (0.75 to 0.97) |
| front knee | 132 (93 to 169) | 67 (34 to 114) | 122 (92 to 152) |
| back knee | 122 (73 to 159) | 63 (26 to 104) | 117 (89 to 144) |
| lean to toes | 22 (-0 to 65) | 32 (-34 to 96) | 13 (1 to 17) |
| lean to nose | 6 (-48 to 24) | 0 (-102 to 63) | 16 (-4 to 38) |
| shoulders vs board | 26 (-21 to 55) | 12 (-116 to 62) | 41 (4 to 79) |
| hips vs board | 14 (-44 to 60) | 12 (-74 to 84) | 30 (0 to 46) |
| front elbow | 123 (99 to 156) | 125 (93 to 173) | 119 (65 to 157) |
| back elbow | 101 (55 to 156) | 132 (87 to 172) | 113 (69 to 151) |
| front hand over hips (m) | 0.32 (0.12 to 0.75) | -0.02 (-0.42 to 0.71) | 0.03 (-0.23 to 0.78) |
| back hand over hips (m) | 0.32 (-0.23 to 0.66) | -0.18 (-0.58 to 0.29) | 0.14 (-0.17 to 0.79) |
| head pitch | -42 (-77 to -4) | -45 (-76 to -9) | -19 (-33 to 16) |
| board pitch | 1 (-8 to 7) | -0 (-1 to 0) | -0 (-0 to 0) |

Examples per event: touchdown 10, low 12, upright 8

## landing_sketchy

From: may_white_dropin (B), may_rail_fakie (C), ilo_save* (C), ilo_hm* (B), man_sketchy* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| touchdown to lowest | 0.29 | 0.17 | 0.40 | 5 |
| lowest to upright | 0.98 | 0.67 | 1.44 | 3 |
| touchdown to hands down | 0.20 | 0.20 | 0.20 | 1 |
| hands on the ground | 0.54 | 0.54 | 0.54 | 1 |
| hands off to upright | 1.06 | 1.06 | 1.06 | 1 |

| | touchdown | low | upright | hand_down | hand_off |
|---|---|---|---|---|---|
| hip height (of standing) | 0.96 (0.87 to 1.02) | 0.75 (0.59 to 0.84) | 0.88 (0.85 to 0.91) | 0.84 | 0.85 |
| front knee | 147 (97 to 173) | 120 (108 to 134) | 148 (126 to 171) | 127 | 114 |
| back knee | 138 (120 to 148) | 99 (94 to 106) | 131 (125 to 138) | 104 | 106 |
| lean to toes | 10 (-66 to 56) | 37 (-42 to 118) | 14 (5 to 23) | 113 | 106 |
| lean to nose | 19 (-43 to 80) | -18 (-159 to 67) | 3 (-3 to 9) | -147 | 148 |
| shoulders vs board | 63 (15 to 127) | 56 (-5 to 122) | 52 (32 to 71) | 22 | 2 |
| hips vs board | 61 (20 to 132) | 51 (-22 to 120) | 25 (4 to 46) | 7 | 9 |
| front elbow | 162 (144 to 177) | 162 (156 to 167) | 147 |  |  |
| back elbow | 115 (104 to 125) | 94 (68 to 119) | 93 (60 to 126) |  | 148 |
| front hand over hips (m) | 0.19 (-0.41 to 0.72) | 0.21 (0.03 to 0.39) | 0.06 |  |  |
| back hand over hips (m) | -0.35 (-0.53 to -0.16) | -0.13 (-0.13 to -0.13) | 0.20 (0.09 to 0.31) |  | -0.65 |
| head pitch | -73 (-74 to -72) | -62 (-77 to -47) | -43 |  |  |
| board pitch | 1 (0 to 4) | 0 (-0 to 0) | -0 (-0 to -0) | 0 | -0 |

Examples per event: touchdown 3, low 3, upright 2, hand_down 1, hand_off 1

## wall

From: may_carve_close (B), may_lip_dropin (B), may_bowl_air1 (B), may_bowl_slam (B), dt22_axle* (B), dt96_axle* (B), dt22_slash* (B), ore_red* (B), ore_cope* (B), ore_lip* (B), ore_air* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| wheels on wall to lip | 0.41 | 0.16 | 0.71 | 11 |
| lip to pivot | 0.23 | 0.13 | 0.33 | 2 |
| pivot to re-entry | 0.23 | 0.21 | 0.25 | 2 |
| re-entry to flat | 0.52 | 0.50 | 0.54 | 2 |

| | wall_enter | vertical | lip | pivot | reentry | flat | drop |
|---|---|---|---|---|---|---|---|
| hip height (of standing) | 0.76 (0.52 to 0.96) | 0.89 | 0.63 (0.48 to 0.99) | 0.71 (0.69 to 0.73) | 0.73 (0.68 to 0.78) | 0.87 (0.86 to 0.89) | 0.76 (0.55 to 0.91) |
| front knee | 106 (74 to 148) | 111 | 77 (48 to 163) | 88 (80 to 96) | 128 (111 to 144) | 138 (125 to 151) | 101 (58 to 138) |
| back knee | 104 (58 to 137) | 144 | 112 (63 to 161) | 79 (73 to 84) | 87 (85 to 88) | 129 (119 to 138) | 105 (80 to 122) |
| lean to toes | 13 (-9 to 36) | 22 | 11 (-32 to 50) | -9 (-21 to 4) | -9 (-18 to 0) | 16 (11 to 20) | 55 (31 to 70) |
| lean to nose | -1 (-20 to 22) | -21 | -5 (-25 to 30) | -3 (-13 to 7) | 16 (5 to 27) | 24 (22 to 27) | 35 (13 to 68) |
| shoulders vs board | 39 (-1 to 73) | 99 | 38 (-45 to 150) | 19 (-3 to 42) | 7 (-21 to 35) | 37 (36 to 37) | 28 (-5 to 59) |
| hips vs board | 26 (-42 to 61) | 65 | 11 (-52 to 116) | 3 (-1 to 7) | 33 (13 to 54) | 16 (9 to 23) | 20 (-19 to 39) |
| front elbow | 138 (102 to 175) | 166 | 128 (55 to 174) |  | 117 | 138 (104 to 173) | 133 (95 to 172) |
| back elbow | 132 (49 to 161) | 110 | 126 (82 to 168) | 151 (144 to 158) | 158 (154 to 162) | 108 (76 to 141) | 129 (91 to 166) |
| front hand over hips (m) | 0.05 (-0.13 to 0.25) | 0.57 | 0.28 (-0.10 to 0.83) |  | 0.69 | -0.12 (-0.18 to -0.05) | 0.00 (-0.39 to 0.47) |
| back hand over hips (m) | -0.02 (-0.25 to 0.37) | 0.24 | 0.41 (-0.23 to 0.96) | 0.55 (0.15 to 0.95) | 0.41 (0.04 to 0.77) | 0.40 (0.17 to 0.63) | -0.24 (-0.44 to -0.04) |
| head pitch | -18 (-30 to 0) | -13 | -27 (-72 to -3) | -27 (-32 to -22) | -25 (-30 to -21) | -33 (-36 to -30) | -53 (-66 to -38) |
| board pitch | 20 (-16 to 46) | 88 | 39 (12 to 78) | 14 (-11 to 38) | -57 (-72 to -42) | -3 (-9 to 3) | -7 (-21 to 0) |

Examples per event: wall_enter 11, vertical 1, lip 11, pivot 2, reentry 2, flat 2, drop 4

## carve_heelside

From: may_carve_flat (B), pe_carve2* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| start to lowest | 0.19 | 0.19 | 0.19 | 1 |
| start to out | 0.71 | 0.71 | 0.71 | 1 |

| | carve_start | carve_low | carve_out | mid |
|---|---|---|---|---|
| hip height (of standing) | 0.72 | 0.87 | 0.91 | 0.91 (0.90 to 0.93) |
| front knee | 100 | 122 | 134 | 144 (137 to 151) |
| back knee | 99 | 122 | 130 | 141 (128 to 153) |
| lean to toes | 7 | -4 | -14 | -16 (-19 to -13) |
| lean to nose | 2 | -2 | 14 | 2 (-2 to 7) |
| shoulders vs board | 10 | 47 | 49 | 61 (51 to 71) |
| hips vs board | 4 | 46 | 37 | 48 (45 to 51) |
| front elbow | 149 | 143 | 131 | 147 (135 to 160) |
| back elbow | 137 |  | 164 | 141 (137 to 145) |
| front hand over hips (m) | -0.07 | -0.05 | -0.12 | -0.10 (-0.17 to -0.03) |
| back hand over hips (m) | -0.04 |  | 0.29 | 0.12 (0.08 to 0.17) |
| head pitch | -19 | -24 | -26 | -15 (-23 to -8) |
| board pitch | 15 | 23 | 12 | 12 (-0 to 24) |

Examples per event: carve_start 1, carve_low 1, carve_out 1, mid 2

## pump

From: may_pump_roll (B), pol_fwd* (B), pol_fak* (B), pol_fwd2* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| start to lowest | 0.38 | 0.38 | 0.38 | 1 |
| lowest to extended | 0.51 | 0.21 | 0.76 | 4 |
| extended to relaxed | 0.35 | 0.35 | 0.35 | 1 |
| lowest to the bottom of the walls | 0.41 | 0.36 | 0.48 | 3 |
| bottom to straight legs | 0.21 | 0.10 | 0.28 | 3 |
| straight legs to folding | 0.16 | 0.12 | 0.20 | 3 |

| | pump_start | pump_low | extend | relaxed | bottom | fold |
|---|---|---|---|---|---|---|
| hip height (of standing) | 0.72 | 0.55 (0.44 to 0.63) | 0.90 (0.70 to 1.00) | 0.89 | 0.93 (0.91 to 0.95) | 0.92 (0.85 to 0.96) |
| front knee | 126 | 69 (66 to 79) | 129 (85 to 166) | 124 | 122 (121 to 123) | 128 (120 to 140) |
| back knee | 96 | 67 (54 to 79) | 123 (71 to 167) | 120 | 117 (114 to 120) | 137 (102 to 158) |
| lean to toes | 8 | 38 (23 to 56) | 10 (-7 to 26) | 32 | 17 (12 to 20) | 2 (-10 to 20) |
| lean to nose | 29 | 28 (17 to 47) | -5 (-35 to 41) | 38 | 3 (-3 to 10) | -25 (-33 to -15) |
| shoulders vs board | 25 | 44 (30 to 56) | 36 (8 to 52) | 34 | 32 (30 to 33) | 30 (-7 to 58) |
| hips vs board | 25 | 26 (7 to 38) | 25 (6 to 34) | 16 | 16 (15 to 17) | 30 (23 to 39) |
| front elbow | 128 | 115 (72 to 137) | 123 (121 to 125) | 152 | 105 | 139 |
| back elbow | 122 | 122 | 95 | 154 | 96 (77 to 114) | 135 |
| front hand over hips (m) | -0.19 | -0.17 (-0.27 to 0.03) | -0.09 (-0.26 to 0.08) | -0.27 | 0.03 | 0.07 |
| back hand over hips (m) | 0.14 | 0.24 | -0.01 | -0.08 | 0.08 (0.02 to 0.13) | -0.13 |
| head pitch | -44 | -46 | -33 | -32 |  |  |
| board pitch | -0 | -26 (-48 to 0) | 22 (0 to 39) | 0 | 1 (-0 to 3) | 44 (23 to 58) |

Examples per event: pump_start 1, pump_low 4, extend 4, relaxed 1, bottom 3, fold 3

## drop_in

From: may_lip_dropin (B), ore_cope* (B), ore_red* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| sitting on the lip to tipping in | 0.33 | 0.33 | 0.33 | 1 |
| tipping in to board on the wall, vertical | 0.38 | 0.38 | 0.38 | 1 |
| vertical to deepest compression | 0.25 | 0.25 | 0.25 | 1 |
| deepest to flat | 0.29 | 0.29 | 0.29 | 1 |
| flat to upright | 0.29 | 0.29 | 0.29 | 1 |

| | stall | drop_start | vertical | compress | flat | upright |
|---|---|---|---|---|---|---|
| hip height (of standing) | 0.67 | 0.73 (0.67 to 0.80) | 0.62 | 0.75 | 0.79 (0.67 to 0.88) | 0.81 |
| front knee | 144 | 113 (82 to 150) | 139 | 128 | 114 (96 to 123) | 108 |
| back knee | 76 | 101 (84 to 122) | 73 | 84 | 111 (86 to 124) | 95 |
| lean to toes | -14 | 3 (-33 to 63) | -22 | 6 | -4 (-31 to 15) | 34 |
| lean to nose | 9 | 36 (34 to 39) | 49 | 40 | 21 (-1 to 49) | 12 |
| shoulders vs board | 42 | 31 (11 to 65) | 74 | 57 | 52 (30 to 89) | -3 |
| hips vs board | 41 | 40 (25 to 66) | 56 | 39 | 41 (17 to 76) | 4 |
| front elbow | 103 | 118 (95 to 139) | 157 | 124 | 146 (140 to 151) | 153 |
| back elbow | 113 | 139 (112 to 166) | 133 | 149 | 144 (118 to 165) | 137 |
| front hand over hips (m) | 0.18 | 0.04 (-0.11 to 0.18) | -0.15 | -0.15 | -0.18 (-0.24 to -0.12) | -0.21 |
| back hand over hips (m) | 0.24 | 0.03 (-0.44 to 0.50) | 0.37 | -0.03 | -0.02 (-0.13 to 0.05) | -0.04 |
| head pitch | -40 | -46 (-66 to -22) | -66 | -37 | -36 (-37 to -35) | -26 |
| board pitch | -27 | -22 (-45 to -4) | -59 | -31 | -1 (-2 to -1) | 0 |

Examples per event: stall 1, drop_start 3, vertical 1, compress 1, flat 3, upright 1

## air_grab

From: may_bowl_air1 (B), may_bowl_slam (B), dt22_melon* (B), gos_indy* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| wheels on wall to lip | 0.47 | 0.45 | 0.49 | 2 |
| lip to grab | 0.18 | 0.14 | 0.22 | 2 |
| grab to apex | 0.17 | 0.05 | 0.33 | 4 |
| apex to release | 0.24 | 0.09 | 0.38 | 4 |
| grab held | 0.41 | 0.14 | 0.63 | 4 |
| release to re-entry | 0.38 | 0.38 | 0.38 | 1 |
| lip to re-entry | 1.14 | 1.14 | 1.14 | 1 |
| re-entry to flat | 0.29 | 0.29 | 0.29 | 1 |
| pop to grab | 0.20 | 0.16 | 0.23 | 2 |
| pop to touchdown | 0.49 | 0.46 | 0.52 | 2 |

| | crouch_low | wall_enter | lip | grab | apex | release | reentry | flat | pop | touchdown |
|---|---|---|---|---|---|---|---|---|---|---|
| hip height (of standing) | 0.61 (0.43 to 0.75) | 0.72 (0.71 to 0.73) | 0.55 (0.48 to 0.61) | 0.66 (0.47 to 0.80) | 0.65 (0.48 to 0.76) | 0.65 (0.59 to 0.70) | 0.58 | 0.72 | 0.94 (0.85 to 1.04) | 0.71 (0.70 to 0.72) |
| front knee | 75 (51 to 94) | 98 (95 to 101) | 54 (48 to 59) | 83 (46 to 129) | 99 (55 to 129) | 97 (71 to 130) | 107 | 106 | 122 (94 to 150) | 125 (97 to 154) |
| back knee | 70 (44 to 94) | 93 (91 to 95) | 111 (99 to 122) | 90 (62 to 132) | 85 (58 to 123) | 92 (81 to 118) | 62 | 78 | 146 (131 to 162) | 106 (89 to 124) |
| lean to toes | 47 (43 to 49) | 32 (28 to 36) | -6 (-9 to -2) | 36 (-10 to 106) | 34 (-21 to 109) | 46 (11 to 104) | -3 | 30 | 43 (17 to 69) | 55 (44 to 65) |
| lean to nose | 32 (26 to 35) | 5 (4 to 7) | -22 (-25 to -18) | 33 (-2 to 126) | 46 (8 to 130) | 54 (14 to 118) | 42 | 16 | -7 (-27 to 13) | 37 (15 to 58) |
| shoulders vs board | 21 (8 to 34) | 15 (5 to 25) | -39 (-45 to -34) | 24 (1 to 76) | 33 (5 to 53) | 13 (-25 to 34) | 27 | 30 | 64 (48 to 81) | 29 (12 to 46) |
| hips vs board | 26 (17 to 32) | 21 (14 to 27) | -51 (-52 to -50) | 10 (-2 to 27) | 29 (1 to 45) | 19 (1 to 37) | 23 | 28 | 51 (27 to 75) | 21 (18 to 24) |
| front elbow | 150 (137 to 161) | 123 (123 to 123) | 113 (77 to 148) | 161 (152 to 170) | 163 (156 to 170) | 158 (157 to 160) | 79 | 107 | 115 (107 to 122) | 165 |
| back elbow | 152 (140 to 168) | 149 (148 to 150) | 125 (82 to 168) | 116 (95 to 137) | 114 (92 to 136) | 151 (94 to 179) | 130 | 101 | 103 (57 to 150) | 133 (97 to 169) |
| front hand over hips (m) | -0.29 (-0.33 to -0.24) | -0.07 (-0.07 to -0.06) | 0.25 (0.20 to 0.31) | 0.10 (0.01 to 0.19) | 0.04 (-0.12 to 0.23) | -0.07 (-0.28 to 0.15) | -0.11 | -0.03 | 0.20 (0.06 to 0.34) | 0.11 |
| back hand over hips (m) | -0.18 (-0.23 to -0.10) | -0.17 (-0.18 to -0.17) | 0.61 (0.60 to 0.62) | -0.30 (-0.32 to -0.28) | -0.30 (-0.33 to -0.27) | 0.10 (-0.36 to 0.51) | 0.76 | 0.05 | 0.01 (-0.11 to 0.14) | -0.15 (-0.32 to 0.02) |
| head pitch | -26 (-44 to -12) | -21 (-22 to -21) | -7 (-12 to -3) | -28 (-48 to -16) | -47 (-52 to -43) | -48 (-68 to -28) | -52 | -29 | -49 | -66 |
| board pitch | -0 (-0 to 0) | 8 (4 to 12) | 54 (54 to 55) | 23 (4 to 41) | 15 (-2 to 32) | -8 (-12 to 0) | -28 | -3 | 33 (17 to 49) | -13 (-27 to 0) |

Examples per event: crouch_low 3, wall_enter 2, lip 2, grab 4, apex 4, release 4, reentry 1, flat 1, pop 2, touchdown 2

## bail

From: may_slam_bail (B), br4_fall* (B), gos_fall* (B), gos_fall_body* (B), ilo_j3_fall* (B), ilo_j1_fall* (B), ilo_j2_fall* (B), ilo_nb_fall* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| board lost to first foot | 0.21 | 0.21 | 0.21 | 1 |
| first foot to hand | 0.23 | 0.23 | 0.23 | 1 |
| hand to body | 0.17 | 0.17 | 0.17 | 1 |
| body to end of slide | 0.44 | 0.44 | 0.44 | 1 |
| feet to hands | 0.17 | 0.17 | 0.17 | 1 |
| hands to shoulder | 0.27 | 0.27 | 0.27 | 1 |
| touchdown to first hand | 0.08 | 0.08 | 0.08 | 1 |
| second hand to hip | 0.43 | 0.43 | 0.43 | 1 |
| hand down to hip down | 0.21 | 0.20 | 0.22 | 2 |
| slip to hand down | 0.08 | 0.08 | 0.08 | 1 |
| hip down to sitting | 0.20 | 0.14 | 0.26 | 2 |
| hip down to back down | 0.54 | 0.30 | 0.78 | 2 |
| foot down to hand down | 0.32 | 0.32 | 0.32 | 1 |

| | board_lost | first_foot | hand_impact | body_impact | slide_end | feet_down | hands_down | on_hands | shoulder_down | touchdown | hand_down | second_hand_down | feet_off | hip_impact | sit | hip_down | slip | legs_out | back_down | board_out | foot_down |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| hip height (of standing) | 0.52 (0.50 to 0.54) | 0.38 | 0.24 | 0.15 | 0.12 | 0.76 | 0.56 | 0.44 | 0.17 | 0.74 | 0.31 (0.01 to 0.60) | 0.48 | 0.36 | 0.23 | -0.07 (-0.41 to 0.15) | 0.09 (-0.18 to 0.30) | 0.09 | 0.19 | -0.37 (-0.41 to -0.33) | 0.93 | 0.80 |
| front knee | 67 (65 to 69) | 132 | 55 | 70 | 88 | 126 | 88 | 83 | 156 | 79 | 109 (58 to 137) | 55 | 74 | 106 | 129 (118 to 135) | 130 (70 to 173) | 141 | 142 | 106 (38 to 173) | 149 | 131 |
| back knee | 72 (63 to 80) | 95 | 75 | 93 | 122 | 107 | 87 | 126 | 83 | 94 | 94 (74 to 105) | 54 | 63 | 49 | 122 (86 to 154) | 137 (96 to 154) | 101 | 145 | 146 (134 to 159) | 127 | 141 |
| lean to toes | 23 (-30 to 77) | -30 | -34 | -69 | -117 | 31 | 55 | 99 | 164 | 54 | 53 (21 to 71) | 66 | 75 | 34 | 10 (-6 to 19) | 20 (3 to 35) | 84 | 18 | 48 (29 to 66) | 29 | 36 |
| lean to nose | -21 (-54 to 12) | 15 | 54 | 77 | 107 | 18 | 66 | 94 | 125 | 57 | 9 (-70 to 65) | 32 | -66 | -49 | -29 (-35 to -22) | -31 (-53 to 20) | -79 | -24 | 74 (64 to 83) | 43 | 43 |
| shoulders vs board | -3 |  |  |  |  |  |  |  |  | 49 | 51 | 19 |  |  |  |  |  |  |  |  |  |
| hips vs board | 8 |  |  |  |  |  |  |  |  | 23 | 22 | 18 |  |  |  |  |  |  |  |  |  |
| front elbow | 140 | 115 | 158 |  | 111 |  | 172 | 104 |  | 121 | 143 (124 to 162) | 147 | 128 | 72 | 120 (68 to 172) | 80 |  | 125 | 129 (127 to 130) | 143 | 110 |
| back elbow | 155 |  |  |  |  | 116 | 166 | 125 | 117 | 139 | 153 (138 to 169) | 152 | 152 | 117 | 116 | 156 (149 to 169) | 151 | 127 | 102 |  | 166 |
| front hand over hips (m) | 0.27 | 0.21 | -0.35 |  | -0.36 |  | -0.19 | -0.38 |  | -0.38 | -0.13 (-0.50 to 0.23) | -0.31 | 0.33 | 0.14 | 0.06 (-0.06 to 0.19) | 0.53 |  | -0.09 | 0.21 (-0.12 to 0.54) | -0.39 | -0.37 |
| back hand over hips (m) | -0.53 |  |  |  |  | -0.12 | -0.36 | -0.48 | -0.39 | 0.45 | -0.11 (-0.50 to 0.27) | -0.37 | -0.53 | -0.31 | -0.17 | 0.09 (-0.21 to 0.58) | -0.44 | 0.07 | 0.23 |  | 0.58 |
| head pitch | -25 (-33 to -18) | -23 | -52 | -26 | -22 | -45 | -33 | -73 | -5 | -42 | -52 (-57 to -44) | -55 | -36 | -4 | -22 (-53 to -6) | -34 (-55 to -7) | -70 | -42 | 11 (-1 to 22) | -4 | -74 |

Examples per event: board_lost 2, first_foot 1, hand_impact 1, body_impact 1, slide_end 1, feet_down 1, hands_down 1, on_hands 1, shoulder_down 1, touchdown 1, hand_down 3, second_hand_down 1, feet_off 1, hip_impact 1, sit 3, hip_down 4, slip 1, legs_out 1, back_down 2, board_out 1, foot_down 1

## get_up

From: may_slam_bail (B), br4_getup* (B), br4_hands* (B), ilo_j1_getup* (A), ilo_j2_getup* (A), ilo_j3_getup* (B), ilo_nb_getup* (A)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| end of slide to push up | 0.25 | 0.25 | 0.25 | 1 |
| push up to one foot planted | 0.29 | 0.29 | 0.29 | 1 |
| planted to rising | 0.25 | 0.25 | 0.25 | 1 |
| rising to upright | 0.58 | 0.58 | 0.58 | 1 |
| end of slide to upright | 1.38 | 1.38 | 1.38 | 1 |
| on one hand to foot down | 0.07 | 0.07 | 0.07 | 1 |
| foot down to hand off | 0.10 | 0.10 | 0.10 | 1 |
| hand off to upright | 0.63 | 0.23 | 0.92 | 4 |
| first foot to upright | 0.37 | 0.37 | 0.37 | 1 |
| sitting to both feet down | 0.74 | 0.60 | 0.92 | 4 |
| both feet down to upright | 1.07 | 0.64 | 1.44 | 4 |
| both feet down to hand off | 0.45 | 0.20 | 0.64 | 3 |
| elbow to sitting | 0.40 | 0.40 | 0.40 | 1 |
| legs down to sitting | 0.56 | 0.56 | 0.56 | 1 |

| | slide_end | push_up | one_foot_plant | rise | upright | on_one_hand | foot_down | hand_off | first_foot | second_foot | sit | on_feet | elbow_up | legs_down |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| hip height (of standing) | 0.12 | 0.24 | 0.43 | 0.61 | 0.77 (0.61 to 0.84) | 0.25 | 0.38 | 0.61 (0.51 to 0.75) | 0.38 | 0.44 | -0.04 (-0.24 to 0.05) | 0.30 (0.18 to 0.42) | -0.06 | -0.21 |
| front knee | 88 | 69 | 79 | 116 | 147 (116 to 173) | 117 | 120 | 108 (73 to 134) | 148 | 146 | 65 (38 to 103) | 56 (29 to 67) | 103 | 74 |
| back knee | 122 | 131 | 136 | 137 | 136 (107 to 152) | 48 | 55 | 89 (72 to 109) | 130 | 149 | 143 (102 to 171) | 50 (37 to 64) | 144 | 146 |
| lean to toes | -117 | 156 | 57 | 6 | -3 (-16 to 10) | -39 | -33 | -17 (-31 to -3) | -169 | -83 | 7 (-20 to 38) | -1 (-32 to 14) | 73 | -74 |
| lean to nose | 107 | 96 | 84 | 66 | 18 (3 to 39) | 30 | 39 | 56 (39 to 67) | -128 | -86 | -7 (-22 to 8) | 32 (24 to 44) | -47 | -78 |
| front elbow | 111 | 93 | 160 | 148 | 142 (95 to 169) |  | 149 | 116 (78 to 160) | 152 | 172 | 143 (107 to 167) | 139 (115 to 169) | 87 | 138 |
| back elbow |  | 82 |  | 165 | 117 (67 to 172) | 168 | 165 | 160 (140 to 178) | 81 |  | 102 (91 to 113) | 170 (169 to 171) |  |  |
| front hand over hips (m) | -0.36 | -0.40 | -0.46 | -0.37 | -0.09 (-0.19 to 0.02) |  | 0.19 | -0.17 (-0.41 to 0.12) | -0.84 | -0.60 | 0.27 (-0.08 to 0.49) | -0.01 (-0.35 to 0.27) | 0.21 | -0.13 |
| back hand over hips (m) |  | -0.39 |  | -0.37 | 0.04 (-0.13 to 0.32) | -0.34 | -0.39 | -0.39 (-0.49 to -0.29) | -0.55 |  | -0.03 (-0.06 to 0.01) | -0.28 (-0.34 to -0.22) |  |  |
| head pitch | -22 | -77 | -57 | -56 | -27 (-43 to -17) | -27 | -27 | -39 (-50 to -25) | -35 | -36 | -32 (-62 to -8) | -48 (-61 to -41) | 6 | 26 |

Examples per event: slide_end 1, push_up 1, one_foot_plant 1, rise 1, upright 7, on_one_hand 1, foot_down 1, hand_off 4, first_foot 1, second_foot 1, sit 4, on_feet 4, elbow_up 1, legs_down 1

## heelflip

From: pa2_flip* (A), ilo_hm* (B), ilo_h3* (B), nis5_heel* (B), nis_heel* (B), rus_heel* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| lowest to pop | 0.38 | 0.33 | 0.50 | 4 |
| pop to both feet off | 0.05 | 0.04 | 0.07 | 4 |
| pop to apex | 0.24 | 0.23 | 0.27 | 4 |
| pop to catch | 0.43 | 0.41 | 0.47 | 4 |
| catch to touchdown | 0.12 | 0.08 | 0.17 | 2 |
| catch to touchdown down stairs | 0.28 | 0.22 | 0.37 | 4 |

| | crouch_low | pop | feet_off | apex | catch | touchdown | touch_down |
|---|---|---|---|---|---|---|---|
| hip height (of standing) | 0.63 (0.60 to 0.65) | 0.91 (0.85 to 0.94) | 0.89 (0.81 to 0.93) | 0.82 (0.67 to 0.91) | 0.68 (0.43 to 0.84) | 0.97 (0.96 to 0.98) | 0.89 (0.77 to 1.02) |
| front knee | 77 (72 to 81) | 100 (90 to 111) | 97 (90 to 107) | 112 (68 to 140) | 108 (83 to 135) | 152 (144 to 159) | 143 (119 to 173) |
| back knee | 70 (64 to 76) | 155 (122 to 172) | 156 (113 to 173) | 78 (48 to 132) | 87 (55 to 125) | 141 (139 to 143) | 127 (99 to 159) |
| lean to toes | 56 (28 to 69) | 25 (14 to 36) | 30 (15 to 42) | 35 (-14 to 68) | 31 (-12 to 78) | 13 (-4 to 29) | 31 (-0 to 65) |
| lean to nose | 17 (-8 to 32) | 2 (-12 to 18) | 3 (-16 to 22) | 3 (-49 to 37) | -7 (-67 to 38) | 9 (1 to 17) | -13 (-48 to 22) |
| shoulders vs board | 23 (9 to 51) | -0 (-16 to 16) | 2 (-11 to 15) | 22 (5 to 42) | 9 (-14 to 43) | 3 (-11 to 16) | 8 (-21 to 21) |
| hips vs board | 0 (-24 to 26) | -1 (-21 to 12) | 2 (-14 to 12) | 21 (8 to 34) | 19 (9 to 38) | 16 (12 to 20) | 7 (-44 to 30) |
| front elbow | 143 (120 to 164) | 115 (48 to 153) | 124 (63 to 157) | 155 (135 to 169) | 106 (58 to 155) | 31 | 152 (124 to 177) |
| back elbow | 163 | 128 (104 to 152) | 97 (58 to 146) | 92 (51 to 133) | 162 (156 to 172) | 163 (158 to 168) | 152 (149 to 156) |
| front hand over hips (m) | -0.33 (-0.37 to -0.23) | 0.24 (-0.04 to 0.57) | 0.20 (-0.09 to 0.68) | 0.01 (-0.08 to 0.14) | 0.16 (-0.01 to 0.35) | 0.43 | -0.01 (-0.41 to 0.21) |
| back hand over hips (m) | -0.35 | 0.49 (0.41 to 0.57) | 0.52 (0.45 to 0.64) | 0.30 (0.06 to 0.54) | 0.32 (0.16 to 0.55) | 0.42 (0.33 to 0.51) | 0.48 (0.44 to 0.53) |
| head pitch | -57 (-73 to -36) | -59 (-65 to -45) | -59 (-74 to -35) | -48 (-86 to 23) | -23 (-73 to 70) | -35 (-64 to -7) | -31 (-53 to 1) |
| board pitch | 0 (-0 to 0) | 29 (20 to 37) | 42 (39 to 44) | 13 (6 to 19) | -1 (-6 to 8) | -8 (-18 to 3) | 1 (-2 to 7) |

Examples per event: crouch_low 4, pop 4, feet_off 4, apex 6, catch 6, touchdown 2, touch_down 4

## inward_heelflip

From: gos_heel* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| lowest to pop | 0.43 | 0.43 | 0.43 | 1 |
| pop to apex | 0.20 | 0.20 | 0.20 | 1 |
| pop to catch | 0.33 | 0.33 | 0.33 | 1 |
| pop to touchdown | 0.42 | 0.42 | 0.42 | 1 |

| | crouch_low | pop | feet_off | apex | catch | touchdown |
|---|---|---|---|---|---|---|
| hip height (of standing) | 0.51 | 0.81 | 0.82 | 0.89 | 0.88 | 0.91 |
| front knee | 59 | 85 | 89 | 83 | 83 | 115 |
| back knee | 64 | 123 | 120 | 87 | 98 | 126 |
| lean to toes | 28 | -7 | -10 | -6 | -1 | 2 |
| lean to nose | -24 | -11 | -16 | -33 | -38 | -33 |
| shoulders vs board | -46 | -59 | -83 | -113 | -134 | -115 |
| hips vs board | -24 | -45 | -64 | -112 | -106 | -75 |
| front elbow | 153 | 105 | 103 | 136 |  | 97 |
| back elbow | 147 | 106 |  | 139 | 163 |  |
| front hand over hips (m) | -0.18 | 0.47 | 0.45 | -0.02 |  | -0.02 |
| back hand over hips (m) | -0.22 | 0.58 |  | 0.32 | 0.41 |  |
| board pitch | -0 | 19 | 30 | 19 | 2 | -0 |

Examples per event: crouch_low 1, pop 1, feet_off 1, apex 1, catch 1, touchdown 1

## varial_kickflip

From: man_vkf* (B), man_kf* (B), man_sketchy* (B), man_side* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| lowest to pop | 0.32 | 0.30 | 0.35 | 4 |
| pop to both feet off | 0.07 | 0.07 | 0.08 | 4 |
| pop to apex | 0.21 | 0.18 | 0.23 | 4 |
| pop to catch | 0.39 | 0.35 | 0.45 | 4 |
| pop to touchdown | 0.45 | 0.42 | 0.50 | 4 |

| | crouch_low | pop | feet_off | apex | catch | touchdown |
|---|---|---|---|---|---|---|
| hip height (of standing) | 0.62 (0.55 to 0.64) | 0.97 (0.90 to 1.06) | 1.05 (0.99 to 1.09) | 0.97 (0.86 to 1.09) | 0.90 (0.80 to 0.97) | 0.93 (0.87 to 1.00) |
| front knee | 72 (65 to 77) | 109 (104 to 120) | 109 (98 to 128) | 92 (79 to 111) | 127 (110 to 139) | 148 (133 to 173) |
| back knee | 66 (53 to 72) | 132 (117 to 155) | 142 (135 to 152) | 60 (53 to 70) | 116 (106 to 129) | 136 (120 to 148) |
| lean to toes | 57 (51 to 64) | 40 (27 to 49) | 37 (19 to 45) | 43 (27 to 58) | 39 (29 to 50) | 32 (22 to 41) |
| lean to nose | 10 (-10 to 43) | -16 (-29 to 7) | -6 (-25 to 14) | 14 (-14 to 26) | 15 (-25 to 37) | 13 (-25 to 37) |
| shoulders vs board | 15 (2 to 38) | 28 (21 to 32) | 33 (17 to 44) | 33 (8 to 73) | 34 (-10 to 75) | 33 (-19 to 69) |
| hips vs board | 12 (-0 to 17) | 12 (-4 to 22) | 18 (-7 to 42) | 25 (-7 to 52) | 21 (-37 to 67) | 21 (-44 to 65) |
| front elbow | 159 | 160 (136 to 172) | 149 (141 to 169) | 156 (152 to 159) | 164 (157 to 172) | 162 (147 to 169) |
| back elbow | 137 (104 to 164) | 90 (74 to 98) | 111 (58 to 158) | 143 (86 to 177) | 123 (68 to 168) | 121 (85 to 155) |
| front hand over hips (m) | -0.29 | 0.42 (0.36 to 0.48) | 0.35 (0.29 to 0.40) | 0.20 (0.13 to 0.33) | 0.64 (0.59 to 0.71) | 0.37 (-0.10 to 0.72) |
| back hand over hips (m) | -0.27 (-0.30 to -0.21) | 0.04 (0.02 to 0.08) | 0.11 (0.03 to 0.22) | 0.03 (-0.17 to 0.49) | 0.16 (-0.10 to 0.56) | 0.08 (-0.16 to 0.42) |
| head pitch | -49 (-79 to -33) | -44 (-82 to -19) | -35 (-70 to -1) | -29 (-67 to -4) | -47 (-83 to -9) | -51 (-82 to -5) |
| board pitch | 0 (-0 to 0) | -0 (-1 to 0) | -1 (-5 to 1) | -3 (-14 to 2) | -5 (-25 to 3) | -6 (-30 to 4) |

Examples per event: crouch_low 4, pop 4, feet_off 4, apex 4, catch 4, touchdown 4

## tre_flip

From: gos_tre* (B), gos_slip* (C)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| lowest to pop | 0.38 | 0.33 | 0.42 | 2 |
| pop to apex | 0.21 | 0.20 | 0.22 | 2 |
| pop to catch | 0.39 | 0.37 | 0.42 | 2 |
| pop to touchdown | 0.44 | 0.43 | 0.45 | 2 |

| | crouch_low | pop | feet_off | apex | catch | touchdown |
|---|---|---|---|---|---|---|
| hip height (of standing) | 0.55 | 0.94 | 0.99 | 0.98 | 0.96 | 0.95 |
| front knee | 58 | 128 | 137 | 53 | 130 | 138 |
| back knee | 69 | 89 | 90 | 94 | 134 | 138 |
| lean to toes | 37 | 24 | 28 | 41 | 36 | 33 |
| lean to nose | -46 | -10 | -12 | -27 | -22 | -19 |
| shoulders vs board | -65 | 5 | 7 | -2 | -19 | -19 |
| hips vs board | -52 | 3 | 10 | 8 | -15 | -16 |
| front elbow | 162 |  | 139 | 130 | 133 | 138 |
| back elbow |  | 119 | 136 | 141 | 139 | 138 |
| front hand over hips (m) | -0.30 |  | 0.72 | 0.57 | 0.11 | 0.19 |
| back hand over hips (m) |  | 0.46 | 0.46 | -0.02 | -0.18 | -0.08 |
| head pitch | -42 | -59 | -52 | -46 | -40 | -47 |
| board pitch | -0 | -8 | -11 | -9 | -1 | -0 |

Examples per event: crouch_low 1, pop 1, feet_off 1, apex 1, catch 1, touchdown 1

## bs_flip

From: gos_bsflip* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| lowest to pop | 0.30 | 0.30 | 0.30 | 1 |
| pop to catch | 0.37 | 0.37 | 0.37 | 1 |
| pop to touchdown | 0.43 | 0.43 | 0.43 | 1 |

| | crouch_low | pop | feet_off | apex | catch | touchdown |
|---|---|---|---|---|---|---|
| hip height (of standing) | 0.67 | 0.97 | 0.95 | 0.98 | 0.96 | 1.04 |
| front knee | 85 | 123 | 108 | 138 | 127 | 166 |
| back knee | 80 | 153 | 173 | 102 | 110 | 137 |
| lean to toes | 52 | 26 | 21 | 22 | 8 | -9 |
| lean to nose | 14 | -12 | -15 | -27 | -38 | -33 |
| front elbow |  | 114 | 172 | 154 |  | 148 |
| back elbow | 149 | 125 | 120 | 132 | 100 | 132 |
| front hand over hips (m) |  | 0.67 | 0.73 | 0.30 |  | 0.17 |
| back hand over hips (m) | -0.27 | 0.55 | 0.65 | 0.61 | -0.02 | -0.09 |
| head pitch | -50 | -57 | -71 | -77 | -50 | -62 |
| board pitch | -1 | 4 | 30 | 20 | -10 | -0 |

Examples per event: crouch_low 1, pop 1, feet_off 1, apex 1, catch 1, touchdown 1

## fs_flip

From: gos_fsflip* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| lowest to pop | 0.43 | 0.43 | 0.43 | 1 |
| pop to catch | 0.30 | 0.30 | 0.30 | 1 |
| pop to touchdown | 0.37 | 0.37 | 0.37 | 1 |

| | crouch_low | pop | feet_off | apex | catch | touchdown |
|---|---|---|---|---|---|---|
| hip height (of standing) | 0.61 | 0.82 | 0.92 | 1.00 | 0.92 | 0.89 |
| front knee | 65 | 123 | 107 | 74 | 116 | 123 |
| back knee | 72 | 82 | 86 | 91 | 106 | 127 |
| lean to toes | 36 | 17 | 16 | 15 | 8 | 3 |
| lean to nose | -25 | 20 | 23 | 31 | 33 | 29 |
| front elbow | 146 | 42 | 41 | 54 | 108 | 116 |
| back elbow | 157 | 178 | 173 | 171 | 147 | 144 |
| front hand over hips (m) | -0.22 | 0.40 | 0.39 | 0.20 | -0.12 | -0.11 |
| back hand over hips (m) | -0.23 | 0.66 | 0.63 | 0.54 | 0.34 | 0.19 |
| head pitch | -22 | -39 | -50 | -68 | -72 | -65 |
| board pitch | -0 | -33 | -40 | -16 | 5 | -0 |

Examples per event: crouch_low 1, pop 1, feet_off 1, apex 1, catch 1, touchdown 1

## fs180

From: gos_fs180* (B), gos_fs180b* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| lowest to pop | 0.38 | 0.37 | 0.40 | 2 |
| pop to apex | 0.15 | 0.13 | 0.17 | 2 |
| pop to touchdown | 0.33 | 0.30 | 0.37 | 2 |

| | crouch_low | pop | feet_off | apex | touchdown |
|---|---|---|---|---|---|
| hip height (of standing) | 0.72 (0.67 to 0.77) | 0.91 (0.82 to 1.00) | 0.91 (0.81 to 1.01) | 0.86 (0.80 to 0.92) | 0.95 (0.92 to 0.98) |
| front knee | 88 (76 to 100) | 112 (103 to 120) | 86 (77 to 95) | 81 (66 to 96) | 135 (132 to 138) |
| back knee | 87 (77 to 98) | 143 (127 to 159) | 141 (128 to 154) | 132 (120 to 143) | 152 (146 to 157) |
| lean to toes | 35 (32 to 39) | 8 (4 to 12) | 1 (-10 to 13) | -2 (-14 to 10) | -8 (-13 to -4) |
| lean to nose | 15 (-0 to 30) | 13 (9 to 16) | 17 (17 to 17) | 24 (21 to 27) | 20 (8 to 32) |
| shoulders vs board | 16 (-4 to 36) | 66 (44 to 89) | 20 (18 to 23) | -28 (-35 to -20) | -80 (-93 to -68) |
| hips vs board | 4 (-8 to 17) | 47 (11 to 83) | 1 (-10 to 11) | -43 (-55 to -30) | -41 (-44 to -37) |
| front elbow | 138 | 37 (35 to 40) | 48 (43 to 54) | 62 (58 to 67) | 120 (114 to 126) |
| back elbow | 145 (125 to 164) | 91 | 97 | 113 (89 to 136) | 106 (53 to 159) |
| front hand over hips (m) | -0.21 | 0.45 (0.28 to 0.61) | 0.47 (0.29 to 0.65) | 0.40 (0.22 to 0.57) | -0.01 (-0.02 to 0.01) |
| back hand over hips (m) | 0.00 (-0.17 to 0.17) | 0.63 | 0.63 | 0.40 (0.16 to 0.64) | 0.35 (0.07 to 0.63) |
| head pitch | -35 (-38 to -31) | -58 (-72 to -44) | -46 (-60 to -31) | -55 (-61 to -50) | -53 (-66 to -40) |
| board pitch | -0 (-0 to 0) | 24 (21 to 27) | 42 (39 to 44) | 37 (35 to 40) | -0 (-0 to -0) |

Examples per event: crouch_low 2, pop 2, feet_off 2, apex 2, touchdown 2

## bs180

From: gos_bs180rev* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| lowest to pop | 0.40 | 0.40 | 0.40 | 1 |
| pop to apex | 0.17 | 0.17 | 0.17 | 1 |
| pop to touchdown | 0.35 | 0.35 | 0.35 | 1 |

| | crouch_low | pop | feet_off | apex | touchdown |
|---|---|---|---|---|---|
| hip height (of standing) | 0.64 | 0.85 | 0.88 | 0.82 | 0.96 |
| front knee | 73 | 97 | 67 | 72 | 133 |
| back knee | 72 | 134 | 135 | 118 | 145 |
| lean to toes | 48 | 20 | 15 | 9 | -6 |
| lean to nose | 18 | -21 | -21 | -19 | -2 |
| shoulders vs board | 13 | -42 | -24 | -9 | -2 |
| hips vs board | 18 | -6 | -5 | 0 | -5 |
| front elbow | 140 | 129 | 153 | 145 | 98 |
| back elbow | 144 | 135 | 143 | 166 | 168 |
| front hand over hips (m) | -0.22 | 0.44 | 0.52 | 0.57 | 0.09 |
| back hand over hips (m) | -0.27 | 0.62 | 0.79 | 0.81 | 0.29 |
| head pitch | -58 | -47 | -39 | -41 | -42 |
| board pitch | 0 | 28 | 35 | 24 | 2 |

Examples per event: crouch_low 1, pop 1, feet_off 1, apex 1, touchdown 1

## nollie_fakie

From: pa2_ntail* (B), ilo_nm* (B), gos_fbs180* (B), dp_manual* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| lowest to pop | 0.32 | 0.30 | 0.34 | 3 |
| pop to apex | 0.18 | 0.16 | 0.20 | 4 |
| pop to touching something higher | 0.25 | 0.22 | 0.28 | 2 |
| pop to catch | 0.32 | 0.24 | 0.39 | 2 |
| pop to touchdown down a tier | 0.45 | 0.45 | 0.45 | 1 |
| pop to touchdown | 0.38 | 0.38 | 0.38 | 1 |

| | crouch_low | pop | feet_off | apex | touch_up | catch | touch_down | touchdown |
|---|---|---|---|---|---|---|---|---|
| hip height (of standing) | 0.63 (0.62 to 0.63) | 0.82 (0.65 to 0.89) | 0.77 (0.57 to 0.86) | 0.72 (0.40 to 0.88) | 0.67 (0.48 to 0.87) | 0.66 (0.44 to 0.87) | 0.82 | 0.98 |
| front knee | 78 (74 to 83) | 137 (95 to 159) | 141 (92 to 173) | 91 (45 to 137) | 85 (66 to 104) | 78 (57 to 100) | 109 | 151 |
| back knee | 76 (76 to 77) | 86 (54 to 108) | 61 (39 to 68) | 56 (42 to 68) | 81 (53 to 109) | 77 (48 to 106) | 98 | 153 |
| lean to toes | 54 (48 to 61) | 13 (-20 to 45) | 12 (-20 to 45) | 17 (-10 to 55) | -3 (-11 to 5) | 23 (5 to 40) | 32 | -2 |
| lean to nose | -12 (-17 to -8) | -12 (-22 to 0) | -14 (-22 to -1) | -15 (-33 to 5) | -2 (-11 to 7) | -10 (-26 to 6) | -26 | -22 |
| shoulders vs board | -10 (-15 to -6) | -22 (-38 to 2) | -3 (-20 to 6) | 36 (-5 to 107) | 30 (21 to 40) | 12 (-18 to 43) | -3 | 124 |
| hips vs board | -8 (-14 to -2) | -6 (-32 to 15) | 2 (-30 to 16) | 23 (-15 to 82) | 20 (15 to 25) | 9 (-13 to 32) | -12 | 61 |
| front elbow | 141 (130 to 152) | 152 (134 to 169) | 140 (114 to 164) | 165 (162 to 168) | 165 (158 to 172) | 165 (159 to 170) |  | 156 |
| back elbow | 122 (116 to 129) | 158 (129 to 174) | 155 (133 to 169) | 119 (99 to 133) | 108 (97 to 119) | 95 | 138 | 119 |
| front hand over hips (m) | -0.24 (-0.28 to -0.20) | 0.55 (0.42 to 0.90) | 0.62 (0.45 to 0.88) | 0.63 (0.55 to 0.70) | 0.50 (0.36 to 0.63) | 0.54 (0.39 to 0.68) |  | 0.30 |
| back hand over hips (m) | -0.26 (-0.34 to -0.17) | 0.50 (0.30 to 0.83) | 0.50 (0.24 to 0.81) | 0.36 (0.07 to 0.52) | 0.47 (0.46 to 0.47) | 0.46 | -0.23 | -0.05 |
| head pitch | -59 (-61 to -58) | -37 (-63 to 9) | -61 (-76 to -31) | -67 (-81 to -49) | -50 (-54 to -46) | -58 (-67 to -49) | -77 | -86 |
| board pitch | -0 (-0 to -0) | -25 (-40 to -13) | -46 (-65 to -39) | -23 (-35 to -13) | -7 (-16 to 1) | -4 (-10 to 3) | 1 | 0 |

Examples per event: crouch_low 2, pop 4, feet_off 4, apex 4, touch_up 2, catch 2, touch_down 1, touchdown 1

## shoveit_360

From: gos_3shove* (B), rus_360shove* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| lowest to pop | 0.30 | 0.30 | 0.30 | 1 |
| pop to catch | 0.32 | 0.32 | 0.32 | 1 |
| pop to touchdown | 0.37 | 0.37 | 0.37 | 1 |
| touchdown to lowest | 0.20 | 0.20 | 0.20 | 1 |
| lowest to upright | 0.51 | 0.35 | 0.67 | 2 |
| catch to touchdown down stairs | 0.38 | 0.38 | 0.38 | 1 |

| | crouch_low | pop | feet_off | apex | catch | touchdown | low | upright | touch_down |
|---|---|---|---|---|---|---|---|---|---|
| hip height (of standing) | 0.78 | 0.97 | 0.91 | 0.85 | 0.93 (0.88 to 0.98) | 0.92 | 0.80 (0.71 to 0.89) | 0.90 (0.89 to 0.90) | 0.86 |
| front knee | 99 | 118 | 111 | 100 | 125 (123 to 128) | 141 | 119 (92 to 147) | 135 (128 to 141) | 121 |
| back knee | 92 | 137 | 133 | 73 | 134 (107 to 161) | 131 | 101 (85 to 117) | 113 (109 to 116) | 117 |
| lean to toes | 44 | 32 | 30 | 31 | 21 (12 to 29) | 24 | 34 (26 to 42) | 13 (12 to 14) | 22 |
| lean to nose | 19 | -2 | -8 | -10 | 17 (-4 to 38) | -2 | 34 (9 to 60) | 19 (2 to 35) | 24 |
| shoulders vs board | 25 | 22 | 63 | 68 | 65 (50 to 80) | 39 | 47 (33 to 62) | 62 (53 to 70) | 51 |
| hips vs board | 21 | 3 | 36 | 37 | 53 (34 to 72) | 23 | 33 (29 to 37) | 53 (45 to 61) | 28 |
| front elbow |  |  |  | 168 | 107 (52 to 162) | 158 | 173 | 139 (110 to 168) | 150 |
| back elbow | 133 | 34 | 46 | 66 | 122 (75 to 169) | 66 | 115 (88 to 142) | 130 (130 to 131) | 88 |
| front hand over hips (m) |  |  |  | 0.42 | 0.41 (0.35 to 0.48) | 0.23 | -0.42 | -0.06 (-0.17 to 0.05) | 0.12 |
| back hand over hips (m) | -0.19 | 0.36 | 0.40 | 0.09 | 0.28 (0.05 to 0.52) | 0.19 | 0.07 (-0.33 to 0.47) | 0.01 (-0.10 to 0.13) | 0.50 |
| head pitch | -67 | -35 | -35 | -46 | -61 (-63 to -59) | -53 | -56 (-64 to -47) | -26 (-33 to -19) | -32 |
| board pitch | -0 | 2 | 22 | 20 | 10 (7 to 12) | 0 | 0 (-0 to 0) | 0 (-0 to 0) | -1 |

Examples per event: crouch_low 1, pop 1, feet_off 1, apex 1, catch 2, touchdown 1, low 2, upright 2, touch_down 1

## revert

From: gos_bs180rev* (B), gos_rev* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| length of the turn | 0.55 | 0.50 | 0.60 | 2 |
| turn to upright | 0.38 | 0.30 | 0.47 | 2 |

| | revert_start | revert_end | upright | mid |
|---|---|---|---|---|
| hip height (of standing) | 0.86 (0.85 to 0.87) | 0.94 (0.93 to 0.94) | 0.90 (0.90 to 0.91) | 0.87 (0.85 to 0.89) |
| front knee | 116 (108 to 123) | 133 (123 to 144) | 120 (112 to 128) | 125 (111 to 138) |
| back knee | 111 (111 to 112) | 135 (125 to 145) | 133 (126 to 140) | 112 (110 to 115) |
| lean to toes | -16 (-20 to -11) | -10 (-18 to -3) | -2 (-6 to 1) | -22 (-27 to -16) |
| lean to nose | 21 (-1 to 44) | 17 (12 to 22) | 4 (4 to 4) | 24 (-3 to 51) |
| shoulders vs board | 63 (40 to 85) | -19 (-109 to 70) | 6 (-86 to 97) | 7 (-18 to 32) |
| hips vs board | 47 (18 to 77) | -1 (-39 to 38) | 6 (-58 to 70) | 11 (-9 to 31) |
| front elbow | 116 (86 to 146) | 101 | 74 | 125 (102 to 148) |
| back elbow | 162 | 126 (84 to 167) | 113 | 103 (70 to 135) |
| front hand over hips (m) | -0.07 (-0.12 to -0.01) | 0.49 | 0.50 | -0.13 (-0.14 to -0.11) |
| back hand over hips (m) | 0.04 | 0.41 (0.39 to 0.42) | 0.23 | 0.35 (0.20 to 0.50) |
| head pitch | -35 (-41 to -28) | -31 (-32 to -30) | -21 (-24 to -17) | -37 (-52 to -22) |
| board pitch | -0 (-0 to -0) | 0 (-0 to 0) | 0 (0 to 0) | 0 (-0 to 0) |

Examples per event: revert_start 2, revert_end 2, upright 2, mid 2

## manual_nose

From: ilo_nm* (B), dp_manual* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| length | 1.26 | 1.26 | 1.26 | 1 |

| | manual_end | mid | manual_start |
|---|---|---|---|
| hip height (of standing) | 0.79 (0.67 to 0.91) | 0.78 (0.62 to 0.95) | 0.48 |
| front knee | 110 (91 to 128) | 113 (78 to 148) | 66 |
| back knee | 91 (58 to 125) | 113 (67 to 160) | 53 |
| lean to toes | 21 (-2 to 44) | 13 (7 to 20) | 5 |
| lean to nose | 2 (1 to 4) | 15 (3 to 26) | 7 |
| shoulders vs board | 6 (-25 to 36) | 36 (-1 to 73) | 40 |
| hips vs board | 1 (-4 to 5) | 14 (11 to 18) | 25 |
| front elbow | 119 | 171 (166 to 176) | 158 |
| back elbow | 147 (119 to 175) | 165 | 97 |
| front hand over hips (m) | 0.05 | 0.30 (-0.08 to 0.68) | 0.36 |
| back hand over hips (m) | 0.69 (0.54 to 0.83) | 0.57 | 0.47 |
| head pitch | -44 (-57 to -30) | -35 (-47 to -23) | -46 |
| board pitch | -14 (-27 to -1) | -11 (-14 to -9) | -16 |

Examples per event: manual_end 2, mid 2, manual_start 1

## five_o

From: dt99_grind* (B), rus_5050* (B), ore_red* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| length | 0.27 | 0.16 | 0.37 | 2 |
| length on the coping | 0.54 | 0.54 | 0.54 | 1 |

| | nose_lift | off | lock_in | mid |
|---|---|---|---|---|
| hip height (of standing) | 0.67 (0.52 to 0.83) | 0.73 (0.58 to 0.82) | 0.76 | 0.77 |
| front knee | 97 (89 to 105) | 98 (85 to 109) | 87 | 81 |
| back knee | 126 (112 to 140) | 105 (97 to 119) | 116 | 98 |
| lean to toes | -7 (-17 to 4) | -11 (-22 to 3) | -32 | -27 |
| lean to nose | 12 (-7 to 30) | 25 (6 to 35) | -15 | 29 |
| shoulders vs board | 79 (24 to 134) | 55 (11 to 143) | 46 | -1 |
| hips vs board | 54 (15 to 93) | 47 (11 to 106) | 29 | 20 |
| front elbow | 113 | 114 (89 to 139) | 174 | 161 |
| back elbow |  | 112 | 131 | 144 |
| front hand over hips (m) | 0.24 | 0.17 (0.15 to 0.18) | 0.36 | 0.28 |
| back hand over hips (m) |  | 0.50 | 0.96 | 0.85 |
| head pitch | -82 | -53 (-83 to -22) | -23 | -20 |
| board pitch | 20 (10 to 31) | -2 (-17 to 13) | 17 | -14 |

Examples per event: nose_lift 2, off 3, lock_in 1, mid 1

## feeble

From: tok_a* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| length | 0.26 | 0.26 | 0.26 | 1 |
| off to touchdown | 0.21 | 0.21 | 0.21 | 1 |

| | lock_in | off | touchdown | mid |
|---|---|---|---|---|
| hip height (of standing) | 0.66 | 0.76 | 0.84 | 0.81 |
| front knee | 101 | 114 | 124 | 120 |
| back knee | 79 | 83 | 106 | 94 |
| lean to toes | 7 | 6 | 6 | 6 |
| lean to nose | 22 | 22 | 18 | 21 |
| shoulders vs board | 33 | 27 | 55 | 14 |
| hips vs board | 22 | 13 | 31 | 0 |
| front elbow | 100 | 113 | 99 | 99 |
| back elbow | 143 | 129 |  | 130 |
| front hand over hips (m) | 0.40 | 0.41 | 0.33 | 0.52 |
| back hand over hips (m) | 0.61 | 0.81 |  | 0.80 |
| head pitch | -52 | -47 | -35 | -53 |
| board pitch | -9 | -16 | -3 | -14 |

Examples per event: lock_in 1, off 1, touchdown 1, mid 1

## crooked

From: oda_crook* (B), fcrook* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| pop to lock-in | 0.33 | 0.31 | 0.35 | 2 |
| length | 0.48 | 0.30 | 0.67 | 2 |
| off to touchdown | 0.19 | 0.17 | 0.21 | 2 |

| | pop | lock_in | off | touchdown | mid |
|---|---|---|---|---|---|
| hip height (of standing) | 0.81 | 0.74 (0.61 to 0.86) | 0.76 (0.69 to 0.83) | 0.86 (0.85 to 0.88) | 0.69 (0.63 to 0.74) |
| front knee | 100 | 121 (94 to 147) | 118 (108 to 128) | 120 (105 to 134) | 103 (102 to 104) |
| back knee | 143 | 79 (67 to 92) | 88 (67 to 108) | 124 (120 to 128) | 68 (65 to 70) |
| lean to toes | 12 | 26 (22 to 30) | 31 (22 to 41) | 24 (13 to 35) | 28 (19 to 37) |
| lean to nose | 34 | 23 (4 to 42) | 11 (-21 to 43) | -2 (-33 to 28) | 16 (-6 to 38) |
| shoulders vs board | 35 | -5 (-11 to 0) | 7 (1 to 13) | -12 (-49 to 26) | 7 (-27 to 40) |
| hips vs board | 36 | 3 (0 to 6) | 13 (8 to 18) | -6 (-27 to 15) | 21 (19 to 23) |
| front elbow |  | 108 | 93 (75 to 111) | 91 (82 to 100) | 92 (42 to 142) |
| back elbow | 128 | 79 | 145 (135 to 155) | 112 (108 to 117) | 100 (93 to 106) |
| front hand over hips (m) |  | 0.13 | 0.31 (0.18 to 0.43) | 0.16 (0.06 to 0.26) | 0.23 (0.22 to 0.23) |
| back hand over hips (m) | 0.78 | 0.78 | 0.50 (0.22 to 0.78) | 0.27 (-0.11 to 0.65) | 0.68 (0.56 to 0.80) |
| head pitch | -64 | -82 | -64 | -54 | -86 |
| board pitch | 17 | -27 (-29 to -25) | -20 (-31 to -8) | -1 (-2 to -1) | -28 (-33 to -23) |

Examples per event: pop 1, lock_in 2, off 2, touchdown 2, mid 2

## nosegrind

From: tok_c_grind* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| length | 0.27 | 0.27 | 0.27 | 1 |

| | lock_in | off | mid |
|---|---|---|---|
| hip height (of standing) | 0.90 | 0.87 | 0.91 |
| front knee | 131 | 133 | 148 |
| back knee | 123 | 116 | 152 |
| lean to toes | 36 | -10 | 22 |
| lean to nose | 51 | 9 | 35 |
| shoulders vs board | 25 | 15 | 10 |
| hips vs board | -4 | -59 | -37 |
| front elbow | 146 | 157 | 167 |
| back elbow | 76 | 83 | 54 |
| front hand over hips (m) | -0.15 | 0.10 | -0.28 |
| back hand over hips (m) | 0.42 | 0.65 | 0.61 |
| head pitch | -79 | -46 | -18 |
| board pitch | -21 | -26 | -25 |

Examples per event: lock_in 1, off 1, mid 1

## noseslide

From: pa2_fsnose* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| pop to lock-in | 0.29 | 0.29 | 0.29 | 1 |
| length | 0.28 | 0.28 | 0.28 | 1 |
| off to touchdown | 0.16 | 0.16 | 0.16 | 1 |

| | pop | lock_in | off | touchdown | mid |
|---|---|---|---|---|---|
| hip height (of standing) | 0.94 | 0.86 | 0.97 | 0.95 | 0.86 |
| front knee | 129 | 134 | 117 | 138 | 111 |
| back knee | 139 | 119 | 157 | 127 | 133 |
| lean to toes | 21 | 22 | 19 | 30 | 17 |
| lean to nose | -13 | -20 | -19 | -20 | -20 |
| shoulders vs board | 8 | 44 | 59 | -22 | 65 |
| hips vs board | 6 | 25 | 3 | -17 | 23 |
| front elbow |  |  | 162 | 142 |  |
| back elbow |  | 68 | 139 | 152 | 131 |
| front hand over hips (m) |  |  | 0.82 | 0.74 |  |
| back hand over hips (m) |  | 0.61 | 0.30 | 0.02 | 0.53 |
| head pitch | -61 | -61 | -63 | -67 | -54 |
| board pitch | 14 | 7 | 21 | -9 | 13 |

Examples per event: pop 1, lock_in 1, off 1, touchdown 1, mid 1

## powerslide

From: fr_slide3* (B), fr_slide2* (B), fr_slide1* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| turning in to sliding | 0.18 | 0.13 | 0.20 | 3 |
| sliding | 0.56 | 0.40 | 0.85 | 3 |
| end of slide to upright | 0.53 | 0.53 | 0.53 | 1 |

| | turn_in | slide_start | slide_end | upright | mid |
|---|---|---|---|---|---|
| hip height (of standing) | 0.56 (0.45 to 0.62) | 0.62 (0.51 to 0.69) | 0.65 (0.48 to 0.76) | 0.80 | 0.77 (0.62 to 0.86) |
| front knee | 88 (60 to 108) | 106 (96 to 116) | 110 (81 to 127) | 107 | 118 (108 to 131) |
| back knee | 92 (86 to 96) | 107 (101 to 115) | 100 (52 to 136) | 93 | 106 (79 to 125) |
| lean to toes | 21 (-1 to 37) | 9 (-10 to 26) | -19 (-33 to 2) | -39 | -3 (-12 to 11) |
| lean to nose | 21 (7 to 41) | 8 (-2 to 21) | 7 (-4 to 21) | -20 | -1 (-3 to 2) |
| shoulders vs board | 27 (-2 to 55) | 25 (2 to 42) | 11 (-18 to 31) | 65 | 13 (1 to 33) |
| hips vs board | 22 (9 to 35) | 12 (4 to 25) | 5 (-19 to 27) | 31 | 5 (-6 to 13) |
| front elbow | 114 (112 to 115) | 112 (74 to 149) | 89 | 133 | 152 (138 to 163) |
| back elbow | 68 (34 to 94) | 160 (149 to 171) | 101 (94 to 107) | 45 | 134 (131 to 137) |
| front hand over hips (m) | -0.13 (-0.22 to -0.04) | 0.29 (0.22 to 0.41) | 0.23 | 0.34 | 0.48 (0.13 to 0.89) |
| back hand over hips (m) | 0.26 (0.16 to 0.36) | 0.46 (0.21 to 0.72) | 0.52 (0.24 to 0.80) | 0.14 | 0.77 (0.50 to 1.05) |
| head pitch | -41 (-52 to -34) | -60 (-67 to -53) | -57 (-58 to -55) | -38 | -55 (-65 to -48) |
| board pitch | 0 (-0 to 0) | -1 (-2 to 0) | -1 (-4 to 0) | 0 | 2 (-0 to 6) |

Examples per event: turn_in 3, slide_start 3, slide_end 3, upright 1, mid 3

## carve_toeside

From: pe_carve1* (B), pe_carve2* (B)

| | mid |
|---|---|
| hip height (of standing) | 0.90 (0.88 to 0.93) |
| front knee | 162 (157 to 167) |
| back knee | 153 (140 to 166) |
| lean to toes | 26 (23 to 29) |
| lean to nose | -1 (-8 to 7) |
| shoulders vs board | 29 (14 to 44) |
| hips vs board | 17 (6 to 27) |
| front elbow | 140 |
| back elbow | 167 (165 to 170) |
| front hand over hips (m) | 0.19 |
| back hand over hips (m) | -0.05 (-0.13 to 0.04) |
| head pitch | -31 (-34 to -29) |
| board pitch | -0 (-0 to -0) |

Examples per event: mid 2

## air

From: dt22_melon* (B), dt96_spine* (B), ore_air3* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| pop to apex | 0.25 | 0.21 | 0.32 | 3 |
| pop to touchdown | 0.48 | 0.44 | 0.54 | 3 |

| | pop | apex | touchdown | low |
|---|---|---|---|---|
| hip height (of standing) | 0.76 (0.59 to 1.04) | 0.56 (0.43 to 0.76) | 0.75 (0.72 to 0.81) | 0.68 (0.56 to 0.84) |
| front knee | 99 (72 to 150) | 85 (44 to 129) | 124 (89 to 154) | 92 (63 to 128) |
| back knee | 124 (98 to 162) | 81 (55 to 123) | 114 (104 to 124) | 86 (71 to 113) |
| lean to toes | 28 (1 to 69) | 39 (-5 to 109) | 4 (-36 to 65) | 5 (-22 to 58) |
| lean to nose | -1 (-27 to 19) | 66 (20 to 130) | 37 (5 to 58) | 28 (8 to 40) |
| shoulders vs board | 64 (40 to 81) | 15 (-32 to 53) | 19 (-46 to 56) | 14 (-47 to 59) |
| hips vs board | 49 (28 to 75) | 15 (-11 to 54) | 22 (-22 to 64) | 7 (-54 to 48) |
| front elbow | 124 (107 to 141) | 143 | 71 | 101 (63 to 140) |
| back elbow | 89 (57 to 112) | 115 (92 to 141) | 111 (97 to 124) | 117 (84 to 140) |
| front hand over hips (m) | 0.33 (0.06 to 0.60) | -0.26 | 0.28 | 0.03 (-0.22 to 0.28) |
| back hand over hips (m) | 0.21 (-0.11 to 0.52) | -0.06 (-0.27 to 0.28) | 0.32 (0.02 to 0.67) | -0.03 (-0.25 to 0.18) |
| board pitch | 39 (20 to 49) | -3 (-17 to 11) | -26 (-57 to 6) | -21 (-42 to -6) |

Examples per event: pop 3, apex 3, touchdown 3, low 3

## axle_stall

From: dt22_axle* (B), dt96_axle* (B), ore_axle* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| on the coping to dropping in | 0.66 | 0.50 | 0.76 | 3 |

| | coping | drop_in | grind_mid |
|---|---|---|---|
| hip height (of standing) | 0.75 (0.48 to 0.99) | 0.90 (0.85 to 0.94) | 0.88 (0.80 to 0.93) |
| front knee | 113 (68 to 163) | 142 (127 to 161) | 142 (129 to 166) |
| back knee | 134 (115 to 161) | 130 (103 to 170) | 134 (131 to 139) |
| lean to toes | 46 (41 to 50) | 62 (54 to 70) | 52 (52 to 52) |
| lean to nose | 6 (-8 to 19) | 44 (20 to 68) | 22 (-10 to 54) |
| shoulders vs board | 80 (78 to 81) | 50 (41 to 59) | 40 (31 to 49) |
| hips vs board | 45 (36 to 60) | 20 (-9 to 39) | 36 (23 to 52) |
| front elbow | 127 (102 to 152) | 133 (129 to 137) | 145 |
| back elbow | 115 (83 to 147) | 91 | 127 |
| front hand over hips (m) | 0.55 (0.27 to 0.83) | -0.18 (-0.39 to 0.04) | 0.10 |
| back hand over hips (m) | 0.10 (-0.05 to 0.25) | -0.04 | -0.14 |
| head pitch | -56 (-72 to -40) | -47 (-57 to -38) | -50 (-60 to -39) |
| board pitch | 27 (21 to 32) | -1 (-21 to 19) | 3 (-1 to 7) |

Examples per event: coping 3, drop_in 3, grind_mid 3

## wallride

From: brc_wallride* (C)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| pop to on the wall | 0.30 | 0.30 | 0.30 | 1 |
| on the wall | 0.23 | 0.23 | 0.23 | 1 |

## stumble

From: gos_stumble* (B), man_side_off* (B), man_step_off* (B)

| time | mean | shortest | longest | n |
|---|---|---|---|---|
| touchdown to back foot down | 1.03 | 1.03 | 1.03 | 1 |
| back foot down to step | 0.55 | 0.47 | 0.63 | 2 |
| step to upright | 0.33 | 0.23 | 0.43 | 2 |
| touchdown to front foot down | 0.17 | 0.17 | 0.17 | 1 |

| | touchdown | slip | back_foot_down | kick_board | step | upright | front_foot_down |
|---|---|---|---|---|---|---|---|
| hip height (of standing) | 0.86 (0.81 to 0.91) | 0.89 | 0.69 (0.63 to 0.76) | 0.76 | 0.72 (0.66 to 0.80) | 0.81 (0.73 to 0.89) | 0.72 (0.67 to 0.77) |
| front knee | 149 (141 to 158) | 123 | 95 (91 to 98) | 131 | 144 (123 to 157) | 144 (143 to 145) | 109 (107 to 111) |
| back knee | 149 (131 to 167) | 131 | 139 (117 to 162) | 161 | 128 (106 to 151) | 140 (121 to 159) | 128 (115 to 141) |
| lean to toes | 30 (28 to 33) | 7 | 27 (8 to 47) | 9 | 15 (5 to 22) | 8 (2 to 14) | 35 (34 to 36) |
| lean to nose | 8 (-3 to 20) | -6 | -1 (-19 to 16) | -14 | 11 (8 to 16) | 10 (8 to 13) | 21 (17 to 25) |
| front elbow | 146 |  | 145 | 148 | 131 (102 to 159) | 167 (158 to 177) | 154 (139 to 168) |
| back elbow | 94 (58 to 129) | 86 | 99 (95 to 103) | 132 | 154 (147 to 161) | 128 (94 to 163) | 148 (135 to 160) |
| front hand over hips (m) | -0.10 |  | 0.41 | -0.01 | 0.11 (0.03 to 0.18) | -0.06 (-0.10 to -0.02) | 0.04 (-0.19 to 0.27) |
| back hand over hips (m) | 0.28 (0.15 to 0.42) | 0.47 | 0.19 (-0.16 to 0.54) | 0.12 | 0.08 (-0.17 to 0.50) | -0.01 (-0.11 to 0.09) | -0.19 (-0.26 to -0.11) |
| head pitch | -64 (-81 to -47) | -52 | -47 (-69 to -25) | -42 | -52 (-70 to -28) | -35 (-46 to -24) | -72 (-76 to -69) |

Examples per event: touchdown 2, slip 1, back_foot_down 2, kick_board 1, step 3, upright 2, front_foot_down 2

## Flips

Board rotation about its long axis, read off by eye picture by picture (30 degrees either way).

| segment | degrees | seconds | mean turns/s | fastest turns/s | share of the time used by the first half of the turn |
|---|---|---|---|---|---|
| kickflip_c | 360 | 0.38 | 2.7 | 3.5 | 0.46 |
| may_white_kf50 | 360 | 0.40 | 2.5 | 5.5 | 0.68 |
| ele_white_kfout | 360 | 0.35 | 2.9 | 4.4 | 0.55 |
| gos_tre | 360 | 0.40 | 2.5 | 3.0 | 0.47 |
| gos_heel | 360 | 0.32 | 3.2 | 3.8 | 0.58 |
| gos_bsflip | 360 | 0.35 | 2.9 | 3.3 | 0.52 |
| gos_fsflip | 360 | 0.33 | 3.0 | 3.8 | 0.55 |
| gos_fall | 360 | 0.47 | 2.1 | 3.1 | 0.43 |
| man_vkf | 360 | 0.43 | 2.3 | 3.5 | 0.50 |
| man_kf | 360 | 0.47 | 2.1 | 3.1 | 0.49 |
| man_sketchy | 360 | 0.35 | 2.9 | 3.5 | 0.55 |
| man_side | 360 | 0.37 | 2.7 | 3.3 | 0.55 |
| vans_bs | 360 | 0.30 | 3.3 | 4.2 | 0.46 |
| brc_stair_kf | 360 | 0.40 | 2.5 | 2.8 | 0.48 |
| rus_kf50 | 360 | 0.47 | 2.1 | 2.5 | 0.47 |
| nis_heel | 360 | 0.40 | 2.5 | 2.8 | 0.50 |
| nis5_heel | 360 | 0.47 | 2.1 | 3.0 | 0.48 |

## Spins

Board rotation about the vertical, read off by eye picture by picture (30 degrees either way).

| segment | degrees | seconds | mean turns/s | fastest turns/s | share of the time used by the first half of the turn |
|---|---|---|---|---|---|
| gos_tre | 360 | 0.42 | 2.4 | 3.0 | 0.43 |
| gos_heel | 180 | 0.32 | 1.6 | 1.7 | 0.47 |
| man_vkf | 180 | 0.43 | 1.1 | 3.7 | 0.16 |
| man_kf | 180 | 0.48 | 1.0 | 3.3 | 0.16 |
| man_sketchy | 180 | 0.37 | 1.4 | 7.2 | 0.09 |
| man_side | 180 | 0.37 | 1.4 | 3.8 | 0.18 |
| shoveit_c | 180 | 0.30 | 1.7 | 1.7 | 0.50 |
| gos_3shove | 360 | 0.35 | 2.9 | 4.0 | 0.38 |
| gos_rev | 180 | 0.30 | 1.7 | 2.2 | 0.47 |
| dp_manual | 180 | 0.22 | 2.3 | 3.3 | 0.45 |

## Pops with a still camera, and a check on time and scale

While nobody touches the ground the middle of mass must fall at 9.81 m/s2 times the scale we applied (normalised over real). The last two columns compare that with what the fit gives.

| segment | highest board (m) | seconds after pop | steepest nose up | steepest nose down | hips highest | hips lowest | fall measured | fall expected |
|---|---|---|---|---|---|---|---|---|
| ollie_c1 | 0.53 | 0.25 | 50 | -12 | 0.87 | 0.64 | 10.68 | 10.61 |
| ollie_c2 | 0.50 | 0.25 | 47 | -13 | 0.88 | 0.62 | 11.23 | 10.68 |
| kickflip_c | 0.35 | 0.33 | 41 | -3 | 0.89 | 0.70 | 10.21 | 10.92 |
| par_barrel2 | 0.60 | 0.26 | 30 | -11 | 1.00 | 0.74 | 10.7 | 10.03 |
| high_ollie | 0.67 | 0.23 | 53 | 0 | 0.91 | 0.56 | 9.95 | 9.08 |
