extends TestCase
## The surface checker must report what is wrong and keep quiet about what is right.

const Synth := preload("res://tests/prove/lib/synth.gd")
const Surfaces := preload("res://tests/prove/lib/surfaces.gd")
const Driver := preload("res://tests/prove/lib/driver.gd")


## Sees only what is on layer 8 and goes through all else.
class Ghost extends SkaterSim:
	func setup(_world_query: WorldQuery, edge_set: EdgeSet) -> void:
		super.setup(WorldQuery.new((Engine.get_main_loop() as SceneTree).root.get_world_3d(), 8), edge_set)


func _ghost_sees(w, name: String) -> void:
	for b in w.node.get_children():
		if b is StaticBody3D and b.collision_layer == 1 and w.objects[w.tri_obj[int(b.get_meta("start"))]].name == name:
			b.collision_layer = 9


## Loses its speed for no reason once it is past x = 0.
class Sulk extends SkaterSim:
	func _tick_ride(i: SimInput, dt: float) -> void:
		super._tick_ride(i, dt)
		if pos.x > 0.0 and vel.length() > 2.6:
			vel *= 0.2


## Jumps 6 cm to the side every so often, and says nothing.
class Twitch extends SkaterSim:
	var loud := false
	func _tick_ride(i: SimInput, dt: float) -> void:
		super._tick_ride(i, dt)
		if ticks % 30 == 0:
			pos += right() * 0.06
			if loud:
				emit("hop")


## Will not move.
class Glue extends SkaterSim:
	func _tick_ride(_i: SimInput, _dt: float) -> void:
		vel = Vector3.ZERO


## The wheels find nothing exactly on z = 0.
class Crack extends SkaterSim:
	func _tick_ride(i: SimInput, dt: float) -> void:
		super._tick_ride(i, dt)
		if state == S.RIDE and ticks % 12 == 0 and absf(pos.z) < 1e-5:
			_launch_roll()
	func _launch_roll() -> void:
		state = S.AIR
		air_t = 0.0
		emit("roll_off")


## Falls over for no reason.
class Faint extends SkaterSim:
	var says := "Hit the wall"
	func _tick_ride(i: SimInput, dt: float) -> void:
		super._tick_ride(i, dt)
		if ticks == 20 and state == S.RIDE:
			_bail(says)


## Locks on to whatever edge comes, LOCK or no LOCK.
class Grabby extends SkaterSim:
	func _lock_on() -> bool:
		return state == S.AIR or super._lock_on()


func _world(s: Synth):
	for c in holder.get_children():
		c.free()                        # the last made-up world: two in one place are walls inside walls
	var w = s.world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	return w


func _lot(size := 12.0) -> Synth:
	var s := Synth.new()
	s.part("floor")
	s.floor_(-size, -size, size, size)
	return s


func _checks(r: Dictionary) -> Dictionary:
	var out := {}
	for k in r.faults:
		var f: Dictionary = r.faults[k]
		out[f.check] = int(out.get(f.check, 0)) + int(f.n)
	return out


func _drive_all(w, sim: SkaterSim = null, only := "", within := 6.0, every := 1) -> Dictionary:
	var s := Surfaces.new()
	s.setup(w, sim)
	var k := 0
	for p in w.patches():
		if (only == "" or w.objects[p.o].name == only) and Vector2(p.p.x, p.p.z).length() < within:
			k += 1
			if k % every == 0:
				s.do_patch(p)
	return s.result()


func test_made_faces_are_wound_outwards_and_inside_is_inside() -> void:
	var s := _lot()
	s.part("block")
	s.box(Vector3(-1, -0.05, -1), Vector3(1, 2, 1))
	s.part("bar")
	s.bar(Vector3(4, 0.5, 0), Vector3(8, 0.5, 0), 0.15)
	var w = await _world(s)
	check(w.inside(Vector3(0, 1, 0)), "inside the block")
	check(w.inside(Vector3(6, 0.5, 0)), "inside the bar")
	check(w.inside(Vector3(5, -0.4, 5)), "under the floor")
	check(w.inside(Vector3(0, -0.5, 0)) or w.below_world(Vector3(0, -0.5, 0)), "under the floor under the block")
	for p in [Vector3(0, 2.1, 0), Vector3(3, 0.1, 0), Vector3(5, 3, 5), Vector3(6, 0.8, 0), Vector3(6, 0.2, 0), Vector3(1.02, 0.5, 0), Vector3(20, 1, 0)]:
		check(not w.inside(p), "not inside at %s" % p)
	check(w.below_world(Vector3(0, -5, 0)), "below the world")
	check(not w.below_world(Vector3(0, 0, 5)), "on the floor is not below the world")


func test_a_roof_of_one_sheet_is_not_being_inside() -> void:
	var s := _lot()
	s.part("roof")
	s.floor_(-12, -12, 12, 12, 4.0)
	var w = await _world(s)
	check(not w.inside(Vector3(2, 1, 2)), "a room under a one-sheet roof is open air")


func test_every_triangle_is_in_a_patch_of_about_a_square_metre() -> void:
	var s := _lot(10.0)
	s.part("block")
	s.box(Vector3(-1, -0.05, -1), Vector3(1, 2, 1))
	s.part("ramp")
	s.quarter_x(4.0, -2.0, 2.0, 2.0, 84.0)
	var w = await _world(s)
	var ps: Array = w.patches()
	var area := 0.0
	var seen := {}
	for p in ps:
		area += p.a
		check(p.a < 2.1, "patch of %.2f m2" % p.a)
		seen[p.o] = true
	var all := 0.0
	for k in w.tris.size() / 3:
		all += (w.tris[k * 3 + 1] - w.tris[k * 3]).cross(w.tris[k * 3 + 2] - w.tris[k * 3]).length() * 0.5
	near(area, all, 0.01 * all, "patches add up to the whole area")
	check(seen.size() == 3, "every object has patches")
	between(ps.size(), all * 0.8, all * 2.5, "number of patches for %.0f m2" % all)
	info["patches"] = ps.size()
	info["area"] = snappedf(all, 0.1)


func test_a_sound_lot_has_no_faults() -> void:
	var s := _lot(30.0)
	s.part("wall", "brick")
	s.box(Vector3(-4, -0.05, -5), Vector3(4, 3, -4.5))
	var w = await _world(s)
	var r := _drive_all(w, null, "wall")
	var c := _checks(r)
	for k in r.faults:
		if OS.has_environment("SHOW"):
			print(k, " ", r.faults[k].n, " ", JSON.stringify(r.faults[k].examples[0]).substr(0, 900))
	for k in ["through board", "through body", "through legs", "inside", "below", "stopped", "stuck", "lock unasked", "went up a kerb", "turned at once", "turned in passing", "swallowed lip", "lost the ground", "held up", "hang"]:
		check(not c.has(k), "a plain wall: %s %s" % [k, c.get(k, 0)])
	check(r.reached > 20, "patches of the wall reached: %d of %d" % [r.reached, r.patches])
	info["runs"] = r.runs
	info["missed"] = r.missed.size()
	info["checks"] = c


## Every third flight at a patch is one in the middle of an ollie, whose legs bring the board up or put it down: it gets where it
## was sent as the others do, nothing is wrong with a sound lot, and the same start once more is the same flight to the last bit.
func test_some_flights_are_in_the_middle_of_an_ollie() -> void:
	var made := _lot(30.0)
	made.part("wall", "brick")
	made.box(Vector3(-4, -0.05, -5), Vector3(4, 3, -4.5))
	var w = await _world(made)
	var s := Surfaces.new()
	s.setup(w)
	for p in w.patches():
		if w.objects[p.o].name == "wall" or (Vector2(p.p.x, p.p.z).length() < 3.0 and int(p.i) % 2 == 0):
			s.do_patch(p)
	var n := {"air": 0, "ollie": 0}
	for k: String in s.runs:
		for q: String in n:
			if k.begins_with(q + " "):
				n[q] += int(s.runs[k])
	info["flights"] = n
	check(int(n.ollie) > 100 and int(n.ollie) * 3 > int(n.air), "ollies among the flights: %s" % [n])
	var c := _checks(s.result())
	for k in ["through board", "through body", "through legs", "inside", "below", "stopped", "stuck", "lock unasked", "went up a kerb", "turned at once", "turned in passing", "swallowed lip", "lost the ground", "held up", "hang"]:
		check(not c.has(k), "a plain wall: %s %s" % [k, c.get(k, 0)])
	check(s.patches_reached >= s.patches_done - s.patches_missed.size(), "they get there: %d of %d, %d missed" % [s.patches_reached, s.patches_done, s.patches_missed.size()])
	var d = s.d
	var j := SkaterSim.jump_of(4.2)
	for share: float in [0.0, 0.3, 0.7]:
		var legs := Vector3(share * j.y, j.y, j.z)
		d.start_air(Vector3(0, 3, 12), Vector3(4, 1.5, 0), Vector3.RIGHT, 3, legs, 4.2)
		var sees := [d.sim.takeoff_vel, d.sim.roll_vel, d.sim.land_t, d.sim.land_pos, d.sim.pop_v]
		var most := 0.0
		for k in 60:
			d.tick()
			if d.sim.state == SkaterSim.S.AIR:
				most = maxf(most, absf(d.sim.pos.y - (3.0 + 1.5 * (k + 1) / 120.0 - 9.81 / 28800.0 * (k + 1) * (k + 2) + d.legs_by(k + 1, legs))))
		var end := [d.sim.pos, d.sim.vel, d.sim.state, d.sim.legs_t]
		d.start_again(d.t0.duplicate())
		check(share == 0.0 or sees == [d.sim.takeoff_vel, d.sim.roll_vel, d.sim.land_t, d.sim.land_pos, d.sim.pop_v], "begun again it knows what it knew: %s, now %s" % [sees, [d.sim.takeoff_vel, d.sim.roll_vel, d.sim.land_t, d.sim.land_pos, d.sim.pop_v]])
		for k in 60:
			d.tick()
		check(end == [d.sim.pos, d.sim.vel, d.sim.state, d.sim.legs_t], "the same again: %s and %s" % [end, [d.sim.pos, d.sim.vel, d.sim.state, d.sim.legs_t]])
		check(most < 0.002, "the board is where legs have it: %.4f m off (share %.1f)" % [most, share])


func test_a_wall_with_a_hole_is_passable() -> void:
	var s := _lot(40.0)
	s.part("wall", "brick")
	# a hollow wall whose front (+z side) has a hole 1.4 m wide and 1.8 m tall
	s.box(Vector3(-4, -0.05, -5.5), Vector3(4, 3, -4.5), ["zp"])
	var z := -4.5
	for q in [[-4.0, -0.7, -0.05, 3.0], [0.7, 4.0, -0.05, 3.0], [-0.7, 0.7, 1.8, 3.0]]:
		s.quad(Vector3(q[0], q[2], z), Vector3(q[1], q[2], z), Vector3(q[1], q[3], z), Vector3(q[0], q[3], z))
	var w = await _world(s)
	var sf := Surfaces.new()
	sf.setup(w)
	var n := 0
	for b in w.borders():
		if w.objects[b.o].name == "wall":
			sf.do_border(b)
			n += 1
	check(n >= 4, "the rim of the hole is an open border: %d" % n)
	var c := _checks(sf.result())
	check(int(c.get("inside", 0)) + int(c.get("through body", 0)) + int(c.get("through legs", 0)) > 10, "a skater can get into the wall through the hole: %s" % [c])
	info["borders"] = n
	info["checks"] = c


func test_a_whole_wall_has_no_hole() -> void:
	var s := _lot(40.0)
	s.part("wall", "brick")
	s.box(Vector3(-4, -0.05, -5.5), Vector3(4, 3, -4.5))
	var w = await _world(s)
	var n := 0
	for b in w.borders():
		if w.objects[b.o].name == "wall":
			n += 1
	check(n == 0, "a closed box has no open border, got %d" % n)
	# a wall built of two sheets that only touch has a border, and nothing gets through it
	var s2 := _lot(40.0)
	s2.part("wall", "brick")
	s2.box(Vector3(-4, -0.05, -5.5), Vector3(0, 3, -4.5), ["xp"])
	s2.box(Vector3(0, -0.05, -5.5), Vector3(4, 3, -4.5), ["xn"])
	s2.part("wall2", "brick")
	s2.box(Vector3(0, -0.05, 4.5), Vector3(3.0, 2, 5.5), ["zn"])
	s2.quad(Vector3(0, -0.05, 4.5), Vector3(0, 1, 4.5), Vector3(3, 1, 4.5), Vector3(3, -0.05, 4.5))
	s2.quad(Vector3(0, 1, 4.5), Vector3(0, 2, 4.5), Vector3(1.5, 2, 4.5), Vector3(1.5, 1, 4.5))
	s2.quad(Vector3(1.5, 1, 4.5), Vector3(1.5, 2, 4.5), Vector3(3, 2, 4.5), Vector3(3, 1, 4.5))
	var w2 = await _world(s2)
	var sf := Surfaces.new()
	sf.setup(w2)
	var m := 0
	for b in w2.borders():
		if w2.objects[b.o].name.begins_with("wall"):
			sf.do_border(b)
			m += 1
	var c := _checks(sf.result())
	for k in ["inside", "below", "through board", "through body", "through legs"]:
		check(not c.has(k), "a wall joined at a seam: %s %s" % [k, c.get(k, 0)])
	info["seams"] = m
	info["checks"] = c


