extends TestCase
## The edge checker must report edges that cannot be ground, that pull, that drop, that are beside nothing, and
## keep quiet about sound ones.

const Synth := preload("res://tests/prove/lib/synth.gd")
const Edges := preload("res://tests/prove/lib/edges.gd")


## Locks whenever the wheels are within 10 cm of an edge and LOCK is held: the skater the brief asks for.
class Perfect extends SkaterSim:
	var wide := 0.10
	var max_deg := 50.0
	var plain := false              # nothing of the game's own law: no lock of its own, and no lean towards an edge
	var high := 0.05                # ... and from so high
	var across := false             # ... and as a slide
	func _aim() -> void:
		if not plain:
			super._aim()
	func _try_lock(old: Vector3, now: Vector3, from_ground: bool, _touch := false) -> bool:
		if not plain and super._try_lock(old, now, from_ground):
			return true
		if from_ground or not (_bits & B_LOCK) or flip_id != "":
			return false
		for id in edges.near(now):
			var a := edges.seg_a[id]
			var ab := edges.seg_b[id] - a
			var L := ab.length()
			var tan := ab / L
			var f := (now - a).dot(tan)
			if f < 0.0 or f > L or (edges.seg_poly[id] == last_poly and lock_cool > 0.0):
				continue
			var c := a + tan * f
			var side := tan.cross(Vector3.UP).normalized()
			var vup := side.cross(tan).normalized()
			var rel := now - c
			var dl := rel.dot(side)
			var dy := rel.dot(vup) + HANGER
			var along := vel.dot(tan)
			var vh := vel - vup * vel.dot(vup)
			if absf(dl) > wide or dy > high or dy < -0.09 or absf(along) < 0.7 or vel.dot(vup) > 0.0:
				continue
			if rad_to_deg(acos(clampf(absf(along) / vh.length(), 0.0, 1.0))) > max_deg:
				continue
			_start_grind(edges.seg_poly[id], edges.seg_index[id], f, along, dl, dy, c, side, vup, across, false)
			return true
		return false


class Deaf extends SkaterSim:
	func _try_lock(_old: Vector3, _now: Vector3, _from_ground: bool, _touch := false) -> bool:
		return false


## Leans a whole metre towards any edge while LOCK is held.
class Leaner extends Perfect:
	func _aim() -> void:
		for id in edges.near(pos):
			var a := edges.seg_a[id]
			var tan := (edges.seg_b[id] - a).normalized()
			var c := a + tan * (pos - a).dot(tan)
			var side := tan.cross(Vector3.UP).normalized()
			var off := (c - pos - vel.slide(tan) * 0.14).dot(side)
			if absf(off) < 1.0 and aim_poly < 0:
				aim_poly = edges.seg_poly[id]
				aim_dv = side * off / 0.12
				aim_t = 0.10
				emit("aim", {"poly": aim_poly, "off": absf(off)})


## Lets go of the edge after a third of a second.
class Butter extends Perfect:
	func _tick_grind(i: SimInput, dt: float) -> void:
		super._tick_grind(i, dt)
		if state == S.GRIND and grind_t > 0.2:
			_leave_grind("end", 0.0, 0.0)


## Lets go a board's half before the end.
class Hasty extends Perfect:
	func _tick_grind(i: SimInput, dt: float) -> void:
		super._tick_grind(i, dt)
		if state == S.GRIND and minf(grind_s, edges.polys[grind_poly].length - grind_s) < 0.16 and grind_t > 0.1:
			_leave_grind("end", 0.0, 0.0)


## Sees nothing in its way while it grinds.
class Blind extends Perfect:
	var _world: World3D
	var _seeing: WorldQuery
	var _blind: WorldQuery
	func setup(world_query: WorldQuery, edge_set: EdgeSet) -> void:
		super.setup(world_query, edge_set)
		_seeing = wq
		_blind = WorldQuery.new(_world, 8)          # nothing is on that layer
	func _tick_grind(i: SimInput, dt: float) -> void:
		wq = _blind
		super._tick_grind(i, dt)
		wq = _seeing


func _world(s: Synth):
	for c in holder.get_children():
		c.free()                        # the last made-up world: two in one place are walls inside walls
	var w = s.world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	return w


func _lot() -> Synth:
	var s := Synth.new()
	s.part("floor")
	s.floor_(-40, -40, 40, 40)
	return s


## A ledge 8 m long, 1.2 m wide and 0.4 m tall.
func _ledge(s: Synth, name := "ledge", half := 4.0) -> void:
	s.part(name, "granite", 4)
	s.box(Vector3(-half, -0.05, -0.6), Vector3(half, 0.4, 0.6))
	s.group = 4
	s.edge([Vector3(-half, 0.4, 0.6), Vector3(half, 0.4, 0.6)], Vector3(0, 0, 1), name)


func _rate(r: Dictionary, tag := "all") -> float:
	var t: Array = r.tries.get(tag, [0, 0, 0])
	return float(t[1]) / maxf(t[0], 1.0)


func _run(w, sim: SkaterSim, poly := 0) -> Dictionary:
	var e := Edges.new()
	e.setup(w, sim)
	return e.do_edge(poly)


func test_a_sound_ledge_with_a_perfect_skater_is_always_ground() -> void:
	var s := _lot()
	_ledge(s)
	var w = await _world(s)
	var r := _run(w, Perfect.new())
	between(_rate(r), 0.97, 1.0, "locked")
	check(int(r.tries.all[0]) > 200, "flights: %s" % [r.tries.all])
	check(r.floating == 0, "the edge lies on the ledge")
	check(r.faults.is_empty(), "faults: %s" % [r.faults.keys()])
	# (main, Nov 27: no more than 0.12 m to the side in all beyond its own flight, as it is and as it is drawn; and its wood has to be there)
	check(r.lock_stats.off_wood <= 0.001 and r.lock_stats.aside_max <= 0.125 and r.lock_stats.aside_drawn_max <= 0.125, "moved aside %s" % [r.lock_stats])
	check(int(r.ends.get("held", 0)) + int(r.ends.get("end", 0)) > 200, "ends: %s" % [r.ends])
	check(int(r.neg.pulled) == 0, "nothing is pulled in: %s" % [r.neg])
	check(r.ground.n >= 2 and r.ground.locked >= r.ground.n * 0.8, "from the ground: %s" % [r.ground])
	check(int(r.full.n) >= 2 and int(r.full.good) == int(r.full.n), "ridden from one end to the other: %s" % [r.full])
	info["tries"] = r.tries.all
	info["skips"] = r.skips
	info["fails"] = r.fails.keys()
	info["neg"] = r.neg.by
	info["ground"] = r.ground
	info["ends"] = r.ends


