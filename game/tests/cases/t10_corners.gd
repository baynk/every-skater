extends TestCase
## Corners, narrow tops, end walls, recesses and the sides of banks. Every case was found on the real level by the
## surface checker (research/prove, level 2527421243); tests written before the fixes.

const F := Vector3(0, 0, -1)

var X := 0.0


func _place(w := 40.0) -> float:
	X += w
	return X


func _fly(sim: SkaterSim, p: Vector3, v: Vector3, f: Vector3) -> void:
	sim.reset(p, f, 0.0)
	sim.state = SkaterSim.S.AIR
	sim.grounded = false
	sim.pos = p
	sim.up = Vector3.UP
	sim.fwd = f
	sim.vel = v
	sim.air_t = 0.3
	sim.takeoff_kind = "pop"
	sim.takeoff_pos = p


## The motion of what is drawn that neither the old velocity nor the new one explains (m).
func _eye(r: Dictionary, s: SkaterSim) -> float:
	var e: Vector3 = s.pos + s.snap_off
	var v: Vector3 = s.vel + s.snap_v
	var j := 0.0
	if r.has("e") and s.state != SkaterSim.S.BAIL and r.st != SkaterSim.S.BAIL:
		var m: Vector3 = e - r.e
		j = (m - Geometry3D.get_closest_point_to_segment(m, r.v / 120.0, v / 120.0)).length()
	r.e = e
	r.v = v
	r.st = s.state
	return j


## One truck comes down past the corner of something low and the other on its very corner.
func test_landing_on_a_corner_stays_on_top() -> void:
	X = -3000.0
	var sunk := {}
	var stuck := {}
	var jump := 0.0
	var n := 0
	for h: float in [0.15, 0.153, 0.19, 0.30]:
		var x := _place()
		var k := TestKit.new(holder)
		k.plane("concrete", x - 15, -15, x + 15, 15)
		k.box("concrete", Vector3(x, 0, -2), Vector3(x + 2, h, 0), false)
		var sim := await make_sim(k)
		for a in range(0, 360, 15):
			var f := F.rotated(Vector3.UP, deg_to_rad(a))
			for off: Vector2 in [Vector2(0.02, -0.02), Vector2(0.05, -0.15), Vector2(0.15, -0.04), Vector2(0.10, -0.10), Vector2(0.18, -0.03), Vector2(0.01, -0.3)]:
				for v: Vector3 in [Vector3(0, -2.5, 0), Vector3(0, -4, 0) + f * 2.0, Vector3(0, -8.9, 0) + f * 9.0]:
					_fly(sim, Vector3(x + off.x, h + 0.06, off.y) - Vector3(v.x, 0, v.z) * 0.012, v, f)
					var r := {"sunk": 0.0, "jump": 0.0}
					run(sim, 2.0, [], 120, func(s):
						var q: Vector3 = s.pos
						if s.state == SkaterSim.S.RIDE and q.x > x + 0.015 and q.x < x + 1.985 and q.z < -0.015 and q.z > -1.985:
							r.sunk = maxf(r.sunk, h - q.y)
						r.jump = maxf(r.jump, _eye(r, s))
						s.events.clear())
					n += 1
					jump = maxf(jump, r.jump)
					if r.sunk > 0.03:
						sunk["%.2f m, %d deg, %s" % [h, a, off]] = snappedf(r.sunk, 0.001)
					if sim.state == SkaterSim.S.RIDE and not sim._hit_front and not sim._hit_back:
						stuck["%.2f m, %d deg, %s, %s" % [h, a, off, v]] = true
	info["landings"] = n
	check(sunk.is_empty(), "%d of %d sank into it: %s" % [sunk.size(), n, str(sunk).left(300)])
	check(stuck.is_empty(), "%d of %d still perched: %s" % [stuck.size(), n, str(stuck).left(300)])
	check(jump < 0.03, "the eye jumped %.3f m" % jump)


