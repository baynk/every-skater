extends TestCase
## Nobody gets energy for nothing: LOCK held up a bank beside a wall (found on Nov 30 by the search for ways out, prove_escape.gd: four hops in 0.07 s, 6.5 m of height and speed together to 15) gives one
## hop and no more, however often the wheels touch the bank.

const World := preload("res://tests/prove/lib/world.gd")
const Places := preload("res://tests/prove/lib/places.gd")
const Synth := preload("res://tests/prove/lib/synth.gd")

const HOP := 2.5                    # m/s: what the hop up on to a wall is
const G2 := 19.62
# the most that one jump from the ground, one ride on a wall and one pop off it can give (all of it upwards, one right after the other): 3.0 m; and 0.15
const ONE_OF_EACH := (4.2 + 0.6 + 2.9) * (4.2 + 0.6 + 2.9) / G2 + 0.15


func _level():
	for c in holder.get_children():
		c.free()
	var w := World.new()
	w.load_dir(holder.get_tree().root, OS.get_environment("PROVE_LEVEL") if OS.has_environment("PROVE_LEVEL") else "res://level/")
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	return w


## [E at the start, the most E, hops] of a skater put on the bank at p (normal n), going dir, with LOCK held (or not) and nothing else.
func _roll(w, p: Vector3, n: Vector3, dir: Vector3, v: float, lock: bool, ticks := 120) -> Array:
	var sim := SkaterSim.new()
	sim.setup(WorldQuery.new(w.node.get_world_3d()), w.edges)
	w.tell(sim)
	sim.reset(p, dir, 0.0, 7)
	sim.pos = p + n * 0.001
	sim.up = n
	sim.fwd = dir
	sim.vel = dir * v
	sim.grounded = true
	sim._contact_prev = true
	var inp := SimInput.new()
	var e0 := sim.pos.y + sim.vel.length_squared() / G2
	var most := e0
	var hops := 0
	for i in ticks:
		inp.clear()
		inp.lock = lock
		sim.tick(inp, 1.0 / 120.0)
		for e: Dictionary in sim.events:
			hops += int(e.e == "hop")
		sim.events.clear()
		if sim.state == SkaterSim.S.BAIL:
			break
		most = maxf(most, sim.pos.y + sim.vel.length_squared() / G2)
	return [e0, most, hops]


func test_LOCK_held_up_a_bank_beside_a_wall_gives_one_hop_and_no_more() -> void:
	var w = await _level()
	# (the Outfall's bank at the boundary wall: the place where it was found)
	var n := Vector3(-0.076707, 0.765509, -0.638837).normalized()
	var dir := Vector3(0.396232, 0.611361, 0.685009).slide(n).normalized()
	var p := Vector3(66.45529, 1.027393, 16.31968)
	for v: float in [5.0, 6.0, 7.0, 8.0, 9.0, 10.4]:
		var r := _roll(w, p, n, dir, v, true)
		var q := _roll(w, p, n, dir, v, false)
		info["%.1f m/s" % v] = [snappedf(r[0], 0.01), snappedf(r[1], 0.01), r[2], snappedf(q[1], 0.01)]
		check(r[1] <= r[0] + HOP * HOP / G2 + 0.15, "LOCK held at %.1f m/s: %.2f m of height and speed together at the start, %.2f at most" % [v, r[0], r[1]])
		check(q[1] <= q[0] + 0.15, "without LOCK at %.1f m/s: %.2f to %.2f" % [v, q[0], q[1]])