func test_the_real_skater_on_a_sound_ledge() -> void:
	var s := _lot()
	_ledge(s)
	var w = await _world(s)
	var r := _run(w, null)
	between(_rate(r), 0.3, 1.0, "locked")
	# a third of the flights are ollies on their way down, with legs that put the board down
	check(int(r.tries.get("ollie", [0])[0]) > 50, "ollies: %s" % [r.tries.get("ollie")])
	between(_rate(r, "ollie"), 0.3, 1.0, "ollies that lock")
	var n := 0
	for k: String in r.tries:
		if k.begins_with("fall ") or k == "ollie":
			n += int(r.tries[k][0])
	check(n == int(r.tries.all[0]), "every flight is the one or the other: %d of %s" % [n, r.tries.all])
	# as fast as anybody comes: who pushes with the key held rolls at 8.4 m/s, who pumps at 9.8 (play's step 2)
	for v: float in [SkaterSim.CRUISE_HARD - 0.05, SkaterSim.PUMP_V - 0.1]:
		check(Edges.SPEEDS.any(func(x: float) -> bool: return absf(x - v) < 0.06), "somebody comes at %.2f m/s: %s" % [v, Edges.SPEEDS])
	for x: float in Edges.SPEEDS:
		check(int(r.tries.get("speed %s" % x, [0])[0]) > 20, "%.1f m/s: %s" % [x, r.tries.keys()])
	info["tries"] = r.tries
	info["fails"] = r.fails.keys()
	info["neg"] = r.neg.by
	info["ground"] = r.ground
	info["faults"] = r.faults.keys()
	info["ends"] = r.ends


## Locks on to whatever edge comes, LOCK or no LOCK.
class Grabby extends SkaterSim:
	func _lock_on() -> bool:
		return state == S.AIR or super._lock_on()


## A flight in the middle of an ollie: the board is where the program says it will be, tick by tick, until it is at the edge.
func test_the_board_of_an_ollie_is_where_it_is_reckoned_to_be() -> void:
	var s := _lot()
	_ledge(s)
	var w = await _world(s)
	var e := Edges.new()
	e.setup(w, null)
	var most := 0.0
	var late := 0.0
	var falls := []
	for v: float in [4.2, 3.4]:
		for share: float in [0.72, 0.85, 0.97]:
			var o := e.ollie(v, share, 0.37)
			var legs: Vector3 = o.legs
			check(legs.x >= 0.0 and legs.x < legs.y, "it has left the ground before: %s" % legs)
			falls.append(snappedf(o.fall, 0.01))
			var target := Vector3(0, 3.0, 8.0)
			var vel := Vector3(5.0, -float(o.fall), 1.0)
			var st: Array = e._start(target, vel, Edges.N, 0.37, legs)
			e.d.start_air(st[0], st[1], Vector3.RIGHT, 1, legs, v)
			for k in Edges.N:
				e.d.tick()
				most = maxf(most, e.d.sim.pos.distance_to(e._ballistic(st[0], st[1], k + 1, legs)))
			# and there it is a third of a tick away from the edge, with the speed it was to have
			late = maxf(late, (e.d.sim.pos + e.d.sim.vel * (0.37 / 120.0)).distance_to(target))
			check(absf(e.d.sim.vel.y + float(o.fall)) < 0.35, "it falls %.2f m/s there, reckoned %.2f" % [-e.d.sim.vel.y, o.fall])
	info["falls"] = falls
	check(most < 0.004, "on its way within %.4f m" % most)
	check(late < 0.02, "at the edge within %.4f m" % late)


func test_a_lock_nobody_asked_for_is_told() -> void:
	var s := _lot()
	_ledge(s)
	var w = await _world(s)
	var r := _run(w, Grabby.new())
	check(int(r.unasked.n) >= 8 and int(r.unasked.locked) > int(r.unasked.n) / 2, "without LOCK on to it: %s" % [r.unasked])
	check(r.faults.has("locked without LOCK") and int(r.faults["locked without LOCK"].n) == int(r.unasked.locked), "%s" % [r.faults.keys()])
	check(_rate(r) > 0.3, "what was flown with LOCK is counted beside it: %s" % [r.tries.all])
	r = _run(w, null)
	info["real"] = r.unasked
	check(int(r.unasked.n) >= 8 and int(r.unasked.locked) == 0 and not r.faults.has("locked without LOCK"), "the real skater: %s %s" % [r.unasked, r.faults.keys()])


func test_an_edge_that_cannot_be_ground_is_listed() -> void:
	var s := _lot()
	_ledge(s)
	var w = await _world(s)
	var r := _run(w, Deaf.new())
	check(_rate(r) == 0.0 and int(r.tries.all[0]) > 200, "a deaf skater never locks: %s" % [r.tries.all])
	check(r.verdict == "never", "and it says so: %s" % r.verdict)
	check(not r.fails.is_empty(), "with reasons and an example: %s" % [r.fails.keys()])


func test_an_edge_over_nothing_is_reported() -> void:
	var s := _lot()
	s.part("ghost")
	s.group = 4
	s.edge([Vector3(-4, 0.4, 0.6), Vector3(4, 0.4, 0.6)], Vector3(0, 0, 1), "ghost")
	var w = await _world(s)
	var r := _run(w, Perfect.new())
	check(r.floating == r.points, "every point floats: %d of %d" % [r.floating, r.points])


func test_a_buried_edge_is_skipped_with_the_reason() -> void:
	var s := _lot()
	s.part("hill")
	s.box(Vector3(-8, -0.05, -4), Vector3(8, 3, 4))
	s.group = 4
	s.edge([Vector3(-4, 0.4, 0.6), Vector3(4, 0.4, 0.6)], Vector3(0, 0, 1), "buried")
	var w = await _world(s)
	var r := _run(w, Perfect.new())
	check(int(r.tries.all[0]) == 0 and r.verdict == "untried", "nothing to fly: %s %s" % [r.tries.all, r.verdict])
	check(not r.skips.is_empty(), "reasons: %s" % [r.skips])


func test_a_post_on_the_ledge_is_reported() -> void:
	var s := _lot()
	_ledge(s)
	s.part("post")
	s.box(Vector3(1.0, 0.3, 0.35), Vector3(1.3, 2.4, 0.75))
	var w = await _world(s)
	var r := _run(w, Perfect.new())
	var n := 0
	for k: String in r.ends:
		if k.begins_with("blocked by lot/post"):
			n += int(r.ends[k])
	check(n > 0, "stopped by the post: %s" % [r.ends])
	info["ends"] = r.ends
	info["faults"] = r.faults.keys()


func test_a_bar_at_shin_height_across_the_ledge_is_seen() -> void:
	var s := _lot()
	_ledge(s)
	s.part("bar", "steel")
	s.bar(Vector3(1.0, 0.8, -1.0), Vector3(1.0, 0.8, 1.6), 0.03, false)
	var w = await _world(s)
	var blind := Blind.new()
	blind._world = w.node.get_world_3d()
	var r := _run(w, blind)
	var n := 0
	for k: String in r.faults:
		if k.begins_with("through legs|lot/bar"):
			n += int(r.faults[k].n)
	check(n > 0, "grinding through a bar: %s" % [r.faults.keys()])


func test_a_corner_is_not_the_end_of_a_ledge_unnoticed() -> void:
	var s := _lot()
	s.part("ell", "granite", 4)
	s.box(Vector3(-4, -0.05, -0.6), Vector3(4, 0.4, 0.6))
	s.group = 4
	s.edge([Vector3(-4, 0.4, 0.6), Vector3(0, 0.4, 0.6), Vector3(2, 0.4, 0.6 + 2.0 * tan(deg_to_rad(60.0)))], Vector3(0, 0, 1), "ell")
	var w = await _world(s)
	var r := _run(w, Perfect.new())
	var n := 0
	for k: String in r.ends:
		if k.begins_with("corner"):
			n += int(r.ends[k])
	check(n > 0, "the 60 degree corner ends the grind and is said to: %s" % [r.ends])
	check(not r.faults.has("dropped in the middle"), "and is not a drop: %s" % [r.faults.keys()])