## Standing or coming down across a top narrower than the wheelbase: he rolls off it, he does not stay.
func test_nobody_is_perched_on_a_narrow_top() -> void:
	X = -2000.0
	var bad := {}
	var sank := {}
	var n := 0
	for w: float in [0.10, 0.16, 0.22, 0.28, 0.34]:
		for h: float in [0.4, 1.2]:
			var x := _place()
			var k := TestKit.new(holder)
			k.plane("concrete", x - 15, -15, x + 15, 15)
			k.box("concrete", Vector3(x - 6, 0, -w * 0.5), Vector3(x + 6, h, w * 0.5), false)
			var sim := await make_sim(k)
			for a: float in [0.0, 2.0, 12.0, 35.0, 60.0]:
				for off: float in [0.0, 0.04, -0.09]:
					for held in 3:
						for fall: float in [0.0, -2.0]:
							var f := F.rotated(Vector3.UP, deg_to_rad(a))
							if fall == 0.0:
								sim.reset(Vector3(x, h, off), f, 0.0)
							else:
								_fly(sim, Vector3(x, h + 0.1, off), Vector3(0, fall, 0), f)
							var script := [] if held == 0 else ([[0.0, "y", 1.0], [0.0, "push", true]] if held == 1 else [[0.0, "y", -1.0]])
							var r := {"low": 0.0}
							run(sim, 2.5, script, 120, func(s):
								if s.state != SkaterSim.S.BAIL and absf(s.pos.z) < w * 0.5 - 0.02 and absf(s.pos.x - x) < 5.5 and s.up.y > 0.8:
									r.low = maxf(r.low, h - s.pos.y)
								s.events.clear())
							n += 1
							var gone := absf(sim.pos.z) > w * 0.5 or absf(sim.pos.x - x) > 0.5 or sim.state == SkaterSim.S.BAIL
							# lengthways on it he may stand: that is a board on a wall
							var along := absf(sim.fwd.x) > 0.9
							if not gone and not along and held == 1:
								bad["w %.2f h %.1f a %.0f off %.2f fall %.0f" % [w, h, a, off, fall]] = snappedf(sim.pos.z, 0.01)
							if r.low > 0.05:
								sank["w %.2f h %.1f a %.0f off %.2f held %d fall %.0f" % [w, h, a, off, held, fall]] = snappedf(r.low, 0.01)
	info["starts"] = n
	check(bad.is_empty(), "%d of %d stay where they are: %s" % [bad.size(), n, str(bad).left(300)])
	check(sank.is_empty(), "%d of %d sank into the wall: %s" % [sank.size(), n, str(sank).left(300)])


## At rest across a slope with forward held, the board turns down the slope and goes.
func test_across_a_slope_he_goes_down_it() -> void:
	X = -1000.0
	for deg: float in [20.0, 30.0, 45.0]:
		var x := _place()
		var k := TestKit.new(holder)
		k.plane("concrete", x - 15, -15, x + 15, 15)
		k.bank("concrete", Vector3(x, 0, 0), F, 12.0, 3.0, deg)
		var sim := await make_sim(k)
		for a: float in [90.0, -90.0, 80.0]:
			for held in 2:
				var f := F.rotated(Vector3.UP, deg_to_rad(a))
				sim.reset(Vector3(x, 2.0, -2.0 / tan(deg_to_rad(deg))), f, 0.0)
				var p0 := sim.pos
				run(sim, 1.5, [[0.0, "y", 1.0]] if held else [], 120, func(s): s.events.clear())
				check(sim.pos.y < p0.y - 0.5, "%.0f degrees, across at %.0f, %s: %.2f m down after 1.5 s" % [deg, a, "forward held" if held else "nothing held", p0.y - sim.pos.y])


