extends TestCase
## Falls are physics: nothing stretches, sinks, explodes or hangs, and the body comes to rest.
## Written before the ragdoll. Runs on real physics ticks.

const F := Vector3(0, 0, -1)


func _session() -> Session:
	var st: Stage = (load("res://tests/stage_lot.gd") as GDScript).new()
	holder.add_child(st)
	await st.build()
	var s := Session.new()
	holder.add_child(s)
	s.setup(st, Hero.build())
	return s


func _cases() -> Array:
	return [
		["flat 3", Vector3(20, 0, 20), F, 3.0, 0.0, Vector3.ZERO],
		["flat 6", Vector3(20, 0, 20), F, 6.0, 0.0, Vector3.ZERO],
		["flat 9", Vector3(20, 0, 20), F, 9.0, 0.0, Vector3.ZERO],
		["into ledge 7", Vector3(-11.7, 0, -1.0), F, 7.0, -1.0, Vector3.ZERO],
		["into wall 8", Vector3(26, 0, 0), Vector3(1, 0, 0), 8.0, -1.0, Vector3.ZERO],
		["in the air", Vector3(20, 0, 20), F, 7.0, 0.45, Vector3.ZERO],
		["on the quarter", Vector3(0, 0, -70), F, 8.5, 0.95, Vector3.ZERO],
	]


func test_fall_holds_together() -> void:
	var s := await _session()
	s.sim.stay_down = true           # the fall alone, not the fall after it
	var gap_all := 0.0
	var rows := {}
	for c in _cases():
		s.begin({"pos": [c[1].x, c[1].y, c[1].z], "dir": [c[2].x, c[2].y, c[2].z], "speed": c[3]}, 999.0)
		s.listening = false
		var t := 0.0
		var when: float = c[4]
		if c[0] == "in the air":
			s.inp.pop = true
		var fell := false
		var worst_gap := 0.0
		var worst_sink := 0.0
		var worst_speed := 0.0
		var nan := false
		var rest_t := -1.0
		var since := 0.0
		for i in 120 * 5:
			await tree.physics_frame
			t += 1.0 / 120.0
			if not fell and when >= 0.0 and t >= maxf(when, 0.1):
				s.sim._bail("Test")
			if s.sim.state == SkaterSim.S.BAIL or fell:
				if not fell:
					fell = true
					s.fall.hold = true       # stay down for the whole test
				since += 1.0 / 120.0
				var r: Dictionary = s.fall.report()
				if not r.ok:
					nan = true
					break
				worst_gap = maxf(worst_gap, r.gap)
				worst_sink = maxf(worst_sink, r.sink)
				worst_speed = maxf(worst_speed, r.speed)
				if r.speed < 0.6 and rest_t < 0.0 and since > 0.4:
					rest_t = since
				elif r.speed >= 0.6:
					rest_t = -1.0
				if since > 4.0:
					break
		check(fell, "%s: never fell" % c[0])
		check(not nan, "%s: not a number" % c[0])
		check(worst_gap < 0.035, "%s: a joint came apart by %.3f m" % [c[0], worst_gap])
		check(worst_sink < 0.06, "%s: sank %.3f m into something" % [c[0], worst_sink])
		check(worst_speed < c[3] * 1.35 + 9.0, "%s: a part reached %.1f m/s" % [c[0], worst_speed])
		check(rest_t > 0.0 and rest_t < 3.4, "%s: at rest after %.2f s" % [c[0], rest_t])
		rows[c[0]] = [snappedf(worst_gap, 0.001), snappedf(worst_sink, 0.001), snappedf(worst_speed, 0.1), snappedf(rest_t, 0.01), s.fall.report().who, snappedf(s.fall.report().speed, 0.01), s.fall.active]
		s.fall.hold = false
		s.sim.respawn()
		for k in 3:
			await tree.physics_frame
	info["gap_sink_speed_rest"] = rows


