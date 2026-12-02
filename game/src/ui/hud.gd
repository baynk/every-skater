class_name Hud
extends Control
## What is on the screen while skating: the score, the clock, the line he is in and the places it is multiplied by, how he is
## balanced, and now and then a word. It keeps to the margins and out of his way, and nothing is drawn again that has not changed.

const Plain := preload("res://src/ui/plain.gd")
const Reach := preload("res://src/game/reach.gd")
const Prompts := preload("res://src/ui/prompts.gd")
const WhyNot := preload("res://src/ui/why_not.gd")
const EdgeWord := preload("res://src/ui/edge_word.gd")
const Ahead := preload("res://src/ui/ahead.gd")
const SongPlate := preload("res://src/ui/song_plate.gd")
const M := 64.0
## What is there at all is there to be read from two metres away, in a glance, at speed (the fresh critic of round 2: "half of the words cannot be
## read in motion"; "the moment of being paid has no weight"): the sum, the last trick and nothing else of the line, and a place when it is new.
## Smaller since round 4, when all of it was measured beside the games' (a line 3.5 % of the picture in THPS 1+2, ours was 4.7: rounds/04/measured_first): and the figure is what the line is worth, multiplied, from the
## touchdown on, with what multiplies it small beside it.
const SUM := 116
const TIMES := 64
const COUNT := 34                # how many tricks, over it
const TRICK := 46                # bold
const PTS := 42
const WHY := 42                  # why it pays less, beside it or over it (36 until a third fresh person could not read it: "too small")
const PLACE := 44                # bold
const TOTAL := 84
const TOLD := 50                 # why he fell, what ended the line (46 until then)
const SAID := 44                 # what missed (38)
const NOTE := 46
const NOTE_SUB := 36
const SONG := 38
const ARTIST := 34
const LESSON := 40
const LESSON_STEP := 50.0
const LESSON_OVER := 392.0       # in a run its last line is written so far over the foot of the picture
const KEY := 34                  # the list of keys in practice ...
const CAP := 28
const KEY_STEP := 46.0
const KEYS_UP := 78.0
const EXTRA := 34                # ... and how it was
const EXTRA_STEP := 42.0
const TOP := 116.0               # the line of writing of the total and of the clock
const ROW_UP := 112.0            # the last trick stands so far over the line of the sum, ...
const WHY_UP := 52.0             # ... and why it pays less over that, when there is no room beside it
const UNDER_BAR := 84.0          # ... and what is said of it so far under it
const PAD := Vector2(18.0, 8.0)  # so much of a plate is round a sentence
const BAL := 150.0               # the balance: half of how long it is
const NEW_PLACE := 1.3           # s that a new place is named, and ...
const NEW_GOES := 0.3
const FEW := 5                   # points: less than that is not written at all
## What is said once, at the bar, and never again (kept with the scores): a line is safe when the bar is empty (the third fresh person learned it by losing 1,160 and then 7,845).
const SAFE := "Ride on: when the bar is empty, the points are yours"
const SAFE_FROM := 300           # points a line is worth
const SAFE_READ := 1.6           # s it has to have been there
const SAFE_LONG := 5.0           # ... and it goes
const ONCE := 40
## What is won or lost: one large word, beside him, where he is looked at, and under it what it is (the fresh critic: a touch is told "in small grey text at the bottom edge"; the fresh player: "its name where I am looking").
const CALL := 72                 # bold
const CALL_SUB := 44
const CALL_SUB_WON := 36         # (a goal is a sentence: its banner is to be no larger than theirs)
const CALL_PAD := 10.0            # so much of its plate is round what stands under it (a goal's banner is to be no larger than theirs: 1.6 % of the picture; with PAD, 48 high it was 1.56 over the 60 goals; with the game's own goals of a player, 1.73)
const CALL_PLATE := 4.0
const CALL_STEP := -1.0           # (line on line: what is set is 34 high of 36)
const CALL_LONG := 1.25          # s it stands ...
const CALL_LEAST := 1.0          # ... when another waits
const CALL_FIRST := 2.4          # ... and the first time, when it says what it means
const CALL_GAP := 44.0           # from him
const CALL_WAITS := 3.0          # s that a multiplication waits for its turn: then it is old
const CALL_COL := Color(1.0, 0.86, 0.48)
const CALL_LOST := Color(0.96, 0.60, 0.48)
const GOAL := "Goal done"
const CALL_MOST := 3.9           # s, however much there is to be read
const MULT_SAYS := "every new obstacle multiplies"      # (the fresh player found it "on a page I opened after nineteen thousand frames")
const BANK_SAYS := "the points are yours"
const BAR_GONE := 0.45           # s that the piece of the bar that a touch takes is seen
const QUIET := 0.8               # s of nothing before a lesson or a name comes
## Being paid: the sum stands, larger and with a tick, then flies to the total, which jumps.
const STAND := 0.75
const STAND_LEAST := 0.45        # ... when there is something new already
const FLY := 0.40
const SMALL_SUM := 100           # less than that makes less of itself
const POP := 0.32                # how much larger it begins, and how long that takes
const POP_T := 0.24
const JUMP_T := 0.40
## ... and being lost: it is struck out, shakes, and says so.
const STRIKE_T := 0.14
const SHAKE := 14.0
const NOTE_IN := 0.12
const TELL := 1.5
const TIP := 52.0                # what could have been done about a fall stands so far under why it was one
const UP := 66.0                 # ... and how to get up so far under that
const SPUN_FROM := 200.0         # degrees between which he wanted a whole turn ...
const SPUN_TO := 340.0
const TURN_LET := 0.12           # ... with TURN down until so shortly before the ground
const SIGN_FAR := 40.0           # metres: a sign or a lamp that is further away is not kept off
const SIGNS := "res://plan/signs.json"
const NOTE_OLD := 12.0           # s that the name of a place waits for a moment in which it can be said
const WAIT := 1.2                # s that a word waits for a place where it lies on nothing


const KEYLINE := 22              # ... and the small one that says which key opens the controls (Ryan: "very small"; at 18 it could not be read in a window of 1280x720; everything else here is 30 or more)
const KEYLINE_CAP := 18
const KEYLINE_A := 0.66          # how much of it is there
const KEYLINE_SAYS := "controls and tricks"

var session: Session
var radio: Radio
var coach: Coach
var place: Stage
var best := 0
var once := {}                    # what has been said once, and is not again; kept
var says_once := true             # ... and it may be said: to who plays, and wants to be told (not in films)
var practice := false
var show_clock := true
var on := true                    # the setting: no words at all
const KEYLINE_FOR := 30.0         # s of a run for which the small line lower right stands
var _run_t := 0.0                 # s since the run began
var key_line := false             # the small line lower right is there: while somebody plays

var shown_total := 0.0
var rows: Array = []              # {name, pts, why}: what is done in the line
var out := {}                     # a line on its way out: {value, base, mult, t, lost, why, rows, places, told}
var flash := {}                   # kept for whoever asks: {text, t} while the end of the time is said
var notices: Array = []           # {text, sub, t, hold}: one after the other, under the clock
var tell := {}                    # {text, t}
var missed := {}                  # the lock that did not come, as the simulation said it: {off, leaned}
var hint := ""                    # the last thing a key did, in words
var hint_t := 0.0
var fell := {}                    # {why, t}: as long as he lies there
var him_for_test: Variant = null  # a place for him, instead of where he is
var signs: Array = []             # [x, y, z, how far it reaches]: lamps and signs of the place (tools/ui/signs.py)
var signs_for_test: Variant = null  # where they are in the picture, instead
var him := Rect2()                # where he is in the picture
var keys := []                    # what the keys do just now (practice): [[[key, ...], what], ...]
var keys_a := 1.0                 # ... and how much of it is there
var extra := []                   # what else practice says: [[what, how much], ...]
var extra_a := 1.0

var paying: Array = []            # sums on their way to the total: {value, t, y}
var _jump := 0.0                  # the total has just been paid into
var _kick := 0.0                  # the number has just been multiplied
var _line_key := 0
var _places: Array = []
var _place_names := {}
var _live := {}
var _early := ""                  # the name of a manual that is not long enough to count yet
const EARLY := 0.12               # s
const SCORE_BOX := Vector2(300.0, 76.0)
const CLOCK_BOX := Vector2(180.0, 76.0)
var _pieces := {}
var _bar_back: ColorRect
var _bar: ColorRect
var _lift := 0.0                  # how far the line's number stands higher, for a fall with much to say under it
var prompts := Prompts.new()      # what to press at an edge
var why_not := WhyNot.new()       # ... and why a jump would not take it yet
var _prompt_side := 0             # where it stands: 0 the middle, then further to the right
var _edge_look := 0.0
var _lit := false
var lit_for_test: Variant = null
var _edge_seen: Array = []
var reach_on := false             # the edge within reach is shown as he crouches
var reach_for_test: Variant = null
var _within: Array = ["", "", 0, 0.0]
var _reach := {}
var _reach_a := 0.0
var _held_t := 0.0                # s since it was said that he still holds the board
var _mark_at := Vector2.ZERO
var _meter_at := Vector2.ZERO
var _meter_on := false
var _meter := Rect2()
var _last_bal := 0.0              # where the dot was on the last edge (- left, + right)
var _meter_right := true         # it stands at his right
var _new_place := 9.0
var _keys_up := 0.0               # how much higher the list of keys stands
var big := {}                    # the large word that stands there: {text, sub, lost, t, long, at}
var early := false                # the first thirty seconds of the first run of somebody new: a lesson may stand over a small line
var quiet_t := 9.0                # s for which nothing has been said and no line has been there
var sign := EdgeWord.new()        # what the sign at an edge says
var _calls: Array = []            # ... and what waits for its turn
var _bar_gone: ColorRect          # what a touch has taken off the bar
var _bar_gone_t := 9.0
var _touched := 0                 # how often, for the end of the line
var _tell_was := {}               # what missed -> s since it was told
var _note_there := false
var _safe_want := false
var _safe_t := -1.0               # s that it stands there, -1: it does not
var _safe_a := 0.0
var _place := -1                  # where the notice stands this time (-1: nowhere yet)
var _waits := 0.0
var _song_t := 0.0
var _song_over := false           # a lamp or a sign is where the song's name stands
var _right := {}                  # what stands at the right this time, because he is where it stands otherwise
var _boxes := {}
var _dim := {}
var _dt := 0.0


## A timed run: there is the score, the bar, the clock, and one large word when something is won or lost.
func calm() -> bool:
	return not practice


func _ready() -> void:
	Ink.load_fonts()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# (what is lit in the place lies behind all that is written: a trick's name was "struck through by the yellow outline")
	for p: Array in [["edgeline", _draw_edgeline], ["lit", _draw_edgeline], ["score", _draw_score], ["clock", _draw_clock], ["number", _draw_number], ["rows", _draw_rows], ["once", _draw_once],
			["out", _draw_out], ["paid", _draw_paid], ["paid_b", _draw_paid], ["call", _draw_call], ["fell", _draw_fell], ["tell", _draw_tell], ["note", _draw_note], ["radio", _draw_radio], ["within", _draw_within], ["prompt", _draw_prompt], ["now", _draw_now], ["water", _draw_water], ["cue", _draw_cue], ["steer", _draw_steer], ["meter", _draw_meter], ["mark", _draw_mark], ["coach", _draw_coach], ["keys", _draw_keys], ["extra", _draw_extra], ["keyline", _draw_keyline]]:
		var c := Piece.new(p[1])
		c.name = p[0]
		add_child(c)
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_pieces[p[0]] = c
	_bar_back = ColorRect.new()
	_bar_back.color = Ink.PLATE
	_bar = ColorRect.new()
	_bar.color = Ink.CREAM
	_bar_gone = ColorRect.new()
	_bar_gone.color = CALL_LOST
	for b: ColorRect in [_bar_back, _bar, _bar_gone]:
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.visible = false
		add_child(b)
	resized.connect(redraw_all)


func redraw_all() -> void:
	_boxes.clear()
	for k: String in _pieces:
		(_pieces[k] as Piece).queue_redraw()


func clear() -> void:
	_run_t = 0.0
	_at_edge = {}
	_flip_after = 9.0
	_pop_grind = false
	_air_pop = false
	_up_at = -9.0
	_popped_up = false
	_try = {}
	_lit_polys = []
	_lit_t = 0.0
	shown_total = 0.0
	rows.clear()
	out = {}
	flash = {}
	tell = {}
	fell = {}
	_places = []
	_place_names = {}
	_live = {}
	_new_place = 9.0
	_safe_t = -1.0
	_safe_a = 0.0
	_lift = 0.0
	_right = {}
	paying.clear()
	big = {}
	_calls.clear()
	_touched = 0
	_tell_was.clear()
	_bar_gone_t = 9.0
	if _bar_gone != null:
		_bar_gone.visible = false
	sign.forget()
	quiet_t = 9.0
	_jump = 0.0
	hint = ""
	clear_notices()


## He has been put somewhere else: nothing of what was before stands there.
func put_back() -> void:
	out = {}
	tell = {}
	fell = {}
	big = {}
	_calls.clear()
	_safe_t = -1.0
	_safe_a = 0.0
	clear_notices()


func clear_notices() -> void:
	notices.clear()
	_note_there = false
	_place = -1
	_waits = 0.0


## The lamps and signs of the place, from the file that says where they are.
static func read_signs(path: String) -> Array:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return d.get("signs", []) if d is Dictionary else []


## Everything it ever shows, behind the loading screen: 1 and 2 as it can be, 0 as it was.
func sample(k: int) -> void:
	clear()
	var on_ := k > 0
	visible = on_
	for n: String in _pieces:
		_piece(n).put(null)
		_piece(n).key = null
	_bar.visible = on_
	_bar_back.visible = on_
	practice = k == 2
	keys_a = 1.0
	extra_a = 1.0
	_place = 0
	best = 8765432 * int(on_)
	shown_total = 1234567.0 * int(on_)
	keys = [[["Space", "L"], "hold it too: onto the lip"], [["W"], "over the lip"]] if on_ else []
	extra = [["Speed", "5.1 m/s"], ["Kickflip", "caught at 0.31 s"]] if on_ else []
	if not on_:
		return
	for b: ColorRect in [_bar_back, _bar]:
		b.position = Vector2(M, size.y - 128.0)
		b.size = Vector2(200.0, 10.0)
	var row := {"name": "Switch Frontside 360 Kickflip Melon to Switch Backside Crooked Grind", "pts": 1834, "why": "3rd Crooked Grind"}
	_live = {"name": "Manual", "pts": 605, "why": ""} if k == 1 else row
	_places = ["Gauge Rail", "Planter One"]
	out = {"value": 35267, "base": 3206, "mult": 11, "t": 0.0, "lost": k == 2, "why": "", "rows": [row, _live], "places": _places, "told": "Line over: two bumps, 35,267 paid" if k == 1 else ""}
	notices = [{"text": "Headwall Drop", "sub": "new", "t": 1.0, "hold": 2.0}]
	var lesson: Array = Coach.LESSONS[4 + 3 * int(k == 2)]
	for x: Array in [["score", [1, 1, 0.5 * int(k == 1)]], ["clock", ["9.8", 0.5] if k == 1 else ["1:58", 0.0]], ["number", [98765, 1234567890, 0.5 * int(k == 1), 0]], ["rows", [1]], ["once", [SAFE, M, size.y - 60.0]], ["out", [1, 0, 0, true, 6]], ["call", ["3 goals done Goal Banked Bump" if k == 1 else "Line over found New gap × 1234567890", "The Landing Stage and the Fish Steps: %s paid" % Ink.commas(1234567890), k == 2, Vector2(900, 300), 1, 900, CALL_SUB_WON if k == 1 else CALL_SUB]], ["paid", [1234567890, 5, 0.0]], ["mark", [1]], ["within", ["Guide Wall", "A", 0, size.y - 380.0]],
			["fell", ["Came down on the stairs", false, 0, "For a 360 hold Space and E, then E to the landing", false]], ["tell", ["Not along it: turn right", size.y - 300.0]], ["note", [1]], ["meter", [k, 0.6, 1]],
			["coach", [Coach.words(lesson[2], false), "H skips it", 3, Coach.LESSONS.size(), 0, false]], ["keys", [1]], ["extra", [1]], ["keyline", ["Tab", false, size]], ["prompt", [[{"edge": 1}, "Hold", ["pop", "+", "lock", "+", "back", "+", "left"], ", let go of", ["pop"], "try: frontside tailslide"], false, size, 0]], ["now", [k == 1, Vector2(440, 70), "let go of W the stick closer too slower faster turn along"]], ["steer", [_steer_text(k == 2), Rect2(700, 860, 500, 42)]],
			["edgeline", [[PackedVector2Array([Vector2(300, 700), Vector2(700, 740)])], k - 1]]]:
		_piece(x[0]).put(x[1] + [k])
	if radio != null and radio.now.has("title"):
		_piece("radio").put([k])


# ---- what has happened -------------------------------------------------------------------------------

