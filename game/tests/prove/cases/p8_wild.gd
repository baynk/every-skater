extends TestCase
## The watcher (guard.gd) must see whoever goes through something, whoever loses the ground or the place, and whoever is put
## down inside something, and must say nothing of a sound skater; and the wild players (wild.gd) must get about and be the
## same again.

const Synth := preload("res://tests/prove/lib/synth.gd")
const Guard := preload("res://tests/prove/lib/guard.gd")
const Wild := preload("res://tests/prove/lib/wild.gd")
const Yard := preload("res://tests/prove/lib/yard.gd")


## Legs that have gone off in the air and have left 0.3 m between body and board.
class Rests extends SkaterSim:
	func legs_seen() -> float:
		return 0.3


## Every hundred ticks, at the 60th, nothing under him (if he rides): taken away after the tick (the simulation would put him
## back).
class Drop extends SkaterSim:
	func tick(i: SimInput, dt: float) -> void:
		super.tick(i, dt)
		if ticks % 100 == 60 and state == S.RIDE:
			pos += Vector3(0, -1.2, 0)


## Falls at tick 20, and then swims on through whatever there is.
class Swim extends SkaterSim:
	func _tick_ride(i: SimInput, dt: float) -> void:
		super._tick_ride(i, dt)
		if ticks == 20 and state == S.RIDE:
			_bail("Hit nothing")
	func _tick_bail(_i: SimInput, dt: float) -> void:
		bail_t += dt
		pos += vel * dt
		if bail_t > 1.5:
			respawn()


## Gets up inside something.
class Bury extends SkaterSim:
	var where := Vector3.ZERO
	func _tick_ride(i: SimInput, dt: float) -> void:
		super._tick_ride(i, dt)
		if ticks == 20 and state == S.RIDE:
			_bail("Hit nothing")
	func respawn() -> void:
		super.respawn()
		pos = where


func _world(s: Synth):
	for c in holder.get_children():
		c.free()
	var w = s.world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	return w


func _yard() -> Synth:
	return Yard.make()


## One skater driven for n ticks from a start, watched. `hands` may set the input of a tick.
func _drive(w, sim: SkaterSim, p: Vector3, v: Vector3, n: int, hands := Callable()) -> Guard:
	sim.setup(WorldQuery.new(w.node.get_world_3d()), w.edges)
	w.tell(sim)
	sim.reset(p, v.normalized() if v.length() > 0.1 else Vector3.RIGHT, 0.0, 7)
	sim.pos = p
	sim.up = Vector3.UP
	sim.fwd = v.normalized() if v.length() > 0.1 else Vector3.RIGHT
	sim.vel = v
	sim.grounded = true
	sim._contact_prev = true
	sim.events.clear()
	var g := Guard.new()
	g.setup(w, sim)
	g.begin()
	var inp := SimInput.new()
	for k in n:
		if hands.is_valid():
			hands.call(inp, k, sim)
		g.before()
		sim.tick(inp, 1.0 / 120.0)
		g.after()
		sim.events.clear()
	return g


func _checks(g: Guard) -> Array:
	return g.events.map(func(e): return e.check)


## How much speed and height a wild player had, and where (cells of 2 m), as the searches of C and D keep it (tools/prove/could.py): height + v2 / 2g, the most of every cell; somebody who has fallen has
## none.
func test_how_much_speed_and_height_a_wild_player_had_is_kept() -> void:
	var w = await _world(Yard.make())
	var wild := Wild.new()
	wild.setup(w)
	wild.note_reach(Vector3(3.0, 1.0, 5.0), Vector3(0, 0, 4.0))
	wild.note_reach(Vector3(3.9, 1.0, 5.9), Vector3(0, 0, 2.0))
	wild.note_reach(Vector3(-0.5, 2.0, 0.5), Vector3.ZERO)
	var got := {}
	for c: Array in wild.reach_cells():
		got[Vector2i(c[0], c[1])] = c[2]
	check(absf(got[Vector2i(1, 2)] - (1.0 + 16.0 / 19.62)) < 0.01, "the most of a cell: %s" % [got])
	check(absf(got[Vector2i(-1, 0)] - 2.0) < 0.01, "cells go to the left of zero too: %s" % [got])
	wild.fresh(3)
	check(wild.reach_cells().is_empty(), "a new player begins with none")
	wild.read()
	wild.play(3, 20.0)
	var cells := wild.reach_cells()
	info["cells of one wild player"] = [cells.size(), cells.map(func(c): return c[2]).max()]
	check(cells.size() > 5, "some cells: %d" % cells.size())
	check(cells.all(func(c): return is_finite(c[2]) and float(c[2]) > -1.0 and float(c[2]) < 60.0), "all of them believable")


