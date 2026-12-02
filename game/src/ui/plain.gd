extends RefCounted
## The words of the score and of the simulation, in words that need no knowing of the game: why something pays less, and what a knock was.

## What was done before pays less: that is the one reason that is said ("six small grey reasons", the fresh critic of round 3; "five reasons and three degrees, and I never planned by them", the fresh player). A trick on
## flat ground pays what it pays, and who holds the jump too long is told by a lesson.
const AGAIN := ["same spot", "same place"]
const DONE := "done before"
const PLACES := {"same spot": "same obstacle", "same place": "in one place"}      # the thing it was done on has been used in this run; he goes round in a small circle. (Both were "done before" until Nov 30: "Switch Crail", which had not been done, said the fresh critic of round 4, rightly: tests/done_before.gd)
const MATTERS := 0.6             # said where it pays less than that
const FELL := {"Hung up": "Got stuck on the edge", "Wedged in": "Got stuck", "Looped out of the manual": "Leaned too far back", "Went over the nose": "Leaned too far forward",
	"Caught in the tree": "Caught in the tree"}
const FIRST := [["Knocked ", "Bumped into "], ["Caught ", "Tripped over "], ["Hung up on ", "Got stuck on "]]


## Why a trick did not pay all of what it is worth, where that matters (`pay`: 0..1).
static func why(w: String, pay := -1.0) -> String:
	# "2nd time", "3rd Kickflip"
	var n := w.get_slice(" ", 0)
	if not (AGAIN.has(w) or n.length() > 2 and n.left(-2).is_valid_int()) or w.ends_with(" in a row"):
		return ""
	return PLACES.get(w, DONE) if pay < MATTERS else ""


## Why he fell.
static func fell(w: String) -> String:
	if FELL.has(w):
		return FELL[w]
	if w.begins_with("Clipped "):
		return "Touched %s in the air" % w.trim_prefix("Clipped ")
	for k: Array in FIRST:
		if w.begins_with(k[0]):
			return k[1] + w.trim_prefix(k[0])
	return w


## Why an edge was missed: one of nine reasons, of three words at most, whoever tells it (the sign, the screen, the simulation), and two words on what to do, or on which side it is. ("A dozen names for no": the last critic and the
## fresh player of round 6.)
const NO := {"wide": ["Too far", ""], "close": ["Too close", ""], "low": ["Too low", "hold longer"], "high": ["Too high", ""], "early": ["Too early", "jump later"], "late": ["Too late", "jump sooner"],
	"slow": ["Too slow", "more speed"], "fast": ["Too fast", "less speed"], "angle": ["Not along it", ""]}
## ... by the simulation's words
const OF := {"Too low for the ": "low", "Too far from the ": "wide", "Too square to the ": "angle", "Too late for the ": "late", "Too early for the ": "early", "Too fast for the ": "fast", "Too slow for the ": "slow", "Missed the ": "wide"}
const UNLOCKED := "Hold Lock to grind the "
const BESIDE := 0.25              # m beside it as he left the ground: there is no room to jump


## `side`: where it is, -1 left, 1 right, 0 nobody knows. `turn`: which way goes along it.
static func no(why: String, side := 0, turn := 0) -> String:
	var k: Array = NO.get(why, NO.wide)
	var to := String(k[1])
	if why in ["wide", "close"] and side != 0:
		to = "edge left" if side < 0 else "edge right"
	elif why == "angle" and turn != 0:
		to = "turn left" if turn < 0 else "turn right"
	return k[0] + (": " + to if to != "" else "")


## ... of the lip of a ramp, which is got on going up: in the words of its lesson
const LIP := {"Too late for the ": "Too late for the {}: hold {lock} as you go up", "Too fast for the ": "Too fast for the {}: push less before it", "Too slow for the ": "Too slow for the {}: push more before it"}
const THING := {"coping": "lip", "hubba": "ledge"}
const NO_POP := {"Off balance: no pop": "Off balance: no jump", "Past the edge: no pop": "Too late to jump"}


## `held`: LOCK was down when he left the ground, and is not to be held sooner. `at`: where the edge was as he left the ground: {side, far, turn}.
static func tell(w: String, pad := false, _off := -1.0, _leaned := false, held := false, at := {}) -> String:
	if NO_POP.has(w):
		return NO_POP[w]
	if w.begins_with(UNLOCKED):
		var of := w.trim_prefix(UNLOCKED)
		return "Hold %s to grind the %s" % [Bindings.name_of("lock", pad), THING.get(of, of)]
	for k: String in OF:
		if not w.begins_with(k):
			continue
		var what := w.trim_prefix(k)
		var why: String = OF[k]
		if what == "coping" and LIP.has(k):
			return String(LIP[k]).replace("{}", THING[what]).replace("{lock}", Bindings.name_of("lock", pad))
		if why == "late" and not held:
			return "%s: %s sooner" % [NO.late[0], Bindings.name_of("lock", pad)]
		# (the simulation says late of whoever comes within a quarter of a metre of it and is not on it: who left the ground right beside it had no room)
		if why == "late" and float(at.get("far", 9.0)) < BESIDE:
			why = "close"
		return no(why, int(at.get("side", 0)), int(at.get("turn", 0)))
	return w