func feed(sc: LineScore, stage: Stage) -> void:
	place = stage
	for f: Dictionary in sc.feed:
		match f.k:
			"open":
				out = {}
			"trick":
				if not tell.is_empty() and not tell.get("held", false) and float(tell.t) > TELL_NEW and int(f.pts) >= FEW:
					tell = {}
				var why := Plain.why(String(f.why), float(f.get("factor", 1.0)) * (LineScore.CIRCLE_PAY if f.get("tight", false) else 1.0))
				if int(f.pts) >= FEW:
					rows.append({"name": f.name, "pts": int(f.pts), "why": why})
					# (how big an obstacle is, is seen when it is named)
					if why == Plain.PLACES["same spot"] and not sc.items.is_empty():
						light(int(sc.items[-1].get("spot", 0)))
				_line_key += 1
			"mult":
				_kick = 1.0 if int(f.n) > 1 else 0.0
				if int(f.n) > 1:
					light(int(f.get("spot", 0)))
					var names := _named(sc.spots.keys())
					var first := says_once and not once.has("mult")
					_call_add("× %d" % int(f.n), MULT_SAYS if first else (names[-1] if not names.is_empty() else ""), false, "mult", CALL_FIRST if first else CALL_LONG)
			"gap":
				# (found is one of a line that was banked: a lost one is new once more. One that is known is not said: it is one of the line's obstacles)
				if not known_gaps.has(f.name) and not sc.gaps_banked.has(f.name) and not _gaps_now.has(f.name):
					_call_add("New gap", String(f.name), false, "gap")
				_gaps_now[f.name] = true
			"touch":
				_touched = int(f.n)
				if int(f.n) < 2:
					# (how much of the bar, where there is one)
					_call_add("Bump", _share_words(float(f.get("share", 0.0))) if sc.open else "", true, "touch")
					_bar_takes(float(f.get("had", 0.0)), float(f.get("left", 0.0)))
			"bank":
				# what stands there as it goes is what is put to the total
				if coach != null and int(f.value) > 0:
					coach.line_over()
				var b := _last_line(sc, int(f.value), int(f.mult))
				out = {"value": int(f.value), "base": b, "mult": int(f.mult), "t": 0.0, "lost": false, "why": "", "rows": rows.duplicate(), "places": _named(_spots_of(sc))}
				_calls = _calls.filter(func(c: Dictionary) -> bool: return c.kind != "mult")
				if big.get("kind", "") == "mult" and big.sub != MULT_SAYS:
					big = {}
				var cause := String(f.get("cause", ""))
				# (the bump before it is history as the points have their tick)
				if cause == "" and big.get("kind", "") == "touch":
					big = {}
				if cause != "":
					_call_add("Line over", "%s: %s paid" % ["two bumps" if _touched > 1 else Plain.fell(cause), Ink.commas(int(f.value))], true, "touch", 1.8)
				elif says_once and not once.has("bank") and int(f.value) >= SMALL_SUM:
					_call_add("Banked", BANK_SAYS, false, "bank", CALL_FIRST)
				_touched = 0
				rows.clear()
				_line_key += 1
				_gaps_now.clear()
				if int(f.value) > 0 and not (_popped_up and int(f.value) <= STRAY):
					paying.append({"value": int(f.value), "t": 0.0 if int(f.value) >= SMALL_SUM else STAND - STAND_LEAST, "y": _y()})
					while paying.size() > 2:
						paying.pop_front()
			"lost":
				_gaps_now.clear()
				if coach != null:
					coach.line_over()
				var worth := maxi(int(f.value), int(out_worth))
				# ("0 lost": silly to say: what was worth nothing is not lost)
				out = {} if worth <= 0 else {"value": worth, "base": worth / maxi(1, _places.size()), "mult": 1, "t": 0.0, "lost": true, "why": String(f.why), "rows": rows.duplicate(), "places": _places.duplicate()}
				_touched = 0
				if rows.is_empty() and not _live.is_empty() and not out.is_empty():
					out.rows = [{"name": _live.name, "pts": int(_live.pts), "why": ""}]
				fell = {"why": Plain.fell(String(f.why)), "tip": _tip(String(f.why)), "t": 0.0}
				rows.clear()
				_line_key += 1
				_no_bank()
			"fall":
				rows.clear()
				_line_key += 1
				_no_bank()
				fell = {"why": Plain.fell(String(f.why)), "tip": _tip(String(f.why)), "t": 0.0}
			"horn":
				flash = {"text": "Time", "t": 0.0}
			"tell":
				# (of a key, with the one that is in his hands)
				# (a manual was asked for and has come: of an edge he wanted nothing)
				if coach != null and coach.on and coach.asking == "manual" and session != null and session.sim.manual != 0:
					missed = {}
					continue
				var other: String = coach.instead(Controls.last_device_pad) if coach != null else ""
				var at_ := {} if _at_edge.is_empty() else {"side": 1 if bool(_at_edge.right) else -1, "far": _at_edge.d, "turn": _at_edge.turn}
				var says: String = _turn_tip(bool(f.right)) if f.get("tip", "") == "turn" else other if other != "" else Plain.tell(String(f.text), Controls.last_device_pad, float(missed.get("off", -1.0)), bool(missed.get("leaned", false)), bool(missed.get("held", false)), at_)
				# (he has just knocked something, and says so himself)
				if String(f.text).begins_with(NO_JUMP) and rubs_t < RUBS:
					says = "Bump: no jump"
				if other != "" or f.get("tip", "") != "" or _tells(String(f.text)):
					tell_him(says)
				missed = {}
	if not sc.open and not _gaps_now.is_empty():
		_gaps_now.clear()
	if session != null and session.score == sc:
		session.feed_read()
	else:
		sc.feed.clear()


## What missed is told to who was at an edge and tried; of the lip of a ramp, to who was asked for it. "Too late to jump" is said in practice (the fresh critic had held Space for half a second; the fresh player was told of
## an edge three times that he had not thought of).
func _tells(text: String) -> bool:
	if not calm():
		return true
	# (a jump that does not count looks like a game that does not listen: the fresh player of round 6, four times)
	if text.begins_with(NO_JUMP):
		return true
	if Plain.NO_POP.has(text):
		return false
	if text.ends_with("coping"):
		# (or who goes up at it with LOCK down and has never stood on one: a fresh person tried it three times in a run, and nothing was said)
		return coach != null and (coach.asked_for("stall") or not coach.known.has("stall") and bool(missed.get("held", false)) and session.sim.takeoff_up.y < UP_A_WALL)
	# (or the simulation has measured that he was within half a metre of it, with L down as he left the ground)
	return prompts.at_edge_t < AT_EDGE or bool(missed.get("held", false)) and float(missed.get("off", 9.0)) < MISS_NEAR


const NO_JUMP := "Off balance"
const MISS_NEAR := 0.6
const UP_A_WALL := 0.80
const TELL_NEW := 0.8            # s it has been there when something new is done, and it goes
const AT_EDGE := 1.6              # s since there was an edge to be ground beside him or before him
const TELL_AGAIN := 6.0           # s before the same is told again


## What an edge told him when he jumped for it, as the sign knew it then: `held`, LOCK was down. (The simulation tells "missed" of a third of the tries; the rest had no word at all, "often with no word why".)
var _at_edge := {}                # the edge that was nearest as he left the ground: {d, dy, right, c (how far along it he goes), turn (which way goes along it: -1 left), v}
var _air_t0 := 0.0                # when he left the ground, ...
var _air_pop := false             # ... with a jump, ...
var _pop_pow := 1.0               # ... of such power, ...
var _pop_grind := false           # ... off an edge
var _flip_after := 9.0            # s after which he flipped
var _up_at := -9.0                # when he was put back on his board
var _popped_up := false           # the jump he is in, or has just made, is of the taps that got him up
const UP_POP := 1.2               # s
const STRAY := 15                 # points
const FLIP_LATE := 0.15           # s: who flips sooner than that after leaving the ground cannot flip sooner
var _try := {}                    # {why, t, done}: he has jumped with LOCK down at an edge and nothing has been said of it


## Is FLIP to be let go of? What is turning is the last whole turn before the ground, and it is still held: held on it goes into the next one, which is not caught. (`phase` of the turn, 0 to 1; `dur` seconds of one; `rate` how
## hurried; `land_t` seconds to the ground, as the simulation reckons them.)
static func catch_cue(phase: float, dur: float, rate: float, held: bool, known: bool, land_t: float) -> bool:
	if not held or not known or dur <= 0.0:
		return false
	var left := (1.0 - phase) * dur / maxf(rate, 0.1)
	return land_t - left < dur * CUE_FLIP and land_t > 0.06


## Is TURN to be let go of? When he lets go the turn goes on for as long as it takes to stop (48 degrees at 500 a second); `psi`: how far the board is turned off his way, clockwise; the moment is the last one of these in which he still
## comes round square (or backwards) before the ground. Said a third of a second ahead: that is how long it takes to do.
static func spin_cue(psi: float, v: float, known: bool, land_t: float) -> bool:
	if not known or absf(v) < CUE_SPIN_FROM:
		return false
	var s := signf(v)
	var on := v * v / (2.0 * CUE_SPIN_STOP)
	# (degrees to go until he would come out square)
	var rem := fposmod(-(psi * s + on), 180.0)
	var t := rem / absf(v)
	if t > CUE_SPIN_AHEAD or t > land_t - 0.10:
		return false
	return t + 180.0 / absf(v) > land_t - 0.12


const CUE_FLIP := 0.95            # of a turn has to be left after it, or it is the last
const CUE_SPIN_FROM := 200.0      # degrees a second
const CUE_SPIN_STOP := 2600.0     # ... a second each second: how fast a turn stops
const CUE_SPIN_AHEAD := 0.28
const CUE := 36                   # (small)
var _cue_t := 0.0


## The drop is water: how many seconds until his way, as it is now, ends in it (-1: it does not). Riding: what he rides into, whatever stands between; in the air: where he comes down.
const WATER_AHEAD := 1.2          # s
func _water_ahead(sim: SkaterSim) -> float:
	if sim.water.is_empty() or not sim.state in [SkaterSim.S.RIDE, SkaterSim.S.AIR] or Vector2(sim.vel.x, sim.vel.z).length() < 1.5:
		return -1.0
	var air := sim.state == SkaterSim.S.AIR
	var most := WATER_AHEAD if not air else 1.4
	var t := 0.1
	while t <= most:
		var p := sim.pos + sim.vel * t
		if air:
			p.y = sim.pos.y + sim.vel.y * t - 0.5 * SkaterSim.G * t * t
		for w: Dictionary in sim.water:
			var inside: bool = p.x >= float(w.min[0]) and p.x <= float(w.max[0]) and p.z >= float(w.min[1]) and p.z <= float(w.max[1])
			if inside and (not air or p.y <= float(w.level) + 1.2):
				# (riding, he is not in it yet: from the bank on)
				return t
		t += 0.05
	return -1.0


## The word is at the place he goes in, small.
func _tick_water(sim: SkaterSim) -> void:
	var t := _water_ahead(sim) if on and calm() else -1.0
	if t < 0.0 or (sim.state == SkaterSim.S.RIDE and t > 0.9):
		_piece("water").put(null)
		return
	var at := sim.pos + sim.vel * t
	for w: Dictionary in sim.water:
		at.y = float(w.level) + 0.8
	var cam := session.cam
	var q := Vector2(size.x * 0.5, size.y * 0.35)
	if cam != null and cam.is_inside_tree() and not cam.is_position_behind(at):
		q = cam.unproject_position(at)
	var w0 := Ink.width("water", CUE, Ink.cond) + PAD.x * 2.0
	q = Vector2(clampf(q.x, M, size.x - M - w0), clampf(q.y, 140.0, size.y - 320.0))
	_piece("water").position = (q - Vector2(w0 * 0.5, 26.0)).round()
	_piece("water").put(["water", Vector2(w0, 52.0)], _clear_of("water", Rect2(q - Vector2(w0 * 0.5, 26.0), Vector2(w0, 52.0))))


func _draw_water(ci: Control) -> void:
	var k: Array = (ci as Piece).key
	Ink.plate(ci, Rect2(Vector2.ZERO, k[1]))
	Ink.on_plate(ci, k[0], Vector2(PAD.x, 26.0 + CUE * 0.34), CUE, Ink.CREAM, Ink.cond)


## The edges of an obstacle are lit for a moment when it is named, so that it is seen how much of the place is counted as one.
const LIT := 1.2                  # s
const LIT_MOST := 10              # edges
var _lit_polys: Array = []
var _lit_t := 0.0
var _lit_look := 0.0
var _lit_seen := {}


## Nothing is written there: what is lit in the place is not drawn under words.
func _off_words(p: Vector2) -> bool:
	return not _words_there().any(func(r: Rect2) -> bool: return r.has_point(p))


func _words_there() -> Array:
	var out_: Array = _word_rects().map(func(r: Rect2) -> Rect2: return r.grow(10.0))
	if _piece("score").visible:
		out_.append(Rect2(Vector2(M, TOP - 64.0), SCORE_BOX).grow(10.0))
	if not big.is_empty() and big.has("at"):
		out_.append(_call_rect().grow(10.0))
	return out_


func light(group: int) -> void:
	_lit_polys = []
	if group == 0 or session == null or session.sim.edges == null:
		return
	for P in session.sim.edges.polys:
		if P.group == group and _lit_polys.size() < LIT_MOST:
			_lit_polys.append(P.id)
	_lit_t = LIT


func _tick_light(dt: float) -> void:
	_lit_t = maxf(0.0, _lit_t - dt)
	if _lit_t <= 0.0:
		_lit_polys = []
	var cam := session.cam if session != null else null
	var p := _piece("lit")
	if _lit_polys.is_empty() or cam == null or not cam.is_inside_tree() or not on:
		p.put(null)
		return
	var lines: Array = []
	var wr := _words_there()
	# (whether something stands before it is looked at ten times a second)
	_lit_look -= dt
	var look := _lit_look <= 0.0
	if look:
		_lit_look = EDGE_LOOK
		_lit_seen = {}
	for id: int in _lit_polys:
		var P := session.sim.edges.polys[id]
		var pts := PackedVector2Array()
		var n := clampi(int(ceil(P.length / EDGE_STEP)) + 1, 2, EDGE_N)
		for k in n:
			var q: Vector3 = session.sim.edges.at(P.id, P.length * k / maxf(1.0, n - 1.0))[0] + Vector3.UP * 0.02
			var there := not cam.is_position_behind(q)
			if there and look:
				_lit_seen[id * 100 + k] = not (session.sim.wq != null and session.sim.wq.ray(cam.global_position, q) and session.sim.wq.hit_pos.distance_to(q) > 0.25 and session.sim.wq.hit_group != P.group)
			there = there and _lit_seen.get(id * 100 + k, false)
			if there:
				var at := cam.unproject_position(q)
				there = not (him.size.x > 0.0 and him.grow(4.0).has_point(at)) and not wr.any(func(r: Rect2) -> bool: return r.has_point(at))
				if there:
					pts.append(at.snapped(Vector2(0.5, 0.5)))
			if not there and pts.size() > 1:
				lines.append(pts)
			if not there:
				pts = PackedVector2Array()
		if pts.size() > 1:
			lines.append(pts)
	p.put([lines, 1] if not lines.is_empty() else null, clampf(_lit_t / 0.25, 0.0, 1.0))


## At the board, small, with the help on: what is to be let go of now.
func _tick_cue(sim: SkaterSim, dt: float) -> void:
	var w := ""
	if sim.state == SkaterSim.S.AIR and _help_there() or lit_for_test != null and sim.state == SkaterSim.S.AIR:
		if sim.flip_id != "" and sim.flip_held and catch_cue(sim.flip_phase, float(SkaterSim.FLIPS[sim.flip_id].dur), sim.flip_rate, true, sim.land_known, sim.land_t):
			w = "let go of %s" % Bindings.name_of("flip", Controls.last_device_pad)
		# (who has wound himself up keeps the key until he lands, as the lesson says)
		elif sim.flip_id == "" and sim.spin_wound < 0.5 and (sim._bits & (SkaterSim.B_LEFT | SkaterSim.B_RIGHT)) != 0 and spin_cue(_psi(sim), sim.spin_v, sim.land_known, sim.land_t):
			w = "let go of %s" % Bindings.name_of("turn_r" if sim.spin_v > 0.0 else "turn_l", Controls.last_device_pad)
	# (it is seen for a moment, and does not blink; on the ground it is gone)
	_cue_t = 0.2 if w != "" else (_cue_t - dt if sim.state == SkaterSim.S.AIR else 0.0)
	if w == "" and _cue_t > 0.0:
		w = String(_piece("cue").key[0]) if _piece("cue").visible and _piece("cue").key is Array else ""
	if w == "":
		_piece("cue").put(null)
		return
	var tw := Ink.width(w, CUE, Ink.cond) + PAD.x * 2.0
	var at := Vector2(him.end.x + 18.0 if him.size.x > 0.0 else size.x * 0.58, him.end.y - 96.0 if him.size.x > 0.0 else size.y * 0.6)
	at.x = clampf(at.x, M, maxf(M, size.x - M - tw))
	at.y = clampf(at.y, 120.0, size.y - 320.0)
	_piece("cue").position = at.round()
	_piece("cue").put([w, CUE, Vector2(tw, 52.0)], 1.0)


func _psi(sim: SkaterSim) -> float:
	var v := Vector3(sim.vel.x, 0.0, sim.vel.z)
	var f := Vector3(sim.fwd.x, 0.0, sim.fwd.z)
	return 0.0 if v.length() < 0.8 or f.length() < 0.1 else -rad_to_deg(v.signed_angle_to(f, Vector3.UP))


func _draw_cue(ci: Control) -> void:
	var k: Array = (ci as Piece).key
	var r := Rect2(Vector2.ZERO, k[2])
	Ink.plate(ci, r)
	Ink.on_plate(ci, k[0], Vector2(PAD.x, r.size.y * 0.5 + CUE * 0.34), CUE, Ink.CREAM, Ink.cond)


func edge_event(e: Dictionary, held: bool) -> void:
	var now_: float = float(e.get("t", session.sim.time if session != null else 0.0))
	match String(e.e):
		"pop":
			_pop_pow = float(e.get("pow", 1.0))
			_pop_grind = bool(e.get("grind", false))
		"flip":
			_flip_after = now_ - _air_t0
		"respawn":
			_up_at = now_
		"air":
			_air_t0 = now_
			_air_pop = e.get("kind", "") == "pop"
			_flip_after = 9.0
			_popped_up = _air_pop and now_ - _up_at < UP_POP and now_ >= _up_at
			_at_edge = _edge_facts(session.sim) if session != null else {}
			_try = {}
			if e.get("kind", "") == "pop" and held and prompts.at_edge_t < AT_EDGE and not prompts._seen.is_empty():
				_try = {"why": "now" if prompts.takes else why_not.said, "side": 1 if bool(prompts._seen.get("right", true)) else -1, "done": false}
			elif e.get("kind", "") == "pop" and held and session != null:
				# (an edge by him that the screen has no line for: too high, across, too far off)
				var w := _edge_by(session.sim)
				if w != "":
					_try = {"why": "", "text": w, "done": false}
		"lock", "missed", "wall", "bail":
			_try = {}
		"land":
			if not _try.is_empty():
				_try.done = true


## An edge by him (horizontally not further than that, no lower than his wheels and not higher than a jump goes) of which nothing else is said: why it is none for him ("" : there is none, or it is one he could have had).
const BY_FAR := 2.5
const BY_HIGH := 0.85
const BY_REACH := 1.6


func _edge_by(sim: SkaterSim) -> String:
	var f := _edge_facts(sim)
	if f.is_empty():
		return ""
	var side := 1 if bool(f.right) else -1
	return Plain.no("high") if f.dy > BY_HIGH else (Plain.no("angle", side, f.turn) if f.c < 0.47 else (Plain.no("wide", side) if f.d > BY_REACH else ""))


