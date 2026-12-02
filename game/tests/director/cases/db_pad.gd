extends TestCase
## A tape can be pressed: the harness of the game (Drive) holds a gamepad, the game reads it as it reads anybody's, and what it keeps of
## it is the tape again, byte for byte. (For ten whole runs through the menus of the finished app: tools/director/ten_runs.py.)

const BITS: Array[String] = ["pop", "flip", "grab", "lock", "turn_l", "turn_r", "push"]


## What a stick has to be at so that the game (dead zone 0.35, the rest stretched) reads `s`.
static func raw(s: float) -> float:
	return 0.0 if absf(s) < 0.004 else signf(s) * (0.35 + 0.65 * absf(s))


func _drive() -> Node:
	return tree.root.get_node("Drive")


func _read(into: PackedByteArray, n := 1) -> void:
	var i := SimInput.new()
	for k in n:
		Controls.read(i)
		Session.pack(i, into)


func _let_go() -> void:
	_drive().send_pad([["lx", 0.0], ["ly", 0.0], ["pop", 0.0], ["flip", 0.0], ["grab", 0.0], ["lock", 0.0], ["turn_l", 0.0], ["turn_r", 0.0], ["push", 0.0]])
	Controls.forget_taps()


func test_every_place_of_the_stick() -> void:
	_let_go()
	var wrong := 0
	for v in range(-100, 101):
		_drive().send_pad([["lx", raw(v / 100.0)], ["ly", -raw(v / 100.0)]])
		var got := PackedByteArray()
		_read(got)
		# (up on a stick is minus)
		wrong += int(got[0] != v + 128 or got[1] != v + 128 or got[2] != 0)
	check(wrong == 0, "%d of 201 places are read as another one" % wrong)
	_let_go()


func test_every_button() -> void:
	_let_go()
	for b in BITS.size():
		_drive().send_pad([[BITS[b], 1.0]])
		var got := PackedByteArray()
		_read(got, 3)
		var want := SimInput.new()
		want.set_bits(1 << b)
		check(got[2] == want.bits() and got[8] == want.bits(), "%s: %d, wanted %d" % [BITS[b], got[2], want.bits()])
		check(got[0] == 128 and got[1] == 128, "%s moves no stick" % BITS[b])
		_drive().send_pad([[BITS[b], 0.0]])
		got = PackedByteArray()
		_read(got, 2)
		check(got[5] == 0, "%s is let go again" % BITS[b])
	check(Controls.last_device_pad, "the game knows that it is a gamepad")
	_let_go()


## A whole tape of everything at once: 120 pictures a second, a tick each; 60, two ticks.
func test_a_tape_is_the_tape_again() -> void:
	for per: int in [1, 2]:
		_let_go()
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var tape := PackedByteArray()
		var now := [128, 128, 0]
		for k in 1200 / per:
			if rng.randf() < 0.5:
				now[rng.randi() % 2] = rng.randi_range(28, 228)
			if rng.randf() < 0.2:
				now[2] = int(now[2]) ^ (1 << (rng.randi() % 7))
			for q in per:
				tape.append_array(PackedByteArray(now))
		var got := PackedByteArray()
		var was := [128, 128, 0]
		for k in 1200 / per:
			var i := k * per * 3
			var put: Array = []
			if tape[i] != was[0]:
				put.append(["lx", raw((tape[i] - 128) / 100.0)])
			if tape[i + 1] != was[1]:
				put.append(["ly", -raw((tape[i + 1] - 128) / 100.0)])
			for b in 7:
				if (tape[i + 2] ^ int(was[2])) & (1 << b):
					put.append([BITS[b], 1.0 if tape[i + 2] & (1 << b) else 0.0])
			was = [tape[i], tape[i + 1], tape[i + 2]]
			_drive().send_pad(put)
			_read(got, per)
		check(got == tape, "%d ticks a picture: the tape again" % per)
	_let_go()


## What was pressed is kept like keys are (the command "save"), and can be played back by the number of the picture (--replay).
func test_it_is_kept_and_played_back() -> void:
	_let_go()
	var d := _drive()
	var n: int = d.rec.size()
	d.send_pad([["lx", raw(0.5)], ["pop", 1.0]])
	check(d.rec.size() == n + 2 and d.rec[n][1] == "pad:lx" and d.rec[n + 1][1] == "pad:pop", "kept: %s" % [d.rec.slice(n)])
	var kept: Array = JSON.parse_string(JSON.stringify(d.rec.slice(n)))
	_let_go()
	for e: Array in kept:
		d.send(e[1], e[2])
	var got := PackedByteArray()
	_read(got)
	var want := SimInput.new()
	want.pop = true
	check(got[0] == 178 and got[2] == want.bits(), "played back: %s" % [got])
	# keys as before
	d.send("w", true)
	got = PackedByteArray()
	_read(got)
	check(got[1] == 228, "a key is a key: %s" % [got])
	d.send("w", false)
	_let_go()