func test_a_floor_that_is_fallen_through_is_seen() -> void:
	var w = await _world(_yard())
	var g := _drive(w, Drop.new(), Vector3(0, 0, 0), Vector3(3, 0, 0), 240)
	info["events"] = g.events.map(func(e): return "%d %s" % [e.tick, e.check])
	check(_checks(g).has("below the world") or _checks(g).has("no ground under him"), "fell through: %s" % [g.events])
	check(g.events.all(func(e): return e.tick >= 58), "and not before: %s" % [g.events])


## A skater whose eyes do not see the wall (layer 1 only; everything else he sees is on layer 2 too).
func test_a_wall_that_is_ridden_through_is_seen() -> void:
	var w = await _world(_yard())
	for b in w.node.get_children():
		if b is StaticBody3D:
			var wall: bool = w.objects[w.tri_obj[int(b.get_meta("start"))]].name == "wall"
			# (two bodies a part: one the skater and the guard see, one for looking from behind; the wall's are left to the guard)
			b.collision_layer = (1 if b.collision_layer == 1 else 0) if wall else (3 if b.collision_layer == 1 else 2)
	var ghost := SkaterSim.new()
	var eyes := WorldQuery.new(w.node.get_world_3d(), 2)
	ghost.setup(eyes, w.edges)
	w.tell(ghost)
	ghost.reset(Vector3(6, 0, 0), Vector3.RIGHT, 0.0, 1)
	ghost.pos = Vector3(6, 0, 0)
	ghost.vel = Vector3(6, 0, 0)
	ghost.fwd = Vector3.RIGHT
	ghost.grounded = true
	ghost._contact_prev = true
	ghost.events.clear()
	var g := Guard.new()
	g.setup(w, ghost)
	g.begin()
	var inp := SimInput.new()
	inp.push = true
	for k in 200:
		g.before()
		ghost.tick(inp, 1.0 / 120.0)
		g.after()
		ghost.events.clear()
	info["events"] = g.events.map(func(e): return "%d %s %s" % [e.tick, e.check, e.get("hit", "")])
	check(g.events.any(func(e): return e.check.begins_with("went through") and String(e.get("hit", "")).ends_with("wall")), "rode through the wall: %s" % [g.events])
	check(_checks(g).has("went through: board") and _checks(g).has("went through: hips"), "board and hips: %s" % [_checks(g)])


func test_a_body_that_lies_and_slides_through_is_seen() -> void:
	var w = await _world(_yard())
	var sw := Swim.new()
	var g := _drive(w, sw, Vector3(4, 0, 0), Vector3(12, 0, 0), 260)
	info["events"] = g.events.map(func(e): return "%d %s %s" % [e.tick, e.check, e.get("hit", "")])
	check(_checks(g).has("lying: went through"), "lay and slid through the wall: %s" % [g.events])


func test_somebody_who_gets_up_inside_something_is_seen() -> void:
	var w = await _world(_yard())
	var b := Bury.new()
	b.where = Vector3(-10.5, 0.5, 0)
	var g := _drive(w, b, Vector3(0, 0, 0), Vector3(2, 0, 0), 420)
	info["events"] = g.events.map(func(e): return "%d %s %s" % [e.tick, e.check, e.get("all", "")])
	check(g.events.any(func(e): return String(e.check).begins_with("got up")), "put down in the vault: %s" % [g.events])
	# the same one who gets up where there is room is said nothing of
	var b2 := Bury.new()
	b2.where = Vector3(-4, 0, 4)
	var g2 := _drive(w, b2, Vector3(0, 0, 0), Vector3(2, 0, 0), 420)
	check(not g2.events.any(func(e): return String(e.check).begins_with("got up")), "free: %s" % [g2.events])


