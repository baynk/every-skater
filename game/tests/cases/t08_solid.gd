extends TestCase
## Nothing can be ridden or flown through, nothing stops a skater that is not there, nobody hangs or sticks.
## Every case here was found on the real level by the surface checker; tests written before the fixes.

const F := Vector3(0, 0, -1)

var X := 0.0


func _place(w := 40.0) -> float:
	X += w
	return X


## How far any end of the skater reaches through a wall from the middle of him (m).
func _poke(s: SkaterSim) -> float:
	var mid := s.pos + s.up * 0.165
	var worst := 0.0
	for off in [s.fwd * 0.30, s.fwd * -0.30, s.up * 1.1]:
		if s.wq.ray(mid, mid + off) and s.wq.hit_n.dot(s.up) < 0.5:
			worst = maxf(worst, (s.wq.hit_pos - (mid + off)).length())
	return worst


func test_no_bar_passes_between_the_probes() -> void:
	X = -2000.0
	var bad := {}
	var n := 0
	for h in range(8, 146, 6):
		var y := h / 100.0
		var x := _place()
		var k := TestKit.new(holder)
		k.plane("concrete", x - 15, -15, x + 15, 15)
		k.rail("steel", PackedVector3Array([Vector3(x - 8, y, 0), Vector3(x + 8, y, 0)]), 0.03, false)
		var sim := await make_sim(k)
		for v: float in [1.8, 3.5, 6.0, 9.0]:
			for a: float in [0.0, 40.0]:
				var d := F.rotated(Vector3.UP, deg_to_rad(a))
				sim.reset(Vector3(x, 0, 0) - d * 4.0, d, v)
				# through: the bar was between the board and the head when he crossed it (hopping over it is not)
				var r := {"through": false, "prev": sim.pos.z}
				run(sim, 2.5, [], 120, func(s):
					if s.state != SkaterSim.S.BAIL and (r.prev > 0.0) != (s.pos.z > 0.0) and absf(s.pos.x - x) < 7.0 and s.pos.y + 0.05 < y and s.pos.y + 1.3 > y:
						r.through = true
					r.prev = s.pos.z
					s.events.clear())
				n += 1
				if r.through:
					bad["ride %.2f" % y] = int(bad.get("ride %.2f" % y, 0)) + 1
			# and in the air: the bar at the same height against the body, board below it
			for vy: float in [0.0, -2.5]:
				sim.reset(Vector3(x, 0, 4), F, v)
				sim.state = SkaterSim.S.AIR
				sim.grounded = false
				sim.pos = Vector3(x, 1.2, 1.5)
				sim.vel = F * v + Vector3.UP * vy
				sim.air_t = 0.3
				sim.takeoff_kind = "roll"
				sim.takeoff_pos = sim.pos
				var top := 1.2 + y
				var r2 := {"through": false, "prev": sim.pos.z}
				# the bar for this one is the same bar: start so that it meets the body at height y
				sim.pos.y = maxf(0.02, y - y * 0.5 - vy * 0.0)
				run(sim, 1.2, [], 120, func(s):
					if s.state != SkaterSim.S.BAIL and (r2.prev > 0.0) != (s.pos.z > 0.0) and s.pos.y + 0.05 < y and s.pos.y + (1.3 if s.state == SkaterSim.S.AIR else 0.95) > y:
						r2.through = true
					r2.prev = s.pos.z
					s.events.clear())
				n += 1
				if r2.through:
					bad["air %.2f" % y] = int(bad.get("air %.2f" % y, 0)) + 1
	check(bad.is_empty(), "of %d: %s" % [n, str(bad)])


