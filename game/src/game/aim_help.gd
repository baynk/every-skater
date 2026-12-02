class_name AimHelp
extends RefCounted
## The grind help: what a person means who jumps with L held near an edge. It changes nothing but the hands of a player (session.step hands them over
## before they are kept on the tape): for the moment of the jump it gives the lean towards the edge that people do not know of; a jump that would come
## down short of it, or too far beside it, it lets go up to 0.13 s later, steering there; one that is held until it would be too late it lets go in time.
## The simulation does the rest as ever, by its own laws. (Where the jump would come down is worked out as SkaterSim._aim_arc does it, for the few edges near.)
## It never does anything without L, nothing with the stick to one side already, and it never chooses the grind: it is off the stick before the wood is down.

const DT := 1.0 / 120.0
const WIDE := 1.8                # m beside his way in which edges are looked at
const STICK := 0.35              # the stick is the player's from here
const ASKS := 0.40               # ... and asks for a grind from here (as in SkaterSim._pick_grind)
const WAIT := 16                 # ticks a jump is let go later, at most
const WAIT_ON := 30              # ... and where he rides straight at something and would jump into it
const ASK := 3                   # ticks between two questions while POP is held
const TAIL := 4                  # ticks from letting go to the last wheel
const OWN := 0.085               # m: so near he comes down on it without a lean ...
const SENT := 0.84               # ... so far legs send him that lean as they jump ...
const LATE := 0.46               # ... and so far who leans a moment later
const IN_FRONT := 0.18           # m in front of a ledge's side: closer he cannot jump
const FAR_END := 0.35            # m before the end of an edge: he comes down no later
const PLAIN_REST := 0.06         # m less than legs send him, so that what is asked for lies where he is (the simulation's MOVED: 0.117) ...
const BOARD_REST := 0.08         # ... for a boardslide ...
const SLIDE_REST := 0.10         # ... and for a slide, crooked, smith (its MOVED_END: 0.07)
const TAP_LINE := 0.20           # ... in a line
const TAP := 0.06               # s of the stick to a side that are a lean or a bit of steering, crouched; longer it asks for a grind (and does not steer any more)
const LEANS := 0.75              # m: as far as legs send who leans by himself ...
const LEANS_REST := 0.14    # ... and so far short of it is still taken
const OWN_PRESSED := 0.12        # m: what he comes down within without a lean, as he has pressed it (the simulation's UNASKED: 0.10, and what the formula is off)
const WALKS := 0.8               # m/s: who is slower than that is not seen to (the simulation sends nobody slower to an edge)
const KEEPS := 3                 # ticks before the jump in which the stick has to have asked for a grind that is kept for him until the wood is down
const ASKS_SIDE := 0.22          # s in the air for which a side alone has to be held to be more than a lean
const SPARE_ON := 0.05
const SURE_ANGLE := 0.79         # cosine of 38 degrees: what comes at it more across is taken, and not promised
const SURE_STEER := 0.82         # ... of 35, for what he has to steer to first (as he comes at it now) ...
const SURE_FAST := 0.90          # ... and of 25, faster than 5.5 m/s
const SURE_FLAT := 0.998         # up.y
const SPARE := 0.11              # m: so much to spare has what the screen says "now" for
const SOON := [13, 30]           # ticks after which somebody who presses now lets go
const LINE_T := 3.0              # s after a grind, a wallride or a flip in which he is in a line: who steers to an edge then is left alone as he is (a skilled hand)
const FLAT := 0.9                # up.y: on what is steeper (a wall, a lip) L means what it always did
const MOST_ANGLE := 0.669        # cosine of 48 degrees
const JUMPS := [1.0, 0.9, 1.07, 0.8]

# A key is on or off, a stick is not (cam's numbers of Nov 29 03:08, found with a pilot that steers by the screen: wt/cam game/tests/cam_pilot.gd): pressed, it is KEY_A of a
# stick, KEY_B after KEY_T1 s, all of it KEY_T2 s later; and it turns him by no more than KEY_DEG degrees a second until it has been down for KEY_HOLD s, KEY_DEG2 after
# another KEY_GO s.
const KEY_A := 0.60              # (no less than 0.45: what is asked of the stick elsewhere asks for 0.4)
const KEY_B := 0.80
const KEY_T1 := 0.25
const KEY_T2 := 0.40
# (75 and 88 since Dec 1; until then 110 and 140. Ryan, Dec 1 21:4x, played final10: "when I'm turning and stuff, the camera is just like whipping around at an incredible
# breakneck speed". The picture follows as late as theirs, with at most 89 degrees a second: he turns no quicker than it can be followed. A stick pushed all the way is worth as much.)
# ("Turning" in Settings: Calm is this, Quick is final10's: main.gd sets `quick`, --turn=quick|calm goes before the setting. The ten pressed runs are Quick's.)
const KEY_DEG := 75.0
const KEY_DEG2 := 88.0
const QUICK_DEG := 110.0
const QUICK_DEG2 := 140.0
static var quick := false
const KEY_HOLD := 0.6
const KEY_GO := 0.4
const KEY_LEAST := 0.45
const KEY_UP := 0.64             # up.y over which he rides on the ground, and not on a wall