func test_letting_go_in_the_middle_is_seen() -> void:
	var s := _lot()
	_ledge(s)
	var w = await _world(s)
	var r := _run(w, Butter.new())
	check(r.faults.has("dropped in the middle") and int(r.faults["dropped in the middle"].n) > 20, "drops: %s" % [r.faults.keys()])
	check(int(r.full.good) < int(r.full.n), "never to the end: %s" % [r.full])


## An edge that runs into a bank is over where the front truck comes to it, and the wheels go up it: that is its end. Who lets go as far before an end
## with nothing there has been dropped.
func test_where_an_edge_runs_into_a_bank_is_its_end() -> void:
	var s := _lot()
	_ledge(s)
	s.part("bank")
	# (35 degrees: from a gentler one, that begins as level ground does, he comes up off the edge before it: the test after this one)
	s.slope_x(4.0, 6.0, -3.0, 3.0, 0.4, 1.8)
	s.quad(Vector3(4, 0.4, -3), Vector3(4, 0.4, 3), Vector3(4, -0.05, 3), Vector3(4, -0.05, -3))
	var w = await _world(s)
	var r := _run(w, null)
	info["ends"] = r.ends
	check(int(r.ends.get("end: on to what it runs into", 0)) > 5, "he comes to it: %s" % [r.ends])
	check(not r.faults.has("dropped in the middle"), "and is not dropped: %s" % [r.faults.get("dropped in the middle")])
	s = _lot()
	_ledge(s)
	w = await _world(s)
	r = _run(w, Hasty.new())
	info["hasty"] = r.ends
	check(r.faults.has("dropped in the middle") and int(r.faults["dropped in the middle"].n) > 5, "who lets go before the end is seen: %s" % [r.ends])


## Lets go of it half a metre before its end, by himself.
class Leaves extends Perfect:
	func _tick_grind(i: SimInput, dt: float) -> void:
		super._tick_grind(i, dt)
		if state == S.GRIND and minf(grind_s, edges.polys[grind_poly].length - grind_s) < 0.5 and grind_t > 0.1:
			_leave_grind("end", 1.2, 0.0)


## By himself he leaves an edge at its end, and that is where the ground beside has come up to within a wheel's height of it. Before that he has been dropped,
## whatever comes after the edge.
func test_an_edge_ends_where_the_ground_beside_has_come_up() -> void:
	for q: Array in [["ground 5 cm under it beside its ends", 0.35, false, true], ["ground 8 cm under it beside its ends", 0.32, false, false], ["ground 40 cm under it, level ground after it", 0.0, true, false]]:
		var s := _lot()
		_ledge(s)
		for x: float in [-1.0, 1.0]:
			if float(q[1]) > 0.0:
				s.part("bank %s" % x)
				s.box(Vector3(minf(3.0 * x, 14.0 * x), -0.05, 0.6), Vector3(maxf(3.0 * x, 14.0 * x), q[1], 3.0))
			if q[2]:
				s.part("deck %s" % x)
				s.box(Vector3(minf(4.0 * x, 14.0 * x), -0.05, -3), Vector3(maxf(4.0 * x, 14.0 * x), 0.4, 3))
		var w = await _world(s)
		var e := Edges.new()
		e.setup(w, null)
		check(e._beside_up(0, 7.6) == bool(q[3]) and not e._beside_up(0, 4.0), "%s: at its end %s, in its middle %s" % [q[0], e._beside_up(0, 7.6), e._beside_up(0, 4.0)])
		var r := _run(w, Leaves.new())
		info[q[0]] = [r.ends, r.get("up_off", 0.0)]
		check((int(r.ends.get("end: the ground beside has come up", 0)) > 5) == bool(q[3]), "%s: %s" % [q[0], r.ends])
		check(r.faults.has("dropped in the middle") != bool(q[3]), "%s: dropped %s" % [q[0], r.ends])


## A lock moves the board no more than a hand's breadth to the side in all, as it is and as it is drawn; who brings it over from a third of a metre is told, at
## once or little by little, and so is who only draws it so.
class Glides extends Perfect:
	var over := 0.0
	func tick(i: SimInput, dt: float) -> void:
		super.tick(i, dt)
		if events.any(func(e): return e.e == "lock"):
			over = 0.25
		if state == S.GRIND and over > 0.0:
			# (drawn a quarter of a metre off, and eased over)
			snap_off = fwd.cross(up) * over
			over -= 0.02
		elif over > 0.0:
			over = 0.0


func test_a_lock_that_moves_the_board_aside_is_told() -> void:
	for q: Array in [["as it should be", "perfect", false, false], ["from 0.3 m, at once", "wide", true, false], ["drawn 0.25 m off", "drawn", false, true]]:
		var s := _lot()
		_ledge(s)
		var w = await _world(s)
		var sim = Glides.new() if q[1] == "drawn" else Perfect.new()
		sim.plain = true
		sim.wide = 0.30 if q[1] == "wide" else 0.10
		var r := _run(w, sim)
		info[q[0]] = [r.lock_stats.aside_max, r.lock_stats.aside_drawn_max, r.faults.keys()]
		var moved: int = r.faults.get("moved aside over 0.12 m", {"n": 0}).n
		var drawn: int = r.faults.get("drawn aside over 0.12 m", {"n": 0}).n
		check((moved > 3) == bool(q[2]), "%s: moved aside %d times" % [q[0], moved])
		check((drawn > 20) == bool(q[3]) or bool(q[2]), "%s: drawn aside %d times, %s" % [q[0], drawn, r.faults.get("drawn aside over 0.12 m", {"examples": []}).examples.slice(0, 1)])


## In a grind sim.pos is the line of the edge, whatever of the board is on it: what comes down with its tail there lies with its middle a quarter of a metre
## beside it, and has not been moved. (Who is dragged so far is told: "from 0.3 m, at once" above.)
func test_it_is_the_board_that_is_moved_and_not_the_point_on_the_edge() -> void:
	var s := _lot()
	_ledge(s)
	var w = await _world(s)
	var e := Edges.new()
	e.setup(w, null)
	e.do_edge(0)
	e.r.faults.clear()
	var types := {}
	var none := {}
	var f: Dictionary = e._frame(0, 4.0)
	# (three angles: at 5 degrees alone three of 24 of them are nose or tail slides on 9e3f529 (LOCK without a lean takes what he comes down on, Nov 27), and the old eight are asked of all)
	for m in 72:
		var n := m % 24
		var o := {"poly": 0, "s": 3.0 + 0.1 * n, "dirn": 1 if n % 2 == 0 else -1, "side": f.sides[0][1], "side_name": "open", "angle": [5.0, 15.0, 30.0][m / 24], "speed": 5.5, "n": n, "fps": 120, "fall": 2.3, "phase": 0, "sub": 0.3, "early": 18, "off": 0.20 + 0.01 * (n % 10), "sideways": true, "hold": 40}
		var res: Dictionary = e._fly(o)
		if res.skip == "" and res.locked:
			types[e.d.sim.grind_type] = int(types.get(e.d.sim.grind_type, 0)) + 1
			check(res.lat[0] < 0.10 and res.lat[1] < 0.10, "%s: moved %.3f, drawn %.3f" % [e.d.sim.grind_type, res.lat[0], res.lat[1]])
		else:
			var k := "%s, %.2f m beside it" % [res.skip if res.skip != "" else res.why, o.off]
			none[k] = int(none.get(k, 0)) + 1
	info["grinds"] = types
	info["none"] = none
	# (most of them are brought round to where they go before they are there: three of 24 on 9e3f529)
	check(int(types.get("noseslide", 0)) + int(types.get("tailslide", 0)) >= 8, "its nose or its tail is on the edge: %s" % [types])
	# (and its wood is where the board is turned to, whatever way he flies; it is drawn where it lies, not a quarter of a metre from where he is)
	for k: String in ["moved aside over 0.12 m", "drawn aside over 0.12 m", "locked from further than its wood reaches", "lock distance over what the game says", "drawn apart|lot/ledge|AIR>GRIND"]:
		check(not e.r.faults.has(k), "%s: %s" % [k, e.r.faults.get(k, {"examples": []}).examples.slice(0, 1).map(func(x): return x.fault)])


