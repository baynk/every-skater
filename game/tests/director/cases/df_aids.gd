extends TestCase
## A player's hands with the game's own help in between (aim_help.gd): what is pressed is kept beside what the simulation got, saved and put back to the last bit; and who has it off sees nothing of it.

const Synth := preload("res://tests/prove/lib/synth.gd")
const Yard := preload("res://tests/prove/lib/yard.gd")
const DRig := preload("res://tests/director/lib/drig.gd")
const TapeFile := preload("res://tests/director/lib/tapefile.gd")


func _world():
	for c in holder.get_children():
		c.free()
	var w = Yard.make().world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	return w


func _rig(w, help: bool) -> DRig:
	var was := DRig.AIDED
	DRig.AIDED = help
	var r := DRig.new()
	r.setup(w)
	DRig.AIDED = was
	return r


func _mash(r: DRig, rng: RandomNumberGenerator, n: int) -> void:
	for k in n:
		if k % 14 == 0:
			r.want.x = [-1.0, 0.0, 0.0, 1.0][rng.randi() % 4]
			r.want.y = [-1.0, 0.0, 1.0, 0.0][rng.randi() % 4]
			r.want.pop = rng.randf() < 0.5
			r.want.flip = rng.randf() < 0.3
			r.want.lock = rng.randf() < 0.6
			r.want.grab = rng.randf() < 0.2
			r.want.push = true
		r.step()


func test_off_there_is_nothing_of_it() -> void:
	var w = await _world()
	var r := _rig(w, false)
	r.begin({"pos": [0.0, 0.0, 0.0], "dir": [1.0, 0.0, 0.2], "speed": 5.0})
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	_mash(r, rng, 300)
	check(r.aim == null and r.pressed.is_empty(), "no help, nothing pressed kept")


func test_what_is_pressed_is_kept_beside_the_tape() -> void:
	var w = await _world()
	var r := _rig(w, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	r.begin({"pos": [0.0, 0.0, 0.0], "dir": [1.0, 0.0, 0.2], "speed": 5.0})
	_mash(r, rng, 900)
	check(r.pressed.size() == r.tape.size() and r.tape.size() > 0, "as long as the tape: %d of %d" % [r.pressed.size(), r.tape.size()])
	var other := 0
	for i in r.tape.size() / 3:
		other += int(r.tape[i * 3 + 2] != r.pressed[i * 3 + 2] or r.tape[i * 3] != r.pressed[i * 3])
	check(other > 0, "and not the same everywhere (the help did something in %d ticks)" % other)
	info["ticks_helped"] = other
	# the tape alone is the run again
	var d := {"at": {"pos": r.start.pos, "dir": r.start.dir, "speed": r.start.speed}}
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
		rng.seed = 300 + s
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


func test_the_bytes_at_the_edges_of_the_help_are_let_be() -> void:
	for v in [0.35, -0.35, 0.40, -0.40]:
		check(absi(DRig._byte(v) - 128) in [36, 41], "%.2f is %d" % [v, DRig._byte(v)])
	check(DRig._byte(0.0) == 128 and DRig._byte(1.0) == 228 and DRig._byte(0.34) == 162, "the others as they are")


func test_the_file_has_what_was_pressed() -> void:
	var w = await _world()
	var r := _rig(w, true)
	r.begin({"pos": [0.0, 0.0, 0.0], "dir": [1.0, 0.0, 0.2], "speed": 5.0})
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_mash(r, rng, 240)
	var p := OS.get_user_data_dir().path_join("aids_test.json")
	TapeFile.write(p, r, {})
	var d := TapeFile.read(p)
	check(Marshalls.base64_to_raw(d.pressed) == r.pressed and d.bytes == r.tape, "both are in it")
	DirAccess.remove_absolute(p)
