"""What to cut from where. One line per clip: category, source id, start and end in seconds.

Every span was chosen by reading spectrograms of the recording; spans that failed the second look are listed in DROPPED with the reason.
surface: concrete, stone, asphalt, slabs, pavers, brick, wood, metal, coping, gravel, room, none.
skating=False marks recordings that are NOT of skateboarding (people, falls, shoe scuffs, places); sub= says what they stand in for.
sure=False marks recordings of skating (or of a board) where the recordist does not name the exact action; the category is my reading.
"""
HP = dict(pop=70, flick=250, catch=120, land=55, push=250, scuff=250, powerslide=150, grind=110, slide=110, lock=90, scrape=140,
          crack=60, kerb=55, coping=70, body=45, bail=45, board=80, kick=100, set=70, cheer=120, ohh=120, roll=60, murmur=110, amb=35)
CUTS = []
_seen = set()


def _src(s):
    return s if s[:3] in ("fs_", "ia_", "wc_") else ("fs_" if "_" not in s else "ia_aporee_") + s


def _add(cat, src, t0, t1, kind, surface, strength, kw):
    k = f"{cat}__{src[:28]}_{int(round(t0 * 1000))}"
    assert k not in _seen, k
    _seen.add(k)
    hp = kw.pop("hp", HP.get(cat.split("_")[0], HP["amb"] if kind == "bed" else 80))
    kw.setdefault("skating", True)
    kw.setdefault("sure", True)
    CUTS.append(dict(id=k, cat=cat, src=src, t0=t0, t1=t1, kind=kind, surface=surface, strength=strength, hp=hp, **kw))


def o(cat, src, t0, t1, surface="concrete", strength="med", **kw):
    _add(cat, _src(src), t0, t1, "oneshot", surface, strength, kw)


def loop(cat, src, t0, t1, surface, xfade=0.8, strength="med", **kw):
    _add(cat, _src(src), t0, t1, "loop", surface, strength, dict(xfade=xfade, flat=kw.pop("flat", True), **kw))


def bed(cat, src, t0, t1, xfade=4.0, **kw):
    kw.setdefault("skating", False)
    _add(cat, _src(src), t0, t1, "bed", kw.pop("surface", "none"), "light", dict(xfade=xfade, **kw))


steady = dict(snap=False, fin=.012, fout=.06)  # for pieces cut out of a sustained sound
SOUTHBANK = dict(sure=False, note="field recording at a skatepark; the action is my reading of the spectrogram")
FIELD = dict(sure=False, note="field recording of skaters; the action is my reading of the spectrogram, found with find_grinds.py")
HALFPIPE = dict(sure=False, note="recordist: a skater in the half pipe; that the hit is on its lip is my reading")
ON_COPING = dict(sure=False, note="recordist: recorder perched on the coping at FDR Skate Park; that the hit is on the coping is my reading")
MADERA = dict(sure=False, note="the recordist names skateboards and scooters on wooden ramps; which of the two is not stated")

# ------------------------------------------------------------------ tail pop
for s, a, b in [("105075", 0.0, .13), ("105076", 0, .14), ("105077", .02, .15), ("105054", .16, .30), ("105050", 0, .12), ("105073", 2.10, 2.26), ("105055", 0, .10),
                ("746602", 6.12, 6.32), ("746602", 20.88, 21.1), ("746602", 16.18, 16.4), ("515230", .01, .2), ("238976", 3.46, 3.75)]:
    o("pop_concrete", s, a, b)
o("pop_wood", "196705", .40, .72, "wood", note="skate hall, long reverb")
o("pop_wood", "ia_PatinetesSobreMadera", 341.84, 342.15, "wood", "heavy", **MADERA)
o("pop_wood", "196702", 6.148, 6.24, "wood", sure=False, note="wooden ramp, skate hall: one hard knock of the board after a jump, by my reading a tail")
# ------------------------------------------------------------------ flick, catch
for s, a, b in [("105050", .236, .365), ("105073", 2.393, 2.464), ("105077", .300, .392), ("105076", .234, .282)]:
    o("flick", s, a, b, "none", "light", snap=False, fin=.004, fout=.02, sure=False, note="the sounds between pop and catch in a named flip trick")
for s, a, b in [("515229", .197, .360), ("105078", .168, .226), ("105078", .226, .304)]:
    o("flick", s, a, b, "none", "light", snap=False, fin=.004, fout=.02, sure=False, note="the shoe along the board after the pop of a named trick, by my reading of the spectrogram")