## Water carries him, slows him and takes the noise out of him, and dry again he falls like anybody.
func test_water_slows_him() -> void:
	var s := await _session()
	s.sim.stay_down = true
	s.begin({"pos": [20, 0, 20], "dir": [0, 0, -1], "speed": 7.0}, 999.0)
	s.listening = false
	s.fall.hold = true
	var hits := [0, 0]
	s.fall.thud.connect(func(_f: float, _at: Vector3, _i: int): hits[0] += 1)
	s.fall.board_hit.connect(func(_f: float, _at: Vector3): hits[1] += 1)
	for i in 30:
		await tree.physics_frame
	s.sim.water = [{"name": "River", "level": 3.0, "min": [-60.0, -60.0], "max": [60.0, 60.0]}]
	var v_half := -1.0
	var sink := 0.0
	var t := 0.0
	for i in 120 * 2:
		await tree.physics_frame
		if s.sim.state == SkaterSim.S.BAIL and s.fall.active:
			t += 1.0 / 120.0
			var v: Vector3 = s.fall.bodies[Fall.PELVIS].linear_velocity
			sink = maxf(sink, -v.y)
			if v_half < 0.0 and t >= 0.5:
				v_half = Vector3(v.x, 0, v.z).length()
	check(t > 1.5, "he did not go into the water")
	check(v_half >= 0.0 and v_half < 2.6, "half a second in the water he still goes at %.1f m/s" % v_half)
	check(sink < 1.3, "he sinks at %.1f m/s" % sink)
	check(hits[0] == 0 and hits[1] == 0, "%d blows of the body and %d of the board in the water" % hits)
	s.sim.water = []
	await tree.physics_frame
	await tree.physics_frame
	check(absf(s.fall.bodies[Fall.PELVIS].gravity_scale - 1.0) < 1e-4, "out of the water he is still light")
	info["half_sink"] = [v_half, sink]
	s.fall.hold = false
	s.sim.respawn()


## The body keeps the momentum it had: no jump in speed or place at the instant of the fall.
func test_fall_starts_where_the_body_was() -> void:
	var s := await _session()
	s.begin({"pos": [20, 0, 20], "dir": [0, 0, -1], "speed": 6.0}, 999.0)
	s.listening = false
	for i in 60:
		await tree.physics_frame
	await tree.process_frame
	var before: Vector3 = s.anim.global_transform * s.anim.rig.bone_global(RiderRig.HIPS).origin
	s.sim._bail("Test")
	await tree.physics_frame
	await tree.physics_frame
	var after: Vector3 = s.fall.part_pos(0)
	var moved := (after - before).length()
	check(moved < 6.0 * 5.0 / 120.0 + 0.06, "hips jumped %.3f m" % moved)
	var v: Vector3 = s.fall.part_vel(0)
	check(v.dot(F) > 3.0 and v.length() < 8.0, "hips kept their speed: %s" % v)


func test_respawn_leaves_nothing_moving() -> void:
	var s := await _session()
	s.begin({"pos": [20, 0, 20], "dir": [0, 0, -1], "speed": 6.0}, 999.0)
	s.listening = false
	for i in 40:
		await tree.physics_frame
	s.sim._bail("Test")
	for i in 100:
		await tree.physics_frame
	s.sim.respawn()
	await tree.physics_frame
	await tree.physics_frame
	await tree.process_frame
	check(not s.fall.active, "the fall is over")
	check(s.sim.state == SkaterSim.S.RIDE, "rolling again")
	var r: Vector3 = s.anim.global_transform * s.anim.rig.bone_global(RiderRig.HIPS).origin
	check((r - s.sim.pos).length() < 1.4, "body is over the board again")