## Put back by practice (R): the same must hold; and whoever is put under something low is told of too.
func test_somebody_put_back_somewhere_is_looked_at() -> void:
	var yard := _yard()
	yard.part("low roof")
	yard.box(Vector3(-3, 1.2, -6), Vector3(3, 1.3, -3))
	var w = await _world(yard)
	var s := SkaterSim.new()
	s.setup(WorldQuery.new(w.node.get_world_3d()), w.edges)
	var g := Guard.new()
	g.setup(w, s)
	for q: Array in [[Vector3(-4, 0, 4), ""], [Vector3(-10.5, 0.5, 0), "inside"], [Vector3(0, 0, -4.5), "under something 1.20"], [Vector3(0, 0, 12.0), ""]]:
		s.reset(q[0], Vector3.RIGHT, 4.5)
		s.pos = q[0]
		g.begin()
		g.placed()
		var all: Array = []
		for e in g.events:
			all.append_array(e.all)
		info["%s" % q[0]] = all
		check((q[1] == "") == all.is_empty() and (q[1] == "" or all.any(func(t): return String(t).begins_with(q[1]))), "%s: %s" % [q, all])


## A place the hand moves him to from tick to tick, not the simulation.
func _walk(w, state: int, path: Array) -> Guard:
	var s := SkaterSim.new()
	s.setup(WorldQuery.new(w.node.get_world_3d()), w.edges)
	s.reset(path[0], Vector3.RIGHT, 0.0)
	s.state = state
	s.pos = path[0]
	var g := Guard.new()
	g.setup(w, s)
	g.begin()
	if state == SkaterSim.S.BAIL:
		g.fell()
	for k in range(1, path.size()):
		g.before()
		s.pos = path[k]
		g.after()
	return g


## A board that tips over an edge is for one tick a centimetre inside the corner: that is no passing through. Through a thin plate
## or out of a solid's other side it is.
func test_a_corner_cut_by_a_centimetre_is_no_passing_through() -> void:
	var yard := _yard()
	yard.part("plate")
	yard.box(Vector3(-3, 1.0, -20), Vector3(3, 1.03, -18))
	var w = await _world(yard)
	var up := Vector3.UP * Guard.ROLL
	# (the corner of the ledge is at x 6, y 0.45; of the plate at z -18, y 1.0 to 1.03)
	for q: Array in [
		["past the ledge's corner", Vector3(5.99, 0.47, -9) - up, Vector3(6.01, 0.455, -9) - up, false],
		["1 cm inside the ledge's corner", Vector3(5.99, 0.455, -9) - up, Vector3(6.004, 0.440, -9) - up, false],
		["3 cm inside the ledge's corner", Vector3(5.97, 0.455, -9) - up, Vector3(6.005, 0.415, -9) - up, false],
		["8 cm inside the ledge's corner", Vector3(5.91, 0.455, -9) - up, Vector3(6.005, 0.36, -9) - up, true],
		["down through the plate", Vector3(0, 1.05, -19) - up, Vector3(0, 0.98, -19) - up, true],
		["up through the plate", Vector3(0, 0.98, -19) - up, Vector3(0, 1.05, -19) - up, true],
		["1 cm inside the plate's end", Vector3(0, 1.035, -18.005) - up, Vector3(0, 1.02, -17.995) - up, false],
		["into the ledge and not out again", Vector3(5.9, 0.46, -9) - up, Vector3(5.9, 0.43, -9) - up, true]]:
		var g := _walk(w, SkaterSim.S.RIDE, [q[1], q[2]])
		var told: bool = _checks(g).has("went through: board")
		info[q[0]] = told
		check(told == bool(q[3]), "%s: %s" % [q[0], g.events])