func test_landing_across_a_thin_wall_never_ends_inside() -> void:
	X = -900.0
	var bad := {}
	var n := 0
	for h: float in [0.30, 0.5, 1.0, 3.0]:
		var x := _place()
		var k := TestKit.new(holder)
		k.plane("concrete", x - 15, -15, x + 15, 15)
		k.box("brick", Vector3(x - 8, 0, -0.08), Vector3(x + 8, h, 0.08), h < 0.8)
		var sim := await make_sim(k)
		for gap: float in [0.10, 0.14, 0.18, 0.24, 0.30]:
			for a: float in [0.0, 30.0, 60.0, 90.0, 120.0, 180.0]:
				for v: float in [0.5, 2.0, 5.0]:
					for vy: float in [-1.0, -4.0]:
						var d := F.rotated(Vector3.UP, deg_to_rad(a))
						sim.reset(Vector3(x, 0, 2), d, v)
						sim.state = SkaterSim.S.AIR
						sim.grounded = false
						sim.fwd = d
						sim.vel = d * v + Vector3.UP * vy
						sim.pos = Vector3(x, 0.10, 0.08 + gap)
						sim.air_t = 0.3
						sim.takeoff_kind = "roll"
						sim.takeoff_pos = sim.pos
						# "through" is judged where he crosses the middle of the wall: whoever stands on top of it may push off
						# the other side (stronger first pushes got one of the 720 that far in the 1.5 s)
						var r := {"poke": 0.0, "side": false, "over": false}
						run(sim, 1.5, [], 120, func(s):
							if s.state == SkaterSim.S.RIDE:
								r.poke = maxf(r.poke, _poke(s))
							if s.state != SkaterSim.S.BAIL and absf(s.pos.x - x) < 7.5:
								if s.pos.z >= 0.0:
									r.over = false
								elif not r.over:
									if s.pos.y < h - 0.05:
										r.side = true
									r.over = true
							s.events.clear())
						n += 1
						if r.side:
							bad["through h %.2f gap %.2f" % [h, gap]] = int(bad.get("through h %.2f gap %.2f" % [h, gap], 0)) + 1
						elif r.poke > 0.03:
							bad["poke h %.2f gap %.2f a %.0f v %.1f vy %.0f: %.3f" % [h, gap, a, v, vy, r.poke]] = 1
	check(bad.is_empty(), "of %d: %s" % [n, str(bad)])


func test_a_seam_is_not_a_hole() -> void:
	X = -600.0
	var x := _place()
	var k := TestKit.new(holder)
	for i in 30:
		# many narrow strips along and across, so that trucks run exactly along the seams
		k.quad("concrete", Vector3(x - 3.0, 0, 10.0 - i), Vector3(x, 0, 10.0 - i), Vector3(x, 0, 9.0 - i), Vector3(x - 3.0, 0, 9.0 - i))
		k.quad("concrete", Vector3(x, 0, 10.0 - i), Vector3(x + 3.0, 0, 10.0 - i), Vector3(x + 3.0, 0, 9.0 - i), Vector3(x, 0, 9.0 - i))
	var sim := await make_sim(k)
	for off: float in [0.0, 1e-5, -1e-5]:
		sim.reset(Vector3(x + off, 0, 9), F, 6.0)
		sim.push_rest = 9.0
		var r := {"ev": ""}
		run(sim, 2.2, [], 120, func(s):
			for e in s.events:
				if e.e in ["roll_off", "air", "bail"]:
					r.ev = e.e
			s.events.clear())
		check(r.ev == "", "%s along a seam (off %.5f)" % [r.ev, off])
		# and falling onto it
		sim.reset(Vector3(x + off, 0, 9), F, 6.0)
		sim.state = SkaterSim.S.AIR
		sim.pos = Vector3(x + off, 1.0, 8)
		sim.vel = Vector3(0, -2, 0)
		sim.air_t = 0.4
		run(sim, 1.5, [], 120, func(s): s.events.clear())
		check(sim.pos.y > -0.1, "fell through the floor at %.2f" % sim.pos.y)


