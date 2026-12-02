extends TestCase
## Where a fall goes (Ryan, November 26: "Sometimes he falls through something"). Found by the prover in wild run 148 of 200: a fall on
## a steep face went through the face and out of the world. The simulated fall is a ball that slides: it has to begin outside
## everything, stay outside everything, and come down to the ground there is under him, on faces of every steepness, from every
## direction, at every speed; and the place it tells (which the lens and the getting up go by) must not jump.

const DT := 1.0 / 120.0
const R := 0.25                  # the ball


## A face that leans: `lean` degrees from the floor (90 a wall, more overhangs), its foot along x at z = 0, rising towards -z.
## The floor lies before it. 4 m high, its top open.
func _face(k: TestKit, lean: float) -> Vector3:
	k.plane("concrete", -40, -0.0, 40, 60)
	var a := deg_to_rad(lean)
	var up_it := Vector3(0, sin(a), -cos(a))
	var top := up_it * (4.0 / maxf(sin(a), 0.2))
	# (in strips, as a level's faces are)
	for i in 20:
		var x0 := -40.0 + i * 4.0
		k.quad("concrete", Vector3(x0, 0, 0) + top, Vector3(x0 + 4.0, 0, 0) + top, Vector3(x0 + 4.0, 0, 0), Vector3(x0, 0, 0))
	# (and a deck behind its top: who goes over it lies up there)
	k.quad("concrete", Vector3(-40, top.y, top.z - 60.0), Vector3(40, top.y, top.z - 60.0), Vector3(40, top.y, top.z), Vector3(-40, top.y, top.z))
	return Vector3(0, cos(a), sin(a))


func _rider(sim: SkaterSim, p: Vector3, n: Vector3, f: Vector3, v: float) -> void:
	sim.reset(p, Vector3.RIGHT, 0.0, 7)
	sim.pos = p
	sim.up = n
	sim.fwd = f.slide(n).normalized()
	sim.vel = sim.fwd * v
	sim.grounded = true
	sim._contact_prev = true
	sim.stay_down = true
	sim.events.clear()


## The fall on faces of every steepness: what is told never goes into the face or under the floor, never jumps, and ends on the floor.
func test_a_fall_on_a_face_stays_outside_it() -> void:
	var worst := {}
	var n_falls := 0
	for lean: float in [0.0, 20.0, 34.0, 50.0, 65.0, 78.0, 86.0, 90.0, 94.0, 100.0]:
		for c in holder.get_children():
			c.free()
		var k := TestKit.new(holder)
		var n := _face(k, lean)
		var sim := await make_sim(k)
		var up_it := Vector3(0, sin(deg_to_rad(lean)), -cos(deg_to_rad(lean)))
		for high: float in [0.12, 0.6, 1.7]:
			for dir: float in [0.0, 50.0, 90.0, 140.0, 180.0, 270.0]:
				for v: float in [0.6, 4.0, 7.65]:
					for how: int in [0, 1]:
						var p := up_it * (high / maxf(sin(deg_to_rad(lean)), 0.2)) + Vector3(0.137, 0, 0) if lean > 1.0 else Vector3(0.137, 0, 6.0)
						var f := Vector3.RIGHT * cos(deg_to_rad(dir)) + up_it * sin(deg_to_rad(dir))
						_rider(sim, p, n, f, v)
						var into := Vector3.ZERO if how == 0 else -n
						if how == 1:
							# (a blow from something he met: what came in is taken off)
							sim.vel -= n * 1.5
						sim._bail("Test", into)
						n_falls += 1
						var last := sim.pos
						var deep := 0.0
						var low := 0.0
						var jump := 0.0
						var inp := SimInput.new()
						for i in 310:
							var v0 := sim.vel.length()
							sim.tick(inp, DT)
							# how far in, on the open side of the face and on the floor
							var d := sim.pos.dot(n)
							var on_face := sim.pos.y > 0.05 and sim.pos.y < 3.8 and (lean < 1.0 or sim.pos.z < 1.5)
							if on_face and lean > 1.0:
								deep = maxf(deep, -d)
							low = maxf(low, -sim.pos.y)
							jump = maxf(jump, (sim.pos - last).length() - maxf(v0, sim.vel.length()) * DT)
							last = sim.pos
							if sim.state != SkaterSim.S.BAIL:
								break
						var what := "%d deg, %.2f m up, going %d deg at %.1f m/s, %s" % [int(lean), high, int(dir), v, ["made", "met something"][how]]
						check(deep < 0.03, "%s: %.2f m into the face" % [what, deep])
						check(low < 0.03, "%s: %.2f m under the floor" % [what, low])
						check(jump < 0.045, "%s: the place jumps %.3f m in a tick" % [what, jump])
						check(sim.state == SkaterSim.S.BAIL, "%s: not down any more" % what)
						# gone over the top he may lie up there or beyond; on this side he lies on the floor when it is over
						if sim.pos.y < 3.5 and lean > 60.0:
							check(sim.pos.y < 0.06, "%s: hangs %.2f m over the floor after 2.6 s, going %s" % [what, sim.pos.y, sim.vel])
						worst[str(int(lean))] = [maxf(deep, worst.get(str(int(lean)), [0.0, 0.0, 0.0])[0]), maxf(low, worst.get(str(int(lean)), [0.0, 0.0, 0.0])[1]), maxf(jump, worst.get(str(int(lean)), [0.0, 0.0, 0.0])[2])]
	info["falls"] = n_falls
	info["in_under_jump"] = worst