for s, a, b in [("464123", .24, .38), ("464123", 1.19, 1.34), ("464123", 2.12, 2.27), ("464123", 2.94, 3.10), ("464121", .18, .33), ("464121", 1.06, 1.21), ("464121", 1.96, 2.12), ("464121", 2.80, 2.96)]:
    o("flick_rub", s, a, b, "none", "light", snap=False, fin=.006, fout=.05, skating=False, sub="flick", note="griptape rubbed by hand or on cloth, board not moving")
for s, a, b in [("105075", .305, .41), ("515230", .355, .432), ("515225", .380, .436), ("105073", 2.468, 2.530), ("746602", .785, .868), ("746602", 3.785, 3.856), ("746602", 16.548, 16.66)]:
    o("catch", s, a, b, "none", "light", snap=False, fin=.003, fout=.012)
for s, a, b, n in [("105054", .4935, .5245, "the tap before the landing of a named flip trick"), ("515229", .391, .442, "a tap in the air of a named ollie"), ("515229", .475, .5015, "the last tap before the landing of a named ollie"),
                   ("238976", 4.112, 4.20, "a tap of the board just after a landing"), ("238976", 4.3935, 4.47, "a tap of the board just after a landing"), ("105054", .926, 1.01, "a tap of the board just after a landing")]:
    o("catch", s, a, b, "none", "light", snap=False, fin=.002, fout=.008 if b - a < .06 else .015, sure=False, note=n + "; that it sounds like a catch is my reading")
# ------------------------------------------------------------------ landings
for s, a, b in [("105075", .415, .68), ("105076", .285, .5), ("105077", .40, .62), ("105054", .49, .75), ("105073", 2.52, 2.75), ("105074", 2.56, 2.80), ("105055", .36, .6),
                ("105064", .22, .45), ("105060", .18, .5)]:
    o("land_light", s, a, b, strength="light")
for s, a, b, kw in [("478164", 3.008, 3.19, {}), ("478164", 8.318, 8.47, {}), ("33203_38175", 56.335, 56.52, FIELD)]:
    o("land_light", s, a, b, strength="light", **kw)
for s, a, b, u in [("515230", .42, .8, "concrete"), ("746602", .86, 1.3, "concrete"), ("746602", 3.84, 4.3, "concrete"), ("746602", 23.28, 23.8, "concrete"),
                   ("238976", 3.94, 4.35, "concrete"), ("238973", .93, 1.3, "concrete"), ("119951", 5.42, 6.0, "asphalt"), ("119952", 4.6, 5.2, "asphalt"),
                   ("119952", 10.68, 11.2, "asphalt"), ("119951", 11.08, 11.6, "asphalt")]:
    o("land_heavy", s, a, b, u, "heavy", **(dict(note="longboard, hard wheels, jump on a road") if s[:3] == "119" else {}))
for s in ("568404", "568405", "568406"):
    o("land_heavy", s, .32, .95, "room", "heavy", note="indoors, room sound")
for s, a, b in [("196702", 3.86, 4.4), ("196702", 5.08, 5.6), ("196702", 5.86, 6.4), ("196702", 15.64, 16.2), ("196705", .80, 1.4)]:
    o("land_wood", s, a, b, "wood", "heavy", note="skate hall, long reverb")
for a, b in [(1.36, 1.75), (4.24, 4.6)]:
    o("land_wood", "ia_A2D2Skate", a, b, "wood", "med", sure=False)
for s, a, b in [("105079", .02, .7), ("105078", .30, .95), ("105068", .56, 1.2), ("105067", .29, .75)]:
    o("land_sketchy", s, a, b)
for s, a, b in [("56530_64659", 340.79, 341.25), ("47855_54381", 93.54, 94.0)]:
    o("land_sketchy", s, a, b, **SOUTHBANK)
# ------------------------------------------------------------------ push: what a board-mounted recorder heard, and real shoe scuffs
for s, a, b in [("540777", 3.45, 3.78), ("348329", 9.6, 9.95), ("348329", 13.08, 13.42), ("595109", 9.08, 9.48), ("595109", 7.9, 8.22)]:
    o("push", s, a, b, "concrete", "light", snap=False, fin=.06, fout=.1, hp=700, note="heard on the moving board: shoe and wheels together")
for s, a, b in [("348329", 6.74, 7.12), ("348329", 8.48, 8.76), ("348329", 14.10, 14.46), ("348329", 16.78, 17.12), ("348329", 24.24, 24.64)]:
    o("push", s, a, b, "concrete", "light", snap=False, fin=.06, fout=.1, hp=700, sure=False, note="heard on the moving board: shoe and wheels together; a push by my reading")