func test_a_ghost_is_seen_going_through() -> void:
	var s := _lot(40.0)
	s.part("wall", "brick")
	s.box(Vector3(-4, -0.05, -5), Vector3(4, 3, -4.5))
	var w = await _world(s)
	_ghost_sees(w, "floor")
	var r := _drive_all(w, Ghost.new(), "wall")
	var c := _checks(r)
	check(int(c.get("through board", 0)) > 20 and int(c.get("through body", 0)) > 20, "a ghost goes through the wall: %s" % [c])
	_ghost_sees(w, "wall")
	for q in w.node.get_children():
		if q is StaticBody3D and w.objects[w.tri_obj[int(q.get_meta("start"))]].name == "floor" and q.collision_layer == 9:
			q.collision_layer = 1
	r = _drive_all(w, Ghost.new(), "floor", 5.0, 3)
	c = _checks(r)
	check(int(c.get("through board", 0)) > 50, "a ghost falls through the floor: %s" % [c])
	check(int(c.get("inside", 0)) + int(c.get("below", 0)) > 50, "and ends below it: %s" % [c])
	info["checks"] = c


## Goes through what he comes at straight on in the air, and through nothing else.
class HeadOn extends SkaterSim:
	var full: WorldQuery
	var thin: WorldQuery
	var through := false
	func setup(q: WorldQuery, e: EdgeSet) -> void:
		full = q
		thin = WorldQuery.new((Engine.get_main_loop() as SceneTree).root.get_world_3d(), 8)
		super.setup(q, e)
	func tick(i: SimInput, dt: float) -> void:
		if state == S.AIR and not through and full.ray(pos + up * 0.9, pos + up * 0.9 + vel.normalized() * 0.8) and absf(full.hit_n.y) < 0.3:
			through = full.hit_n.dot(-Vector3(vel.x, 0, vel.z).normalized()) > cos(deg_to_rad(20.0))
		wq = thin if through else full
		super.tick(i, dt)
	func reset(p: Vector3, f: Vector3, speed := 0.0, seed_ := 1) -> void:
		through = false
		super.reset(p, f, speed, seed_)


func test_what_was_driven_at_and_from_which_angle_is_on_record() -> void:
	var s := _lot(40.0)
	s.part("wall", "brick", 3)
	s.box(Vector3(-4, -0.05, -5), Vector3(4, 3, -4.5))
	s.part("post", "steel")
	s.box(Vector3(2, 0, 2), Vector3(2.2, 2, 2.2))
	var w = await _world(s)
	w.meta = {"groups": {"3": {"name": "Long Wall", "zone": "lot", "kind": "wall"}}}
	_ghost_sees(w, "floor")
	var r := _drive_all(w, HeadOn.new(), "", 6.0, 2)
	var by: Dictionary = r.by
	check(by.has("3 Long Wall") and by.has("lot/post") and by.has("lot/floor"), "an obstacle by its number and name, other things by what they are called: %s" % [by.keys()])
	var n := 0
	var bad := {}
	for thing: String in by:
		for a: String in by[thing]:
			var q := Surfaces.cell(by[thing][a])
			n += int(q[0])
			for c: String in q[1]:
				check(int(q[1][c]) <= int(q[0]), "%s %s: %s" % [thing, a, q])
				bad[c] = int(bad.get(c, 0)) + int(q[1][c])
	var all := 0
	for k in r.runs:
		all += int(r.runs[k])
	check(n == all - int(r.outside_runs) and n > 500, "every run that is judged is in one of them: %d of %d" % [n, all])
	for c in r.failed:
		var m := 0
		for k in r.failed[c]:
			m += int(r.failed[c][k])
		check(m == int(bad.get(c, 0)), "%s: %d runs, %d in the table" % [c, m, bad.get(c, 0)])
	var wall: Dictionary = by.get("3 Long Wall", {})
	for a: String in ["air 0", "air 45", "air -45", "air 70", "air -70", "roll at 0", "roll at 45", "roll at -45", "roll at 70", "roll at -70"]:
		var q := Surfaces.cell(wall.get(a, 0))
		check(int(q[0]) > 5, "driven at %s: %s" % [a, q])
		check((int(q[1].get("through body", 0)) > 5) == (a == "air 0"), "through it straight on and no other way: %s %s" % [a, q])
	info["runs, cells"] = [n, wall.size()]


func test_a_knee_high_bar_ridden_through_is_seen() -> void:
	var s := _lot(40.0)
	s.part("bar", "steel", 3)
	s.bar(Vector3(-3, 0.36, 0), Vector3(3, 0.36, 0), 0.03)
	var w = await _world(s)
	_ghost_sees(w, "floor")
	var r := _drive_all(w, Ghost.new(), "bar")
	var c := _checks(r)
	check(int(c.get("through legs", 0)) > 20, "riding through a bar at 36 cm: %s" % [c])
	info["checks"] = c
	info["runs"] = r.runs


## Comes up to a wall at 7 m/s and stops with his middle a few millimetres from it, or goes on.
class Comes extends SkaterSim:
	var to := -0.003
	func tick(_i: SimInput, dt: float) -> void:
		events.clear()
		time += dt
		ticks += 1
		pos.x = minf(pos.x + 0.058, to)
		vel = Vector3(7, 0, 0)


## Who comes to a face and no further has not been through it, however near his middle comes (A, Nov 27: Retaining Wall Ledge, the line of his legs 1 mm from it and a centimetre beyond
## where it ended); it is told as a graze. Who goes on is told as through.
func test_legs_that_come_to_a_face_and_no_further_have_not_been_through_it() -> void:
	var s := _lot(40.0)
	s.part("wall", "brick")
	s.box(Vector3(0.0, -0.05, -5), Vector3(0.3, 3, 5))
	var w = await _world(s)
	for q: Array in [["3 mm from it", -0.003, false], ["1 mm from it", -0.001, false], ["2 cm into it", 0.02, true], ["through it", 0.60, true]]:
		var t := Comes.new()
		t.to = q[1]
		var d := Driver.new()
		d.setup(w, t)
		d.start_ride(Vector3(-0.35, 0, 0), Vector3.UP, Vector3(1, 0, 0), 7.0)
		for k in 14:
			d.tick()
		var c := {}
		for f in d.found:
			c[f.check] = int(c.get(f.check, 0)) + 1
		info[q[0]] = c
		check(c.has("through legs") == bool(q[2]), "%s: %s" % [q[0], c])


func test_a_stop_without_a_cause_is_seen() -> void:
	var w = await _world(_lot(40.0))
	var c := _checks(_drive_all(w, Sulk.new(), "floor", 5.0, 3))
	check(int(c.get("stopped", 0)) > 20, "stops for no reason: %s" % [c])


func test_a_fall_without_a_cause_is_seen() -> void:
	var w = await _world(_lot(40.0))
	# (whatever the fall is called after)
	for says: String in ["Hit the wall", "Hit the post", "Caught the ledge", "Clipped the block", "Ran into the rail", "Hung up on the steps", "Fell down the stairs", "Came down on the stairs"]:
		var f := Faint.new()
		f.says = says
		var c := _checks(_drive_all(w, f, "floor", 4.0, 3))
		check(int(c.get("stopped", 0)) > 20, "falls for no reason, '%s': %s" % [says, c])


## Turns by forty-five degrees once, and says nothing.
class Veer extends SkaterSim:
	func _tick_ride(i: SimInput, dt: float) -> void:
		super._tick_ride(i, dt)
		if ticks == 20 and state == S.RIDE:
			vel = vel.rotated(up, deg_to_rad(45.0))
			fwd = fwd.rotated(up, deg_to_rad(45.0))


## Is knocked, and turns by forty-five degrees so many ticks after that.
class Reels extends SkaterSim:
	var after := 1
	var knocked := false
	func reset(p: Vector3, f: Vector3, speed := 0.0, seed_ := 1) -> void:
		knocked = false
		super.reset(p, f, speed, seed_)
	func _tick_ride(i: SimInput, dt: float) -> void:
		super._tick_ride(i, dt)
		if ticks == 20 and state == S.RIDE:
			knocked = true
			stumble_t = 0.5
			emit("stumble", {"why": "Knocked the wall"})
		if ticks == 20 + after and state == S.RIDE and knocked:
			vel = vel.rotated(up, deg_to_rad(45.0))


## (what has knocked him goes on turning him in the next tick: that is one knock)
func test_a_turn_belongs_to_the_knock_before_it_for_a_moment_only() -> void:
	var w = await _world(_lot(40.0))
	for after: int in [0, 1, 4, 24]:
		var r := Reels.new()
		r.after = after
		var n := int(_checks(_drive_all(w, r, "floor", 4.0, 3)).get("turned at once", 0))
		info[after] = n
		check(n == 0 if after < 10 else n > 20, "%d ticks after it: %d" % [after, n])


## Is turned by so many degrees over so many ticks, and says nothing (or says so in the middle of it).
class Bends extends SkaterSim:
	var over := 12
	var deg := 45.0
	var says := -1
	func _tick_ride(i: SimInput, dt: float) -> void:
		super._tick_ride(i, dt)
		if ticks >= 20 and ticks < 20 + over and state == S.RIDE:
			vel = vel.rotated(up, deg_to_rad(deg / over))
			fwd = fwd.rotated(up, deg_to_rad(deg / over))
			if ticks - 20 == says:
				stumble_t = 0.5
				emit("stumble", {"why": "Knocked the post"})


## A turn that takes a dozen ticks is seen by whoever looks at it as well as one that takes one.
func test_a_turn_over_a_quarter_of_a_second_is_seen() -> void:
	var w = await _world(_lot(40.0))
	for q: Array in [[6, 45.0, -1, true], [12, 45.0, -1, true], [12, -45.0, -1, true], [28, 50.0, -1, true], [3, 60.0, -1, true],
			# a wide bend is none, nor is a small one; and one in the middle of which he is knocked belongs to the knock, if it is over by then
			[60, 45.0, -1, false], [12, 28.0, -1, false], [5, 45.0, 2, false]]:
		var b := Bends.new()
		b.over = q[0]
		b.deg = q[1]
		b.says = q[2]
		var d := Driver.new()
		d.setup(w, b)
		var n := 0
		for k in 8:
			var a := deg_to_rad(45.0 * k)
			d.start_ride(Vector3.ZERO, Vector3.UP, Vector3(sin(a), 0, cos(a)), 4.0 + 0.7 * k)
			d.run(100, "neutral", 120)
			n += int(d.found.any(func(f): return f.check in ["turned in passing", "turned at once"]))
		info["%d ticks, %.0f degrees, knocked %d" % [q[0], q[1], q[2]]] = n
		check(n == (8 if q[3] else 0), "%s: seen in %d of 8" % [q, n])
	# slowly he may be turned round by anything (that is how he gets away from a wall)
	var slow := Bends.new()
	var e := Driver.new()
	e.setup(w, slow)
	e.start_ride(Vector3.ZERO, Vector3.UP, Vector3.FORWARD, 2.0)
	e.run(100, "neutral", 120)
	check(e.found.is_empty(), "at a walk: %s" % [e.found])


## Hands turn him as much as they like, and so do banks; a landing a little askew comes straight by itself.
func test_whoever_steers_is_not_turned_by_anything() -> void:
	var s := _lot(60.0)
	s.part("bank", "concrete")
	s.slope_x(20.0, 23.0, -10.0, 10.0, 0.0, 1.4)
	s.quad(Vector3(23.0, 1.4, -10.0), Vector3(23.0, 1.4, 10.0), Vector3(28.0, 1.4, 10.0), Vector3(28.0, 1.4, -10.0))
	var w = await _world(s)
	var d := Driver.new()
	d.setup(w)
	var n := 0
	var most := 0.0
	for v: float in [3.2, 4.5, 6.5, 9.0]:
		for x: float in [1.0, -1.0, 0.5]:
			for let: int in [0, 20, 60]:
				d.start_ride(Vector3(-20, 0, 0), Vector3.UP, Vector3.FORWARD, v)
				var f0 := d.sim.vel
				for t in 160:
					d.inp.x = x if let == 0 or t < let else 0.0
					d.tick()
				most = maxf(most, rad_to_deg(f0.angle_to(d.sim.vel)))
				n += 1
				check(d.found.is_empty(), "stick at %.1f for %d at %.1f m/s: %s" % [x, let, v, d.found])
	# up a bank at a slant and down again
	for v: float in [3.5, 5.0, 7.0]:
		for deg: float in [20.0, 45.0, 70.0]:
			var a := deg_to_rad(deg)
			var dir := Vector3(cos(a), 0, sin(a))
			d.start_ride(Vector3(20.0, 0, -2.0) - dir * 3.0, Vector3.UP, dir, v)
			d.run(200, "neutral", 120)
			n += 1
			check(not d.found.any(func(f): return f.check == "turned in passing"), "up a bank at %.0f degrees, %.1f m/s: %s" % [deg, v, d.found])
	# down out of a jump, the board askew
	for deg: float in [10.0, 25.0, 40.0]:
		for v: float in [4.0, 6.0, 8.0]:
			d.start_air(Vector3(-10, 0.5, 0), Vector3(0, 0.5, -v), Vector3(sin(deg_to_rad(deg)), 0, -cos(deg_to_rad(deg))))
			d.run(160, "neutral", 120)
			n += 1
			check(not d.found.any(func(f): return f.check == "turned in passing"), "down %.0f degrees askew at %.1f m/s: %s" % [deg, v, d.found])
	info["runs, most degrees by hand"] = [n, most]
	check(most > 60.0, "he does turn: %.0f" % most)


