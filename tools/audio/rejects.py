"""Cuts thrown out after the listening-model scores and the final spectrogram review: cut id -> reason.
ctx = the model's "real skating" score for the recording around the cut."""
REJECT = {
    "slide_ledge__ia_aporee_33203_38175_46360": "heard as a duck (0.34), p 0.29, and only my reading",
    "grind_concrete__ia_aporee_60269_69222_116200": "heard as a zipper, ctx 0.50, and only my reading",
    "flick__fs_105077_300": "only 9 dB above the background, mostly noise",
    "land_wood__ia_A2D2Skate_4240": "a voice in it (speech 0.30), ctx 0.24",
    "land_sketchy__ia_aporee_47855_54381_93540": "a voice in it (speech 0.35), ctx 0.29",
    "powerslide__ia_aporee_60113_69047_156970": "heard as a zipper, ctx 0.48, and only my reading",
    "slide_ledge__ia_aporee_60113_69047_25600": "heard as a zipper, ctx 0.35, and only my reading",
    "grind_metal__fs_655371_8400": "too faint under its noise, ctx 0.02",
    "roll_rough__ia_aporee_20743_24073_85000": "city traffic and voices over the wheels (speech 0.32), ctx 0.02",
    "roll_smooth__fs_521835_10200": "ten seconds of it over a place are heard as another sound (p 0.10 in the bowl, 0.21 in the yard; 0.82 by itself), and the brighter the more; the next eight seconds of the same recording are not (0.93, 0.96)",
    "roll_smooth__fs_595109_750": "4.3 s, over a place p 0.06 in the bowl and 0.49 in the yard, with its top lifted 0.34 and 0.71 (the other two of smooth ground: 0.79 to 0.96)",
    "roll_rough__wc_Cruiser_Board_Santaharjun_9000": "a cruiser board, wide soft wheels: three seconds of it are heard as a game (0.62), p 0.34, ctx 0.72; without it the weakest windows of round 2 rise (0.68 to 0.89, 0.60 to 0.88)",
    "roll_rough__wc_Cruiser_Board_Santaharjun_43000": "the same: three seconds of it are heard as a game (0.62), p 0.29, ctx 0.47",
    "kerb_bump__ia_aporee_20743_24073_50060": "ctx 0.19, may not be the board",
    "kerb_bump__ia_aporee_20743_24073_99360": "ctx 0.17, may not be the board",
}
# whole recordings
REJECT_SOURCE = {
    "ia_A2D2Skate": "its page names nobody who made it, only who put it there",
    "fs_746602": "a sound designer's produced effects; how they were made is not stated, the noise is gated and the model hears zippers in the powerslides",
    "ia_PatinetesSobreMadera": "the recordist names scooters as well as skateboards; the model does not hear skateboards (ctx at most 0.37)",
}