for s, a, b, u in [("273097", .84, 1.12, "slabs"), ("273097", 2.38, 2.80, "slabs"), ("273097", 6.14, 6.40, "slabs"), ("273097", 8.62, 8.94, "slabs"), ("273097", 10.56, 10.90, "slabs"),
                   ("272271", 5.42, 5.78, "concrete"), ("272271", 24.62, 24.95, "concrete"), ("272271", 26.35, 26.7, "concrete")]:
    o("push_shoe", s, a, b, u, "light", snap=False, fin=.015, fout=.05, hp=250, skating=False, sub="push", note="shoe sole scuffing hard ground, no board")
# ------------------------------------------------------------------ powerslide
for s, a, b in [("581378", 7.35, 8.45), ("581379", 2.85, 4.25), ("581380", 4.42, 5.7), ("746602", 32.45, 33.15), ("746602", 35.45, 36.05), ("746602", 37.65, 38.55)]:
    o("powerslide", s, a, b, "asphalt" if s[:2] == "58" else "concrete", snap=False, fin=.03, fout=.1)
for s, a, b in [("73187_85468", 73.70, 74.35), ("60113_69047", 156.97, 157.4), ("533857", 20.83, 21.4)]:
    o("powerslide", s, a, b, "concrete", snap=False, fin=.03, fout=.1, **SOUTHBANK)
for s, a, b in [("200201", 19.9, 20.28), ("200200", 27.88, 28.50)]:
    o("powerslide", s, a, b, "concrete" if s == "200201" else "pavers", snap=False, fin=.03, fout=.1, **FIELD)
# ------------------------------------------------------------------ grinds and slides
for a, b in [(1.6, 2.9), (8.4, 9.4), (12.25, 13.5), (14.6, 15.9)]:
    o("grind_metal", "655371", a, b, "metal", snap=False, fin=.03, fout=.08)
for s, a, b in [("262085", .62, 1.85), ("262079", .15, 1.7), ("262079", 2.3, 3.7), ("262079", 4.2, 5.6), ("262084", 2.4, 3.2), ("262084", 4.0, 5.1), ("262084", 5.2, 6.2), ("262084", 7.0, 7.9)]:
    o("grind_metal", s, a, b, "metal", snap=False, fin=.03, fout=.08)
for s, a, b in [("746602", 21.30, 21.95), ("746602", 21.95, 22.6), ("746602", 22.6, 23.2)]:
    o("grind_concrete", s, a, b, "concrete", **steady)
for s, a, b in [("68766_79763", 43.86, 44.2), ("68766_79763", 171.42, 171.78), ("60269_69222", 116.20, 116.5), ("60113_69047", 203.32, 203.66)]:
    o("grind_concrete", s, a, b, "concrete", **steady, **SOUTHBANK)
for s, a, b in [("478147", 315.10, 315.60), ("57670_66007", 195.03, 195.21), ("33203_38175", 55.968, 56.20), ("73187_85468", 169.485, 169.69)]:
    o("grind_concrete", s, a, b, "concrete", **steady, **FIELD)
o("grind_concrete", "105082", .03, .37, "concrete", sure=False, note="recordist's title: Slide I", **steady)
for a, b in [(1.77, 2.2), (4.43, 4.95), (6.72, 7.02)]:
    o("grind_coping", "478166", a, b, "coping", note="recordist's title: Concrete Halfpipe, Truck Grinds", **steady)
for a in (1.26, 3.28, 4.86, 6.91, 8.74):
    o("slide_metal", "348326", a, a + .5, "metal", **steady)
for s, a, b in [("478164", 2.70, 2.93), ("478164", 7.93, 8.24), ("746602", 6.46, 7.05)]:
    o("slide_ledge", s, a, b, "concrete", **steady)
for s, a, b in [("60269_69222", 4.15, 4.70), ("60113_69047", 25.6, 26.05), ("531811", 10.96, 11.32), ("477450", 195.03, 195.36)]:
    o("slide_ledge", s, a, b, "concrete", **steady, **SOUTHBANK)
for s, a, b in [("33203_38175", 85.66, 86.01), ("33203_38175", 46.36, 46.72), ("73184_85458", 293.75, 294.03)]:
    o("slide_ledge", s, a, b, "concrete", **steady, **FIELD)