## Nothing turns somebody who rolls fast by much, at once or in passing, but he is knocked by it.
func test_a_turn_without_a_flinch_is_seen() -> void:
	var s := _lot(40.0)
	var w = await _world(s)
	var c := _checks(_drive_all(w, Veer.new(), "floor", 4.0, 3))
	check(int(c.get("turned at once", 0)) > 20, "a turn out of nothing: %s" % [c])
	s = _lot(40.0)
	s.part("posts", "steel")
	for k in 4:
		var half := [0.05, 0.08, 0.05, 0.08]
		s.box(Vector3(-20.0 + 4.0 * k - half[k], -0.05, -half[k]), Vector3(-20.0 + 4.0 * k + half[k], 1.1, half[k]))
	s.part("block", "granite")
	s.box(Vector3(2, -0.05, -3), Vector3(6, 0.42, 3))
	s.part("wall", "concrete")
	s.box(Vector3(14, -0.05, -3), Vector3(16, 3.0, 3))
	s.part("pier", "concrete")
	s.tube(Vector3(22, -0.05, 0), Vector3(22, 3.0, 0), 0.5, 24)
	s.part("bollard", "steel")
	s.tube(Vector3(28, -0.05, 0), Vector3(28, 0.9, 0), 0.15, 12)
	w = await _world(s)
	# (the same things, and somebody who feels nothing of them)
	var n := {}
	for who: String in ["real", "numb"]:
		var d := Driver.new()
		d.setup(w, Numb.new() if who == "numb" else null)
		d.keep_events = true
		var met := {}
		var seen := {}
		var runs := 0
		for q: Array in [["post 0.10", -20.0, 0.0], ["post 0.16", -16.0, 0.0], ["block, its side", 2.0, 3.0], ["block, its end", 6.0, 3.0], ["block, its face", 4.0, 3.0], ["wall, its corner", 14.0, 3.0], ["wall", 15.0, 3.0], ["pier", 21.5, 0.0], ["pier, its middle", 22.0, 0.5], ["bollard", 28.0, 0.0]]:
			for off in 31:
				if who == "numb" and off % 5 != 0:
					continue
				for v: float in [3.5, 5.0, 7.0, 9.0]:
					for deg: float in [0.0, 7.0, 15.0, 22.5, 35.0, -35.0, 65.0]:
						var a := deg_to_rad(deg)
						var dir := Vector3(sin(a), 0, -cos(a))
						d.start_ride(Vector3(q[1] - 0.30 + 0.02 * off, 0, q[2]) - dir * 1.6, Vector3.UP, dir, v)
						d.events = []
						d.run(70, "neutral", 120)
						runs += 1
						for e: Array in d.events:
							if e[1].e in ["stumble", "bail", "bump"]:
								var k := String(e[1].get("why", e[1].e))
								met[k] = int(met.get(k, 0)) + 1
						for f in d.found:
							if f.check in ["turned at once", "turned in passing"]:
								var k := "%s: %s" % [q[0], f.check]
								if not seen.has(k):
									seen[k] = [0, 0.0, ""]
								seen[k][0] += 1
								if float(f.by) > float(seen[k][1]):
									seen[k][1] = f.by
									seen[k][2] = "from %.2f, %.1f m/s, %.0f degrees, tick %d" % [q[1] - 0.30 + 0.02 * off, v, deg, f.tick]
		n[who] = [runs, met, seen]
	info["runs, what they met, where they were turned (times, most, for example)"] = n
	check(n.real[1].size() >= 3, "they do meet things: %s" % [n.real[1]])
	check(n.real[2].is_empty(), "turned and not knocked: %s" % [n.real[2]])
	check(n.numb[2].size() >= 5, "whoever feels nothing is found out: %s" % [n.numb[2].keys()])


## Is never knocked by what he runs along or into.
class Numb extends SkaterSim:
	func _stumble(_why: String) -> void:
		pass
	func _bail(_why: String, _into := Vector3.ZERO) -> void:
		pass


## Goes up every kerb there is, with his knees straight.
class Climber extends SkaterSim:
	func _tick_ride(i: SimInput, dt: float) -> void:
		var m := vel.normalized() * 0.42
		if state == S.RIDE and wq.ray(pos + up * 0.06, pos + up * 0.06 + m) and not wq.ray(pos + up * 0.25, pos + up * 0.25 + m):
			_hop_up(0.15)
		super._tick_ride(i, dt)


func test_a_kerb_gone_up_by_itself_is_seen() -> void:
	var s := _lot(40.0)
	s.part("kerb", "concrete")
	s.box(Vector3(-30, -1.0, -20.0), Vector3(30, 0.15, -4.0))
	var w = await _world(s)
	var n := {}
	for who: String in ["climber", "real, upright", "real, crouched", "real, jumps at it"]:
		var d := Driver.new()
		d.setup(w, Climber.new() if who == "climber" else null)
		d.keep_events = true
		n[who] = [0, 0, 0]
		for v: float in [1.5, 2.2, 3.5, 5.0, 7.0]:
			for deg: float in [0.0, 20.0, -50.0, 70.0]:
				for x in 3:
					var a := deg_to_rad(deg)
					var dir := Vector3(sin(a), 0, -cos(a))
					d.start_ride(Vector3(-2.0 * x, 0, -4.0) - dir * (1.8 + 0.05 * x), Vector3.UP, dir, v)
					d.events = []
					d.inp.clear()
					d.inp.pop = who.ends_with("crouched")
					for k in 160:
						if who.ends_with("jumps at it"):
							# crouched, and lets go just before it
							d.inp.pop = (d.sim.pos.z + 4.0) > 0.30 + 0.02 * x
						d.tick()
						if d.bail != "":
							break
					n[who][0] += 1
					n[who][1] += int(d.events.any(func(e): return e[1].e == "hop"))
					var seen: bool = d.found.any(func(f): return f.check == "went up a kerb")
					n[who][2] += int(seen)
					if seen and who != "climber":
						check(false, "%s at %.1f m/s, %.0f degrees: %s" % [who, v, deg, d.found])
					# (however slanted: it is the whole speed that tells a walk from a ride)
					if who == "climber" and v > 3.0 and d.events.any(func(e): return e[1].e == "hop"):
						check(seen, "up it at %.1f m/s, %.0f degrees: %s" % [v, deg, d.events.map(func(e): return e[1].e)])
	check(n["real, crouched"][1] > 20 and n["climber"][2] >= 24, "%s" % [n])
	# along a kerb at his side, with a wall ahead: above a walk nobody steps up on to it, however slowly he comes nearer to it
	var s2 := _lot(40.0)
	s2.part("kerb", "concrete")
	s2.box(Vector3(-30, -1.0, -8.0), Vector3(30, 0.16, 0.0))
	s2.part("wall")
	s2.box(Vector3(2.0, -0.05, -3.0), Vector3(2.4, 1.0, 3.0))
	var w2 = await _world(s2)
	var e := Driver.new()
	e.setup(w2)
	e.keep_events = true
	for pop: bool in [false, true]:
		var key := "along one, crouched" if pop else "along one"
		n[key] = [0, 0, 0]
		for v: float in [3.5, 6.0, 9.5]:
			for q in 24:
				var dir := Vector3(0.989, 0, -0.149).normalized()
				e.start_ride(Vector3(-0.6, 0, 0.12 + 0.15 * (2.2 - 0.04 * q)), Vector3.UP, dir, v)
				e.events = []
				e.inp.clear()
				e.inp.pop = pop
				for k in 110:
					e.tick()
					if e.bail != "":
						break
				n[key][0] += 1
				for x: Array in e.events:
					if x[1].e == "hop":
						n[key][1] += 1
				for f in e.found:
					n[key][2] += int(f.check == "went up a kerb")
					check(f.check != "went up a kerb", "%s at %.1f m/s: %s" % [key, v, f])
	info["runs, hops, seen"] = n


## Kerbs met at a slant, with nothing held and pushing: nobody who rolls faster than a walk is ever on top of one that he has
## not jumped up on to, whether the sim calls it anything or not.
func test_nobody_comes_up_on_a_kerb_at_a_slant() -> void:
	var s := _lot(60.0)
	var hs := [0.058, 0.08, 0.15, 0.185]
	for i in hs.size():
		var x := -48.0 + 26.0 * i
		# (the one who comes up unseen sees the floors, the lower and the upper, and nothing that stands in his way)
		s.part("top", "concrete")
		s.floor_(x - 10.0, -20.0, x + 10.0, -4.0, hs[i])
		s.part("face", "concrete")
		s.quad(Vector3(x - 10.0, 0, -4.0), Vector3(x + 10.0, 0, -4.0), Vector3(x + 10.0, hs[i], -4.0), Vector3(x - 10.0, hs[i], -4.0))
	var w = await _world(s)
	_ghost_sees(w, "floor")
	_ghost_sees(w, "top")
	var n := {}
	for who: String in ["real", "comes up unseen"]:
		var d := Driver.new()
		d.setup(w, Ghost.new() if who != "real" else null)
		d.keep_events = true
		n[who] = {}
		for i in hs.size():
			var runs := 0
			var up := 0
			var told := 0
			for deg: float in [0.0, 45.0, 60.0, 75.0, 80.0]:
				for v: float in [2.2, 3.5, 5.0, 8.0]:
					for push: bool in [false, true]:
						var a := deg_to_rad(deg)
						var dir := Vector3(sin(a), 0, -cos(a))
						d.start_ride(Vector3(-53.0 + 26.0 * i, 0, -4.0 + 0.12 + 1.35 * cos(a)), Vector3.UP, dir, v)
						d.events = []
						d.inp.clear()
						var fast := false
						for k in 180:
							d.inp.push = push
							var sp := d.sim.vel.length()
							d.tick()
							if d.bail != "" or d.sim.pos.x > -39.0 + 26.0 * i:
								break
							if d.sim.state == SkaterSim.S.RIDE and d.sim.pos.z < -4.05 and d.sim.pos.y > hs[i] - 0.02:
								fast = sp > 2.8
								break
						runs += 1
						var seen: bool = d.found.any(func(f): return f.check == "went up a kerb")
						up += int(fast)
						told += int(fast and seen)
						if who == "real":
							check(not fast and not seen, "up on %.3f at %.0f degrees, %.1f m/s, push %s: %s, %s" % [hs[i], deg, v, push, d.events.map(func(e): return e[1].e), d.found])
			n[who][hs[i]] = [runs, up, told]
			check(told == up, "%s, %.3f: %d times up there, seen %d times" % [who, hs[i], up, told])
			# (the two higher ones his wheels catch on, seen or not)
			if who != "real" and hs[i] < 0.1:
				check(up == runs, "he does get up there: %s" % [n[who]])
	info["runs, up there above a walk, and told so"] = n


## Kerbs trip people and stairs shake them off: both can be seen.
func test_kerbs_and_stairs_are_reasons() -> void:
	var s := _lot(40.0)
	var i := 0
	for h: float in [0.07, 0.15, 0.19]:
		s.part("kerb %.2f" % h, "concrete")
		s.box(Vector3(-30, -1.0, -8.0 - 10.0 * i), Vector3(-10, h, -4.0 - 10.0 * i))
		i += 1
	# ten steps of 15 cm, down from a landing
	s.part("stairs", "concrete")
	for k in 10:
		s.box(Vector3(10, -1.0, -10.0 + 0.34 * k), Vector3(30, 1.65 - 0.15 * k, -10.0 + 0.34 * (k + 1)))
	s.box(Vector3(10, -1.0, -30.0), Vector3(30, 1.65, -10.0))
	var w = await _world(s)
	var d := Driver.new()
	d.setup(w)
	d.keep_events = true
	var n := {}
	var runs: Array = []
	for k in 3:
		for v: float in [3.0, 4.5, 6.0, 8.0]:
			for deg: float in [0.0, 20.0, -50.0]:
				var a := deg_to_rad(deg)
				runs.append([Vector3(-20, 0, -4.0 - 10.0 * k) + Vector3(sin(a), 0, cos(a)) * 1.6, Vector3(-sin(a), 0, -cos(a)), v])
	for v: float in [2.0, 3.0, 4.5, 6.0, 8.0]:
		for deg: float in [0.0, 25.0]:
			runs.append([Vector3(20, 1.65, -13.0), Vector3(sin(deg_to_rad(deg)), 0, cos(deg_to_rad(deg))), v])
	for q: Array in runs:
		d.start_ride(q[0], Vector3.UP, q[1], q[2])
		d.events = []
		d.run(240, "neutral", 120)
		for e: Array in d.events:
			if e[1].e in ["stumble", "bail"]:
				n[e[1].why] = int(n.get(e[1].why, 0)) + 1
		for f in d.found:
			check(f.check != "stopped", "from %s along %s at %.1f: %s" % [q[0], q[1], q[2], f])
	info["fell and stumbled"] = n
	check(n.size() >= 2 and n.keys().any(func(x): return String(x).contains("stairs")), "they do trip people: %s" % [n])