## ... by what there is to know of it as he left the ground.
func _no_of(w: String, side: int, f: Dictionary) -> String:
	match w:
		"closer":
			return Plain.no("wide", side)
		"too close":
			return Plain.no("close", side)
		"turn left":
			return Plain.no("angle", side, -1)
		"turn right":
			return Plain.no("angle", side, 1)
		"faster":
			return Plain.no("slow")
		"slower":
			return Plain.no("fast")
	if f.is_empty():
		return Plain.no("wide", side)
	side = 1 if bool(f.right) else -1
	if f.dy > BY_HIGH:
		return Plain.no("high")
	if f.c < 0.47:
		return Plain.no("angle", side, f.turn)
	if f.d > CLOSER:
		return Plain.no("wide", side)
	if f.d < Plain.BESIDE:
		return Plain.no("close", side)
	return Plain.no("slow" if f.v < 2.4 else "late")


func tell_miss() -> void:
	tell_him(_no_of("", 0, _at_edge))


func _edge_facts(sim: SkaterSim) -> Dictionary:
	if sim.edges == null:
		return {}
	var hv := Vector3(sim.vel.x, 0.0, sim.vel.z)
	if hv.length() < 1.5:
		return {}
	var way := hv.normalized()
	var r := Vector3(BY_FAR, 2.0, BY_FAR)
	var best := 9.0
	var out_ := {}
	for id in sim.edges.in_box(sim.pos - r, sim.pos + r):
		var P := sim.edges.polys[sim.edges.seg_poly[id]]
		if P.kind in ["coping", "kerb"] or P.length < 1.0:
			continue
		var p0: Vector3 = sim.edges.seg_a[id]
		var ab: Vector3 = sim.edges.seg_b[id] - p0
		var ht := Vector3(ab.x, 0.0, ab.z)
		if ht.length() < 0.2:
			continue
		var f := clampf(EdgeSet.closest_t(p0, p0 + ab, sim.pos), 0.0, 1.0)
		var q := p0 + ab * f
		var d := Vector2(q.x - sim.pos.x, q.z - sim.pos.z).length()
		var dy := q.y - sim.pos.y
		if d > BY_FAR or dy < -0.2 or dy > 1.6 or d >= best:
			continue
		best = d
		var t := ht.normalized() * (1.0 if way.dot(ht) >= 0.0 else -1.0)
		out_ = {"d": d, "dy": dy, "right": (q - sim.pos).dot(way.cross(Vector3.UP)) > 0.0, "c": way.dot(t), "turn": -1 if way.cross(t).y > 0.0 else 1, "v": hv.length()}
	return out_


## The simulation says what it has to say of it in the same moment: what it does not say is said now.
func _tick_edge_tell() -> void:
	if _try.is_empty() or not _try.done:
		return
	var w: String = _try.why
	var text: String = _try.get("text", "")
	if text == "":
		text = _no_of(w, int(_try.get("side", 0)), _at_edge)
	var far: bool = _try.has("text")
	_try = {}
	# (a miss after the last grind wakes the sign for a while)
	prompts.miss()
	if not far and not _tells("Missed"):
		return
	_tell_was.erase(text)
	tell_him(text)


func tell_him(text: String) -> void:
	if calm() and float(_tell_was.get(text, 99.0)) < TELL_AGAIN:
		return
	_tell_was[text] = 0.0
	tell = {"text": text, "t": 0.0}


## A large word: what is won, ...
func won(text: String, sub := "") -> void:
	_call_add(text, sub, false, "won", 1.8)


## ... and what is lost, which does not wait.
func _call_add(text: String, sub: String, lost: bool, kind: String, long := CALL_LONG) -> void:
	var c := {"text": text, "sub": sub, "lost": lost, "kind": kind, "long": long, "t": 0.0, "waits": 0.0}
	# (what is done with one line is one word: "the queue of finished goals", a fresh person)
	if kind == "won" and text == GOAL:
		for x: Dictionary in _calls:
			if x.get("goals", 0) > 0:
				x.goals += 1
				x.text = "%d goals done" % x.goals
				(x.names as Array).append(sub)
				# (two lines: a list of five covered the skating for seconds; the page at the end has all of them)
				x.sub = "\n".join(x.names) if x.goals < 3 else "%s\nand %d more" % [x.names[0], x.goals - 1]
				return
		c["goals"] = 1
		c["names"] = [sub]
	if kind == "mult":
		# (the newest is what it is multiplied by)
		for i in _calls.size():
			if _calls[i].kind == "mult":
				_calls[i] = c
				return
	if lost:
		_calls = _calls.filter(func(x: Dictionary) -> bool: return x.kind != "mult" and x.kind != "touch")
		# (what is won and could not be read yet comes again)
		if not big.is_empty() and not big.kind in ["mult", "touch"] and float(big.t) < CALL_LEAST:
			big.t = 0.0
			_calls.push_front(big)
		big = {}
		_calls.push_front(c)
	else:
		_calls.append(c)


## The word about points that are safe is not said after a loss ("Banked: the points are yours" beside "169 lost"): it comes the next time something is banked.
func _no_bank() -> void:
	_calls = _calls.filter(func(c: Dictionary) -> bool: return c.kind != "bank")
	if big.get("kind", "") == "bank":
		big = {}


static func _share_words(share: float) -> String:
	if is_equal_approx(share, 0.5):
		return "half of the bar"
	if absf(share - 1.0 / 3.0) < 0.01:
		return "a third of the bar"
	return "%d %% of the bar" % int(round(share * 100.0)) if share > 0.0 else ""


## The piece that goes is red for a moment.
func _bar_takes(had: float, left: float) -> void:
	var k := 380.0 / LineScore.PATIENCE
	_bar_gone_t = 0.0
	_bar_gone.set_meta("from", clampf(left, 0.0, LineScore.PATIENCE) * k)
	_bar_gone.set_meta("to", clampf(had, 0.0, LineScore.PATIENCE) * k)


## What he could have done about it: who wanted a whole turn off the flat, TURN down all the way, and was not wound up for it.
func _tip(why: String) -> String:
	# ("clear, but not which key")
	if why == "Looped out of the manual":
		return "Tap %s as he leans back" % ("the stick up" if Controls.last_device_pad else Bindings.name_of("fwd"))
	# (a flip that was begun too late is not a flip that was not caught)
	if why in ["Landed before the catch", "Board still turning"]:
		# (there is no sooner: the air was too short for it)
		if _flip_after < FLIP_LATE:
			return "Hold %s longer for a flip" % Bindings.name_of("pop", Controls.last_device_pad) if _air_pop and not _pop_grind and _pop_pow < 0.8 else ""
		return "%s sooner: a flip takes a third of a second" % Bindings.name_of("flip", Controls.last_device_pad)
	# (W was down as he landed)
	if why == "Went over the nose":
		# ("the stick up" is push everywhere else: to let go of it is what is meant)
		return "Let go of the stick as you land: held up, it is a nose manual" if Controls.last_device_pad else "Let go of %s as you land: with it, it is a nose manual" % Bindings.name_of("fwd")
	# (off an edge: which key would have held him. The dot goes to the side he falls to, the other side's key brings it back)
	if why in ["Fell off the rail", "Fell off the ledge", "Fell off the coping"] and absf(_last_bal) > 0.05:
		return "Tap %s as the dot goes %s" % [Bindings.name_of("left" if _last_bal > 0.0 else "right") if not Controls.last_device_pad else ("the stick left" if _last_bal > 0.0 else "the stick right"), "right" if _last_bal > 0.0 else "left"]
	# (he wanted to ride the wall)
	if coach != null and why.contains("wall"):
		var w := coach.instead(Controls.last_device_pad)
		if w != "":
			return w
	# (what to do about it, not only what it was: "the text says only what he hit, never what to do")
	if why.begins_with("Hit the") or why.begins_with("Caught the") or why.begins_with("Tripped over") or why.begins_with("Knocked the") or why.begins_with("Came down on the"):
		if why.contains("steps") or why.contains("stairs"):
			return "%s" % "jump them, or Space held up a kerb".replace("Space", Bindings.name_of("pop", Controls.last_device_pad))
		if why.contains("wall") or why.contains("ramp"):
			return "go round it"
		return "jump it or go round"
	if session == null or why != "Landed sideways":
		return ""
	var s := session.sim
	if s.takeoff_kind != "pop" or s.takeoff_up.y <= 0.8 or s.spin_wound >= 0.5 or s.turn_rel > TURN_LET or absf(s.spin_total) < SPUN_FROM or absf(s.spin_total) > SPUN_TO:
		return ""
	return _turn_tip(s.spin_total > 0.0)


## ... with the keys he has.
func _turn_tip(right: bool) -> String:
	var turn := Bindings.name_of("turn_r" if right else "turn_l", Controls.last_device_pad)
	return "For a 360 hold %s and %s together, %s until you land" % [Bindings.name_of("pop", Controls.last_device_pad), turn, turn]


var known_gaps := {}              # gaps found before this run
var _gaps_now := {}               # gaps of the open line
var out_worth := 0                # what the open line was worth when it was last drawn


## The base of the line that has just been banked: whole, so that times the places it is the line.
func _last_line(sc: LineScore, value: int, mult: int) -> int:
	for i in range(sc.lines.size() - 1, -1, -1):
		if int(sc.lines[i].value) == value and int(sc.lines[i].mult) == mult:
			return int(sc.lines[i].base)
	return value / maxi(1, mult)


func _spots_of(sc: LineScore) -> Array:
	return sc.lines[-1].spots if not sc.lines.is_empty() else []


## A word under the clock: a gap, a goal, what a key has done. They wait for one another.
func notice(text: String, sub := "", hold := 2.0) -> void:
	if not notices.is_empty() and notices[-1].text == text:
		notices[-1].t = minf(notices[-1].t, NOTE_IN)
		return
	notices.append({"text": text, "sub": sub, "t": 0.0, "hold": hold})
	if notices.size() > 4:
		notices.remove_at(1)


## A key has done something.
func say(text: String) -> void:
	hint = text
	hint_t = 0.0
	for i in range(notices.size() - 1, -1, -1):
		if notices[i].get("key", false):
			notices.remove_at(i)
	notices.push_front({"text": text, "sub": "", "t": 0.0, "hold": 1.9, "key": true})


## An obstacle's name: its own, or the gap's that goes over it.
func spot_name(sc: LineScore, spot: int) -> String:
	if spot >= LineScore.WALLS:
		return sc.wall_name(spot)
	if spot >= 10000:
		return String(sc.gaps[spot - 10000].name) if spot - 10000 < sc.gaps.size() else ""
	var st: Stage = place if place != null else (session.stage if session != null else null)
	return st.group_name(spot) if st != null else ""


func _named(spots: Array) -> Array:
	var list: Array = []
	for k in spots:
		if not _place_names.has(k):
			_place_names[k] = spot_name(session.score, int(k))
		if _place_names[k] != "":
			list.append(_place_names[k])
	return list


## The places of the open line, the first one too.
func places() -> Array:
	return _places if session != null and session.score.open else []


## A jump of the taps that got him up, alone: ten points of the score's, and nothing to be shown. ("A stray Ollie ... it started lines of its own": the last critic of round 6.)
func _stray() -> bool:
	if not _popped_up:
		return false
	var it := session.score.items if session.score.open else []
	if it.size() > 1 or it.size() == 1 and (int(it[0].pts) > STRAY or not String(it[0].name).ends_with("Ollie")):
		return false
	return _live.is_empty() or String(_live.get("name", "")).ends_with("Ollie") and int(_live.get("pts", 0)) <= STRAY


## How many tricks the open line has, where that is said: over the x.
func _tricks() -> int:
	var sc := session.score
	return sc.items.size() if sc.open and sc.mult > 1 and sc.items.size() > 1 else 0


func _tricks_says() -> String:
	return "%d tricks" % _tricks()


## What stands there for the line: {base, mult, value, lost}.
func shown_line() -> Dictionary:
	var sc := session.score
	if sc.open or not _live.is_empty():
		var b := int(round(sc.base)) + int(_live.get("pts", 0))
		return {"base": b, "mult": sc.mult if sc.open else 1, "value": b * (sc.mult if sc.open else 1), "lost": false}
	if not out.is_empty():
		return out
	return {"base": 0, "mult": 1, "value": 0, "lost": false}


# ---- every picture -----------------------------------------------------------------------------------

func tick(dt: float) -> void:
	if session == null:
		return
	_dt = dt
	rubs_t += dt
	_run_t += dt
	_tick_edge_tell()
	if session != null:
		_tick_cue(session.sim, dt)
		_tick_water(session.sim)
		_tick_light(dt)
	# (the sign's why is kept up to date where no line is shown: the first jump of all, for who has made them all, whoever has the lines off)
	if session != null and session.sim.state == SkaterSim.S.RIDE and session.sim.loading and not prompts._seen.is_empty() and not prompts.wants and _help_there():
		why_not.tick(_dt, session.sim, prompts._seen, bool(prompts._seen.right))
	var sc := session.score
	var sim := session.sim
	_where_he_is()
	_live = session.run_log.live
	_early = ""
	if _live.is_empty() and sim.manual != 0 and sim.state == SkaterSim.S.RIDE and not sc.man.is_empty() and float(sc.man.get("t", 0.0)) >= EARLY:
		_early = "Nose Manual" if sc.man.get("nose", false) else "Manual"
	# the score
	_tick_paid(dt)
	var due := float(sc.total)
	for q: Dictionary in paying:
		due -= float(q.value)
	var gap_to := due - shown_total
	if absf(gap_to) < 1.0:
		shown_total = due
	else:
		shown_total += gap_to * (1.0 - exp(-dt * 28.0))
	_jump = maxf(0.0, _jump - dt / JUMP_T)
	var total := [int(round(shown_total)), -1, snappedf(_jump, 0.05)]
	# (the sum that comes flying takes its place)
	_piece("score").put(total, _gone_for_it() * _clear_of("score", Rect2(Vector2(M, TOP - 64.0), SCORE_BOX)))
	if not flash.is_empty():
		flash.t += dt
	for t: String in _tell_was:
		_tell_was[t] += dt
	quiet_t = 0.0 if line_there() or not paying.is_empty() or not big.is_empty() or not _calls.is_empty() or not tell.is_empty() or _note_there or prompts.a > 0.05 else quiet_t + dt
	_tick_clock(sc)
	_tick_once(sc, sim, dt)
	_tick_line(sc, sim, dt)
	_tick_call(sim, dt)
	_tick_words(sim, dt)
	_tick_meter(sim, dt)
	_tick_mark(dt)
	_tick_reach(dt)
	_tick_prompt()
	_tick_edge(dt)
	_tick_hold(sim)
	var r := radio
	var ra := 0.0
	# (in practice: in a run there is no song to be read)
	if practice and r != null and r.role == "run" and r.to_role == "" and r.changed < 6.2 and r.now.has("title"):
		ra = clampf((r.changed - 0.7) / 0.4, 0.0, 1.0) * _fade(r.changed, 5.4, 0.8)
	# (who has asked for another song is told which it is, wherever he skates)
	var asked: float = SongPlate.there(r.told) if r != null and r.asked_for.has("title") else 0.0
	if asked > 0.0:
		ra = asked * _clear_of("radio", _radio_rect())
	elif ra > 0.0:
		# (looked for now and then: where the signs are is worked out one by one)
		_song_t -= dt
		if _song_t <= 0.0:
			_song_t = 0.1
			var at := _radio_rect().grow(6.0)
			_song_over = marks().any(func(m: Rect2) -> bool: return at.intersects(m))
		ra *= _clear_of("radio", _radio_rect(), _song_over)
	_piece("radio").put([_song().title, _song().artist, _song_y()] if ra > 0.0 else null, ra)
	key_line_tick()
	var pk := Controls.last_device_pad
	# (the list of practice makes room for the line at an edge, which wants all of the foot)
	_keys_up = move_toward(_keys_up, KEYS_UP if prompts.a > 0.0 and not prompts.say.is_empty() and not keys.is_empty() else 0.0, dt * KEYS_UP / 0.12)
	_piece("keys").put([keys, pk, size, int(_keys_up)] if not keys.is_empty() else null, keys_a * _clear_of("keys", _box("keys", [keys, pk, size, int(_keys_up)], _keys_rect)) if not keys.is_empty() else 1.0)
	# (what flies to the total flies over nothing)
	_piece("extra").put([extra] if not extra.is_empty() else null, (0.0 if flies() else extra_a) * _clear_of("extra", _box("extra", [extra], _extra_rect)) if not extra.is_empty() else 1.0)


## Is anything of a line, or of a fall, on the screen?
func line_there() -> bool:
	return session != null and session.score.open or not _live.is_empty() or _early != "" or not out.is_empty() or not fell.is_empty()


## There is room for a lesson, and time to read one: no line is open (whatever it is worth) and none goes, he rolls, nothing else is said, and that for a while.
## (In the first thirty seconds of somebody new it does not wait for a small line to go: he has not landed anything yet that he could lose, and every second counts.)
func lesson_fits() -> bool:
	var sim := session.sim
	var small := early and line_is_small()
	return (not line_there() or small) and not once_there() and big.is_empty() and _calls.is_empty() and tell.is_empty() and (paying.is_empty() or small) and not _note_there \
			and sim.state == SkaterSim.S.RIDE and sim.manual == 0 and ((quiet_t >= QUIET or early) and not sim.loading or coach != null and coach.a > 0.02 and not coach.lying())


## It is a line of plain jumps and the like, for which no obstacle counts: there is nothing at stake.
func line_is_small() -> bool:
	if not fell.is_empty() or not _live.is_empty() or _early != "" or session.score.open and not session.score.spots.is_empty():
		return false
	return (out.is_empty() or not (out.lost or int(out.mult) > 1 or not (out.places as Array).is_empty())) and paying.all(func(q: Dictionary) -> bool: return int(q.value) < SMALL_SUM)


## Something is said of the line that is said once: or is to be, as soon as there is room.
func once_there() -> bool:
	return _safe_want or _safe_t >= 0.0


## He rides, with a line of some worth open, and nothing else is there to be read.
func _tick_once(sc: LineScore, sim: SkaterSim, dt: float) -> void:
	var can := says_once and sc.open and not once.has("safe") and sim.state == SkaterSim.S.RIDE and sim.manual == 0 and tell.is_empty() and fell.is_empty() and paying.is_empty() and int(shown_line().value) >= SAFE_FROM
	_safe_want = can and _safe_t < 0.0
	if _safe_want and (coach == null or coach.a <= 0.02) and prompts.a <= 0.02:
		_safe_t = 0.0
		_safe_want = false
	elif _safe_t >= 0.0:
		_safe_t += dt
		if not can or _safe_t > SAFE_LONG:
			if _safe_t >= SAFE_READ:
				once["safe"] = true
			_safe_t = -1.0
	# (what is said comes after it, and not into it)
	_safe_a = move_toward(_safe_a, 1.0 if _safe_t >= 0.0 else 0.0, dt / (0.12 if _safe_t >= 0.0 else 0.04))
	if _safe_t < 0.0 and (not tell.is_empty() or not fell.is_empty()):
		_safe_a = 0.0
	var p := _piece("once")
	if _safe_a > 0.0 and (sc.open or _safe_t >= 0.0):
		p.put([SAFE, M, _y() + UNDER_BAR], _safe_a * _clear_of("once", _once_rect(SAFE, M)))
	else:
		p.put(null)


