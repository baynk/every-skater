extends TestCase
## Hands that skate with keys: a direction is down or it is not, for 60 ms at least, no more than KEY_PER_S of them in a second; over a while they are worth what was wanted;
## and the game's own help makes of them what it makes of a player's keys (aim_help.gd: keys()).

const Synth := preload("res://tests/prove/lib/synth.gd")
const Yard := preload("res://tests/prove/lib/yard.gd")
const DRig := preload("res://tests/director/lib/drig.gd")
const Hands := preload("res://tests/director/lib/hands.gd")
const TapeFile := preload("res://tests/director/lib/tapefile.gd")
const Repress := preload("res://tests/director/lib/repress.gd")


func _world():
	for c in holder.get_children():
		c.free()
	var w = Yard.make().world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	return w


func _rig(w, keys: bool) -> DRig:
	DRig.AIDED = true
	DRig.KEYS = keys
	var r := DRig.new()
	r.setup(w)
	DRig.AIDED = false
	DRig.KEYS = false
	return r


func _hands() -> Hands:
	var h := Hands.new()
	h.keys = true
	return h


## What the hands say for what is wanted: wants(k, want) fills in what is wanted at tick k.
func _play(h: Hands, n: int, wants: Callable) -> Array:
	var want := SimInput.new()
	var out := SimInput.new()
	var log: Array = []
	for k in n:
		wants.call(k, want)
		h.tick(want, out)
		log.append([out.x, out.y, out.bits()])
	return log


## [first tick, ticks, which way] of every press along axis c
static func _presses(log: Array, c: int) -> Array:
	var got: Array = []
	var was := 0.0
	for k in log.size():
		var now: float = log[k][c]
		if now != was and now != 0.0:
			got.append([k, 0, int(now)])
		if now != 0.0:
			got[-1][1] += 1
		was = now
	return got


func test_a_key_is_down_or_it_is_not() -> void:
	var h := _hands()
	var log := _play(h, 1200, func(k: int, w: SimInput) -> void:
		w.x = sin(k * 0.013) * 1.1
		w.y = sin(k * 0.031 + 1.0) * 0.7)
	for q: Array in log:
		check(q[0] in [-1.0, 0.0, 1.0] and q[1] in [-1.0, 0.0, 1.0], "down or not: %s" % [q])
		if not (q[0] in [-1.0, 0.0, 1.0]):
			break
	for c in 2:
		var p := _presses(log, c)
		check(p.size() > 5, "pressed: %d" % p.size())
		var short := p.filter(func(q: Array) -> bool: return int(q[1]) < Hands.KEY_TAP and int(q[0]) + int(q[1]) < log.size())
		check(short.is_empty(), "none shorter than %d ticks: %s" % [Hands.KEY_TAP, short])
		for i in p.size():
			var n := 0
			for j in range(i, p.size()):
				n += int(int(p[j][0]) - int(p[i][0]) < 120)
			check(n <= Hands.KEY_PER_S, "%d presses in a second" % n)


func test_over_a_while_they_are_worth_what_was_wanted() -> void:
	for v in [0.15, 0.3, 0.5, 0.75, -0.4]:
		var h := _hands()
		var log := _play(h, 720, func(_k: int, w: SimInput) -> void: w.x = v)
		var m := 0.0
		for q: Array in log.slice(120):
			m += q[0] / 600.0
		check(absf(m - v) < 0.09, "%.2f wanted, %.2f in the middle" % [v, m])
	var h2 := _hands()
	var log2 := _play(h2, 240, func(_k: int, w: SimInput) -> void: w.x = 0.02)
	check(_presses(log2, 0).is_empty(), "for nearly nothing no key is pressed")
	var h3 := _hands()
	var log3 := _play(h3, 240, func(_k: int, w: SimInput) -> void: w.x = 1.0)
	check(_presses(log3, 0).size() == 1 and log3[-1][0] == 1.0, "the whole stick is a key that stays down")


## Two hands do not press seventeen keys in a second: twelve at most, and those that steer and balance are at most KEY_STEER of both pairs together.
func test_no_more_keys_in_a_second_than_two_hands_press() -> void:
	var h := _hands()
	var log := _play(h, 2400, func(k: int, w: SimInput) -> void:
		w.x = sin(k * 0.21) * 0.8
		w.y = cos(k * 0.17) * 0.8
		w.pop = k % 60 < 20
		w.lock = k % 80 < 30
		w.flip = k % 100 > 70 and k % 100 < 85)
	var at: Array = []
	for c in 2:
		for q: Array in _presses(log, c):
			at.append(int(q[0]))
	for b in 7:
		var was := false
		for k in log.size():
			var on: bool = int(log[k][2]) & (1 << b) != 0
			if on and not was:
				at.append(k)
			was = on
	at.sort()
	var most := 0
	for i in at.size():
		var n := 0
		for j in range(i, at.size()):
			n += int(int(at[j]) - int(at[i]) < 120)
		most = maxi(most, n)
	check(most <= 12 and Hands.KEY_ALL == 12, "%d presses in a second" % most)
	check(at.size() > 100, "and they do press: %d" % at.size())


## What a key is worth on the road is less than a whole stick (aim_help.gd: steer): they hold it for longer.
func test_what_a_key_is_worth_is_counted() -> void:
	var full := _hands()
	var soft := _hands()
	soft.worth = 0.6
	var n := [0.0, 0.0]
	for k in 2:
		var h: Hands = [full, soft][k]
		for q: Array in _play(h, 720, func(_k: int, w: SimInput) -> void: w.x = 0.3):
			n[k] += absf(q[0])
	between(n[1] / n[0], 1.3, 2.1, "times as long")