var sim: SkaterSim
# a flick pressed too soon before the wheels are down (the prover's try of it, wt/prover game/tests/prove/lib/flick_try.gd)
const FLICK_LAST := 0.12         # s before the ground, in which nobody can have a flip in the air (the shortest takes 0.19 s)
const FLICK_KEPT := 30           # ticks it is kept, at most
const FLICK_GIVEN := 8           # ticks from the press on, at the soonest (while it is kept, the simulation plays it ahead: what would be a fall with it is not given)
const FLICK_AHEAD := 192         # so many ticks of it, FLICK_AHEAD / FLICK_GIVEN in each tick
var f_kept := false
var f_x := 0.0
var f_y := 0.0
var f_t := 0
var f_gave := 0
var f_was := false
var f_hands := []                # his hands at the press
var f_there: Array = []          # ... and the simulation played ahead: where it is, how far, with the flick given, and whether he has fallen
var f_i := 0
var f_played := false
var f_falls := false
var f_off := false
var _as_pressed := false
var _trick_t := 99.0             # s since he had a grind, a wallride or a flip on
var _side_t := 0.0               # s for which he has held the stick to a side, crouched with L
var _new: Array = []             # everything as it is before anything has happened
var key_dir := 0                 # the side whose key is down ...
var key_t := 0.0                 # ... and for how long
var lean := 0                    # -1, 1: the stick is held that way
var decided := false             # for this jump it is known
var waits := 0                   # ticks for which POP is still held for him
var popped := 0                  # jumps it has let go itself ...
var waited := 0                  # ... and held back
var bar := false                 # the edge it is for is a bar
var face_d := 99.0               # m to what he rides straight at ...
var face_h := 0.0                # ... and how high it is
var _asked_for := false          # the stick asks for a grind at the edge beside him
var gave := 0                    # ticks of the stick it has given
var _end := 0.05                 # m before the end of an edge, at the latest
var _held := -1.0                # as of a jump for which Space was down so long (s)
var _spare := 0.0                # ... and with so much to spare
var _steers := false             # ... and would have to steer to it
var _yes_at := -99               # when would_take() said yes last (ticks)
var _was_side := false
var _sx := 0                     # the player's stick, as a direction
var _sy := 0
var _careful := true             # with something to spare
var gone := false                # POP was let go by the help; the player still holds it
var _lock_was := false
var _flip_was := false
var _grab_was := false
var _late := false               # L came after the jump
var _own := 0                    # the side he leaned to himself as he jumped
var _ask_x := 0                  # what the stick asked for as he jumped ...
var _ask_y := 0
var _ask_t := 99                 # ... how long ago (ticks) ...
var _ask_n := 0                  # ... for how long ...
var _ask_air := 0.0              # ... and how long it was still held in the air (s)
var _near: Array = []            # the pieces of edges near his way: [a, tan, L, side, out·side (0: a bar), poly]


func _init() -> void:
	_new = save()


func setup(s: SkaterSim) -> void:
	sim = s


## One tick of a person's hands, all of it: `inp` is what he holds and becomes what the simulation gets. No session and no picture is needed: `setup(sim)` once (the
## world is the simulation's own: sim.wq, sim.edges), `reset()` at every new start, `hands(inp)` before every `sim.tick(inp, dt)`; `keyed`: he steers with keys.
## With snapshots of the simulation: save() and restore() of this beside its own.
func hands(inp: SimInput, keyed := false) -> void:
	flick(inp)
	keys(inp, keyed)
	step(inp)


const KEPT := ["key_dir", "key_t", "lean", "decided", "waits", "bar", "face_d", "face_h", "_asked_for", "_was_side", "_sx", "_sy", "_careful", "_end", "_held", "_yes_at", "gone", "gave", "popped", "waited", "_lock_was", "_flip_was", "_grab_was", "_late", "_near", "_side_t", "_trick_t", "f_kept", "f_x", "f_y", "f_t", "f_was", "f_gave", "f_hands", "f_there", "f_i", "f_played", "f_falls", "f_off", "_own", "_ask_x", "_ask_y", "_ask_t", "_ask_n", "_ask_air"]


func save() -> Array:
	return KEPT.map(func(k: String) -> Variant: return get(k).duplicate() if get(k) is Dictionary or get(k) is Array else get(k))


func restore(a: Array) -> void:
	for i in KEPT.size():
		set(KEPT[i], a[i].duplicate() if a[i] is Dictionary or a[i] is Array else a[i])


func reset() -> void:
	restore(_new)


