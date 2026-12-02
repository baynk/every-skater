extends TestCase
## Beside a wall a skater makes himself narrow: he leans away from it, the near arm comes in, nothing of him is inside it.
## (tests/wall_audit.gd measures it in random play, on the level as well.)

const AUDIT := preload("res://tests/wall_audit.gd")
const IN := 0.030


func _kit() -> TestKit:
	var k := TestKit.new(holder)
	k.plane("concrete", -40, -90, 60, 60)
	k.box("brick", Vector3(40.0, 0, -60), Vector3(41.0, 5.0, 40), false)
	k.box("brick", Vector3(20.0, 0, -61), Vector3(41.0, 5.0, -60), false)
	return k


## [frames looked at, {part: [frames more than IN inside, worst]}]
func _ride(sim: SkaterSim, goofy: bool, at: Vector3, deg: float, speed: float, secs: float, script: Array, skip := 0) -> Array:
	sim.goofy = goofy
	sim.reset(at, Vector3(sin(deg_to_rad(deg)), 0, -cos(deg_to_rad(deg))), speed, 7)
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	var inp := SimInput.new()
	var k := 0
	var n := 0
	var seen := {}
	for f in int(secs * 60.0):
		while k < script.size() and float(script[k][0]) <= f / 60.0 + 1e-6:
			inp.set(script[k][1], script[k][2])
			k += 1
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
			sim.events.clear()
		an.update(1.0 / 60.0, 1.0)
		if sim.state == SkaterSim.S.BAIL:
			break
		if f < skip:
			continue
		n += 1
		for q: Array in AUDIT.in_place(an, sim, sim.wq):
			if q[1] > IN:
				var s: Array = seen.get(q[0], [0, 0.0])
				seen[q[0]] = [int(s[0]) + 1, maxf(s[1], snappedf(q[1], 0.001))]
	an.queue_free()
	return [n, seen]


func _expect(r: Array, what: String, most: float) -> void:
	for part: String in r[1]:
		var s: Array = r[1][part]
		var limb := not (part in ["head", "chest", "ribs", "waist", "pelvis"])
		check(limb and int(s[0]) <= most * int(r[0]), "%s: %s %d of %d frames, %.0f mm at worst" % [what, part, s[0], r[0], float(s[1]) * 1000.0])


func test_rolling_along_a_wall() -> void:
	var sim := await make_sim(_kit())
	for goofy: bool in [false, true]:
		for off: float in [0.24, 0.34]:
			for v: float in [2.5, 5.5]:
				var r := _ride(sim, goofy, Vector3(40.0 - off, 0, 14), 0.0, v, 2.5, [], 20)
				_expect(r, "%s %.2f m off at %.1f" % ["goofy" if goofy else "regular", off, v], 0.0)


func test_steered_into_a_wall() -> void:
	var sim := await make_sim(_kit())
	for goofy: bool in [false, true]:
		for x: float in [1.0, 0.4]:
			var r := _ride(sim, goofy, Vector3(39.2, 0, 10), 10.0, 3.0, 4.0, [[0.2, "x", x], [3.6, "x", 0.0]])
			_expect(r, "%s stick %.1f" % ["goofy" if goofy else "regular", x], 0.06)


func test_rolling_into_a_wall_and_turning_round() -> void:
	var sim := await make_sim(_kit())
	for goofy: bool in [false, true]:
		for deg: float in [15.0, 35.0, 60.0, 90.0]:
			for v: float in [1.5, 3.2]:
				var r := _ride(sim, goofy, Vector3(38.6, 0, 8), deg, v, 3.0, [])
				_expect(r, "%s %.0f degrees at %.1f" % ["goofy" if goofy else "regular", deg, v], 0.06)


func test_in_a_corner() -> void:
	var sim := await make_sim(_kit())
	for goofy: bool in [false, true]:
		var r := _ride(sim, goofy, Vector3(39.5, 0, -57), 0.0, 3.0, 4.0, [[0.4, "x", 1.0], [2.0, "x", -1.0], [3.0, "x", 0.0]])
		_expect(r, "%s in the corner" % ["goofy" if goofy else "regular"], 0.06)


## Under a ceiling he ducks: it is as high as it is.
func test_under_a_low_ceiling() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -40, -90, 60, 60)
	var H := [1.56, 1.75, 2.0]
	for i in 3:
		k.box("concrete", Vector3(i * 10.0 - 3.0, H[i], -26), Vector3(i * 10.0 + 3.0, H[i] + 0.6, 0), false)
		k.quad("concrete", Vector3(i * 10.0 - 3.0, H[i], 0), Vector3(i * 10.0 + 3.0, H[i], 0), Vector3(i * 10.0 + 3.0, H[i], -26), Vector3(i * 10.0 - 3.0, H[i], -26))
	var sim := await make_sim(k)
	for i in 3:
		for goofy: bool in [false, true]:
			var who := "goofy" if goofy else "regular"
			var r := _ride(sim, goofy, Vector3(i * 10.0, 0, 5), 0.0, 4.5, 5.0, [])
			info["%s roll %.2f" % [who, H[i]]] = [r[0], r[1]]
			_expect(r, "%s rolling under %.2f m" % [who, H[i]], 0.0)
			r = _ride(sim, goofy, Vector3(i * 10.0, 0, 5), 0.0, 5.0, 4.4, [[1.5, "pop", true], [1.9, "pop", false], [2.9, "pop", true], [3.0, "pop", false]])
			info["%s pop %.2f" % [who, H[i]]] = [r[0], r[1]]
			_expect(r, "%s popping under %.2f m" % [who, H[i]], 0.0)