func test_a_lock_nobody_asked_for_is_seen() -> void:
	var s := _lot(40.0)
	s.part("ledge", "granite", 4)
	s.box(Vector3(-4, -0.05, -0.6), Vector3(4, 0.4, 0.6))
	s.group = 4
	s.edge([Vector3(-4, 0.4, 0.6), Vector3(4, 0.4, 0.6)], Vector3(0, 0, 1), "ledge")
	var w = await _world(s)
	var n := [0, 0]
	for i in 2:
		var d := Driver.new()
		d.setup(w, Grabby.new() if i == 0 else null)
		for held: String in ["never", "long ago", "until just now", "now"]:
			var seen := 0
			for k in 6:
				# down on to the edge, a little slanted
				d.start_air(Vector3(-2.0 + k * 0.3, 1.05, 0.60), Vector3(5.0, -1.6, 0.0), Vector3(1, 0, 0))
				var locked := false
				for t in 60:
					d.inp.lock = held == "now" or held == "until just now" and t < 20 or held == "long ago" and t < 3
					d.tick()
					if d.sim.state == SkaterSim.S.GRIND and not locked:
						locked = true
						n[i] += 1
						# (the last of it, so that it lies within a tenth of a second of the lock)
						if held == "until just now":
							check(t >= 20, "let go before the lock: %d" % t)
				for f in d.found:
					seen += int(f.check == "lock unasked")
			if i == 0 and held in ["never", "long ago"]:
				check(seen >= 4, "LOCK %s: seen %d of 6" % [held, seen])
			else:
				check(seen == 0, "LOCK %s, %s: seen %d" % [held, "grabby" if i == 0 else "real", seen])
	info["locked, grabby and real"] = n
	check(n[0] > 12 and n[1] >= 4, "they do lock: %s" % [n])


## Hops at walls, LOCK or no LOCK.
class Leaps extends SkaterSim:
	func _tick_ride(i: SimInput, dt: float) -> void:
		super._tick_ride(i, dt)
		if state == S.RIDE and vel.length() > 3.0 and wq.ray(pos + up * 0.5, pos + up * 0.5 + vel * 0.25) and absf(wq.hit_n.y) < 0.2:
			vel.y = 2.5
			emit("hop", {"h": 0.3, "wall": true})
			_to_air("hop")


func test_a_hop_on_to_a_wall_is_asked_for_by_LOCK() -> void:
	var s := _lot(40.0)
	s.part("wall", "concrete")
	s.box(Vector3(-20, -0.05, -5), Vector3(20, 3.0, -4))
	var w = await _world(s)
	var n := {}
	for who: String in ["real", "leaps"]:
		for lock: bool in [false, true]:
			var d := Driver.new()
			d.setup(w, Leaps.new() if who == "leaps" else null)
			d.keep_events = true
			var hops := 0
			var seen := 0
			for deg: float in [20.0, 35.0, 50.0]:
				for v: float in [4.0, 5.5, 7.0]:
					var a := deg_to_rad(deg)
					var dir := Vector3(cos(a), 0, -sin(a))
					d.start_ride(Vector3(-2, 0, -4.0) - dir * (1.4 / sin(a)), Vector3.UP, dir, v)
					d.events = []
					for k in 120:
						d.inp.lock = lock
						d.tick()
						if d.bail != "":
							break
					hops += int(d.events.any(func(e): return e[1].e == "hop"))
					seen += int(d.found.any(func(f): return f.check == "lock unasked"))
					check(not d.found.any(func(f): return f.check == "went up a kerb"), "a wall is no kerb: %s" % [d.found])
			n["%s, LOCK %s" % [who, lock]] = [hops, seen]
	info["hops, seen"] = n
	check(n["leaps, LOCK false"][0] >= 8 and n["leaps, LOCK false"][1] == n["leaps, LOCK false"][0], "a hop on to a wall that nobody asked for: %s" % [n])
	check(n["leaps, LOCK true"][1] == 0 and n["real, LOCK true"][0] >= 2 and n["real, LOCK true"][1] == 0 and n["real, LOCK false"][0] == 0, "and one that somebody has asked for: %s" % [n])


func test_a_jump_nobody_announced_is_seen() -> void:
	var w = await _world(_lot(40.0))
	var c := _checks(_drive_all(w, Twitch.new(), "floor", 4.0, 3))
	check(int(c.get("jump", 0)) > 20, "twitches: %s" % [c])
	var t := Twitch.new()
	t.loud = true
	c = _checks(_drive_all(w, t, "floor", 4.0, 3))
	check(int(c.get("jump", 0)) == 0, "an announced jump is not a fault: %s" % [c])


func test_being_stuck_is_seen_and_a_wall_in_front_is_not_stuck() -> void:
	var s := _lot(40.0)
	s.part("wall", "brick")
	s.box(Vector3(-5, -0.05, -5.5), Vector3(5, 3, -5.0))
	var w = await _world(s)
	var c := _checks(_drive_all(w, Glue.new(), "floor", 5.0, 3))
	check(int(c.get("stuck", 0)) > 20, "glued: %s" % [c])
	var sf := Surfaces.new()
	sf.setup(w, Glue.new())
	sf._stuck(Vector3(0, 0, -4.7), Vector3.UP, Vector3(0, 0, -1), 0.0, {"i": 0, "o": 0})
	c = _checks(sf.result())
	check(not c.has("stuck"), "facing a wall is not stuck: %s" % [c])
	sf.clear()
	sf.setup(w)
	sf._stuck(Vector3(0, 0, 0), Vector3.UP, Vector3(0, 0, -1), 0.0, {"i": 0, "o": 0})
	c = _checks(sf.result())
	check(not c.has("stuck"), "the real skater rolls away: %s" % [c])


func test_buried_and_facing_patches_are_listed_with_the_reason() -> void:
	var s := _lot(40.0)
	s.part("block")
	s.box(Vector3(-1, -0.5, -1), Vector3(1, 1, 1))
	s.part("twin")
	s.box(Vector3(1.2, -0.5, -1), Vector3(3, 1, 1))
	var w = await _world(s)
	var r := _drive_all(w, null, "", 5.0)
	var buried := 0
	var facing := 0
	for m in r.missed:
		for k: String in m.reasons:
			if k.begins_with("buried"): buried += 1
			if k.begins_with("faces"): facing += 1
	check(buried >= 8, "bottoms and covered floor are buried: %d" % buried)
	check(facing >= 2, "the 20 cm slot is listed: %d" % facing)
	info["missed"] = r.missed.size()
	info["skips"] = r.skips


func test_hands_that_never_move_are_the_same_at_every_frame_rate() -> void:
	var s := _lot(40.0)
	s.part("block")
	s.box(Vector3(-1, -0.05, -1), Vector3(1, 1, 1))
	var w = await _world(s)
	var sf := Surfaces.new()
	sf.setup(w)
	for p in w.patches():
		if Vector2(p.p.x, p.p.z).length() < 4.0:
			sf.do_patch(p)
	check(sf.same_fps[0] >= 3 and sf.same_fps[1] == 0, "repeated %d neutral runs at 30 fps, %d differed" % [sf.same_fps[0], sf.same_fps[1]])
	info["repeated"] = sf.same_fps


## A floor whose sheets do not quite meet: wheels along the crack find nothing under them.
class Sieve extends SkaterSim:
	var at := 20
	func _probe(p: Vector3) -> bool:
		if ticks >= at and ticks < at + 40 and up.y > 0.9:
			return false
		return super._probe(p)


func test_losing_the_ground_where_there_is_ground_is_seen() -> void:
	var w = await _world(_lot(40.0))
	var c := _checks(_drive_all(w, Sieve.new(), "floor", 4.0, 3))
	check(int(c.get("lost the ground", 0)) > 20, "drops off flat ground: %s" % [c])
	c = _checks(_drive_all(w, null, "floor", 4.0, 3))
	check(not c.has("lost the ground") and not c.has("below") and not c.has("inside"), "real skater on a flat floor, seams and all: %s" % [c])
	# a drop that is really there is not a fault
	var s := Synth.new()
	s.part("deck")
	s.box(Vector3(-10, -0.5, -10), Vector3(0, 1, 10))
	s.part("floor")
	s.floor_(-40, -40, 40, 40)
	var w2 = await _world(s)
	c = _checks(_drive_all(w2, null, "deck", 4.0))
	check(not c.has("lost the ground"), "rolling off a deck: %s" % [c])


## Lets go of the ground for a moment without a cause and comes straight down on it again.
class Hiccup extends SkaterSim:
	func _tick_ride(i: SimInput, dt: float) -> void:
		super._tick_ride(i, dt)
		if state == S.RIDE and grounded and ticks % 40 == 20:
			_to_air("roll")
			emit("roll_off", {"speed": vel.length()})


func test_leaving_a_crest_at_speed_is_not_losing_the_ground() -> void:
	# up a 25 degree bank and over onto a flat top: at 9 m/s legs cannot follow that, and should not
	var s := _lot(60.0)
	s.part("hump")
	s.quad(Vector3(-6, 0, 4), Vector3(6, 0, 4), Vector3(6, 1.4, 1), Vector3(-6, 1.4, 1))
	s.quad(Vector3(-6, 1.4, 1), Vector3(6, 1.4, 1), Vector3(6, 1.4, -5), Vector3(-6, 1.4, -5))
	var w = await _world(s)
	var d := Driver.new()
	d.setup(w)
	var left := 0
	for v: float in [7.0, 9.0, 11.0]:
		for x: float in [-2.0, 0.3, 2.0]:
			d.start_ride(Vector3(x, 0.02, 7.0), Vector3.UP, Vector3(0, 0, -1), v)
			var was := 0
			for k in 170:
				d.tick()
				if d.sim.state == SkaterSim.S.AIR:
					was = 1
			d.finish()
			left += was
			for f in d.found:
				check(f.check != "lost the ground", "a launch at %.0f m/s: %s" % [v, f])
	check(left >= 6, "they do launch: %d of 9" % left)
	var c := _checks(_drive_all(await _world(_lot(40.0)), Hiccup.new(), "floor", 4.0, 3))
	check(int(c.get("lost the ground", 0)) > 20, "a moment in the air over flat ground is seen: %s" % [c])


## The board jumps aside; the picture is eased (pos + snap_off does not jump), or is not.
## (after the tick: within it the simulation eases whatever is odd)
class Shifty extends SkaterSim:
	var eased := false
	func tick(i: SimInput, dt: float) -> void:
		super.tick(i, dt)
		if ticks % 30 == 15 and state == S.RIDE:
			var d := fwd.cross(up) * 0.08
			pos += d
			if eased:
				snap_off -= d
			emit("bump", {"speed": 1.0})


func test_a_jump_of_the_picture_is_told_from_one_that_is_eased() -> void:
	var w = await _world(_lot(40.0))
	var c := _checks(_drive_all(w, Shifty.new(), "floor", 4.0, 3))
	check(int(c.get("eye jump", 0)) > 20, "the picture jumps: %s" % [c])
	var t := Shifty.new()
	t.eased = true
	c = _checks(_drive_all(w, t, "floor", 4.0, 3))
	check(int(c.get("eye jump", 0)) == 0, "eased away: %s" % [c])


## Comes down as far as a metre over the floor and no further: hangs there, or sails on at that height.
class Hoverer extends SkaterSim:
	var holds := true
	func tick(i: SimInput, dt: float) -> void:
		super.tick(i, dt)
		if holds and state == S.AIR and pos.y < 1.2:
			pos.y = 1.2 - 0.04 * absf(sin(ticks * 0.1))
			vel.y = -0.4
			set("hold_t", 0.0)               # (the simulation's own guard against it is out of order)
			set("hold_n", 0)


func test_hanging_in_the_air_is_seen_however_short_the_run() -> void:
	var w = await _world(_lot(60.0))
	for q: Array in [[true, 0.0, "hang"], [true, 3.0, "held up"], [false, 0.0, ""], [false, 3.0, ""]]:
		for high: float in [1.5, 12.0]:
			var t := Hoverer.new()
			t.holds = q[0]
			var d := Driver.new()
			d.setup(w, t)
			d.start_air(Vector3(0, high, 0), Vector3(q[1], 0, 0), Vector3(1, 0, 0))
			d.run(72 if high < 5.0 else 320, "neutral", 120)
			var c := {}
			for f in d.found:
				c[f.check] = int(c.get(f.check, 0)) + 1
			info["%s %s" % [q, high]] = [c, d.ticks]
			for k: String in ["hang", "held up"]:
				# (who was stopped in the middle of a fall has been held up before he hangs there)
				if not (k == "held up" and q[2] == "hang" and high > 5.0):
					check((int(c.get(k, 0)) > 0) == (k == q[2]), "%s from %s m: %s" % [q, high, c])
			check(int(c.get(q[2], 0)) <= 2, "told once or twice: %s" % [c])
			if q[2] == "" and high < 5.0:
				check(d.ticks == 72, "a run that is down again is as long as it was: %d" % d.ticks)
	# a long honest flight at the end of a short run is followed to its end
	var e := Driver.new()
	e.setup(w)
	e.start_air(Vector3(0, 9, 0), Vector3(2, 4, 0), Vector3(1, 0, 0))
	e.run(72, "neutral", 120)
	check(e.ticks > 200 and e.sim.state != SkaterSim.S.AIR, "to where it comes down: %d" % e.ticks)
	check(e.found.filter(func(f): return f.check in ["hang", "held up"]).is_empty(), "%s" % [e.found])


