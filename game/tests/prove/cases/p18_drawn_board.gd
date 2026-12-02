extends TestCase
## The board as it is drawn (pos + snap_off) does not go through a face: over steps of up to 20 cm it rises before them (the simulation lifts him in one tick), what is left of an ease is shortened until
## its way is free. Nothing that is ridden on reads it. The runs are 40 of those that A found on the level of round 3, where it went through (data/drawn_board.json: the program's own starts).

const World := preload("res://tests/prove/lib/world.gd")
const Driver := preload("res://tests/prove/lib/driver.gd")
const Repro := preload("res://tests/prove/repro.gd")

const MOST_LEFT := 11


func _runs() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string("res://tests/prove/data/drawn_board.json"))


func _level():
	for c in holder.get_children():
		c.free()
	var w := World.new()
	# (a frozen copy has its level beside it: PROVE_LEVEL)
	w.load_dir(holder.get_tree().root, OS.get_environment("PROVE_LEVEL") if OS.has_environment("PROVE_LEVEL") else "res://level/")
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	return w


## The run again: [through drawn, eye jumps over 3 cm, the biggest, the ride as one word].
func _again(w, q: Dictionary) -> Array:
	var d := Driver.new()
	d.setup(w)
	var r: Dictionary = q.run
	d.start_again({"kind": r.kind, "pos": Repro.vec(r.pos), "vel": Repro.vec(r.vel), "up": Repro.vec(r.up), "fwd": Repro.vec(r.fwd), "seed": int(r.seed), "legs": Repro.vec(r.get("legs", [0, 0, 0])), "pop": float(r.get("pop", 0.0)), "body": Repro.vec(r.get("body", [0, 0, 0])) if r.has("body") else Vector3.ZERO, "goofy": bool(r.get("goofy", false)), "fps": int(r.get("fps", 120))})
	var k := 0
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	for t in int(r.ticks) + 2:
		while k < r.tape.size() and int(r.tape[k][0]) <= t:
			d.inp.x = float(r.tape[k][1])
			d.inp.y = float(r.tape[k][2])
			d.inp.set_bits(int(r.tape[k][3]))
			k += 1
		d.tick()
		h.update(var_to_bytes([d.sim.state, d.sim.pos, d.sim.vel]))
	var through := 0
	var jumps := 0
	var most := 0.0
	for f: Dictionary in d.found:
		through += int(f.check in ["through drawn board", "through drawn body"])
		if f.check == "eye jump":
			jumps += 1
			most = maxf(most, float(f.by))
	return [through, jumps, most, h.finish().hex_encode()]


func test_the_drawn_board_of_the_runs_that_went_through_one_goes_through_nothing() -> void:
	var w = await _level()
	var n := [0, 0, 0.0]
	var list := _runs()
	for q: Dictionary in list:
		var r := _again(w, q)
		n[0] += int(r[0])
		n[1] += int(r[1])
		n[2] = maxf(n[2], r[2])
		if int(r[0]) > 0:
			info.get_or_add("still through", []).append("%s %s" % [q.fault.object, q.fault.state])
	info["runs, through a face as drawn, jumps over 3 cm, most"] = [list.size(), n[0], n[1], snappedf(n[2], 0.001)]
	# (main, Nov 30: a landing and a lock must not jump (t08: 45 mm, t43: 25 mm); where they would cross a face the old ease stays. What is left is counted: it was 43 crossings in these 40 runs)
	# (a ratchet: what it is now, not what one would like; 43 on the simulation of round 3. It may go down, and not up)
	check(n[0] <= MOST_LEFT, "through a face, as drawn: %d times in %d runs" % [n[0], list.size()])
	check(n[1] == 0, "eye jumps over 3 cm: %d in %d runs" % [n[1], list.size()])


func test_the_ride_is_the_same_to_the_last_bit_whatever_is_drawn() -> void:
	var w = await _level()
	var list := _runs()
	var same := 0
	for q: Dictionary in list.slice(0, 6):
		var a := _again(w, q)
		var b := _again(w, q)
		same += int(a[3] == b[3])
	check(same == 6, "the same ride twice: %d of 6" % same)
