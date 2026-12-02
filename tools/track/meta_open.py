"""Grades, notes and hidden arms of the openly licensed segments of the second round (see meta.py for what the grades mean).

arms   what the film shows of the arms, in words. "Front" and "back" are the rider's, as in the exported file (front = left).
guess  elbows and wrists found hidden by eye but still in the fit: [(name as filmed, (from, to))]. They are added to the file's list of guesses.
unsure measures left out of the statistics (see measures.py).
"""
BURST = "Photographs ten a second, so a pop or a flip falls between two pictures and event times are good to about 0.03 s. "
FILM = "A slow show of a photo burst: each photograph stands for a tenth of a second (burst_clock.json), so there are ten pictures a real second and no more. "
YAW = ["head_yaw", "head_pitch", "head_yaw_chest"]
ARM_L, ARM_R = ["elbow_l", "hand_l"], ["elbow_r", "hand_r"]

OPEN_META = {
    # ---- Tokyo 2023, the three films
    "tok_a": dict(moves=["ride", "crouch", "kickflip", "feeble", "landing_big", "rollaway"], grade="B", unsure_in=dict(feeble=["board_roll"], kickflip=["board_"]),
                  notes=FILM + "Kickflip frontside feeble down a handrail beside big stairs, drop to flat, very low, up with both arms in the air. On the rail (333 to 391) the front truck hangs over the far side of the rail, the back truck grinds, the nose points 8 to 15 degrees down "
                  "(the rail 25) and the board lies about 20 degrees across it; the photographs show it tipped about 22 degrees to the heel side too, which the fit keeps flat. The flip itself is three photographs; its angle is by eye. Legs hidden 159 to 188.",
                  arms="Both wrists hidden behind the body at the bottom of the crouch (130 to 159); the back wrist hidden in the approach (43 to 101) and after the landing (478 to 565). Seen on the rail and in the air.", guess=[("rwri", (43, 101)), ("rwri", (478, 565))]),
    "tok_b_in": dict(moves=["crouch", "nollie_fakie"], grade="C", notes=FILM + "Rides fakie, pops the leading end and turns half round (a half cab) on to a ledge; six photographs, so use it for the idea and the timing. Mirrored: a regular rider going backwards leads with his right foot.",
                     arms="Back arm hidden at 36."),
    "tok_b_slide": dict(moves=["boardslide"], grade="B", notes=FILM + "Across a sloping ledge like a boardslide after a half cab, pivoting all the way: 270 degrees turned at 156, 360 at 204, off at about 225 with the right foot leading. Five photographs. The near truck hangs on the near side of the ledge.",
                        arms="Both arms seen."),
    "tok_b_out": dict(moves=["landing_big", "carve_toeside", "carve_heelside", "rollaway"], grade="B", notes=FILM + "Lands low, carves on to the toes (372), then the heels (520), upright at 600. Feet hidden 460 to 540.",
                      arms="Front wrist hidden at 324, back wrist 440 to 470 and 588 to 612."),
    "tok_c_in": dict(moves=["ride", "crouch", "flip_turn"], grade="B", unsure=["board_yaw", "shoulder_yaw", "hip_yaw"], notes=FILM + "Low roll-in, pop, and a flip with a half turn towards a ledge. The underside of the board faces the camera at 252. What the board does between the pop and the catch is not followed.",
                     arms="Back wrist hidden 84 to 108."),
    "tok_c_grind": dict(moves=["fifty_fifty", "nosegrind"], grade="B", unsure=["board_yaw", "com_z"], notes=FILM + "Catches with the left foot leading (he rides goofy, so he goes down backwards) and grinds a sloping ledge on both trucks (372); at 396 the trailing truck has lifted a little, which is between a 50-50 and a nosegrind. Off at about 415, touchdown 458. "
                        "His distance from the camera differs from tok_c_in by a tenth: depth is weak.", arms="Both arms seen."),
    "tok_c_out": dict(moves=["landing_big", "rollaway"], grade="B", notes=FILM + "The landing after the grind: very low, front hand near the ground (516), up at 640, fists in the air at 732. The landing up to 640 reads cleanly from all sides; legs hidden 660 to 708.",
                      arms="Back wrist hidden at 492 and 540, seen otherwise."),

    # ---- A Game of SKATE: flat ground, 640 x 480 at 30 a second, hand held
    "gos_tre": dict(moves=["crouch", "tre_flip", "landing", "rollaway"], grade="B", notes="360 flip on the flat, arms thrown up after it. Flip and spin by eye, 30 degrees either way; the board in the air is otherwise a guess.", arms="Back wrist blurred or hidden for much of the approach (530 to 566) and in the roll-away (597 to 618)."),
    "gos_heel": dict(moves=["crouch", "inward_heelflip", "landing", "rollaway"], grade="B", notes="Inward heelflip on the flat: a heelflip while the board turns half round backside. Seen from behind his back. Flip and spin by eye.", arms="Seen nearly all the way. Head out of the picture 5188 to 5200.",
                     unsure_in={"inward_heelflip": YAW}),
    "gos_bsflip": dict(moves=["crouch", "bs_flip", "landing", "rollaway"], grade="B", notes="Backside flip on the flat (kickflip and half turn, back first), rides away fakie. Seen from behind on the way in.", arms="Front wrist hidden at 3536 to 3553 and 3571 to 3573, back wrist behind the body 3582 to 3598.",
                       unsure_in={"bs_flip": ["board_yaw", "shoulder_yaw", "hip_yaw"]}),
    "gos_fsflip": dict(moves=["crouch", "fs_flip", "landing", "rollaway"], grade="B", notes="Frontside flip on the flat (kickflip and half turn, chest first), rides away fakie, claps.", arms="Front wrist hidden about 7348 to 7352, back wrist 7372 to 7378.", guess=[("rwri", (7348, 7352))],
                       unsure_in={"fs_flip": ["board_yaw", "shoulder_yaw", "hip_yaw"]}),
    "gos_fs180": dict(moves=["crouch", "fs180", "landing", "rollaway"], grade="B", notes="Frontside 180 ollie on the flat; rides away fakie.", arms="Front wrist weak 8234 to 8246, back wrist hidden 8253 to 8259.", guess=[("lwri", (8234, 8246))]),
    "gos_fs180b": dict(moves=["crouch", "fs180", "landing", "rollaway"], grade="B", notes="A second frontside 180 ollie on the flat, another rider.", arms="Front wrist hidden 8376 to 8379, back wrist weak 8384 to 8396.", guess=[("rwri", (8376, 8378)), ("lwri", (8384, 8396))]),
    "gos_bs180rev": dict(moves=["crouch", "bs180", "revert", "landing", "rollaway"], grade="B", notes="Backside 180 ollie, then the other half turn with the wheels on the ground (revert, 2481 to 2499) in the same direction.", arms="Both wrists flicker round the pop (2459 to 2466) and at the start of the revert; front wrist hidden 2496 to 2508."),
    "gos_fbs180": dict(moves=["crouch", "nollie_fakie", "landing", "rollaway"], grade="B", notes="Fakie backside 180 (half cab) on the flat: popped with the leading foot, so the same body motion as a nollie frontside 180. Mirrored: a regular rider going backwards leads with his right foot.", arms="Back wrist weak 1196 to 1200 and 1209 to 1213."),
    "gos_3shove": dict(moves=["crouch", "shoveit_360", "landing", "rollaway"], grade="B", notes="Backside 360 shove-it on the flat: the board turns once under him and is caught with both feet. The board's turn is by eye, 30 degrees either way; it is tipped towards the camera in the air, which is not followed.", arms="Front arm mostly hidden before the pop (2576 to 2601), and 2613 to 2621.",
                       guess=[("rwri", (2576, 2590))]),
    "gos_rev": dict(moves=["crouch", "shoveit", "revert", "landing", "rollaway"], grade="B", notes="Backside pop shove-it, landed with the tail leading, then a half turn on the wheels (revert, 8655 to 8670).", arms="Back wrist weak 8653 to 8661, 8682 to 8686 and from 8710.",
                    unsure_in=dict(shoveit=["board_yaw"], revert=["board_yaw"])),
    "gos_indy": dict(moves=["crouch", "ollie", "grab", "landing", "rollaway"], grade="B", notes="Ollie on the flat with a toe-side grab by the back hand (indy), coming towards the camera; released at the touchdown. Two pictures in five of the film are repeats and dropped. Board ends by eye.", arms="Both wrists seen, also on the board.",
                     unsure_in=dict(grab=["board_yaw"])),
    "gos_fall": dict(moves=["bail"], grade="B", notes="A kickflip that goes wrong: lands leaning back, first hand down (4577), second hand (4589), the board goes (4601). The film's pictures are 30 a second with repeats dropped.", arms="Back arm hidden 4541 to 4547.", unsure=["board_"]),
    "gos_fall_body": dict(moves=["bail"], grade="B", notes="The rest of gos_fall without the board: on both hands, feet off the ground, on to the hip (4616), sits (4624).", arms="Front wrist hidden 4629 to 4647."),
    "gos_slip": dict(moves=["crouch"], grade="C", notes="A 360 flip attempt: the front foot lands, the back one slips (see gos_stumble). Use the crouch and the landing on one foot only.", arms="Front wrist weak 1571 to 1577."),
    "gos_stumble": dict(moves=["stumble"], grade="B", notes="Slips off behind the board after gos_slip: leans back (1594), back foot down (1605), kicks the board away (1608), steps (1619), stands (1632).", arms="Front wrist weak 1572 to 1577, 1604 to 1606 and 1614 to 1629.", unsure=["board_"]),

    # ---- short clips
    "fcrook": dict(moves=["crooked", "landing"], grade="B", unsure=["head_"], notes="Frontside crooked grind on a ledge, pop to landing, seen from behind; a small film at 14 pictures a second. Head cut off before 6.", arms="Front arm guessed 3 to 15, back wrist 3 to 11.", guess=[("lwri", (3, 9))]),
    "vans_bs": dict(moves=["kickflip", "boardslide", "landing", "rollaway"], grade="B", unsure_in=dict(boardslide=YAW + ARM_L + ARM_R + ["trunk", "shoulder_yaw", "hand"], kickflip=["board_"]), notes="Kickflip backside boardslide on a flat bar, coming past the camera. Head out of the picture 845 to 853, shoulders 847 to 853: use hips, legs and board on the bar.",
                    arms="Front wrist hidden 830 to 843 and 851 to 853, back arm 843 to 855. The arms on the bar are guesses.",),
    "dt99_grind": dict(moves=["crouch", "fifty_fifty", "five_o"], grade="B", notes="Frontside 50-50 along a ledge, nose lifted at the end (125), off at 129; the film ends there.", arms="Back wrist guessed from 111, front wrist at 98 to 99.", unsure_in={"five_o": ARM_R}),

    # ---- Tokyo 2023, photo bursts
    "nis_heel": dict(moves=["heelflip"], grade="B", notes=BURST + "Heelflip down the stairs beside a hubba; lands and the front foot lifts (3829), see nis_sit.", arms="Back wrist hidden 3822 to 3825 and 3829 to 3830.", guess=[("rwri", (3829, 3830))]),
    "nis_sit": dict(moves=["bail"], grade="B", notes=BURST + "After nis_heel: squats on one foot, sits down on the board's tail and slides on her back.", arms="Seen but for the back wrist at 3829."),
    "nis5_heel": dict(moves=["crouch", "heelflip", "landing_big"], grade="B", notes=BURST + "Heelflip down the stairs, whole: crouch, pop, flip, catch, touchdown, lowest; the board tips at 4490 (nis5_fall).", arms="Back wrist hidden 4475 to 4477 and 4487."),
    "nis5_fall": dict(moves=["bail"], grade="B", notes=BURST + "Falls forward out of the landing of nis5_heel: hand down, rolls over the shoulder. The film ends on the shoulder.", arms="Seen but for the back wrist at 4493 and the front one at 4494."),
    "rus_kf50": dict(moves=["ride", "crouch", "kickflip", "fifty_fifty", "landing_big", "rollaway"], grade="B", notes=BURST + "Kickflip frontside 50-50 on a hubba ledge down stairs, whole, with a clean low landing.", arms="Front wrist hidden at 5674, seen otherwise."),
    "rus_5050": dict(moves=["fifty_fifty", "five_o", "landing", "push"], grade="B", notes=BURST + "Frontside 50-50 up a sloping ledge, nose lifts (5564.6), off into the flat, then a push. Head and arms out of the picture 5565 to 5568.", arms="All arms a guess 5565 to 5568, back wrist 5574 to 5580.", guess=[("lwri", (5574, 5580))],
                     unsure_in=dict(five_o=YAW + ARM_L + ARM_R)),
    "rus_360shove": dict(moves=["shoveit_360", "landing_big", "rollaway", "push"], grade="B", notes=BURST + "Backside 360 pop shove-it down the stairs from the catch on: touchdown, very low, upright, then a push seen from the side.", arms="Seen nearly throughout (back wrist at 5611)."),
    "rus_heel": dict(moves=["heelflip", "landing", "ride"], grade="B", notes=BURST + "Heelflip on to a bank, from just after the pop; lands, stands, rolls easy, crouches. Head hidden 5621 to 5624.", arms="Back wrist weak 5620 to 5624, hidden 5630 to 5639.", guess=[("lwri", (5620, 5624)), ("lwri", (5630, 5639))]),
    "rus_tail": dict(moves=["tailslide", "landing"], grade="B", notes=BURST + "The end of a backside tailslide on a ledge (two photographs of the slide), turn out, landing with a hand down. Feet hidden 5707 to 5711.", arms="Back wrist weak at 5709 and 5714.", guess=[("lwri", (5709, 5709))]),
    "rus_easy": dict(moves=["ride"], grade="B", notes=BURST + "Rolling upright and easy after the last trick, arms hanging. Best overlay of all (0.26 cm).", arms="Both arms seen."),
    "oda_5050": dict(moves=["fifty_fifty", "landing"], grade="B", notes=BURST + "Backside 50-50 along a ledge, from the last moment of the pop. Feet hidden 2977 to 2979.", arms="Front wrist weak at 2972 and 2983 to 2985.", guess=[("lwri", (2983, 2985))]),
    "oda_crook": dict(moves=["crouch", "crooked", "landing", "rollaway"], grade="B", notes=BURST + "Backside crooked grind on a ledge, whole, from standing to hands on the head. Legs partly hidden 2991 to 2994.", arms="Back wrist hidden 2986 to 2990, 3003 and 3007 to 3010.", guess=[("rwri", (2986, 2990)), ("rwri", (3003, 3003))]),
    "oda_flip": dict(moves=["landing", "ride"], grade="B", notes=BURST + "Landing and roll-away of a kickflip, from the catch.", arms="Both arms seen."),
    "oda_land": dict(moves=["landing_big"], grade="B", notes=BURST + "Landing of a drop down the stairs, touchdown 2927.9, lowest 2930.3, upright 2934.5.", arms="Back wrist hidden 2925 to 2929, weak 2933 to 2935.", guess=[("rwri", (2925, 2926)), ("rwri", (2933, 2935))]),
    "oda_stair": dict(moves=["landing_big"], grade="B", notes=BURST + "Landing at the bottom of the stairs; the camera paused before it, so the fall is not included. Legs hidden behind a spectator 2960 to 2961.", arms="Front wrist a guess 2960 to 2963, back arm at 2961.", guess=[("lwri", (2960, 2960))],
                      unsure_in={"landing_big:touchdown": ["knee", "foot", "hipflex"]}),

    # ---- phone clips, flat ground (CC0)
    "man_vkf": dict(moves=["crouch", "varial_kickflip", "landing", "ride"], grade="B", notes="Varial kickflip on the flat, landed; shuffles his feet 86 to 95 and rolls away easy. Flip and spin by eye.", arms="Front wrist hidden 43 to 51 (both arms in front of the body), weak 134 to 136."),
    "man_kf": dict(moves=["crouch", "varial_kickflip"], grade="B", notes="Varial kickflip on the flat, only the back foot lands on it (277.5), see man_kf_off. In the air (264 to 275) the board drawn is to the right of the real one.", arms="Front wrist weak 254 to 258."),
    "man_kf_off": dict(moves=["stumble"], grade="B", notes="Steps off after man_kf: hops off forwards (285 to 291) and stands; looks round at 318.", arms="Seen."),
    "man_sketchy": dict(moves=["crouch", "varial_kickflip", "landing_sketchy"], grade="B", notes="Varial kickflip landed badly: the front foot slips at 437 to 440, the board tips (443), off in man_sketchy_off.", arms="Front wrist weak 434 to 436."),
    "man_sketchy_off": dict(moves=["stumble"], grade="B", notes="The front foot comes down beside the board (443), a step (448), the other foot down (472).", arms="Front wrist weak 434 to 436."),
    "man_side": dict(moves=["crouch", "varial_kickflip", "landing_sketchy"], grade="B", notes="Varial kickflip seen from the side, the front foot comes to the ground after it (see man_side_off).", arms="Front wrist hidden most of the way: before 13 and 21 to 25."),
    "man_side_off": dict(moves=["stumble"], grade="B", notes="Front foot to the ground (33), walks out (41 to 56).", arms="Front wrist hidden from 35 on."),
    "man_easy": dict(moves=["ride"], grade="B", notes="Standing easy and rolling, two and a half seconds.", arms="Front hand partly hidden behind the body at the start."),
    "man_step": dict(moves=["crouch"], grade="B", notes="Crouch and pop of a try that he steps out of (man_step_off).", arms="Front wrist and elbow hidden 62 to 76."),
    "man_step_off": dict(moves=["stumble"], grade="B", notes="Steps off a try at once: back foot straight to the ground (80), front foot off (79) and down (92), walks (99).", arms="Front wrist hidden at 76 and 104 to 107."),

    # ---- longboards, transport
    "fr_slide2": dict(moves=["powerslide"], grade="B", notes="Heel-side 180 slide on a longboard down a road, goofy to switch. Longboard: rider's real height not known.", arms="Back arm hidden 2950 to 2953, front arm 2974 to 2979.", unsure_in=dict(powerslide=["board_yaw"])),
    "fr_slide3": dict(moves=["carve_toeside", "powerslide", "rollaway"], grade="B", notes="Carves to set up (510 to 526), heel-side 180 slide (528 to 550), low, upright. Longboard.", arms="Back wrist hidden 505 to 524, front wrist 549 to 554."),
    "fr_slide1": dict(moves=["powerslide"], grade="B", notes="Heel-side slide and out into a deep crouch; the crouch after 2123 is weak. Longboard.", arms="Front arm hidden 2098 to 2119.", guess=[("rwri", (2098, 2108))]),
    "pe_carve1": dict(moves=["carve_toeside"], grade="B", notes="A long toe-side carve round on a motorised longboard, standing.", arms="Front wrist weak 2882 to 2890."),
    "pe_carve2": dict(moves=["carve_heelside", "carve_toeside"], grade="B", notes="Heel-side carve (4104 to 4134), across (4148), then toe-side (4156 to 4182); standing on a motorised longboard.", arms="Both arms seen throughout."),
    "iso_carve": dict(moves=["carve_wall"], grade="B", notes="Up a bank, round on the toes at the top (a backside carve, 1004), and down. Head cut off 995 to 1010. Heights along the bank's slope (deck normal).", arms="Back arm hidden 999 to 1017.", unsure=["head_"]),
    "iso_push": dict(moves=["push"], grade="B", notes="One push seen from the side, foot down 1136 to 1145, foot back on 1154 to 1158. Static camera.", arms="Both arms seen."),
    "dp_push": dict(moves=["push"], grade="B", notes="Two pushes of a goofy rider, seen from the side; small (352 by 288).", arms="Front wrist weak 4700 to 4708 and 4720 to 4724."),

    # ---- an old film
    "dp_manual": dict(moves=["nollie_fakie", "nose_manual", "landing"], grade="B", notes="Frontside pop shove-it (180) popped from the leading end up on to a platform, caught in a manual on the leading truck (a nose manual for a goofy rider, a fakie manual for a regular one), off the end. 352 by 288. Legs hidden 1325 to 1340.",
                      arms="Back wrist a guess 1297 to 1311 and 1332 to 1336.", guess=[("lwri", (1297, 1308))]),
    "dp_ledge": dict(moves=["nosegrind", "five_o"], grade="C", notes="Frontside half turn to a grind on the trailing truck along a ledge (backwards nosegrind, the pose of a 5-0). Same film.", arms="Back arm hidden 1741 to 1759: a guess."),

    # ---- bowls and ramps, A weekend in Oregon
    "ore_red": dict(moves=["bowl_wall", "five_o", "drop_in", "landing"], grade="B", notes="Goofy rider: up a concrete wall, frontside grind on the trailing truck along the coping (1155 to 1168), and down. Heights along the deck normal on the wall.", arms="Both wrists seen."),
    "ore_lip": dict(moves=["bowl_wall", "lip_turn"], grade="B", notes="Up a wall, frontside kickturn at the lip, down.", arms="Front wrist weak 1038 to 1040 and 1052 to 1060, back wrist 1038 to 1041.", guess=[("lwri", (1052, 1060))]),
    "ore_air3": dict(moves=["bowl_wall", "air"], grade="B", notes="Frontside air out of a bowl corner, no grab. Head cut off before 2326, feet behind the wall 2333 to 2339.", arms="Front arm hidden 2320 to 2331: a guess.", unsure=YAW, unsure_in=dict(air=ARM_L)),
    "ore_cope": dict(moves=["bowl_wall", "lip_stall", "drop_in", "grab"], grade="B", notes="Up a wall, back hand takes the nose on the coping, pivots on the trailing truck and stalls, drops in again forwards.", arms="Both wrists seen."),
    "ore_air": dict(moves=["bowl_wall", "lip_stall", "air"], grade="B", notes="Up a wall, front foot plants on the coping holding the board by the nose, jumps back on and rolls down fakie. Right foot hidden 1935 to 1951.", arms="Front wrist weak 1935 to 1956: a guess.", guess=[("lwri", (1935, 1956))]),
    "ore_axle": dict(moves=["bowl_wall", "axle_stall", "drop_in"], grade="B", notes="Up a bowl wall on to the coping, frontside 50-50 or axle stall (2150 to 2167), drops in again. Head and arms out of the picture 2150 to 2190, hips 2163 to 2174: use legs and board.", arms="Arms are guesses from 2151 to the end.",
                     unsure=YAW + ["trunk", "shoulder", "elbow", "hand", "head", "com"]),

    # ---- Moscow, Day of the Town 2017: mini ramp, films that zoom
    "dt22_melon": dict(moves=["bowl_wall", "air", "grab", "landing"], grade="B", notes="Goofy rider: backside air out of the near wall, filmed from behind it. The back foot leaves the board (113 to 119), the leading hand takes the heel edge behind the front foot (119 to 122: a melon), down on a higher part of the wall, very low, rolls away across the ramp. Head hidden behind the shoulders 112 to 129; feet and board behind the coping 133 to 145.",
                       arms="Grabbing arm hidden behind the legs for the detector, read by eye 118 to 124; weak 126 to 141 and 150 to 153. Trailing arm seen.", guess=[("relb", (126, 131)), ("rwri", (127, 131)), ("rwri", (150, 153))], unsure=YAW + ["head"]),
    "dt22_axle": dict(moves=["bowl_wall", "axle_stall", "drop_in"], grade="B", notes="Goofy rider, from the front: up the far wall, backside axle stall (217 to 229), drops in again towards the camera. Feet leave the picture at 241.", arms="Both wrists seen; front wrist weak 221 to 224."),
    "dt96_axle": dict(moves=["bowl_wall", "axle_stall", "drop_in"], grade="B", notes="Regular rider, from the side and behind: up the near wall, backside axle stall; the front truck is set down at 225, lifted once more (229 to 232), then he stands and drops in. Board half hidden behind the coping.",
                      arms="Front wrist seen. Back wrist in front of or behind the body from 227 on: a guess.", guess=[("rwri", (227, 243))]),
    "dt96_spine": dict(moves=["air", "fakie_180", "landing"], grade="B", notes="Over the spine from the front: rolls up backwards, frontside half turn in the air, comes down forwards. No grab, the hand only comes near the nose. Board yaw before 355 read from its wheels; in this frame the landing is fakie (dt96_ride has the same landing forwards).",
                       arms="Both wrists seen.", unsure=YAW),
    "dt96_ride": dict(moves=["landing", "roll_in"], grade="B", notes="The landing of dt96_spine again, taken forwards: down a slope with the arms out wide, low in the transition, coming up.", arms="Both wrists seen."),
    "dt22_slash": dict(moves=["bowl_wall", "lip_grind", "drop_in"], grade="B", notes="Goofy rider, from behind: up the far wall, frontside 50-50 on the coping (391 to 394) and in again. Feet leave the picture at 400.", arms="Front wrist seen. Back arm hidden behind the body and the hair 386 to 399: a guess.", unsure=YAW, guess=[("lelb", (386, 397)), ("lwri", (386, 399))]),

    # ---- BRC films (320 by 240)
    "brc_wallride": dict(moves=["crouch", "wallride"], grade="C", notes="Backside wall ride on a graffiti wall: ollies on (5008), rolls along it (5017 to 5024), off again. Head and arms out of the picture 5009 to 5027, so the legs and the board only; 2D fit 1.2 cm.", arms="Arms are guesses 4994 to 5029."),
    "brc_stair_kf": dict(moves=["crouch", "kickflip", "landing_big"], grade="B", notes="Kickflip down six stairs at the camera, lands very low with the back hand on the ground behind him. Not a full roll-away.", arms="Front hand above the picture from 1131, back wrist weak 1086 to 1087 and 1109 to 1120.",
                         unsure_in=dict(kickflip=["board_"])),
    "br4_fall": dict(moves=["bail"], grade="B", notes="A fall: feet down (894), hands down (899), shoulder down (907). No board. 320 by 240.", arms="Front wrist a guess 894 to 897 and 907 to 908."),
    "br4_getup": dict(moves=["get_up"], grade="B", notes="Gets up from one hand: on one hand (924), foot down (926), hand off (929), upright (936), walks (946). No board.", arms="Seen but for the front wrist at 923."),
    "br4_hands": dict(moves=["bail", "get_up"], grade="B", notes="Board stops, steps off, down on the hands and over in a cartwheel (760 to 777), up and turns (788 to 792). Legs cut off by the picture 773 to 775, head hidden 764 to 770.", arms="Wrists weak 744 to 752 and 762 to 770."),
    "bak_getup": dict(moves=["get_up"], grade="C", notes="Lying on his front, pushes up (380), hands and knees (385), kneels (394), one foot (400), stands (410). Blurred film, 25 pictures. Knees too bent towards the camera near the end; the left foot's place is a guess 395 to 399. No board.", arms="Front wrist a guess 377 to 388."),

    # ---- Paris 2017, a hand-held film through a wide lens (straightened, lens.json), 25 pictures a second
    "pa2_flip": dict(moves=["ride", "crouch", "heelflip", "landing"], grade="A", notes="Heelflip on the flat, whole and landed, followed close by a hand-held camera. 25 pictures a second, so pop and catch are good to about 0.02 s. Flip by eye. The camera's tilt is filled in between readings: a few degrees.",
                     arms="Back arm seen throughout, front wrist partly hidden 1966 to 1972.", guess=[("lwri", (1966, 1972))]),
    "pa2_fsnose": dict(moves=["crouch", "noseslide", "landing"], grade="B", notes="Frontside noseslide on the end of a ledge: a short contact, on the part of the board between the nose and its middle, ridden off the corner (slide 1816 to 1823). Same film. Board across by tips read off by eye.",
                       arms="Front arm hidden 1797 to 1818 and from 1831: a guess there. Both seen 1819 to 1830.", guess=[("lelb", (1797, 1817)), ("lwri", (1797, 1817)), ("lelb", (1836, 1850)), ("lwri", (1836, 1850))], unsure_in=dict(crouch=ARM_L, landing=ARM_L)),
    "pa2_push": dict(moves=["push"], grade="B", notes="One push from the side and behind; the pushing foot then passes the other one and goes down in front of it (he rides the other way round after it, pa2_easy). Same film.",
                     arms="Back arm seen. Front arm hidden behind the body from 2012: a guess.", guess=[("lelb", (2012, 2024)), ("lwri", (2012, 2024))], unsure_in=dict(push=ARM_L)),
    "pa2_easy": dict(moves=["ride"], grade="B", notes="Standing easy while rolling, two and a half seconds, right foot leading (a regular rider riding switch); looks up at 2088. Same film.",
                     arms="Front arm hidden behind the body 2032 to 2056: a guess. Both seen from 2057.", guess=[("relb", (2032, 2056)), ("rwri", (2032, 2056))]),
    "pa2_ntail": dict(moves=["crouch", "nollie_fakie", "tailslide", "landing"], grade="B", notes="Popped from the leading end with the right foot leading (a regular rider: switch nollie, the same motion as a goofy rider's nollie) into a backside tailslide on a ledge, off again straight. Whole. Seen as fakie it is a noseslide. Same film. The board is drawn tipped up a little too far at 2135 and 2136.",
                      arms="Both seen but for the back wrist 2136 to 2142 (end on).", guess=[("lwri", (2136, 2142))]),

    # ---- an old news film of a skate rink (polygoon 1980, 768 by 576), still camera: pumping to and fro between two walls
    "pol_fwd": dict(moves=["pump", "wall"], grade="B", notes="One crossing of a half pipe by pumping, forwards: top of the left wall (956), bottom (974), straight legs (981), knees fold up the other wall (985), top (996). Small picture of a rider with bent-knee 1980s style. Heights along the deck normal on the walls.",
                    arms="Small picture: wrists good to a hand's breadth at best. Back arm weak 954 to 965 and 977 to 986, front arm 983 to 996.", unsure=YAW),
    "pol_fak": dict(moves=["pump", "ride_fakie", "wall"], grade="B", notes="The way back, fakie: top (999), bottom (1013.5), straight (1016), folds (1021). The other end of the board leads, so it is written as a goofy rider going forwards, mirrored. Same film.",
                    arms="Small picture. Back arm weak 996 to 1002 and 1009 to 1018, front wrist 1013 to 1026: more than half of the wrists are guesses.", unsure=YAW),
    "pol_fwd2": dict(moves=["pump", "wall"], grade="B", notes="The next crossing forwards: stretch begins (1046), bottom (1055), straight (1061), folds (1064). Same film.", arms="Small picture. Back arm weak 1044 to 1051, front arm 1055 to 1059.", unsure=YAW),

    # ---- Ilosaari best trick, 1080i: every picture is one field, 50 a second (falls and getting up 25 a second)
    "ilo_nm": dict(moves=["nose_manual", "crouch", "nollie_fakie", "kickflip", "landing_big"], grade="B", notes="Nose manual over a block, both arms balancing (202 to 284), four wheels down, nollie kickflip off its end and down a tier, lands low (334). Already in the manual at the start, film ends as he comes up. Direction from the two wheels of each axle (the block's edge agrees); flip and nose and tail by eye.",
                   arms="Both arms seen through the manual and the flip: elbows and wrists read off by eye every six pictures (0.12 s) and filled in between. Hands follow the forearms (a guess) to 322. Front arm above the head and hidden 323 to 333, front wrist weak from 343. Depth of the arms is the weak part.",
                   unsure_in=dict(kickflip=["board_yaw"])),
    "ilo_h3": dict(moves=["crouch", "heelflip", "landing_big"], grade="B", notes="Heelflip over three tiers, 50 pictures a second, from crouch to the lowest point of the landing; he then slides out (ilo_j3_fall). Back to the camera. Flip by eye. The front arm hangs straight down between the legs in the air (seen).",
                   arms="Back arm behind the body 4084 to 4099: a guess; seen after it. Front arm hanging between the legs from 4113: right by eye, but the tracker was unsure of it 4117 to 4130 and 4139 to 4149.", unsure_in=dict(crouch=ARM_R)),
    "ilo_hm": dict(moves=["ride", "crouch", "heelflip", "landing_sketchy", "landing_big", "carve_toeside", "rollaway"], grade="B", notes="The same rider lands it: heelflip over three tiers, both hands go down (5966 to 5993), he swings round on the toe side on all fours, rises and rolls on, 50 pictures a second. The flip goes 28 degrees too far and the feet press it level. "
                   "Board direction from the two wheels of each axle. This is the same save as ilo_save of the first round, whose direction (nose to the right) is wrong.",
                   arms="Back arm hidden 5884 to 5915; both arms 5937 to 5947, the back one to 5955. Hands on the ground read off by eye 5946 to 6002, the elbows between are weak (5961 to 6008). Head and trunk bent away from the camera 5946 to 5980: head a guess, trunk a guess 5961 to 5975. Front wrist hidden from 6054.",
                   unsure_in=dict(crouch=ARM_R, landing_sketchy=YAW, landing_big=YAW + ["head"])),
    "ilo_j1_fall": dict(moves=["bail"], grade="B", notes="Slides out of the landing on one hand, on to the hip (799), legs out in front (806), sits back on one hand (822), knee up (842). No board.", arms="Back arm seen throughout. Front elbow hidden 798 to 802, front wrist 800 to 802 and 808 to 810."),
    "ilo_j1_getup": dict(moves=["get_up"], grade="A", notes="From sitting: one hand behind, foot under (906), on both feet (914), hand off the ground (940), bends down to look, upright (986), walks off (1036). No board.", arms="Both seen but for the back arm 980 to 994 (filled in while it hangs) and the front wrist 948 to 952."),
    "ilo_j2_fall": dict(moves=["bail"], grade="B", notes="Slides out on to the hip (2673), sits (2680), rolls back with the legs up (2692), back down (2712), lies on his side (2740). No board.", arms="Front arm hidden 2668 to 2680 and from 2744, back arm 2678 to 2684 and from 2752. Seen otherwise."),
    "ilo_j2_getup": dict(moves=["get_up"], grade="A", notes="From lying on his side: on the elbow (2818), sits (2838), on both feet (2876), hand off (2908), upright (2936), walks (2946), bends down for the board (2984). No board.", arms="Front arm (free) seen. Back arm (the one he leans on) hidden 2816 to 2824 and 2854 to 2862. Both weak from 2980."),
    "ilo_j3_fall": dict(moves=["bail"], grade="B", notes="Feet slide away after ilo_h3: hand down (4153), feet up, hip down (4163), legs down (4168), sits (4176). No board.", arms="Both seen."),
    "ilo_j3_getup": dict(moves=["get_up"], grade="B", notes="Up from sitting in one go: reaches forward, foot under (4203), on both feet (4212), hand off (4222), upright walking (4262). Right leg hidden 4196 to 4206. No board.", arms="Front arm (the hand on the ground) seen. Back arm hidden from 4208: a guess."),
    "ilo_nb_fall": dict(moves=["bail"], grade="B", notes="The board shoots out (1726), one foot down (1738), hand down behind (1754), hip down (1765), rolls on the back (1780), legs up (1792). Side on. Sides set by hand to 1780, some points by eye; trunk bent too far back 1756 to 1770. No board.", arms="Front arm (the one that goes down) seen. Back arm behind the body 1724 to 1730 and 1752 to 1782: a guess."),
    "ilo_nb_getup": dict(moves=["get_up"], grade="A", notes="From flat on the back with the legs up: legs swing down (1838), sits (1866), foot under (1890), on both feet (1912), rises (1920), upright (1944), walks off with a hand on his forehead (1950). No board.", arms="Front arm seen but for its wrist 1860 to 1874. Back arm behind the body most of 1824 to 1930: a guess; seen from 1932 (the hand goes to the forehead)."),

    # ---- a high ollie, static camera, slow clock corrected (timing.py)
    "high_ollie": dict(moves=["crouch", "ollie", "landing"], grade="B", notes="A high ollie over a cone, static camera. The film shows every field of 1/50 s once, so pictures are 1/50 s apart (the film itself plays at 50 fields shown as whole pictures). The board turns about 35 degrees in the air, not followed. The film ends 0.16 s after the touchdown.",
                        arms="Front arm a guess from about 1010.", unsure_in=dict(ollie=["board_"])),
}