## Rolls along a wall and is drawn where he is not: aside by so much, and eased back again.
class Astray extends SkaterSim:
	var by := 0.55
	func tick(i: SimInput, dt: float) -> void:
		super.tick(i, dt)
		if ticks == 20:
			snap_off = fwd.cross(up) * by


func test_a_picture_that_goes_into_a_wall_is_seen() -> void:
	var s := _lot(40.0)
	s.part("wall", "brick")
	s.box(Vector3(-20, -0.05, 0.4), Vector3(20, 3, 0.8))
	var w = await _world(s)
	for by: float in [0.55, 0.12, 0.0]:
		var a := Astray.new()
		a.by = by
		var d := Driver.new()
		d.setup(w, a)
		d.start_ride(Vector3(-8, 0, 0), Vector3.UP, Vector3(1, 0, 0), 6.0)
		for k in 60:
			d.tick()
		var c := {}
		for f in d.found:
			c[f.check] = int(c.get(f.check, 0)) + 1
		info["%.2f" % by] = c
		for k: String in ["through board", "through body", "graze board"]:
			check(not c.has(k), "he himself goes through nothing: %s" % [c])
		check(c.has("through drawn body") == (by > 0.5) and c.has("through drawn board") == (by > 0.5), "drawn %.2f aside, the wall 0.40 away: %s" % [by, c])
		check(c.has("drawn apart") == (by > 0.5), "and far from where he is: %s" % [c])


## A leg or a picture in a tree's top, where nobody is, is told by a word of its own; at a trunk it is what it is, and body and board are judged all the way up.
func test_a_trees_top_is_told_and_its_trunk_is_judged() -> void:
	for q: Array in [["trunk", 0.0, "Tree"], ["top", 5.0, "Tree"], ["a wall as high as that", 5.0, "Wall"]]:
		var s := _lot(40.0)
		s.meta.zones = [{"name": "lot", "area": [[-38, -38], [38, -38], [38, 38], [-38, 38]]}]
		s.meta.spawns = [{"name": "Start", "zone": "lot", "pos": [0.0, 0.0, -30.0], "dir": [0.0, 0.0, 1.0], "speed": 4.6}]
		var y: float = q[1]
		if y > 0.0:
			s.part("stand")
			s.box(Vector3(-20, 4.0, -3), Vector3(20, y, 0.4))
		s.part(q[2], "brick")
		s.box(Vector3(-20, y - 0.05, 0.4), Vector3(20, y + 3.0, 0.8))
		var w = await _world(s)
		var c := {}
		for by: float in [0.55, 0.0]:
			var d := Driver.new()
			var a := Astray.new()
			a.by = by
			d.setup(w, a)
			d.start_ride(Vector3(-8, y, 0), Vector3.UP, Vector3(1, 0, 0), 6.0)
			for k in 60:
				d.tick()
			for f in d.found:
				c[f.check] = int(c.get(f.check, 0)) + 1
		info[q[0]] = c
		var top: bool = q[0] == "top"
		check(c.has("tree's top: through drawn body") == top and c.has("tree's top: through drawn board") == top, "%s: %s" % [q[0], c])
		check(c.has("through drawn body") != top and c.has("through drawn board") != top, "%s: %s" % [q[0], c])
	# (what a body and a board go through is judged, however high)
	for what: String in ["board", "body"]:
		check(Driver.told("lot/Tree", what, 9.0) == "", "%s in a tree's top is judged" % what)
	for what: String in ["legs", "drawn body", "drawn board", "hang", "held up"]:
		check(Driver.told("lot/Tree", what, 9.0) != "" and Driver.told("lot/Tree", what, 1.0) == "" and Driver.told("lot/Wall", what, 9.0) == "", "%s: told up there only" % what)


## Is drawn apart by a little more in every run.
class Further extends SkaterSim:
	static var n := 0
	func reset(p: Vector3, f: Vector3, speed := 0.0, seed_ := 1) -> void:
		n += 1
		super.reset(p, f, speed, seed_)
	func tick(i: SimInput, dt: float) -> void:
		super.tick(i, dt)
		if ticks == 20:
			snap_off = Vector3.UP * (0.26 + 0.0005 * ((n * 37) % 400))


func test_the_furthest_drawn_apart_are_kept() -> void:
	var w = await _world(_lot(40.0))
	Further.n = 0
	var most := 0.0
	var s := Surfaces.new()
	s.setup(w, Further.new())
	var k := 0
	for p in w.patches():
		if Vector2(p.p.x, p.p.z).length() < 4.0:
			k += 1
			if k % 3 == 0:
				s.do_patch(p)
	var r := s.result()
	for key in r.faults:
		var f: Dictionary = r.faults[key]
		if f.check == "drawn apart":
			var by: Array = f.examples.map(func(e): return float(e.fault.by))
			info[key] = [f.n, by.slice(0, 4), by.size()]
			check(by.size() <= Surfaces.MAX_APART, "so many are kept: %d" % by.size())
			for i in range(1, by.size()):
				check(by[i] <= by[i - 1], "the furthest first: %s" % [by])
			check(f.examples[0].fault.before is Vector3, "with how he came: %s" % [f.examples[0].fault])
			if int(f.n) > 400:
				check(by[0] > 0.44, "the furthest of them all are among them: %s of %d" % [by.slice(0, 3), f.n])
			most = maxf(most, by[0])
	check(most > 0.44, "%f" % most)


func test_a_hard_stop_is_not_a_jump_of_the_picture() -> void:
	var s := _lot(40.0)
	s.part("wall", "brick")
	s.box(Vector3(-5, -0.05, -5.5), Vector3(5, 3, -5.0))
	var w = await _world(s)
	var d := Driver.new()
	d.setup(w)
	var n := 0
	for v: float in [4.0, 7.0, 10.0, 13.0]:
		for x: float in [-1.0, 0.013, 1.3]:
			d.start_ride(Vector3(x, 0, -2.0), Vector3.UP, Vector3(0, 0, -1), v)
			for k in 120:
				d.tick()
			for f in d.found:
				check(f.check != "eye jump", "rolling into a wall at %.0f m/s: %s" % [v, f])
			d.start_air(Vector3(x, 0.8, -2.0), Vector3(0, 1.0, -v), Vector3(0, 0, -1))
			for k in 120:
				d.tick()
			for f in d.found:
				check(f.check != "eye jump", "flying into a wall at %.0f m/s: %s" % [v, f])
			n += 2
	info["runs"] = n


## Flies straight on, whatever there is, its board brought up by as much as that.
class Pulls extends SkaterSim:
	var by := 0.0
	var flies := Vector3.ZERO
	func tick(_i: SimInput, dt: float) -> void:
		state = S.AIR
		vel = flies
		pos += vel * dt
		legs_T = 0.6
		legs_A = by
		legs_t = 0.3 if by > 0.0 else -1.0


## In the air the body is over the board by less than it stands: what legs have brought the board up by. Who flies under a beam that his
## body is under goes through nothing.
func test_a_body_is_nearer_to_a_board_that_legs_have_brought_up() -> void:
	var s := _lot(40.0)
	s.part("beam")
	s.box(Vector3(-3, 2.1, -0.3), Vector3(3, 2.5, 0.3))
	s.part("plate")
	s.box(Vector3(-13, 1.62, -0.3), Vector3(-7, 1.66, 0.3))
	var w = await _world(s)
	for q: Array in [
		# (how high the wheels are, how far legs have brought them up, and what is told of the beam at 2.1 and of the plate at 1.62)
		["body under both, the board brought up", 0.85, 0.30, false, false],
		["as high, and nothing brought up", 0.85, 0.0, true, true],
		["body in it, the board brought up", 1.15, 0.30, true, true]]:
		for beam: bool in [true, false]:
			if not beam and float(q[1]) > 1.0:
				continue
			var d := Driver.new()
			var sim := Pulls.new()
			d.setup(w, sim)
			var y: float = float(q[1]) - (0.0 if beam else 0.28)
			d.start_air(Vector3(0.0 if beam else -10.0, y, 1.5), Vector3(0, 0, -5), Vector3(0, 0, -1))
			sim.by = q[2]
			sim.flies = Vector3(0, 0, -5)
			for k in 70:
				d.tick()
			var said := []
			for f in d.found:
				if String(f.check) in ["through legs", "through body", "through drawn body"]:
					said.append(f.check)
			var told := not said.is_empty()
			info[q[0] + (" (beam)" if beam else " (plate)")] = said
			check(told == bool(q[3] if beam else q[4]), "%s, %s: %s" % [q[0], "beam" if beam else "plate", said])


## Falls in the air over flat ground and says that he hung up on something.
class HungUp extends SkaterSim:
	func _tick_air(i: SimInput, dt: float) -> void:
		super._tick_air(i, dt)
		if state == S.AIR and air_t > 0.1 and vel.y < -2.5:
			_bail("Hung up")


func test_a_bar_under_the_board_is_a_reason_and_a_floor_is_not() -> void:
	var s := _lot(40.0)
	s.part("bar", "steel", 3)
	s.bar(Vector3(-3, 0.5, 0), Vector3(3, 0.5, 0), 0.03, false)
	s.part("block", "granite")
	s.box(Vector3(6, -0.05, -2), Vector3(8, 0.5, 2))
	var w = await _world(s)
	var d := Driver.new()
	d.setup(w)
	var fell := 0
	for z: float in [-0.12, -0.05, 0.0, 0.06, 0.13]:
		for v: float in [2.0, 5.0, 8.0]:
			for x: float in [0.0, 7.0]:
				# down across the bar; down across the edge of the block
				d.start_air(Vector3(x, 1.3, z + (0.0 if x == 0.0 else 2.0) + v * 0.25), Vector3(0, -2.0, -v), Vector3(0, 0, -1))
				for k in 60:
					d.tick()
				fell += int(d.bail != "")
				for f in d.found:
					check(f.check != "stopped", "a bar or an edge under the board: %s bail %s" % [f, d.bail])
	info["fell"] = fell
	check(fell >= 4, "it does catch people: %d" % fell)
	# the board at any angle to it, coming down slowly or fast
	var hung := 0
	for yaw: float in [0.0, 35.0, 80.0, 140.0]:
		for z: float in [-0.4, -0.3, -0.2, -0.1, 0.0, 0.1, 0.2, 0.3, 0.4]:
			for v: float in [5.0, 9.0, 12.5]:
				for down: float in [0.0, -2.5]:
					for x: float in [0.0, 8.0]:
						var f := Vector3(0, 0, -1).rotated(Vector3.UP, deg_to_rad(yaw))
						d.start_air(Vector3(x - 0.3 * int(x > 0.0) * int(yaw > 90.0), 0.78, z + (0.0 if x == 0.0 else 2.0) + v * 0.15), Vector3(0.1 * v, down, -v), f)
						for k in 48:
							d.tick()
						hung += int(d.bail.begins_with("Hung up"))
						for q in d.found:
							check(q.check != "stopped", "yaw %.0f z %.1f v %.1f down %.1f x %.0f: %s bail %s" % [yaw, z, v, down, x, q, d.bail])
	info["hung up at any angle"] = hung
	check(hung >= 10, "it does hang people up: %d" % hung)
	var d2 := Driver.new()
	d2.setup(w, HungUp.new())
	var seen := 0
	for k in 12:
		d2.start_air(Vector3(-15.0 + k * 0.7, 2.0, 12.0), Vector3(0.5 * k, -1.0, -3.0), Vector3(0, 0, -1))
		for q in 60:
			d2.tick()
		for f in d2.found:
			seen += int(f.check == "stopped")
	check(seen >= 10, "hanging up on nothing at all is seen: %d of 12" % seen)


## Slides with the board in the ledge instead of on it.
class LowSlide extends SkaterSim:
	func _tick_grind(i: SimInput, dt: float) -> void:
		super._tick_grind(i, dt)
		if state == S.GRIND and grind_t > 0.1:
			pos.y -= 0.05