for s, a, b in [("655371", .40, .66), ("655371", 7.17, 7.5), ("655371", 10.565, 10.85), ("348326", 1.20, 1.5), ("348326", 4.80, 5.1), ("348326", 6.85, 7.15), ("243766", .37, .70), ("243766", 2.13, 2.5),
                ("243766", 3.90, 4.3), ("243766", 5.57, 6.0), ("243766", 6.23, 6.7)]:
    o("lock_metal", s, a, b, "metal", "heavy")
for s, a, b, u in [("478164", 2.50, 2.69, "concrete"), ("478164", 7.86, 7.95, "concrete"), ("746602", 6.43, 6.62, "concrete"), ("746602", 21.28, 21.44, "concrete"), ("478166", 1.765, 1.90, "coping"),
                   ("478166", 4.63, 4.80, "coping")]:
    o("lock_concrete", s, a, b, u)
for a, b in [(4.567, 4.628), (6.866, 7.02), (6.735, 6.80)]:
    o("lock_concrete", "478166", a, b, "coping", sure=False, note="recordist's title: Concrete Halfpipe, Truck Grinds; that it is a truck on the edge is my reading")
o("scrape", "398883", 22.80, 23.85, "pavers", snap=False, fin=.04, fout=.1, hp=400, sure=False, note="recordist's tags: slowdown; foot or tail not stated")
o("scrape", "46880", 59.70, 60.1, "concrete", **steady, **SOUTHBANK)
for a, b in [(297.72, 298.04), (325.0, 325.3)]:
    o("scrape", "56530_64659", a, b, "concrete", **steady, **FIELD)
o("scrape", "105081", .0, .44, "asphalt", sure=False, note="recordist's title: board skids along the ground", **steady)
# ------------------------------------------------------------------ cracks, kerbs, half pipe
for a in (74.52, 75.18, 76.10, 78.35, 79.23):
    o("crack", "478165", a, a + .42, "slabs")
for t in (4.93, 7.32, 9.62, 13.10, 14.58, 62.71, 66.08):
    o("crack", "16676_19377", t, t + .36, "slabs")
for a, b in [(75.244, .115), (75.371, .14), (76.136, .09), (76.98, .115), (77.116, .12), (79.277, .13)]:
    o("crack_one", "478165", a - .004, a + b, "slabs", note="one axle over a joint")
for a, b in [(4.954, .098), (5.063, .14), (7.337, .085), (7.433, .14), (9.626, .076), (9.712, .13), (13.104, .088), (13.203, .12), (14.591, .108), (14.710, .14), (62.723, .098), (62.831, .12), (66.086, .085), (66.181, .12)]:
    o("crack_one", "16676_19377", a - .004, a + b, "slabs", note="one axle over a joint")
for a, b in [(55.81, 56.0), (56.11, 56.3), (14.27, 14.5), (11.53, 11.68), (11.70, 11.87), (28.14, 28.32), (48.76, 48.92), (32.635, 32.78), (53.415, 53.58), (18.53, 18.63)]:
    o("crack_wood", "243762", a, b, "wood", note="planks of a wooden bridge; recordist: skateboard rolling down wooden bridge")
for a, b in [(.32, .75), (44.66, 45.1), (51.46, 51.9), (62.07, 62.5), (113.42, 113.9), (120.95, 121.4), (124.02, 124.5), (183.77, 184.2)]:
    o("crack_wood", "ia_PatinetesSobreMadera", a, b, "wood", "heavy", **MADERA)
for s, a, b, n in [("478162", 6.56, 7.06, "edge hit while cruising a concrete skatepark"), ("478162", 15.27, 15.77, "edge hit while cruising a concrete skatepark"),
                   ("478162", 23.48, 24.0, "edge hit while cruising a concrete skatepark"), ("16676_19377", 6.60, 7.1, "hard joint on a campus path"), ("20743_24073", 50.06, 50.5, "hard bump on a city pavement"),
                   ("20743_24073", 99.36, 99.8, "hard bump on a city pavement")]:
    o("kerb_bump", s, a, b, "slabs" if "_" in s else "concrete", "heavy", sure=False, note=n)
for a, b in [(29.502, 29.70), (29.853, 30.02)]:
    o("kerb_bump", "478165", a, b, "asphalt", "heavy", sure=False, note="hard edges in a street at speed")
for t, d in [(.15, .35), (2.92, .35), (5.25, .3)]:
    o("coping_clack", "478166", t, t + d, "coping")
for s, a, b in [("189760", 2.765, 3.10), ("189760", 3.605, 4.0), ("189762", 8.67, 9.10), ("189762", 9.885, 10.15), ("189762", 10.16, 10.58)]:
    o("coping_clack", s, a, b, "coping", **HALFPIPE)