## A half pipe with walls at its ends, at all the speed there is: an end wall is never ridden as ground.
func test_an_end_wall_is_never_ground() -> void:
	X = 1000.0
	var x := _place()
	var k := TestKit.new(holder)
	k.plane("concrete", x - 3, -14, x + 3, 14)
	for s: float in [-1.0, 1.0]:
		k.quarter("concrete", Vector3(x + 3 * s, 0, 0), Vector3(s, 0, 0), 28.0, 2.2, 90.0, 2.0, 0.4)
		k.quad("concrete", Vector3(x - 8, -0.5, 8 * s), Vector3(x + 8, -0.5, 8 * s), Vector3(x + 8, 6, 8 * s), Vector3(x - 8, 6, 8 * s))
	# a pipe: past upright it hangs over
	var px := x + 60.0
	for i in 48:
		var a0 := deg_to_rad(-125.0 + 250.0 * i / 48.0)
		var a1 := deg_to_rad(-125.0 + 250.0 * (i + 1) / 48.0)
		var p0 := Vector3(px + 2.2 * sin(a0), 2.2 - 2.2 * cos(a0), -8)
		var p1 := Vector3(px + 2.2 * sin(a1), 2.2 - 2.2 * cos(a1), -8)
		k.quad("concrete", p0, p1, p1 + Vector3(0, 0, 16), p0 + Vector3(0, 0, 16))
	for s: float in [-1.0, 1.0]:
		k.quad("concrete", Vector3(px - 5, -0.5, 8 * s), Vector3(px + 5, -0.5, 8 * s), Vector3(px + 5, 6, 8 * s), Vector3(px - 5, 6, 8 * s))
	var sim := await make_sim(k)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var worst := 0.0
	var flat := 0
	var what := ""
	var over := 0.0
	for i in 500:
		var cx: float = x if i % 2 == 0 else px
		var d := F.rotated(Vector3.UP, rng.randf_range(0.25, 1.35) * (1.0 if rng.randf() < 0.5 else -1.0) + (PI if rng.randf() < 0.5 else 0.0))
		sim.reset(Vector3(cx + rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-6, 6)), d, rng.randf_range(6.0, 14.0))
		var r := {"up": sim.up, "st": sim.state, "swing": 0.0, "wall": 0, "over": 0.0}
		run(sim, 3.0, [], 120, func(s):
			if s.state == SkaterSim.S.RIDE and r.st != SkaterSim.S.BAIL:
				r.swing = maxf(r.swing, rad_to_deg(s.up.angle_to(r.up)))
				if absf(s.up.z) > 0.8:
					r.wall += 1
				if r.st == SkaterSim.S.AIR and s.up.y < -0.15:
					r.over = maxf(r.over, -s.up.y)
			r.up = s.up
			r.st = s.state
			s.events.clear())
		if r.swing > worst:
			worst = r.swing
			what = "run %d" % i
		flat += r.wall
		over = maxf(over, r.over)
	check(flat == 0, "stood on an end wall for %d ticks" % flat)
	check(worst < 50.0, "the board turned %.0f degrees in one tick (%s)" % [worst, what])
	check(over == 0.0, "came down on an overhang, %.2f past upright" % over)


## A wall with a recess in it: the wheels reach the face he met, not one behind it, and they do not get there in one tick.
func test_a_wallride_reaches_only_what_it_meets() -> void:
	X = 2000.0
	var bad := 0
	var rode := 0
	var jump := 0.0
	var far := 0.0
	var n := 0
	var x := _place()
	var k := TestKit.new(holder)
	k.plane("concrete", x - 15, -15, x + 15, 15)
	# face at x, window from z 0 to -3, y 1.0 to 3.0, 0.3 deep
	k.box("brick", Vector3(x, 0, 0), Vector3(x + 1, 5, 10), false)
	k.box("brick", Vector3(x, 0, -14), Vector3(x + 1, 5, -3), false)
	k.box("brick", Vector3(x, 0, -3), Vector3(x + 1, 1.0, 0), false)
	k.box("brick", Vector3(x, 3.0, -3), Vector3(x + 1, 5, 0), false)
	k.box("brick", Vector3(x + 0.3, 1.0, -3), Vector3(x + 1, 3.0, 0), false)
	var sim := await make_sim(k)
	for y in range(6, 40, 2):
		for z in range(-20, 30, 3):
			for a: float in [20.0, 45.0]:
				var d := F.rotated(Vector3.UP, deg_to_rad(-a))
				_fly(sim, Vector3(x - 0.7, y / 10.0, z / 10.0), d * 8.0 + Vector3.UP * 1.2, d)
				var r := {"in": false, "wall": false, "jump": 0.0, "far": 0.0, "prev": sim.pos, "st": sim.state}
				run(sim, 0.8, [[0.0, "lock", true]], 120, func(s):
					if s.state == SkaterSim.S.WALL and r.st != SkaterSim.S.WALL:
						r.wall = true
						r.far = maxf(r.far, absf(s.pos.x - r.prev.x))
					var open: bool = s.pos.z > -2.97 and s.pos.z < -0.03 and s.pos.y > 0.98 and s.pos.y < 2.97
					if s.state != SkaterSim.S.BAIL and s.pos.x > x + 0.012 and not open:
						if not r.in and OS.has_environment("SHOW"):
							print("y %.1f z %.1f a %.0f: %s>%s pos %s prev %s %s" % [y / 10.0, z / 10.0, a, SkaterSim.S.keys()[r.st], SkaterSim.S.keys()[s.state], s.pos - Vector3(x, 0, 0), r.prev - Vector3(x, 0, 0), s.events.map(func(e): return e.e)])
						r.in = true
					r.prev = s.pos
					var j := _eye(r, s)
					r.jump = maxf(r.jump, j)
					s.events.clear())
				n += 1
				bad += 1 if r.in else 0
				rode += 1 if r.wall else 0
				jump = maxf(jump, r.jump)
				far = maxf(far, r.far)
	info["flights"] = n
	info["rode"] = rode
	check(rode > n / 4, "only %d of %d rode the wall" % [rode, n])
	check(bad == 0, "%d of %d ended up behind the face" % [bad, n])
	check(far < 0.20, "the wheels went %.2f m to the wall in one tick" % far)
	check(jump < 0.03, "the eye jumped %.3f m" % jump)