func test_grazing_is_free() -> void:
	X = -500.0
	var x := _place()
	var k := TestKit.new(holder)
	k.plane("concrete", x - 10, -60, x + 10, 20)
	k.box("granite", Vector3(x + 0.0, 0, -50), Vector3(x + 1.0, 0.14, 15), true)
	k.box("brick", Vector3(x - 4.0, 0, -50), Vector3(x - 3.0, 2.5, 15), false)
	var sim := await make_sim(k)
	for start: Array in [[-0.12, 4.0], [-0.14, 3.0], [-0.20, 8.0], [-0.11, 1.0]]:
		for v: float in [2.5, 4.0, 7.0]:
			sim.reset(Vector3(x + start[0], 0, 10), F.rotated(Vector3.UP, deg_to_rad(-start[1])), v)
			sim.push_rest = 9.0
			var r := {"ev": "", "min": 99.0}
			run(sim, 2.0, [], 120, func(s):
				for e in s.events:
					if e.e in ["bail", "stumble"]:
						r.ev = "%s %s" % [e.e, e.why]
				r.min = minf(r.min, s.vel.length())
				s.events.clear())
			check(r.ev == "", "kerb at %.0f degrees, %.1f m/s: %s" % [start[1], v, r.ev])
			check(r.min > v * 0.45, "kerb at %.0f degrees: %.1f fell to %.2f m/s" % [start[1], v, r.min])
	for a: float in [2.0, 6.0, 12.0]:
		sim.reset(Vector3(x - 2.7, 0, 10), F.rotated(Vector3.UP, deg_to_rad(a)), 5.0)
		sim.push_rest = 9.0
		var r := {"ev": "", "min": 99.0}
		run(sim, 2.0, [], 120, func(s):
			for e in s.events:
				if e.e in ["bail", "stumble"]:
					r.ev = "%s %s" % [e.e, e.why]
			r.min = minf(r.min, s.vel.length())
			s.events.clear())
		check(r.ev == "" and r.min > 3.0, "wall at %.0f degrees: %s, down to %.2f m/s" % [a, r.ev, r.min])


func test_nobody_hangs_in_a_corner() -> void:
	X = -400.0
	var x := _place()
	var k := TestKit.new(holder)
	k.plane("concrete", x - 10, -10, x + 10, 10)
	k.box("brick", Vector3(x - 5, 0, -3), Vector3(x + 5, 6, -2), false)
	k.box("brick", Vector3(x + 2, 0, -5), Vector3(x + 3, 6, 5), false)
	k.box("brick", Vector3(x - 5, 3.2, -5), Vector3(x + 5, 3.6, 5), false)
	var sim := await make_sim(k)
	for a: float in [10.0, 30.0, 45.0, 60.0, 80.0]:
		for v: float in [2.0, 4.0, 6.0, 9.0]:
			for vy: float in [0.0, 3.0, 6.0]:
				var d := F.rotated(Vector3.UP, deg_to_rad(-a))
				sim.reset(Vector3(x, 0, 2), d, v)
				sim.state = SkaterSim.S.AIR
				sim.pos = Vector3(x + 1.2, 1.4, -1.2) - d * 0.6
				sim.vel = d * v + Vector3.UP * vy
				sim.fwd = d
				sim.air_t = 0.3
				sim.takeoff_kind = "roll"
				sim.takeoff_pos = sim.pos
				var r := {"air": 0, "v": 0.0}
				run(sim, 2.0, [], 120, func(s):
					if s.state == SkaterSim.S.AIR:
						r.air += 1
					r.v = maxf(r.v, s.vel.length() if s.state != SkaterSim.S.BAIL else 0.0)
					s.events.clear())
				check(r.air < 190, "hung in a corner for %.1f s (%.0f deg, %.0f m/s, up %.0f)" % [r.air / 120.0, a, v, vy])
				check(sim.pos.x < x + 2.0 and sim.pos.z > -2.0 or sim.state == SkaterSim.S.BAIL, "out through the corner: %s" % str(sim.pos - Vector3(x, 0, 0)))