for a, b in [(210.84, 211.28), (499.275, 499.70), (656.445, 656.92)]:
    o("coping_clack", "630024", a, b, "coping", **ON_COPING)
for a, b in [(2.75, 4.65), (5.65, 7.45), (8.3, 9.9), (11.05, 12.6)]:
    o("roll_up", "262083", a, b, "concrete", snap=False, fin=.15, fout=.25, hp=70, note="recordist's title: Skateboard Rolling in Pool")
for a, b in [(.28, 1.5), (3.05, 4.35), (5.35, 6.65)]:
    o("roll_up", "478166", a, b, "concrete", snap=False, fin=.06, fout=.15, hp=70)
# ------------------------------------------------------------------ the board on its own
for s, a, b in [("105062", .02, .7), ("105072", 0, .42), ("196703", 2.95, 3.9), ("196703", 9.05, 9.8), ("262081", .74, 1.5)]:
    o("board_tumble", s, a, b, strength="heavy")
for s, a, b in [("56530_64659", 42.985, 43.85), ("56530_64659", 65.555, 66.55), ("56530_64659", 53.705, 54.87), ("56530_64659", 14.005, 15.0), ("56530_64659", 284.0, 284.87), ("17274_20113", 17.05, 18.0),
                ("31912_36643", 104.24, 105.0)]:
    o("board_tumble", s, a, b, strength="heavy", **SOUTHBANK)
o("board_shoot", "105081", 0.45, 1.5, "asphalt", snap=False, fin=.02, fout=.15, note="recordist's title: board skids along the ground")
o("board_shoot", "168731", 6.0, 7.45, "concrete", note="recordist: skateboard passing by and then falling")
for s, a, b, u in [("477450", 195.55, 196.75, "concrete"), ("37260_42678", 27.58, 29.4, "pavers"), ("56530_64659", 25.505, 26.25, "concrete")]:
    o("board_shoot", s, a, b, u, **SOUTHBANK)
for s in ("568428", "568429", "568430", "568431", "568432", "568433", "568434"):
    o("board_hit_wall", s, 0, .78, "room", "heavy", sure=False, note="titled 'Impact - Skateboard', indoors; the recordist does not say what it hit")
for s, a, b, n in [("515226", .12, .5, "recordist's title: popping up skateboard"), ("105051", .0, .55, "recordist's title: taking the board up"), ("196703", 6.27, 6.9, "recordist's title: taking and flipping skateboard"),
                   ("196703", 11.46, 12.0, "recordist's title: taking and flipping skateboard"), ("243767", 8.31, 8.8, "recordist: skateboard handling sounds")]:
    o("kick_up", s, a, b, sure=s in ("515226", "105051"), note=n)
for s, a, b in [("515227", .02, .48), ("515231", .5, 1.1), ("262078", .15, .8), ("262081", .32, .7), ("243767", 2.25, 2.62), ("243767", 3.92, 4.3), ("243767", 6.56, 6.95), ("243767", 10.85, 11.3), ("243767", 12.2, 12.8),
                ("196703", .24, .85)]:
    o("set_down", s, a, b, strength="light")
for a in (.01, .54, 1.14, 1.73, 2.32, 2.89, 3.49):
    o("board_tap", "515233", a, min(a + .4, 3.69), "room", note="recordist: skateboarding way of giving props to one another")
for a in (.12, 1.15, 2.3, 3.5):
    o("board_tap", "256811", a, a + .45, "slabs", note="recordist: a girl just hitting her board")
# ------------------------------------------------------------------ wheels that turn without the ground
SPUN = dict(sure=False, note="wheels of a skateboard turning free (the recordist's title names the wheel, not a trick): what is left of them in the air")
for s, a, b in [("515228", .25, 2.6), ("567042", .6, 3.2), ("567042", 3.2, 5.8), ("567045", .5, 3.0), ("567044", .5, 3.0), ("567041", .5, 3.0)]:
    o("wheel_spin", s, a, b, "none", "light", snap=False, fin=.06, fout=.3, hp=300, **SPUN)
# ------------------------------------------------------------------ whole falls at a skate spot: the board, and by the dull thuds in them probably the rider too
for s, a, b in [("46880", 92.50, 94.1), ("46880", 71.15, 71.86), ("73188_85469", 5.97, 7.25), ("73184_85458", 95.56, 97.05), ("57670_66007", 75.93, 77.0), ("46880", 41.6, 42.95)]:
    o("bail", s, a, b, "concrete", "heavy", snap=False, fin=.01, fout=.15, sure=False, note="field recording at a skate spot; a fall by my reading (board clatter with dull thuds), found with find_slams.py")
