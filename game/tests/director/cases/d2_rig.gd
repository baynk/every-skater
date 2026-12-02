extends TestCase
## The director's rig: what is saved is put back to the last bit, and a tape is the run again, for anybody who plays it.

const Synth := preload("res://tests/prove/lib/synth.gd")
const Yard := preload("res://tests/prove/lib/yard.gd")
const Rig := preload("res://tests/prove/lib/rig.gd")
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


func _mash(r: DRig, rng: RandomNumberGenerator, n: int) -> void:
	for k in n:
		if k % 14 == 0:
			r.want.x = [-1.0, 0.0, 0.0, 1.0][rng.randi() % 4]
			r.want.y = [-1.0, 0.0, 1.0, 0.0][rng.randi() % 4]
			r.want.pop = rng.randf() < 0.5
			r.want.flip = rng.randf() < 0.3
			r.want.lock = rng.randf() < 0.4
			r.want.grab = rng.randf() < 0.2
			r.want.push = true
		r.step()


func test_save_and_restore_to_the_last_bit() -> void:
	var w = await _world()
	var r := DRig.new()
	r.setup(w)
	for s in 6:
		var rng := RandomNumberGenerator.new()
		rng.seed = 100 + s
		r.begin({"pos": [0.0, 0.0, 0.0], "dir": [1.0, 0.0, 0.3 * s - 0.9], "speed": 5.0})
		_mash(r, rng, 170 + 31 * s)
		var keep := r.save()
		var dice: int = rng.state
		_mash(r, rng, 400)
		var one := r.state_text()
		var tape := r.tape.duplicate()
		var show := r.show_text()
		r.restore(keep)
		rng.state = dice
		_mash(r, rng, 400)
		check(one == r.state_text(), "the same state (%d)" % s)
		check(tape == r.tape, "the same tape (%d)" % s)
		check(show == r.show_text(), "the same judgement (%d): %s / %s" % [s, show, r.show_text()])


func test_a_tape_is_the_run_again() -> void:
	var w = await _world()
	var r := DRig.new()
	r.setup(w)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	r.begin({"pos": [0.0, 0.0, 0.0], "dir": [1.0, 0.0, 0.2], "speed": 5.0})
	_mash(r, rng, 1800)
	# written as the game writes it, read again, played by the plain rig of the provers
	var path := "user://director_tape_test.json"
	TapeFile.write(path, r, {})
	var d := TapeFile.read(path)
	var q := Rig.new()
	q.setup(w)
	q.replay(d.at, float(d.seconds), d.bytes)
	check(q.state_text() == r.state_text(), "the same end:\n%s\n%s" % [q.state_text(), r.state_text()])
	check(int(d.total) == r.score.total, "the total is told")
	DirAccess.remove_absolute(path)
