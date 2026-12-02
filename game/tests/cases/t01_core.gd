extends TestCase
## Core physics expectations, written before the simulation.

const F := Vector3(0, 0, -1)


func test_flat_roll_stays_on_ground() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	var sim := await make_sim(k)
	sim.reset(Vector3(0, 0, 30), F, 6.0)
	var worst := [0.0]
	run(sim, 3.0, [[0.0, "y", 0.0]], 60, func(s): worst[0] = maxf(worst[0], absf(s.pos.y)))
	check(worst[0] < 0.003, "left the ground on flat by %.4f m" % worst[0])
	check(sim.state == SkaterSim.S.RIDE, "should still be riding")
	info["speed_after_3s"] = snappedf(sim.vel.length(), 0.01)


func test_pop_answers_within_two_frames() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	for fps in [30, 60, 120]:
		var sim := await make_sim(k) if fps == 30 else _resim(k)
		sim.reset(Vector3(0, 0, 30), F, 6.0)
		var left := [-1.0]
		run(sim, 1.4, [[0.1, "pop", true], [0.5, "pop", false]], fps, func(s):
			if left[0] < 0.0 and s.state == SkaterSim.S.AIR: left[0] = s.time)
		check(left[0] > 0.0, "never left the ground at %d fps" % fps)
		check(left[0] - 0.5 <= 2.0 / 60.0 + 1.0 / fps + 0.001, "left the ground %.3f s after letting go at %d fps" % [left[0] - 0.5, fps])
		info["leave_%d" % fps] = snappedf(left[0] - 0.5, 0.001)


func _resim(k: TestKit) -> SkaterSim:
	var es := EdgeSet.new()
	for e in k.edges:
		es.add_polyline(e.pts, e.kind, e.surf, e.out, e.up, e.width)
	es.build()
	var s := SkaterSim.new()
	s.setup(WorldQuery.new(holder.get_world_3d()), es)
	return s


func test_ollie_height_and_airtime() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	var sim := await make_sim(k)
	for c in [[0.06, 0.30, 0.55], [0.55, 0.78, 1.05]]:
		sim.reset(Vector3(0, 0, 30), F, 6.0)
		var st := {"apex": 0.0, "t0": -1.0, "t1": -1.0}
		run(sim, 2.2, [[0.1, "pop", true], [0.1 + c[0], "pop", false]], 60, func(s):
			st.apex = maxf(st.apex, s.pos.y)
			if s.state == SkaterSim.S.AIR and st.t0 < 0.0: st.t0 = s.time
			if s.state == SkaterSim.S.RIDE and st.t0 > 0.0 and st.t1 < 0.0: st.t1 = s.time)
		between(st.apex, c[1], c[2], "ollie apex for hold %.2f" % c[0])
		var air: float = st.t1 - st.t0
		# (it was the time of a stone thrown as high until Ryan said he floats: the tracked skaters' boards are back after 0.61 to 0.79 of
		# that, because legs bring them up under a body that rises less. See t42_air.gd, tools/measure/ollies.py)
		between(air / (2.0 * sqrt(2.0 * st.apex / 9.81)), 0.61, 0.82, "air time against a stone thrown as high")
		info["apex_%.2f" % c[0]] = snappedf(st.apex, 0.001)
		info["air_%.2f" % c[0]] = snappedf(air, 0.001)