func test_a_slide_is_judged_by_the_deck() -> void:
	var s := _lot(40.0)
	s.part("ledge", "granite", 4)
	s.box(Vector3(-5, -0.05, -0.6), Vector3(5, 0.4, 0.6))
	s.group = 4
	s.edge([Vector3(-5, 0.4, 0.6), Vector3(5, 0.4, 0.6)], Vector3(0, 0, 1), "ledge")
	s.edge([Vector3(5, 0.4, -0.6), Vector3(-5, 0.4, -0.6)], Vector3(0, 0, -1), "ledge")
	var w = await _world(s)
	for low: bool in [false, true]:
		var d := Driver.new()
		d.setup(w, LowSlide.new() if low else null)
		var slides := 0
		var bad := 0
		for x: float in [-0.5, 0.0, 0.5]:
			for st: Array in [[1.0, 0.0], [-1.0, 0.0], [0.8, 0.8], [-0.8, -0.8], [0.0, 1.0]]:
				d.start_air(Vector3(-3.5 + x, 0.75, 0.75), Vector3(5.0, -0.6, -0.35), Vector3(1, 0, 0))
				for k in 120:
					d.inp.lock = k > 3
					d.inp.x = st[0] if k < 40 and d.sim.state == SkaterSim.S.AIR else 0.0
					d.inp.y = st[1] if k < 40 and d.sim.state == SkaterSim.S.AIR else 0.0
					if d.sim.state == SkaterSim.S.GRIND:
						d.inp.x = -clampf(2.8 * d.sim.bal + 1.1 * d.sim.bal_v, -1.0, 1.0)
						slides += 1
					d.tick()
				for f in d.found:
					bad += int(String(f.check).ends_with(" board"))
		info["low" if low else "right"] = [slides, bad]
		if low:
			check(bad > 5, "a board that slides inside the ledge is seen: %d" % bad)
		else:
			check(slides > 300 and bad == 0, "a board that slides on it is not: %d ticks of grind, %d" % [slides, bad])


func test_nobody_starts_where_nobody_fits() -> void:
	var s := _lot(40.0)
	s.part("a")
	s.box(Vector3(-2, -0.05, -2), Vector3(0, 1.6, 2))
	s.part("b")
	s.box(Vector3(0.19, -0.05, -2), Vector3(2, 1.6, 2))
	s.part("shelf")
	s.box(Vector3(6, 0.5, -2), Vector3(9, 0.56, 2))
	var w = await _world(s)
	check(not w.room(Vector3(0.095, 0.0, 0.0)), "a slot of 19 cm")
	check(not w.room(Vector3(5.93, 0.0, 0.0)), "a shelf's edge at the knees")
	check(w.room(Vector3(-4, 0.0, 0.0)) and w.room(Vector3(5.6, 0.0, 0.0)), "open ground")
	# the tail beside a corner that the nose cannot have come past
	var s2 := _lot(40.0)
	s2.part("corner")
	s2.box(Vector3(0, -0.05, 0), Vector3(2, 1.6, 2))
	s2.part("bank")
	s2.slope_x(16.8, 18.8, -6.0, 6.0, 0.0, 2.0)
	var w2 = await _world(s2)
	var f := Vector3(-0.736, 0, 0.677).normalized()
	var p := Vector3(0.038, 0, -0.091) + f * 0.22
	check(not w2.room_board(p, Vector3.UP, f), "it would have had to come through the corner")
	check(w2.room_board(p + Vector3(-0.677, 0, -0.736) * 0.12, Vector3.UP, f), "12 cm further out it has room")
	# and at speed only where both trucks stand on it
	var sf := Surfaces.new()
	sf.setup(w2)
	var up := Vector3(1, 1, 0).normalized()
	var n := Vector3(-1, 1, 0).normalized()
	check(sf.even(Vector3(-5, 0, 5), Vector3.UP, Vector3.RIGHT), "on the floor")
	check(sf.even(Vector3(17.8, 1.0, 0), n, up), "on the bank")
	check(not sf.even(Vector3(18.75, 1.95, 0), n, up), "over the top of the bank")
	check(not sf.even(Vector3(16.75, 0.0, 0), Vector3.UP, Vector3.RIGHT), "across the foot of it")


## Hangs in the air for a while with its velocity going on.
class Hanger extends SkaterSim:
	func _tick_air(i: SimInput, dt: float) -> void:
		var was := pos
		super._tick_air(i, dt)
		if state == S.AIR and ticks % 40 < 10:
			pos = was


func test_hanging_in_the_air_is_seen() -> void:
	var w = await _world(_lot(40.0))
	var c := _checks(_drive_all(w, Hanger.new(), "floor", 4.0, 3))
	check(int(c.get("hang", 0)) > 20, "hangs: %s" % [c])
	c = _checks(_drive_all(w, null, "floor", 4.0, 3))
	check(not c.has("hang"), "the real one does not: %s" % [c])


## Never leaves the ground at a lip: the surface pulls it round.
class Sticky extends SkaterSim:
	func _ride_ground(np: Vector3, dt: float) -> void:
		var sp := vel.length()
		super._ride_ground(np, dt)
		if state == S.AIR or not grounded:
			if wq.ray(np + Vector3.UP * 0.5, np - Vector3.UP * 0.8):
				state = S.RIDE
				pos = wq.hit_pos
				up = wq.hit_n
				vel = vel.slide(up).normalized() * sp
				fwd = vel.normalized()
				grounded = true
				_contact_prev = true


func test_a_lip_that_takes_the_launch_away_is_seen() -> void:
	for glued: bool in [true, false]:
		var s := _lot(40.0)
		s.part("ramp", "smooth")
		s.slope_x(0.0, 1.8, -6.0, 6.0, 0.0, 1.8)
		if glued:
			s.quad(Vector3(1.8, 1.8, -6), Vector3(1.8, 1.8, 6), Vector3(9, 1.8, 6), Vector3(9, 1.8, -6))
		var w = await _world(s)
		var d := Driver.new()
		d.setup(w, Sticky.new() if glued else null)
		d.start_ride(Vector3(-2, 0, 0), Vector3.UP, Vector3(1, 0, 0), 9.0, 3)
		d.run(100, "neutral", 120)
		var got := d.found.any(func(f): return f.check == "swallowed lip")
		check(got == glued, "45 degree lip at 9 m/s, %s: %s" % ["glued to the deck behind" if glued else "a real one off a kicker", d.found])
		w.free_node()
		await tree.physics_frame
	# a gentle crest ridden over slowly is no launch
	var g := _lot(40.0)
	g.part("ramp", "smooth")
	g.slope_x(0.0, 2.0, -6.0, 6.0, 0.0, 0.5)
	g.quad(Vector3(2.0, 0.5, -6), Vector3(2.0, 0.5, 6), Vector3(9, 0.5, 6), Vector3(9, 0.5, -6))
	var w3 = await _world(g)
	var d3 := Driver.new()
	d3.setup(w3, null)
	d3.start_ride(Vector3(-2, 0, 0), Vector3.UP, Vector3(1, 0, 0), 5.0, 3)
	d3.run(140, "neutral", 120)
	check(not d3.found.any(func(f): return f.check == "swallowed lip"), "14 degree bank at 5 m/s: %s" % [d3.found])


## Rolls over a coping and down the wall behind it (drop_in; faster than the game drops in with forward held he flies): no launch is taken away, the game says it and goes down with him. Without
## the word it is told.
class Mute extends SkaterSim:
	func emit(name_: String, data := {}) -> void:
		if name_ != "drop_in":
			super.emit(name_, data)


func test_a_drop_in_is_no_swallowed_lip() -> void:
	for mute: bool in [false, true]:
		var said := 0
		var told := 0
		var by := [0, 0, 0, 0]
		for sp: float in [3.5, 4.5, 5.2, 5.5]:
			var s := _lot(40.0)
			s.part("ramp", "smooth")
			var lip: Vector2 = s.quarter_x(0.0, -8.0, 8.0, 2.4, 84.0)
			s.quad(Vector3(lip.x, lip.y, -8), Vector3(lip.x, lip.y, 8), Vector3(lip.x + 9, lip.y, 8), Vector3(lip.x + 9, lip.y, -8))
			s.edge([Vector3(lip.x, lip.y, -8), Vector3(lip.x, lip.y, 8)], Vector3(-1, 0, 0), "coping", "coping")
			var w = await _world(s)
			var d := Driver.new()
			d.setup(w, Mute.new() if mute else null)
			d.start_ride(Vector3(lip.x + 3.2, lip.y, 0), Vector3.UP, Vector3(-1, 0, 0), sp, 3)
			var dropped := [false]
			for k in 160:
				# (over 4.8 m/s he drops in for who holds forward, at the lip: earlier that would push him over 6.0, and he flies; and not within 0.3 s of a landing)
				d.inp.y = 1.0 if sp > 4.8 and d.sim.pos.x - lip.x < 0.5 else 0.0
				d.tick()
				dropped[0] = dropped[0] or d.sim.drop_t >= 0.0
			said += int(dropped[0])
			told += int(d.found.any(func(f): return f.check == "swallowed lip"))
			for i in 4:
				by[i] += d.drops[i]
			w.free_node()
			await tree.physics_frame
		info["without the word" if mute else "said"] = [said, told, by]
		check(said == 4, "%d of 4 drop in" % said)
		check(by == ([0, 0, 0, 0] if mute else [1, 1, 2, 0]), "counted by speed: %s" % [by])
		if mute:
			check(told >= 1, "without the word it is told: %d of 4" % told)
		else:
			check(told == 0, "with it it is not: %d of 4" % told)


func test_the_visible_reason_is_a_wall_not_a_crack() -> void:
	var s := _lot(40.0)
	s.part("sill")
	s.box(Vector3(2, -0.5, -3), Vector3(5, 0.03, 3))
	s.part("curb")
	s.box(Vector3(-5, -0.5, -3), Vector3(-2, 0.15, 3))
	var w = await _world(s)
	var d := Driver.new()
	d.setup(w)
	check(not d._visible_reason(Vector3(1.85, 0, 0), Vector3.UP, Vector3(6, 0, 0)), "3 cm is no reason to stop")
	check(d._visible_reason(Vector3(-1.85, 0, 0), Vector3.UP, Vector3(-6, 0, 0)), "15 cm is a visible reason")
	check(not d._visible_reason(Vector3(0, 0, 5), Vector3.UP, Vector3(6, 0, 0)), "open floor is no reason")


## Between the trucks a crest comes up towards the deck. That is no reason to stop until it touches the deck.
func test_a_crest_under_the_board_is_no_reason_to_stop() -> void:
	for deg: float in [24.0, 34.0, 60.0]:
		var s := _lot(40.0)
		s.part("bank")
		var z1 := 1.4 / tan(deg_to_rad(deg))
		s.quad(Vector3(-6, 0, 0), Vector3(-6, 1.4, z1), Vector3(6, 1.4, z1), Vector3(6, 0, 0))
		s.floor_(-6, z1, 6, z1 + 8.0, 1.4)
		var w = await _world(s)
		var d := Driver.new()
		d.setup(w)
		# both trucks on the ground, the crest in the middle
		var half := deg_to_rad(deg * 0.5)
		var u := Vector3(0, cos(half), -sin(half))
		var f := Vector3(0, sin(half), cos(half))
		var at := Vector3(0, 1.4, z1) - u * 0.19 * sin(half) / cos(half) * 1.0
		check(d._visible_reason(at, u, f * 3.5, f) == (deg > 50.0), "%.0f degrees, the crest %.1f cm above the wheels' line" % [deg, 19.0 * tan(half)])
		w.free_node()
		await tree.physics_frame


## Balks at the top of every bank.
class Balk extends SkaterSim:
	func _tick_ride(i: SimInput, dt: float) -> void:
		var v0 := vel
		super._tick_ride(i, dt)
		if v0.y > 0.5 and vel.y < v0.y * 0.8 and vel.length() > 1.0:
			vel *= 0.02


func test_banks_are_ridden_over_their_tops() -> void:
	for deg: float in [20.0, 26.0]:
		for bad: bool in [false, true]:
			var s := _lot(14.0)
			s.part("bank")
			var z1 := 1.0 / tan(deg_to_rad(deg))
			s.quad(Vector3(-6, 0, 0), Vector3(-6, 1.0, z1), Vector3(6, 1.0, z1), Vector3(6, 0, 0))
			s.floor_(-6, z1, 6, z1 + 8.0, 1.0)
			var w = await _world(s)
			var f := Surfaces.new()
			f.setup(w, Balk.new() if bad else null)
			for p in w.patches():
				if w.objects[p.o].name == "bank" and absf(p.p.x) < 4.0:
					f._crest(p, p.n)
			var r := f.result()
			var n := 0
			for k: String in r.runs:
				if k.begins_with("crest"):
					n += int(r.runs[k])
			check(n >= 20, "%.0f degrees: somebody rides over the top: %d" % [deg, n])
			check(_checks(r).has("stopped") == bad, "%.0f degrees, %s: %s" % [deg, "balking" if bad else "as it is", _checks(r)])
			w.free_node()
			await tree.physics_frame


func test_a_hole_in_the_floor_of_the_place_is_found() -> void:
	var zone := {"name": "lot", "area": [[-8, -8], [8, -8], [8, 8], [-8, 8]]}
	var s := Synth.new()
	s.part("floor")
	# a floor with a hole 60 cm square in it, at x 2..2.6, z 1..1.6
	s.floor_(-9, -9, 9, 1)
	s.floor_(-9, 1.6, 9, 9)
	s.floor_(-9, 1, 2, 1.6)
	s.floor_(2.6, 1, 9, 1.6)
	s.meta.zones = [zone]
	var w = await _world(s)
	var r: Dictionary = w.columns(0.25)
	check(int(r.n) > 3500, "columns looked at: %d" % r.n)
	check(int(r.empty) >= 3 and int(r.empty) <= 9, "the hole is %d columns" % r.empty)
	check(r.at.size() > 0 and Vector2(r.at[0].x - 2.3, r.at[0].z - 1.3).length() < 0.5, "and where: %s" % [r.at])
	var t := _lot(9.0)
	t.meta.zones = [zone]
	var w2 = await _world(t)
	check(int(w2.columns(0.25).empty) == 0, "a whole floor has none")