# ------------------------------------------------------------------ people (real, not from a skate spot)
for s, a, b in [("519262", .12, .5), ("519262", 1.38, 1.9), ("519262", 2.72, 3.1), ("261292", .3, .95), ("261294", .27, 1.1), ("181177", 6.7, 7.6), ("85546", .95, 2.2), ("483236", 1.4, 2.7)]:
    o("body_fall", s, a, b, "gravel" if s == "483236" else "room", "heavy", skating=False, sub="body_fall", snap=False, fin=.01, fout=.08, note="a person really falling, not at a skate spot")
# (the four shortest: one or two stand there and not a crowd; and every title is a line of the page Sources, which has 220)
for s, a, b in [("332314", .05, 1.45), ("332316", .02, 1.95), ("332318", .05, 1.5), ("332319", .02, 1.25)]:
    o("cheer", s, a, b, "none", "med", skating=False, sub="cheer", snap=False, fin=.02, fout=.15, note="a group of people outdoors, not at a skate spot")
for s, a, b in [("324890", .85, 4.0), ("324890", 6.2, 9.9), ("324890", 11.6, 15.0), ("488472", 0.02, 2.6), ("488472", 3.1, 5.4), ("397317", .4, 2.3), ("397317", 2.6, 4.45), ("395383", .4, 2.45), ("439258", 5.4, 6.45)]:
    o("ohh", s, a, b, "none", "med", skating=False, sub="ohh", snap=False, fin=.02, fout=.2, note="a small group reacting, not at a skate spot")
