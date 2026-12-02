extends TestCase
## Between what is wanted and what the buttons say: a person's hands.

const Hands := preload("res://tests/director/lib/hands.gd")


func _bits(i: SimInput) -> int:
	return i.bits()


## What the buttons say for what is wanted: wants(k, want) fills in what is wanted at tick k.
func _play(h: Hands, n: int, wants: Callable) -> Array:
	var want := SimInput.new()
	var out := SimInput.new()
	var log: Array = []
	for k in n:
		wants.call(k, want)
		h.tick(want, out)
		log.append([out.x, out.y, out.bits()])
	return log


## [ticks down, ticks up before it] of every press of a button
static func _runs(log: Array, mask: int) -> Array:
	var got: Array = []
	var since := 999
	var down := -1
	for k in log.size():
		var on: bool = int(log[k][2]) & mask != 0
		if on and down < 0:
			down = k
			got.append([0, since])
		elif not on and down >= 0:
			got[-1][0] = k - down
			down = -1
			since = 0
		if not on:
			since += 1
	if down >= 0:
		got[-1][0] = log.size() - down
	return got


func test_stick_takes_its_time() -> void:
	var h := Hands.new()
	var log := _play(h, 60, func(k: int, w: SimInput) -> void: w.x = 1.0 if k >= 10 else 0.0)
	var at := -1
	for k in log.size():
		if log[k][0] > 0.9 and at < 0:
			at = k - 10
	between(at / 120.0, 0.055, 0.090, "seconds from the middle to nine tenths")
	var most := 0.0
	for k in range(1, log.size()):
		most = maxf(most, absf(log[k][0] - log[k - 1][0]))
	check(most <= 1.0 / (0.058 * 120.0), "no jump of the stick in one tick: %.3f" % most)


func test_a_press_lasts() -> void:
	var h := Hands.new()
	# wanted for one tick, and again five ticks later
	var log := _play(h, 120, func(k: int, w: SimInput) -> void: w.pop = k == 10 or k == 15)
	var r := _runs(log, 1)
	check(r.size() == 2, "two presses: %d" % r.size())
	for q: Array in r:
		check(int(q[0]) >= 9, "a press of %d ticks" % q[0])
	check(r.size() < 2 or int(r[1][1]) >= 8, "up for %d ticks between them" % r[1][1])


func test_no_more_than_five_presses_a_second() -> void:
	var h := Hands.new()
	var log := _play(h, 600, func(k: int, w: SimInput) -> void:
		w.pop = k % 24 < 12
		w.flip = k % 24 >= 12)
	var downs: Array = []
	for m: int in [1, 2]:
		var was := false
		for k in log.size():
			var on: bool = int(log[k][2]) & m != 0
			if on and not was:
				downs.append(k)
			was = on
	downs.sort()
	var most := 0
	for i in downs.size():
		var n := 0
		for j in range(i, downs.size()):
			if int(downs[j]) - int(downs[i]) < 120:
				n += 1
		most = maxi(most, n)
	check(most <= 5, "%d presses in a second" % most)
	check(downs.size() >= 20, "and still as many as hands can: %d in five seconds" % downs.size())


func test_a_flick_waits_for_the_stick() -> void:
	var h := Hands.new()
	var want := func(k: int, w: SimInput) -> void:
		# the stick says left until the very tick of the flick, which is to the right
		w.x = -1.0 if k < 30 else (1.0 if k < 34 else 0.0)
		w.flip = k >= 30 and k < 34
	var log := _play(h, 90, want)
	var at := -1
	for k in log.size():
		if int(log[k][2]) & 2 and at < 0:
			at = k
	check(at > 0, "the flick comes")
	check(at > 0 and log[at][0] > 0.5, "with the stick where it was meant to be: %.2f" % (log[at][0] if at > 0 else 0.0))
	check(at - 30 <= 26, "not too late: %d ticks" % (at - 30))