func test_ledge_locks_and_holds_to_the_end() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(1.0, 0, -12), Vector3(1.6, 0.42, -4), true)
	var sim := await make_sim(k)
	# the lean onto an edge is limited to 0.35 m now (it was 0.50), and takes the stick: nothing is pulled in from a distance
	for off: float in [0.30, 0.20, 0.10, 0.60]:
		sim.reset(Vector3(1.0 - off, 0, 2.5), F, 6.0)
		var st := {"lock": null, "dist": 9.0, "lost": false, "end": null}
		run(sim, 3.2, [[0.35, "pop", true], [0.80, "pop", false], [0.90, "x", 1.0], [1.35, "x", 0.0], [0.95, "lock", true], [2.6, "lock", false]], 60, func(s):
			for e in s.events:
				if e.e == "lock":
					st.lock = e
					st.dist = e.dist
				if e.e == "grind_end": st.end = e
			s.events.clear())
		if off > 0.5:
			check(st.lock == null, "locked on from %.2f m to the side" % off)
			continue
		check(st.lock != null, "did not lock on from %.2f m to the side" % off)
		if st.lock:
			check(st.lock.moved <= 0.12 and st.dist <= 0.10, "pulled in from %.3f m at the moment of contact" % st.lock.moved)
			check(st.end != null and st.end.why == "end", "should run to the end, ended by %s" % (st.end.why if st.end else "nothing"))
		info["dist_%.2f" % off] = snappedf(st.dist, 0.001)


func test_rail_locks_from_angles() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.rail("steel", PackedVector3Array([Vector3(0, 0.40, -2), Vector3(0, 0.40, -9)]))
	var sim := await make_sim(k)
	for deg: float in [0.0, 8.0, 15.0, 25.0]:
		var dir := F.rotated(Vector3.UP, deg_to_rad(deg))
		# a skater times it: cross the rail's line on the way down, half a second after a full pop (0.72 s until jumps were as quick as
		# tracked ones)
		var target := Vector3(0, 0, -3.4)
		sim.reset(target - dir * 6.2, dir, 6.5)
		var st := {"lock": null}
		run(sim, 2.2, [[0.05, "pop", true], [0.45, "pop", false], [0.55, "lock", true]], 60, func(s):
			for e in s.events:
				if e.e == "lock": st.lock = e
			s.events.clear())
		check(st.lock != null, "no lock at %.0f degrees" % deg)
		if st.lock: info["dist_%d" % int(deg)] = snappedf(st.lock.dist, 0.001)


func test_wall_is_solid() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("brick", Vector3(-60, 0, -10.3), Vector3(60, 4, -10), false)
	var sim := await make_sim(k)
	for deg: float in [0.0, 30.0, 60.0, 80.0]:
		for sp: float in [2.0, 6.0, 12.0]:
			for pop in [false, true]:
				var dir := F.rotated(Vector3.UP, deg_to_rad(deg))
				sim.reset(Vector3(0, 0, -6), dir, sp)
				var minz := [9.0]
				var scr: Array = [[0.0, "pop", true], [0.15, "pop", false]] if pop else []
				var dbg := [""]
				run(sim, 2.0, scr, 60, func(s):
					if s.pos.z < minz[0]:
						minz[0] = s.pos.z
						dbg[0] = "state %d t %.2f pos %s vel %s up %s why %s" % [s.state, s.time, s.pos, s.vel, s.up, s.bail_why])
				if minz[0] <= -10.02: print(dbg[0])
				check(minz[0] > -10.02, "went %.3f m into the wall (deg %.0f speed %.0f pop %s)" % [-10.0 - minz[0], deg, sp, pop])


func test_quarter_pipe_height_matches_energy() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -10, 60, 60)
	var h := k.quarter("concrete", Vector3(0, 0, -10), F, 20, 2.4, 88.0, 3.0)
	var sim := await make_sim(k)
	for v: float in [7.5, 9.0]:
		sim.reset(Vector3(0, 0, -4), F, v)
		var st := {"top": 0.0, "air": false, "back": false, "deck": false}
		run(sim, 4.0, [[0.0, "push", false]], 60, func(s):
			st.top = maxf(st.top, s.pos.y)
			if s.state == SkaterSim.S.AIR and s.pos.y > h: st.air = true
			if st.air and s.state == SkaterSim.S.RIDE and s.pos.y < h - 0.05: st.back = true
			if st.air and s.state == SkaterSim.S.RIDE and s.pos.y > h - 0.02: st.deck = true)
		var ideal: float = v * v / (2.0 * 9.81)
		check(st.air, "no air at %.1f m/s" % v)
		check(st.back and not st.deck, "did not come back into the ramp at %.1f m/s (back %s deck %s)" % [v, st.back, st.deck])
		between(st.top / ideal, 0.86, 1.02, "height versus energy at %.1f" % v)
		info["h_%.1f" % v] = [snappedf(st.top, 0.01), snappedf(ideal, 0.01)]