# ------------------------------------------------------------------ rolling loops
loop("roll_smooth", "521835", 10.2, 17.6, "concrete")
loop("roll_smooth", "521835", 18.6, 30.4, "concrete")
loop("roll_smooth", "595109", .75, 5.3, "concrete", .6)
loop("roll_smooth", "348329", 24.0, 33.0, "concrete")
loop("roll_rough", "478165", 5.0, 13.5, "asphalt")
loop("roll_rough", "478165", 40.0, 49.5, "asphalt")
loop("roll_rough", "478165", 63.0, 72.0, "asphalt")
loop("roll_rough", "wc_Cruiser_Board_Santaharjuntie_38_Tampere_in_April_27_2018", 9.0, 17.5, "asphalt", note="cruiser board, wide soft wheels")
loop("roll_rough", "wc_Cruiser_Board_Santaharjuntie_38_Tampere_in_April_27_2018", 43.0, 53.5, "asphalt", note="cruiser board, wide soft wheels")
loop("roll_rough", "620076", 1.1, 6.4, "asphalt", .6, note="longboard")
loop("roll_rough", "20743_24073", 85.0, 92.5, "concrete")
loop("roll_brick", "398883", 9.0, 15.5, "pavers", .5)
loop("roll_brick", "398883", 15.5, 21.8, "pavers", .5)
loop("roll_brick", "200200", 16.0, 19.6, "pavers", .5)
loop("roll_slabs", "16676_19377", 5.6, 16.8, "slabs", .5)
loop("roll_slabs", "16676_19377", 60.5, 70.0, "slabs", .5)
loop("roll_wood", "243762", 11.6, 20.8, "wood", note="wooden bridge")
loop("roll_wood", "243762", 24.5, 33.5, "wood", note="wooden bridge")
loop("roll_wood", "243762", 46.0, 57.0, "wood", note="wooden bridge")
loop("roll_wood", "196702", 12.6, 15.3, "wood", .4, note="wooden ramp, skate hall")
loop("roll_metal", "76135", 3.2, 12.2, "metal", skating=False, sub="roll_metal", sure=False, note="recordist: skater passing on a metallic bridge; board or inline skates not stated, and the listening model does not hear a board")
loop("roll_metal", "238522", 1.45, 2.95, "metal", .3, note="metal gutter")
loop("murmur", "129344", 8.0, 25.0, "none", 1.5, flat=False, skating=False, sub="murmur", note="outdoor crowd")
loop("murmur", "383313", 20.0, 41.0, "none", 1.5, flat=False, skating=False, sub="murmur", note="outdoor walla")
loop("murmur", "260121", 1.0, 13.5, "none", 1.2, flat=False, skating=False, sub="murmur", note="small group of adults indoors")
# ------------------------------------------------------------------ places (stereo)
bed("river", "37840_43304", 130, 186)
bed("river", "578444", 4, 50)
bed("river", "59171_67900", 96, 150)
bed("falls", "58662_67311", 9, 79, note="a waterfall of 27 m from its foot (Gufufoss): the near dam")
bed("falls", "72832_85026", 192, 262, note="a waterfall at some distance (Cascade du Liaret)")
bed("roar", "17442_20297", 21, 83, note="water over a dam, heard from where its top is gone: the long dam from afar")
bed("roar", "66490_76881", 80, 146, hp=30, note="a deep fall of water between walls")
bed("city_hum", "346658", 2, 36)
bed("city_hum", "255520", 12, 56, note="mono recording on both channels")
bed("autumn_birds", "62560_71986", 300, 366, hp=100, note="a market town at first light in January: rooks going out over it, then robins")
bed("autumn_birds", "34538_39703", 16, 78, hp=100, note="a wood at dusk in December: robins near, rooks and jackdaws far off")
bed("autumn_birds", "544126", 0, 66, hp=120, note="a windless forest in November: tits and a robin")
bed("wind_trees", "26999_31125", 1, 67, hp=120, note="strong wind in dry oak leaves, January")
bed("wind_trees", "52016_59395", 41, 107, hp=120, note="dried, curled leaves on a branch, close, a windy day in January")
bed("train_viaduct", "560909", 88, 116, xfade=0, once=True)
bed("train_viaduct", "560909", 20, 38, xfade=0, once=True)
bed("train_viaduct", "560909", 133, 171, xfade=0, once=True)
bed("train_viaduct", "545872", 4, 26, xfade=0, once=True)
bed("train_viaduct", "58201_66727", 17, 41, xfade=0, once=True)
bed("hall_tone", "212137", 60, 116)
bed("hall_tone", "212137", 6, 52)
bed("viaduct", "545844", 8, 34, note="under a viaduct between trains, faint drips")
bed("skatepark_hall", "wc_Algemene_sfeer_in_Skatepark_Amsterdam_NDSM_werf_SoundCloud_G", 45, 76, skating=True, note="skaters riding in a ship-yard hall")
bed("drips", "28106_32385", 42.5, 92.5)
bed("drips", "51884_59251", 30, 88)
bed("drips", "166326", 2, 32, note="mono recording on both channels")
o("splash", "406773", 0.0, 1.25, "none", "heavy", skating=False, sub="somebody going into the river", hp=40, snap=False, fin=.002, fout=.2, note="water, by its recordist: variations about sounds of water (FSD50K 406773): the one thing of the game that is not skateboarding; used for the fall into the river only")
o("splash", "386437", 2.85, 4.35, "none", "med", skating=False, sub="somebody going into the river", hp=60, snap=False, fin=.004, fout=.4, note="water splashing and dropping into a glass (FSD50K 386437), for the fall into the river only")
o("splash", "386437", 5.92, 6.95, "none", "med", skating=False, sub="somebody going into the river", hp=60, snap=False, fin=.004, fout=.4, note="water splashing and dropping into a glass (FSD50K 386437), for the fall into the river only")
bed("gulls", "462462", 2, 56)
bed("gulls", "67707_78376", 10, 66)
bed("gulls", "32837_37737", 12, 66)

