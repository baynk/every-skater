extends RefCounted
## What the sign at an edge says: chosen once, and kept. The grind help is asked twenty times a second whether a jump would take the edge, and why not; said as it came, the sign changed its order several times in a second
## ("closer", "turn along", "not yet", "let go of W", "slower": the fresh critic of round 3, "and I never felt the moment in which it was right"). Now a reason is said when it has been the same for a while, at most two of
## them at one edge, each for as long as it takes to read and to do it; "now" comes at once, and stays. What helps nobody ("not yet") is not said.

const SURE := 0.3                # s a reason has to have been the same
const STAYS := 1.2               # s a reason is said, at least
const NOW_STAYS := 0.20          # ... and "now": it is true in 95 % of its time, and never there for less (0.35 and more: rounds/04/screens/sign.txt)
const REASONS := 2               # at one edge
const NOTHING := ["", "not yet"]
const LAST := "let go"           # (all that is missing to "now": it waits for nothing but to be sure)

var word := ""
var now_stays := NOW_STAYS         # (tests/now_try.gd tries others)
var _t := 9.0                    # s since it was said
var _want := ""
var _want_t := 0.0
var _said := {}


## Another edge: nothing has been said of it.
func forget() -> void:
	word = ""
	_t = 9.0
	_want = ""
	_want_t = 0.0
	_said.clear()


## What is the answer now.
func ask(w: String) -> void:
	if w in NOTHING:
		w = ""
	if w != _want:
		_want = w
		_want_t = 0.0


func tick(dt: float) -> void:
	_t += dt
	_want_t += dt
	if _want == "now":
		if word != "now":
			_say("now")
		return
	if word == "now" and _t < now_stays:
		return
	# (it is not now any more: nothing, until a reason has been the same for a while. Until Nov 30 it went on saying now for as long as that took)
	if word == "now":
		_say("")
	# (W is up: nobody is told to let go of it; and what has been read and is not so any more goes)
	if word.begins_with(LAST) and not _want.begins_with(LAST) or word != "" and _want == "" and _want_t >= SURE and _t >= STAYS:
		_say("")
	if _want == "" or _want == word or _want_t < SURE or word != "" and _t < STAYS and not _want.begins_with(LAST):
		return
	if _said.has(_want) or _said.size() < REASONS:
		_said[_want] = true
		_say(_want)


func _say(w: String) -> void:
	word = w
	_t = 0.0