## FLIP newly pressed in the last tenth of a second before the wheels are down, with no flip and no grab on, is kept with its stick until they are: the quick flip
## after the landing (without it nothing, or a fall). Nothing else is touched: no tick is another for who does not press it. Not under the grind help.
func flick(inp: SimInput) -> void:
	var pressed := inp.flip and not f_was
	f_was = inp.flip
	f_off = f_off and inp.flip
	if pressed and sim.state == SkaterSim.S.AIR and sim.land_known and sim.land_t <= FLICK_LAST and sim.land_n.y > 0.85 and sim.flip_id == "" and sim.grab_id == "" and not sim.flip_buf and not (inp.lock and sim.aim_poly >= 0):
		f_kept = true
		f_t = 0
		f_x = inp.x
		f_y = inp.y
		f_hands = [inp.x, inp.y, inp.bits() & ~SkaterSim.B_FLIP]
		f_there = []
		f_i = 0
		f_played = false
		f_falls = false
	if f_off:
		inp.flip = false         # (dropped: the key that is still down is no press)
		return
	if not f_kept:
		return
	_play_ahead()
	f_t += 1
	if f_falls:
		f_kept = false
		f_off = inp.flip
		inp.flip = false
		return
	if f_t <= FLICK_GIVEN:
		# (the stick is kept with it: what is played ahead is what is going to happen)
		inp.x = f_x
		inp.y = f_y
	if sim.state == SkaterSim.S.RIDE and sim.grounded:
		if f_t <= FLICK_GIVEN:
			inp.flip = false
			return
		f_kept = false
		f_gave += 1
		inp.flip = true
		inp.x = f_x
		inp.y = f_y
	elif sim.state != SkaterSim.S.AIR or f_t > FLICK_KEPT:
		f_kept = false
	else:
		inp.flip = false


## A piece of what comes of it, played by the simulation from the press on with his hands as they are (given where it will be given). As much as is worked out by the time it can be given.
func _play_ahead() -> void:
	if f_falls or f_i >= FLICK_AHEAD:
		return
	var here := sim.save()
	var said := sim.events.duplicate()
	if not f_there.is_empty():
		sim.restore(f_there)
	var q := SimInput.new()
	for k in FLICK_AHEAD / FLICK_GIVEN:
		# (his hands as they are until it can be given, and off from there on)
		q.set_bits(f_hands[2] if f_i < FLICK_GIVEN else 0)
		q.x = f_hands[0] if f_i < FLICK_GIVEN else 0.0
		q.y = f_hands[1] if f_i < FLICK_GIVEN else 0.0
		f_i += 1
		if not f_played and f_i > FLICK_GIVEN and sim.state == SkaterSim.S.RIDE and sim.grounded:
			f_played = true
			q.flip = true
			q.x = f_x
			q.y = f_y
		sim.tick(q, DT)
		if sim.state == SkaterSim.S.BAIL:
			f_falls = true
			break
	f_there = sim.save() if not f_falls and f_i < FLICK_AHEAD else []
	sim.restore(here)
	sim.events.assign(said)


## What a key is worth that has been down for `held` s, at that speed: x of a stick.
static func steer(x: float, held: float, speed: float) -> float:
	var a := lerpf(KEY_A, KEY_B, held / KEY_T1) if held < KEY_T1 else lerpf(KEY_B, 1.0, minf((held - KEY_T1) / KEY_T2, 1.0))
	a = minf(a, most(held, speed))
	return signf(x) * maxf(absf(x) * a, KEY_LEAST)


## As much of a stick, at that speed, as turns him KEY_DEG degrees a second, KEY_DEG2 when it has been held (QUICK_DEG and QUICK_DEG2 with Quick).
static func most(held: float, speed: float) -> float:
	var rate := minf(165.0, rad_to_deg(SkaterSim.GRIP / maxf(speed, 0.1)))
	return lerpf(minf((QUICK_DEG if quick else KEY_DEG) / rate, 1.0), minf((QUICK_DEG2 if quick else KEY_DEG2) / rate, 1.0), clampf((held - KEY_HOLD) / KEY_GO, 0.0, 1.0))


## The same for this tick's hands: only for who rolls on his wheels on the ground (in the air, on an edge, on two wheels, on a wall, crouched for a
## jump, at a lip and turning on the spot a key is the whole stick, as ever; held through a landing it begins anew).
func keys(inp: SimInput, keyed: bool) -> void:
	var s := int(signf(inp.x)) if absf(inp.x) > STICK else 0
	if s == 0 or s != key_dir or not rolls(inp):
		key_t = 0.0
	else:
		key_t += DT
	key_dir = s
	if s != 0 and keyed and rolls(inp):
		inp.x = steer(inp.x, key_t, sim.vel.length())
	elif not quick and not keyed and inp.x != 0.0 and rolls(inp):
		# (a stick: with Quick it is what it is; as finely as it is pushed, and all of it turns him as a key that is held does)
		inp.x *= most(key_t, sim.vel.length())


func rolls(inp: SimInput) -> bool:
	return sim.state == SkaterSim.S.RIDE and sim.manual == 0 and sim.man_want == 0 and sim.slide_dir == 0 and not sim.stands and sim.drop_t < 0.0 and sim.up.y > KEY_UP and not sim.loading and not inp.pop and sim.pop_wait < 0.0 and not (inp.lock and sim.up.y < 0.9)


## The hands of this tick, before the simulation gets them.
func step(inp: SimInput) -> void:
	_trick_t = 0.0 if sim.state == SkaterSim.S.GRIND or sim.state == SkaterSim.S.WALL or sim.flip_id != "" else _trick_t + DT
	var pressed := inp.lock and not _lock_was
	_lock_was = inp.lock
	# (which flip and which grab is told by the stick in the tick in which it is asked for: that tick's stick is his)
	var trick := inp.flip and not _flip_was or inp.grab and not _grab_was
	_flip_was = inp.flip
	_grab_was = inp.grab
	gone = gone and inp.pop
	if gone:
		inp.pop = false
	_keep_asking(inp, trick)
	# (what he asks for at the edge)
	_sx = 0 if absf(inp.x) <= ASKS else int(signf(inp.x))
	_sy = 0 if absf(inp.y) <= ASKS else int(signf(inp.y))
	if not inp.lock:
		lean = 0
		decided = false
		waits = 0
		return
	if sim.state == SkaterSim.S.RIDE and sim.up.y > FLAT:
		_on_the_ground(inp)
	elif sim.state == SkaterSim.S.AIR and sim.takeoff_kind == "pop":
		_in_the_air(inp, pressed)
	else:
		lean = 0
		waits = 0
		decided = false
	if lean != 0 and not trick and not _says_no(inp, lean):
		_give(inp)