func test_a_bar_is_not_ground() -> void:
	X = -300.0
	var x := _place()
	var k := TestKit.new(holder)
	k.plane("concrete", x - 15, -15, x + 15, 15)
	k.rail("steel", PackedVector3Array([Vector3(x - 8, 0.6, 0), Vector3(x + 8, 0.6, 0)]), 0.03, false)
	k.box("concrete", Vector3(x - 8, 0, -6.06), Vector3(x + 8, 0.9, -6.0), false)
	var sim := await make_sim(k)
	for z: float in [0.0, -6.03]:
		for a: float in [0.0, 45.0, 70.0, 90.0]:
			for v: float in [0.0, 1.5, 4.0]:
				for off: float in [-0.04, 0.0, 0.03]:
					var d := F.rotated(Vector3.UP, deg_to_rad(a))
					sim.reset(Vector3(x, 0, 5), d, v)
					sim.state = SkaterSim.S.AIR
					sim.fwd = d
					sim.vel = d * v + Vector3.DOWN * 2.0
					sim.pos = Vector3(x, 1.3, z + off) - d * v * 0.1
					sim.air_t = 0.3
					sim.takeoff_kind = "roll"
					sim.takeoff_pos = sim.pos
					var r := {"land": 0, "up": 1.0, "ride": 0}
					run(sim, 2.5, [], 120, func(s):
						for e in s.events:
							if e.e == "land":
								r.land += 1
						if s.state == SkaterSim.S.RIDE:
							r.up = minf(r.up, s.up.y)
							if s.pos.y > 0.2:
								r.ride += 1
						s.events.clear())
					check(r.land <= 4, "%d landings on a bar (z %.0f, %.0f deg, %.1f m/s, off %.2f)" % [r.land, z, a, v, off])
					check(r.up > 0.9, "rode a bar tilted to %.2f" % r.up)
					check(r.ride < 12, "rode a bar for %.2f s (z %.0f, %.0f deg, %.1f m/s, off %.2f)" % [r.ride / 120.0, z, a, v, off])


func test_a_wallride_stays_on_one_wall() -> void:
	X = -200.0
	var x := _place()
	var k := TestKit.new(holder)
	k.plane("concrete", x - 15, -30, x + 15, 15)
	k.box("brick", Vector3(x, 0, -25), Vector3(x + 1, 5, 10), false)
	k.box("brick", Vector3(x - 0.18, 0, -3.5), Vector3(x + 0.2, 5, -3.0), false)
	var sim := await make_sim(k)
	for v: float in [5.0, 7.5, 10.0]:
		for z0: float in [0.0, 0.8, 1.6]:
			var d := F.rotated(Vector3.UP, deg_to_rad(-18.0))
			sim.reset(Vector3(x - 2, 0, 2 + z0), d, v)
			sim.state = SkaterSim.S.AIR
			sim.fwd = d
			sim.pos = Vector3(x - 0.6, 1.2, 1.5 + z0)
			sim.vel = d * v + Vector3.UP * 1.5
			sim.air_t = 0.3
			sim.takeoff_kind = "pop"
			sim.takeoff_pos = sim.pos
			var r := {"wall": 0, "jump": 0.0, "prev": sim.pos, "in": false}
			run(sim, 1.6, [[0.0, "lock", true]], 120, func(s):
				if s.state == SkaterSim.S.WALL:
					r.wall += 1
					if r.wall > 2:
						r.jump = maxf(r.jump, (s.pos - r.prev - s.vel / 120.0).length())
				if s.state != SkaterSim.S.BAIL and s.pos.x > x - 0.10 and s.pos.z < -3.02 and s.pos.z > -3.48:
					r.in = true
				r.prev = s.pos
				s.events.clear())
			check(r.wall > 10, "no wallride to test with (%.1f m/s)" % v)
			check(not r.in, "inside a pilaster at %.1f m/s" % v)
			check(r.jump < 0.04, "the wheels jumped %.0f mm on the wall at %.1f m/s" % [r.jump * 1000.0, v])