func test_below_is_judged_from_the_surface_ridden_on() -> void:
	var s := _lot(12.0)
	s.part("ramp")
	s.quarter_x(2.0, -4.0, 4.0, 2.0, 88.0)        # one sheet, nothing behind it
	var w = await _world(s)
	var h: Dictionary = w.ray(Vector3(2.5, 1.5, 0), Vector3(6, 1.5, 0))
	check(not h.is_empty() and absf(h.normal.y) < 0.4, "high on the transition: %s" % [h.get("normal")])
	check(not w.below_world(h.position, h.normal), "riding the steep part is not below the world")
	check(w.below_world(Vector3(0, -5, 0), Vector3.UP), "under the floor is")


func test_a_start_inside_something_is_not_a_start() -> void:
	var s := _lot(20.0)
	s.part("hulk")
	s.box(Vector3(0, -0.05, -3), Vector3(6, 3, 3), ["bottom"])
	s.part("roof")
	s.floor_(-12, -12, -4, 12, 4.0)
	var w = await _world(s)
	var sf := Surfaces.new()
	sf.setup(w)
	check(not sf.start_ok(Vector3(3, 0, 0), Vector3.UP), "standing on the floor inside a hulk")
	check(sf.start_ok(Vector3(-2, 0, 0), Vector3.UP), "beside it")
	check(sf.start_ok(Vector3(-8, 0, 0), Vector3.UP), "under a roof of one sheet")
	check(sf.start_ok(Vector3(3, 3, 0), Vector3.UP), "on top of it")


## A yard 40 m square with walls `high` round it, a bank at 45 degrees before the east wall, and a start on the floor.
func _yard(high: float, open := "") -> Synth:
	var s := Synth.new()
	s.part("floor")
	s.floor_(-40, -40, 40, 40)
	for q: Array in [["east", Vector3(20, -0.05, -20.5), Vector3(20.5, high, 20.5)], ["west", Vector3(-20.5, -0.05, -20.5), Vector3(-20, high, 20.5)], ["south", Vector3(-20, -0.05, 20), Vector3(20, high, 20.5)], ["north", Vector3(-20, -0.05, -20.5), Vector3(20, high, -20)]]:
		if q[0] != open:
			s.part(q[0] + " wall")
			s.box(q[1], q[2])
	s.part("bank")
	s.slope_x(16.8, 18.8, -6.0, 6.0, 0.0, 2.0)
	s.meta.zones = [{"name": "yard", "area": [[-20, -20], [20, -20], [20, 20], [-20, 20]]}]
	s.meta.spawns = [{"name": "start", "zone": "yard", "pos": [0, 0, 0], "dir": [1, 0, 0], "speed": 4.6}]
	return s


func _outs(w) -> Dictionary:
	var sf := Surfaces.new()
	sf.setup(w)
	for p in w.patches():
		if absf(p.p.x) < 19.9 and absf(p.p.z) < 19.9 and p.n.y > 0.1 and w.objects[p.o].name in ["floor", "bank"]:
			sf._out(p, p.n)
	return sf.result()


func test_getting_out_of_the_place_is_seen() -> void:
	# a wall that is too high to fly over from the bank, one that is not, and a side without one
	for q: Array in [[6.0, "", false, false], [2.3, "", true, false], [6.0, "south", false, true]]:
		var w = await _world(_yard(q[0], q[1]))
		var r := _outs(w)
		var over := 0
		var side := 0
		for k in r.faults:
			var f: Dictionary = r.faults[k]
			if f.check == "got out":
				for e in f.examples:
					if e.fault.at.x > 20.0:
						over += 1
					if e.fault.at.z > 20.0:
						side += 1
		# (the numbers are of the examples that are kept, at most MAX_WAYS_OUT a way: not of all there are)
		var keys: int = r.faults.keys().filter(func(k): return r.faults[k].check == "got out").size()
		info["walls %.1f m %s" % [q[0], q[1]]] = {"runs": r.runs, "kept over": over, "kept south": side, "ways": keys}
		check((over > 0) == q[2], "walls of %.1f m, from the bank: %d" % [q[0], over])
		check((side > 0) == q[3], "open to the south: %d" % side)


func test_nobody_is_faster_than_the_height_he_came_from_allows() -> void:
	var w = await _world(_yard(6.0))
	# (as fast as who pushes with the key held: 7.4 m/s once, 8.45 since play's step 2; and what gravity makes of it)
	var fast := SkaterSim.CRUISE_HARD
	var sf := Surfaces.new()
	sf.setup(w)
	near(sf.top_speed_at(Vector3.ZERO), fast, 0.8, "on the floor the start is on")
	check(sf.top_speed_at(Vector3(0, -6, 0)) > 12.0, "six metres lower: %.1f" % sf.top_speed_at(Vector3(0, -6, 0)))
	var up2 := sqrt(fast * fast - 2.0 * SkaterSim.G * 2.0)
	check(absf(sf.top_speed_at(Vector3(0, 2, 0)) - up2) < 0.4, "two metres higher: %.1f, %.1f by what it costs" % [sf.top_speed_at(Vector3(0, 2, 0)), up2])
	check(sf.top_speed_at(Vector3(0, -60, 0)) <= 14.0, "and never more than the game allows")
	# a deck to stand on and push, up the bank: that is where the most speed comes from
	for wide: float in [1.0, 12.0]:
		var s := _yard(6.0)
		s.part("deck")
		s.floor_(18.8, -0.5 * wide, 20.0, 0.5 * wide, 2.0)
		if wide > 5.0:
			s.floor_(12.0, 6.0, 20.0, 18.0, 2.0)
		var w2 = await _world(s)
		var sf2 := Surfaces.new()
		sf2.setup(w2)
		info["deck %.0f m" % wide] = sf2.top_speed_at(Vector3.ZERO)
		near(sf2.top_speed_at(Vector3.ZERO), sqrt(fast * fast + 2.0 * SkaterSim.G * 2.0) if wide > 5.0 else fast, 0.3, "a deck of %.0f m" % wide)


func test_who_can_pump_is_faster_than_who_can_only_push() -> void:
	# walls of 4.4 m: too high from a plain bank; not from a quarter that can be pumped. Nobody gets over seven and a half.
	# (3.7 m until 653803f: a full pop takes 0.30 s since then, not 0.42, so that one on the way up is a fuller one, and with
	# what knees make up for two of 450 got over that)
	for q: Array in [[4.4, false, false], [4.4, true, true], [7.5, true, false]]:
		var s := _yard(q[0])
		if q[1]:
			s.part("bank 2")
			s.quarter_x(17.0, -18.0, -8.0, 2.0, 70.0)
		var w = await _world(s)
		var sf := Surfaces.new()
		sf.setup(w)
		near(sf.top_speed_at(Vector3(16, 0, -12)), 11.5 if q[1] else SkaterSim.CRUISE_HARD, 0.3, "at its foot")
		# 45 m away friction has taken some of it: v2 = (v2 + 41.7) e^(-0.0048 x) - 41.7, the first 20 m for nothing
		near(sf.top_speed_at(Vector3(-19, 0, 19)), 10.6 if q[1] else SkaterSim.CRUISE_HARD, 0.3, "far from it")
		for p in w.patches():
			if p.p.x < 19.9 and p.n.y > 0.1 and w.objects[p.o].name in ["bank", "bank 2"]:
				sf._out(p, p.n)
		var over := 0
		var least := 99.0
		var r := sf.result()
		for k in r.faults:
			if r.faults[k].check == "got out":
				over += int(r.faults[k].n)
				for e in r.faults[k].examples:
					# how fast it was begun, and the least speed there that still gets out
					check(float(e.fault.least) <= float(e.fault.began) + 1e-4 and float(e.fault.began) <= 11.6, "%s" % [e.fault])
					check(float(e.fault.over) < 2.5, "from ground that can be rolled to: %s" % [e.fault])
					least = minf(least, float(e.fault.needs) if e.fault.has("needs") else 99.0)
		info[str(q)] = [r.runs, over, least]
		check((over > 0) == q[2], "%s: %d got out" % [q, over])
		if q[2]:
			# 4.4 m of wall: nobody gets over who is not good for 3 m with a pop, and nobody needs to be good for 7
			check(least > 2.5 and least < 7.0, "good for so many metres at the least: %.2f" % least)


func test_a_pipe_gives_all_the_speed_there_is() -> void:
	# a pipe of 3.6 m across along x, its floor level with the ground at both ends
	var s := _yard(6.0)
	s.part("pipe")
	var seg := 48
	for i in seg:
		var a := TAU * i / seg
		var b := TAU * (i + 1) / seg
		var p0 := Vector3(0, 1.8 - 1.8 * cos(a), 1.8 * sin(a))
		var p1 := Vector3(0, 1.8 - 1.8 * cos(b), 1.8 * sin(b))
		s.quad(Vector3(-8, p0.y, p0.z), Vector3(-8, p1.y, p1.z), Vector3(8, p1.y, p1.z), Vector3(8, p0.y, p0.z))
	var w = await _world(s)
	var sf := Surfaces.new()
	sf.setup(w)
	near(sf.top_speed_at(Vector3(0, 0, 0)), 14.0, 0.01, "in the pipe")
	near(sf.top_speed_at(Vector3(-18, 0, 0)), 14.0, 0.3, "ten metres from its mouth")
	# and nobody who pumps in it is faster than that (since 9cc4af9 legs give no more than PUMP_V at the foot of a wall: what is
	# driven at 14 m/s is driven at faster than anybody can come)
	var d := Driver.new()
	d.setup(w)
	d.start_again({"kind": "ride", "pos": Vector3(0, 1.8 - 1.8 * cos(0.6), 1.8 * sin(0.6)), "vel": Vector3(0, -5.6, -8.2), "up": Vector3(0, cos(0.6), -sin(0.6)), "fwd": Vector3(0, -sin(0.6), -cos(0.6)), "seed": 1})
	var top := 0.0
	for i in 120 * 8:
		d.inp.clear()
		d.inp.pop = true
		d.tick()
		if d.sim.state == SkaterSim.S.RIDE:
			top = maxf(top, sqrt(d.sim.vel.length_squared() + 19.62 * d.sim.pos.y))
	info["pumped to"] = top
	check(top > 9.0 and top < 14.0, "pumped to %.1f" % top)
	# an arch over a way through, with upright sides that meet the ground in a corner, is no pipe
	var s2 := _yard(6.0)
	s2.part("arch")
	s2.quad(Vector3(-8, 0, -1.8), Vector3(8, 0, -1.8), Vector3(8, 2, -1.8), Vector3(-8, 2, -1.8))
	s2.quad(Vector3(-8, 0, 1.8), Vector3(-8, 2, 1.8), Vector3(8, 2, 1.8), Vector3(8, 0, 1.8))
	for i in 24:
		var a := PI * 0.5 + PI * i / 24
		var b := PI * 0.5 + PI * (i + 1) / 24
		var p0 := Vector3(0, 2.0 - 1.8 * cos(a), 1.8 * sin(a))
		var p1 := Vector3(0, 2.0 - 1.8 * cos(b), 1.8 * sin(b))
		s2.quad(Vector3(-8, p0.y, p0.z), Vector3(-8, p1.y, p1.z), Vector3(8, p1.y, p1.z), Vector3(8, p0.y, p0.z))
	var w2 = await _world(s2)
	var overhead := 0
	for p in w2.patches():
		if p.n.y < -0.3 and w2.objects[p.o].name == "arch":
			overhead += 1
	check(overhead > 10, "there is an arch: %d" % overhead)
	var sf2 := Surfaces.new()
	sf2.setup(w2)
	near(sf2.top_speed_at(Vector3(0, 0, 0)), SkaterSim.CRUISE_HARD, 0.3, "under an arch")
	# nor is what is curved up on a roof of use to anybody
	var s3 := _yard(6.0)
	s3.part("roof")
	s3.box(Vector3(-10, 4.0, -10), Vector3(-2, 5.0, 10))
	s3.part("roof quarter")
	for i in 20:
		var a := deg_to_rad(70.0) * i / 20.0
		var b := deg_to_rad(70.0) * (i + 1) / 20.0
		s3.slope_x(-9.0 + 2.0 * sin(a), -9.0 + 2.0 * sin(b), -8.0, 8.0, 5.0 + 2.0 * (1.0 - cos(a)), 5.0 + 2.0 * (1.0 - cos(b)))
	var w3 = await _world(s3)
	var sf3 := Surfaces.new()
	sf3.setup(w3)
	near(sf3.top_speed_at(Vector3(0, 0, 0)), SkaterSim.CRUISE_HARD, 0.3, "under a roof with a quarter on it")