## The direction that asks for a grind (a side, back, a side and back; W is his push, with a side too), held as he jumps and let go before the wood is down: it is held for him, with L, while there is an
## edge he comes down to. Another direction in the air is his own, and this one forgotten.
func _keep_asking(inp: SimInput, trick: bool) -> void:
	var x := 0 if absf(inp.x) <= ASKS else int(signf(inp.x))
	var y := 0 if absf(inp.y) <= ASKS else int(signf(inp.y))
	match sim.state:
		SkaterSim.S.RIDE:
			_ask_t = mini(_ask_t + 1, 99)
			if not (sim.loading or sim.pop_wait >= 0.0 or inp.pop) or y > 0 or x == 0 and y == 0:
				_ask_n = 0
			else:
				_ask_n = _ask_n + 1 if x == _ask_x and y == _ask_y else 1
				_ask_x = x
				_ask_y = y
				_ask_air = 0.0
				# (a side alone is a lean, or a bit of steering, until it has been held for longer than that)
				# (in a line he is left alone)
				if not in_line() and (y != 0 or _ask_n * DT > TAP):
					_ask_t = 0
			if x == 0 and y == 0 and _ask_y == 0 and _ask_t > 3:
				_ask_t = 99
		SkaterSim.S.AIR:
			if _ask_t > KEEPS or sim.takeoff_kind != "pop":
				_ask_t = 99
			elif x != 0 or y != 0 or trick:
				if x != _ask_x or y != _ask_y: _ask_t = 99
				_ask_air = sim.air_t
			elif _ask_y == 0 and _ask_air < ASKS_SIDE:
				# (a side alone, let go as he rises: that was the lean)
				_ask_t = 99
			elif inp.lock and (sim.aim_poly >= 0 or lean != 0):
				inp.x = _ask_x
				inp.y = _ask_y
		_:
			_ask_t = 99


## Is he in a line: a second jump after something?
func in_line() -> bool:
	return _trick_t < LINE_T


## The stick to one side and nothing else: away from the edge it says that he does not mean it. (With forward or back it asks for a grind.)
func _says_no(inp: SimInput, side: int) -> bool:
	return absf(inp.x) > STICK and absf(inp.y) <= ASKS and int(signf(inp.x)) != side


## The lean: towards it, and forward or back so that the wood comes down where it lies in the grind that his stick asks for (SkaterSim.LIES: the simulation sends
## him to where the stick of that moment would have it). Afterwards the stick is his again, and that is what is asked for at the edge.
func _give(inp: SimInput) -> void:
	gave += 1
	var ax := 0 if absf(inp.x) <= ASKS else (1 if int(signf(inp.x)) == lean else -1)
	var ay := 0 if absf(inp.y) <= ASKS else int(signf(inp.y))
	inp.x = lean
	inp.y = 0.0
	if ax > 0 and ay != 0:
		inp.y = float(ay)                        # (noseslide, smith: his own)
	elif ax < 0 and ay < 0:
		inp.y = 1.0                              # (tailslide: as far out as a noseslide)
	elif ax < 0 and ay > 0 and not bar:
		inp.y = -1.0                             # (crooked: where a smith lies)


func _on_the_ground(inp: SimInput) -> void:
	if waits == 0 and sim.pop_wait < 0.0 and not (sim.loading and not inp.pop):
		_careful = true
	if waits > 0:
		# held back, steering to it: until it would come down on it
		waits -= 1
		var there := _clears(0) if lean == 0 else not _from_there(lean, 0).is_empty()
		if waits == 0 or there or _says_no(inp, lean):
			waits = 0
			decided = true
			gone = inp.pop           # (he still holds it: that counts again when it has been up)
			inp.pop = false
		else:
			inp.pop = true
		return
	if sim.pop_wait >= 0.0 or sim.loading and not inp.pop:
		if not decided:
			decided = true
			_end = 0.05
			_jumps(inp)
		return
	decided = false
	lean = 0
	if not (sim.loading and inp.pop):
		return
	# crouched, with L: near an edge the stick to one side and forward or back asks for a grind and does not steer; towards it and nothing else, where a jump
	# would go to it, asks for a boardslide
	# (towards it for a moment it is a lean, or a bit of steering: that stays his)
	_side_t = _side_t + DT if absf(inp.x) > STICK else 0.0
	if _side_t > 0.0:
		if sim.ticks % ASK == 0 or not _was_side:
			var on := _beside() if _look_round() else 0
			var b := would_take() if _sy == 0 and on == _sx else {}
			_asked_for = on != 0 and (on != _sx and _sy != 0 or on == _sx and _side_t > (TAP_LINE if in_line() else TAP) and (_sy != 0 or not b.is_empty()))
		_was_side = true
		if _asked_for:
			inp.x = 0.0
	else:
		_asked_for = false
		_was_side = false
	_end = FAR_END
	if sim.load_t > 0.2 and sim.ticks % ASK == 0:
		# held until it is nearly too late: let go while it still comes down on it
		var b := _from_here(0.0, SENT) if _look_round() else {}
		if not b.is_empty():
			var later := _from_there(0, ASK + 1).is_empty() and _from_there(0, 2 * ASK + 2).is_empty() and _from_there(0, 4 * ASK).is_empty()
			if later and not _says_no(inp, b.lean):
				_let_go(inp, b)
		elif _steers_later(inp):
			pass
		elif _face() and _clears(0) and not _clears(ASK + 1):
			_let_go(inp, {"lean": 0, "bar": false})