func test_a_flick_has_its_keys() -> void:
	for dir: Array in [[-1.0, 0.0], [1.0, 0.0], [0.0, -1.0], [0.7, 0.7], [-0.8, 0.6]]:
		var h := _hands()
		var log := _play(h, 120, func(k: int, w: SimInput) -> void:
			w.x = 0.0 if k < 30 else dir[0]
			w.y = 0.0 if k < 30 else dir[1]
			w.flip = k >= 30 and k < 45)
		var at := -1
		for k in log.size():
			if int(log[k][2]) & 2 and at < 0:
				at = k
		check(at > 0 and at < 60, "flicked at %d" % at)
		if at > 0:
			for c in 2:
				check(log[at][c] == (0.0 if absf(dir[c]) < 0.3 else signf(dir[c])), "the keys are there: %s for %s" % [log[at], dir])


func test_with_60_pictures_a_second() -> void:
	var h := _hands()
	h.beat = 2
	var log := _play(h, 600, func(k: int, w: SimInput) -> void:
		w.x = sin(k * 0.02)
		w.pop = k % 90 < 30)
	for k in range(1, log.size(), 2):
		check(log[k] == log[k - 1], "both ticks of a picture are the same")
		if log[k] != log[k - 1]:
			break


func _mash(r: DRig, rng: RandomNumberGenerator, n: int) -> void:
	for k in n:
		if k % 14 == 0:
			r.want.x = [-0.7, 0.0, 0.2, 1.0, -0.3][rng.randi() % 5]
			r.want.y = [-1.0, 0.0, 0.0, 0.5][rng.randi() % 4]
			r.want.pop = rng.randf() < 0.3
			r.want.flip = rng.randf() < 0.2
			r.want.lock = rng.randf() < 0.4
			r.want.grab = rng.randf() < 0.2
			r.want.push = true
		r.step()


func test_the_game_makes_of_them_what_it_makes_of_keys() -> void:
	var w = await _world()
	var r := _rig(w, true)
	r.begin({"pos": [0.0, 0.0, 0.0], "dir": [1.0, 0.0, 0.2], "speed": 5.0})
	for k in 240:
		r.want.x = 1.0 if k > 60 and k < 120 else 0.0
		r.step()
	var seen := {}
	for i in r.tape.size() / 3:
		check(int(r.pressed[i * 3]) in [28, 128, 228] and int(r.pressed[i * 3 + 1]) in [28, 128, 228], "pressed: a key or none")
		if r.pressed[i * 3] != 128:
			seen[int(r.tape[i * 3]) - 128] = true
	check(seen.has(60) or seen.keys().any(func(v: int) -> bool: return v >= 45 and v < 80), "a key is worth less than a stick at first: %s" % [seen.keys()])
	var p := _rig(w, false)
	p.begin({"pos": [0.0, 0.0, 0.0], "dir": [1.0, 0.0, 0.2], "speed": 5.0})
	check(not p.hand.keys, "and without it they are hands on a pad, as ever")
	# the tape alone is the run again
	var r2 := _rig(w, true)
	r2.hands = Callable()
	r2.begin(r.start)
	for k in r.tape.size() / 3:
		r2.inp.x = (r.tape[k * 3] - 128) / 100.0
		r2.inp.y = (r.tape[k * 3 + 1] - 128) / 100.0
		r2.inp.set_bits(r.tape[k * 3 + 2])
		r2.step()
	check(r2.state_text() == r.state_text(), "the tape again, without any help, is the run")


func test_saved_and_put_back_to_the_last_bit() -> void:
	var w = await _world()
	var r := _rig(w, true)
	for s in 5:
		var rng := RandomNumberGenerator.new()
		rng.seed = 700 + s
		r.begin({"pos": [0.0, 0.0, 0.0], "dir": [1.0, 0.0, 0.3 * s - 0.6], "speed": 5.0})
		_mash(r, rng, 160 + 29 * s)
		var keep := r.save()
		var dice: int = rng.state
		_mash(r, rng, 400)
		var one := r.state_text()
		var tape := r.tape.duplicate()
		var pressed := r.pressed.duplicate()
		r.restore(keep)
		rng.state = dice
		_mash(r, rng, 400)
		check(one == r.state_text() and tape == r.tape and pressed == r.pressed, "the same state, tape and presses (%d)" % s)


func test_the_file_says_that_they_are_keys() -> void:
	var w = await _world()
	for keys: bool in [true, false]:
		var r := _rig(w, keys)
		r.begin({"pos": [0.0, 0.0, 0.0], "dir": [1.0, 0.0, 0.2], "speed": 5.0})
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		_mash(r, rng, 240)
		var p := OS.get_user_data_dir().path_join("keys_test.json")
		TapeFile.write(p, r, {})
		var d := TapeFile.read(p)
		check(d.get("hands", "") == ("keys" if keys else ""), "hands: %s" % d.get("hands", ""))
		DirAccess.remove_absolute(p)


func test_what_was_pressed_pressed_again_is_the_tape_again() -> void:
	var w = await _world()
	for keys: bool in [true, false]:
		var did := 0
		for s in 4:
			var r := _rig(w, keys)
			r.begin({"pos": [0.0, 0.0, 0.0], "dir": [1.0, 0.0, 0.2], "speed": 5.0})
			var rng := RandomNumberGenerator.new()
			rng.seed = 6 + s
			_mash(r, rng, 900)
			var q := Repress.play(w, r.start, 120.0, r.pressed, keys)
			check(q.tape == r.tape and q.pressed == r.pressed and q.state_text() == r.state_text(), "the same tape, presses and end (keys %s, %d): %d ticks are others" % [keys, s, Repress.other_ticks(q.tape, r.tape)])
			did += Repress.other_ticks(r.tape, r.pressed)
		check(did > 0, "and the help did something in them (keys %s): %d ticks" % [keys, did])
