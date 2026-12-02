extends RefCounted
## Which keys make which trick, for the side the edge is on: what is drawn at an edge (Prompts) and on the page of the tricks (Screens). It is the simulation's own choice
## (SkaterSim._pick_grind; t120 holds one against the other): W the nose, S the tail, toward the edge and away from it.

## ... "to" is toward the edge, "away" away from it
const GRINDS := {"5050": [], "nose": ["fwd"], "50": ["back"], "board": ["to"], "lip": ["away"], "noseslide": ["fwd", "to"], "crook": ["fwd", "away"], "smith": ["back", "to"], "feeble": ["back", "to"],
	"tailslide": ["back", "away"]}
const NAMES := {"5050": "50-50", "nose": "nosegrind", "50": "5-0", "board": "boardslide", "lip": "lipslide", "noseslide": "noseslide", "crook": "crooked grind", "smith": "smith grind",
	"feeble": "feeble grind", "tailslide": "tailslide"}
## The ones that are called by the side he comes from.
const SIDED := ["noseslide", "tailslide", "smith", "feeble", "lip", "crook"]
## The direction of these is pressed when he has left the ground (before that, away alone means "not this edge"); that of all others is held with LOCK before POP is let go: a tailslide
## comes 60 times of 80 so, and 7 of 70 when it is pressed in the air (play, with the grind help, Nov 29 01:30). Not at once, but when he comes down: at the jump 0 of 41, from 0.15 s on 38
## (tests/now_try.gd --named).
const LATE := ["lip"]
## In this order they are learned, after the first grind.
const LADDER := ["nose", "50", "board", "tailslide", "noseslide", "smith", "crook", "lip"]

## The page: [head, when, [name, keys held (or two lists: the edge on the left, on the right)], ...]. A key is an action; "to" and "away" as above.
const FLIPS := [["Kickflip", []], ["Heelflip", ["right"]], ["360 flip", ["back", "left"]], ["Hardflip", ["fwd", "left"]], ["Pop shove-it", ["back"]]]
const GRABS := [["Indy", []], ["Melon", ["left"]], ["Method", ["back", "right"]], ["Tail grab", ["back"]], ["Nose grab", ["fwd"]]]
const EDGE := [["50-50", "5050"], ["Nosegrind", "nose"], ["5-0", "50"], ["Boardslide", "board"], ["Lipslide (coming down)", "lip"], ["Noseslide", "noseslide"], ["Tailslide", "tailslide"], ["Crooked grind", "crook"],
	["Smith (rail: Feeble)", "smith"]]


## The keys of the stick for this grind, with the edge on this side of him (-1 left, 1 right).
static func stick(type: String, side: int) -> Array:
	var out: Array = []
	for k: String in GRINDS.get(type, []):
		out.append(("right" if side > 0 else "left") if k == "to" else (("left" if side > 0 else "right") if k == "away" else k))
	return out


## What it is called there: `right`: the edge is on his right, `faces_right`: his chest is to the right of the way he goes (left foot in front).
static func named(type: String, right: bool, faces_right: bool) -> String:
	var n: String = NAMES.get(type, type)
	return ("frontside " if right == faces_right else "backside ") + n if type in SIDED else n