## The stick held to a wall: he rolls along it, or stops and turns round. The board does not swing off it and back on again,
## and does not jump round in one picture.
func test_held_to_a_wall_he_does_not_shake() -> void:
	var sim := await make_sim(_kit())
	for v: float in [2.0, 3.0, 5.0]:
		for x: float in [0.5, 1.0]:
			for deg: float in [10.0, 35.0, 70.0]:
				sim.goofy = false
				sim.reset(Vector3(39.2, 0, 10), Vector3(sin(deg_to_rad(deg)), 0, -cos(deg_to_rad(deg))), v, 7)
				var inp := SimInput.new()
				inp.set("x", x)
				var first := -1
				var turns := 0            # times the board changes from turning one way to turning the other
				var leg := 0.0            # degrees turned since then
				var jump := 0.0
				var was := sim.fwd
				for k in 480:
					sim.tick(inp, 1.0 / 120.0)
					for e in sim.events:
						if e.e in ["bump", "stumble"] and first < 0:
							first = k
					sim.events.clear()
					if sim.state != SkaterSim.S.RIDE:
						break
					if k % 2 == 1:
						if first >= 0 and sim.fwd.dot(was) > -0.5:     # (the two ends change names when he rolls back)
							var a := rad_to_deg(was.signed_angle_to(sim.fwd, Vector3.UP))
							jump = maxf(jump, absf(a))
							if k > first + 40 and k < first + 160:
								if a * leg < 0.0:
									if absf(leg) > 2.0:
										turns += 1
									leg = 0.0
								leg += a
						was = sim.fwd
				var what := "%.0f m/s at %.0f degrees, stick %.1f" % [v, deg, x]
				info[what] = [first, turns, snappedf(jump, 0.1), sim.state]
				if first < 0 or sim.state == SkaterSim.S.BAIL:
					continue
				check(turns <= 2, "%s: the board swings round %d times in a second" % [what, turns])
				check(jump < 14.0, "%s: the board jumps %.0f degrees in a picture" % [what, jump])


func _face(k: TestKit, surf: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	if (b - a).cross(c - a).dot(out) > 0.0:
		k.quad(surf, a, d, c, b)
	else:
		k.quad(surf, a, b, c, d)


## A wall 0.6 m thick with the recess of an arched window in it, 0.35 m deep: straight sides to `y0`, over them half a ring of facets.
func _arch(k: TestKit, y0: float, r: float, facets: int) -> PackedVector2Array:
	var pts := PackedVector2Array([Vector2(-r, 0)])
	for i in facets + 1:
		var a := PI - PI * i / facets
		pts.append(Vector2(cos(a) * r, y0 + sin(a) * r))
	pts.append(Vector2(r, 0))
	var top := y0 + r + 3.0
	for i in pts.size() - 1:
		var p := pts[i]
		var q := pts[i + 1]
		var m := (p + q) * 0.5
		var inw := (Vector2(0, clampf(m.y, 0.0, y0)) - m).normalized()
		_face(k, "brick", Vector3(p.x, p.y, 0), Vector3(q.x, q.y, 0), Vector3(q.x, q.y, -0.35), Vector3(p.x, p.y, -0.35), Vector3(inw.x, inw.y, 0))
		if i > 0 and i < pts.size() - 2:
			_face(k, "brick", Vector3(p.x, p.y, 0), Vector3(q.x, q.y, 0), Vector3(q.x, top, 0), Vector3(p.x, top, 0), Vector3(0, 0, 1))
	_face(k, "brick", Vector3(-r - 4, 0, 0), Vector3(-r, 0, 0), Vector3(-r, top, 0), Vector3(-r - 4, top, 0), Vector3(0, 0, 1))
	_face(k, "brick", Vector3(r, 0, 0), Vector3(r + 4, 0, 0), Vector3(r + 4, top, 0), Vector3(r, top, 0), Vector3(0, 0, 1))
	_face(k, "brick", Vector3(-r, 0, -0.35), Vector3(r, 0, -0.35), Vector3(r, y0 + r, -0.35), Vector3(-r, y0 + r, -0.35), Vector3(0, 0, 1))
	_face(k, "brick", Vector3(-r - 4, 0, -0.6), Vector3(r + 4, 0, -0.6), Vector3(r + 4, top, -0.6), Vector3(-r - 4, top, -0.6), Vector3(0, 0, -1))
	return pts


## How far inside what is solid of it a point is (m; 0: in the open).
func _in_arch(p: Vector3, pts: PackedVector2Array) -> float:
	if p.z > 0.0 or p.z < -0.6 or absf(p.x) > pts[-1].x + 3.9 or p.y < 0.0:
		return 0.0
	var deep := minf(-p.z, p.z + 0.6)
	if p.z < -0.35:
		return minf(deep, -0.35 - p.z) if Geometry2D.is_point_in_polygon(Vector2(p.x, p.y), pts) else deep
	if Geometry2D.is_point_in_polygon(Vector2(p.x, p.y), pts):
		return 0.0
	var near := 9.0
	for i in pts.size() - 1:
		near = minf(near, Vector2(p.x, p.y).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.y), pts[i], pts[i + 1])))
	return minf(deep, near)


