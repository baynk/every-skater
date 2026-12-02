extends RefCounted
## A person's hands, between what is wanted and what the buttons say. The stick takes 70 ms from the middle to the rim; what
## is pressed is pressed for 75 ms at least and not again for as long; no more than five presses in any second (PUSH is held
## by a finger that does nothing else and is counted like the rest); a flick or a grab waits for the stick that belongs to it.
## Whatever is decided takes LEAD ticks to come about, so that hands that are not quite on time (`jit`) can be early as well as
## late: moves.gd decides that much earlier.
## With `keys` the stick is four keys: each is down or not, for KEY_TAP ticks at least, and what lies between is made of taps (what they are worth over a while is what was
## wanted, as a person does who steers with keys); a flick, a grab or a lean has its keys at once.

const TAP := 9                    # ticks: the shortest press
const REST := 9                   # ... and the shortest time between two of one button
const PER_S := 5                  # presses in any second
const SLEW := 1.0 / (0.070 * 120.0)
const LEAD := 4                   # ticks from the decision to the press
const WAIT := 16                  # so long a press waits for its stick, at most
const KEEP := 6                   # ticks the stick stays after the press
const THERE := 0.62               # of what is meant: then the stick is there
const LATE := 30                  # ticks behind what was meant: not any more
const N := 7
const KEY_TAP := 8                # ticks a key of a direction is down, at least ...
const KEY_REST := 6               # ... and up before it goes down again
const KEY_PER_S := 7              # such presses in any second, of each pair of keys
const KEY_STEER := 7              # ... and of both pairs together, for steering and balancing (one that belongs to a flick, a grab or a lean is pressed all the same)
const KEY_SPARE := 9              # from so many of all keys in a second on no key is pressed that only steers ...
const KEY_ALL := 12               # ... and from so many on none at all: what is wanted waits
const KEY_OWE := 3.5              # ticks of a whole stick that are owed before a key is pressed for them
const KEY_MOST := 10.0            # more than that is forgotten
const KEY_WHOLE := 0.85           # from here on it is the whole stick: the key stays down
const FLIP := 1
const GRAB := 2

var jit := 0                      # ticks a press or a release may be off, either way
var beat := 1                     # ticks in which what they do is seen together: 2 as in a game at 60 pictures a second (a pad is read once a picture)
var rng := RandomNumberGenerator.new()

var t := 0
var x := 0.0
var y := 0.0
var down := 0                     # bits that are down
var asked := 0                    # bits as they were wanted last
var since: PackedInt32Array       # ticks since each of them changed
var todo: Array = []              # [button, down (bool), due, asked at, x, y (of the stick that belongs to it) or INF]
var pressed: PackedInt32Array     # when the last presses were
var hold_x := INF                 # the stick is kept here ...
var hold_y := INF
var hold_to := -1                 # ... until then
var shown := [0.0, 0.0, 0]        # what is seen of them
var keys := false                 # keys, not a stick
var worth := 1.0                  # what part of a stick the key to the side is worth just now (the game's: aim_help.gd, steer)
var k_owe := [0.0, 0.0]
var k_since := [999, 999]
var k_at := [PackedInt32Array(), PackedInt32Array()]


func _init() -> void:
	since.resize(N)
	since.fill(999)


func seed_(s: int) -> void:
	rng.seed = s


func reset() -> void:
	t = 0
	x = 0.0
	y = 0.0
	down = 0
	asked = 0
	since.fill(999)
	todo = []
	pressed = PackedInt32Array()
	hold_x = INF
	hold_y = INF
	hold_to = -1
	shown = [0.0, 0.0, 0]
	worth = 1.0
	k_owe = [0.0, 0.0]
	k_since = [999, 999]
	k_at = [PackedInt32Array(), PackedInt32Array()]