## ... and that is where it must not go through anything: a plate beside the edge that the line of the edge misses by 12 cm.
func test_a_board_that_lies_beside_its_edge_is_looked_at_where_it_lies() -> void:
	var told := {}
	for plate: bool in [true, false]:
		var s := _lot()
		_ledge(s)
		if plate:
			s.part("plate")
			s.box(Vector3(0.14, 0.2, 0.72), Vector3(0.17, 0.75, 0.98))
		var w = await _world(s)
		var b := Blind.new()
		b.wide = 0.0
		b._world = w.node.get_world_3d()
		var e := Edges.new()
		e.setup(w, b)
		e.do_edge(0)
		e.r.faults.clear()
		var f: Dictionary = e._frame(0, 4.0)
		var n_ := 0
		for n in 60:
			var o := {"poly": 0, "s": [3.0, 5.2][n % 2] + 0.02 * n, "dirn": 1 if n % 2 == 0 else -1, "side": f.sides[0][1], "side_name": "open", "angle": 5.0, "speed": 5.5, "n": n, "fps": 120, "fall": 2.3, "phase": 0, "sub": 0.3, "early": 18, "off": 0.20 + 0.01 * (n % 10), "sideways": true, "hold": 60}
			var res: Dictionary = e._fly(o)
			n_ += int(res.skip == "" and res.locked and e.d.sim.last_poly <= 0)
		told[plate] = [n_, e.r.faults.keys()]
	info["told"] = told
	check(told[true][1].any(func(k): return String(k).begins_with("through board|lot/plate")), "what stands where the board is: %s" % [told])
	check(not told[false][1].any(func(k): return String(k).begins_with("through board")), "and nothing where nothing stands: %s" % [told])


## A lean is what he does beyond his own way, and that can be told as long as there is one: where his own way comes to something (a landing, a wall, a clip)
## it is over, and what he does after that, over the edge by then, is no lean at 10 m/s.
func test_a_lean_is_told_as_long_as_his_own_way_goes() -> void:
	var s := _lot()
	_ledge(s)
	var w = await _world(s)
	var e := Edges.new()
	e.setup(w, null)
	e.do_edge(0)
	# straight at the face of the ledge, lower than its top; and down on to the ground beside it
	for q: Array in [["its face", Vector3(0.0, 0.30, 2.0), Vector3(0.0, 0.0, -4.0), 60], ["the ground", Vector3(0.0, 0.30, 3.0), Vector3(4.0, 0.0, 0.0), 90]]:
		var own: PackedVector3Array = e._without_edges(func() -> void: e.d.start_air(q[1], q[2], (q[2] as Vector3).normalized(), 1, Vector3.ZERO, SkaterSim.POP_V_MIN), q[3], func(_k: int) -> void: pass)
		info[q[0]] = own.size()
		check(own.size() > 8 and own.size() < int(q[3]) - 4, "%s: %d places" % [q[0], own.size()])
		var most := 0.0
		for k in range(2, own.size()):
			most = maxf(most, ((own[k] - 2.0 * own[k - 1] + own[k - 2]) / (1.0 / 120.0) - Vector3(0, -9.81 / 120.0, 0)).length())
		check(most < 0.6, "%s: nothing has thrown him about in it (%.2f m/s in one tick)" % [q[0], most])
		check(is_equal_approx(e._own_at(own, own.size() + 11, Vector3.RIGHT), (own[-1] + (own[-1] - own[-2]) * 12.0).x), "%s: and after it he is reckoned to go on as he went" % q[0])
	# leaning jumps whose own way ends at the ledge, and at all heights over it
	e.r.faults.clear()
	var f: Dictionary = e._frame(0, 4.0)
	var n_ := 0
	for n in 60:
		var o := {"poly": 0, "s": 3.0 + 0.05 * n, "dirn": 1 if n % 2 == 0 else -1, "side": f.sides[0][1], "side_name": "open", "angle": [5.0, 15.0, 30.0][n % 3], "speed": [4.0, 6.5, 9.0][n % 3], "n": n, "fps": 120, "fall": [1.6, 2.3, 3.2][(n / 3) % 3], "phase": 0, "sub": 0.3, "early": [18, 42][n % 2], "off": [0.15, 0.25, 0.40, 0.60][n % 4], "sideways": false, "hold": 40, "stick": true}
		var res: Dictionary = e._fly(o)
		n_ += int(res.skip == "" and res.locked)
	check(n_ > 20, "they lock: %d of 60" % n_)
	# ... and across the edge at all angles, with a lean that stops him over it: what the stick alone would have steered is not his lean's doing (the edge takes the
	# stick's drift away), and what he flies on in the tick of the lock is no moving aside (9e3f529: 1.26 m/s and 0.156 m told of a lean of 1.0 and a lock of 0.111)
	var r_ := 0
	for n in 144:
		var sd: Array = f.sides[n % 2]
		var o := {"poly": 0, "s": 2.5 + 0.02 * n, "dirn": 1 if n % 4 < 2 else -1, "side": sd[1], "side_name": sd[0], "angle": [15.0, 30.0][(n / 4) % 2], "speed": [4.0, 6.5, 9.0][(n / 8) % 3], "n": n, "fps": 120, "fall": [1.6, 2.3, 3.2][(n / 24) % 3], "phase": n % 4, "sub": fmod(n * 0.41, 1.0), "early": [18, 42][(n / 3) % 2], "off": [0.25, 0.40, 0.60][(n / 6) % 3], "sideways": false, "hold": 40, "stick": true}
		var res: Dictionary = e._fly(o)
		r_ += int(res.skip == "" and res.locked)
	info["across"] = [r_, e.r.faults.keys()]
	check(r_ > 30, "they lock: %d of 144" % r_)
	for k: String in ["leaned faster than 1.1 m/s", "leaned further than a lean goes", "moved aside at the lock over 0.12 m", "drawn aside at the lock over 0.12 m"]:
		check(not e.r.faults.has(k), "%s: %s" % [k, e.r.faults.get(k, {"examples": []}).examples.slice(0, 1).map(func(x): return x.fault)])