## The end of a bank, hit at a slant: the deck does not slide into it and come out on top.
func test_the_end_of_a_bank_is_solid() -> void:
	X = 3000.0
	var bad := {}
	var n := 0
	var x := _place()
	var k := TestKit.new(holder)
	k.plane("concrete", x - 25, -25, x + 25, 25)
	k.bank("concrete", Vector3(x, 0, 0), F, 6.0, 1.6, 45.0, 4.0)
	var sim := await make_sim(k)
	# the end faces are at x - 3 and x + 3, solid for z from 0 (nothing) to -1.6 (1.6 m high)
	for v: float in [4.0, 8.0, 12.0]:
		for a: float in [10.0, 20.0, 40.0]:
			for y in range(0, 12, 1):
				for z: float in [-0.2, -0.5, -0.8, -1.2]:
					for fly in 2:
						var d := F.rotated(Vector3.UP, deg_to_rad(-90.0 - a))
						var at := Vector3(x - 3.0, 0, z) - d * 1.2
						if fly:
							_fly(sim, at + Vector3.UP * (y / 10.0), d * v + Vector3.UP * 0.8, d)
						elif y == 0:
							sim.reset(at, d, v)
						else:
							continue
						var r := {"in": 0.0, "prev": sim.pos + Vector3.UP * 0.08, "fall": false}
						run(sim, 0.7, [], 120, func(s):
							var b: Vector3 = s.pos + s.up * 0.08
							var p: Vector3 = r.prev
							if s.state == SkaterSim.S.BAIL:
								r.fall = true
							if not r.fall and p.x < x - 3.0 and b.x >= x - 3.0:
								var f := (x - 3.0 - p.x) / (b.x - p.x)
								var c := p.lerp(b, f)
								# how far under the slope it went through the end
								var top := clampf(-c.z, 0.0, 1.6)
								if c.z < 0.0 and c.z > -5.6 and c.y < top:
									r.in = maxf(r.in, top - c.y)
							r.prev = b
							s.events.clear())
						n += 1
						if r.in > 0.02:
							bad["v %.0f a %.0f y %.1f z %.1f fly %d" % [v, a, y / 10.0, z, fly]] = snappedf(r.in, 0.01)
	info["runs"] = n
	check(bad.is_empty(), "%d of %d went through the end: %s" % [bad.size(), n, str(bad).left(300)])


## A narrow gap between a wall and the side of a transition: rolling along the wall never lifts him on to it in one tick.
func test_ground_never_jumps_up_under_the_wheels() -> void:
	X = 4000.0
	var worst := 0.0
	var what := ""
	for gap: float in [0.04, 0.08, 0.12, 0.2]:
		var x := _place()
		var k := TestKit.new(holder)
		k.plane("concrete", x - 15, -25, x + 15, 25)
		k.box("concrete", Vector3(x, 0, -12), Vector3(x + 1, 4, 12), false)
		k.quarter("concrete", Vector3(x - gap - 2.0, 0, 0), F, 4.0, 1.6, 70.0, 3.0)
		var sim := await make_sim(k)
		for off: float in [0.04, 0.06, 0.10, 0.16]:
			for v: float in [3.0, 6.0, 9.0, 12.0]:
				for a: float in [0.0, 1.5, -2.0]:
					var d := F.rotated(Vector3.UP, deg_to_rad(a))
					sim.reset(Vector3(x - off, 0, 3), d, v)
					var r := {"y": sim.pos.y, "st": sim.state, "up": 0.0}
					run(sim, 1.2, [], 120, func(s):
						if s.state == SkaterSim.S.RIDE and r.st == SkaterSim.S.RIDE:
							var lift: float = s.pos.y - r.y - maxf(s.vel.y, 0.0) / 120.0
							if lift > 0.045 and OS.has_environment("SHOW"):
								print("y gap %.2f off %.2f v %.0f a %.1f: lift %.3f pos %s vel %s up %s" % [gap, off, v, a, lift, s.pos - Vector3(x, 0, 0), s.vel, s.up])
							r.up = maxf(r.up, lift)
						r.y = s.pos.y
						r.st = s.state
						s.events.clear())
					if r.up > worst:
						worst = r.up
						what = "gap %.2f off %.2f v %.0f a %.1f" % [gap, off, v, a]
	check(worst < 0.05, "lifted %.2f m in one tick: %s" % [worst, what])