## The same where he comes slower and lower, and is given the hop again as soon as he has come down on the slope: the bot "LOCK up a bank beside a wall" found it (Nov 30, 40 hops in eight ways up,
## each two ticks after the one before: 2.5 m/s up for as long as LOCK is held, whatever the slope takes).
func test_LOCK_held_up_a_bank_beside_a_wall_is_no_lift() -> void:
	var w = await _level()
	var q := Vector3(66.45529, 1.027393, 16.31968)
	var worst := 0.0
	var most_hops := 0
	var n_runs := 0
	for back: float in [0.0, 0.5, 1.0, 1.5]:
		for side: float in [0.15, 0.4, 0.9]:
			# (on the curve, further down it, and nearer to the boundary wall at x = 67)
			var h: Dictionary = w.ray(Vector3(66.85 - side, 3.0, q.z - back), Vector3(66.85 - side, -1.0, q.z - back))
			if h.is_empty() or h.normal.y < 0.4:
				continue
			for slant: float in [0.2, 0.5, 0.8]:
				var d := Vector3(sin(slant), 0, cos(slant)).slide(h.normal).normalized()
				for v: float in [3.2, 4.0, 5.0, 6.5, 8.0]:
					var r := _roll(w, h.position, h.normal, d, v, true)
					n_runs += 1
					worst = maxf(worst, r[1] - r[0])
					most_hops = maxi(most_hops, r[2])
					check(r[1] <= r[0] + HOP * HOP / G2 + 0.15 and r[2] <= 2, "LOCK held, %.1f m lower, %.2f m from the wall, slanted %.1f, %.1f m/s: %.2f m to %.2f, %d hops" % [back, side, slant, v, r[0], r[1], r[2]])
	info["runs, most gained (m), most hops"] = [n_runs, snappedf(worst, 0.01), most_hops]
	check(n_runs > 100, "%d runs" % n_runs)


## What somebody gains by hands that do the same again and again: {gained (m), pops, hops, walls, pushes}.
func _again(w, p: Vector3, n: Vector3, dir: Vector3, v: float, ticks: int, hands: Callable) -> Dictionary:
	var sim := SkaterSim.new()
	sim.setup(WorldQuery.new(w.node.get_world_3d()), w.edges)
	w.tell(sim)
	sim.reset(p, dir, 0.0, 7)
	sim.pos = p + n * 0.001
	sim.up = n
	sim.fwd = dir
	sim.vel = dir * v
	sim.grounded = true
	sim._contact_prev = true
	var inp := SimInput.new()
	var e0 := sim.pos.y + sim.vel.length_squared() / G2
	var r := {"gained": 0.0, "at": 0.0, "pop": 0, "hop": 0, "wall": 0, "push": 0}
	for i in ticks:
		inp.clear()
		hands.call(inp, i, sim)
		sim.tick(inp, 1.0 / 120.0)
		for e: Dictionary in sim.events:
			if r.has(e.e):
				r[e.e] += 1
		sim.events.clear()
		if sim.state == SkaterSim.S.BAIL:
			break
		var e := sim.pos.y + sim.vel.length_squared() / G2 - e0
		if e > float(r.gained):
			r.gained = e
			r.at = i / 120.0
	return r


## A wall, a corner and two walls 2.5 m apart.
func _walls() -> Synth:
	var s := Synth.new()
	s.part("floor")
	s.floor_(-60, -60, 60, 60)
	for k in 4:
		s.part("wall %d" % k, "concrete", k + 1)
		s.box([Vector3(-30, -0.05, 10), Vector3(30, -0.05, -12), Vector3(-30, -0.05, -21), Vector3(-30, -0.05, -17.5)][k], [Vector3(30, 12, 11), Vector3(31, 12, 11), Vector3(30, 12, -20), Vector3(30, 12, -17)][k])
	return s