## Nobody is taken down to an edge from higher than 0.10 m (this program's own number: PROMPT says believable, and never pulled in from a distance); bars are taken from up to 0.12 m, where a truck is on them first (main, Nov 27: with 0.10 shaken hands land 27
## of 40), and how often that happens is told, not hidden.
func test_how_high_over_an_edge_he_is_taken() -> void:
	for q: Array in [["ledge", "ledge", 0.085, 0, false], ["ledge from 0.115 m", "ledge", 0.115, 0, true], ["rail", "rail", 0.085, 0, false], ["rail from 0.115 m", "rail", 0.115, 1, false], ["rail from 0.14 m", "rail", 0.14, 1, true]]:
		var s := _lot()
		if q[1] == "ledge":
			_ledge(s)
		else:
			s.part("rail", "steel", 5)
			s.bar(Vector3(-4, 0.5, 0), Vector3(4, 0.5, 0), 0.03, true, "rail")
		var w = await _world(s)
		var sim := Perfect.new()
		sim.plain = true
		sim.high = q[2]
		var r := _run(w, sim)
		info[q[0]] = [r.lock_stats.n, r.lock_stats.bars, r.lock_stats.bar_high, r.lock_stats.bar_high_max, r.faults.get("lock height over 0.10 m", {"n": 0}).n, r.faults.get("lock height over 0.12 m", {"n": 0}).n]
		check((int(r.lock_stats.bars) > 20) == (q[1] == "rail"), "%s: %s" % [q[0], info[q[0]]])
		check((int(r.lock_stats.bar_high) > 10) == (int(q[3]) > 0), "%s: from between 0.10 and 0.12 m: %s" % [q[0], info[q[0]]])
		check((r.faults.has("lock height over 0.10 m") if q[1] == "ledge" else r.faults.has("lock height over 0.12 m")) == bool(q[4]), "%s: told %s" % [q[0], r.faults.keys()])
		check(not (r.faults.has("lock height over 0.12 m") and q[1] == "ledge") and not (r.faults.has("lock height over 0.10 m") and q[1] == "rail"), "%s: by its own limit: %s" % [q[0], r.faults.keys()])


func test_a_magnet_is_seen() -> void:
	var s := _lot()
	_ledge(s)
	var w = await _world(s)
	var m := Perfect.new()
	m.wide = 0.7
	var r := _run(w, m)
	# (60 cm to the side of a flight that is no jump any more is over what the stated help does)
	check(int(r.neg.by["late 0.60"][1]) >= 2 and int(r.neg.pulled) >= int(r.neg.by["late 0.60"][1]), "locks from a distance: %d pulled, %s" % [r.neg.pulled, r.neg.by])
	check(r.faults.has("pulled in from a distance"), "said so: %s" % [r.faults.keys()])
	check(r.faults.has("moved aside over 0.12 m") and int(r.lock_stats.over_10) > 10, "and how far it moves him: %s" % [r.faults.keys()])
	check(r.faults.has("lock distance over what the game says"), "over what it says of itself too: %s" % [r.faults.keys()])
	var l := _run(w, Leaner.new())
	# (traced, Nov 28. From the ground he leans 0.40, 0.67 and 0.70 m, where 0.35 is allowed. In the air: of the six flights 0.60 m beside, the one at 15 degrees came at 6.5 m/s when there
	# were three speeds and is pulled 0.44 m; with four it comes at 4.0 and does not lock. So the air is asked by flights of its own, at 15 degrees and every speed but the slowest)
	check(l.faults.has("leaned further than a lean goes"), "leaning a metre is too much, from the ground: %s" % [l.faults.keys()])
	var n := _flights(_edges_of(w, Leaner.new()), [[0.60, 15.0, 6.5, true, false], [0.60, 15.0, 8.4, true, false], [0.60, 15.0, 9.7, true, false]], 12)
	info["a metre in the air"] = n
	check(int(n.faults.get("pulled sideways in flight", 0)) >= 9, "and in the air: %s" % [n])


## Goes to the side for an edge, at so many m/s and so far at the most: when the stick asks him to (or without, or before it does, or in one go).
class Asker extends Perfect:
	var v := 1.0
	var most := 0.33
	var asked := true               # only with the stick towards the edge
	var early := false              # from the beginning, whatever LOCK and stick say
	var gone := 0.0
	func tick(i: SimInput, dt: float) -> void:
		plain = true
		if state == S.AIR and (early or i.lock):
			for id in edges.near(pos + vel * 0.15):
				var a := edges.seg_a[id]
				var tan := (edges.seg_b[id] - a).normalized()
				var side := tan.cross(Vector3.UP).normalized()
				var t := clampf((a.y - pos.y) / minf(vel.y, -0.3), 0.0, 0.4) if vel.y < 0.0 else 0.3
				var off := (a - pos - vel * t).dot(side)
				var right := Vector3(vel.x, 0, vel.z).cross(Vector3.UP)
				if absf(off) > 1.0 or (asked and not early and i.x * signf(off * side.dot(right)) < 0.5):
					continue
				var by := clampf(off, -v * dt, v * dt)
				if gone + absf(by) <= most:
					pos += side * by
					gone += absf(by)
				break
		elif state != S.AIR:
			gone = 0.0
		super.tick(i, dt)


## What is the player's own doing is a lean: with the stick towards the edge, not before it is there, smooth, no faster than 1.1 m/s and no further than it goes.
## All else is moved aside.
func test_a_lean_is_the_players_own_doing() -> void:
	for q: Array in [
		# what, speed, how far, only when asked, from the beginning, what is told
		# (the stick steers him in the air as well, by up to a fifth of a metre a second)
		["a lean as it should be", 0.75, 0.33, true, false, []],
		["without being asked", 1.0, 0.33, false, false, ["moved aside over 0.12 m"]],
		["too fast", 2.6, 0.33, true, false, ["leaned faster than 1.1 m/s"]],
		["before he asks", 1.0, 0.33, true, true, ["leaned before he asked", "moved aside over 0.12 m"]],
		["further than it goes", 3.0, 0.95, true, false, ["leaned further than a lean goes", "leaned faster than 1.1 m/s"]]]:
		var s := _lot()
		_ledge(s)
		var w = await _world(s)
		var a := Asker.new()
		a.v = q[1]
		a.most = q[2]
		a.asked = q[3]
		a.early = q[4]
		var r := _run(w, a)
		var told: Array = ["moved aside over 0.12 m", "moved aside at the lock over 0.12 m", "leaned further than a lean goes", "leaned faster than 1.1 m/s", "leaned before he asked"].filter(func(k): return r.faults.has(k))
		info[q[0]] = [told.map(func(k): return "%s %d" % [k, r.faults[k].n]), r.neg.by]
		for k: String in q[5]:
			check(told.has(k), "%s: %s" % [q[0], told])
		if (q[5] as Array).is_empty():
			check(told.is_empty(), "%s: %s" % [q[0], told.map(func(k): return [k, r.faults[k].examples.slice(0, 1)])])
			check(int(r.neg.by["held stick 0.25"][1]) > 0, "and it comes to an edge a quarter of a metre beside his flight: %s" % [r.neg.by])
			# (one of the six comes at 45 degrees and is over it as it is)
			check(int(r.neg.by["held 0.25"][1]) <= 1 and int(r.neg.by["held 0.40"][1]) == 0, "and not without the stick: %s" % [r.neg.by])


