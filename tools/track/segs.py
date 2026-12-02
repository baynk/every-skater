"""The footage segments we track. Frame numbers are presentation-order frames (see video.py).

Each entry:
  file    clip, relative to refs/clips
  f       (first, last) frame, inclusive
  move    what happens, in order
  stance  'regular' (left foot forward) or 'goofy', as ridden in this segment
  view    where the camera is, seen from the skater: front (sees chest), back, nose (ahead of
          the skater), tail (behind), or a mix such as 'front-nose'
  cam     'static' tripod, 'pan' panning/zooming long lens, 'follow' moving filmer, 'still' photo burst
  open    True if the clip's licence allows the pixels in research/ check sheets
"""
OPEN = {"tricks/commons-ollie-1.ogv", "tricks/commons-ollie-2.ogv", "tricks/commons-kickflip.ogv",
        "tricks/commons-shove-it.webm", "real/commons-paris-montage.webm", "real/commons-tokyo-2023-a.webm",
        "real/commons-tokyo-2023-b.webm", "real/commons-tokyo-2023-c.webm", "real/commons-kenya.webm",
        "real/commons-ilosaarirock-best-trick.webm", "real/commons-day-of-town-0096.webm",
        "real/commons-fredrik-andersson.webm"}
MAY = "real/raw-mayhem-2021.mp4"
ELE = "real/raw-element-spain-2008.mp4"
PAR = "real/commons-paris-montage.webm"
H8A = "real/raw-hi8-late90s-a.mp4"
H8B = "real/raw-hi8-late90s-b.mp4"
PRO = "real/prod-me-myself-and-i-360p.mp4"
PAR_LENS = (540.0, 540.0, (2000, 1100))      # lens.py measured 536
ILO = "real/commons-ilosaarirock-best-trick.webm"
THP = "real/thps12-menu-real-skate-films.mp4"


def S(file, f0, f1, move="", stance="?", view="?", cam="pan", **k):
    d = dict(file=file, f=(f0, f1), move=move, stance=stance, view=view, cam=cam, open=file in OPEN or file.startswith("open/"))      # open/: fetch_open.py refuses anything else
    d.update(k)
    return d