## Wall rides begun and left and begun again, LOCK held or tapped, along a wall, into a corner, between two walls: nobody gains more than the one hop; and with POP mashed all the time no more than
## one jump, one ride and one pop off a wall can give.
func test_wall_rides_begun_and_left_again_and_again_are_no_lift() -> void:
	for c in holder.get_children():
		c.free()
	var w = _walls().world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	var most := {"LOCK": 0.0, "LOCK and POP": 0.0}
	var rides := {"LOCK": 0, "LOCK and POP": 0}
	for where: Vector3 in [Vector3(-20, 0, 6), Vector3(22, 0, 6.5), Vector3(-20, 0, -18.6)]:
		for v: float in [4.0, 6.0, 8.0, 10.0]:
			for a: float in [0.2, 0.35, 0.5, 0.7]:
				for per: Array in [[1, 0], [6, 6], [12, 12], [30, 6]]:
					for pop: Array in [[0, 1], [6, 6], [10, 20]]:
						var r := _again(w, where, Vector3.UP, Vector3(cos(a), 0, sin(a)), v, 480, func(inp: SimInput, i: int, _s: SkaterSim) -> void:
							inp.lock = i % (int(per[0]) + int(per[1])) < int(per[0])
							inp.pop = i % (int(pop[0]) + int(pop[1])) < int(pop[0]))
						var k: String = "LOCK" if pop[0] == 0 else "LOCK and POP"
						# (who lands on his feet and pushes pays for it himself)
						if r.push > 0:
							continue
						most[k] = maxf(most[k], r.gained)
						rides[k] += int(r.wall)
						check(r.gained <= (HOP * HOP / G2 + 0.15 if pop[0] == 0 else ONE_OF_EACH), "%s from %s at %.1f m/s, %.2f: LOCK %s POP %s: %.2f m gained (at %.2f s; %d pops, %d hops, %d rides)" % [k, where, v, a, per, pop, r.gained, r.at, r.pop, r.hop, r.wall])
	info["most gained (m), rides"] = [most, rides]
	check(rides["LOCK"] > 40 and rides["LOCK and POP"] > 80, "walls are ridden: %s" % [rides])


## POP mashed up every curve of the level, with LOCK and without: nobody is lifted by it. (A pop is 0.9 m, and more for who rises already; the most of four seconds is what was measured on Nov 30,
## four pops and two wall rides in one second, 3.4 m, and nothing after it.)
func test_POP_mashed_up_a_curve_is_no_lift() -> void:
	var w = await _level()
	var places := Places.new()
	places.setup(w)
	var by := {}
	for e: Dictionary in places.entries:
		if e.how == "lip" and absf(e.yaw) < 1.0 and not by.has(e.group):
			by[e.group] = e
	var most := {"pops": [0.0, 0, 0, ""], "one pop": [0.0, 0, 0, ""]}
	var n := 0
	for g: int in by:
		var e: Dictionary = by[g]
		var h := places.ground(e.from, 0.4, 0.4)
		if h.is_empty():
			continue
		for slant: float in [0.0, 0.5]:
			for v: float in [6.0, 8.0, 10.0]:
				for per: Array in [[4, 4], [12, 12]]:
					for lock in [false, true]:
						var r := _again(w, h.position, h.normal, Vector3(e.d).rotated(Vector3.UP, slant).slide(h.normal).normalized(), v, 360, func(inp: SimInput, i: int, _s: SkaterSim) -> void:
							inp.pop = i % (int(per[0]) + int(per[1])) < int(per[0])
							inp.lock = lock)
						n += 1
						var name := "%s %.1f %.0f %s %s" % [places.name_of(g), slant, v, per, lock]
						var k := "one pop" if r.pop <= 1 and r.wall == 0 else "pops"
						if r.gained > float(most[k][0]):
							most[k] = [snappedf(r.gained, 0.01), r.pop, r.wall, name]
						check(r.gained <= (1.4 if k == "one pop" else ONE_OF_EACH + 0.6), "%s: %.2f m gained at %.2f s, %d pops, %d wall rides" % [name, r.gained, r.at, r.pop, r.wall])
	info["runs, most gained"] = [n, most]
	check(n > 300, "%d runs" % n)