## Kerbs hopped, walls bumped, banks landed on: what is drawn never jumps.
func test_the_eye_never_jumps() -> void:
	X = 5000.0
	var x := _place()
	var k := TestKit.new(holder)
	k.plane("concrete", x - 30, -40, x + 30, 40)
	k.box("granite", Vector3(x - 8, 0, -8), Vector3(x - 4, 0.12, 0), true)
	k.box("granite", Vector3(x + 4, 0, -8), Vector3(x + 8, 0.18, 0), true)
	k.box("granite", Vector3(x - 2, 0, -12), Vector3(x + 2, 0.45, -6), true)
	k.bank("concrete", Vector3(x, 0, -18), F, 20.0, 1.5, 35.0)
	k.box("brick", Vector3(x - 14, 0, -16), Vector3(x - 13, 3, 6), false)
	k.quarter("concrete", Vector3(x + 14, 0, -6), Vector3(1, 0, 0), 14.0, 2.0, 84.0, 3.0)
	var sim := await make_sim(k)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var hist := {}
	var worst := 0.0
	for i in 700:
		var d := F.rotated(Vector3.UP, rng.randf_range(-PI, PI))
		var v := rng.randf_range(1.0, 10.0)
		var p := Vector3(x + rng.randf_range(-13, 13), 0, rng.randf_range(-16, 6))
		if i % 2 == 0:
			_fly(sim, p + Vector3.UP * rng.randf_range(0.6, 2.4), d * v + Vector3.UP * rng.randf_range(-4, 3), d)
		else:
			sim.reset(p + Vector3.UP * 0.5, d, v)
		var r := {"jump": 0.0, "ev": ""}
		var script := [[0.0, "lock", true]] if i % 3 == 0 else ([[0.2, "pop", true], [0.45, "pop", false]] if i % 3 == 1 else [])
		run(sim, 1.5, script, 120, func(s):
			var st: int = r.get("st", s.state)
			var j := _eye(r, s)
			if j > r.jump:
				r.jump = j
				r.ev = "%s>%s %s" % [SkaterSim.S.keys()[st], SkaterSim.S.keys()[s.state], ",".join(s.events.map(func(e): return e.e))]
			s.events.clear())
		worst = maxf(worst, r.jump)
		if r.jump > 0.03:
			hist[r.ev] = int(hist.get(r.ev, 0)) + 1
	check(hist.is_empty(), "up to %.3f m: %s" % [worst, str(hist)])


## A bank that runs up against a wall: rolling into the wall is rolling into a wall.
func test_a_wall_behind_a_bank_is_a_wall() -> void:
	X = 6000.0
	for deg: float in [20.0, 30.0, 35.0, 45.0, 60.0]:
		var x := _place()
		var k := TestKit.new(holder)
		k.plane("concrete", x - 15, -15, x + 15, 15)
		k.bank("concrete", Vector3(x, 0, 0), F, 16.0, 1.2, deg, 0.0)
		var z := -1.2 / tan(deg_to_rad(deg))
		k.box("brick", Vector3(x - 8, 0, z - 1.0), Vector3(x + 8, 5, z), false)
		var sim := await make_sim(k)
		for v: float in [3.0, 5.0, 8.0, 11.0]:
			for a: float in [0.0, 30.0, 60.0]:
				var d := F.rotated(Vector3.UP, deg_to_rad(a))
				sim.reset(Vector3(x, 0, 1.0), d, v)
				var r := {"tilt": 0.0, "through": false, "swing": 0.0, "up": sim.up}
				run(sim, 1.5, [], 120, func(s):
					if s.state == SkaterSim.S.RIDE:
						r.tilt = maxf(r.tilt, rad_to_deg(s.up.angle_to(Vector3.UP)))
						r.swing = maxf(r.swing, rad_to_deg(s.up.angle_to(r.up)))
					if s.state != SkaterSim.S.BAIL and s.pos.z < z - 0.02 and s.pos.y < 4.9:
						r.through = true
					r.up = s.up
					s.events.clear())
				check(r.tilt < deg + 6.0, "%.0f degree bank, %.0f m/s, %.0f across: rode up the wall, tilted %.0f" % [deg, v, a, r.tilt])
				check(not r.through, "%.0f degree bank, %.0f m/s: through the wall" % [deg, v])