## Whoever has just slid off something when he has lain as long as he does is falling, not lying on nothing; whoever sinks slowly
## with nothing under him is.
func test_who_falls_at_the_end_is_flying_and_who_sinks_is_not() -> void:
	var yard := _yard()
	yard.part("post")
	yard.box(Vector3(-1, 0, -22), Vector3(1, 5, -20))
	var w = await _world(yard)
	for q: Array in [["falls off at the end", true, "flying", false], ["sinks at 1 m/s", false, "nothing", true]]:
		var path: Array = []
		for k in Guard.END + Guard.LATE + 1:
			var p := Vector3(0, 5.0, -20.5)
			if k > Guard.END - 24:
				var t := (k - (Guard.END - 24)) / 120.0
				p = Vector3(0, 5.0 - (0.5 * 9.81 * t * t if q[1] else 1.0 * t), -19.5)
			path.append(p)
		# (put over the edge between two ticks: through nothing)
		var g := _walk(w, SkaterSim.S.BAIL, path)
		info[q[0]] = [g.lay_on, _checks(g)]
		check(g.lay_on == q[2], "%s: %s" % [q[0], g.lay_on])
		check(_checks(g).has("lying: on nothing after 2.5 s") == q[3], "%s: %s" % [q[0], g.events])


## Whoever is just coming over the corner of something when he has lain as long as he does is looked at once more a moment later: he falls by then. Whoever
## hangs there, sinks slowly, or is put on his board again before that second look is told.
func test_who_comes_over_a_corner_at_the_end_is_looked_at_once_more() -> void:
	var yard := _yard()
	yard.part("post")
	yard.box(Vector3(-1, 0, -22), Vector3(1, 5, -20))
	var w = await _world(yard)
	for q: Array in [["over the corner", "corner", "flying", false], ["hangs", "hang", "nothing", true], ["sinks at 1 m/s", "sink", "nothing", true], ["sinks at 1 m/s and is up", "up", "nothing", true]]:
		var path: Array = []
		for k in Guard.END + Guard.LATE + (1 if q[1] != "up" else -1):
			var p := Vector3(0, 5.0, -20.5)
			if k > Guard.END - 20:
				# (at 1 m/s first, as a ball comes over a corner, then as a stone)
				var n := k - (Guard.END - 20)
				var t := maxf(n - 18, 0) / 120.0
				p = Vector3(0, 5.0 - {"corner": minf(n, 18) / 120.0 + t + 0.5 * 9.81 * t * t, "hang": 0.0, "sink": n / 120.0, "up": n / 120.0}[q[1]], -19.5)
			path.append(p)
		var g := _walk(w, SkaterSim.S.BAIL, path)
		if q[1] == "up":
			g.before()
			g.sim.state = SkaterSim.S.RIDE
			g.sim.pos = Vector3(0, 0, -15)
			g.after()
		info[q[0]] = [g.lay_on, _checks(g)]
		check(g.lay_on == q[2], "%s: %s" % [q[0], g.lay_on])
		check(_checks(g).has("lying: on nothing after 2.5 s") == q[3], "%s: %s" % [q[0], g.events])