## In a corner of two walls, between a wall and a bar, under a low beam: it begins where there is room and stays there.
func test_a_fall_in_a_tight_place() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -30, -30, 30, 30)
	# a corner: walls along x = 0 and z = 0, the open side +x +z
	k.box("concrete", Vector3(-0.4, 0, -6), Vector3(0, 3, 6), false)
	k.box("concrete", Vector3(0, 0, -0.4), Vector3(6, 3, 0), false)
	# a slot 0.46 m wide between two thin walls, at x = 10
	k.box("concrete", Vector3(9.6, 0, -3), Vector3(9.77, 2, 3), false)
	k.box("concrete", Vector3(10.23, 0, -3), Vector3(10.4, 2, 3), false)
	# a beam 0.42 m over the floor at x = -10
	k.box("concrete", Vector3(-11, 0.42, -0.2), Vector3(-9, 0.7, 0.2), false)
	# a wall with a bar 0.3 m before it, 0.4 m high, at x = -20
	k.box("concrete", Vector3(-20.4, 0, -4), Vector3(-20, 2, 4), false)
	k.rail("steel", PackedVector3Array([Vector3(-19.7, 0.4, -3), Vector3(-19.7, 0.4, 3)]))
	var sim := await make_sim(k)
	var rows := {}
	for c in [
		["corner", Vector3(0.10, 0, 0.10), Vector3(-1, 0, -1)], ["corner", Vector3(0.02, 0, 0.3), Vector3(0, 0, -1)], ["corner", Vector3(0.3, 0, 0.02), Vector3(-1, 0, 0)],
		["slot", Vector3(10, 0, 0), Vector3(0, 0, -1)], ["slot", Vector3(9.85, 0, 1), Vector3(0.3, 0, -1)],
		["beam", Vector3(-10, 0, 0.0), Vector3(0, 0, -1)], ["beam", Vector3(-10, 0, 0.3), Vector3(0, 0, -1)], ["beam", Vector3(-9.5, 0, -0.24), Vector3(0, 0, 1)],
		["bar", Vector3(-19.88, 0, 0), Vector3(0, 0, -1)], ["bar", Vector3(-19.5, 0, 0), Vector3(-1, 0, 0)],
	]:
		for v: float in [0.0, 3.0, 8.0]:
			_rider(sim, c[1], Vector3.UP, c[2], v)
			sim._bail("Test")
			var p0: Vector3 = c[1]
			var last := sim.pos
			var bad := ""
			var jump := 0.0
			var inp := SimInput.new()
			for i in 300:
				var v0 := sim.vel.length()
				sim.tick(inp, DT)
				var p := sim.pos
				jump = maxf(jump, (p - last).length() - maxf(v0, sim.vel.length()) * DT)
				last = p
				if p.y < -0.03:
					bad = "under the floor"
				match c[0]:
					"corner":
						if (p.x < -0.03 and absf(p.z) < 6.0 and p.y < 2.9) or (p.z < -0.03 and p.x > -0.4 and p.x < 6.0 and p.y < 2.9):
							bad = "in the wall at %s" % p
					"slot":
						if absf(p.z) < 2.95 and p.y < 1.9 and absf(p.x - 10.0) > 0.26:
							bad = "in the side at %s" % p
					"bar":
						if p.x < -20.03 and absf(p.z) < 4.0 and p.y < 1.9:
							bad = "in the wall at %s" % p
			check(bad == "", "%s from %s at %.0f m/s: %s" % [c[0], p0, v, bad])
			check(jump < 0.045, "%s from %s at %.0f m/s: the place jumps %.3f m" % [c[0], p0, v, jump])
			check(sim.pos.y < 0.06, "%s from %s at %.0f m/s: left hanging at %s" % [c[0], p0, v, sim.pos])
	info["rows"] = rows


