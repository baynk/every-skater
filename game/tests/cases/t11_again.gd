extends TestCase
## After a fall: he goes on from somewhere he can ride, lies where he lies, does not climb stairs by himself, and water
## is water. Written from what the proving programs reported, before the code.

const F := Vector3(0, 0, -1)


func _falls(sim: SkaterSim, secs: float, script: Array = []) -> Array:
	var out: Array = []
	run(sim, secs, script, 60, func(s):
		for e in s.events:
			if e.e == "bail":
				out.append({"t": s.time, "why": e.why, "pos": s.pos})
			elif e.e == "respawn":
				out.append({"t": s.time, "back": s.pos, "fwd": s.fwd, "v": s.vel.length()})
		s.events.clear())
	return out


## The room in front of him where he gets up again: a second and a half at the speed he is given.
func test_there_is_room_where_he_gets_up() -> void:
	for far: float in [3.2, 4.5, 6.0, 9.0]:
		for v: float in [5.6, 7.0]:
			var k := TestKit.new(holder)
			k.plane("concrete", -60, -60, 60, 60)
			k.box("brick", Vector3(-30, 0, -2), Vector3(30, 3, -1), false)
			var sim := await make_sim(k)
			sim.reset(Vector3(0, 0, -1 + far), F, v)
			var f := _falls(sim, 6.0)
			var back: Array = f.filter(func(x): return x.has("back"))
			check(f.size() > 0 and f[0].has("why"), "%.1f m, %.1f m/s: he falls first" % [far, v])
			if back.size() > 0:
				var b: Dictionary = back[0]
				var need: float = b.v * 1.5
				var room := 99.0
				if b.fwd.z < -0.01:
					room = (b.back.z - (-1.0)) / -b.fwd.z
				check(room >= need - 0.3, "%.1f m, %.1f m/s: %.1f m of room at %.1f m/s" % [far, v, room, b.v])
			k.root.queue_free()
			await tree.physics_frame


## With nobody at the controls he does not fall over the same thing again and again.
func test_a_second_fall_in_one_place_turns_him() -> void:
	for what: String in ["wall", "ledge"]:
		var k := TestKit.new(holder)
		k.plane("concrete", -60, -60, 60, 60)
		if what == "wall":
			k.box("brick", Vector3(-12, 0, -2), Vector3(12, 3, -1), false)
		else:
			k.box("granite", Vector3(-12, 0, -2), Vector3(12, 0.45, -1), true)
		var sim := await make_sim(k)
		sim.reset(Vector3(0, 0, 5), F, 6.0)
		var f := _falls(sim, 20.0).filter(func(x): return x.has("why"))
		check(f.size() <= 3, "%s: %d falls in 20 s" % [what, f.size()])
		sim.reset(Vector3(0, 0, 5), F, 6.0)
		f = _falls(sim, 20.0, [[0.0, "y", 1.0]]).filter(func(x): return x.has("why"))
		check(f.size() <= 3, "%s, pressing forward: %d falls in 20 s" % [what, f.size()])
		k.root.queue_free()
		await tree.physics_frame


## A kerb is hopped; a flight of stairs is not climbed.
func test_nobody_climbs_stairs_by_himself() -> void:
	for rise: float in [0.12, 0.16, 0.185]:
		for run_: float in [0.28, 0.34, 0.45]:
			var k := TestKit.new(holder)
			k.plane("concrete", -20, 0, 20, 40)
			for i in 6:
				k.box("granite", Vector3(-6, 0, -run_ * (i + 1)), Vector3(6, rise * (i + 1), -run_ * i), false)
			k.box("granite", Vector3(-6, 0, -20), Vector3(6, rise * 6, -run_ * 6), false)
			var sim := await make_sim(k)
			for v: float in [2.0, 4.1, 5.5]:
				sim.reset(Vector3(0, 0, 4), F, v)
				var top := [0.0]
				run(sim, 14.0, [], 60, func(s):
					if s.state != SkaterSim.S.BAIL:
						top[0] = maxf(top[0], s.pos.y)
					s.events.clear())
				check(top[0] < rise * 1.0 + 0.30, "%.3f x %.2f at %.1f m/s: climbed to %.2f of %.2f" % [rise, run_, v, top[0], rise * 6])
			k.root.queue_free()
			await tree.physics_frame


## Whoever holds POP down on the way to a kerb lifts over it, and at walking pace it is stepped up. (Nobody is lifted over anything for
## holding PUSH any more: "the game skates for you", the first critic said of exactly this.)
func test_a_kerb_is_still_hopped() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -20, 0, 20, 40)
	k.box("granite", Vector3(-6, -1, -20), Vector3(6, 0.15, 0), false)
	var sim := await make_sim(k)
	for v: float in [3.0, 4.5, 6.0]:
		sim.reset(Vector3(0, 0, 4), F, v)
		var f := _falls(sim, 3.0, [[0.1, "pop", true]])
		check(f.is_empty() and sim.pos.y > 0.12 and sim.pos.z < -1.0, "kerb at %.1f m/s: %s at %s" % [v, f, sim.pos])
	sim.reset(Vector3(0, 0, 2), F, 2.2)
	sim.push_rest = 9.0
	var g := _falls(sim, 2.5)
	check(g.is_empty() and sim.pos.y > 0.12 and sim.pos.z < -0.5, "kerb at a walk: %s at %s" % [g, sim.pos])


