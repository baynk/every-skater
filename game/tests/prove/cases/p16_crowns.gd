extends TestCase
## Can anybody get on a bough of a tree? (lib/boughs.gd measures, lib/climb.gd looks for a way.) A bough that a jump reaches has to be found, with the hands; of one that is out of reach
## it has to be told how near anybody came, and that nobody was on it.

const Synth := preload("res://tests/prove/lib/synth.gd")
const Boughs := preload("res://tests/prove/lib/boughs.gd")
const Climb := preload("res://tests/prove/lib/climb.gd")
const Wild := preload("res://tests/prove/lib/wild.gd")


## A yard, a ramp, and two trees: the bough of the one is 0.6 m up (beside a ledge of 0.3 m), that of the other 4.5 m.
func _yard() -> Synth:
	var s := Synth.new()
	s.part("floor")
	s.floor_(-40, -40, 40, 40)
	for q: Array in [[Vector3(0, 0, 0), 0.6], [Vector3(25, 0, 0), 4.5]]:
		var f: Vector3 = q[0]
		s.part("Tree", "wood")
		s.box(f + Vector3(-0.2, -0.1, -0.2), f + Vector3(0.2, float(q[1]) + 1.5, 0.2))
		s.box(f + Vector3(0.2, float(q[1]) - 0.3, -0.8), f + Vector3(2.4, float(q[1]), 0.8))
	s.part("ramp")
	s.slope_x(-14, -11, -3, 3, 0.0, 0.8)
	s.meta.zones = [{"name": "yard", "area": [[-39, -39], [39, -39], [39, 39], [-39, 39]]}]
	s.meta.spawns = [{"name": "start", "zone": "yard", "pos": [-20, 0, 10], "dir": [1, 0, 0], "speed": 4.6}]
	return s


func _world():
	for c in holder.get_children():
		c.free()
	var w = _yard().world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	return w


func test_the_trees_and_the_tops_of_their_boughs_are_read_from_the_level() -> void:
	var w = await _world()
	var b := Boughs.new()
	b.setup(w, 0.4)
	await tree.physics_frame
	check(b.trees.size() == 2, "two trees: %d" % b.trees.size())
	var lows: Array = b.trees.map(func(t): return snappedf(t.foot.x, 0.1))
	lows.sort()
	check(absf(lows[0]) < 0.6 and absf(lows[1] - 25.0) < 0.6, "where they stand: %s" % [lows])
	var near: Array = b.nearest(Vector3(2.0, 0.6 + 0.25, 0.0))
	check(int(near[0]) >= 0 and absf(float(near[1]) - 0.25) < 0.05, "a quarter of a metre over the bough: %s" % [near])
	check(b.above(Vector3(2.0, 0.7, 0.0)) and not b.above(Vector3(2.0, 0.3, 0.0)) and not b.above(Vector3(2.0, 0.7, 3.0)), "over it, under it, beside it")
	check(b.touches(Vector3(2.0, 0.65, 0.0), 0.12) and not b.touches(Vector3(2.0, 1.2, 0.0), 0.12), "touched")
	check(b.crosses(Vector3(2.0, 1.0, 0.0), Vector3(2.0, 0.45, 0.0)) and not b.crosses(Vector3(2.0, 1.4, 0.0), Vector3(2.0, 0.9, 0.0)), "gone into from above")
	check(not b.touches(Vector3(-10, 0.05, 0), 0.2), "the ground is no bough")


func test_a_bough_within_reach_is_got_on_and_one_out_of_reach_is_not() -> void:
	var w = await _world()
	var b := Boughs.new()
	b.setup(w, 0.4)
	await tree.physics_frame
	var c := Climb.new()
	c.setup(w, b, {}, 7.0)
	var got := {}
	for k in b.trees.size():
		var rng := RandomNumberGenerator.new()
		rng.seed = 3 + k
		var pool: Array = []
		var best := 99.0
		var on: Array = []
		for r in 4:
			var row: Dictionary = c.round_of(k, 150, rng, pool)
			pool = row.pool
			best = minf(best, float(row.best))
			on.append_array(row.on)
			if not on.is_empty():
				break
		got[snappedf(b.trees[k].foot.x, 1.0)] = [best, on.size()]
		if not on.is_empty():
			# (played again from what is kept: the same)
			var again: Dictionary = c.play_kept(on[0])
			check(again.on, "the hands that are kept get on it again")
	info["nearest, times on it"] = got
	check(int(got[0.0][1]) > 0, "the low bough is got on: %s" % [got])
	check(int(got[25.0][1]) == 0 and float(got[25.0][0]) > 1.5 and float(got[25.0][0]) < 6.0, "the high one is not, and how near he came is told: %s" % [got])