## Coming back down to a coping with LOCK held: upright by the time the trucks are on it.
func test_locks_from_an_air_are_upright() -> void:
	X = 7000.0
	var x := _place(80.0)
	var k := TestKit.new(holder)
	k.plane("concrete", x - 30, -30, x + 30, 30)
	k.quarter("concrete", Vector3(x, 0, 0), F, 50.0, 2.2, 86.0, 4.0)
	var sim := await make_sim(k)
	var locks := 0
	var tilted := {}
	for v: float in [8.0, 9.5, 11.0]:
		for a: float in [20.0, 30.0, 40.0, 50.0]:
			for hold: float in [0.0, 0.25, 0.5, 0.7, 0.9]:
				var d := F.rotated(Vector3.UP, deg_to_rad(a))
				sim.reset(Vector3(x + 10, 0, 3.0), d, v)
				var r := {"tilt": 0.0, "n": 0, "up": sim.up, "st": sim.state, "left": -1.0}
				run(sim, 4.0, [], 120, func(s):
					if s.state == SkaterSim.S.AIR and r.left < 0.0:
						r.left = s.time
					s._in.lock = r.left >= 0.0 and s.time - r.left > hold
					if s.state == SkaterSim.S.GRIND and r.st == SkaterSim.S.AIR:
						r.n += 1
						r.tilt = maxf(r.tilt, rad_to_deg(s.up.angle_to(r.up)))
					r.up = s.up
					r.st = s.state
					s.events.clear())
				locks += r.n
				if r.tilt > 63.5:
					tilted["v %.0f a %.0f hold %.2f" % [v, a, hold]] = snappedf(r.tilt, 1.0)
	info["locks"] = locks
	check(tilted.is_empty(), "the board swung round as it locked: %s" % str(tilted))


## A slope that falls away before him is no edge: who comes down on it is not tripped over it. (Found by the level builder, November 26: in
## the tick in which he comes down he is a few millimetres under the slope, a level look ahead left it from behind, and what it met was
## taken for the side of something low: five hundredths of his speed gone, on every downhill landing.)
func test_a_slope_that_falls_away_is_no_edge() -> void:
	var k := TestKit.new(holder)
	var places := []
	for deg: float in [12.0, 16.0, 20.0, 25.0, 30.0, 40.0]:
		var x := _place()
		var d := Vector3(0, -sin(deg_to_rad(deg)), -cos(deg_to_rad(deg)))
		var e := Vector3(x, 0, 0)
		k.plane("concrete", x - 8, 0, x + 8, 20)
		# in strips, as a level has them
		for i in 8:
			var a := e + d * (2.0 * i)
			var b := e + d * (2.0 * i + 2.0)
			k.quad("concrete", b + Vector3(-8, 0, 0), b + Vector3(8, 0, 0), a + Vector3(8, 0, 0), a + Vector3(-8, 0, 0))
		places.append([deg, e, d])
	var sim := await make_sim(k)
	var clips := {}
	var n := 0
	for pl: Array in places:
		var deg: float = pl[0]
		var d: Vector3 = pl[2]
		var up_s := Vector3(0, -d.z, d.y).normalized()
		if up_s.y < 0.0:
			up_s = -up_s
		for v: float in [3.0, 4.5, 6.0, 8.0]:
			for high: float in [0.15, 0.4, 0.8, 1.3]:
				for off: float in [0.0, 0.037, 0.011]:
					var p: Vector3 = pl[1] + d * (1.0 + off) + Vector3(0.21, high, 0)
					_fly(sim, p, F * v, F)
					n += 1
					var r := {}
					var lost := 0.0
					await run(sim, 1.2, [], 60, func(s: SkaterSim):
						for e: Dictionary in s.events:
							if e.e == "clip":
								clips["%d" % int(deg)] = int(clips.get("%d" % int(deg), 0)) + 1
						s.events.clear())
					check(sim.state != SkaterSim.S.BAIL, "%d deg, %.1f m/s from %.2f m: %s" % [int(deg), v, high, sim.bail_why])
	check(clips.is_empty(), "tripped over a slope that falls away: %s of %d landings" % [clips, n])
	info["landings"] = n