func _once_rect(t: String, x: float) -> Rect2:
	return Rect2(x - PAD.x, _y() + UNDER_BAR - 36.0 - PAD.y, minf(Ink.width(t, ONCE, Ink.cond), _room()) + PAD.x * 2.0, 46.0 + PAD.y * 2.0)


func _draw_once(ci: Control) -> void:
	var k: Array = (ci as Piece).key
	var s := Ink.fit(k[0], ONCE, Ink.cond, _room(), Ink.SMALL)
	Ink.plate(ci, Rect2(float(k[1]) - PAD.x, float(k[2]) - 36.0 - PAD.y, Ink.width(k[0], s, Ink.cond) + PAD.x * 2.0, 46.0 + PAD.y * 2.0))
	Ink.on_plate(ci, k[0], Vector2(k[1], k[2]), s, Ink.CREAM, Ink.cond)


## What stands in the lower left now.
func corner() -> Array:
	var o := {}
	for k: Array in [["tell", "tell"], ["within", "tell"], ["rows", "row"], ["number", "number"], ["paid", "number"], ["paid_b", "number"], ["once", "under"], ["fell", "fell"], ["coach", "lesson"]]:
		var p := _piece(k[0])
		if p.visible and p.modulate.a > 0.06 and not flies_out(k[0]):
			o[k[1]] = true
	var p_out := _piece("out")
	if not out.is_empty() and p_out.visible and p_out.modulate.a > 0.06:
		if out.lost:
			o["number"] = true
		if not _out_trick().is_empty():
			o["row"] = true
	return o.keys()


## (a sum on its way to the total has left the corner)
func flies_out(n: String) -> bool:
	var i := 0 if n == "paid" else (1 if n == "paid_b" else -1)
	return i >= 0 and i < paying.size() and float(paying[i].t) >= STAND


func _piece(n: String) -> Piece:
	return _pieces[n]


static func _fade(t: float, hold: float, out_: float) -> float:
	return clampf((hold + out_ - t) / out_, 0.0, 1.0)


func _tick_clock(sc: LineScore) -> void:
	if practice:
		_piece("clock").put(["practice"], _clear_of("clock", Rect2(size.x - M - 200.0, TOP - 64.0, 200.0, 76.0)))
		return
	if not show_clock:
		_piece("clock").put(null)
		return
	var t := sc.time_left
	var s := "%d:%02d" % [int(ceil(t)) / 60, int(ceil(t)) % 60]
	var beat := 0.0
	if sc.horn:
		s = "Time"
	elif t < 10.0:
		# the last ten seconds: every second that goes by is a beat; no colour says it on red brick and grey concrete alike
		s = "%.1f" % t
		beat = snappedf(pow(t - floorf(t), 3.0), 0.04) if sc.started and not sc.over else 0.0
	_piece("clock").put([s, beat], _clear_of("clock", Rect2(Vector2(size.x - M - CLOCK_BOX.x, TOP - 64.0), CLOCK_BOX)))


func _tick_line(sc: LineScore, sim: SkaterSim, dt: float) -> void:
	var lying := sim.state == SkaterSim.S.BAIL
	_kick = maxf(0.0, _kick - dt * 2.6)
	# (its name waits while it is said what missed)
	if tell.is_empty():
		_new_place += dt
	var going := (sc.open or not _live.is_empty() or _early != "") and not _stray()
	if sc.open:
		var names := _named(sc.spots.keys())
		if names.size() != _places.size():
			if names.size() > _places.size():
				_new_place = 0.0
			_places = names
			_line_key += 1
	elif out.is_empty() or not out.lost:
		_places = []
	var l := shown_line()
	if going:
		out_worth = int(l.value)
		if not out.is_empty():
			out = {}
	var want := 0.0
	if not fell.is_empty() and not out.is_empty():
		want += UP + (TIP if String(fell.get("tip", "")) != "" else 0.0)
	_lift = lerpf(_lift, want, 1.0 - exp(-dt / 0.10)) if absf(want - _lift) > 0.5 else want
	# (what is new waits until what was paid has gone by)
	var here := 1.0 if paying.is_empty() else 0.0
	var some := going and (int(l.base) >= FEW or not _live.is_empty())
	_piece("number").put([int(l.value), int(l.mult), snappedf(_kick, 0.05), int(_lift), _tricks()] if some else null, here * _clear_of("number", _box("number", [int(l.value), int(l.mult), int(_lift), going, _tricks()], _number_rect)))
	_piece("rows").put([_line_key, _live.get("name", _early), int(_live.get("pts", 0)), _live.get("why", ""), sc.open, int(_lift)] if going else null, here * _clear_of("rows", _box("rows", [_line_key, _live.get("name", _early), int(_live.get("pts", 0)), int(_lift)], _rows_rect)))
	_bar_back.visible = some and here > 0.0
	_bar.visible = some and here > 0.0
	if going:
		var f := clampf(sc.patience / LineScore.PATIENCE, 0.0, 1.0) if sc.open else 1.0
		var at := Vector2(M, _y() + 22.0)
		_bar_back.position = at - Vector2(3, 3)
		_bar_back.size = Vector2(386, 16)
		_bar.position = at
		_bar.size = Vector2(380.0 * f, 10)
		out_worth = int(l.value)
		_bar_gone_t += dt
		_bar_gone.visible = _bar_back.visible and _bar_gone_t < BAR_GONE
		if _bar_gone.visible:
			_bar_gone.position = at + Vector2(float(_bar_gone.get_meta("from")), 0.0)
			_bar_gone.size = Vector2(maxf(0.0, float(_bar_gone.get_meta("to")) - float(_bar_gone.get_meta("from"))), 10.0)
			_bar_gone.modulate.a = clampf((BAR_GONE - _bar_gone_t) / 0.2, 0.0, 1.0)
	else:
		out_worth = 0
		_bar_gone.visible = false
	# a line on its way out
	var oa := 0.0
	if not out.is_empty():
		out.t += dt
		if out.lost:
			# it lies there as long as he does
			if not lying:
				out.gone = float(out.get("gone", 0.0)) + dt
			oa = clampf(1.0 - float(out.get("gone", 0.0)) / 0.12, 0.0, 1.0) * _fade(out.t, 3.4, 0.4)
		else:
			oa = _fade(out.t, 0.85, 0.3)
		if oa <= 0.0:
			out = {}
	var op := _piece("out")
	var ot := float(out.get("t", 9.0))
	var ob := 1.0
	if not out.is_empty() and out.lost:
		ob = _beside("out", _out_rect)
	elif out.is_empty():
		_right.erase("out")
	elif oa > 0.0:
		_right.erase("out")
		ob = _clear_of("out", _box("out", [_line_key, int(_lift), flies()], _out_rect))
	op.position = Vector2(SHAKE * sin(ot * 58.0) * exp(-ot * 8.0), 0.0) if not out.is_empty() and out.lost and ot < 0.6 else Vector2.ZERO
	op.put([_line_key, int(out.get("value", 0)), int(_lift), fell.is_empty(), int(clampf(ot / STRIKE_T, 0.0, 1.0) * 6.0), flies(), _right.has("out"), keys.size(), String(fell.get("tip", ""))] if not out.is_empty() else null, oa * ob)
	# why he fell, as long as he lies there
	var fa := 0.0
	if not fell.is_empty():
		fell.t += dt
		if lying:
			fa = clampf((float(fell.t) - 0.10) / 0.1, 0.0, 1.0)
		else:
			fell.out = float(fell.get("out", 0.0)) + dt
			fa = clampf(1.0 - float(fell.out) / 0.10, 0.0, 1.0)
			if float(fell.t) < 0.05:
				fa = 0.0
		if not lying and fa <= 0.0 and float(fell.t) > 0.1:
			fell = {}
	if fa > 0.0:
		fa *= _beside("fell", _fell_rect)
	else:
		_right.erase("fell")
		_dim.erase("fell")
	_piece("fell").put([fell.get("why", ""), out.is_empty(), int(_lift), fell.get("tip", ""), _right.has("fell"), keys.size()] if not fell.is_empty() and fa > 0.0 else null, fa)


## One large word at a time, where he is: it stands where it came up, and gives way to him.
func _tick_call(sim: SkaterSim, dt: float) -> void:
	for c: Dictionary in _calls:
		c.waits += dt
	_calls = _calls.filter(func(c: Dictionary) -> bool: return c.kind != "mult" or float(c.waits) < CALL_WAITS)
	var p := _piece("call")
	# (as he lies there it is said why: what he has won waits)
	if not fell.is_empty() or sim.state == SkaterSim.S.BAIL:
		if not big.is_empty() and not big.kind in ["mult", "touch"]:
			big.t = 0.0
			_calls.push_front(big)
		big = {}
		_calls = _calls.filter(func(c: Dictionary) -> bool: return not c.kind in ["mult", "touch"])
		p.put(null)
		return
	if big.is_empty() and not _calls.is_empty():
		big = _calls.pop_front()
		big.erase("at")
	if big.is_empty():
		p.put(null)
		return
	if not big.has("at") and not _call_place():
		# (no room where nothing is written: it waits, and not for ever)
		big["no_room"] = float(big.get("no_room", 0.0)) + dt
		if float(big.no_room) > CALL_WAITS:
			big = {}
		p.put(null)
		return
	big.t += dt
	var first: bool = big.kind == "bank" or big.sub == MULT_SAYS
	# (as long as it takes to read what stands under it: theirs stand for 2.3 s)
	var read := minf(0.4 + 0.22 * String(big.sub).replace("\n", " ").split(" ", false).size(), CALL_MOST)
	var long: float = maxf(big.long if _calls.is_empty() or first else minf(big.long, CALL_LEAST), read)
	if float(big.t) >= long:
		if big.kind == "bank":
			once["bank"] = true
		elif big.sub == MULT_SAYS:
			once["mult"] = true
		big = {}
		p.put(null)
		return
	var r := _call_rect()
	# (the meter came up on it, and stands: the word goes to the other side)
	if _meter_on and _meter.size.x > 0.0 and r.grow(4.0).intersects(_meter):
		_call_place()
		r = _call_rect() if big.has("at") else Rect2()
		if not big.has("at"):
			p.put(null)
			return
	if him.size.x > 0.0 and r.intersects(him.grow(8.0)):
		# (he comes into it: it goes before him; where there is no room left it is at his other side)
		big.at.x += him.end.x + 12.0 - r.position.x if int(big.side) > 0 else him.position.x - 12.0 - r.end.x
		big.at.x = clampf(big.at.x, M, maxf(M, size.x - M - r.size.x))
		r = _call_rect()
		if r.intersects(him):
			_call_place()
			r = _call_rect() if big.has("at") else Rect2()
			if not big.has("at"):
				p.put(null)
				return
	p.put([big.text, big.sub, big.lost, (big.at as Vector2).round(), int(big.side), int(big.room), _sub_size()], clampf(float(big.t) / 0.07, 0.0, 1.0) * _fade(big.t, long - 0.2, 0.2) * (1.0 if not r.intersects(him) else _clear_of("call", r)))


## Where it comes up: at the side of him with room for it, off the sign at an edge, and on no word. False: nowhere.
func _call_place() -> bool:
	var prefer := -1 if prompts.a > 0.05 and int(prompts.say.get("hand", -1)) > 0 else 1
	var body := him if him.size.x > 0.0 else Rect2(size.x * 0.5 - 120.0, size.y * 0.35, 240.0, size.y * 0.45)
	var words := _word_rects()
	if _meter_on and _meter.size.x > 0.0:
		words.append(_meter.grow(12.0))
	for i in paying.size():
		# (the way to the total of what is paid, and its tick)
		var w := Ink.width(Ink.commas(int(paying[i].value)), SUM, Ink.tab) * 1.1
		words.append(Rect2(M, 40.0, w, size.y - 40.0))
		words.append(Rect2(M, _y() - 130.0, w + 160.0, 160.0))
	for side: int in [prefer, -prefer]:
		big.side = side
		big.room = size.x - M - body.end.x - CALL_GAP if side > 0 else body.position.x - CALL_GAP - M
		big.at = Vector2.ZERO
		var w := _call_rect().size.x
		if w > float(big.room):
			continue
		for f: float in [0.30, 0.06, 0.55, 0.80]:
			big.at = Vector2(body.end.x + CALL_GAP if side > 0 else body.position.x - CALL_GAP - w, clampf(body.position.y + f * body.size.y + CALL * 0.5, TOP + 130.0, size.y - 400.0))
			var r := _call_rect().grow(8.0)
			if not words.any(func(q: Rect2) -> bool: return q.intersects(r)):
				return true
	# (he fills the picture: over him, or high at a side)
	big.side = 1
	big.room = size.x - M * 2.0
	for x: float in [0.5, 0.7, 0.3]:
		big.at = Vector2.ZERO
		big.at = Vector2(clampf(size.x * x - _call_rect().size.x * 0.5, M, maxf(M, size.x - M - _call_rect().size.x)), TOP + 130.0)
		var r := _call_rect().grow(8.0)
		if not r.intersects(body) and not words.any(func(q: Rect2) -> bool: return q.intersects(r)):
			return true
	big.erase("at")
	return false


## What stands under the word: in one line, or in two where there is no room for one.
static func _call_lines(sub: String, room: float, s: int) -> Array:
	if sub == "":
		return []
	if sub.contains("\n"):
		var all: Array = []
		for l in sub.split("\n"):
			all.append_array(_call_lines(l, room, s))
		return all
	var most := room - CALL_PAD * 2.0
	if Ink.width(sub, s, Ink.cond) <= most or not sub.contains(" "):
		return [sub]
	var best := [sub]
	var least := 1.0e9
	for i in sub.length():
		if sub[i] == " ":
			var w := maxf(Ink.width(sub.left(i), s, Ink.cond), Ink.width(sub.substr(i + 1), s, Ink.cond))
			if w < least:
				least = w
				best = [sub.left(i), sub.substr(i + 1)]
	return best


## (at: where the letters begin, on their line)
func _call_rect() -> Rect2:
	var w := Ink.width(big.text, CALL, Ink.bold)
	var h := _ink_high(big.text)
	var s := _sub_size()
	var lines := _call_lines(big.sub, big.room, s)
	for l: String in lines:
		w = maxf(w, Ink.width(l, Ink.fit(l, s, Ink.cond, float(big.room) - CALL_PAD * 2.0, Ink.SMALL), Ink.cond) + CALL_PAD * 2.0)
	if not lines.is_empty():
		h = CALL * 0.76 + 16.0 + CALL_PLATE + (s + CALL_STEP) * lines.size()
	return Rect2((big.at as Vector2).x, (big.at as Vector2).y - CALL * 0.76, w, h)


func call_rect() -> Rect2:
	return _call_rect() if not big.is_empty() and big.has("at") else Rect2()


## How much of the picture it covers: the word and the plate (tests; tools/measure).
func call_area() -> float:
	if big.is_empty():
		return 0.0
	var s := _sub_size()
	var lines := _call_lines(big.sub, float(big.get("room", 900.0)), s)
	var sw := 0.0
	for l: String in lines:
		sw = maxf(sw, Ink.width(l, Ink.fit(l, s, Ink.cond, float(big.get("room", 900.0)) - CALL_PAD * 2.0, Ink.SMALL), Ink.cond) + CALL_PAD * 2.0)
	return Ink.width(big.text, CALL, Ink.bold) * _ink_high(big.text) + (sw * (CALL_PLATE + (s + CALL_STEP) * lines.size()) if sw > 0.0 else 0.0)


## How high the word itself is: its capitals, and what hangs under them where something does.
static func _ink_high(t: String) -> float:
	return CALL * (0.94 if t.contains("g") or t.contains("p") or t.contains("y") or t.contains("j") or t.contains("q") or t.contains(",") else 0.72)


func _sub_size() -> int:
	return CALL_SUB_WON if big.get("kind", "") == "won" else CALL_SUB


## ... and what is always there: the boxes that are kept for the sum and the clock, and the small line of the key.
func idle_area() -> float:
	return SCORE_BOX.x * SCORE_BOX.y + CLOCK_BOX.x * CLOCK_BOX.y + _keyline_rect(false).get_area()


func _draw_call(ci: Control) -> void:
	var k: Array = (ci as Piece).key
	var at: Vector2 = k[3]
	var left := k.size() > 5 and int(k[4]) < 0
	var room := float(k[5]) if k.size() > 5 else 700.0
	var s: int = k[6] if k.size() > 6 else CALL_SUB
	var lines := _call_lines(k[1], room, s)
	var sw := 0.0
	for l: String in lines:
		sw = maxf(sw, Ink.width(l, Ink.fit(l, s, Ink.cond, room - CALL_PAD * 2.0, Ink.SMALL), Ink.cond) + CALL_PAD * 2.0)
	var tw := Ink.width(k[0], CALL, Ink.bold)
	var w := maxf(tw, sw)
	Ink.on(ci, k[0], Vector2(at.x + (w - tw if left else 0.0), at.y), CALL, CALL_LOST if k[2] else CALL_COL, Ink.bold)
	if lines.is_empty():
		return
	var x := at.x + (w - sw if left else 0.0)
	Ink.plate(ci, Rect2(x, at.y + 16.0, sw, CALL_PLATE + (s + CALL_STEP) * lines.size()))
	for i in lines.size():
		Ink.on_plate(ci, lines[i], Vector2(x + CALL_PAD, at.y + 16.0 + CALL_PLATE * 0.5 + s * 0.80 + (s + CALL_STEP) * i), Ink.fit(lines[i], s, Ink.cond, room - CALL_PAD * 2.0, Ink.SMALL), Ink.CREAM, Ink.cond)


## Is there room, and time, for the name of a place? In a run between two lines, when nothing else is said; what a key has done is said at once.
func _note_may(n: Dictionary, begins: bool) -> bool:
	if not calm() or n.get("key", false):
		return true
	# (who stands there and does not know how to go on is told that first)
	if session.sim.stands and coach != null and coach.stood < Coach.STAND_TIMES:
		return false
	# (nor of a place that he has left again while it waited)
	if begins and n.has("here") and not (n.here as Callable).call():
		n["gone"] = true
		return false
	return not line_there() and tell.is_empty() and big.is_empty() and _calls.is_empty() and paying.is_empty() and not prompts.wants and prompts.a <= 0.05 and (coach == null or coach.a <= 0.05) and (quiet_t >= QUIET or not begins)