func _let_go(inp: SimInput, b: Dictionary) -> void:
	gone = true
	decided = true
	_late = false
	popped += 1
	lean = b.lean
	bar = b.bar
	inp.pop = false


## Too far beside it for a jump from here, but not if he steers to it for a while: the last moment to begin with that?
func _steers_later(inp: SimInput) -> bool:
	if _near.is_empty():
		return false
	for s: int in _sides():
		if s == 0 or _says_no(inp, s):
			continue
		var b := _from_there(s, WAIT)
		if not b.is_empty() and _from_there(s, WAIT, 8).is_empty() and _from_there(s, WAIT, 16).is_empty() and _from_there(s, WAIT, 26).is_empty():
			lean = s
			bar = b.bar
			waits = WAIT + 2
			waited += 1
			return true
	return false


## POP has been let go.
func _jumps(inp: SimInput) -> void:
	lean = 0
	_late = false
	_own = 0
	if _look_round():
		# (a jump that is taken as he has pressed it is his: no lean, nothing held back)
		_as_pressed = true
		var his := _from_here(sim.pop_wait if sim.pop_wait >= 0.0 else 0.0, SENT)
		_as_pressed = false
		if not his.is_empty() and his.lean == 0:
			_own = int(signf(inp.x)) if absf(inp.x) > STICK and not in_line() else 0
			return
		# (first so that he gets there with something to spare, and what he asks for lies where he is; if there is no such way, as far as it goes)
		for careful: bool in [true, false]:
			_careful = careful
			var b := _from_here(sim.pop_wait if sim.pop_wait >= 0.0 else 0.0, SENT)
			if not b.is_empty():
				lean = b.lean
				bar = b.bar
				return
			if sim.pop_wait < 0.0:
				# (none to be had from here: from a little further, steering there?)
				for k: int in [4, 8, 12, WAIT]:
					for s: int in _sides():
						b = _from_there(s, k)
						# (who steers to it himself is not held back)
						if not b.is_empty() and not (in_line() and absf(inp.x) > STICK and (s == 0 or int(signf(inp.x)) == s)) and (s == 0 or not _says_no(inp, s)):
							lean = s if s != 0 else b.lean
							bar = b.bar
							_hold(inp, k + 2)
							return
		_careful = true
	if sim.pop_wait < 0.0 and _face() and not _clears(0):
		# straight at it: a moment later it gets him on top
		for k in range(2, WAIT_ON + 1, 2):
			if _clears(k):
				_hold(inp, k + 1)
				return


func _hold(inp: SimInput, k: int) -> void:
	waits = k
	waited += 1
	inp.pop = true


func _in_the_air(inp: SimInput, pressed: bool) -> void:
	waits = 0
	if sim.aim_poly >= 0:
		lean = 0
	elif (pressed or sim.air_t < 0.03) and sim.vel.y > 0.0 and not decided:
		decided = true
		_late = true
		lean = 0
		_as_pressed = true
		var his := _best(sim.pos, Vector3(sim.vel.x, 0, sim.vel.z), LATE, true) if _look_round() else {"lean": 0}
		_as_pressed = false
		if his.is_empty() or his.lean != 0:
			var b := _best(sim.pos, Vector3(sim.vel.x, 0, sim.vel.z), LATE, true)
			if not b.is_empty():
				lean = b.lean
				bar = b.bar
	elif lean != 0 and sim.air_t > (0.45 if _late else 0.16):
		lean = 0
	elif _own != 0:
		# (he leaned to it himself as he jumped, and lets go before that has sent him there: it is held for him as long as it takes)
		if sim.air_t > 0.10 or absf(inp.x) > STICK and int(signf(inp.x)) != _own:
			_own = 0
		elif absf(inp.x) <= STICK:
			# (where that has sent him is told by his way now: there already, he needs nothing)
			_as_pressed = true
			var his := _best(sim.pos, Vector3(sim.vel.x, 0, sim.vel.z), LATE, true) if _look_round() else {"lean": 0}
			_as_pressed = false
			lean = _own if not his.is_empty() and his.lean == _own else 0
			_own = 0