## After a fall on ordinary ground he is getting up, from where he lies, before the picture goes on: no jump into it,
## nothing turns faster than a body can, nothing goes through the floor.
func test_he_gets_up() -> void:
	var s := await _session()
	var up_n := 0
	var all := 0
	var rows := {}
	for c in _cases():
		if c[0] in ["on the quarter"]:
			continue
		s.begin({"pos": [c[1].x, c[1].y, c[1].z], "dir": [c[2].x, c[2].y, c[2].z], "speed": c[3]}, 999.0)
		s.listening = false
		var when: float = c[4]
		if c[0] == "in the air":
			s.inp.pop = true
		var t := 0.0
		var fell := false
		var hips := 0.0
		var rise_t := -1.0
		var last_q: Array[Quaternion] = []
		var last_h := Vector3.ZERO
		var worst_q := 0.0
		var who := ""
		var worst_h := 0.0
		var low := 9.0
		var frozen := 0              # pictures at the end in which he stands there and nothing moves
		for i in 60 * 6:
			await tree.physics_frame
			await tree.physics_frame
			t += 1.0 / 60.0
			if not fell and when >= 0.0 and t >= maxf(when, 0.1):
				s.sim._bail("Test")
			if s.sim.state == SkaterSim.S.BAIL:
				fell = true
			elif fell:
				break
			if not fell or not s.fall.active:
				continue
			await tree.process_frame
			var h := s.anim.global_transform * s.anim.rig.g[RiderRig.HIPS].origin
			var qs: Array[Quaternion] = []
			for b in RiderRig.CORE.size():
				qs.append((s.anim.global_transform.basis * s.anim.rig.g[b].basis).orthonormalized().get_rotation_quaternion())
			if s.fall.rising:
				if rise_t < 0.0:
					rise_t = t
				elif last_q.size() > 0:
					var most := 0.0
					for b in RiderRig.CORE.size():
						var a := rad_to_deg(qs[b].angle_to(last_q[b]))
						most = maxf(most, a)
						if a > worst_q:
							worst_q = a
							who = RiderRig.CORE[b]
					worst_h = maxf(worst_h, h.distance_to(last_h))
					frozen = frozen + 1 if most < 0.15 and h.distance_to(last_h) < 0.0005 else 0
				for b in [RiderRig.HEAD, RiderRig.UCHEST, RiderRig.LLL, RiderRig.RLL, RiderRig.LH, RiderRig.RH]:
					low = minf(low, (s.anim.global_transform * s.anim.rig.g[b].origin).y)
				hips = h.y
			last_q = qs
			last_h = h
		all += 1
		if hips > 0.60:
			up_n += 1
		rows[c[0]] = [snappedf(rise_t, 0.01), snappedf(hips, 0.01), snappedf(worst_q, 0.1), who, snappedf(worst_h, 0.001), snappedf(low, 0.01), frozen]
		if rise_t >= 0.0:
			check(frozen <= 9, "%s: stands there like a post for %.2f s before he is back on the board" % [c[0], frozen / 60.0])
			check(worst_q < 22.0, "%s: %s turned %.1f degrees in one frame" % [c[0], who, worst_q])
			check(worst_h < 0.075, "%s: hips moved %.3f m in one frame" % [c[0], worst_h])
			check(low > -0.04, "%s: a part %.2f m under the floor" % [c[0], low])
	info["rise_hips_turn_who_move_low_frozen"] = rows
	check(up_n >= all - 1, "up from %d of %d falls" % [up_n, all])


## A fall is chaos, and one start of it says little: from many that differ by centimetres, degrees and a fifth of the speed, regular and
## goofy, the joints hold too, and nothing is jerked about while he gets up. (A foot that the engine let out on the far side of a wall's face;
## a thigh that stands straight up and was tilted out of the ground, now forwards and now back.)
func test_from_many_starts() -> void:
	var s := await _session()
	var w: RefCounted = (load("res://tests/t26_sweep.gd") as GDScript).new()
	var gap := {}
	var turn := {}
	for c: Array in [["wall", 14, true], ["flat3", 8, false], ["wall", 5, false]]:
		for k in int(c[1]):
			var r: Dictionary = await w.fall(tree, s, c[0], k, "t05", c[2])
			gap[c[0]] = maxf(gap.get(c[0], 0.0), r.gap)
			turn[c[0]] = maxf(turn.get(c[0], 0.0), r.turn)
			check(r.gap < 0.035, "%s, start %d: part %d came off its joint by %.3f m after %.2f s" % [c[0], k, r.part, r.gap, r.at])
			check(r.turn < 22.0, "%s, start %d: %s turned %.1f degrees in one picture %.2f s into the getting up" % [c[0], k, r.bone, r.turn, r.rise_at])
	info["gap"] = gap
	info["turn"] = turn


## The place ends at the back of its highest walls: there is nothing to come down on behind them, and who falls on top of one of them does not go over
## it into nothing (the prover's twelve at the Gatehouse Wall, Nov 28). Over an edge with ground under it he goes as before.
func test_nobody_falls_out_of_the_place() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -20, -19.6, 20, 20)
	k.box("concrete", Vector3(-20, 0, -20), Vector3(20, 10, -19.6), false)
	var sim := await make_sim(k)
	var inp := SimInput.new()
	for c: Array in [[Vector3(0.13, 0, -2.0), 0.0], [Vector3(4.6, 0, -1.9), 0.0], [Vector3(-9.0, 0, -3.5), 0.4], [Vector3(2.0, -1.0, -6.0), 0.8], [Vector3(0.5, 3.0, -4.0), 0.3]]:
		sim.reset(Vector3(0, 10.0 + float(c[1]), -19.8), Vector3(0, 0, -1), 1.0)
		sim.vel = c[0]
		sim._bail("Test")
		for i in 288:
			sim.tick(inp, 1.0 / 120.0)
			sim.events.clear()
			if sim.state == SkaterSim.S.BAIL:
				check(sim.pos.z > -20.05, "%s: %.2f m behind the wall, %.1f m up, %.2f s after the fall" % [c[0], -20.0 - sim.pos.z, sim.pos.y, sim.bail_t])
				if sim.pos.z < -20.05:
					break
	sim.reset(Vector3(0, 10.0, -19.7), Vector3(0, 0, 1), 1.0)
	sim.vel = Vector3(0, 0, 3.0)
	sim._bail("Test")
	for i in 240:
		sim.tick(inp, 1.0 / 120.0)
		sim.events.clear()
	check(sim.pos.y < 0.2 and sim.pos.z > -19.6, "off the front of it he falls: he lies at %s" % sim.pos)


