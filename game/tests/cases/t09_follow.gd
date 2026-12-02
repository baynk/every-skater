extends TestCase
## A grind follows its edge for as long as there is edge: across joins between pieces and round gentle bends.
## Locks set the board down on the edge without swinging past it, and nothing the eye sees jumps.

const F := Vector3(0, 0, -1)


## The rail as two pieces that meet: one lock, held to the end of the second piece.
func test_a_grind_goes_on_from_one_piece_to_the_next() -> void:
	var X := -3000.0
	for c in [[0.0, 0.0], [18.0, 0.0], [-25.0, 0.0], [0.0, 20.0], [30.0, 0.0]]:
		X += 60.0
		var bend := deg_to_rad(c[0])      # in plan
		var drop := deg_to_rad(c[1])      # in height
		var k := TestKit.new(holder)
		k.plane("concrete", X - 25, -60, X + 25, 20)
		var a := Vector3(X, 1.2, 0)
		var b := Vector3(X, 1.2, -5)
		var d := F.rotated(Vector3.UP, bend)
		d = (d * cos(drop) - Vector3.UP * sin(drop)).normalized()
		var e := b + d * 3.0
		k.rail("steel", PackedVector3Array([a, b]), 0.025, false)
		# the second piece is drawn the other way round
		k.rail("steel", PackedVector3Array([e, b]), 0.025, false)
		var sim := await make_sim(k)
		sim.reset(Vector3(X, 0, 3.0), F, 7.0)
		sim.pos = Vector3(X, 1.30, 0.4)
		sim.state = SkaterSim.S.AIR
		sim.air_t = 0.3
		sim.takeoff_kind = "roll"
		sim.vel = F * 7.0 - Vector3.UP * 0.6
		var st := {"locks": 0, "ends": [], "s": 0.0, "jump": 0.0, "eye": Vector3.INF, "far": 0.0}
		run(sim, 2.0, [[0.0, "lock", true]], 120, func(s):
			for ev in s.events:
				if ev.e == "lock":
					st.locks += 1
				elif ev.e == "grind_end":
					st.ends.append([ev.why, (s.pos - b).dot(d)])
			if s.state == SkaterSim.S.GRIND:
				var eye: Vector3 = s.pos + s.snap_off
				if st.eye != Vector3.INF:
					st.jump = maxf(st.jump, (eye - st.eye - (s.vel + s.snap_v) / 120.0).length())
				st.eye = eye
			else:
				st.eye = Vector3.INF
			s.events.clear())
		var name := "bend %d drop %d" % [c[0], c[1]]
		check(st.locks == 1, "%s: locked %d times" % [name, st.locks])
		check(st.ends.size() >= 1 and st.ends[0][0] == "end" and st.ends[0][1] > 2.7, "%s: ended %s" % [name, st.ends])
		check(st.jump < 0.03, "%s: the board jumped %.0f mm" % [name, st.jump * 1000])


## A corner too sharp to follow is an end.
func test_a_sharp_corner_is_an_end() -> void:
	var X := -2600.0
	var k := TestKit.new(holder)
	k.plane("concrete", X - 25, -60, X + 25, 20)
	k.box("granite", Vector3(X - 2, 0, -5), Vector3(X, 0.5, 0), true)
	var sim := await make_sim(k)
	sim.reset(Vector3(X, 0, 3.0), F, 6.0)
	sim.pos = Vector3(X, 0.6, -0.5)
	sim.state = SkaterSim.S.AIR
	sim.air_t = 0.3
	sim.takeoff_kind = "roll"
	sim.vel = F * 6.0 - Vector3.UP * 0.6
	var ends: Array = []
	run(sim, 1.6, [[0.0, "lock", true]], 120, func(s):
		for ev in s.events:
			if ev.e == "grind_end":
				ends.append([ev.why, s.pos])
		s.events.clear())
	check(ends.size() >= 1 and ends[0][0] == "end" and absf(ends[0][1].z + 5.0) < 0.12 and absf(ends[0][1].x - X) < 0.05, "ended %s" % [ends])