func test_nobody_is_stuck_on_a_lip() -> void:
	X = -100.0
	var x := _place()
	var k := TestKit.new(holder)
	k.plane("concrete", x - 30, -30, x + 30, 30)
	k.quarter("concrete", Vector3(x, 0, 0), F, 20.0, 1.8, 84.0, 5.0)
	var lip := Vector3(x, 0, 0) + F * (1.8 * sin(deg_to_rad(84.0))) + Vector3.UP * (1.8 * (1.0 - cos(deg_to_rad(84.0))))
	k.box("granite", Vector3(x + 20, 0, -4), Vector3(x + 26, 0.5, 4), true)
	var sim := await make_sim(k)
	for over: float in [0.05, 0.10, 0.15, 0.19]:
		for a: float in [0.0, 20.0, 50.0, 80.0]:
			var d := Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(a))
			var at := lip - d * (0.19 * d.z - over) / maxf(d.z, 0.2)
			at.z = lip.z - (0.19 * d.z - over)
			at.x = x
			sim.reset(at, d, 0.0)
			run(sim, 3.0, [[0.0, "y", 1.0], [0.0, "push", true]], 120, func(s): s.events.clear())
			check(sim.pos.distance_to(at) > 0.8, "stuck on the lip, %.2f over it at %.0f degrees: moved %.2f m" % [over, a, sim.pos.distance_to(at)])
	for a: float in [0.0, 30.0, 60.0]:
		var d := Vector3(-1, 0, 0).rotated(Vector3.UP, deg_to_rad(a))
		var at := Vector3(x + 20.0, 0.5, 0.0) - d * 0.12
		sim.reset(at, d, 0.0)
		run(sim, 3.0, [[0.0, "y", 1.0], [0.0, "push", true]], 120, func(s): s.events.clear())
		check(sim.pos.distance_to(at) > 0.8, "stuck on a ledge end at %.0f degrees" % a)


func test_landings_do_not_jump() -> void:
	X = 100.0
	var x := _place()
	var k := TestKit.new(holder)
	k.plane("concrete", x - 20, -40, x + 20, 20)
	k.stairs("granite", Vector3(x, 1.6, 0), F, 8.0, 10, 0.16, 0.32)
	k.quarter("concrete", Vector3(x, 0, -20), F, 16.0, 2.2, 84.0, 3.0)
	k.box("granite", Vector3(x - 12, 0, -10), Vector3(x - 8, 0.45, 0), true)
	var sim := await make_sim(k)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var worst := 0.0
	var count := 0
	for i in 400:
		var d := F.rotated(Vector3.UP, rng.randf_range(-0.9, 0.9))
		var v := rng.randf_range(2.0, 9.0)
		sim.reset(Vector3(x, 0, 10), d, v)
		sim.state = SkaterSim.S.AIR
		sim.fwd = d
		sim.pos = Vector3(x + rng.randf_range(-11, 3), rng.randf_range(0.8, 2.6), rng.randf_range(-22, 1))
		sim.vel = d * v + Vector3.UP * rng.randf_range(-4.0, 2.0)
		sim.air_t = 0.3
		sim.takeoff_kind = "roll"
		sim.takeoff_pos = sim.pos
		var r := {"prev": sim.pos, "pv": sim.vel, "jump": 0.0, "where": sim.pos, "ev": ""}
		run(sim, 1.2, [], 120, func(s):
			var eye: Vector3 = s.pos + s.snap_off
			if s.state == SkaterSim.S.RIDE and r.prev != null:
				var j: float = (eye - r.prev - (r.pv + s.vel) * 0.5 / 120.0).length()
				if j > r.jump:
					r.jump = j
					r.where = s.pos
					r.ev = "%s up %s v %s" % [str(s.events.map(func(e): return e.e)), str(s.up), str(s.vel)]
			r.prev = eye
			r.pv = s.vel
			s.events.clear())
		worst = maxf(worst, r.jump)
		if r.jump > 0.045:
			count += 1
			print("   landing %d: %.0f mm at %s, %s" % [i, r.jump * 1000.0, str(r.where - Vector3(x, 0, 0)), r.ev])
	check(count == 0, "%d of 400 landings moved the board in one tick by up to %.0f mm" % [count, worst * 1000.0])