## Started as fast as anybody can be there, and no faster.
func test_nobody_is_begun_with_more_than_anybody_had() -> void:
	var w = await _world()
	var b := Boughs.new()
	b.setup(w, 0.4)
	await tree.physics_frame
	var c := Climb.new()
	# (2 m cells: nobody had more than 1.3 m of height and speed together anywhere: 5 m/s on the flat)
	var reach := {}
	for x in range(-20, 20):
		for z in range(-20, 20):
			reach[Vector2i(x, z)] = 1.3
	c.setup(w, b, reach, 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var top := 0.0
	for k in 60:
		top = maxf(top, float(c.fresh(0, rng).speed))
	check(top <= sqrt(2.0 * SkaterSim.G * 1.3) + 0.01 and top > 3.0, "%.2f m/s" % top)


func test_the_same_seed_is_the_same_round() -> void:
	var w = await _world()
	var b := Boughs.new()
	b.setup(w, 0.4)
	await tree.physics_frame
	var rows: Array = []
	for t in 2:
		var c := Climb.new()
		c.setup(w, b, {}, 6.0)
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		var row: Dictionary = c.round_of(0, 40, rng, [])
		rows.append(JSON.stringify([row.best, row.ticks, row.touched, row.hist]))
	check(rows[0] == rows[1], "%s" % [rows])


## In the wood, and how thick it is; a thin board is thin.
func test_what_is_in_the_wood_is_told() -> void:
	for c in holder.get_children():
		c.free()
	var s := Synth.new()
	s.part("floor")
	s.floor_(-20, -20, 20, 20)
	s.part("Tree", "wood")
	s.box(Vector3(-0.2, -0.1, -0.2), Vector3(0.2, 4.0, 0.2))
	s.box(Vector3(0.2, 2.5, -0.4), Vector3(2.2, 2.8, 0.4))
	s.box(Vector3(-2.2, 2.5, -0.4), Vector3(-0.2, 2.53, 0.4))
	var w = s.world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	var b := Boughs.new()
	b.setup(w, 1.0)
	await tree.physics_frame
	check(absf(b.in_wood(Vector3(1.0, 2.65, 0.0)) - 0.3) < 0.02, "in the thick one: %.3f" % b.in_wood(Vector3(1.0, 2.65, 0.0)))
	var thin: float = b.in_wood(Vector3(-1.0, 2.515, 0.0))
	check(thin > 0.0 and thin < 0.05, "in the thin one: %.3f" % thin)
	check(b.in_wood(Vector3(1.0, 2.95, 0.0)) == 0.0 and b.in_wood(Vector3(1.0, 2.3, 0.0)) == 0.0 and b.in_wood(Vector3(5.0, 2.6, 0.0)) == 0.0, "over it, under it, beside it")


## Riding the trunk as a wall is skating on a tree as well.
func test_the_trunk_ridden_as_a_wall_is_told() -> void:
	var w = await _world()
	var b := Boughs.new()
	b.setup(w, 0.4)
	await tree.physics_frame
	var sim := SkaterSim.new()
	sim.setup(WorldQuery.new(w.node.get_world_3d()), w.edges)
	sim.reset(Vector3(-10, 0, 0), Vector3(1, 0, 0), 5.0)
	check(not b.on(sim), "on the ground")
	sim.pos = Vector3(-0.45, 1.2, 0.0)
	sim.state = SkaterSim.S.WALL
	sim.up = Vector3(-1, 0, 0)
	check(b.on(sim), "at the trunk")
	sim.pos = Vector3(-6.0, 1.2, 0.0)
	check(not b.on(sim), "at another wall")