SEGS = {
    # --- static side camera, single trick
    "ollie_c1": S("tricks/commons-ollie-1.ogv", 20, 50, "crouch, ollie, land, roll", "goofy", "front", "static"),
    "ollie_c2": S("tricks/commons-ollie-2.ogv", 37, 78, "roll, crouch, ollie, land, roll", "regular", "front", "static"),
    "kickflip_c": S("tricks/commons-kickflip.ogv", 58, 117, "roll, crouch, kickflip, land, roll", "regular", "front", "static"),
    "shoveit_c": S("tricks/commons-shove-it.webm", 30, 112, "roll, crouch, shove-it, land, roll", "goofy", "front quarter, close, hand held", "pan"),
    # --- raw-mayhem 2021, 1080p long lens
    "may_flip_slip": S(MAY, 0, 148),
    "may_rail_bail": S(MAY, 252, 345),
    "may_rail5050": S(MAY, 352, 474),
    "may_stair_roll": S(MAY, 560, 615),
    "may_bowl_slam": S(MAY, 905, 1050, noswap=True, seed=[(930, 960, 470), (946, 1040, 240), (960, 1030, 320), (966, 890, 450), (972, 790, 530), (977, 750, 610), (988, 820, 650)]),
    "may_bowl_air1": S(MAY, 1135, 1241, noswap=True),
    "may_bowl_line1": S(MAY, 1240, 1420),
    "may_bowl_line2": S(MAY, 1440, 1626),
    "may_white_grind": S(MAY, 1690, 1775),
    "may_white_grind2": S(MAY, 1850, 1910),
    "may_air2": S(MAY, 1918, 2005),
    "may_fisheye_air": S(MAY, 2010, 2090),
    "may_pump_hip": S(MAY, 2135, 2228),
    "may_hip2": S(MAY, 2440, 2560),
    "may_carve_close": S(MAY, 2888, 3003),
    "may_air3": S(MAY, 3190, 3295),
    "may_wide_air": S(MAY, 3100, 3190),
    "may_fence_kf": S(MAY, 3395, 3600),
    "may_fence_white": S(MAY, 3614, 3723, cam="static"),
    "may_fence_black": S(MAY, 3745, 3912),
    "may_fence_land": S(MAY, 3915, 4095),
    "may_cj_runout": S(MAY, 4100, 4240),
    "may_cj_air": S(MAY, 4452, 4558),
    "may_cj_air2": S(MAY, 4560, 4632),
    "may_cj_air3": S(MAY, 4635, 4735),
    "may_cj_slam": S(MAY, 4780, 4912),
    "may_rail_over": S(MAY, 5605, 5690),
    "may_cj_rail": S(MAY, 5860, 5985),
    # --- raw element Spain 2008, 480p long lens
    "ele_padollie": S(ELE, 262, 348),
    "ele_ledge_white": S(ELE, 410, 528),
    "ele_bank_flip": S(ELE, 2695, 2930),
    "ele_rail_ollie": S(ELE, 2988, 3130),
    "ele_bank_static": S(ELE, 4045, 4175, cam="static"),
    "ele_fisheye_line": S(ELE, 4420, 4660, cam="follow"),
    "ele_ledge_grind": S(ELE, 4828, 4940),
    "ele_ledge_grind2": S(ELE, 4990, 5110),
    "ele_bank_slide": S(ELE, 5290, 5400),
    "ele_ledge_man": S(ELE, 5460, 5605),
    "ele_fisheye_flip": S(ELE, 5685, 5800, cam="follow"),
    # --- Paris montage, CC BY 3.0
    "par_flip_push": S(PAR, 1030, 1130, cam="follow"),
    "par_flip0": S(PAR, 826, 900, cam="follow"),
    "par_ledge": S(PAR, 1140, 1260, cam="follow"),
    "par_push": S(PAR, 1250, 1300, cam="follow"),
    "par_black_ledge": S(PAR, 1792, 1850, cam="follow"),
    "par_black_flip": S(PAR, 1930, 2060, cam="follow"),
    "par_black_ledge2": S(PAR, 2072, 2164, cam="follow"),
    "par_barrel1": S(PAR, 2390, 2418, cam="static"),
    "par_barrel2": S(PAR, 2477, 2520, cam="static"),
    "par_static_ledge": S(PAR, 2878, 2978, cam="static"),
    "par_static_legs": S(PAR, 758, 826, cam="static"),
    # --- hi8 follow cam pushes
    "h8_push1": S(H8A, 3838, 3952, cam="follow"),
    "h8_push2": S(H8A, 4290, 4345, cam="follow"),
    "h8_push3": S(H8A, 5000, 5150, cam="follow"),
    "h8_push4": S(H8A, 5232, 5290, cam="follow"),
    "h8_bench": S(H8A, 5150, 5215, cam="follow"),
    "h8_slam": S(H8A, 3940, 4070, cam="follow"),
    "h8b_ledge": S(H8B, 0, 112),
    "h8b_ledge2": S(H8B, 540, 625),
    "h8b_flip_wall": S(H8B, 2020, 2110),
    "h8b_flip_wall2": S(H8B, 3240, 3325),
    "h8b_flip_wall3": S(H8B, 4140, 4300),
    # --- others
    "kenya_push": S("real/commons-kenya.webm", 3, 140),
    "day_ramp": S("real/commons-day-of-town-0096.webm", 205, 285),
    "day_ramp2": S("real/commons-day-of-town-0096.webm", 385, 450),
    "nyj_replay": S("real/nyjah-worlds-2023-final.mp4", 2740, 3095),
    "ilo_bail1": S(ILO, 355, 480),
    "ilo_bail2": S(ILO, 1296, 1420),
    "ilo_bail3": S(ILO, 2040, 2150),
    "ilo_land": S(ILO, 2949, 3030, seed=[(2951, 1050, 560), (2966, 850, 450)]),
    "ilo_kick": S(ILO, 3196, 3290),
    "pro_green_ledge": S(PRO, 1812, 1900),
    "pro_hubba": S(PRO, 1903, 1975),
    "pro_bench_ledge": S(PRO, 6655, 6745),
    "pro_rail": S(PRO, 4690, 4735),
    "pro_park": S(PRO, 7465, 7630),
    "pro_stairs": S(PRO, 7885, 8080),
    "pro_bench_end": S(PRO, 8455, 8590),
    "thp_mullen": S(THP, 0, 235),
    "thp_cab_rail": S(THP, 1770, 2030),
    "thp_glif_air": S(THP, 6800, 6950),
    "thp_glif_rail": S(THP, 8780, 8930),
    "thp_glif_ledge": S(THP, 7430, 7600),
    "thp_bucky_rail": S(THP, 5530, 5660),
    # --- photo bursts shown as slow slides: one entry per distinct photo, timing from physics
    "tok_a": S("real/commons-tokyo-2023-a.webm", 0, 1362, cam="still"),
    "tok_b": S("real/commons-tokyo-2023-b.webm", 0, 1175, cam="still"),
    "tok_c": S("real/commons-tokyo-2023-c.webm", 0, 1391, cam="still"),
}