func save() -> Array:
	return [t, x, y, down, asked, since.duplicate(), todo.duplicate(true), pressed.duplicate(), hold_x, hold_y, hold_to, rng.state, shown, worth, k_owe.duplicate(), k_since.duplicate(), [k_at[0].duplicate(), k_at[1].duplicate()]]


func restore(s: Array) -> void:
	t = s[0]
	x = s[1]
	y = s[2]
	down = s[3]
	asked = s[4]
	since = s[5].duplicate()
	todo = s[6].duplicate(true)
	pressed = s[7].duplicate()
	hold_x = s[8]
	hold_y = s[9]
	hold_to = s[10]
	rng.state = s[11]
	shown = s[12] if s.size() > 12 else [x, y, down]
	if s.size() > 13:
		worth = s[13]
		k_owe = s[14].duplicate()
		k_since = s[15].duplicate()
		k_at = [s[16][0].duplicate(), s[16][1].duplicate()]


## The stick is held there from now on, for so many ticks, whatever the steering wants.
func keep(to_x: float, to_y: float, ticks: int) -> void:
	hold_x = to_x
	hold_y = to_y
	hold_to = t + ticks


## Is something decided that has not come about yet?
func busy() -> bool:
	return not todo.is_empty()


func tick(want: SimInput, out: SimInput) -> void:
	t += 1
	var w := want.bits()
	var edge := w ^ asked
	if edge != 0:
		for b in N:
			if edge & (1 << b):
				var on := w & (1 << b) != 0
				var due := t + LEAD + (rng.randi_range(-jit, jit) if jit > 0 else 0)
				var gx := INF
				var gy := INF
				if on and (b == FLIP or b == GRAB):
					gx = want.x
					gy = want.y
				todo.append([b, on, due, t, gx, gy])
		asked = w
	# the stick: of what is about to be flicked, or where it is kept, or where it steers
	var tx := want.x
	var ty := want.y
	var meant := t <= hold_to
	if meant:
		tx = hold_x
		ty = hold_y
	for q: Array in todo:
		if q[4] != INF:
			tx = q[4]
			ty = q[5]
			meant = true
			break
	if keys:
		x = _key(0, x, clampf(tx, -1.0, 1.0), worth, meant)
		y = _key(1, y, clampf(ty, -1.0, 1.0), 1.0, meant)
	else:
		x = move_toward(x, clampf(tx, -1.0, 1.0), SLEW)
		y = move_toward(y, clampf(ty, -1.0, 1.0), SLEW)
	for b in N:
		since[b] += 1
	# what is due, each button's own in order
	var done := 0
	var i := 0
	while i < todo.size():
		var q: Array = todo[i]
		var bit := 1 << int(q[0])
		if q[1] and t - int(q[2]) > LATE:
			# (fingers that are behind by this much let it be)
			todo.remove_at(i)
			for j in range(i, todo.size()):
				if todo[j][0] == q[0]:
					todo.remove_at(j)
					break
			continue
		if done & bit or t < int(q[2]) or not _can(q):
			done |= bit
			i += 1
			continue
		if q[1]:
			down |= bit
			pressed.append(t)
			if q[4] != INF:
				keep(q[4], q[5], KEEP)
		else:
			down &= ~bit
		since[int(q[0])] = 0
		todo.remove_at(i)
		done |= bit
	while not pressed.is_empty() and t - pressed[0] >= 120:
		pressed.remove_at(0)
	if beat <= 1 or (t - 1) % beat == 0:
		shown = [x, y, down]
	out.x = shown[0]
	out.y = shown[1]
	out.set_bits(shown[2])