## Is there something straight ahead that he could jump on to? `face_d`: how far it is, `face_h`: how high.
func _face() -> bool:
	var h := Vector3(sim.vel.x, 0, sim.vel.z)
	var sp := h.length()
	if sp < 2.0 or sim.up.y < 0.97:
		return false
	var d := h / sp
	var far := sp * 0.75 + 0.4
	face_d = 99.0
	for y: float in [0.10, 0.27, 0.45]:
		var low := sim.pos + Vector3.UP * y
		if sim.wq.ray(low, low + d * far) and absf(sim.wq.hit_n.y) < 0.4 and sim.wq.hit_n.dot(d) < -0.6:
			face_d = minf(face_d, (sim.wq.hit_pos - low).dot(d))
	if face_d > 90.0:
		return false
	var p := sim.pos + d * (face_d + 0.06)
	if not sim.wq.ray(Vector3(p.x, sim.pos.y + 1.1, p.z), Vector3(p.x, sim.pos.y + 0.12, p.z)) or sim.wq.hit_n.y < 0.85:
		return false
	face_h = sim.wq.hit_pos.y - sim.pos.y
	return face_h > 0.12 and face_h < 0.80


## Let go in k ticks: is he over its edge with both trucks?
func _clears(k: int) -> bool:
	var sp := Vector2(sim.vel.x, sim.vel.z).length()
	var v := lerpf(SkaterSim.POP_V_MIN, SkaterSim.POP_V_MAX, sim._load_power(sim.load_t + k * DT))
	var left := face_d - sp * ((k + TAIL) * DT)
	var t0 := (left - 0.33) / sp
	var up_t := SkaterSim.jump_up(v, face_h + 0.03)
	if up_t < 0.0 or t0 < up_t:
		return false
	return (left + SkaterSim.AXLE + 0.12) / sp < SkaterSim.jump_down(v, face_h + 0.01)


## For the screen: the edge that a jump with L held would go to from here (now, or let go a moment later with the help's steering): {poly, side (1: on his
## right, -1), t (s in the air)}, {} if there is none. It costs up to a millisecond: not oftener than it is looked at.
func would_take() -> Dictionary:
	# (on a bank, or where the ground begins to rise, it is taken, and not promised)
	if sim.state != SkaterSim.S.RIDE or sim.up.y < SURE_FLAT or not _look_round():
		return {}
	_end = FAR_END
	var was := _careful
	_careful = true
	# (what it has just said it says on with less to spare: it does not blink)
	_spare = SPARE if sim.ticks - _yes_at > 16 or sim.ticks < _yes_at else SPARE_ON
	# (nobody lets go in the tick in which he presses: after an eighth of a second it has to take him there, and after a fifth still, or the help lets go for him)
	var b := _soon(SOON[0])
	if not b.is_empty() and _soon(SOON[1]).is_empty():
		b = {}
	_careful = was
	_spare = 0.0
	_held = -1.0
	if b.is_empty():
		return {}
	_yes_at = sim.ticks
	return {"poly": b.poly, "side": b.side, "t": b.t, "h": b.h, "steered": b.get("steered", false)}


## ... if Space is let go so many ticks from now (and held back by the help a little longer, steering, if need be).
func _soon(h: int) -> Dictionary:
	_held = h * DT
	var b := _from_there(0, h)
	for s: int in _sides():
		if b.is_empty() and s != 0:
			_steers = true
			b = _from_there(s, WAIT, h)
			_steers = false
			if not b.is_empty():
				b["steered"] = true
	return b


## The edges near his way that he could come along. False: there are none.
func _look_round() -> bool:
	_near = []
	var h := Vector3(sim.vel.x, 0, sim.vel.z)
	var sp := h.length()
	if sp < WALKS:
		return false
	var d := h / sp
	var r := d.cross(Vector3.UP)
	var far := sim.pos + d * (sp * 0.95 + 0.6)
	var seen := sim.edges.in_box(sim.pos.min(far) - Vector3(WIDE, 1.3, WIDE), sim.pos.max(far) + Vector3(WIDE, 1.3, WIDE))
	for id in seen:
		var a := sim.edges.seg_a[id]
		var ab := sim.edges.seg_b[id] - a
		var l := ab.length()
		var ht := Vector3(ab.x, 0, ab.z)
		if ht.length() < 0.2 or absf(ht.normalized().dot(d)) < 0.55 or l < 1e-4:
			continue
		# (a piece of it lies in the strip he could reach)
		var x0 := (a - sim.pos).dot(r)
		var x1 := (a + ab - sim.pos).dot(r)
		var z0 := (a - sim.pos).dot(d)
		var z1 := (a + ab - sim.pos).dot(d)
		if minf(x0, x1) > WIDE + 1.2 or maxf(x0, x1) < -WIDE - 1.2 or maxf(z0, z1) < 0.2:
			continue
		var P := sim.edges.polys[sim.edges.seg_poly[id]]
		if P.kind == "coping":
			continue
		var tan := ab / l
		var side := tan.cross(Vector3.UP).normalized()
		var out := P.out_at(P.cum[sim.edges.seg_index[id]] + 0.5 * l)
		_near.append([a, tan, l, side, 0.0 if out == Vector3.ZERO else signf(out.dot(side)), P, sim.edges.seg_index[id]])
	return not _near.is_empty()