func test_bank_launches_along_its_slope() -> void:
	for deg: float in [20.0, 30.0]:
		var k := TestKit.new(holder)
		k.plane("concrete", -60, -10, 60, 60)
		k.bank("concrete", Vector3(0, 0, -6), F, 6, 1.1, deg, 0.0)
		k.plane("concrete", -60, -60, 60, -10, -3.0)
		var sim := await make_sim(k)
		sim.reset(Vector3(0, 0, 1), F, 8.0)
		var st := {"ang": -99.0}
		run(sim, 2.0, [], 60, func(s):
			if s.state == SkaterSim.S.AIR and st.ang < -90.0 and s.pos.y > 0.5:
				st.ang = rad_to_deg(asin(clampf(s.vel.y / s.vel.length(), -1, 1))))
		near(st.ang, deg, 4.0, "launch angle of a %.0f degree bank" % deg)
		info["launch_%d" % int(deg)] = snappedf(st.ang, 0.1)
		k.root.queue_free()
		await tree.physics_frame


func test_stairs_are_solid() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -20, 0, 20, 40, 1.2)
	k.stairs("granite", Vector3(0, 1.2, 0), F, 8, 8)
	k.plane("concrete", -20, -60, 20, -2.24, 0.0)
	var sim := await make_sim(k)
	for sp: float in [3.0, 6.0, 9.0]:
		for ollie in [false, true]:
			sim.reset(Vector3(0, 1.2, 4), F, sp)
			var t_edge := 4.0 / sp
			var low := [9.0]
			var scr: Array = [[maxf(0.0, t_edge - 0.4), "pop", true], [t_edge - 0.06, "pop", false]] if ollie else []
			run(sim, 3.0, scr, 60, func(s): low[0] = minf(low[0], s.pos.y))
			check(low[0] > -0.05, "fell through the stairs or floor to %.3f (speed %.0f ollie %s)" % [low[0], sp, ollie])


func test_same_input_same_result() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(1.0, 0, -12), Vector3(1.6, 0.42, -4), true)
	var sim := await make_sim(k)
	var scr := [[0.2, "x", -0.4], [0.5, "x", 0.2], [0.7, "x", 0.0], [0.35, "pop", true], [0.80, "pop", false], [0.95, "lock", true], [1.6, "lock", false], [1.7, "flip", true], [1.75, "flip", false]]
	var out: Array = []
	for i in 2:
		sim.reset(Vector3(0.7, 0, 2.5), F, 6.0)
		run(sim, 4.0, scr.duplicate(true), 60)
		out.append([sim.pos, sim.vel, sim.state])
	check(out[0] == out[1], "two identical runs differ: %s vs %s" % [out[0], out[1]])


func test_frame_rate_does_not_change_the_line() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(1.0, 0, -12), Vector3(1.6, 0.42, -4), true)
	var sim := await make_sim(k)
	var ends: Array = []
	for fps in [30, 60, 120]:
		sim.reset(Vector3(0.7, 0, 2.5), F, 6.0)
		var st := {"lock": false}
		run(sim, 3.0, [[0.4, "pop", true], [0.8, "pop", false], [0.8, "x", 1.0], [1.2, "x", 0.0], [0.9, "lock", true], [2.2, "lock", false]], fps, func(s):
			for e in s.events:
				if e.e == "lock": st.lock = true
			s.events.clear())
		check(st.lock, "no lock at %d fps" % fps)
		ends.append(sim.pos)
	check(ends[0].distance_to(ends[2]) < 0.25, "30 and 120 fps end %.3f m apart" % ends[0].distance_to(ends[2]))
	info["apart"] = snappedf(ends[0].distance_to(ends[2]), 0.001)