# --- second round: openly licensed footage fetched by fetch_open.py and fetch_bursts.py
TB = "open/tokyo-burst-"
GOS = "open/game-of-skate/game-of-skate.mpg"
MAN = "open/maner76-school/maner76-school-MOV-"
DOT = "open/day-of-town-"
BRC = "open/brc-"
DAP = "open/da-phat/da-phat.mpeg"
ORE = "open/weekend-in-oregon/weekend-in-oregon.webm"
FRE = "open/freeride-slides/freeride-slides.webm"
SEGS.update({
    # photo bursts, ten a second
    "nis_slam": S(TB + "nishiya-3", 3820, 3848, cam="still", photos=True, fps=10.0),
    "nis5": S(TB + "nishiya-5", 4475, 4503, cam="still", photos=True, fps=10.0),
    "rus_5050": S(TB + "russell-run", 5562, 5585, cam="still", photos=True, fps=10.0),
    "rus_tre": S(TB + "russell-run", 5586, 5613, cam="still", photos=True, fps=10.0),
    "rus_bank": S(TB + "russell-run", 5614, 5619, cam="still", photos=True, fps=10.0),
    "rus_flip": S(TB + "russell-run", 5620, 5643, cam="still", photos=True, fps=10.0),
    "rus_kf50": S(TB + "russell-run", 5669, 5702, cam="still", photos=True, fps=10.0),
    "rus_tail": S(TB + "russell-run", 5703, 5727, cam="still", photos=True, fps=10.0),
    "oda_land": S(TB + "oda-run", 2925, 2936, cam="still", photos=True, fps=10.0),
    "oda_flip": S(TB + "oda-run", 2941, 2955, cam="still", photos=True, fps=10.0),
    "oda_stair": S(TB + "oda-run", 2956, 2965, cam="still", photos=True, fps=10.0),
    "oda_5050": S(TB + "oda-run", 2969, 2985, cam="still", photos=True, fps=10.0),
    "oda_kf": S(TB + "oda-run", 2986, 3022, cam="still", photos=True, fps=10.0),
    # flat ground, 640 x 480, hand held
    "gos_tre": S(GOS, 528, 640),
    "gos_fbs180": S(GOS, 1176, 1250),
    "gos_slip": S(GOS, 1540, 1640),
    "gos_bs180rev": S(GOS, 2444, 2540),
    "gos_3shove": S(GOS, 2576, 2650),
    "gos_bsflip": S(GOS, 3536, 3620),
    "gos_fall": S(GOS, 4526, 4650, fps=30.0),        # shown at half speed, every picture twice: dropped pictures leave 30 a second
    "gos_heel": S(GOS, 5150, 5232),
    "gos_indy": S(GOS, 6628, 6740, seed=[(6628, 317, 233), (6644, 317, 275), (6668, 308, 162), (6684, 310, 190), (6700, 315, 287), (6716, 345, 250), (6732, 388, 190)], fps=30.0),      # half speed from 6646
    "gos_dbl": S(GOS, 6960, 7056, fps=30.0),
    "gos_fsflip": S(GOS, 7312, 7378),
    "gos_fs180": S(GOS, 8222, 8300),
    "gos_fs180b": S(GOS, 8330, 8400),
    "gos_rev": S(GOS, 8614, 8716),
    # flat ground, phone held upright, 1080 x 1920
    "man_kf": S(MAN + "0036-1-.mp4", 225, 330),
    "man_vkf": S(MAN + "0038.mp4", 20, 178),
    "man_sketchy": S(MAN + "0034.mp4", 385, 477),
    "man_side": S(MAN + "0037-1-.mp4", 0, 58),
    "man_easy": S(MAN + "0036-1-.mp4", 668, 752),
    "man_tic": S(MAN + "0036-1-.mp4", 0, 160),
    "man_step": S(MAN + "0033.mp4", 40, 110),
    # ledges
    "fcrook": S("open/frontside-crook-gif/frontside-crook-gif.gif", 0, 30),
    "dt99_grind": S(DOT + "0099/day-of-town-0099.webm", 90, 136),
    "dt22_ledge": S(DOT + "0022/day-of-town-0022.webm", 284, 328),
    "vans_bs": S("open/vans-shop-riot-2014/vans-shop-riot-2014.webm", 826, 880),
    "brc_nosegrind": S(BRC + "go-film-skate-day/brc-go-film-skate-day.mov", 3140, 3206),
    "brc_rail": S(BRC + "re-bruce/brc-re-bruce.mov", 3126, 3180),
    "dp_ledge": S(DAP, 1728, 1765),
    "dp_manual": S(DAP, 1275, 1352),
    "ore_ledge": S(ORE, 1448, 1502),
    # walls, stairs, falls
    "brc_wallride": S(BRC + "go-film-skate-day/brc-go-film-skate-day.mov", 4972, 5050),
    "brc_wallbail": S(BRC + "go-film-skate-day/brc-go-film-skate-day.mov", 4904, 4942),
    "brc_stair_kf": S(BRC + "re-bruce/brc-re-bruce.mov", 1046, 1156),
    "brc_stair_180": S(BRC + "re-bruce/brc-re-bruce.mov", 4000, 4125),
    "br4_roll": S(BRC + "br4-promo/brc-br4-promo.mov", 892, 964),
    "br4_hands": S(BRC + "br4-promo/brc-br4-promo.mov", 737, 812),
    "br4_lying": S(BRC + "br4-promo/brc-br4-promo.mov", 1463, 1545),
    "bak_fall": S("open/baker-3-not/baker-3-not.mov", 358, 428),
    # pushing, carving, sliding
    "dp_push": S(DAP, 4698, 4764),
    "iso_push": S("open/iso-villunen/iso-villunen.webm", 1128, 1212, cam="static"),
    "iso_carve": S("open/iso-villunen/iso-villunen.webm", 962, 1030, cam="static"),
    "pe_carve1": S("open/paris-electrique/paris-electrique.webm", 2852, 2984),
    "pe_carve2": S("open/paris-electrique/paris-electrique.webm", 4092, 4194),
    "fr_slide1": S(FRE, 2062, 2140),
    "fr_slide2": S(FRE, 2950, 3000),
    "fr_slide3": S(FRE, 505, 568),
    # bowls and ramps
    "ore_axle": S(ORE, 2136, 2192),
    "ore_cope": S(ORE, 1808, 1864),
    "ore_air": S(ORE, 1916, 1978),
    "ore_air3": S(ORE, 2298, 2346),
    "ore_lip": S(ORE, 1036, 1080),
    "ore_red": S(ORE, 1138, 1182),
    "dt22_drop": S(DOT + "0022/day-of-town-0022.webm", 34, 56, seed=[(40, 350, 290), (44, 505, 315), (48, 435, 415)]),
    "dt22_melon": S(DOT + "0022/day-of-town-0022.webm", 66, 162, seed=[(68, 185, 460), (76, 320, 260), (84, 530, 280), (92, 740, 480), (111, 674, 488), (118, 688, 266), (125, 901, 368), (130, 963, 546), (142, 1070, 550), (151, 1235, 570), (160, 1340, 490)]),
    "dt22_axle": S(DOT + "0022/day-of-town-0022.webm", 203, 252, seed=[(205, 1275, 700), (208, 1305, 725), (217, 1289, 447), (223, 1227, 463), (231, 1185, 563)]),
    "dt22_slash": S(DOT + "0022/day-of-town-0022.webm", 370, 416, seed=[(382, 585, 702), (392, 805, 405), (397, 860, 411), (401, 942, 477)]),
    "dt96_spine": S("real/commons-day-of-town-0096.webm", 344, 446, seed=[(351, 827, 345), (359, 895, 273), (367, 974, 471), (372, 1056, 624), (380, 1238, 696), (390, 1296, 552), (400, 1272, 408), (410, 1488, 528), (420, 1462, 655)]),
    "pol_pump": S("open/polygoon-1980-a/polygoon-1980-a.ogv", 934, 1077, seed=[(935, 361, 302), (950, 423, 310), (974, 393, 306), (989, 447, 256), (1001, 508, 204), (1013, 427, 262), (1025, 407, 310), (1037, 387, 318), (1055, 367, 316), (1067, 431, 264), (1076, 429, 242)]),
    # the best-trick film of the first round again: interlaced, so every picture is one field (the upper or the lower one throughout), 25 a second
    "ilo_j1": S(ILO, 708, 1060, fields=True, step=2, fps=25.0, seed=[(714, 1123, 457), (724, 1067, 423), (734, 1033, 407), (744, 917, 350), (754, 867, 397), (764, 767, 547), (774, 700, 663), (784, 700, 663), (794, 650, 663), (804, 633, 687), (864, 717, 693), (924, 500, 700), (984, 500, 623), (1044, 533, 563)]),
    "ilo_j2": S(ILO, 2608, 2990, fields=True, step=2, fps=25.0, seed=[(2624, 950, 447), (2638, 817, 613), (2650, 717, 697), (2662, 667, 730), (2676, 550, 730)]),
    "ilo_j3": S(ILO, 4088, 4350, fields=True, step=2, fps=25.0, seed=[(4100, 1033, 457), (4110, 983, 390), (4120, 883, 397), (4130, 800, 530), (4140, 683, 697), (4150, 567, 713), (4160, 533, 763), (4170, 483, 763), (4180, 500, 770)]),
    # the same film at fifty fields a second: a nose manual with a nollie flip out of it, a fall out of a nose manual and up again from the back, two heelflips that fall and one that is landed
    "ilo_nm": S(ILO, 196, 420, fields=True, seed=[(198, 1413, 438), (206, 1292, 438), (222, 1204, 473), (238, 1186, 473), (254, 1123, 487), (270, 1065, 498), (286, 1006, 511), (302, 984, 511), (310, 1006, 524), (318, 1013, 579), (326, 1017, 623), (342, 1002, 625), (358, 929, 636), (374, 834, 638), (390, 764, 627)]),
    "ilo_nb": S(ILO, 1690, 2000, fields=True, step=2, fps=25.0, seed=[(1696, 1793, 351), (1704, 1730, 371), (1712, 1666, 365), (1720, 1583, 375), (1728, 1551, 359), (1736, 1468, 365), (1744, 1364, 379), (1752, 1291, 409), (1760, 1249, 419), (1768, 1207, 419), (1776, 1152, 403), (1784, 1110, 403),
                (1792, 1108, 383), (1808, 1112, 397), (1824, 1128, 407), (1840, 1203, 421), (1856, 1229, 411), (1872, 1233, 405), (1888, 1249, 405), (1904, 1253, 399), (1920, 1289, 389), (1936, 1283, 373), (1952, 1299, 383), (1960, 1358, 383)]),
    "ilo_h1": S(ILO, 704, 800, fields=True, seed=[(714, 1123, 457), (724, 1067, 423), (734, 1033, 407), (744, 917, 350), (754, 867, 397), (764, 767, 547), (774, 700, 663), (784, 700, 663), (794, 650, 663)]),
    "ilo_h3": S(ILO, 4084, 4160, fields=True, seed=[(4100, 1033, 457), (4110, 983, 390), (4120, 883, 397), (4130, 800, 530), (4140, 683, 697), (4150, 567, 713), (4160, 533, 763)]),
    "ilo_hm": S(ILO, 5860, 6076, fields=True, seed=[(5875, 1152, 538), (5900, 998, 538), (5925, 845, 422), (5950, 714, 760), (5975, 653, 722), (6000, 745, 683), (6025, 868, 645), (6050, 806, 630), (6075, 753, 622)]),
    # the follow camera of the Paris film has a very wide lens (lens.py): these are worked on as straight pictures
    "pa2_fsnose": S(PAR, 1797, 1851, cam="follow", fisheye=PAR_LENS, seed=[(1797, 725, 625), (1806, 625, 600), (1812, 640, 575), (1818, 715, 625), (1824, 675, 650), (1830, 640, 700), (1836, 675, 725), (1845, 675, 725), (1851, 600, 700)]),
    "pa2_long": S(PAR, 1934, 2168, cam="follow", fisheye=PAR_LENS, seed=[(1936, 650, 625), (1944, 600, 600), (1952, 650, 600), (1960, 560, 690), (1968, 650, 625), (1976, 675, 500), (1980, 740, 350), (1984, 725, 400), (1988, 725, 525), (1996, 750, 525), (2004, 800, 550), (2012, 825, 600), (2016, 750, 600),
                  (2020, 725, 550), (2028, 750, 625), (2036, 825, 550), (2044, 825, 500), (2052, 800, 450), (2060, 790, 450), (2068, 850, 475), (2076, 875, 500), (2084, 875, 525), (2092, 850, 525), (2100, 850, 500), (2109, 825, 600), (2115, 850, 625), (2121, 935, 550), (2124, 950, 500), (2127, 1000, 475),
                  (2133, 1025, 500), (2139, 950, 550), (2148, 900, 550), (2157, 860, 525), (2166, 850, 550)]),
    # fields of an interlaced film, 50 a second; from 940 on each field is shown for a whole picture (half speed): see HIGH_OLLIE in annot_open.py
    "high_ollie": S("open/high-ollie/high-ollie.avi", 924, 1030, cam="static", fields=True),
})