## With the best of some hundred hands, bred (ticks, POP, LOCK, a side), in a corner of two walls 40 m high and between two walls 2 m apart: nobody climbs. (The search for ways out came over the
## border in a corner of the basin like this, 6.6 m/s on the flat and three pops off walls, two of them 0.06 s apart: Nov 30.)
func test_nobody_climbs_in_a_corner_by_popping_off_one_wall_on_to_the_other() -> void:
	for c in holder.get_children():
		c.free()
	var s := Synth.new()
	s.part("floor")
	s.floor_(-60, -60, 60, 60)
	for k in 4:
		s.part("wall %d" % k, "concrete", k + 1)
		s.box([Vector3(-40, -0.05, 10), Vector3(20, -0.05, -10), Vector3(-40, -0.05, -31), Vector3(-40, -0.05, -28)][k], [Vector3(21, 40, 11), Vector3(21, 40, 11), Vector3(20, 40, -30), Vector3(20, 40, -27)][k])
	var w = s.world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for kind: String in ["corner", "two walls"]:
		var pool: Array = []
		var most := {"gained": 0.0}
		for n in 700:
			var h: Dictionary
			if pool.size() >= 8 and rng.randf() < 0.75:
				h = (pool[rng.randi() % pool.size()] as Dictionary).duplicate(true)
				for k in rng.randi_range(1, 4):
					var i: int = rng.randi() % h.acts.size()
					h.acts[i] = [maxi(1, int(h.acts[i][0]) + rng.randi_range(-4, 4)), h.acts[i][1] if rng.randf() < 0.8 else not h.acts[i][1], h.acts[i][2] if rng.randf() < 0.9 else not h.acts[i][2], h.acts[i][3] if rng.randf() < 0.7 else [-1.0, 0.0, 1.0][rng.randi() % 3]]
				h.v = clampf(float(h.v) * rng.randf_range(0.95, 1.05), 3.0, 9.0)
				h.a = float(h.a) + rng.randf_range(-0.05, 0.05)
			else:
				h = {"v": rng.randf_range(4.0, 9.0), "a": rng.randf_range(0.1, 0.9), "back": rng.randf_range(2.0, 9.0), "acts": []}
				var total := 0
				while total < 360:
					var t := rng.randi_range(2, 24)
					h.acts.append([t, rng.randf() < 0.45, rng.randf() < 0.85, [-1.0, 0.0, 0.0, 1.0][rng.randi() % 4]])
					total += t
			var at := {"i": 0, "left": int(h.acts[0][0])}
			var r := _again(w, Vector3(20.0 - float(h.back), 0, 9.7 - float(h.back) * tan(float(h.a)) * 0.6) if kind == "corner" else Vector3(-20, 0, -28.3), Vector3.UP, Vector3(cos(float(h.a)), 0, sin(float(h.a)) * (1.0 if kind == "corner" else -1.0)), h.v, 360, func(inp: SimInput, _i: int, _s: SkaterSim) -> void:
				while at.left <= 0 and at.i < h.acts.size() - 1:
					at.i += 1
					at.left = int(h.acts[at.i][0])
				at.left -= 1
				inp.pop = h.acts[at.i][1]
				inp.lock = h.acts[at.i][2]
				inp.x = h.acts[at.i][3])
			h.gained = r.gained
			if r.gained > float(most.gained):
				most = r
			pool.append(h)
			pool.sort_custom(func(a, b): return a.gained > b.gained)
			pool = pool.slice(0, 24)
		info[kind] = most
		check(float(most.gained) <= ONE_OF_EACH, "%s: %s" % [kind, most])


## The hands that came over the border in the corner of the basin, from where they began.
func test_the_hands_that_came_over_the_border_in_a_corner_do_not_any_more() -> void:
	var w = await _level()
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/prove/data/corner_hands.json"))
	var highs: Array = []
	for q: Dictionary in d.runs:
		var t: PackedByteArray = Marshalls.base64_to_raw(q.tape).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
		var high := {"y": 0.0}
		var r := _again(w, Vector3(q.p[0], q.p[1], q.p[2]), Vector3.UP, Vector3(q.dir[0], q.dir[1], q.dir[2]), q.v, t.size() / 3, func(inp: SimInput, i: int, sim: SkaterSim) -> void:
			inp.x = (t[i * 3] - 128) / 100.0
			inp.y = (t[i * 3 + 1] - 128) / 100.0
			inp.set_bits(t[i * 3 + 2])
			high.y = maxf(high.y, sim.pos.y))
		highs.append([snappedf(high.y, 0.01), snappedf(r.gained, 0.01), r.pop, r.wall])
		check(high.y < 9.0 and r.gained <= ONE_OF_EACH, "wheels %.2f m high, %.2f m gained, %d pops, %d rides" % [high.y, r.gained, r.pop, r.wall])
	info["wheels, gained, pops, rides"] = highs
	check(highs.size() == 9, "%d hands" % highs.size())