## The sides of his way on which there are edges (0: straight on, too, for a jump that is only too early).
func _sides() -> Array:
	var h := Vector3(sim.vel.x, 0, sim.vel.z).normalized()
	var r := h.cross(Vector3.UP)
	var on := {}
	for e in _near:
		var a: Vector3 = e[0]
		var b: Vector3 = a + e[1] * float(e[2])
		for k in 4:
			var q := Geometry3D.get_closest_point_to_segment(sim.pos + h * (1.0 + 2.2 * k), a, b)
			if (q - sim.pos).dot(h) > -0.5 and (q - sim.pos).dot(h) < 8.0 and absf((q - sim.pos).dot(r)) < 2.0:
				on[1 if (q - sim.pos).dot(r) > 0.0 else -1] = true
	var out := on.keys()
	out.append(0)
	return out


## Does he pass one of them within a board's length or two? On which side (1: his right, -1), 0: no.
func _beside() -> int:
	var h := Vector3(sim.vel.x, 0, sim.vel.z)
	var a := sim.pos
	var b := a + h * 1.0
	for e in _near:
		var p: Vector3 = e[0]
		var q: Vector3 = p + e[1] * float(e[2])
		if p.y > a.y + 1.1 or p.y < a.y - 0.4:
			continue
		var c := Geometry3D.get_closest_points_between_segments(Vector3(a.x, 0, a.z), Vector3(b.x, 0, b.z), Vector3(p.x, 0, p.z), Vector3(q.x, 0, q.z))
		if (c[0] as Vector3).distance_to(c[1]) < 1.5:
			# (on which side it is of where he is now: his way may cross it)
			var n := Geometry3D.get_closest_point_to_segment(a + h * 0.2, p, q)
			return 1 if (n - a).dot(h.cross(Vector3.UP)) > 0.0 else -1
	return 0


## If POP is let go now (it leaves after `wait` s).
func _from_here(wait: float, most: float) -> Dictionary:
	var h := Vector3(sim.vel.x, 0, sim.vel.z)
	return _best(sim.pos + h * (wait + TAIL * DT), h, most, false)


## If it is let go in k ticks, steering to `s` until then (after `straight` ticks straight on).
func _from_there(s: int, k: int, straight := 0) -> Dictionary:
	var h := Vector3(sim.vel.x, 0, sim.vel.z)
	var p := sim.pos + h * (straight * DT)
	var rate := minf(deg_to_rad(165.0), SkaterSim.GRIP / maxf(h.length(), 0.1))
	var st := absf(sim.steer) if signf(sim.steer) == s else 0.0
	for i in k + TAIL:
		if s != 0:
			st = minf(1.0, st + 7.5 * DT)
			h = h.rotated(Vector3.UP, -s * st * rate * DT)
		p += h * DT
	return _best(p, h, SENT, false)