## Coming at a rail from an angle the board stops on it.
func test_a_lock_does_not_swing_past_the_edge() -> void:
	var X := -2400.0
	for deg: float in [15.0, 25.0, 35.0, 45.0]:
		for v: float in [4.0, 7.0, 10.0]:
			X += 30.0
			var k := TestKit.new(holder)
			k.plane("concrete", X - 15, -60, X + 15, 20)
			k.rail("steel", PackedVector3Array([Vector3(X, 0.5, 8), Vector3(X, 0.5, -30)]), 0.025, false)
			var sim := await make_sim(k)
			var d := F.rotated(Vector3.UP, deg_to_rad(deg))      # crossing toward -x
			sim.reset(Vector3(X, 0, 3.0), d, v)
			sim.pos = Vector3(X, 0.75, 0.0) - d * 0.16 * v
			sim.state = SkaterSim.S.AIR
			sim.air_t = 0.3
			sim.takeoff_kind = "pop"
			sim.takeoff_pos = sim.pos - d
			sim.vel = d * v - Vector3.UP * 0.8
			var st := {"over": 0.0, "lock": false, "jump": 0.0, "eye": Vector3.INF, "v": Vector3.ZERO}
			run(sim, 0.6, [[0.0, "lock", true]], 120, func(s):
				var eye: Vector3 = s.pos + s.snap_off
				var now: Vector3 = (s.vel + s.snap_v) / 120.0
				if s.state == SkaterSim.S.GRIND:
					st.lock = true
					st.over = maxf(st.over, X - eye.x)
				if st.eye != Vector3.INF and s.state != SkaterSim.S.BAIL:
					var step: Vector3 = eye - st.eye
					st.jump = maxf(st.jump, step.distance_to(Geometry3D.get_closest_point_to_segment(step, st.v, now)))
				st.eye = eye
				st.v = now
				s.events.clear())
			var name := "%d deg at %.0f m/s" % [deg, v]
			if st.lock:
				check(st.over < 0.03, "%s: the board swung %.0f mm past the rail" % [name, st.over * 1000])
				check(st.jump < 0.03, "%s: jumped %.0f mm" % [name, st.jump * 1000])


## A wallride starts only on a wall the feet can reach, with a ride in it.
func test_no_wallride_behind_a_pier() -> void:
	var X := -1900.0
	var k := TestKit.new(holder)
	k.plane("concrete", X - 15, -60, X + 15, 20)
	# a wall with piers standing 0.55 m out of it every 3 m
	k.box("brick", Vector3(X + 2, 0, -50), Vector3(X + 3, 5, 10), false)
	for i in 14:
		k.box("brick", Vector3(X + 1.45, 0, 6.0 - i * 3.0), Vector3(X + 2, 5, 6.5 - i * 3.0), false)
	var sim := await make_sim(k)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var worst := 0.0
	var rides := 0
	for i in 160:
		var deg := rng.randf_range(8.0, 40.0)
		var v := rng.randf_range(4.0, 13.0)
		var d := F.rotated(Vector3.UP, -deg_to_rad(deg))
		sim.reset(Vector3(X, 0, 5), d, v)
		sim.state = SkaterSim.S.AIR
		sim.pos = Vector3(X + rng.randf_range(0.0, 1.2), rng.randf_range(0.6, 1.4), rng.randf_range(-20, 4))
		sim.vel = d * v + Vector3.UP * rng.randf_range(0.0, 2.5)
		sim.air_t = 0.2
		sim.takeoff_kind = "pop"
		sim.takeoff_pos = sim.pos - d
		var st := {"eye": Vector3.INF, "v": Vector3.ZERO}
		var got := {"w": 0.0, "n": 0}
		run(sim, 0.7, [[0.0, "lock", true]], 120, func(s):
			var eye: Vector3 = s.pos + s.snap_off
			var now: Vector3 = (s.vel + s.snap_v) / 120.0
			if st.eye != Vector3.INF and s.state != SkaterSim.S.BAIL:
				var step: Vector3 = eye - st.eye
				got.w = maxf(got.w, step.distance_to(Geometry3D.get_closest_point_to_segment(step, st.v, now)))
			st.eye = eye
			st.v = now
			for e in s.events:
				if e.e == "wall":
					got.n += 1
			s.events.clear())
		rides += got.n
		worst = maxf(worst, got.w)
	check(worst < 0.05, "the board jumped %.0f mm at a wallride (%d rides)" % [worst * 1000, rides])


## Rolling over something a few centimetres high: the eye sees the board come up, not jump.
func test_lips_are_rolled_over_without_a_jump() -> void:
	var X := -1700.0
	for h: float in [0.02, 0.03, 0.045]:
		for v: float in [2.0, 5.0, 9.0]:
			X += 30.0
			var k := TestKit.new(holder)
			k.plane("concrete", X - 12, -60, X + 12, 20)
			k.box("concrete", Vector3(X - 6, 0, -40), Vector3(X + 6, h, 0), false)
			var sim := await make_sim(k)
			sim.reset(Vector3(X, 0, 1.5), F, v)
			sim.push_rest = 9.0
			var st := {"jump": 0.0, "eye": Vector3.INF, "v": Vector3.ZERO, "y": 0.0}
			run(sim, 2.0, [], 120, func(s):
				var eye: Vector3 = s.pos + s.snap_off
				var now: Vector3 = (s.vel + s.snap_v) / 120.0
				if st.eye != Vector3.INF and s.state != SkaterSim.S.BAIL:
					var step: Vector3 = eye - st.eye
					st.jump = maxf(st.jump, step.distance_to(Geometry3D.get_closest_point_to_segment(step, st.v, now)))
				st.eye = eye
				st.v = now
				st.y = s.pos.y
				s.events.clear())
			check(st.jump < 0.02, "a %.0f mm lip at %.0f m/s: the board jumped %.0f mm" % [h * 1000, v, st.jump * 1000])
			check(absf(st.y - h) < 0.01 or v < 2.5, "a %.0f mm lip at %.0f m/s: ended at height %.3f" % [h * 1000, v, st.y])