## A body that is across something for longer than a moment (a wall opposite the one he rides, a plate, a roof he stands in) is seen; one
## that stands beside it, under it or on a wall with room in front of it is not.
func test_a_body_across_something_is_seen() -> void:
	var yard := _yard()
	yard.part("opposite")
	yard.box(Vector3(9.0, 0, -6), Vector3(9.1, 3.0, 6))
	yard.part("roof")
	yard.box(Vector3(-3, 1.2, -6), Vector3(3, 1.3, -3))
	var w = await _world(yard)
	for q: Array in [
		# (the wall's face is at x 10, the plate's far side at 9.1: 0.9 m between them)
		["on a wall with another 0.9 m off it", SkaterSim.S.WALL, Vector3(9.998, 1.2, 0), Vector3.LEFT, 1.38, 12, true],
		["... for four ticks", SkaterSim.S.WALL, Vector3(9.998, 1.2, 0), Vector3.LEFT, 1.38, 4, false],
		["on a wall with room in front of it", SkaterSim.S.WALL, Vector3(10.502, 1.2, 0), Vector3.RIGHT, 1.38, 12, false],
		["in a slot, upright", SkaterSim.S.RIDE, Vector3(9.55, 0, 0), Vector3.UP, 1.38, 12, false],
		["in the air in a slot, leaning over", SkaterSim.S.AIR, Vector3(9.8, 1.0, 0), Vector3(-0.8, 0.6, 0), 1.38, 12, true],
		["standing in a roof", SkaterSim.S.RIDE, Vector3(0, 0, -4.5), Vector3.UP, 1.38, 12, true],
		["ducked under it", SkaterSim.S.RIDE, Vector3(0, 0, -4.5), Vector3.UP, 1.1, 12, false]]:
		var s := SkaterSim.new()
		s.setup(WorldQuery.new(w.node.get_world_3d()), w.edges)
		s.reset(Vector3.ZERO, Vector3.RIGHT, 0.0)
		s.state = q[1]
		s.pos = q[2]
		s.up = q[3]
		s.fwd = Vector3(0, 0, 1)
		s.head = q[4]
		s.wall_t = 1.0
		s.grounded = q[1] == SkaterSim.S.RIDE
		var g := Guard.new()
		g.setup(w, s)
		g.begin()
		for k in int(q[5]):
			g.before()
			g.after()
		var told: bool = _checks(g).has("across something")
		info[q[0]] = told
		check(told == bool(q[6]), "%s: %s" % [q[0], g.events])


## In the air, trunk and head are where his body is: what his legs have brought the board up by, they are nearer to it. Nothing is told of
## one who flies under a beam that his head is under; of one whose head is in it, it is.
func test_in_the_air_the_head_is_where_the_body_is() -> void:
	var yard := _yard()
	yard.part("beam")
	yard.box(Vector3(-2, 2.1, -22.5), Vector3(2, 2.5, -22.0))
	yard.part("roof")
	yard.box(Vector3(-12, 2.1, -23), Vector3(-8, 2.5, -19))
	var w = await _world(yard)
	for q: Array in [
		# (how high the wheels are, and how far legs have brought them up)
		["head under it, the board brought up", SkaterSim.S.AIR, 0.90, 0.30, false],
		["as high, and nothing brought up", SkaterSim.S.AIR, 0.90, 0.0, true],
		["head in it, the board brought up", SkaterSim.S.AIR, 1.20, 0.30, true],
		["on the ground legs bring nothing up", SkaterSim.S.RIDE, 0.90, 0.30, true],
		["head under it, legs that have gone off and have left as much", SkaterSim.S.AIR, 0.90, -0.30, false]]:
		for long: bool in [false, true]:
			var s := SkaterSim.new() if q[3] >= 0.0 else Rests.new()
			s.setup(WorldQuery.new(w.node.get_world_3d()), w.edges)
			s.reset(Vector3.ZERO, Vector3.FORWARD, 0.0)
			s.state = q[1]
			s.legs_T = 0.6
			s.legs_A = q[3]
			s.legs_t = 0.3 if q[3] > 0.0 else -1.0
			s.pos = Vector3(-10, q[2], -21) if long else Vector3(0, q[2], -21.5)
			var g := Guard.new()
			g.setup(w, s)
			g.begin()
			for k in 12 if long else 24:
				g.before()
				if not long:
					s.pos.z -= 0.06
				g.after()
			var told: bool = _checks(g).has("across something") if long else _checks(g).has("went through: head")
			info[q[0] + (", under a roof" if long else "")] = told
			check(told == bool(q[4]), "%s%s: %s" % [q[0], ", under a roof" if long else "", g.events])


## A sound skater who plays wildly is told nothing of.
func test_a_sound_lot_has_nothing_to_tell() -> void:
	var w = await _world(_yard())
	var wild := Wild.new()
	wild.setup(w)
	wild.read()
	info["things"] = {}
	for k in wild.spots:
		info["things"][k] = wild.spots[k].size()
	var ev: Array = []
	for seed_ in 12:
		ev.append_array(wild.play(seed_ + 1, 20.0))
	info["events"] = ev.map(func(e): return "%s %s %s" % [e.check, e.was, e.is])
	info["ticks"] = wild.run_ticks
	for e in ev:
		info["first"] = {"check": e.check, "at": e.at, "hit": e.get("hit", ""), "was": e.was, "is": e.is, "events": e.events, "recent": e.recent}
		break
	check(ev.is_empty(), "%d things: %s" % [ev.size(), ev.slice(0, 2)])