## LOCK in the recess of a window: wherever he touches the facets of its arch, he is never put behind the next one (prover, Nov 27: Hall North Wall, planted 0.27 m away
## in one tick on the plane of a facet that ended below him, and out on the other side of the wall). He comes off the back of the recess, lying across from it, on to its
## side, as the prover's did: every facet, every height on it.
func test_planted_on_the_facets_of_a_recess() -> void:
	var worst := 0.0
	var at := ""
	var n := 0
	var walls := 0
	var out := 0
	for arch: Array in [[1.0, 1.2, 14], [1.6, 1.0, 8], [0.8, 1.8, 14]]:
		var k := TestKit.new(holder)
		k.plane("concrete", -30, -30, 30, 30)
		var pts := _arch(k, arch[0], arch[1], arch[2])
		k.commit()
		var sim := await make_sim(k)
		for f in range(1, int(arch[2]) / 2 + 1):
			var p := pts[f]
			var q := pts[f + 1]
			var m := Vector2(q.y - p.y, p.x - q.x).normalized()
			if m.dot(-p) < 0.0 and m.x < 0.0:
				m = -m
			for part: float in [0.1, 0.35, 0.6, 0.8, 0.95]:
				for tilt: float in [0.0, 0.5, 1.0]:
					for v: Array in [[2.5, -0.6, 1.4], [2.5, 1.5, 0.4], [4.0, 0.0, 0.8], [1.6, 2.5, 1.0]]:
						for z: float in [-0.28, -0.16, -0.06]:
							var on := p.lerp(q, part) + m * 0.30
							sim.reset(Vector3(15, 0, 15), Vector3(-1, 0, 0), 4.0, 3)
							sim.state = SkaterSim.S.AIR
							sim.grounded = false
							sim.pos = Vector3(on.x, on.y, z)
							sim.vel = Vector3(-float(v[0]), float(v[1]), float(v[2]))
							sim.up = Vector3(0, 1.0 - 0.45 * tilt, 0.85 * tilt).normalized()
							sim.fwd = Vector3(-1, -0.2, 0.1).slide(sim.up).normalized()
							sim.takeoff_kind = "wall"
							sim.takeoff_pos = sim.pos
							sim.air_t = 0.06
							# (he starts where there is room for all of him)
							if sim.pos.y < 0.15 or [0.05, 0.35, 0.7, 1.05, 1.4].any(func(h): return _in_arch(sim.pos + sim.up * float(h), pts) > 0.0):
								continue
							n += 1
							var inp := SimInput.new()
							inp.lock = true
							for i in 60:
								sim.tick(inp, 1.0 / 120.0)
								for e in sim.events:
									walls += int(e.e == "wall")
								sim.events.clear()
								if sim.state == SkaterSim.S.BAIL:
									break
								# (the middle of the board; while he turns on to a wall its ends point into it, and are drawn round)
								var deep := _in_arch(sim.pos + sim.up * 0.05, pts)
								if sim.pos.z < -0.45:
									out += 1
									deep = maxf(deep, 0.5)
									if OS.has_environment("T16_SAY"):
										print("   arch %s facet %d %.2f tilt %.1f v %s z %.2f tick %d %s" % [arch, f, part, tilt, v, z, i, sim.pos.snapped(Vector3.ONE * 0.01)])
								if deep > worst:
									worst = deep
									at = "arch %s, facet %d at %.2f tilt %.1f v %s z %.2f: tick %d %s at %s" % [arch, f, part, tilt, v, z, i, SkaterSim.S.keys()[sim.state], sim.pos.snapped(Vector3.ONE * 0.001)]
								if sim.pos.z < -0.45:
									break
		# (one at a time: they stand in the same place)
		k.root.free()
	info["flights, walls taken, deepest, out of the other side"] = [n, walls, snappedf(worst, 0.001), out]
	check(n > 200 and walls > 20, "%d flights, %d on a wall" % [n, walls])
	check(worst < 0.02, "%.0f mm inside: %s" % [worst * 1000.0, at])
	check(out == 0, "out of the other side: %d" % out)