## The fall on the flat and off a ledge goes as it always did: along the floor, over the edge, down, and stops.
func test_a_fall_on_the_flat_goes_as_before() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -30, -60, 30, 60)
	k.box("concrete", Vector3(-3, 0, -6), Vector3(3, 1.2, 6), false)
	var sim := await make_sim(k)
	var far := {}
	for v: float in [3.0, 6.0, 9.0]:
		_rider(sim, Vector3(10, 0, 20), Vector3.UP, Vector3(0, 0, -1), v)
		sim._bail("Test")
		var inp := SimInput.new()
		for i in 300:
			sim.tick(inp, DT)
			check(sim.pos.y > -0.01 and sim.pos.y < 0.03, "%.0f m/s on the flat: at %.3f" % [v, sim.pos.y])
		far[v] = snappedf(20.0 - sim.pos.z, 0.01)
		# 7.5 m/s² along the ground
		near(20.0 - sim.pos.z, v * v / 15.0, 0.25, "%.0f m/s: how far he slides" % v)
		# off the top of a block
		_rider(sim, Vector3(0, 1.2, -4.5), Vector3.UP, Vector3(0, 0, -1), v)
		sim._bail("Test")
		for i in 300:
			sim.tick(inp, DT)
			check(sim.pos.y > -0.03, "%.0f m/s off a block: under the floor" % v)
			check(sim.pos.z < -6.0 or sim.pos.y > 1.17 or sim.pos.z > 6.0 or absf(sim.pos.x) > 3.0, "%.0f m/s off a block: in it at %s" % [v, sim.pos])
		if v > 5.0:
			check(sim.pos.y < 0.03, "%.0f m/s off a block: lies at %.2f" % [v, sim.pos.y])
	info["slides"] = far


## Put down (a start, practice's way back to a mark) on the very edge of a ledge, beside it, on a rail: on the top if there is room for a
## board up there, else on the ground and clear of its side. (The prover: five times in 200 runs he was put against the side of a ledge,
## 0.15 to 1.1 m under its edge, half of the board in it.)
func test_put_down_at_an_edge_he_stands_clear() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	var tops := [0.15, 0.4, 1.1]
	for i in tops.size():
		k.box("concrete", Vector3(-10.0 + i * 8.0, 0, -8), Vector3(-7.0 + i * 8.0, tops[i], 8))
	k.rail("steel", PackedVector3Array([Vector3(30, 0.5, -6), Vector3(30, 0.5, 6)]))
	k.box("concrete", Vector3(40, 0, -8), Vector3(40.18, 0.6, 8))         # a wall too thin to stand on
	var sim := await make_sim(k)
	for i in tops.size():
		for off: float in [-0.30, -0.12, -0.05, -0.01, 0.0, 0.01, 0.05, 0.12, 0.30]:
			for side: float in [-1.0, 1.0]:
				for d: Vector3 in [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0.6, 0, -0.8)]:
					var edge := -10.0 + i * 8.0 if side < 0.0 else -7.0 + i * 8.0
					var p := Vector3(edge + off * side, tops[i], 0.31)
					sim.reset(p, d, 0.0, 3)
					var what := "top %.2f m, %.2f m %s the edge, going %s: at %s" % [tops[i], absf(off), "outside" if off > 0.0 else "inside", d, sim.pos]
					if sim.pos.y > tops[i] - 0.02:
						check(sim.pos.x > -10.0 + i * 8.0 - 0.001 and sim.pos.x < -7.0 + i * 8.0 + 0.001, "stands on nothing: " + what)
					else:
						check(sim.pos.y < 0.02, "hangs: " + what)
						for e: float in [-0.40, 0.0, 0.40]:
							var at: Vector3 = sim.pos + d.normalized() * e + Vector3(0.11 * (1.0 if side > 0.0 else -1.0), 0, 0) * (1.0 - absf(d.normalized().x)) * -1.0
							check(at.x < -10.0 + i * 8.0 or at.x > -7.0 + i * 8.0, "in its side: " + what)
					check(off > 0.25 or sim.pos.y > tops[i] - 0.02, "not put up on it: " + what)
					check(sim.pos.distance_to(p) < tops[i] + 0.4, "far away: " + what)
	for c in [[30.0, 0.5], [40.0, 0.6], [40.09, 0.6], [40.18, 0.6]]:
		sim.reset(Vector3(c[0], c[1], 0.3), Vector3(0, 0, -1), 0.0, 3)
		check(absf(sim.pos.x - c[0]) < 0.6 and sim.pos.y < c[1] + 0.02, "from %s put down at %s" % [c, sim.pos])
		if sim.pos.y < 0.02 and c[0] >= 40.0:
			check(sim.pos.x < 39.89 or sim.pos.x > 40.29, "in the side of the thin wall: %s" % sim.pos)
	# nothing near: to the last bit where it was asked for
	sim.reset(Vector3(-33.3, 0.2, 17.7), Vector3(0, 0, -1), 0.0, 3)
	check(sim.pos.distance_to(Vector3(-33.3, 0, 17.7)) < 1e-4, "moved for nothing: %s" % sim.pos)