## The two keys of one axis: which of them is down now (-1, 0, 1), for what is wanted of a stick. `meant`: it belongs to a flick, a grab or a lean and is not steering.
func _key(i: int, is_: float, want: float, w: float, meant: bool) -> float:
	k_since[i] += 1
	var to := 0.0
	if meant:
		k_owe[i] = 0.0
		to = signf(want) if absf(want) >= 0.3 else 0.0
	else:
		var owe := clampf(k_owe[i] + want - is_ * w, -KEY_MOST, KEY_MOST)
		if absf(want) < 0.05:
			owe *= 0.9
		k_owe[i] = owe
		if absf(want) >= KEY_WHOLE:
			to = signf(want)
		elif is_ != 0.0:
			to = is_ if owe * is_ > 0.0 else 0.0
		elif absf(owe) >= KEY_OWE:
			to = signf(owe)
	if to == is_:
		return is_
	if k_since[i] < (KEY_TAP if is_ != 0.0 else (0 if meant and k_since[i] >= 4 else KEY_REST)):
		return is_
	if to != 0.0:
		var at: PackedInt32Array = k_at[i]
		while not at.is_empty() and t - at[0] >= 120:
			at.remove_at(0)
		var dirs := at.size() + _lately(k_at[1 - i])
		var all := dirs + _lately(pressed)
		if at.size() >= KEY_PER_S or all >= KEY_ALL or not meant and (dirs >= KEY_STEER or all >= KEY_SPARE):
			k_at[i] = at
			to = 0.0
			if to == is_:
				return is_
		else:
			at.append(t)
			k_at[i] = at
	k_since[i] = 0
	return to


## How many of these presses are within the last second.
func _lately(at: PackedInt32Array) -> int:
	var n := 0
	for k: int in at:
		n += int(t - k < 120)
	return n


func _can(q: Array) -> bool:
	var b := int(q[0])
	if not q[1]:
		return since[b] >= TAP
	if since[b] < REST:
		return false
	if pressed.size() >= PER_S and t - pressed[pressed.size() - PER_S] < 120:
		return false
	if keys and _lately(k_at[0]) + _lately(k_at[1]) + _lately(pressed) >= KEY_ALL:
		return false
	if q[4] != INF and t - int(q[3]) < WAIT:
		if not (_there(x, q[4]) and _there(y, q[5])):
			return false
	return true


static func _there(is_: float, meant: float) -> bool:
	if absf(meant) < 0.3:
		return absf(is_) < 0.30
	return is_ * signf(meant) >= absf(meant) * THERE


## Can it be pressed in a game that reads a pad every `b` ticks?
static func on_the_beat(tape: PackedByteArray, b: int) -> bool:
	for k in tape.size() / 3:
		if k % b != 0:
			for c in 3:
				if tape[k * 3 + c] != tape[(k - 1) * 3 + c]:
					return false
	return true


## What a tape asks of hands: presses shorter than 50 ms, rests shorter than 50 ms, most presses in a second, and how often
## the stick went further in a tick than a thumb moves it.
static func limits(tape: PackedByteArray) -> Dictionary:
	var n := tape.size() / 3
	var short := 0
	var rests := 0
	var downs: Array = []
	for b in N:
		var mask := 1 << b
		var since_ := -1
		var was := false
		var up_at := -999
		for k in n:
			var on: bool = tape[k * 3 + 2] & mask != 0
			if on and not was:
				since_ = k
				downs.append(k)
				if k - up_at < 6:
					rests += 1
			elif was and not on:
				up_at = k
				if k - since_ < 6:
					short += 1
			was = on
	downs.sort()
	var rate := 0
	var i := 0
	for j in downs.size():
		while int(downs[j]) - int(downs[i]) >= 120:
			i += 1
		rate = maxi(rate, j - i + 1)
	var jumps := 0
	# (hands that are seen every other tick have gone twice as far then)
	var far := 14
	if on_the_beat(tape, 2):
		far = 27
	for k in range(1, n):
		for c in 2:
			if absi(tape[k * 3 + c] - tape[(k - 1) * 3 + c]) > far:
				jumps += 1
	return {"short": short, "rests": rests, "rate": rate, "jumps": jumps, "presses": downs.size(), "per_s": snappedf(downs.size() / maxf(n / 120.0, 0.01), 0.01)}