func _share(by: Dictionary, k: String) -> float:
	var q: Array = by.get(k, [0, 0, 0])
	return float(q[1] + q[2]) / maxf(q[0], 1.0)


func test_how_far_to_the_side_a_jump_from_the_ground_reaches() -> void:
	var s := _lot()
	_ledge(s, "ledge", 11.0)
	var w = await _world(s)
	var r := _run(w, null)
	check(int(r.side.n) > 20, "jumps beside it: %d, %s" % [r.side.n, r.side.skips])
	info["by"] = r.side.by
	info["missed"] = [r.side.must, r.side.missed_help]
	# (main, Nov 27: whoever holds the stick to it leans to it; whoever does not is not brought there)
	between(_share(r.side.by, "pop stick 0.30"), 0.9, 1.0, "30 cm beside it, with the stick towards it")
	check(_share(r.side.by, "pop 0.45") == 0.0 and _share(r.side.by, "late 0.45") == 0.0, "45 cm beside it, the stick not towards it: nothing: %s" % [r.side.by])
	check(int(r.side.pulled) == 0, "nobody is pulled: %s" % [r.side.by])
	for k: String in ["moved aside over 0.12 m", "moved aside at the lock over 0.12 m", "leaned further than a lean goes", "leaned faster than 1.1 m/s"]:
		check(not r.faults.has(k), "%s: %s" % [k, r.faults.get(k, {"n": 0}).n])
	var m := Perfect.new()
	m.wide = 0.95
	r = _run(w, m)
	check(int(r.side.pulled) > 0, "a magnet is seen from the ground too: %s" % [r.side.by])
	# (more than 4 that must lock, as it was until 31dec32f: the ledge of 11 m has four of them since main's order of Nov 27 (LOCK without a lean takes what he comes down on), so the one who never
	# goes to it is asked at a ledge of 22 m; a bigger sample of the same thing, not another limit)
	var long := _lot()
	_ledge(long, "ledge", 22.0)
	var w2 = await _world(long)
	r = _run(w2, Deaf.new())
	check(int(r.side.must) > 4 and int(r.side.missed_help) == int(r.side.must), "and one who never goes to it: %s of %s" % [r.side.missed_help, r.side.must])
	check(r.faults.has("a lean that was asked for did not come"), "said so: %s" % [r.faults.keys()])


## Goes up (or down) for an edge: while he is still leaving the ground, as the game says; or at any time, or more than a jump is.
class Lifter extends Perfect:
	var by := 0.6
	var late := false
	var says := true
	var full := false               # the jump was a full one already
	func _aim() -> void:
		super._aim()
		if full and not was_full:
			# (it has been a full one all along: told a tick before)
			was_full = true
			pop_v = POP_V_MAX
			return
		if aim_poly < 0 or aim_vy != 0.0 or lifted or (late and air_t < 0.15):
			return
		lifted = true
		vel.y += by
		if says:
			emit("aim", {"poly": aim_poly, "off": aim_total, "fit": by})
	var lifted := false
	var was_full := false
	func _to_air(kind: String, jump := Vector3.ZERO) -> void:
		super._to_air(kind, jump)
		lifted = false
		was_full = false


## With LOCK held from the pop on the jump is the size the edge needs, and the event says how much was added. Nothing else lifts.
func test_a_lift_is_seen() -> void:
	var s := _lot()
	_ledge(s)
	var w = await _world(s)
	var sound := _run(w, SkaterSim.new())
	check(not sound.faults.has("pulled up or down in flight"), "as it is: %s" % [sound.faults.get("pulled up or down in flight", {})])
	check(not sound.faults.has("lock distance over what the game says"), "as it is: %s" % [sound.faults.keys()])
	for q: Array in [["without saying so", 0.6, false, false, false], ["late", 0.6, true, true, false], ["more than a jump is", 0.6, false, true, true], ["down", -0.9, true, true, false]]:
		var l := Lifter.new()
		l.by = q[1]
		l.late = q[2]
		l.says = q[3]
		l.full = q[4]
		var r := _run(w, l)
		info[q[0]] = int(r.faults.get("pulled up or down in flight", {"n": 0}).n)
		check(int(info[q[0]]) > 0, "%s: %s" % [q[0], r.faults.keys()])


func test_a_jump_at_something_else_is_not_counted() -> void:
	# a wall stands between him and the edge
	var s := _lot()
	_ledge(s)
	s.part("wall", "brick")
	s.box(Vector3(-6, 0, 0.7), Vector3(6, 2.5, 0.8))
	var w = await _world(s)
	var r := _run(w, Deaf.new())
	check(int(r.side.must) == 0, "nobody has to get through a wall: %s %s" % [r.side.must, r.side.skips])


func test_a_rail_that_comes_down_under_the_flight_is_not_a_pull() -> void:
	# beside it where it was meant to be, but the rail falls as the flight does: they meet further on
	var s := _lot()
	s.part("hand rail", "steel", 6)
	s.group = 6
	s.bar(Vector3(-5, 3.4, 0), Vector3(1, 0.4, 0), 0.03, true, "hand rail")
	var w = await _world(s)
	var r := _run(w, Perfect.new())
	check(int(r.tries.all[1]) > 30, "it is ground: %s" % [r.tries.all])
	check(not r.faults.has("pulled in from a distance"), "and nobody is pulled: %s %s" % [r.neg, r.faults.get("pulled in from a distance", {}).get("examples", [])])
	info["neg"] = r.neg


func test_locking_square_to_the_edge_is_seen() -> void:
	var s := _lot()
	_ledge(s)
	var w = await _world(s)
	var m := Perfect.new()
	m.max_deg = 89.0
	var e := Edges.new()
	e.setup(w, m)
	var r: Dictionary = e.do_edge(0, true)
	check(r.faults.has("lock angle over 50"), "locks at 70 degrees: %s" % [r.faults.keys()])


func test_a_rail_and_a_handrail() -> void:
	var s := _lot()
	s.part("rail", "steel", 5)
	s.group = 5
	s.bar(Vector3(-4, 0.40, 0), Vector3(4, 0.40, 0), 0.03, true, "rail")
	s.group = 6
	s.part("hand", "steel", 6)
	s.bar(Vector3(10, 1.4, 0), Vector3(14, 0.4, 0), 0.03, true, "hand")
	var w = await _world(s)
	var r := _run(w, Perfect.new(), 0)
	between(_rate(r), 0.9, 1.0, "rail")
	check(r.floating == 0, "on the bar")
	r = _run(w, Perfect.new(), 1)
	between(_rate(r), 0.8, 1.0, "handrail")
	info["tries"] = r.tries.all
	info["fails"] = r.fails.keys()