## The edge a jump from p goes to: {lean, off, poly} or nothing. `up`: he is in the air already.
func _best(p: Vector3, h: Vector3, most: float, up: bool) -> Dictionary:
	var sp := h.length()
	if sp < WALKS:
		return {}
	var d := h / sp
	var d0 := Vector3(sim.vel.x, 0, sim.vel.z).normalized() if _steers else d
	var best := {}
	var cost := 9.0
	var v0 := sim.pop_v if up else lerpf(SkaterSim.POP_V_MIN, SkaterSim.POP_V_MAX, sim._load_power(sim.load_t if _held < 0.0 else _held))
	# (of a tap of Space the simulation makes, with L, as much of a jump as the edge needs)
	var jumps: Array = JUMPS if up or v0 > 3.7 else JUMPS + [3.4 / v0, 3.9 / v0, SkaterSim.POP_V_MAX / v0]
	for e in _near:
		var a: Vector3 = e[0]
		var tan: Vector3 = e[1]
		var side: Vector3 = e[3]
		var c0 := absf(d.dot(Vector3(tan.x, 0, tan.z).normalized()))
		if c0 < (MOST_ANGLE if _spare == 0.0 else SURE_ANGLE) or _steers and absf(d0.dot(Vector3(tan.x, 0, tan.z).normalized())) < (SURE_STEER if sp < 5.5 else SURE_FAST):
			continue
		# (nor down to a bar)
		if _spare > 0.0 and e[4] == 0.0 and a.y + tan.y * 0.5 * float(e[2]) < p.y - 0.20:
			continue
		# (nor along one that climbs or falls, or a bar, who is slow)
		if _spare > 0.0 and (absf(tan.y) > 0.2 or e[4] == 0.0) and sp < 3.2:
			continue
		# (nowhere near it in the next three quarters of a second: not looked at any closer)
		var o0 := (a - p).dot(side)
		var ov := h.dot(side)
		if minf(absf(o0 - ov * 0.2), absf(o0 - ov * 0.75)) > 1.15 and (o0 - ov * 0.2) * (o0 - ov * 0.75) > 0.0:
			continue
		# (nobody jumps from inside of what it belongs to: that is too late)
		if not up and a.y - p.y > 0.12 and absf(tan.y) < 0.1 and (-o0 * float(e[4]) < IN_FRONT if e[4] != 0.0 else absf(o0) < 0.06):
			continue
		var along := (p - a).dot(tan)
		var gets := along + h.dot(tan) * 0.8
		if minf(along, gets) > float(e[2]) + 0.3 or maxf(along, gets) < -0.3:
			continue
		var was_t := -1.0
		for q: float in jumps:
			var v := clampf(v0 * q, SkaterSim.FIT_MIN, SkaterSim.POP_V_MAX)
			# (an edge that climbs or falls: its height where he is over it)
			var y := a.y + tan.y * clampf((p + h * 0.4 - a).dot(tan), 0.0, float(e[2]))
			var t := 0.0
			var f := 0.0
			for twice in (2 if absf(tan.y) > 0.03 else 1):
				t = SkaterSim.jump_down(v, y - p.y - 0.01 + _spare) if not up else _down(y)
				if t < 0.08:
					break
				f = (p + h * t - a).dot(Vector3(tan.x, 0, tan.z)) / maxf(1.0 - tan.y * tan.y, 0.1)
				y = a.y + tan.y * f
			if t < 0.08 or absf(t - was_t) < 0.005:
				continue
			was_t = t
			var lo := (0.08 if h.dot(tan) > 0.0 else _end) + 2.0 * _spare
			var hi := float(e[2]) - (_end if h.dot(tan) > 0.0 else 0.08) - 2.0 * _spare
			# (the simulation makes do with a jump as it is that comes down no further than 4 % of its length beyond an end of it, and misses it)
			if q == 1.0 and (f < 0.0 and f > -0.04 * float(e[2]) or f > float(e[2]) and f < 1.04 * float(e[2])) and not _goes_on(e, f < 0.0):
				break
			if f < lo or f > hi:
				if not _goes_on(e, f < lo):
					continue
				if f < -0.05 or f > float(e[2]) + 0.05:
					continue
			var c := a + tan * f
			var off := (c - p - h * t).dot(side)
			var here := (a - p).dot(side)
			var rt := side.dot(d.cross(Vector3.UP))
			var to := signf((here if absf(here) > 0.06 else off) * rt)
			var ax := _sx * int(to)
			var lie := off + _lies_in(ax, _sy, e[4] == 0.0) * (float(e[4]) if e[4] != 0.0 else -signf(off))
			var w := absf(lie)
			var l := 0
			# (who leans to it himself, with the stick or the carve he is in, and gets there, needs nothing)
			if _as_pressed and not up and (ax > 0 or _sx == 0 and absf(sim.steer) > STICK and signf(sim.steer) == to) and w <= minf(LEANS, t - 0.08) + LEANS_REST:
				pass
			elif w > (OWN_PRESSED if _as_pressed else OWN) or ax != 0:
				# (with the stick to a side it is the lean that keeps it from drifting him off the edge; what is left of the way at the end is too much for a board that has
				# to lie over it, and for a slide on its nose or tail, which turns about there)
				if w > minf(most, t * 0.95 + 0.05) - (0.0 if not _careful else PLAIN_REST if ax == 0 else BOARD_REST if _sy == 0 else SLIDE_REST) - _spare or absf(rt) < 0.2:
					continue
				l = int(to)
			var k := w * 1.2 + (1.0 - c0) * 0.8 + t * 0.15 + absf(q - 1.0) * 0.3
			if k < cost and (c.y > p.y - 0.25 or _open(c, p.y)):
				cost = k
				best = {"lean": l, "off": w, "poly": e[5].id, "t": t, "bar": e[4] == 0.0, "side": int(to), "h": y - p.y}
			break
	return best


## Is there nothing over an edge lower down but air (no floor that he is on)?
func _open(c: Vector3, y: float) -> bool:
	return not sim.wq.ray(Vector3(c.x, y + 0.30, c.z), c + Vector3.UP * 0.15)


## Where the middle of the board lies for what the stick asks for (+: in front of the edge; SkaterSim.LIES, _pick_grind): ax 1 towards it, -1 away.
static func _lies_in(ax: int, ay: int, of_bar: bool) -> float:
	var l: Dictionary = SkaterSim.LIES_BAR if of_bar else SkaterSim.LIES
	if ax == 0:
		return l["5050"]
	if ay > 0:
		return l["noseslide"] if ax > 0 else l["crook"]
	if ay < 0:
		return (l["feeble"] if of_bar else l["smith"]) if ax > 0 else l["tailslide"]
	return l["board"]


## Seconds until who is in the air comes down to that height.
func _down(y: float) -> float:
	var lt := maxf(sim.legs_t, 0.0)
	var j := SkaterSim.legs_vel(lt, sim.legs_T, sim.legs_A) if sim.legs_t >= 0.0 else 0.0
	var u := sim.legs_up(lt, sim.legs_T, sim.legs_A) if sim.legs_t >= 0.0 else 0.0
	var vb := sim.vel.y - j + SkaterSim.G * lt
	var y0 := sim.pos.y - (vb * lt - 0.5 * SkaterSim.G * lt * lt + u)
	var t := SkaterSim.arc_down(vb, sim.legs_T if sim.legs_t >= 0.0 else 0.0, sim.legs_A if sim.legs_t >= 0.0 else 0.0, y - y0)
	return t - lt


## Does the edge go on past the end of this piece?
func _goes_on(e: Array, at_start: bool) -> bool:
	var P: EdgeSet.Poly = e[5]
	var i: int = e[6]
	var n := P.pts.size() - 1
	var k := i - 1 if at_start else i + 1
	if k < 0 or k >= n:
		if not P.closed:
			return false
		k = posmod(k, n)
	# (round a corner it does not)
	var d := (P.pts[k + 1] - P.pts[k]).normalized()
	return d.dot(e[1]) > 0.90