func test_the_place_is_what_can_be_rolled_to() -> void:
	# two areas with a strip of ground between them that is in neither, and a corner that was left out
	for open: String in ["", "south"]:
		var s := _yard(6.0, open)
		s.meta.zones = [{"name": "a", "area": [[-20, -20], [14, -20], [14, -14], [20, -14], [20, -2], [-20, -2]]}, {"name": "b", "area": [[-20, 0], [20, 0], [20, 20], [-20, 20]]}, {"name": "c", "area": []}]
		var w = await _world(s)
		check(w.in_play(Vector3(5, 0, -10), 0.0) and w.in_play(Vector3(5, 0, 10), 0.0), "the areas themselves")
		check(w.in_play(Vector3(5, 0, -1), 0.0), "the strip between them")
		check(w.in_play(Vector3(17, 0, -17), 0.0), "the corner")
		check(not w.in_play(Vector3(17, 0, -21.5), 0.0) and not w.in_play(Vector3(22, 0, 3), 0.0), "behind the walls")
		check(not w.in_play(Vector3(0, 0, 26), 0.0), "and what lies past a side without a wall is not the place")
		check(w.in_play(Vector3(17, 0, -20.4), 0.6), "a little past the corner's rim, with some slack")
		check(w.extra.size() == 2, "what was added is told: %s" % [w.extra])
		near(w.above_the_ground(Vector3(5, 2.0, -10)), 2.0, 0.05, "two metres over the ground")
		near(w.above_the_ground(Vector3(17, 6.0, -20.2)), 6.0, 0.05, "on the wall: so far over the ground beside it, which can be rolled to")
		check(w.above_the_ground(Vector3(0, 0, 60)) > 1e6, "and where nobody has ever rolled there is nothing to measure from")
		info["extra " + open] = [w.extra, w.open_extra]


## The yard with the river along its south side: a kerb to jump over, and a bed below the water.
func _quay() -> Synth:
	var s := _yard(6.0, "south")
	s.parts = s.parts.filter(func(p): return p.name != "floor")
	s.part("floor")
	s.floor_(-40, -40, 40, 20)
	s.part("quay wall")
	s.quad(Vector3(-40, 0, 20), Vector3(-40, -4, 20), Vector3(40, -4, 20), Vector3(40, 0, 20))
	s.part("bed")
	s.floor_(-40, 20, 40, 60, -4.0)
	s.part("kerb")
	s.box(Vector3(-20, -0.05, 19.4), Vector3(20, 0.3, 19.8))
	s.meta.water = [{"name": "River", "level": -2.0, "min": [-40.0, 20.0], "max": [40.0, 60.0]}]
	return s


## Does not know what water is.
class Dry extends SkaterSim:
	func in_water(_p: Vector3) -> Dictionary:
		return {}


func test_riding_under_water_is_seen_and_a_fall_into_it_is_a_fall() -> void:
	for wet: bool in [false, true]:
		var w = await _world(_quay())
		check(w.in_water(Vector3(0, -3, 30)) and not w.in_water(Vector3(0, 0, 30)) and not w.in_water(Vector3(0, -3, 10)), "where the water is")
		# the game's own simulation is told where the water is, as the game tells it
		var d := Driver.new()
		d.setup(w, SkaterSim.new() if wet else Dry.new())
		d.start_again({"kind": "air", "pos": Vector3(0, 0.5, 21), "vel": Vector3(0, 0, 3), "up": Vector3.UP, "fwd": Vector3(0, 0, 1), "seed": 1})
		for i in 240:
			d.inp.clear()
			d.tick()
		check((d.bail == "In the river") == wet, "into the river: %s" % d.bail)
		var sf := Surfaces.new()
		sf.setup(w, SkaterSim.new() if wet else Dry.new())
		for p in w.patches():
			if absf(p.p.x) < 8.0 and p.p.z > 12.0 and p.p.z < 19.9 and p.n.y > 0.1 and w.objects[p.o].name in ["floor", "kerb"]:
				sf._out(p, p.n)
		var c := _checks(sf.result())
		info["wet" if wet else "dry"] = c
		check(not c.has("got out"), "the river is not off the map: %s" % [c])
		check((int(c.get("under water", 0)) > 0) == (not wet), "rides on the bed: %s" % [c])


## Along the seams of the floor, exactly on them: where triangles meet rays may find neither.
func test_somebody_rides_exactly_on_the_seams_of_the_floor() -> void:
	var s := Synth.new()
	s.part("floor")
	s.floor_(-9, -9, 9, 0)
	# (three short ones against a long one: corners in the middle of its side)
	s.floor_(-9, 0, -2, 9)
	s.floor_(-2, 0, 1, 9)
	s.floor_(1, 0, 9, 9)
	# and the end of a floor, which is no seam
	s.floor_(-9, 14, 9, 20)
	var w = await _world(s)
	var seams: Array = w.seams()
	var on_z := 0
	var at_end := 0
	for q: Dictionary in seams:
		if absf(q.p.z) < 1e-6 and absf(q.d.z) < 1e-6:
			on_z += 1
		if q.p.z > 13.99 and q.p.z < 14.01 or absf(q.p.z - 20.0) < 0.01 or absf(q.p.x) > 8.99 and absf(q.d.x) < 0.01:
			at_end += 1
	check(on_z >= 3, "the seam along z = 0 is there, with its corners in the middle: %d" % on_z)
	check(at_end == 0, "where the floor ends is no seam: %d" % at_end)
	check(seams.size() > on_z + 2, "and the diagonals: %d" % seams.size())
	for bad: bool in [false, true]:
		var f := Surfaces.new()
		f.setup(w, Crack.new() if bad else null)
		for q: Dictionary in seams:
			f.do_seam(q)
		var r := f.result()
		check(int(r.seams) == seams.size(), "every one is ridden: %s of %d" % [r.seams, seams.size()])
		var n := int(_checks(r).get("lost the ground", 0))
		if bad:
			check(n >= 2, "a crack on z = 0 is found: %s" % [_checks(r)])
		else:
			check(n == 0, "on a floor without a crack nothing is: %s" % [_checks(r)])


## Rolls a hand's breadth deep in the ground wherever `where` says so.
class Sunk extends SkaterSim:
	var where := Callable()
	func tick(i: SimInput, dt: float) -> void:
		super.tick(i, dt)
		if state == S.RIDE and where.call(pos):
			pos -= up * 0.06


## A lot with a bank of 26 degrees and one of 45, both with flat tops, a kerb of 4 cm and one of 12.
func _humps() -> Synth:
	var s := _lot(16.0)
	s.part("banks")
	s.slope_x(0, 2.05, -12, -6, 0, 1.0)
	s.floor_(2.05, -12, 6, -6, 1.0)
	s.slope_x(0, 1.0, -5, 1, 0, 1.0)
	s.floor_(1.0, -5, 6, 1, 1.0)
	s.part("kerbs")
	s.box(Vector3(0, -0.5, 2), Vector3(6, 0.04, 6))
	s.box(Vector3(0, -0.5, 8), Vector3(6, 0.12, 12))
	return s


func test_wheels_in_the_ground_are_seen() -> void:
	var w = await _world(_humps())
	var d := Driver.new()
	d.setup(w)
	var b := Driver.new()
	var bad := Sunk.new()
	bad.where = func(p: Vector3) -> bool: return p.x > -1.0
	b.setup(w, bad)
	var n := 0
	var sound := 0
	var found := 0
	for z: float in [-9.0, -2.0, 4.0, 10.0, 14.0]:
		for deg: float in [0.0, 25.0, -50.0, 70.0]:
			for v: float in [1.2, 2.5, 5.0, 9.0]:
				for start: Vector3 in [Vector3(-1.5, 0, z), Vector3(3.5, 0, z)]:
					var h: Dictionary = w.ray(start + Vector3.UP * 3.0, start - Vector3.UP)
					var dir := (Vector3.RIGHT if start.x < 0.0 else Vector3.LEFT).rotated(Vector3.UP, deg_to_rad(deg))
					for q: Driver in [d, b]:
						q.start_ride(h.position, Vector3.UP, dir, v)
						q.run(int(minf(240.0, 4.0 / v * 120.0)), "neutral", 120, null)
						q.finish()
						var seen := 0
						for f: Dictionary in q.found:
							seen += int(f.check == "sunk")
						if q == d:
							sound += seen
							if seen > 0 and info.size() < 4:
								info["%s %.0f %.1f" % [start, deg, v]] = q.found.filter(func(f): return f.check == "sunk")
						else:
							found += int(seen > 0)
					n += 1
	check(n >= 150, "ways: %d" % n)
	check(sound == 0, "over tops, kerbs and down again nobody is in the ground: %d" % sound)
	check(found > n * 0.6, "whoever rolls 6 cm deep is seen: %d of %d" % [found, n])


## The side of a quarter is a wall that begins at nothing: where it is as low as a kerb he comes up over it from beside it.
func test_the_low_ends_of_sides_are_ridden_over() -> void:
	var s := Synth.new()
	s.part("floor")
	s.floor_(-12, -12, 0, 12)
	s.floor_(0, 3, 12, 12)
	s.floor_(0, -12, 12, -3)
	s.part("quarter")
	var lip := s.quarter_x(0, -3, 3, 2.4, 80)
	for side: float in [-3.0, 3.0]:
		var last := Vector2.ZERO
		for i in 40:
			var a := deg_to_rad(80.0) * (i + 1) / 40
			var q := Vector2(2.4 * sin(a), 2.4 * (1.0 - cos(a)))
			var c := [Vector3(last.x, 0, side), Vector3(q.x, 0, side), Vector3(q.x, q.y, side), Vector3(last.x, last.y, side)]
			if side > 0.0:
				s.quad(c[0], c[1], c[2], c[3])
			else:
				s.quad(c[0], c[3], c[2], c[1])
			last = q
	# (a bank that goes into the ground at its sides as well has none)
	s.part("pyramid")
	s.tri(Vector3(-9, 0, -2), Vector3(-9, 0, 2), Vector3(-7, 0.7, 0))
	s.tri(Vector3(-9, 0, 2), Vector3(-5, 0, 2), Vector3(-7, 0.7, 0))
	s.tri(Vector3(-5, 0, 2), Vector3(-5, 0, -2), Vector3(-7, 0.7, 0))
	s.tri(Vector3(-5, 0, -2), Vector3(-9, 0, -2), Vector3(-7, 0.7, 0))
	var w = await _world(s)
	var q: Array = w.low_sides()
	var off := 0
	var on := [0, 0]
	for p: Dictionary in q:
		if absf(absf(p.p.z) - 3.0) > 0.001 or p.p.x < 0.3 or p.p.x > 1.2 or absf(p.out.z - signf(p.p.z)) > 0.01 or p.h < 0.03 or p.h > 0.25:
			off += 1
		else:
			on[int(p.p.z > 0.0)] += 1
	check(off == 0, "only the low ends of the two sides: %d others of %d" % [off, q.size()])
	check(on[0] >= 4 and on[1] >= 4, "and both of them: %s" % [on])
	for deep: bool in [false, true]:
		var sim := Sunk.new()
		sim.where = func(p: Vector3) -> bool: return deep and p.x > 0.1 and absf(p.z) < 2.8
		var f := Surfaces.new()
		f.setup(w, sim)
		for p: Dictionary in q:
			f.do_side(p)
		var r := f.result()
		var runs := 0
		for k: String in r.runs:
			if k.begins_with("side"):
				runs += int(r.runs[k])
		check(int(r.sides) == q.size() and int(r.sides_ridden) == q.size(), "every one is ridden: %s of %d" % [r.sides_ridden, q.size()])
		check(runs >= q.size() * 8, "from many sides: %d" % runs)
		var c := _checks(r)
		info["deep" if deep else "as it is"] = c
		check((int(c.get("sunk", 0)) > 0) == deep, "wheels in the ground, %s: %s" % ["deep" if deep else "as it is", c])


## Everything that was passed through is kept, run by run (Nov 29: three runs of a chunk went into the Gatehouse and two were kept; what is not kept cannot be judged).
func test_every_run_that_went_through_is_kept() -> void:
	for c: String in ["through body", "through board", "through legs", "inside", "sunk", "below"]:
		check(Surfaces.most_kept(c) >= 60, "%s: %d" % [c, Surfaces.most_kept(c)])
	check(Surfaces.most_kept("hang") == Surfaces.MAX_EXAMPLES, "the others: %d" % Surfaces.most_kept("hang"))
	check(Surfaces.most_kept("got out") == Surfaces.MAX_WAYS_OUT, "ways out as ever")


## Falls in the fourth tick, as the game says it of a tree.
class InTree extends SkaterSim:
	func _tick_ride(i: SimInput, dt: float) -> void:
		super._tick_ride(i, dt)
		if ticks == 4 and state == S.RIDE:
			_bail("Caught in the tree")


## Nobody skates a tree (Nov 29): who is on one falls, and what he falls for is the tree he is on. Where no tree is, nobody can see why he fell.
func test_who_falls_in_a_tree_can_see_the_tree() -> void:
	for name: String in ["Tree", "floor"]:
		var s := Synth.new()
		s.part(name, "wood")
		s.floor_(-8, -8, 8, 8)
		var w = await _world(s)
		var d := Driver.new()
		d.setup(w, InTree.new())
		d.start_ride(Vector3(0, 0, 0), Vector3.UP, Vector3(0, 0, 1), 4.0, 7)
		for k in 12:
			d.tick()
		var said := d.found.any(func(f): return f.check == "stopped")
		check(said == (name == "floor"), "on a %s: stopped for nothing that can be seen: %s" % [name, said])