func test_coping_is_ground_from_the_ramp() -> void:
	var s := _lot()
	s.part("ramp", "smooth", 7)
	s.group = 7
	var lip := s.quarter_x(4.0, -4.0, 4.0, 2.0, 84.0)
	s.quad(Vector3(lip.x, lip.y, -4), Vector3(lip.x, lip.y, 4), Vector3(lip.x + 4, lip.y, 4), Vector3(lip.x + 4, lip.y, -4))
	s.edge([Vector3(lip.x, lip.y, -4), Vector3(lip.x, lip.y, 4)], Vector3(-1, 0, 0), "coping", "coping")
	var w = await _world(s)
	var r := _run(w, null, 0)
	check(r.lip.n >= 8 and r.lip.locked > r.lip.n * 0.5, "up the ramp with LOCK held: %s" % [r.lip])
	info["lip"] = r.lip
	info["tries"] = r.tries.all
	r = _run(w, Deaf.new(), 0)
	check(r.lip.n >= 8 and r.lip.locked == 0, "a deaf one never: %s" % [r.lip])


# ---- toys for what the edges of the level showed first (9e3f529, Nov 27) ------------------------------

## Comes across an edge with the stick the way he goes, and is held over it, against the stick, by so many m/s; what the stick alone would have steered him is taken away meanwhile.
class Brakes extends Perfect:
	var v := 1.0
	var gone := 0.0
	func tick(i: SimInput, dt: float) -> void:
		plain = true
		if state == S.AIR and i.lock and absf(i.x) > 0.5 and not edges.polys.is_empty():
			var r := Vector3(vel.x, 0, vel.z).normalized().cross(Vector3.UP)
			vel -= r * i.x * DRIFT * dt
			if gone < 0.30:
				pos -= r * signf(i.x) * v * dt
				gone += v * dt
		elif state != S.AIR:
			gone = 0.0
		super.tick(i, dt)


## Flights of a list: [off, angle, speed, stick, sideways], at so many places.
func _flights(e, list: Array, places := 8, early := 18) -> Dictionary:
	var f: Dictionary = e._frame(0, 4.0)
	var n := {"locked": 0, "skipped": 0, "other": {}, "faults": {}}
	e.r.faults.clear()
	for q: Array in list:
		for k in places:
			var o := {"poly": 0, "s": 2.6 + 0.35 * k, "dirn": 1 if k % 2 == 0 else -1, "side": f.sides[k % 2][1], "side_name": f.sides[k % 2][0], "angle": q[1], "speed": q[2], "n": k, "fps": 120, "fall": 2.3, "phase": 0, "sub": 0.1 * k, "early": early, "off": q[0], "sideways": q[4], "hold": 40, "stick": q[3]}
			var res: Dictionary = e._fly(o)
			if res.skip != "":
				n.skipped += 1
			elif res.locked:
				n.locked += 1
			else:
				n.other[res.why] = int(n.other.get(res.why, 0)) + 1
	for k: String in e.r.faults:
		n.faults[k] = e.r.faults[k].n
	return n


func _edges_of(w, sim: SkaterSim):
	var e := Edges.new()
	e.setup(w, sim)
	e.do_edge(0)
	return e


func test_a_lean_against_the_stick_is_no_faster_for_what_the_stick_would_have_done() -> void:
	for q: Array in [[1.0, false], [1.5, true]]:
		var s := _lot()
		_ledge(s)
		var w = await _world(s)
		var b := Brakes.new()
		b.v = q[0]
		var n := _flights(_edges_of(w, b), [[-0.22, 15.0, 6.5, true, false], [-0.22, 30.0, 6.5, true, false], [-0.15, 30.0, 4.0, true, false]], 12, 24)
		info["held by %.1f m/s" % q[0]] = n
		check(n.locked > 12, "he is held over it: %s" % [n])
		check(n.faults.has("leaned faster than 1.1 m/s") == bool(q[1]), "held by %.1f m/s: %s" % [q[0], n])


## What he flies on in the very tick of the lock is his own flight: across the edge at 45 degrees that is 5 cm, and a slide lies 9 cm behind it.
func test_the_tick_of_the_lock_has_his_own_flight_in_it() -> void:
	var s := _lot()
	_ledge(s)
	var w = await _world(s)
	var sim := Perfect.new()
	sim.plain = true
	sim.across = true
	var n := _flights(_edges_of(w, sim), [[0.0, 45.0, 9.0, false, true], [0.03, 45.0, 9.0, false, true], [0.06, 45.0, 8.0, false, true], [-0.03, 45.0, 9.0, false, true], [0.0, 30.0, 9.0, false, true]] + [0.06, 0.03, 0.0, -0.03, -0.06, -0.09, -0.12, -0.15, -0.18].map(func(off: float) -> Array: return [off, 45.0, 9.0, false, true]), 12)
	info["across it"] = n
	check(n.locked > 20, "he locks: %s" % [n])
	check(not n.faults.has("moved aside over 0.12 m"), "nobody has moved him: %s" % [n])
	var m := Perfect.new()
	m.plain = true
	m.wide = 0.24
	var n2 := _flights(_edges_of(w, m), [[0.20, 5.0, 9.0, false, true], [-0.20, 5.0, 9.0, false, true]], 12)
	info["and from 0.20 m beside"] = n2
	check(n2.faults.has("moved aside over 0.12 m"), "who is moved is told: %s" % [n2])


## Touches something on his way, early in the flight, and is thrown aside by it: with an event or without one, with LOCK up.
class Thrown extends Perfect:
	var by := 0.8
	var says := true
	var _t := 0
	func tick(i: SimInput, dt: float) -> void:
		plain = true
		super.tick(i, dt)
		_t = _t + 1 if state == S.AIR else 0
		if _t == 6:
			var r := Vector3(0, 0, signf(0.6 - pos.z))
			vel += r * by
			if says:
				emit("bump", {"n": r, "dv": by})


func test_who_has_touched_something_is_not_told_as_pulled_in() -> void:
	for q: Array in [["with an event", 0.8, true, false], ["without one", 0.8, false, false], ["a nudge in every flight, and nothing said of it", 0.25, false, true]]:
		var s := _lot()
		_ledge(s)
		var w = await _world(s)
		var t := Thrown.new()
		t.by = q[1]
		t.says = q[2]
		t.wide = 0.12
		var n := _flights(_edges_of(w, t), [[0.28, 5.0, 6.5, false, false], [0.22, 5.0, 6.5, false, false], [0.15, 5.0, 6.5, false, false], [0.06, 5.0, 6.5, false, false], [0.10, 5.0, 4.0, false, false]], 12)
		info[q[0]] = n
		var told: int = int(n.faults.get("moved aside over 0.12 m", 0)) + int(n.faults.get("pulled in from a distance", 0)) + int(n.faults.get("pulled sideways in flight", 0))
		check(n.locked > 6, "%s: he locks: %s" % [q[0], n])
		check((told > 0) == bool(q[3]), "%s: told %d, %s" % [q[0], told, n])


## Is pushed aside by something he is too near to, at the start of his flight with LOCK up, or with LOCK down: his place is put right and his speed is not.
class Pushed extends Perfect:
	var by := 0.09
	var at := 2
	var only_up := true
	var _t := 0
	func tick(i: SimInput, dt: float) -> void:
		plain = true
		_t = _t + 1 if state == S.AIR else 0
		super.tick(i, dt)
		if _t == at and (not i.lock or not only_up):
			pos += Vector3(0, 0, signf(0.6 - pos.z)) * by