# looked at and left out (second look)
DROPPED = {
    "pop_wood ia_PatinetesSobreMadera 202.43": "a low thump, no pop in it",
    "land_wood ia_aporee_11141 12.87 16.17 18.47 27.51 70.29 97.05 101.49, pop_wood 100.75": "hollow knocks at a skatepark; the model hears a wooden box, not a board (ctx at most 0.08)",
    "bail fs_155051 407.93": "a thud after a landing; the model hears a door slam (ctx 0.09)",
    "flick fs_105075 0.10": "background noise only",
    "land_heavy fs_515229 0.50": "limited flat (crest 6 dB)",
    "land_heavy fs_119941 0.95, fs_119943": "lands on grass",
    "land_wood fs_196702 16.85": "reverb tail, no landing",
    "land_wood ia_PatinetesSobreMadera 194.43 313.56 331.86 202.72": "dull thumps; board or scooter not known",
    "land_sketchy ia_aporee_56530 111.27": "board bouncing, not a landing",
    "push_shoe fs_272271 6.98 17.86": "footstep, not a scuff",
    "powerslide fs_154855 2.15": "limited flat (crest 4 dB)",
    "powerslide fs_204478 16.60": "too faint",
    "grind_metal fs_655371 7.35": "too faint",
    "grind_coping ia_aporee_45097 167.46 197.39": "single clacks, no grind between them",
    "lock_concrete ia_aporee_68766 171.34": "nothing left after trimming",
    "lock_concrete ia_aporee_73188 50.78": "no attack, a rumble",
    "flick_rub fs_537129": "dull rumble, no scuff in it",
    "scrape fs_105079": "wheels sliding in a revert, not a tail",
    "slide_ledge fs_105068 0.57": "also used as a landing",
    "body_fall fs_181177 1.1, fs_552724": "sub-bass thump only",
    "roll_smooth fs_478162": "joint clacks inside, would repeat in a loop",
    "roll_brick fs_537159": "distant and faint (-42 dBFS)",
    "roll_brick fs_200200 to 20.5": "a kick at 19.9 s",
    "fs_445490": "100 Hz mains tone",
    "fs_451615": "clipped in places, distant voices",
    "ia_aporee_66112": "clipped, crossing bell",
    "fs_523386": "-69 dBFS, recorder noise",
    "fs_520163": "a held horn-like tone through the pass",
    # share-alike recordings taken out of the library (a video that syncs them to pictures counts as an adaptation)
    "pop_wood ia_aporee_11141_13160 116.88 2.835": "CC BY-SA",
    "land_sketchy ia_aporee_17120_19930 139.76 68.65 144.92": "CC BY-SA",
    "powerslide ia_aporee_52347_59755 73.72": "CC BY-SA (and heard as a zipper)",
    "grind_concrete ia_aporee_42854_48855 264.03, ia_aporee_9109_10974 332.93, ia_aporee_29268_33682 24.55": "CC BY-SA",
    "slide_ledge ia_aporee_26010_52872 56.73, ia_aporee_12347_14443 26.915": "CC BY-SA",
    "coping_clack ia_aporee_45097_51236 (6), ia_aporee_1030_1486 (4); roll_up ia_aporee_1030_1486 (4)": "CC BY-SA",
    "roll_brick wc_Patineta_en_la_Universidad_de_las_Artes 0.6": "CC BY-SA",
    "autumn_birds ia_aporee_46296_52699 (2), wind_trees ia_aporee_13863_17493 (2)": "CC BY-SA",
    # looked at to replace them
    "fs_740096": "the recordist's tags name kick scooters, BMX and roller skates too, and the page adds conditions of its own to the licence",
    "fs_435213": "from under the ramps: the model hears doors and hammering (ctx at most 0.12)",
    "fs_630642 fs_630643 fs_630644": "clipped",
    "fs_189583": "a crowded undercroft, the hits stand 11 to 15 dB over the noise",
    "fs_717728": "voices over every hit (speech 0.31 to 0.61) and a noise after the hit at 36.7 that is not a board",
    "fs_630024 66.24 217.32 681.73 682.65": "clipped",
    "fs_630024 98.38 137.28 236.75 356.49 543.19": "ctx 0.46 to 0.55, or a voice in it",
    "fs_189762 3.77 12.37": "clipped",
    "fs_262083 0.3 13.2": "voices near by (speech 0.46, 0.37)",
    "ia_aporee_39082_44639": "two robins close to the microphone, not distant",
    "ia_aporee_66486_76877, ia_aporee_27513_31720": "voices and dogs, or recorded in April",
    "ia_aporee_25288_29327 30": "an engine tone at 430 Hz",
    "wind_trees ia_aporee_21507_25014, ia_aporee_20969_31010 5, ia_aporee_25288_29327 95, ia_aporee_13863_30106, ia_aporee_13863_30109": "good takes of rattling leaves and poplars, but the models hear rain (0.82 to 0.90), and the two kept ones they do not",
    "ia_aporee_66556_76960": "an airliner from 20 to 90 s",
    "ia_aporee_20969_31010 74": "a voice (speech 0.47) and a beep",
    "fs_546526 fs_483076 fs_129431": "dead leaves or rustling, but shorter than the 64 s a one-minute loop needs",
}
# recordings that were in the first library and came out of it because their licence is share-alike
SHARE_ALIKE_OUT = ("ia_aporee_11141_13160", "ia_aporee_17120_19930", "ia_aporee_42854_48855", "ia_aporee_9109_10974", "ia_aporee_29268_33682", "ia_aporee_26010_52872",
                   "ia_aporee_12347_14443", "ia_aporee_45097_51236", "ia_aporee_1030_1486", "wc_Patineta_en_la_Universidad_de_las_Artes", "ia_aporee_46296_52699",
                   "ia_aporee_13863_17493")