func test_a_thing_that_is_found_can_be_played_again() -> void:
	var w = await _world(_yard())
	var wild := Wild.new()
	wild.setup(w)
	wild.read()
	var got := {}
	# (nothing on a sound lot: so a skater with a hole)
	wild.sim = Drop.new()
	wild.sim.setup(WorldQuery.new(w.node.get_world_3d()), w.edges)
	w.tell(wild.sim)
	wild._fresh = wild.sim.save()
	wild.guard.setup(w, wild.sim)
	for seed_ in 6:
		for e in wild.play(seed_ + 1, 20.0):
			got = e
			break
		if not got.is_empty():
			break
	check(not got.is_empty(), "somebody lost the ground")
	if got.is_empty():
		return
	var tape: PackedByteArray = Marshalls.base64_to_raw(got.tape).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var ev: Array = wild.again(got.episode, tape)
	info["again"] = ev.map(func(e): return [e.check, e.tick])
	info["first"] = [got.check, got.tick, got.episode.kind]
	check(ev.any(func(e): return e.check == got.check and absi(int(e.tick) - int(got.tick)) <= 2), "the same again: %s" % [info])


## They get about, and into all that can be done: each kind of thing happens, at each picture rate.
func test_wild_players_do_get_about() -> void:
	var w = await _world(_yard())
	var wild := Wild.new()
	wild.setup(w)
	wild.read()
	var seen := {}
	var cells := {}
	for seed_ in 12:
		wild.play(seed_ + 100, 20.0)
		for k in wild.seen:
			seen[k] = int(seen.get(k, 0)) + int(wild.seen[k])
		for c in wild.cells:
			cells[c] = true
	var n := {"lock": 0, "wall": 0, "bail": 0, "land": 0, "respawn": 0, "fps30": 0, "fps60": 0, "fps120": 0}
	for k: String in n:
		n[k] = int(seen.get(k, 0))
	info["seen"] = n
	info["cells"] = cells.size()
	check(cells.size() > 300, "they get about: %d squares" % cells.size())
	check(n.bail > 5 and n.land > 20 and n.respawn > 3, "they fall, get up and land: %s" % [n])
	check(n.lock > 3 and n.wall > 0, "they grind and ride walls: %s" % [n])
	check(n.fps30 > 3000 and n.fps60 > 3000 and n.fps120 > 3000, "at each rate: %s" % [n])


## LOCK held up a slope beside a wall (where LOCK gave a hop every tick until Nov 30): they know where that is, and do it.
func test_wild_players_hold_LOCK_up_slopes_beside_walls() -> void:
	var s: Synth = Yard.make()
	s.part("side wall")
	s.box(Vector3(14, -0.05, 4), Vector3(24, 6, 4.4))
	s.box(Vector3(14, -0.05, -4.4), Vector3(24, 6, -4))
	var w = await _world(s)
	var wild := Wild.new()
	wild.setup(w)
	wild.read()
	var list: Array = wild.spots.get("beside", [])
	check(list.size() >= 2 and list.all(func(q): return q.p.x > 15.5 and q.p.x < 19.5 and absf(q.p.z) > 2.0 and absf(q.p.z) < 4.0 and q.d.x > 0.9), "where: %s" % [list.map(func(q): return q.p)])
	var up := 0
	var times := 0
	for seed_ in 60:
		wild.play(seed_ + 300, 20.0)
		up += int(wild.seen.get("ticks of LOCK up beside a wall", 0))
		times += int(wild.seen.get("ups beside a wall", 0))
	info["ups, ticks of LOCK on the slope"] = [times, up]
	check(times >= 4 and up >= 120, "they do it: %d times, %d ticks" % [times, up])
	var none := Wild.new()
	var w2 = await _world(_yard())
	none.setup(w2)
	none.read()
	check(none.spots.get("beside", []).is_empty(), "no wall beside the ramp, none told")