func test_whose_place_is_put_right_before_he_asks_is_not_told_as_moved() -> void:
	for q: Array in [["at the start of his flight", 2, true, false], ["with LOCK down", 36, false, true]]:
		var s := _lot()
		_ledge(s)
		var w = await _world(s)
		var p := Pushed.new()
		p.at = q[1]
		p.only_up = q[2]
		p.wide = 0.12
		var n := _flights(_edges_of(w, p), [[0.14, 5.0, 6.5, false, false], [0.10, 5.0, 6.5, false, false], [0.16, 5.0, 4.0, false, false], [0.14, 5.0, 8.4, true, false]], 12)
		info[q[0]] = n
		var told := 0
		for k: String in ["moved aside over 0.12 m", "pulled in from a distance", "pulled sideways in flight", "leaned before he asked", "leaned faster than 1.1 m/s", "leaned further than a lean goes"]:
			told += int(n.faults.get(k, 0))
		check(n.locked > 10, "%s: he locks: %s" % [q[0], n])
		check((told > 0) == bool(q[3]), "%s: told %d, %s" % [q[0], told, n])


## Makes his jump higher for the edge he leans to: he comes down on it a tenth of a second later than he would have.
class Higher extends Perfect:
	var v := 1.1
	var made := false
	func tick(i: SimInput, dt: float) -> void:
		plain = true
		if state == S.AIR and i.lock and not made:
			made = true
			vel.y += v
			aim_poly = 0
			aim_in = 0.75
			emit("aim", {"poly": 0, "off": 0.1, "fit": 0.0})
		elif state != S.AIR:
			made = false
			aim_poly = -1
		super.tick(i, dt)


func test_a_jump_that_is_made_higher_is_followed_to_where_it_comes_down() -> void:
	var s := _lot()
	_ledge(s)
	var w = await _world(s)
	var n := _flights(_edges_of(w, Higher.new()), [[0.0, 5.0, 4.0, false, false], [0.02, 5.0, 4.0, false, false]], 12, 42)
	info["higher"] = n
	check(n.locked > 12, "and he locks then: %s" % [n])


## Up a ramp and on to its coping he goes over its edge and lies beside it: the straight way from the one to the other would be through its corner, and nobody goes that.
func test_up_a_ramp_on_to_its_coping_is_not_through_its_corner() -> void:
	var s := _lot()
	s.part("ramp", "smooth", 7)
	s.group = 7
	var lip := s.quarter_x(4.0, -12.0, 12.0, 2.0, 84.0)
	s.quad(Vector3(lip.x, lip.y, -12), Vector3(lip.x, lip.y, 12), Vector3(lip.x + 4, lip.y, 12), Vector3(lip.x + 4, lip.y, -12))
	s.edge([Vector3(lip.x, lip.y, -12), Vector3(lip.x, lip.y, 12)], Vector3(-1, 0, 0), "coping", "coping")
	var w = await _world(s)
	var e := Edges.new()
	e.setup(w, null)
	var d = e.d
	var locks := {}
	# what the simulation says of where the board is seen (drawn_mid), told: how deep its middle is in the corner of the ramp while it is eased over it, for how many ticks
	var seen := {}
	for n in 96:
		var a := deg_to_rad([62.0, 72.0, 80.0][n % 3])
		var nrm := Vector3(-sin(a), cos(a), 0)
		var up_ := Vector3(cos(a), sin(a), 0)
		var go: Vector3 = (up_ * cos(deg_to_rad(40.0 + 20.0 * (n % 2))) + Vector3(0, 0, 1) * sin(deg_to_rad(40.0 + 20.0 * (n % 2)))).normalized()
		d.start_ride(Vector3(4.0 + 2.0 * sin(a), 2.0 * (1.0 - cos(a)), -6.0), nrm, go, [7.0, 10.0, 13.0][(n / 3) % 3], n + 1)
		d.inp.lock = true
		d.inp.x = [-1.0, 0.0, 1.0][(n / 9) % 3]
		d.inp.y = [0.0, 1.0, -1.0][(n / 27) % 3]
		var got := ""
		for k in 60:
			d.tick()
			if d.sim.state == SkaterSim.S.GRIND and got == "":
				got = d.sim.grind_type + (" (stall)" if d.sim.stall else "")
				locks[got] = int(locks.get(got, 0)) + 1
			if d.sim.state == SkaterSim.S.GRIND:
				var q: Vector3 = d.sim.drawn_mid() + d.sim.up * 0.10
				var depth := minf(lip.y - q.y, q.x - lip.x + (lip.y - q.y) * 0.105)
				if depth > 0.002:
					var y: Array = seen.get(got, [0.0, 0, ""])
					if depth > float(y[0]):
						y[0] = snappedf(depth, 0.0001)
						y[2] = "n %d, tick %d, %s, so long in the grind %.3f s" % [n, k, q.snapped(Vector3.ONE * 0.001), d.sim.grind_t]
					y[1] = int(y[1]) + 1
					seen[got] = y
			if d.sim.state == SkaterSim.S.BAIL:
				break
		var bad: Array = d.found.filter(func(f): return f.check in ["through board", "through drawn board", "drawn apart"])
		check(got == "" or bad.is_empty(), "%s: %s" % [got, bad.slice(0, 1)])
		d.found.clear()
	info["locks"] = locks
	info["drawn in the corner [m, ticks of all runs, worst]"] = seen
	check(locks.size() >= 2, "he takes it in more than one way: %s" % [locks])


func test_a_ride_that_never_gets_to_the_coping_is_not_held_against_it() -> void:
	var s := _lot()
	s.part("ramp", "smooth", 5)
	s.group = 5
	var lip := s.quarter_x(4.0, -3.0, 3.0, 2.0, 80.0)
	s.part("deck", "smooth", 5)
	s.floor_(lip.x, -3.0, lip.x + 4.0, 3.0, lip.y)
	s.edge([Vector3(lip.x, lip.y, -3.0), Vector3(lip.x, lip.y, 3.0)], Vector3(-1, 0, 0), "coping", "coping")
	var w = await _world(s)
	var r := _run(w, SkaterSim.new())
	check(r.lip.n > 8, "ramps ridden: %d" % r.lip.n)
	check(r.lip.locked == r.lip.n, "every ride that comes within reach of the lip locks: %d of %d, %s" % [r.lip.locked, r.lip.n, r.lip.fails.keys()])
	info["skips"] = r.lip.skips
	var r2 := _run(w, Deaf.new())
	check(r2.lip.n > 8 and r2.lip.locked == 0, "a skater who never locks is seen: %d of %d" % [r2.lip.locked, r2.lip.n])


func test_what_blocks_a_grind_is_named() -> void:
	var s := _lot()
	_ledge(s)
	s.part("low post", "steel")
	s.box(Vector3(1.0, 0.2, 0.4), Vector3(1.3, 0.75, 1.2))      # knee high, standing on the edge
	var w = await _world(s)
	var r := _run(w, Perfect.new())
	var named := 0
	var not_named := 0
	for k: String in r.ends:
		if k.contains("low post"):
			named += int(r.ends[k])
		elif k.contains("?"):
			not_named += int(r.ends[k])
	check(named > 0, "ends: %s" % [r.ends])
	check(not_named == 0, "no ride ends against a question mark: %s" % [r.ends])