func _tell_long() -> float:
	return maxf(TELL, 0.2 + 0.25 * String(tell.get("text", "")).split(" ", false).size())


func _tell_rect() -> Rect2:
	if tell.is_empty():
		return Rect2()
	var t := String(tell.text)
	return Rect2(M - PAD.x, _tell_y() - 38.0 - PAD.y, Ink.width(t, Ink.fit(t, SAID, Ink.cond, _room(), Ink.SMALL), Ink.cond) + PAD.x * 2.0, 50.0 + PAD.y * 2.0)


func _tick_words(sim: SkaterSim, dt: float) -> void:
	hint_t += dt
	# what missed
	var ta := 0.0
	# (what he is told to let go of, until he has)
	if tell.get("held", false) and sim.grab_id == "":
		tell = {}
	# (what missed is forgotten when it worked: "Too early for the ledge" stood under a 50-50 that did)
	if not tell.is_empty() and not tell.get("held", false) and sim.state in [SkaterSim.S.GRIND, SkaterSim.S.WALL] and float(tell.t) > 0.0:
		tell = {}
	if not tell.is_empty():
		# (what flies to the total flies by it: it waits that long)
		if not flies():
			tell.t += dt
		ta = clampf(float(tell.t) / 0.08, 0.0, 1.0) * _fade(tell.t, _tell_long() - 0.2, 0.2)
		if float(tell.t) > _tell_long() or sim.state == SkaterSim.S.BAIL:
			tell = {}
			ta = 0.0
	if ta > 0.0:
		ta *= (1.0 if paying.is_empty() or not flies() else 0.0) * _clear_of("tell", _tell_rect())
	_piece("tell").put([tell.get("text", ""), _tell_y()] if not tell.is_empty() else null, ta)
	# under the clock, one after the other
	var na := 0.0
	if not notices.is_empty():
		var n: Dictionary = notices[0]
		var may := _note_may(n, float(n.t) == 0.0)
		if float(n.t) == 0.0 and not may:
			# (a place he has long left)
			_place = -1
			n["old"] = float(n.get("old", 0.0)) + dt
			if float(n.old) > NOTE_OLD or n.get("gone", false):
				notices.pop_front()
		elif float(n.t) == 0.0:
			_place = _where_to(n)
			if _place < 0:
				_waits += dt
				if _waits > WAIT:
					_place = 0
		elif not may:
			notices.pop_front()
			_place = -1
		if _place >= 0 and not notices.is_empty():
			_waits = 0.0
			n.t += dt
			# others are waiting: not for as long
			var hold: float = n.hold if notices.size() == 1 else minf(n.hold, 1.2)
			na = clampf(float(n.t) / NOTE_IN, 0.0, 1.0) * _fade(n.t, hold, 0.35)
			na *= _clear_of("note", _box("note", [n.text, n.sub, _place, keys.size(), extra.size()], func(): return _note_rect(n, _place)))
			if float(n.t) > hold + 0.35:
				notices.pop_front()
				na = 0.0
	_piece("note").put([notices[0].text, notices[0].sub, _place, keys.size()] if not notices.is_empty() and float(notices[0].t) > 0.0 else null, na)
	_note_there = not notices.is_empty() and float(notices[0].t) > 0.0
	# (a lesson stands where the line will: not while there is anything of one, or of a fall)
	var ca := 0.0
	if coach != null and coach.a > 0.0 and (coach.lying() or lesson_fits()):
		ca = coach.a
	if ca > 0.0 and calm() and not coach.lying():
		# (in a run in one place, and it does not go to the other side while it stands: "jumps from left to right". At the other side only where he is in the way as it comes)
		if coach.a < 0.3:
			_right.erase("coach")
			if him.size.x > 0.0 and _coach_rect(false).intersects(him) and not _coach_rect(true).intersects(him):
				_right["coach"] = true
		ca *= _clear_of("coach", lesson_rect())
	elif ca > 0.0:
		# (how to get up stands with why he fell)
		ca *= _beside("coach" if not coach.lying() else "fell", _coach_rect if not coach.lying() else _fell_rect, coach.lying())
	else:
		_right.erase("coach")
		_dim.erase("coach")
	_piece("coach").put([coach.text, coach.note, coach.done_n, coach.of if coach.listed() and practice else 0, int(_up_y()) if coach.lying() else 0, _right.has("fell" if coach.lying() else "coach"), keys.size()] if ca > 0.0 else null, ca)


# ---- where he is -------------------------------------------------------------------------------------

const BODY_POINTS := 7

## The part of the picture he is in, board and all.
func _where_he_is() -> void:
	if him_for_test != null:
		him = him_for_test
		return
	him = Rect2()
	var cam := session.cam
	if cam == null or not cam.is_inside_tree() or not cam.current or not session.embodied:
		return
	var an := session.anim
	var gx := an.global_transform
	var bx := an.board.global_transform
	var up := sim_up()
	var first := true
	# (of him who lies there it is his body: the board lies apart, under the camera now and then, and took away what is said of the fall)
	var pts := [gx * an.rig.g[RiderRig.HEAD].origin + up * 0.20, gx * an.rig.g[RiderRig.HEAD].origin, gx * an.rig.g[RiderRig.HIPS].origin, gx * an.rig.g[RiderRig.LH].origin, gx * an.rig.g[RiderRig.RH].origin,
			gx * an.rig.g[RiderRig.LF].origin, gx * an.rig.g[RiderRig.RF].origin, bx * Vector3(0, 0.05, 0.42), bx * Vector3(0, 0.05, -0.42)]
	for p: Vector3 in pts.slice(0, BODY_POINTS if session.sim.state == SkaterSim.S.BAIL else pts.size()):
		if cam.is_position_behind(p):
			continue
		var q := cam.unproject_position(p)
		if first:
			him = Rect2(q, Vector2.ZERO)
			first = false
		else:
			him = him.expand(q)
	if not first:
		# hands and shoes go on a little from where their bones are
		him = him.grow(12.0 + 0.03 * him.size.y)


func sim_up() -> Vector3:
	return session.sim.up if session.sim.state != SkaterSim.S.BAIL else Vector3.UP


## The lamps and signs there are in the picture, as far as they matter.
func marks() -> Array:
	if signs_for_test != null:
		return signs_for_test
	var out_: Array = []
	var cam := session.cam if session != null else null
	if cam == null or not cam.is_inside_tree():
		return out_
	var at := cam.global_position
	var ahead := -cam.global_basis.z
	var by := size.y * 0.5 / tan(deg_to_rad(cam.fov) * 0.5)
	for s: Array in signs:
		var d := Vector3(float(s[0]) - at.x, float(s[1]) - at.y, float(s[2]) - at.z)
		var far := d.dot(ahead)
		if far < 0.5 or d.length_squared() > SIGN_FAR * SIGN_FAR:
			continue
		var r := float(s[3]) / far * by
		out_.append(Rect2(cam.unproject_position(at + d) - Vector2(r, r), Vector2(r, r) * 2.0))
	return out_


## Where a notice lies on nothing: low at the right, or under the clock; -1: nowhere.
func _where_to(n: Dictionary) -> int:
	var m := marks().duplicate()
	if _right.has("out") and not out.is_empty():
		m.append(_out_rect(true))
	if _right.has("fell") and not fell.is_empty():
		m.append(_fell_rect(true).grow_individual(0.0, 0.0, 0.0, UP + 20.0))
	if _right.has("coach"):
		m.append(_coach_rect(true))
	if not big.is_empty() and big.has("at"):
		m.append(_call_rect())
	if prompts.a > 0.0 and not prompts.say.is_empty():
		m.append(_prompt_rect(_prompt_side))
	for k in 2:
		var r := _note_rect(n, k).grow(8.0)
		if not (him.size.x > 0.0 and r.intersects(him)) and not m.any(func(x: Rect2) -> bool: return r.intersects(x)):
			return k
	return -1


## 1 where he is not; what cannot move is not there where he is.
func _clear_of(n: String, r: Rect2, over := false) -> float:
	var to := 0.0 if over or r.size.x > 0.0 and him.size.x > 0.0 and r.intersects(him) else 1.0
	_dim[n] = move_toward(float(_dim.get(n, to)), to, _dt / 0.16)
	return _dim[n]


## What can stand at the left or at the right: it goes from where he is, and comes back at the other side, if he is not there too.
## `rect`: where it stands, at the right or not. `look`: how much of it is there, without moving it.
func _beside(n: String, rect: Callable, look := false) -> float:
	var r: Rect2 = rect.call(_right.has(n))
	var there := him.size.x > 0.0 and r.size.x > 0.0 and r.intersects(him)
	if look:
		return float(_dim.get(n, 1.0))
	if there and float(_dim.get(n, 0.0)) <= 0.0:
		var q: Rect2 = rect.call(not _right.has(n))
		var note := _note_rect(notices[0], 0) if _place == 0 and not notices.is_empty() and not _right.has(n) else Rect2()
		if not q.intersects(him) and not (note.size.x > 0.0 and q.grow(8.0).intersects(note)):
			if _right.has(n):
				_right.erase(n)
			else:
				_right[n] = true
			r = q
	return _clear_of(n, r)


# ---- pieces ------------------------------------------------------------------------------------------

func _y() -> float:
	return size.y - 150.0 - _lift


func _draw_score(ci: Control) -> void:
	var b := float((ci as Piece).key[2]) if (ci as Piece).key is Array and ((ci as Piece).key as Array).size() > 2 else 0.0
	var t := Ink.commas(int(round(shown_total)))
	if b > 0.0:
		Ink.on(ci, t, Vector2(M, TOP), Ink.LARGE, Ink.CREAM.lerp(Color.WHITE, b), Ink.tab, 0, TOTAL * (1.0 + 0.28 * b * b) / Ink.LARGE)
	else:
		Ink.on(ci, t, Vector2(M, TOP), TOTAL, Ink.CREAM, Ink.tab)


func _draw_clock(ci: Control) -> void:
	var W := size.x
	var k: Array = (ci as Piece).key
	if k[0] == "practice":
		Ink.on(ci, "Practice", Vector2(W - M, TOP - 12.0), NOTE, Ink.CREAM, Ink.cond, 2)
	else:
		var b := float(k[1])
		Ink.on(ci, k[0], Vector2(W - M, TOP + 5.0 * b), TOTAL if b <= 0.0 else Ink.LARGE, Ink.CREAM.lerp(Color.WHITE, b), Ink.tab, 2, 1.0 if b <= 0.0 else TOTAL * (1.0 + 0.18 * b) / Ink.LARGE)


func _draw_number(ci: Control) -> void:
	var k: Array = (ci as Piece).key
	var x := M
	var b := float(k[2])
	x += Ink.on(ci, Ink.commas(int(k[0])), Vector2(x, _y()), SUM if b <= 0.0 else Ink.LARGE, Ink.CREAM.lerp(Color.WHITE, b), Ink.tab, 0, 1.0 if b <= 0.0 else SUM * (1.0 + 0.12 * b * b) / Ink.LARGE)
	if int(k[1]) > 1:
		Ink.on(ci, "× %d" % int(k[1]), Vector2(x + 22, _y()), TIMES, CALL_COL, Ink.bold, 0, 1.0 + 0.35 * b * b)
		# (how many tricks it has: "I had to count from my own memory whether it was five", the fresh player of round 6)
		if k.size() > 4 and int(k[4]) > 1:
			var tw := Ink.width(_tricks_says(), COUNT, Ink.cond)
			Ink.plate(ci, Rect2(x + 22.0, _y() - 90.0, tw + 16.0, 36.0))
			Ink.on_plate(ci, _tricks_says(), Vector2(x + 30.0, _y() - 62.0), COUNT, Ink.CREAM, Ink.cond)


# ---- being paid --------------------------------------------------------------------------------------

## A sum is on its way to the total.
func flies() -> bool:
	return paying.any(func(q: Dictionary) -> bool: return int(q.value) >= SMALL_SUM and (float(q.t) >= STAND or float(q.t) >= STAND_LEAST and _newer()))


## How much of the total there is: none of it as the sum comes in.
func _gone_for_it() -> float:
	var a := 1.0
	for q: Dictionary in paying:
		a = minf(a, clampf(1.0 - (float(q.t) - STAND) / (FLY * 0.35), 0.0, 1.0))
	return a


## There is something new where it stands.
func _newer() -> bool:
	return session.score.open or not _live.is_empty()


func _tick_paid(dt: float) -> void:
	for i in range(paying.size() - 1, -1, -1):
		var q: Dictionary = paying[i]
		q.t = float(q.t) + dt
		# (what is new waits: so does not what has stood long enough)
		if float(q.t) < STAND and (float(q.t) >= STAND_LEAST and _newer() or i < paying.size() - 1):
			q.t = STAND
		# (a small sum does not fly: the total was gone for a "10")
		if float(q.t) >= STAND + FLY or int(q.value) < SMALL_SUM and float(q.t) >= STAND:
			paying.remove_at(i)
			_jump = 1.0
	for i in 2:
		var p := _piece("paid" if i == 0 else "paid_b")
		if i >= paying.size():
			p.put(null)
			continue
		var q: Dictionary = paying[i]
		var t := float(q.t)
		if t < STAND:
			# (it stands where the sum stood, wherever that is moved to)
			q.y = _y()
		var u := smoothstep(0.0, 1.0, clampf((t - STAND) / FLY, 0.0, 1.0))
		var pop := pow(clampf(1.0 - t / POP_T, 0.0, 1.0), 2.0) * POP
		var s := lerpf(SUM * (1.0 + pop), TOTAL, u) / Ink.LARGE
		p.scale = Vector2(s, s)
		p.position = Vector2(M, lerpf(float(q.y), TOP, u))
		# (a tick that is drawn, short and bright; it stays behind when the sum goes)
		p.put([int(q.value), int(clampf(t / 0.16, 0.0, 1.0) * 5.0) if u <= 0.0 else -1, snappedf(clampf(1.0 - t / 0.5, 0.0, 1.0), 0.2)],
			_clear_of("paid" + str(i), Rect2(M, p.position.y - SUM * 0.75, Ink.width(Ink.commas(int(q.value)), SUM, Ink.tab) + 150.0, SUM * 0.9)))


func paid_rect(i := 0) -> Rect2:
	if i >= paying.size():
		return Rect2()
	var p := _piece("paid" if i == 0 else "paid_b")
	return Rect2(p.position.x, p.position.y - 0.74 * Ink.LARGE * p.scale.y, Ink.width(Ink.commas(int(paying[i].value)), Ink.LARGE, Ink.tab) * p.scale.x, 0.86 * Ink.LARGE * p.scale.y)


func _draw_paid(ci: Control) -> void:
	var k: Array = (ci as Piece).key
	var w := Ink.on(ci, Ink.commas(int(k[0])), Vector2.ZERO, Ink.LARGE, Ink.CREAM.lerp(Color.WHITE, float(k[2])), Ink.tab)
	var n := int(k[1])
	if n <= 0:
		return
	# the tick
	var x := w + 44.0
	var pts := PackedVector2Array([Vector2(x, -58.0), Vector2(x + 36.0, -18.0), Vector2(x + 112.0, -112.0)])
	var far := (pts[0].distance_to(pts[1]) + pts[1].distance_to(pts[2])) * n / 5.0
	var first := pts[0].distance_to(pts[1])
	var line := PackedVector2Array([pts[0]])
	line.append(pts[0].lerp(pts[1], clampf(far / first, 0.0, 1.0)))
	if far > first:
		line.append(pts[1].lerp(pts[2], clampf((far - first) / pts[1].distance_to(pts[2]), 0.0, 1.0)))
	for c: Array in [[30.0, Ink.EDGE], [20.0, Color.WHITE]]:
		ci.draw_polyline(line, c[1], c[0], true)
		for q: Vector2 in line:
			ci.draw_circle(q, c[0] * 0.5, c[1], true, -1.0, true)


func _room() -> float:
	return minf(size.x * 0.40, 800.0)


func _rows_rect() -> Rect2:
	return _trick_rect(_trick())


## What stands there of the line: what he is in the middle of, or the last that was done.
func _trick() -> Dictionary:
	if not _live.is_empty():
		return {"name": _live.name, "pts": int(_live.pts), "why": ""}
	if _early != "":
		return {"name": _early, "pts": 0, "why": ""}
	return rows[-1] if session.score.open and not rows.is_empty() else {}


func _trick_rect(r: Dictionary) -> Rect2:
	if r.is_empty():
		return Rect2()
	var f := _row_fit(r)
	var w := Ink.width(f.name, f.size, Ink.bold) + (20.0 + Ink.width(f.pts, PTS, Ink.tab) if f.pts != "" else 0.0)
	var up := 0.0
	if f.why != "":
		if f.over:
			w = maxf(w, Ink.width(f.why, WHY, Ink.cond))
			up = WHY_UP
		else:
			w += 48.0 + Ink.width(f.why, WHY, Ink.cond)
	return Rect2(M, _y() - ROW_UP - 38.0 - up, w, 50.0 + up)


## Where something stands, worked out again only when it has changed.
func _box(n: String, k: Variant, f: Callable) -> Rect2:
	var c: Array = _boxes.get(n, [])
	if c.is_empty() or c[0] != k:
		c = [k, f.call()]
		_boxes[n] = c
	return c[1]


func _number_rect() -> Rect2:
	var l := shown_line()
	var w := Ink.width(Ink.commas(int(l.value)), SUM, Ink.tab)
	if int(l.mult) > 1:
		w += 22.0 + maxf(Ink.width("× %d" % int(l.mult), TIMES, Ink.bold), Ink.width(_tricks_says(), COUNT, Ink.cond) + 16.0 if _tricks() > 1 else 0.0)
	return Rect2(M, _y() - 90.0, w, 104.0)


func _out_rect(right := false) -> Rect2:
	if out.is_empty():
		return Rect2()
	if out.lost:
		var w := Ink.width(Ink.commas(int(out.value)), SUM, Ink.tab) + 26.0 + Ink.width("lost", TOTAL, Ink.bold)
		return Rect2(M if not right else size.x - M - w, _out_y(right) - 90.0, w, 104.0)
	return _trick_rect(_out_trick())


## The line of writing of what was lost: at the right it stands over why he fell.
func _out_y(right: bool) -> float:
	return _fell_y(true) - UNDER_BAR if right else _y()


