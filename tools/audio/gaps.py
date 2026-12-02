"""Which asked-for categories are not filled, or only partly, from open recordings of real skateboarding.

gap_list(files) counts the built library. A category is listed when fewer than 5 one-shots (or 10 s of loop) come from
recordings where the recordist names skateboarding and the action. Entries say what stands in and where to get better.
"""
WANT = {  # category: (wanted one-shots or loop seconds, extra categories that may stand in, nearest honest substitute)
    "pop_wood": (5, ["pop_concrete", "land_wood"], "a real tail hit on a plywood ramp or wooden stage, by hand, in the dry"),
    "flick": (5, ["flick_rub"], "a real shoe dragged off the edge of a real board's griptape, close microphone"),
    "catch": (5, [], "two shoes stepped onto a real board hard, board resting on its wheels"),
    "pop_concrete": (5, [], ""), "land_light": (5, [], ""), "land_heavy": (5, [], ""), "land_wood": (5, [], ""), "land_sketchy": (5, [], ""),
    "push": (5, ["push_shoe"], "a real rubber sole scuffed on concrete (push_shoe, already in the library)"),
    "powerslide": (5, [], ""), "grind_concrete": (5, ["grind_coping"], "a real truck dragged along a concrete kerb by hand"), "grind_metal": (5, [], ""),
    "grind_coping": (5, ["grind_concrete", "coping_clack"], "a real truck dragged along pool coping or a kerb stone by hand"),
    "slide_metal": (5, [], ""), "slide_ledge": (5, [], "a real maple deck dragged along a waxed ledge by hand"), "lock_concrete": (5, [], ""), "lock_metal": (5, [], ""),
    "scrape": (5, ["board_shoot"], "a real tail dragged on concrete by hand or in a real manual"),
    "crack": (5, [], ""), "kerb_bump": (5, ["crack", "crack_wood"], "a real urethane wheel rolled into a real kerb"),
    "kerb_drop": (5, ["kerb_bump", "crack", "land_light"], "a real board rolled off a real kerb; several crack takes already hold a front and a back axle hit about 0.1 s apart, as a drop does"),
    "crack_wood": (5, [], ""),
    "coping_clack": (5, [], "a real truck dropped onto pool coping or a steel pipe by hand"), "roll_up": (5, [], ""), "bail": (5, ["board_tumble", "body_fall"], "a real rider filmed and recorded falling"),
    "body_fall": (5, ["bail"], "a body alone hitting the ground could not be had from skateboarding under an open licence; these are real people falling elsewhere, and bail holds whole falls from skate spots"),
    "board_shoot": (5, ["board_tumble"], "a real board kicked away across concrete"), "board_tumble": (5, [], ""), "board_hit_wall": (5, [], "a real board thrown at a real wall or fence"),
    "kick_up": (5, [], "a real board stepped up into the hand"), "set_down": (5, [], ""), "board_tap": (5, [], ""),
    "cheer": (5, [], "real small group outdoors, not skaters"), "ohh": (5, [], "real small group, not skaters"),
    "roll_smooth": (10, [], ""), "roll_rough": (10, [], ""), "roll_brick": (10, [], ""), "roll_wood": (10, [], ""), "roll_metal": (10, [], ""), "murmur": (10, [], "real crowds, not at a skate spot"),
    "river": (1, [], ""), "city_hum": (1, [], ""), "autumn_birds": (2, [], ""), "wind_trees": (2, [], ""), "train_viaduct": (1, [], ""), "hall_tone": (1, [], ""), "drips": (1, [], ""), "gulls": (1, [], ""),
}
PLACES = ("river", "city_hum", "autumn_birds", "wind_trees", "train_viaduct", "hall_tone", "drips", "gulls")


def gap_list(files):
    out = []
    for c, (want, alt, sub) in WANT.items():
        fs = [f for f in files if f["category"] == c]
        size = lambda g: round(sum(f["duration"] for f in g), 1) if want == 10 else len(g)
        real = [f for f in fs if f["skating"] or c in PLACES]
        named = [f for f in real if f["action_named_by_recordist"]]
        if size(named) >= want:
            continue
        stand = {a: sum(f["category"] == a for f in files) for a in alt}
        status = "empty" if not fs else "substitutes only" if not real else "filled, but some or all files are my reading of a skate recording" if size(real) >= want else "too few"
        out.append(dict(category=c, wanted=want, unit="seconds" if want == 10 else "files", from_named_skateboarding=size(named), from_skateboarding_by_my_reading=size([f for f in real if not f["action_named_by_recordist"]]),
                        from_other_real_recordings=size([f for f in fs if f not in real]), status=status, stand_ins_in_library=stand, nearest_honest_substitute=sub))
    return out