func test_hands_that_are_not_quite_on_time() -> void:
	var off: Array = []
	for s in 60:
		var h := Hands.new()
		h.jit = 4
		h.seed_(s)
		var log := _play(h, 60, func(k: int, w: SimInput) -> void: w.pop = k >= 20)
		for k in log.size():
			if int(log[k][2]) & 1:
				off.append(k - 20 - Hands.LEAD)
				break
	off.sort()
	check(off[0] >= -4 and off[-1] <= 4, "within 4 ticks either way: %d to %d" % [off[0], off[-1]])
	check(off[0] <= -3 and off[-1] >= 3, "and all of that: %d to %d" % [off[0], off[-1]])
	var a := Hands.new()
	var b := Hands.new()
	a.jit = 4
	b.jit = 4
	a.seed_(7)
	b.seed_(7)
	var w := func(k: int, i: SimInput) -> void: i.pop = k % 40 < 20
	check(_play(a, 300, w) == _play(b, 300, w), "the same dice, the same hands")


func test_hands_are_saved_and_put_back() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var plan: Array = []
	for k in 400:
		plan.append([rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randi() & 127 if k % 9 == 0 else (plan[-1][2] if not plan.is_empty() else 0)])
	var want := func(k: int, w: SimInput) -> void:
		w.x = plan[k][0]
		w.y = plan[k][1]
		w.set_bits(plan[k][2])
	var h := Hands.new()
	h.jit = 3
	h.seed_(3)
	_play(h, 150, want)
	var s := h.save()
	var one := _play(h, 150, func(k: int, w: SimInput) -> void: want.call(k + 150, w))
	h.restore(s)
	var two := _play(h, 150, func(k: int, w: SimInput) -> void: want.call(k + 150, w))
	check(one == two, "what comes after is the same")


## The limits are measured on a tape, whoever made it.
func test_limits_on_a_tape() -> void:
	var h := Hands.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var t := PackedByteArray()
	var m := PackedByteArray()
	var want := SimInput.new()
	var out := SimInput.new()
	var b := 0
	for k in 2400:
		if k % 5 == 0:
			b = rng.randi() & 127
			want.x = rng.randf_range(-1, 1)
			want.y = rng.randf_range(-1, 1)
		want.set_bits(b)
		h.tick(want, out)
		Session.pack(out, t)
		Session.pack(want, m)
	var good := Hands.limits(t)
	var bad := Hands.limits(m)
	check(good.short == 0 and good.rate <= 5 and good.jumps == 0, "hands keep to them: %s" % [good])
	check(bad.short > 50 and bad.rate > 5 and bad.jumps > 50, "a masher does not: %s" % [bad])


## In the game a hand is seen once a picture: at 60 pictures a second everything it does comes at every other tick, so that the same run can
## be pressed on a real gamepad (ten_runs.py --fps 60).
func test_hands_are_seen_once_a_picture() -> void:
	var h := Hands.new()
	h.beat = 2
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var now := [0.0, 0.0, 0]
	var log := _play(h, 2400, func(k: int, w: SimInput) -> void:
		if rng.randf() < 0.05:
			now[rng.randi() % 2] = rng.randf_range(-1.0, 1.0)
		if rng.randf() < 0.06:
			now[2] = int(now[2]) ^ (1 << (rng.randi() % 7))
		w.x = now[0]
		w.y = now[1]
		w.set_bits(now[2]))
	var odd := 0
	for k in range(1, log.size(), 2):
		odd += int(log[k] != log[k - 1])
	check(odd == 0, "%d changes between two pictures" % odd)
	for mask: int in [1, 2, 4, 8, 16, 32, 64]:
		for q: Array in _runs(log, mask):
			check(int(q[0]) >= Hands.TAP - 1, "a press is %d ticks long" % q[0])
	# ... and with a beat of one it is what it was
	var a := Hands.new()
	var b := Hands.new()
	b.beat = 2
	var la := _play(a, 400, func(k: int, w: SimInput) -> void: w.pop = k % 60 > 20)
	var lb := _play(b, 400, func(k: int, w: SimInput) -> void: w.pop = k % 60 > 20)
	var apart := 0
	for k in la.size():
		if la[k][2] != lb[k][2]:
			apart += 1
	check(apart <= 14, "a tick late at most, at each of the %d changes: %d" % [14, apart])


func test_a_beat_is_saved_and_put_back() -> void:
	var h := Hands.new()
	h.beat = 2
	_play(h, 31, func(k: int, w: SimInput) -> void:
		w.x = 0.7
		w.pop = k % 14 > 5)
	var s := h.save()
	var one := _play(h, 40, func(k: int, w: SimInput) -> void: w.pop = k % 14 > 5)
	h.restore(s)
	var two := _play(h, 40, func(k: int, w: SimInput) -> void: w.pop = k % 14 > 5)
	check(one == two, "the same again")