## The last trick of a line that is paid, as long as its sum stands.
func _out_trick() -> Dictionary:
	var rs: Array = out.get("rows", [])
	return rs[-1] if not rs.is_empty() and not out.lost and not flies() else {}


func _fell_rect(right := false) -> Rect2:
	var w := Ink.width(String(fell.get("why", "")), Ink.fit(String(fell.get("why", "")), TOLD, Ink.cond, _room(), Ink.SMALL), Ink.cond)
	var tip := String(fell.get("tip", ""))
	if tip != "":
		w = maxf(w, Ink.width(tip, Ink.fit(tip, WHY, Ink.cond, _room(), Ink.SMALL), Ink.cond))
	# (and how to be on the board again, under it)
	var up := coach != null and coach.lying() and coach.a > 0.0
	if up:
		w = maxf(w, Ink.width(coach.text, Ink.fit(coach.text, WHY, Ink.cond, _room(), Ink.SMALL), Ink.cond))
	return Rect2((M if not right else size.x - M - w) - PAD.x, _fell_y(right) - 38.0 - PAD.y, w + PAD.x * 2.0, 50.0 + PAD.y * 2.0 + (TIP if tip != "" else 0.0) + (UP if up else 0.0))


## The line of writing of it: under what he lost, or where a line would be; at the right over the list of keys, with room for how to get up.
func _fell_y(right: bool) -> float:
	if right:
		return (size.y - 64.0 if keys.is_empty() else _keys_top() - 20.0) - UP - (TIP if String(fell.get("tip", "")) != "" else 0.0)
	return _y() + (4.0 if out.is_empty() and paying.is_empty() else UNDER_BAR)


func _draw_rows(ci: Control) -> void:
	_row(ci, _trick(), _y() - ROW_UP)


func _row(ci: Control, r: Dictionary, y: float, lost := false) -> void:
	if r.is_empty():
		return
	var f := _row_fit(r)
	var col := Color(Ink.CREAM, 0.94 if lost else 1.0)
	var w := Ink.on(ci, f.name, Vector2(M, y), f.size, col, Ink.bold)
	if f.pts != "":
		w += 20.0 + Ink.on(ci, f.pts, Vector2(M + w + 20.0, y), PTS, col, Ink.tab)
	if f.why != "":
		var at := Vector2(M + 12.0, y - WHY_UP) if f.over else Vector2(M + w + 36.0, y)
		Ink.plate(ci, Rect2(at.x - 12.0, at.y - 37.0, Ink.width(f.why, WHY, Ink.cond) + 24.0, 49.0))
		Ink.on_plate(ci, f.why, at, WHY, Ink.CREAM, Ink.cond)


## A trick in the room there is: [its name, how large, its points].
func _row_fit(r: Dictionary) -> Dictionary:
	var p := Ink.commas(int(r.pts)) if int(r.pts) > 0 else ""
	var why := String(r.why)
	var pw := Ink.width(p, PTS, Ink.tab) + 20.0 if p != "" else 0.0
	var room := _room() - pw
	var nm: String = r.name
	var s := Ink.fit(nm, TRICK, Ink.bold, room, 42)
	# longer than the margin has room for: its end, which is what it became
	while Ink.width(nm, s, Ink.bold) > room and nm.trim_prefix("… ").contains(" "):
		nm = "… " + nm.trim_prefix("… ").substr(nm.trim_prefix("… ").find(" ") + 1)
	var beside := Ink.width(nm, s, Ink.bold) + pw + (48.0 + Ink.width(why, WHY, Ink.cond) if why != "" else 0.0) <= _room()
	return {"name": nm, "size": s, "pts": p, "why": why, "over": not beside}


func _draw_out(ci: Control) -> void:
	if out.is_empty():
		return
	var y := _y()
	var lost: bool = out.lost
	if lost:
		var right := _right.has("out")
		y = _out_y(right)
		var x := _out_rect(right).position.x
		var w := Ink.on(ci, Ink.commas(int(out.value)), Vector2(x, y), SUM, Ink.RUST.lerp(Ink.CREAM, 0.35), Ink.tab)
		var k: Array = (ci as Piece).key
		var far := float(k[4]) / 6.0 if k.size() > 4 else 1.0
		# (thin: "a lost number is struck out so thickly that it cannot be read", the fresh player)
		ci.draw_rect(Rect2(x - 14, y - 47, (w + 28) * far, 10), Ink.EDGE)
		ci.draw_rect(Rect2(x - 12, y - 45, (w + 24) * far, 6), Ink.RUST)
		Ink.on(ci, "lost", Vector2(x + w + 26.0, y), TOTAL, Ink.CREAM, Ink.bold)
	_row(ci, _out_trick(), y - ROW_UP, lost)


func _draw_fell(ci: Control) -> void:
	var k: Array = (ci as Piece).key
	var y := _fell_y(bool(k[4]))
	var x := M if not k[4] else size.x - M
	var s := Ink.fit(k[0], TOLD, Ink.cond, _room(), Ink.SMALL)
	var s2 := Ink.fit(k[3], WHY, Ink.cond, _room(), Ink.SMALL)
	var w := maxf(Ink.width(k[0], s, Ink.cond), Ink.width(k[3], s2, Ink.cond) if String(k[3]) != "" else 0.0)
	Ink.plate(ci, Rect2((x if not k[4] else x - w) - PAD.x, y - 38.0 - PAD.y, w + PAD.x * 2.0, 50.0 + PAD.y * 2.0 + (TIP if String(k[3]) != "" else 0.0)))
	Ink.on_plate(ci, k[0], Vector2(x, y), s, Ink.CREAM, Ink.cond, 2 * int(k[4]))
	if String(k[3]) != "":
		Ink.on_plate(ci, k[3], Vector2(x, y + TIP), s2, Ink.CREAM, Ink.cond, 2 * int(k[4]))


## What missed is said over whatever stands there: over the rows of a line, over those of one that goes, over a lesson.
func _tell_y() -> float:
	var r := _trick() if session.score.open or not _live.is_empty() else (_out_trick() if not out.is_empty() else {})
	if not r.is_empty():
		return _trick_rect(r).position.y - 34.0
	if session.score.open or not _live.is_empty() or not out.is_empty() or not paying.is_empty():
		return _y() - ROW_UP
	return _y() + 4.0


func _draw_tell(ci: Control) -> void:
	var k: Array = (ci as Piece).key
	var s := Ink.fit(k[0], SAID, Ink.cond, _room(), Ink.SMALL)
	Ink.plate(ci, Rect2(M - PAD.x, float(k[1]) - 38.0 - PAD.y, Ink.width(k[0], s, Ink.cond) + PAD.x * 2.0, 50.0 + PAD.y * 2.0))
	Ink.on_plate(ci, k[0], Vector2(M, k[1]), s, Ink.CREAM, Ink.cond)


## Where a notice stands: 0 low at the right (over the list of keys, when that is there), 1 under the clock.
func _note_rect(n: Dictionary, where: int) -> Rect2:
	var w := Ink.width(n.text, NOTE, Ink.cond)
	var h := 58.0 + (44.0 if String(n.sub) != "" else 0.0)
	if n.sub != "":
		w = maxf(w, Ink.width(n.sub, NOTE_SUB, Ink.cond))
	return Rect2(size.x - M - w - PAD.x, (TOP + 60.0 if where == 1 else _keys_top() - 54.0 - h) - PAD.y, w + PAD.x * 2.0, h + PAD.y * 2.0)


func _keys_top() -> float:
	return size.y if keys.is_empty() else _keys_rect().position.y - 8.0


func _draw_note(ci: Control) -> void:
	if notices.is_empty():
		return
	var n: Dictionary = notices[0]
	var r := _note_rect(n, _place)
	var x := size.x - M
	Ink.plate(ci, r)
	Ink.on_plate(ci, n.text, Vector2(x, r.position.y + PAD.y + 44), NOTE, Ink.CREAM, Ink.cond, 2)
	if n.sub != "":
		Ink.on_plate(ci, n.sub, Vector2(x, r.position.y + PAD.y + 90), NOTE_SUB, Ink.CREAM, Ink.cond, 2)


## The song, as its name stands in a film: for a moment, under the clock (under a notice, when that stands there).
func _song_y() -> float:
	if _place == 1 and not notices.is_empty() and float(notices[0].t) > 0.0:
		return _note_rect(notices[0], 1).end.y + 26.0
	return TOP + 44.0


## The one that is told of: the one that was asked for, for a moment, and else what is heard.
func _song() -> Dictionary:
	return radio.asked_for if radio.told < SongPlate.SHOW + SongPlate.OUT and radio.asked_for.has("title") else radio.now


func _radio_rect() -> Rect2:
	var w := maxf(Ink.width(_song().title, SONG, Ink.cond), Ink.width(_song().artist, ARTIST, Ink.cond))
	return Rect2(size.x - M - w - PAD.x, _song_y() - PAD.y + 2.0, w + PAD.x * 2.0, 94.0 + PAD.y)


func _draw_radio(ci: Control) -> void:
	if radio == null or not radio.now.has("title"):
		return
	var y := _song_y()
	var w := maxf(Ink.width(_song().title, SONG, Ink.cond), Ink.width(_song().artist, ARTIST, Ink.cond))
	Ink.plate(ci, Rect2(size.x - M - w - PAD.x, y - PAD.y + 2.0, w + PAD.x * 2.0, 94.0 + PAD.y))
	Ink.on_plate(ci, _song().title, Vector2(size.x - M, y + 38.0), SONG, Ink.CREAM, Ink.cond, 2)
	Ink.on_plate(ci, _song().artist, Vector2(size.x - M, y + 80.0), ARTIST, Ink.CREAM, Ink.cond, 2)


## What somebody new is told, where the line will be as soon as there is one; at the right over the list of keys.
func _coach_rect(right := false) -> Rect2:
	if coach == null or coach.a <= 0.0:
		return Rect2()
	var marks_ := coach.of * 26.0 + 14.0 if coach.listed() and practice else 0.0
	var w := maxf(_coach_wide(coach.text), marks_ + Ink.width(coach.note, 30, Ink.cond))
	var h := (92.0 if marks_ > 0.0 or coach.note != "" else 46.0) + LESSON_STEP * coach.text.count("\n")
	return Rect2((M if not right else size.x - M - w) - PAD.x, _coach_foot(right) - h - PAD.y, w + PAD.x * 2.0, h + 14.0 + PAD.y * 2.0)


## The plate of a lesson: at the left, low, always.
func lesson_rect() -> Rect2:
	return _coach_rect(_right.has("coach"))


func _coach_wide(text: String) -> float:
	var w := 0.0
	for l in text.split("\n"):
		w = maxf(w, minf(Ink.width(l, LESSON, Ink.cond), size.x * 0.44))
	return w


## Where its last line is written.
func _coach_foot(right: bool) -> float:
	# (in a run above where a line stands, whether there is one or not: one place)
	if calm():
		return size.y - LESSON_OVER
	return size.y - 96.0 if not right else minf(size.y - 96.0, _keys_top() - 40.0)


## How to get up again stands under why he fell.
func _up_y() -> float:
	return _fell_y(_right.has("fell")) + UP + (TIP if String(fell.get("tip", "")) != "" else 0.0)


func _draw_coach(ci: Control) -> void:
	var k: Array = (ci as Piece).key
	var right: bool = k[5]
	if int(k[4]) > 0:
		var s := Ink.fit(k[0], WHY, Ink.cond, _room(), Ink.SMALL)
		var w := Ink.width(k[0], s, Ink.cond)
		var x0 := M if not right else size.x - M
		Ink.plate(ci, Rect2((x0 if not right else x0 - w) - PAD.x, float(k[4]) - 36.0 - PAD.y, w + PAD.x * 2.0, 46.0 + PAD.y * 2.0))
		Ink.on_plate(ci, k[0], Vector2(x0, float(k[4])), s, Ink.CREAM, Ink.cond, 2 * int(right))
		return
	var lines: PackedStringArray = String(k[0]).split("\n")
	var wide := (int(k[3]) * 26.0 + 14.0 if int(k[3]) > 0 else 0.0) + Ink.width(k[1], 30, Ink.cond)
	wide = maxf(wide, _coach_wide(k[0]))
	var x := M if not right else size.x - M - wide
	var y := _coach_foot(right) - LESSON_STEP * (lines.size() - 1)
	# (as high as what is written: "W: push" has no first row)
	var head := 92.0 if int(k[3]) > 0 or String(k[1]) != "" else 46.0
	Ink.plate(ci, Rect2(x - PAD.x, y - head - PAD.y, wide + PAD.x * 2.0, head + 14.0 + LESSON_STEP * (lines.size() - 1) + PAD.y * 2.0))
	for i in int(k[3]):
		var r := Rect2(x + i * 26.0, y - 72.0, 14.0, 14.0)
		ci.draw_rect(r.grow(2.0), Ink.EDGE)
		ci.draw_rect(r if i < int(k[2]) else r.grow(-1.0), Ink.CREAM if i < int(k[2]) else Ink.quiet(Color(Ink.CREAM, 0.55)), i < int(k[2]), -1.0 if i < int(k[2]) else 2.0)
	if String(k[1]) != "":
		Ink.on_plate(ci, k[1], Vector2(x + (int(k[3]) * 26.0 + 14.0 if int(k[3]) > 0 else 0.0), y - 57.0), 30, Ink.SOFT, Ink.cond)
	for l in lines:
		Ink.on_plate(ci, l, Vector2(x, y), Ink.fit(l, LESSON, Ink.cond, size.x * 0.44, Ink.SMALL), Ink.CREAM, Ink.cond)
		y += LESSON_STEP


## In practice: where what the lesson asks for can be done, a mark over it. (In a run it was seen hopping about: there the thing itself is lit, as far as it is an edge.)
func _tick_mark(dt: float) -> void:
	_mark_new += dt
	var p := _piece("mark")
	var cam := session.cam
	if calm() and not (early and coach != null and coach.asking == "lock") or coach == null or coach.target == null or coach.a < 0.3 or coach.roofed or cam == null or not cam.is_inside_tree():
		p.put(null)
		return
	var at: Vector3 = coach.target + Vector3.UP * 0.30
	# (a picture may be smaller than the border it keeps: renders and tools are 160x90)
	var box := Rect2(Vector2(110.0, 200.0), (size - Vector2(220.0, 300.0)).max(Vector2.ZERO))
	var q := cam.unproject_position(at) if not cam.is_position_behind(at) else Vector2.INF
	# (it stands on the thing itself or nowhere: not at the border of the picture, not beside him, not over a word)
	var over := Rect2(q - Vector2(62.0, 66.0), Vector2(124.0, 124.0))
	if q == Vector2.INF or not box.has_point(q) or him.size.x > 0.0 and over.intersects(him) or _word_rects().any(func(r: Rect2) -> bool: return over.intersects(r)):
		p.put(null)
		return
	# (it comes up somewhere else once a second and no more: "six directions in a second and a half")
	if q.distance_to(_mark_at) > MARK_JUMP:
		if _mark_new < MARK_EVERY:
			p.put(null)
			return
		_mark_new = 0.0
	p.position = (q + Vector2(0.0, -14.0)).round()
	_mark_at = q
	p.put([1], coach.a * _clear_of("mark", Rect2(q - Vector2(40.0, 60.0), Vector2(80.0, 80.0))))


const MARK_JUMP := 160.0          # px: that is somewhere else
const MARK_EVERY := 1.0           # s
var _mark_new := 9.0


## Where something is written now.
func _word_rects() -> Array:
	var o: Array = []
	var going := session.score.open or not _live.is_empty() or _early != ""
	for k: Array in [["rows", _rows_rect], ["number", _number_rect], ["out", func() -> Rect2: return _out_rect(_right.has("out"))], ["fell", func() -> Rect2: return _fell_rect(_right.has("fell"))],
			["coach", func() -> Rect2: return _coach_rect(_right.has("coach"))], ["prompt", func() -> Rect2: return _prompt_rect(_prompt_side)], ["within", _within_rect],
			["keys", _keys_rect], ["extra", _extra_rect], ["note", func() -> Rect2: return _note_rect(notices[0], _place) if not notices.is_empty() and _place >= 0 else Rect2()],
			["tell", _tell_rect], ["now", now_rect], ["once", func() -> Rect2: return _once_rect(SAFE, M)]]:
		if (_piece(k[0]) as Piece).visible:
			var r: Rect2 = (k[1] as Callable).call()
			if r.size.x > 0.0:
				o.append(r)
	if going:
		o.append(Rect2(M, _y() + 16.0, 390.0, 22.0))
	for i in paying.size():
		o.append(paid_rect(i))
	return o


func _draw_mark(ci: Control) -> void:
	var tip := PackedVector2Array([Vector2(-28.0, -38.0), Vector2(0.0, -8.0), Vector2(28.0, -38.0)])
	for c: Array in [[22.0, Ink.EDGE], [12.0, Ink.CREAM]]:
		ci.draw_polyline(tip, c[1], c[0], true)
		for v: Vector2 in tip:
			ci.draw_circle(v, c[0] * 0.5, c[1], true, -1.0, true)


## The edge he would come down on if he let go now, by its name, where a miss would be told of: faint and with the key that leans to it while he
## would have to lean, clear when it is his. (A thin line on the edge itself was tried: from right behind him the place is behind him.)
const REACH_IN := 0.10
const REACH_OUT := 0.12
const REACH_FAINT := 0.80


func _tick_reach(dt: float) -> void:
	var r := Reach.find(session.sim) if reach_on and session.sim.loading else {}
	if reach_for_test != null:
		r = reach_for_test
	if not r.is_empty():
		_reach = r
	_reach_a = move_toward(_reach_a, 0.0 if r.is_empty() else 1.0, dt / (REACH_OUT if r.is_empty() else REACH_IN))
	var name_ := _reach_name() if not _reach.is_empty() and _reach_a > 0.0 else ""
	if name_ == "" or _piece("coach").visible or not tell.is_empty() or not fell.is_empty() or not paying.is_empty() or _piece("rows").visible and _piece("once").visible:
		_piece("within").put(null)
		return
	var key := ""
	if not _reach.takes:
		var to := "left" if int(_reach.hand) < 0 else "right"
		key = to if Controls.last_device_pad else Bindings.name_of(to)
	_within = [name_, key, int(_reach.takes), _tell_y()]
	_piece("within").put(_within, _reach_a * _clear_of("within", _within_rect()))


func _reach_name() -> String:
	if _reach.has("name"):
		return _reach.name
	var P := session.sim.edges.polys[_reach.poly]
	return place.group_name(P.group) if place != null and place.group_name(P.group) != "" else P.name