# The Tokyo clips show each photo of a 10-a-second burst for 29 (a) or 24 (b, c) film frames: take the middle of each hold.
# The photos are 4:3 in a 16:9 frame; they are worked on at 1920 x 1440.
for _n, _count, _hold in (("tok_a", 47, 29), ("tok_b", 49, 24), ("tok_c", 58, 24)):
    SEGS[_n].update(frames=[_hold // 2 + _hold * k for k in range(_count)], crop=(480, 0, 3360, 2160), size=(1920, 1440), fps=10.0)
SEGS["tok_b"].update(seed=[(492, 720, 650), (516, 730, 650), (876, 950, 690)],      # a cameraman stands in front
                     boxes={444: (640, 360, 1120, 1170), 468: (560, 350, 1020, 1170), 492: (600, 320, 990, 1180), 516: (590, 300, 1010, 1190)})

# the detector cut these riders at the waist or took somebody in the stands: crops given by hand
for _n, _b in {"rus_kf50": {5681: (520, 150, 1340, 1210), 5693: (800, 270, 1340, 1230)},
               "rus_tre": {5598: (650, 390, 1145, 1030), 5604: (890, 190, 1460, 1160)},
               "rus_tail": {5709: (820, 780, 1380, 1375), 5715: (830, 290, 1240, 1500), 5721: (580, 340, 1140, 1500)},
               "rus_flip": {5626: (350, 270, 920, 1030), 5632: (720, 300, 1010, 1040), 5638: (640, 455, 985, 1110)},
               "oda_kf": {2993: (980, 134, 1430, 1000), 3016: (650, 220, 1110, 1300), 3022: (950, 190, 1520, 1240)},
               "oda_5050": {2977: (1030, 450, 1690, 1120), 2978: (1100, 510, 1600, 1090), 2979: (1100, 510, 1530, 1100), 2981: (1010, 440, 1300, 1085)},
               "oda_land": {2925: (772, 265, 1114, 960)},
               "oda_flip": {2947: (920, 440, 1290, 1110), 2953: (1015, 280, 1340, 980)},
               "oda_stair": {2956: (716, -52, 1340, 1000), 2957: (584, -47, 1340, 960), 2962: (870, 400, 1450, 1125)},
               "dt22_melon": {66: (85, 285, 350, 958), 72: (120, 102, 420, 880), 78: (190, 0, 610, 800), 84: (325, 0, 780, 900), 90: (440, 0, 975, 1080), 108: (560, 360, 1150, 1061), 114: (310, 130, 1139, 930), 115: (272, 130, 1103, 900),
                              116: (284, 130, 1082, 770), 117: (290, 130, 1060, 740), 118: (282, 130, 1001, 720), 119: (272, 120, 985, 680), 120: (320, 115, 990, 670), 121: (331, 110, 1010, 690), 122: (340, 110, 1030, 700), 123: (370, 120, 1060, 730),
                              124: (400, 130, 1100, 760), 125: (423, 145, 1125, 800), 128: (600, 255, 1152, 826), 129: (648, 327, 1152, 830), 138: (872, 470, 1139, 797), 144: (970, 366, 1180, 740), 150: (1130, 390, 1360, 752), 156: (1180, 400, 1415, 712), 162: (1195, 395, 1428, 650)},
               "dt96_spine": {354: (694, 75, 1104, 610), 355: (705, 75, 1095, 560), 356: (715, 75, 1091, 530), 357: (725, 75, 1075, 515), 358: (735, 75, 1065, 515), 359: (750, 78, 1060, 520), 360: (765, 90, 1088, 535), 361: (765, 110, 1075, 545), 362: (765, 140, 1071, 575),
                              363: (744, 170, 1079, 610), 364: (760, 155, 1096, 635), 365: (768, 142, 1125, 665), 368: (785, 262, 1218, 775), 370: (820, 373, 1215, 850), 371: (840, 425, 1215, 853), 398: (1085, 80, 1724, 760), 402: (1093, 11, 1750, 745),
                              413: (1270, 390, 1850, 960), 414: (1290, 420, 1850, 1000), 415: (1310, 440, 1850, 1030), 416: (1340, 450, 1850, 1050), 417: (1360, 455, 1830, 1060), 418: (1365, 450, 1800, 1060), 422: (1190, 320, 1590, 1080), 428: (890, 275, 1290, 1080),
                              434: (787, 275, 1107, 1060), 440: (800, 262, 1057, 815), 446: (850, 340, 1026, 675)},
               "dt22_axle": {209: (1063, 490, 1390, 962), 213: (1055, 262, 1405, 935), 215: (1075, 222, 1414, 870), 221: (1010, 300, 1417, 874), 227: (1000, 330, 1367, 880)},
               "dt22_slash": {389: (400, 330, 900, 860), 390: (430, 300, 980, 830), 391: (470, 270, 1080, 800), 392: (490, 245, 1150, 795), 393: (480, 220, 1200, 800), 394: (490, 205, 1230, 815), 395: (510, 200, 1270, 850)},
               "dt22_drop": {43: (330, 165, 690, 560)}}.items():
    SEGS[_n]["boxes"] = _b

def through(d):
    """A crop for every picture from the first to the last given, in a straight line between the given ones."""
    k = sorted(d)
    return {n: tuple(round(d[a][i] + (d[b][i] - d[a][i]) * (n - a) / (b - a)) for i in range(4)) for a, b in zip(k, k[1:]) for n in range(a, b + 1)}


# the detector followed the spectators under the lip
SEGS["pol_pump"]["boxes"] = {
    **through({936: (320, 200, 432, 442), 938: (336, 211, 435, 445), 940: (346, 224, 451, 445), 942: (358, 240, 467, 445), 944: (365, 256, 480, 445), 946: (371, 264, 477, 435), 950: (376, 266, 472, 422), 954: (365, 264, 451, 408), 958: (362, 261, 448, 400)}),
    **through({974: (320, 192, 474, 456), 976: (333, 195, 509, 477), 978: (333, 205, 536, 493), 980: (323, 208, 560, 496), 982: (323, 208, 568, 480), 984: (328, 205, 563, 456), 986: (304, 200, 563, 429), 988: (307, 182, 560, 400), 990: (339, 170, 560, 376), 992: (374, 157, 566, 355),
               994: (400, 152, 579, 339), 996: (421, 147, 592, 336), 998: (437, 141, 611, 333), 1000: (443, 138, 624, 336), 1002: (445, 136, 643, 339), 1004: (435, 133, 653, 352), 1006: (419, 128, 653, 371), 1008: (403, 128, 627, 397), 1010: (387, 136, 592, 408),
               1012: (381, 152, 547, 416), 1014: (371, 170, 504, 432)}),
    **through({1022: (344, 243, 451, 435), 1024: (349, 248, 448, 429), 1026: (352, 253, 448, 416), 1028: (352, 256, 445, 403), 1030: (355, 253, 440, 397), 1032: (355, 256, 435, 392), 1034: (349, 259, 424, 384), 1036: (344, 259, 419, 381), 1038: (336, 259, 416, 376),
               1040: (328, 256, 403, 371), 1042: (317, 253, 392, 371), 1044: (304, 256, 384, 384), 1046: (293, 256, 384, 397), 1048: (288, 250, 381, 413)}),
    **through({1054: (293, 229, 419, 470), 1056: (320, 224, 464, 480), 1058: (349, 211, 515, 493), 1060: (344, 202, 557, 490), 1062: (360, 198, 579, 472), 1064: (368, 195, 586, 435), 1066: (368, 192, 579, 408), 1068: (360, 184, 563, 387), 1070: (362, 179, 560, 360),
               1072: (362, 179, 552, 352), 1074: (362, 179, 541, 346), 1076: (360, 176, 531, 342)})}

# the detector took up bystanders while he sat on the ground
SEGS["ilo_j1"]["boxes"] = {
    **through({860: (537, 580, 875, 791), 868: (545, 590, 870, 785), 876: (515, 605, 840, 795), 884: (485, 605, 805, 800), 892: (445, 605, 780, 815), 900: (430, 595, 757, 822), 908: (415, 597, 672, 829), 916: (421, 592, 651, 825), 924: (393, 584, 619, 825),
               932: (389, 563, 593, 816), 940: (387, 529, 587, 808)}),
    **through({980: (425, 446, 562, 805), 988: (425, 410, 587, 820), 996: (429, 389, 589, 822), 1004: (435, 387, 593, 825), 1012: (435, 387, 598, 825), 1020: (442, 387, 589, 825), 1028: (442, 387, 593, 825), 1036: (446, 385, 593, 825), 1044: (457, 385, 657, 818)})}
SEGS["ilo_j2"]["boxes"] = through({
    2674: (479, 611, 729, 837), 2684: (416, 614, 686, 833), 2694: (363, 611, 674, 828), 2704: (338, 607, 657, 821), 2714: (314, 565, 674, 816), 2724: (295, 578, 686, 821), 2734: (307, 619, 693, 816), 2744: (314, 680, 703, 816), 2754: (326, 690, 715, 823),
    2764: (338, 690, 722, 828), 2774: (351, 690, 734, 828), 2784: (368, 690, 751, 823), 2794: (380, 692, 763, 818), 2804: (387, 684, 771, 816), 2814: (411, 670, 783, 806), 2824: (448, 650, 807, 801), 2834: (496, 612, 838, 799), 2844: (540, 599, 848, 790),
    2854: (557, 595, 838, 792), 2864: (564, 587, 831, 795), 2874: (569, 580, 790, 795), 2884: (576, 575, 771, 800), 2894: (576, 575, 778, 804), 2904: (576, 558, 771, 801), 2914: (605, 510, 758, 796), 2924: (593, 461, 746, 796), 2934: (593, 437, 746, 796),
    2944: (598, 425, 758, 796), 2954: (605, 432, 807, 801), 2964: (612, 461, 848, 813), 2974: (671, 493, 897, 821), 2984: (702, 527, 945, 825), 2990: (720, 540, 975, 830)})

# the detector took up the judge in yellow while he was in the air
SEGS["ilo_hm"]["boxes"] = through({5926: (810, 325, 1005, 675), 5930: (785, 330, 990, 640), 5934: (735, 340, 960, 612), 5938: (735, 355, 960, 615), 5942: (720, 372, 930, 622), 5946: (705, 400, 915, 668), 5950: (675, 445, 890, 750),
                                   5954: (650, 490, 870, 855), 5958: (600, 560, 870, 900)})

# Second fits on the same footage: another part of it, or another stance after a half turn
for _n, _src in (("par_ledge_land", "par_static_ledge"), ("ele_man_land", "ele_ledge_man"), ("may_slam_bail", "may_bowl_slam"), ("may_carve_flat", "may_carve_close"),
                 ("kenya_manual", "kenya_push"), ("par_push2", "par_flip_push"), ("par_fakie_flip", "par_flip_push"), ("ele_rail_push", "ele_rail_ollie"),
                 ("ele_tailslide", "ele_ledge_grind"), ("ele_white_man", "ele_ledge_white"), ("ele_white_kfout", "ele_ledge_white"),
                 ("may_white_kf50", "may_fence_white"), ("may_white_dropin", "may_fence_white"), ("may_pump_roll", "may_bowl_line2"), ("may_lip_dropin", "may_bowl_line2"),
                 ("may_hip_ollie", "may_bowl_line2"), ("may_boardslide", "may_cj_rail"), ("may_boardslide2", "may_rail_over"), ("may_rail_fakie", "may_rail_over"),
                 ("may_stair_land", "may_stair_roll"), ("may_relax_goofy", "may_pump_hip"), ("may_pump_crouch", "may_pump_hip"), ("ilo_save", "ilo_land"), ("may_sit", "may_cj_rail"),
                 ("tok_b_in", "tok_b"), ("tok_b_slide", "tok_b"), ("tok_b_out", "tok_b"), ("tok_c_in", "tok_c"), ("tok_c_grind", "tok_c"), ("tok_c_out", "tok_c"),
                 ("gos_fall_body", "gos_fall"), ("gos_stumble", "gos_slip"), ("nis_heel", "nis_slam"), ("nis_sit", "nis_slam"), ("nis5_heel", "nis5"), ("nis5_fall", "nis5"),
                 ("man_kf_off", "man_kf"), ("man_sketchy_off", "man_sketchy"), ("man_side_off", "man_side"), ("man_step_off", "man_step"),
                 # named for what they turned out to be
                 ("rus_360shove", "rus_tre"), ("rus_heel", "rus_flip"), ("rus_easy", "rus_tail"), ("oda_crook", "oda_kf"),
                 ("br4_fall", "br4_roll"), ("br4_getup", "br4_roll"), ("bak_getup", "bak_fall"),
                 ("dt96_axle", "day_ramp"), ("dt96_ride", "dt96_spine"),
                 ("pa2_flip", "pa2_long"), ("pa2_push", "pa2_long"), ("pa2_easy", "pa2_long"), ("pa2_ntail", "pa2_long"), ("pol_fwd", "pol_pump"), ("pol_fak", "pol_pump"), ("pol_fwd2", "pol_pump"),
                 ("ilo_j1_fall", "ilo_j1"), ("ilo_j1_getup", "ilo_j1"), ("ilo_j2_fall", "ilo_j2"), ("ilo_j2_getup", "ilo_j2"), ("ilo_j3_fall", "ilo_j3"), ("ilo_j3_getup", "ilo_j3"),
                 ("ilo_nb_fall", "ilo_nb"), ("ilo_nb_getup", "ilo_nb"), ("ilo_nm_out", "ilo_nm")):
    SEGS[_n] = dict(SEGS[_src], alias=_src)