## Two kerbs with room to stand between them are two kerbs.
func test_two_kerbs_apart_are_two_hops() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -20, 0, 20, 40)
	k.box("granite", Vector3(-6, -1, -20), Vector3(6, 0.14, 0), false)
	k.box("granite", Vector3(-6, -1, -20), Vector3(6, 0.28, -2.4), false)
	var sim := await make_sim(k)
	sim.reset(Vector3(0, 0, 4), F, 5.0)
	var f := _falls(sim, 3.0, [[0.1, "pop", true]])
	check(f.is_empty() and sim.pos.y > 0.25, "two kerbs: %s at %s" % [f, sim.pos])


## Lying on the ground he has no speed, wherever the fall began.
func test_lying_still_is_still() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	var sim := await make_sim(k)
	for dy: float in [0.0, -0.05, -0.12, 0.3]:
		sim.reset(Vector3(0, 0, 4), F, 5.0)
		sim.stay_down = true
		run(sim, 0.2)
		sim.pos.y = dy
		sim._bail("Test")
		run(sim, 3.0)
		check(sim.vel.length() < 0.5, "began %.2f: still going %.1f m/s" % [dy, sim.vel.length()])
		check(absf(sim.pos.y) < 0.12, "began %.2f: lies at %.2f" % [dy, sim.pos.y])
		sim.stay_down = false


func test_water_is_a_fall() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -20, 0, 20, 40, 1.0)
	k.plane("concrete", -20, -40, 20, 0, -3.0)
	var sim := await make_sim(k)
	sim.water = [{"name": "River", "level": -1.0, "min": [-20.0, -40.0], "max": [20.0, 0.0]}]
	sim.reset(Vector3(0, 1.0, 9), F, 5.0)
	var f := _falls(sim, 8.0)
	var b: Array = f.filter(func(x): return x.has("why"))
	check(b.size() >= 1 and b[0].why == "In the river" and b[0].pos.y > -1.6, "into the water: %s" % [f.slice(0, 2)])
	var r: Array = f.filter(func(x): return x.has("back"))
	check(r.size() >= 1 and r[0].back.y > 0.9, "and back on dry ground: %s" % [r.slice(0, 1)])


## Off the side of a ramp whose edge is rounded, right along the face of it: down he comes.
func test_nobody_hangs_on_a_rounded_edge() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -20, -60, 20, 20)
	var top := 1.6
	var r := 0.10
	var pts: Array[Vector2] = [Vector2(0, -0.2)]
	for i in 4:
		var a := deg_to_rad(90.0 * i / 3.0)
		pts.append(Vector2(r - r * cos(a), top - r + r * sin(a)))
	pts.append(Vector2(4.0, top))
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		k.quad("concrete", Vector3(a.x, a.y, -50), Vector3(b.x, b.y, -50), Vector3(b.x, b.y, 10), Vector3(a.x, a.y, 10))
	var sim := await make_sim(k)
	for dx: float in [-0.02, 0.0, 0.0001, 0.02, 0.05, 0.08]:
		for v: float in [0.4, 1.5, 3.3, 5.0]:
			for dy: float in [0.0, 0.05, -0.1]:
				for side: float in [0.0, -0.5, 0.4]:
					sim.reset(Vector3(8, 0, 0), F, 1.0)
					sim.pos = Vector3(dx, top + dy, -2)
					sim.vel = Vector3(side, 0.0, -v)
					sim.up = Vector3.UP
					sim.fwd = F
					sim._to_air("roll")
					var air := [0.0]
					run(sim, 3.0, [], 60, func(s):
						if s.state == SkaterSim.S.AIR:
							air[0] += 1.0 / 120.0
						s.events.clear())
					check(air[0] < 1.6, "dx %.4f dy %.2f v %.1f side %.1f: %.2f s in the air" % [dx, dy, v, side, air[0]])


## When the time is up and nothing more can come of it, the run ends, whatever he is doing.
func test_the_run_ends() -> void:
	var sc := LineScore.new()
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	var sim := await make_sim(k)
	sc.setup(sim, {})
	sim.reset(Vector3(0, 0, 20), F, 5.0)
	sc.start(2.0)
	sim.state = SkaterSim.S.AIR
	for i in 120 * 14:
		sim.state = SkaterSim.S.AIR
		sc.tick(1.0 / 120.0)
	check(sc.over, "held in the air after the horn: the run never ends")
	sim.reset(Vector3(0, 0, 20), F, 5.0)
	sc.start(1.0)
	run(sim, 1.2, [[0.0, "lock", true]], 60, func(s):
		for e in s.events:
			sc.on_event(e)
		s.events.clear()
		sc.tick(1.0 / 120.0))
	for i in 120 * 14:
		sc.tick(1.0 / 120.0)
	check(sc.over, "a manual held for ever after the horn")