func _within_rect() -> Rect2:
	var w := Ink.width(String(_within[0]), SAID, Ink.cond)
	if String(_within[1]) != "":
		w += Ink.cap_width(_within[1], CAP) + 12.0
	return Rect2(M - PAD.x, float(_within[3]) - 38.0 - PAD.y, w + PAD.x * 2.0, 50.0 + PAD.y * 2.0)


func _draw_within(ci: Control) -> void:
	var k: Array = (ci as Piece).key
	var x := M
	var w := Ink.width(String(k[0]), SAID, Ink.cond) + (Ink.cap_width(k[1], CAP) + 12.0 if String(k[1]) != "" else 0.0)
	Ink.plate(ci, Rect2(M - PAD.x, float(k[3]) - 38.0 - PAD.y, w + PAD.x * 2.0, 50.0 + PAD.y * 2.0))
	if String(k[1]) != "":
		x += Ink.cap(ci, k[1], Vector2(x, k[3]), CAP, Controls.last_device_pad, true) + 12.0
	Ink.on_plate(ci, k[0], Vector2(x, k[3]), SAID, Ink.quiet(Color(Ink.CREAM, 1.0 if k[2] else REACH_FAINT)), Ink.cond)


## What to press at the edge he comes to (Prompts): low in the middle, or beside him where he is there, never over the line's words.
const PROMPT := 42
const PROMPT_CAP := 34
const PROMPT_Y := 46.0             # from the foot of the picture to the line it is written on
const PROMPT_STEPS := [0.0, 150.0, 300.0, -150.0, 450.0, 600.0, -300.0, INF]      # (the last: at the left margin)


## Nothing else is told in words just now (a fall, the end).
func prompt_free() -> bool:
	return fell.is_empty() and not session.score.over and tell.is_empty() and _safe_t < 0.0 and not (calm() and _note_there and not notices.is_empty() and notices[0].get("key", false))


func _tick_prompt() -> void:
	if not prompts.ask.is_valid():
		prompts.ask = _ask_help
		prompts.sees = _sees
		prompts.could = _could
		prompts.soon = _soon
		prompts.touches = func(e: Dictionary) -> bool: return _contact(session.sim, int(e.poly), int(e.get("right", true)) * 2 - 1) < TOUCH
	if prompts.a <= 0.0 or prompts.say.is_empty() or not on or not prompt_free() or _reach_a > 0.0 and _piece("within").visible:
		sign.forget()
		_sign_key = -1
		for n: String in ["prompt", "now", "steer"]:
			_piece(n).put(null)
		_steer_on = false
		return
	var pad := Controls.last_device_pad
	if not _prompt_fits(_prompt_side):
		for k in PROMPT_STEPS.size():
			if _prompt_fits(k):
				_prompt_side = k
				break
	elif _prompt_side != 0 and prompts.a < 0.1 and _prompt_fits(0):
		_prompt_side = 0
	_lit = lit_for_test if lit_for_test != null else prompts.takes
	# (where there is no room at all for it, it waits: it is there to be read)
	var clear_ := _clear_of("prompt", _prompt_rect(_prompt_side), not _prompt_fits(_prompt_side) and him.size.x > 0.0 and not _prompt_rect(_prompt_side).intersects(him))
	# (after the last grind there is a sign and no line)
	var line_: bool = prompts.say.get("id", "") != "again"
	_piece("prompt").put([prompts.say.parts, pad, size, _prompt_side, int(_sign_lit()) + int(_can_tell())] if line_ else null, prompts.a * clear_)
	var why := why_not.said if why_not.said != "" else ("closer" if prompts.beside > CLOSER else ("too close" if prompts.beside < TOO_CLOSE else "not yet"))
	# (W still down from pushing makes another grind of it than the one that is named: that first, then now)
	_prompt_there = clear_
	var at_edge := int(prompts.say.get("poly", 0)) * 2 + int(int(prompts.say.get("hand", 1)) > 0)
	if at_edge != _sign_key or not _has_now():
		_sign_key = at_edge
		_sign_at = Vector2.INF
		sign.forget()
	# (who has jumped is told nothing else: what it said it has said; but not that he is to let go of what he pushed with)
	if session.sim.state != SkaterSim.S.RIDE and sign.word.begins_with(EdgeWord.LAST):
		sign.forget()
	# (what it said was of him rolling: off a step, in a stumble it is said no more; who has jumped has done it)
	if session.sim.state == SkaterSim.S.RIDE and session.sim.stumble_t > 0.0 or session.sim.state == SkaterSim.S.AIR and session.sim.takeoff_kind == "roll":
		if sign.word == "now":
			sign.forget()
	# (who rubs along a wall or has just bumped into something has no eye for another edge)
	if rubs_t < RUBS and not _lit:
		why = ""
	# (nor is who could have it this moment told what is wrong)
	if prompts.can and not _lit:
		why = ""
	if _has_now() and session.sim.state == SkaterSim.S.RIDE:
		sign.ask(_sign_words(why, pad) if not _lit else (_let_go_w(pad) if _w_is_down() else "now"))
		sign.tick(_dt)
	if sign.word != "":
		_place_sign()
	# (it is moved, not drawn again, as he goes along the edge)
	_piece("now").position = now_rect().position.round()
	# (one thing at one time beside him: with the meter or a large word there is no reason, only what is to be done at once)
	var one := sign.word != "" and (_sign_lit() or not _meter_on and big.is_empty())
	_piece("now").put([sign.word == "now", now_rect().size, sign.word, _now_do() if sign.word == "now" else ""] if one else null, prompts.a * clear_)
	_tick_steer(pad, clear_)


var _could_key := -1
var _could_t := 0.0               # s for which there has been something to do about the edge he is at


## There is something to be said of this edge: a jump would take it, or there is a thing to do that would make it so. (One question to the help in a drawn picture: why_not.gd.)
func _could(e: Dictionary, takes: bool) -> bool:
	if lit_for_test != null or not _help_there():
		return true
	var key := int(e.poly) * 2 + int(bool(e.right))
	if key != _could_key:
		_could_key = key
		_could_t = 0.0
		_could_off = 0.0
		why_not.forget()
	if takes:
		why_not.forget()
		_could_t = maxf(_could_t, 1.0)
		_could_off = 0.0
		return true
	why_not.tick(_dt, session.sim, e, bool(e.right))
	# (nothing helps, "not yet": the line would stand there and say nothing. For a moment it is still what it was)
	if why_not.said in ["", "not yet"]:
		_could_off += _dt
		if _could_off > COULD_STAYS:
			_could_t = 0.0
		return _could_t >= COULD
	_could_off = 0.0
	_could_t += _dt
	return _could_t >= COULD


## How soon he runs into the edge's own face, riding on as he does (s; 9: he does not): the press and the jump take a quarter of a second, and who touches it before that has jumped in vain ("Just missed the ledge, although he is right
## over it": the fresh player of round 5).
const TOUCH := 0.28
func _contact(sim: SkaterSim, poly: int, hand: int) -> float:
	if sim.edges == null or poly < 0 or poly >= sim.edges.polys.size():
		return 9.0
	var e := Prompts.of(sim, poly, hand)
	var rel := Vector3(sim.pos.x - (e.at as Vector3).x, 0.0, sim.pos.z - (e.at as Vector3).z)
	if rel.length() < 0.02:
		return 0.0
	var closing := -sim.vel.dot(rel.normalized())
	return 9.0 if closing < 0.2 else rel.length() / closing


const COULD := 0.10               # s
const COULD_STAYS := 0.25
var _could_off := 0.0
var _prompt_there := 1.0          # how much of the line there is room for
var _sign_key := -1               # the edge the sign is of
var _sign_at := Vector2.INF       # the middle of it


## The stick is up (W), and what is named at the edge has no up in it.
func _w_is_down() -> bool:
	var inp: SimInput = session.sim._in
	if inp == null or inp.y <= W_DOWN or session.sim.state != SkaterSim.S.RIDE:
		return false
	return not (prompts.say.get("parts", []) as Array).any(func(w: Variant) -> bool: return w is Array and w.has("fwd"))


## ("With 'faster' on the sign and W down I had no idea what else to do": who wants another grind than W makes of it pushes with the other key)
func _faster(pad: bool) -> String:
	return "faster: %s" % Bindings.name_of("push", pad)


## What the sign says, as a thing to press where there is a key for it. ("The arrow says the edge is on the right, the hint says turn left": the arrow is the edge's place, the word is how to go along it.)
func _sign_words(w: String, pad: bool) -> String:
	match w:
		"faster":
			return _faster(pad)
		"turn left":
			return ("stick left" if pad else Bindings.name_of("left")) + ": along it"
		"turn right":
			return ("stick right" if pad else Bindings.name_of("right")) + ": along it"
	return w


const RUBS := 1.2                 # s after a bump or a brush in which the sign says no reason
var rubs_t := 9.0                 # s since he bumped into something or rubbed along it (main: the simulation's "brush", "stumble", "bump", "clip")


func _let_go_w(pad: bool) -> String:
	return "let go of the stick" if pad else "let go of %s" % Bindings.name_of("fwd")


## It is now, as the sign says (which does not change twice in a moment), or only W is in the way.
func _sign_lit() -> bool:
	return sign.word == "now" or sign.word.begins_with(EdgeWord.LAST)


## There is a place for "now" beside the line.
func _has_now() -> bool:
	var parts: Array = prompts.say.get("parts", [])
	return not parts.is_empty() and parts[0] is Dictionary and _can_tell()


## On the edge itself, a little before him, where he looks: one word. (It stood at the foot of the picture, right of what is to be pressed, until the fresh critic of round 3: "one hint, on the edge itself, that says now".)
const NOW := 60
const NOT_YET := 48
const SIGN_ON := 1.4              # m along it from where he is
const SIGN_UP := 0.35             # ... over it
const SIGN_FOOT := 150.0          # px of the foot of the picture that are not its
const SIGN_OFF := 26.0            # ... and so far off him
const CLOSER := 0.9               # m: further beside it a jump takes it half as often (tests/now_try.gd: 0.4 to 0.8 m 1,941 of 2,025, 1.0 to 1.6 m 209 of 376 at 5 m/s) ...
const TOO_CLOSE := 0.2            # ... and so near there is no room to jump (65 of 398): which it is, it says
const W_DOWN := 0.35              # of the stick, up: the simulation asks for a nose from 0.4
const NOW_HIGH := 70.0
const NOW_DO := 40                # what it asks for, beside "now"


func now_rect() -> Rect2:
	if sign.word == "" or _sign_at == Vector2.INF:
		return Rect2()
	return _sign_rect(_sign_at)


## What "now" asks for: to press; the second key where only Space is down; to let go.
func _now_do() -> String:
	var sim := session.sim
	if not sim.loading:
		return "press"
	if (sim._bits & SkaterSim.B_LOCK) == 0:
		return "hold %s" % Bindings.name_of("lock", Controls.last_device_pad)
	return "let go"


func _sign_rect(at: Vector2) -> Rect2:
	var w := (Ink.width("now", NOW, Ink.bold) + 16.0 + Ink.width(_now_do(), NOW_DO, Ink.cond) if sign.word == "now" else Ink.width(sign.word, NOT_YET, Ink.cond)) + 44.0
	return Rect2(at - Vector2(w, NOW_HIGH) * 0.5, Vector2(w, NOW_HIGH))


## Over the edge, a step before him; at his side where it is not in the picture. Never on him, and on no word of the line's.
func _place_sign() -> void:
	var right: bool = int(prompts.say.get("hand", 1)) > 0
	var half := _sign_rect(Vector2.ZERO).size * 0.5
	var q := Vector2(him.end.x + SIGN_OFF + half.x if right else him.position.x - SIGN_OFF - half.x, him.end.y - him.size.y * 0.25)
	if him.size.x <= 0.0:
		q = Vector2(size.x * (0.62 if right else 0.38), size.y * 0.62)
	var cam := session.cam
	var e: Dictionary = prompts.edge
	if him_for_test == null and cam != null and cam.is_inside_tree() and session.sim.edges != null and e.has("poly") and int(e.poly) < session.sim.edges.polys.size():
		var P := session.sim.edges.polys[int(e.poly)]
		var s := float(e.s) + float(e.dir) * SIGN_ON
		s = fposmod(s, P.length) if P.closed else clampf(s, 0.0, P.length)
		var w: Vector3 = session.sim.edges.at(P.id, s)[0] + Vector3.UP * SIGN_UP
		if not cam.is_position_behind(w):
			q = cam.unproject_position(w)
	# (to the side of the edge, off him)
	var r := Rect2(q - half, half * 2.0)
	if him.size.x > 0.0 and r.intersects(him.grow(SIGN_OFF * 0.5)):
		q.x = him.end.x + SIGN_OFF + half.x if right else him.position.x - SIGN_OFF - half.x
	q = q.clamp(Vector2(M, TOP + 60.0) + half, size - Vector2(M, SIGN_FOOT) - half)
	for k: Array in [["rows", _rows_rect], ["number", _number_rect], ["out", func() -> Rect2: return _out_rect(_right.has("out"))]]:
		if not (_piece(k[0]) as Piece).visible:
			continue
		var b: Rect2 = (k[1] as Callable).call()
		if b.size.x > 0.0 and Rect2(q - half, half * 2.0).grow(12.0).intersects(b):
			q.y = b.position.y - 14.0 - half.y
	var c := call_rect().grow(10.0)
	if not big.is_empty() and big.has("at") and Rect2(q - half, half * 2.0).intersects(c):
		q.y = c.position.y - half.y if c.position.y - half.y * 2.0 > TOP + 60.0 else c.end.y + half.y
	for i in paying.size():
		var b := paid_rect(i)
		if Rect2(q - half, half * 2.0).grow(12.0).intersects(b):
			q.x = b.end.x + 24.0 + half.x
	_sign_at = q if _sign_at == Vector2.INF or _sign_at.distance_to(q) > 420.0 else _sign_at.lerp(q, 1.0 - exp(-_dt / 0.07))
	if him.size.x > 0.0 and _sign_rect(_sign_at).intersects(him) or _sign_rect(_sign_at).intersects(c):
		_sign_at = q


func _draw_now(ci: Control) -> void:
	var k: Array = (ci as Piece).key
	if k.size() < 3:
		return
	var r := Rect2(Vector2.ZERO, k[1])
	var sb := StyleBoxFlat.new()
	sb.bg_color = EDGE_COL if k[0] else Ink.PLATE
	sb.border_color = Ink.EDGE if k[0] else Ink.quiet(Color(Ink.CREAM, 0.55))
	sb.set_border_width_all(3 if k[0] else 2)
	sb.set_corner_radius_all(10)
	ci.draw_style_box(sb, r)
	var c := r.get_center()
	if k[0]:
		# ("now", and what to do: "whether it means press or let go only became clear by trying")
		var do_: String = k[3] if k.size() > 3 and k[3] is String else ""
		var nw := Ink.width("now", NOW, Ink.bold)
		var x := r.position.x + (r.size.x - nw - (16.0 + Ink.width(do_, NOW_DO, Ink.cond) if do_ != "" else 0.0)) * 0.5
		Ink._put(ci, "now", Vector2(x, c.y + NOW * 0.34), NOW, Ink.DARK, Ink.bold, 0, 1.0, Ink.BARE, 0.0, EDGE_COL)
		if do_ != "":
			Ink._put(ci, do_, Vector2(x + nw + 16.0, c.y + NOW * 0.34), NOW_DO, Ink.DARK, Ink.cond, 0, 1.0, Ink.BARE, 0.0, EDGE_COL)
	else:
		var sz := Ink.fit(k[2], NOT_YET, Ink.cond, r.size.x - 20.0, 22)
		Ink._put(ci, k[2], Vector2(c.x, c.y + sz * 0.34), sz, Ink.CREAM, Ink.cond, 1, 1.0, Ink.BARE, 0.0, Ink.PLATE)


## A and D steer, and choose the grind: which of the two, and until when, is said once, over the first line with such a direction in it.
const STEER := 38
const STEER_READ := 2.0
var _steer_t := 0.0
var _steer_on := false


func _steer_text(pad: bool) -> String:
	var held := "%s and %s" % [Bindings.name_of("pop", pad), Bindings.name_of("lock", pad)]
	return "The stick steers until you hold %s" % held if pad else "%s and %s steer until you hold %s" % [Bindings.name_of("left"), Bindings.name_of("right"), held]


func _tick_steer(pad: bool, there: float) -> void:
	var p := _piece("steer")
	# (with the first line of all as well: "I needed it earlier")
	var of_it: bool = (prompts.say.get("parts", []) as Array).any(func(w: Variant) -> bool: return w is Array and (w.has("left") or w.has("right"))) or prompts.say.get("id", "") == "grind" and prompts.made() == 0
	if not of_it or not says_once or not _has_now() or once.has("steer") and not _steer_on or prompts.a < 0.5:
		p.put(null)
		return
	_steer_on = true
	var t := _steer_text(pad)
	var a := prompts.a * there * _clear_of("steer", _steer_rect(t))
	p.put([t, _steer_rect(t)], a)
	_steer_t += _dt if a > 0.5 else 0.0
	if _steer_t > STEER_READ and not once.has("steer"):
		once["steer"] = true
		_steer_t = 0.0


func _steer_rect(t: String) -> Rect2:
	var w := Ink.width(t, STEER, Ink.cond)
	return Rect2(_prompt_rect(_prompt_side).get_center().x - w * 0.5 - PAD.x, size.y - PROMPT_Y - 124.0 - PAD.y, w + PAD.x * 2.0, 46.0 + PAD.y * 2.0)


func _draw_steer(ci: Control) -> void:
	var k: Array = (ci as Piece).key
	var r: Rect2 = k[1]
	Ink.plate(ci, r)
	Ink.on_plate(ci, k[0], Vector2(r.position.x + PAD.x, r.position.y + PAD.y + 36.0), STEER, Ink.CREAM, Ink.cond)


## Is it in the picture?
func _sees(at: Vector3) -> bool:
	var cam := session.cam
	if cam == null or not cam.is_inside_tree():
		return true
	return not cam.is_position_behind(at) and Rect2(Vector2.ZERO, size).grow(-20.0).has_point(cam.unproject_position(at))


## Is there somebody to ask whether a jump would take the edge?
func _can_tell() -> bool:
	if lit_for_test != null:
		return true
	return not prompts.say.get("id", "") in ["off", "loose"] and _help_there()


func _help_there() -> bool:
	if not "aim" in session:
		return false
	var aim: Object = session.get("aim")
	return aim != null and aim.has_method("would_take") and ("aim_help" not in session or bool(session.get("aim_help")))


