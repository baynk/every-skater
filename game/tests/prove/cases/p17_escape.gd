extends TestCase
## Does somebody get out of the place over its rim, looked for on purpose (lib/escape.gd)? A rim that a jump takes him over has to be found, with the hands that do it; of one that is
## out of reach it has to be told how near anybody came, and that nobody got out.

const Synth := preload("res://tests/prove/lib/synth.gd")
const Escape := preload("res://tests/prove/lib/escape.gd")


## A yard that ends at x = 12, with a wall of `high` metres along the end and a ramp 2 m before it; beyond there is nothing.
func _yard(high: float) -> Synth:
	var s := Synth.new()
	s.part("floor")
	s.floor_(-12, -12, 12, 12)
	s.part("wall")
	s.box(Vector3(11.6, -0.1, -12), Vector3(12.0, high, 12))
	# (the other three sides are too high for anybody)
	s.part("walls")
	s.box(Vector3(-12, -0.1, -12), Vector3(-11.6, 8.0, 12))
	s.box(Vector3(-12, -0.1, -12), Vector3(12, 8.0, -11.6))
	s.box(Vector3(-12, -0.1, 11.6), Vector3(12, 8.0, 12))
	s.part("ramp")
	s.slope_x(8.5, 10.5, -3, 3, 0.0, 0.8)
	s.meta.zones = [{"name": "yard", "area": [[-11.9, -11.9], [11.9, -11.9], [11.9, 11.9], [-11.9, 11.9]]}]
	s.meta.spawns = [{"name": "start", "zone": "yard", "pos": [-9, 0, 0], "dir": [1, 0, 0], "speed": 4.6}]
	return s


func _world(high: float):
	for c in holder.get_children():
		c.free()
	var w = _yard(high).world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	return w


func _looked_for(w, speed: float, rounds: int) -> Array:
	var c := Escape.new()
	c.begin(w, [Vector3(12.0, 1.0, 0.0)], {}, speed)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var pool: Array = []
	var best := 99.0
	for r in rounds:
		var row: Dictionary = c.round_of(0, 120, rng, pool)
		pool = row.pool
		best = minf(best, float(row.best))
		if not row.on.is_empty():
			return [best, row.on[0], c]
	return [best, {}, c]


func test_the_rim_and_its_top_are_read_from_the_level() -> void:
	var w = await _world(0.8)
	var t: PackedVector3Array = Escape._tops(w, Vector3(12.0, 1.0, 0.0))
	check(t.size() > 20, "the rim has been found: %d places" % t.size())
	for q: Vector3 in t:
		if absf(q.z) < 8.0 and q.x > 11.0:
			near(q.y, 0.8, 0.15, "the wall is its top: %s" % q)


func test_a_rim_that_a_jump_gets_over_is_found_with_the_hands() -> void:
	var w = await _world(0.8)
	var got := _looked_for(w, 7.0, 6)
	info["nearest"] = got[0]
	check(not got[1].is_empty(), "somebody gets out: nearest %s" % got[0])
	if not got[1].is_empty():
		var again: Dictionary = got[2].play_kept(got[1])
		check(again.on, "the hands that are kept get out again")


func test_a_rim_out_of_reach_is_not_got_over_and_it_is_told_how_near() -> void:
	var w = await _world(6.0)
	var got := _looked_for(w, 7.0, 3)
	info["nearest"] = got[0]
	check(got[1].is_empty(), "nobody gets out over six metres")
	check(float(got[0]) > 1.0 and float(got[0]) < 8.0, "how near is told: %s" % got[0])


## The engine's own answer to "is this point in the polygon" is wrong at single points (77 of 4,000,000 in the plaza's, Nov 30: one of them in the middle of it, where the search said that somebody
## was out): who is asked is asked twice.
func test_the_middle_of_the_plaza_is_in_the_place() -> void:
	var s := Synth.new()
	s.part("floor")
	s.floor_(-40, -58, 12, -18)
	s.meta.zones = [{"name": "plaza", "area": [[-36.0, -24.0], [-4.0, -24.0], [-4.0, -20.0], [10.0, -20.0], [10.0, -55.0], [0.0, -55.0], [0.0, -50.4], [-36.0, -50.4]]}]
	s.meta.spawns = [{"name": "start", "zone": "plaza", "pos": [-20, 0, -40], "dir": [1, 0, 0], "speed": 4.6}]
	for c in holder.get_children():
		c.free()
	var w = s.world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	var q := Vector3(-16.8286972045898, 5.0, -45.276927947998)
	check(w.in_play(q, 0.0) and w.in_play(q, 0.6), "there: %s %s" % [w.in_play(q, 0.0), w.in_play(q, 0.6)])
	var wrong := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for k in 400000:
		# (well inside, and well outside of it)
		var p := Vector3(rng.randf_range(-35.9, -0.1), 0, rng.randf_range(-50.3, -24.1))
		wrong += int(not w.in_play(p, 0.0))
	check(wrong == 0, "inside: %d of 400000 wrong" % wrong)
	for k in 20000:
		var p := Vector3(rng.randf_range(10.8, 12.0), 0, rng.randf_range(-58, -18))
		wrong += int(w.in_play(p, 0.6))
	check(wrong == 0, "outside: %d wrong" % wrong)