## He stands up, looks somewhere, and rolls so that he looks there still (on a board the chest is turned to the toe side): regular and goofy,
## every way round; beside a wall and before steps he turns by no more than it takes, and never rolls at what he cannot ride (the judge of
## November 26: "put back facing another way than he was riding, once towards steps he cannot ride up").
func test_he_rolls_the_way_he_looks() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("concrete", Vector3(20, 0, -30), Vector3(21, 3, 30), false)                # a wall at x = 20
	k.stairs("granite", Vector3(-20, 0, -10), Vector3(0, 0, -1), 30, 6, -0.15, 0.32)      # steps up from z = -10
	var sim := await make_sim(k)
	var most := 0.0
	for goofy: bool in [false, true]:
		for j in 24:
			var d := Vector3(0, 0, -1).rotated(Vector3.UP, TAU * j / 24.0)
			for at: Vector3 in [Vector3(-40, 0, 40), Vector3(18.6, 0, 0), Vector3(-20, 0, -6.5)]:
				sim.goofy = goofy
				_rider(sim, at, Vector3.UP, Vector3(0, 0, -1), 4.0)
				sim.stay_down = false
				sim.waits = true
				sim._bail("Test")
				sim.lies_at = at
				sim.lies_dir = d
				var like := d.rotated(Vector3.UP, SkaterSim.CHEST_OFF if sim.left_foot_front() else -SkaterSim.CHEST_OFF)
				var free := sim._room(at, like, 3.8) >= 3.8
				sim.fell_at = Vector3(0, -999, 0)
				sim.fell_again = false
				sim.respawn()
				var off := rad_to_deg(sim.fwd.angle_to(like))
				if free:
					most = maxf(most, off)
					check(off < 27.0, "at %s, looking %s: rolls %.0f degrees off that" % [at, d, off])
				check(sim._room(sim.pos, sim.fwd, 3.5) >= 3.5, "at %s, looking %s: rolls at something" % [at, d])
				check(sim.lies_dir == Vector3.ZERO, "it is said once")
				sim.waits = false
	# an old tape says nothing about where he looks: as he was going
	_rider(sim, Vector3(-40, 0, 40), Vector3.UP, Vector3(0, 0, -1), 4.0)
	sim.stay_down = false
	sim.waits = true
	sim._bail("Test")
	sim.lies_at = Vector3(-40, 0, 40)
	sim.respawn()
	near(sim.fwd.angle_to(Vector3(0, 0, -1)), 0.0, 0.01, "an old tape goes on as it went")
	info["most_off"] = snappedf(most, 0.1)