## What a jump with LOCK held would take from here, as the grind help says it ({} where there is none, or it is off).
## The edge that a jump would take a moment from now; looked at in pieces, again when it is asked to (and what was seen last until that is done).
var _ahead := Ahead.new()
var _ahead_at := -9.0             # when it was asked last
func _soon(again: bool) -> int:
	if lit_for_test != null or not _can_tell():
		return int(prompts.take.get("poly", -1))
	# (what was seen a while ago is nothing)
	var t: float = session.sim.time
	if t - _ahead_at > 0.1 or t < _ahead_at:
		_ahead.forget()
		again = true
	_ahead_at = t
	if again and not _ahead.busy():
		_ahead.begin(session.sim)
	_ahead.step()
	return _ahead.poly


func _ask_help() -> Dictionary:
	return session.get("aim").call("would_take") if lit_for_test == null and _can_tell() else {}



## It lies on him, on what is said of the line, or on the small line in the corner.
func _prompt_fits(k: int) -> bool:
	var r := _prompt_rect(k)
	if r.position.x < M or r.end.x > size.x - M or him.size.x > 0.0 and r.intersects(him):
		return false
	for q: Rect2 in [_note_rect(notices[0], _place) if not notices.is_empty() and _place >= 0 and float(notices[0].t) > 0.0 else Rect2(), _keyline_rect(Controls.last_device_pad) if key_line else Rect2(), _coach_rect(_right.has("coach")) if coach != null and coach.a > 0.0 and lesson_fits() else Rect2(),
			Rect2(_keys_rect().position - Vector2(0.0, KEYS_UP - _keys_up), _keys_rect().size) if not keys.is_empty() and keys_a > 0.0 else Rect2(), _out_rect(_right.has("out")) if not out.is_empty() else Rect2(), _once_rect(SAFE, M) if _safe_a > 0.0 else Rect2()]:
		if q.size.x > 0.0 and r.grow(10.0).intersects(q):
			return false
	return true


func _prompt_rect(k: int) -> Rect2:
	var w := _prompt_flow(null, Vector2.ZERO, prompts.say.get("parts", []), Controls.last_device_pad) + PAD.x * 2.0
	var x := size.x * 0.5 - w * 0.5 + float(PROMPT_STEPS[k]) if PROMPT_STEPS[k] != INF else M
	return Rect2(x, size.y - PROMPT_Y - 48.0 - PAD.y, w, 66.0 + PAD.y * 2.0)


## Words and keys in a line, and an arrow to the side the edge is on; returns how wide it is ("now" stands beside it: now_rect).
## `when`: 0 nobody can tell, 1 a jump would not take it yet, 2 it would.
func _prompt_flow(ci: CanvasItem, at: Vector2, parts: Array, pad: bool, when := 0) -> float:
	var lit := when == 2
	var x := at.x
	for w: Variant in parts:
		if w is Dictionary:
			x += _edge_sign(ci, Vector2(x, at.y), int(w.edge)) + 22.0
		elif w is Array:
			if pad and (w as Array).any(func(q): return q in ["left", "right", "fwd", "back"]):
				# (one stick: its directions are one arrow)
				for q: String in ["pop", "lock"]:
					if not (w as Array).has(q):
						continue
					var b := Bindings.name_of(q, pad)
					if ci != null:
						Ink.cap(ci, b, Vector2(x, at.y), PROMPT_CAP, pad, true)
					x += Ink.cap_width(b, PROMPT_CAP) + 12.0
					if ci != null:
						Ink.on_plate(ci, "+", Vector2(x, at.y), PROMPT, Ink.CREAM, Ink.cond)
					x += Ink.width("+", PROMPT, Ink.cond) + 12.0
				x += Ink.stick_cap(ci, Screens._way(w), Vector2(x, at.y), PROMPT_CAP, true) + 12.0
				continue
			for a: String in w:
				if a == "+":
					if ci != null:
						Ink.on_plate(ci, "+", Vector2(x, at.y), PROMPT, Ink.CREAM, Ink.cond)
					x += Ink.width("+", PROMPT, Ink.cond) + 12.0
					continue
				var n := Bindings.name_of(a, pad)
				if ci != null:
					Ink.cap(ci, n, Vector2(x, at.y), PROMPT_CAP, pad, true)
				x += Ink.cap_width(n, PROMPT_CAP) + 12.0
		else:
			var word := String(w)
			if word.begins_with(","):
				x -= 10.0
			if ci != null:
				Ink.on_plate(ci, word, Vector2(x, at.y), PROMPT, EDGE_COL if lit and w == parts[-1] else Ink.CREAM, Ink.cond)
			x += Ink.width(word, PROMPT, Ink.cond) + 12.0
	return x - at.x - 12.0


## "edge" with an arrow to its side.
func _edge_sign(ci: CanvasItem, at: Vector2, side: int) -> float:
	var t := "edge"
	var w := Ink.width(t, PROMPT, Ink.cond)
	if ci != null:
		var x0 := at.x if side < 0 else at.x + w + 10.0
		var y := at.y - 13.0
		var d := 14.0
		var tri := PackedVector2Array([Vector2(x0 + (0.0 if side < 0 else d), y), Vector2(x0 + (d if side < 0 else 0.0), y - 11.0), Vector2(x0 + (d if side < 0 else 0.0), y + 11.0)])
		for q: Array in [[6.0, Ink.EDGE], [0.0, EDGE_COL]]:
			if float(q[0]) > 0.0:
				ci.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), q[1], q[0], true)
			else:
				ci.draw_colored_polygon(tri, q[1])
		Ink.on_plate(ci, t, Vector2(at.x + (24.0 if side < 0 else 0.0), at.y), PROMPT, EDGE_COL, Ink.cond)
	return w + 24.0


func _draw_prompt(ci: Control) -> void:
	var k: Array = (ci as Piece).key
	var r := _prompt_rect(int(k[3]))
	# (what is drawn is what is there: the width of these words, not of those that come next)
	var w := _prompt_flow(null, Vector2.ZERO, k[0], k[1]) + PAD.x * 2.0
	Ink.plate(ci, Rect2(r.position, Vector2(w, r.size.y)))
	_prompt_flow(ci, Vector2(r.position.x + PAD.x, size.y - PROMPT_Y), k[0], k[1], int(k[4]) if k.size() > 4 else 0)


## The edge it is said of, for who has not ground five times: a line along it, where it is seen and he is not before it.
const EDGE_STEP := 0.4
const EDGE_N := 13
const EDGE_MOST := 24
const EDGE_LOOK := 0.10
const EDGE_COL := Color(1.0, 0.86, 0.48)
const EDGE_WIDE := [3.0, 7.0]     # ... thin until a jump would take it, and broad then: that is where he looks
const EDGE_THERE := [0.50, 0.95]


var _edge_there := 0.0


func _tick_edge(dt: float) -> void:
	var p := _piece("edgeline")
	var cam := session.cam
	var e: Dictionary = prompts.edge if prompts.edge_a > 0.0 else {}
	var ea := prompts.edge_a
	var n := EDGE_N
	# (as the sign says: the edge does not blink)
	var lit := int(_sign_lit() or not _can_tell())
	# (or what a lesson means by "the lit edge", "the lit kerb")
	if e.is_empty() and coach != null and coach.a > 0.0 and not coach.lit_edge().is_empty():
		e = coach.lit_edge()
		e["dir"] = 1
		var long: float = session.sim.edges.polys[int(e.poly)].length if session.sim.edges != null else 0.0
		n = clampi(int(ceil(long / EDGE_STEP)) + 1, EDGE_N, EDGE_MOST)
		# (all of it, or as much of it as that is on either side of where the arrow stands)
		e["s"] = clampf(float(e.s) - (n - 1) * EDGE_STEP * 0.5, 0.0, maxf(0.0, long - (n - 1) * EDGE_STEP)) + EDGE_STEP
		ea = coach.a
		lit = 1
	elif not e.is_empty():
		# (it goes with the words it belongs to: without them somebody jumped for it and missed)
		ea *= _prompt_there
	_edge_there = ea
	if e.is_empty() or not on or cam == null or not cam.is_inside_tree() or session.sim.edges == null:
		p.put(null)
		return
	var P := session.sim.edges.polys[int(e.poly)]
	_edge_look -= dt
	var look := _edge_look <= 0.0
	if look:
		_edge_look = EDGE_LOOK
		_edge_seen = []
	var pts := PackedVector2Array()
	var lines: Array = []
	var wr := _words_there()
	for k in n:
		var s: float = float(e.s) + float(e.dir) * (k * EDGE_STEP - EDGE_STEP)
		s = fposmod(s, P.length) if P.closed else clampf(s, 0.0, P.length)
		var q: Vector3 = session.sim.edges.at(P.id, s)[0] + Vector3.UP * 0.02
		var there := not cam.is_position_behind(q)
		if there and look:
			# (what it belongs to does not hide it: a low camera looks along its top)
			_edge_seen.append(not (session.sim.wq != null and session.sim.wq.ray(cam.global_position, q) and session.sim.wq.hit_pos.distance_to(q) > 0.25 and session.sim.wq.hit_group != P.group))
		elif look:
			_edge_seen.append(false)
		there = there and k < _edge_seen.size() and _edge_seen[k]
		if there:
			var at := cam.unproject_position(q)
			there = not (him.size.x > 0.0 and him.grow(4.0).has_point(at)) and not wr.any(func(r: Rect2) -> bool: return r.has_point(at))
			if there:
				pts.append(at.snapped(Vector2(0.5, 0.5)))
		if not there and pts.size() > 1:
			lines.append(pts)
		if not there:
			pts = PackedVector2Array()
	if pts.size() > 1:
		lines.append(pts)
	p.put([lines, lit] if not lines.is_empty() else null, _edge_there * float(EDGE_THERE[lit]))


func _draw_edgeline(ci: Control) -> void:
	var k: Array = (ci as Piece).key
	var w: float = EDGE_WIDE[int(k[1]) if k.size() > 1 and k[1] is int else 1]
	for l: PackedVector2Array in k[0]:
		ci.draw_polyline(l, Color(Ink.EDGE, 0.75), w + 6.0, true)
		ci.draw_polyline(l, EDGE_COL, w, true)


## He holds the board and would come down so hard with it that it is a fall: said in time to let go, and felt in the hands.
const HOLD_S := 0.60              # so long before the ground
const HOLD_LAST := 0.06


func _tick_hold(sim: SkaterSim) -> void:
	_held_t += _dt
	if sim.state != SkaterSim.S.AIR or sim.grab_id == "" or not sim.land_known or sim.land_t > HOLD_S or sim.land_t < HOLD_LAST:
		return
	var v := sim.body_vel() + Vector3(0.0, -SkaterSim.G * maxf(sim.land_t, 0.0), 0.0)
	if -v.dot(sim.land_n) <= SkaterSim.HOLD_MAX:
		return
	var text := "Let go of %s" % Bindings.name_of("grab", Controls.last_device_pad)
	if tell.get("text", "") != text or float(tell.t) > TELL - 0.4:
		tell = {"text": text, "t": 0.0, "held": true}
	if _held_t > 0.8:
		_held_t = 0.0
		Rumble.warn()


## The small line lower right: which key opens the controls.
func key_line_tick() -> void:
	# (half a minute into a run it has been read; and it is never there with a place's name)
	if not on or not key_line or not practice and (_run_t > KEYLINE_FOR or _note_there and not notices.is_empty() and not notices[0].get("key", false)):
		_piece("keyline").put(null)
		return
	var pad := Controls.last_device_pad
	_piece("keyline").put([Bindings.name_of("help", pad), pad, size], KEYLINE_A * _clear_of("keyline", _keyline_rect(pad)))


func _keyline_rect(pad: bool) -> Rect2:
	var w := Ink.width(KEYLINE_SAYS, KEYLINE, Ink.cond)
	var c := Ink.cap_width(Bindings.name_of("help", pad), KEYLINE_CAP)
	return Rect2(size.x - M - w - 10.0 - c, size.y - 38.0, w + 10.0 + c, 28.0)


func _draw_keyline(ci: Control) -> void:
	var pad: bool = (ci as Piece).key[1]
	var r := _keyline_rect(pad)
	var cw := Ink.cap(ci, (ci as Piece).key[0], Vector2(r.position.x, size.y - 18.0), KEYLINE_CAP, pad, true)
	Ink.on(ci, KEYLINE_SAYS, Vector2(r.position.x + cw + 10.0, size.y - 18.0), KEYLINE, Ink.CREAM, Ink.cond)


## In practice: what the keys do now, in the corner.
func _keys_rect() -> Rect2:
	var w := 0.0
	var c := 0.0
	for k: Array in keys:
		w = maxf(w, Ink.width(k[1], KEY, Ink.cond))
		var cw := 0.0
		for n: String in k[0]:
			cw += Ink.cap_width(n, CAP) + 6.0
		c = maxf(c, cw)
	return Rect2(size.x - M - w - 16.0 - c, size.y - 82.0 - _keys_up - KEY_STEP * (keys.size() - 1), w + 16.0 + c, KEY_STEP * keys.size())


func _draw_keys(ci: Control) -> void:
	var r := _keys_rect()
	var w := 0.0
	for k: Array in keys:
		w = maxf(w, Ink.width(k[1], KEY, Ink.cond))
	var y := r.position.y + 32.0
	for k: Array in keys:
		Ink.on(ci, k[1], Vector2(size.x - M - w, y), KEY, Ink.CREAM, Ink.cond)
		var x := size.x - M - w - 16.0
		for i in range(k[0].size() - 1, -1, -1):
			x -= Ink.cap_width(k[0][i], CAP)
			Ink.cap(ci, k[0][i], Vector2(x, y), CAP, Controls.last_device_pad, true)
			x -= 6.0
		y += KEY_STEP


## ... and how fast he is and how the last pop and flip were, under the score.
func _extra_rect() -> Rect2:
	var w := 0.0
	for e: Array in extra:
		w = maxf(w, Ink.width(e[1], EXTRA, Ink.tab))
	return Rect2(M, TOP + 28.0, 136.0 + w, EXTRA_STEP * extra.size())


func _draw_extra(ci: Control) -> void:
	var y := TOP + 58.0
	for e: Array in extra:
		Ink.on(ci, e[0], Vector2(M, y), EXTRA, Ink.CREAM, Ink.cond)
		Ink.on(ci, e[1], Vector2(M + 136.0, y), EXTRA, Ink.CREAM, Ink.tab)
		y += EXTRA_STEP


# ---- balance -----------------------------------------------------------------------------------------

## A spirit level: the bubble is where his weight is. It stands beside him, never over him.
func _tick_meter(sim: SkaterSim, dt: float) -> void:
	var kind := 0
	var b := 0.0
	if sim.state == SkaterSim.S.GRIND:
		_last_bal = sim.bal
	if sim.state == SkaterSim.S.GRIND and sim.grind_t > 0.35:
		kind = 1
		b = sim.bal
	elif sim.manual != 0 and sim.state == SkaterSim.S.RIDE:
		kind = 2
		b = sim.bal
	if kind == 0:
		_meter_on = false
		_meter = Rect2()
		_piece("meter").put(null)
		return
	var half := Vector2(BAL, 22) if kind == 1 else Vector2(22, BAL * 0.64)
	var goal := Vector2(size.x * 0.5, size.y - 96.0)
	if him.size.x > 0.0:
		if kind == 1:
			goal = Vector2(him.get_center().x, him.end.y + 52.0)
			if goal.y > size.y - 46.0:
				goal.y = him.position.y - 52.0
		else:
			# (at the side where no large word and no sign stands: "closer", "New gap" and the meter lay on one another)
			var at := func(right: bool) -> Vector2: return Vector2(him.end.x + 76.0 if right else him.position.x - 76.0, him.get_center().y + him.size.y * 0.12)
			var bad := func(g: Vector2) -> bool:
				var q := Rect2(g - half - Vector2(4, 4), half * 2.0 + Vector2(8, 8))
				return g.x > size.x - 60.0 or g.x < 60.0 or call_rect().size.x > 0.0 and q.intersects(call_rect().grow(8.0)) or _piece("now").visible and q.intersects(now_rect().grow(6.0))
			goal = at.call(_meter_right)
			if not _meter_on or bad.call(goal):
				_meter_right = not bad.call(at.call(true)) or bad.call(at.call(false))
				goal = at.call(_meter_right)
				if goal.x > size.x - 60.0:
					goal = at.call(false)
	goal = goal.clamp(half + Vector2(30, 30), size - half - Vector2(30, 30))
	_meter_at = goal if not _meter_on else _meter_at.lerp(goal, 1.0 - exp(-dt / 0.10))
	_meter_on = true
	# the hand that smooths it must not leave it lying on him
	var r := Rect2(_meter_at - half - Vector2(4, 4), half * 2.0 + Vector2(8, 8))
	if him.size.x > 0.0 and r.intersects(him):
		_meter_at = goal
		r = Rect2(_meter_at - half - Vector2(4, 4), half * 2.0 + Vector2(8, 8))
	_meter = r
	var p := _piece("meter")
	p.position = _meter_at.round()
	p.put([kind, snappedf(clampf(b, -1.0, 1.0), 0.01), sim.manual])


func meter_rect() -> Rect2:
	return _meter


## How red the dot is: from half of the way to the fall ("the dot turns red only just before the end").
static func warn_of(b: float) -> float:
	return smoothstep(0.30, 0.65, absf(b))


func _draw_meter(ci: Control) -> void:
	var k: Array = (ci as Piece).key
	var b: float = k[1]
	var warn := warn_of(b)
	var col := Ink.CREAM.lerp(Ink.RUST, warn)
	# upright for a manual: forward is up
	var along := Vector2(1, 0)
	var at := b * BAL * 0.95
	var far := BAL
	if int(k[0]) == 2:
		along = Vector2(0, 1)
		far = BAL * 0.64
		at = b * (1.0 if int(k[2]) == 1 else -1.0) * far * 0.94
	var line := Ink.quiet(Color(Ink.CREAM, 0.86))
	ci.draw_line(-along * far, along * far, Ink.PLATE, 11.0, true)
	ci.draw_line(-along * far, along * far, line, 4.0, true)
	var across := along.orthogonal()
	for s: float in [-1.0, 1.0]:
		ci.draw_line(along * s * 22.0 - across * 15.5, along * s * 22.0 + across * 15.5, Ink.PLATE, 9.0, true)
		ci.draw_line(along * s * 22.0 - across * 14.0, along * s * 22.0 + across * 14.0, line, 4.0, true)
	ci.draw_circle(along * at, 15.5, Ink.PLATE, true, -1.0, true)
	ci.draw_circle(along * at, 12.0, col, true, -1.0, true)