## Who rides at a wall so fast that his wheels are in it when he is told to fall begins that fall before it.
func test_the_fall_begins_before_the_wall() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -20, -20, 20, 20)
	k.box("concrete", Vector3(5, 0, -20), Vector3(6, 4, 20), false)
	var sim := await make_sim(k)
	for c: Array in [[0.06, 30.0], [0.06, 45.0], [0.03, 30.0], [0.09, 45.0]]:
		sim.reset(Vector3(4.0, 0.0, 0.0), Vector3(1, 0, 0), 10.0)
		sim.pos = Vector3(5.0 + float(c[0]), 1.0, 0.0)
		sim.up = Vector3.UP.rotated(Vector3.BACK, deg_to_rad(float(c[1])))
		sim._bail("Hit the wall", Vector3(1, 0, 0))
		check(sim.pos.x < 5.005, "leant back by %d degrees, %.2f m in it: the fall begins %.3f m in it" % [c[1], c[0], sim.pos.x - 5.0])
		check((sim.pos + sim.bail_off).x < 5.0 - 0.08, "%s: its ball is %.2f m before it" % [c, 5.0 - (sim.pos + sim.bail_off).x])
	# and as it is in the game: in the tick he is stopped in, his wheels in the wall since the one before
	sim.reset(Vector3(4.0, 0.0, 0.0), Vector3(1, 0, 0), 10.0)
	for c: Array in [[0.07, 30.0], [0.06, 45.0]]:
		sim.reset(Vector3(4.0, 0.0, 0.0), Vector3(1, 0, 0), 10.0)
		sim.pos = Vector3(5.0 + float(c[0]), 1.0, 0.0)
		sim.up = Vector3.UP.rotated(Vector3.BACK, deg_to_rad(float(c[1])))
		sim.state = SkaterSim.S.AIR
		sim.grounded = false
		sim.vel = Vector3(9, 1, 0)
		var inp := SimInput.new()
		for i in 4:
			if sim.state != SkaterSim.S.BAIL:
				sim.tick(inp, 1.0 / 120.0)
		if sim.state == SkaterSim.S.BAIL:
			check(sim.pos.x < 5.005, "stopped leant back by %d degrees, %.2f m in it: the fall begins %.3f m in it" % [c[1], c[0], sim.pos.x - 5.0])


## Where he rolls on after a fall is the same whether it has been worked out in the tick he is put back in or a hundred questions at a time before it;
## and then that tick asks little (it took 14 ms at a cluttered place).
func test_where_he_rolls_on_is_worked_out_ahead() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -20, -20, 20, 20)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 26:
		var c := Vector3(rng.randf_range(-9, 9), 0, rng.randf_range(-9, 9))
		k.box("concrete", c, c + Vector3(rng.randf_range(0.3, 2.5), rng.randf_range(0.25, 1.2), rng.randf_range(0.3, 2.5)), false)
	var sim := await make_sim(k)
	var inp := SimInput.new()
	var dear := 0
	var late := 0
	var n := 0
	for j in 40:
		var at := Vector3(rng.randf_range(-10, 10), 0.0, rng.randf_range(-10, 10))
		var f := Vector3(1, 0, 0).rotated(Vector3.UP, rng.randf_range(-PI, PI)) if j % 4 > 0 else Vector3.ZERO
		var got: Array = []
		for ahead: bool in [false, true]:
			sim.reset(Vector3(-15, 0, 15), Vector3(1, 0, 0), 4.0)
			for i in 120:
				sim.tick(inp, 1.0 / 120.0)
			sim.waits = true
			sim.fell_again = false
			sim._bail("Test")
			sim.lies_at = at
			sim.lies_dir = f
			if ahead:
				for i in 400:
					sim.back_ahead(100)
			var q := sim.wq.queries
			sim.respawn()
			if ahead:
				late = maxi(late, sim.wq.queries - q)
			else:
				dear = maxi(dear, sim.wq.queries - q)
			got.append([sim.pos, sim.fwd, sim.vel])
			sim.waits = false
		n += int(got[0] == got[1])
	info["questions_in_the_tick_before_and_now"] = [dear, late]
	check(n == 40, "the same way on in %d of 40" % n)
	check(dear > 1500, "the place is cluttered: %d questions" % dear)
	check(late < 60, "worked out ahead that tick asks %d" % late)

