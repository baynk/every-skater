extends TestCase
## Ramps launch the way their shape says, every honest drop onto an edge locks, and what stands beside an
## edge is as solid in a grind as at any other time. Faults reported by the proving programs; tests written
## before the fixes.

const F := Vector3(0, 0, -1)


func test_banks_with_a_deck_launch_by_their_shape() -> void:
	var X := -100.0
	for deg: float in [20.0, 27.0, 35.0, 45.0, 55.0]:
		X += 40.0
		var k := TestKit.new(holder)
		k.plane("concrete", X - 20, -40, X + 20, 20)
		k.bank("concrete", Vector3(X, 0, 0), F, 6.0, 1.2, deg, 24.0)
		var sim := await make_sim(k)
		for v: float in [5.2, 6.0, 7.0, 8.0, 9.0, 10.0, 11.0]:
			sim.reset(Vector3(X, 0, 2.5), F, v)
			sim.push_rest = 9.0
			var st := {"lip": 0.0, "left": -99.0, "apex": -9.0, "air": false, "on": false}
			run(sim, 1.6, [], 120, func(s):
				if s.state == SkaterSim.S.RIDE and not st.air and s.up.y < cos(deg_to_rad(deg)) + 0.004:
					st.lip = s.vel.y
					st.on = true
				for e in s.events:
					if e.e == "air" and st.on and not st.air:
						st.air = true
						st.left = s.vel.y
					elif e.e == "land" and st.air:
						st.on = false
				if st.air and st.on:
					st.apex = maxf(st.apex, s.pos.y - 1.2)
				s.events.clear())
			var lip: float = st.lip
			var name := "%d deg at %.1f m/s (lip %.2f)" % [deg, v, lip]
			if lip > 2.7:
				check(st.air and st.left > lip * 0.86, "%s left with %.2f" % [name, st.left])
				check(st.apex > lip * lip / 19.62 * 0.74, "%s rose %.2f, shape says %.2f" % [name, st.apex, lip * lip / 19.62])
				check(st.apex < lip * lip / 19.62 * 1.15 + 0.06, "%s rose %.2f, too much" % [name, st.apex])
			elif lip > 0.3 and lip < 1.9:
				check(not st.air or st.apex < 0.10, "%s should roll over, rose %.2f" % [name, st.apex])


func test_crests_are_ridden_until_the_legs_run_out() -> void:
	# a smooth hump: gentle ones are hugged, sharp ones throw
	var X := -300.0
	for c in [[8.0, 5.0, false], [5.0, 4.5, false], [2.2, 9.0, true], [3.0, 10.5, true]]:
		X += 40.0          # one hump to a place: they all stay in the world
		var R: float = c[0]
		var k := TestKit.new(holder)
		var half := deg_to_rad(32.0)
		var pts: Array[Vector3] = []
		var n := 60
		for i in n + 1:
			var a := lerpf(-half, half, i / float(n))
			pts.append(Vector3(0, R * cos(a) - R * cos(half), -(R * sin(a) + R * sin(half))))
		# a straight run up to it so that only the crest is convex
		var tan0 := Vector3(0, sin(half), -cos(half))
		var foot := pts[0] - tan0 * 1.6
		var line: Array[Vector3] = [Vector3(0, foot.y, 12.0), foot]
		line.append_array(pts)
		var t1 := Vector3(0, -sin(half), -cos(half))
		line.append(pts[-1] + t1 * 1.6)
		line.append(line[-1] + F * 20.0)
		for i in line.size() - 1:
			k.quad("concrete", line[i] + Vector3(X - 4, 0, 0), line[i] + Vector3(X + 4, 0, 0), line[i + 1] + Vector3(X + 4, 0, 0), line[i + 1] + Vector3(X - 4, 0, 0))
		var sim := await make_sim(k)
		sim.reset(Vector3(X, foot.y, 4.0), F, c[1])
		sim.push_rest = 9.0
		var st := {"air": 0.0, "crest": pts[n / 2].y, "over": -9.0}
		run(sim, 2.4, [], 120, func(s):
			if s.state == SkaterSim.S.AIR and s.pos.z < 1.0:
				st.air += 1.0 / 120.0
				st.over = maxf(st.over, s.pos.y - st.crest)
			s.events.clear())
		if c[2]:
			check(st.air > 0.2, "R %.1f at %.1f m/s stayed glued (air %.2f s)" % [R, c[1], st.air])
		else:
			check(st.air < 0.06, "R %.1f at %.1f m/s left the ground for %.2f s" % [R, c[1], st.air])


func test_every_honest_drop_onto_an_edge_locks() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(0, 0, -20), Vector3(1.2, 0.42, 20), true)
	k.rail("steel", PackedVector3Array([Vector3(10, 0.5, 20), Vector3(10, 0.5, -20)]), 0.025, false)
	k.quarter("concrete", Vector3(-20, 0, 0), Vector3(-1, 0, 0), 40.0, 1.8, 84.0, 3.0)
	var sim := await make_sim(k)
	var bad := 0
	var n := 0
	var worst := {}
	for spot in [["ledge", 0.0, 0.42], ["rail", 10.0, 0.525]]:
		for fall: float in [0.4, 0.8, 1.2, 1.6, 2.0, 2.6, 3.2]:
			for off: float in [-0.08, -0.04, 0.0, 0.04, 0.08]:
				for ang: float in [-18.0, 0.0, 18.0]:
					for phase in 3:
						sim.reset(Vector3(spot[1], 0, 10), F, 6.0)
						sim.state = SkaterSim.S.AIR
						sim.grounded = false
						var d := F.rotated(Vector3.UP, deg_to_rad(ang))
						# so that at the edge's height it is `off` beside it, falling at `fall`
						var t0: float = 0.10
						var v0: float = -fall + 9.81 * t0
						var h: float = v0 * t0 - 0.5 * 9.81 * t0 * t0
						sim.vel = d * 6.0 + Vector3.UP * v0
						sim.pos = Vector3(spot[1] + off, spot[2], 0) - d * 6.0 * t0 - Vector3.UP * h + Vector3.UP * (phase * 0.004)
						sim.fwd = d
						sim.up = Vector3.UP
						sim.takeoff_kind = "roll"
						sim.takeoff_pos = sim.pos
						sim.air_t = 0.2
						sim.apex_y = sim.pos.y
						var r := {"lock": false, "what": ""}
						run(sim, 0.3, [[0.0, "lock", true]], 120, func(s):
							for e in s.events:
								if e.e == "lock":
									r.lock = true
									# (what the deck touches as it comes down: 0.205 m wide, the bar 0.05; and it lies at an angle: what is further along it
									# touches it from further away. Until Nov 27 only its side counted, from 0.1026 m and 0.1276 m whatever the angle:
									# with the nose over the edge nobody got on. He comes round by up to 2.8 degrees in that tick)
									var a := deg_to_rad(absf(ang))
									if e.dist > (0.1276 if spot[0] == "rail" else 0.1026) * cos(a) + (0.36 * sin(a) + 0.018 if a > 0.0 else 0.0):
										r.what = "from %.2f m" % e.dist
								elif r.what == "" and not r.lock and e.e in ["land", "bail", "bump"]:
									r.what = e.e
							s.events.clear())
						n += 1
						if not r.lock:
							bad += 1
							var key := "%s fall %.1f off %.2f ang %.0f phase %d (%s)" % [spot[0], fall, off, ang, phase, r.what]
							worst[key] = int(worst.get(key, 0)) + 1
						check(not (r.lock and r.what.begins_with("from")), "locked " + r.what)
	check(bad == 0, "%d of %d did not lock: %s" % [bad, n, str(worst)])


func test_a_grind_goes_through_nothing() -> void:
	# a wall of every height standing across the end of a ledge
	var X := 60.0
	for h: float in [0.12, 0.25, 0.45, 0.70, 1.0, 1.6]:
		X += 30.0
		var k := TestKit.new(holder)
		k.plane("concrete", X - 14, -60, X + 14, 60)
		k.box("granite", Vector3(X, 0, -12), Vector3(X + 1.2, 0.42, 12), true)
		k.box("brick", Vector3(X - 1.5, 0, -7.0), Vector3(X + 1.5, 0.42 + h, -6.0), false)
		var sim := await make_sim(k)
		for v: float in [3.0, 5.0, 7.5]:
			sim.reset(Vector3(X - 0.05, 0, 8), F, v)
			sim.push_rest = 9.0
			sim.pos = Vector3(X, 0.46, 6.0)
			sim.state = SkaterSim.S.AIR
			sim.vel = F * v + Vector3.DOWN * 0.5
			sim.air_t = 0.3
			sim.takeoff_kind = "roll"
			sim.takeoff_pos = sim.pos
			var r := {"lock": false, "through": false, "z": 99.0}
			run(sim, 6.0, [[0.0, "lock", true]], 120, func(s):
				for e in s.events:
					if e.e == "lock":
						r.lock = true
				if s.state == SkaterSim.S.GRIND:
					r.z = minf(r.z, s.pos.z)
					if s.pos.z < -6.15:
						r.through = true
				s.events.clear())
			check(r.lock, "no grind to test with (%.2f m, %.1f m/s)" % [h, v])
			check(not r.through, "ground on through a wall %.2f m above the ledge at %.1f m/s (z %.2f)" % [h, v, r.z])


func test_kinks_turn_the_board_they_do_not_move_it() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.rail("steel", PackedVector3Array([Vector3(0, 1.6, 10), Vector3(0, 1.6, 4), Vector3(0, 0.5, 2), Vector3(0, 0.5, -8)]), 0.025, false)
	var sim := await make_sim(k)
	for dir in [[0.0, 0.0], [1.0, 0.0], [-1.0, 0.0], [0.0, -1.0], [0.0, 1.0]]:
		sim.reset(Vector3(0.0, 0, 9.5), F, 6.0)
		sim.pos = Vector3(0.0, 1.68, 9.5)
		sim.state = SkaterSim.S.AIR
		sim.vel = F * 6.0 + Vector3.DOWN * 0.5
		sim.air_t = 0.3
		sim.takeoff_kind = "roll"
		sim.takeoff_pos = sim.pos
		var r := {"lock": false, "worst": 0.0, "prev": Vector3.ZERO, "n": 0, "turn": 0.0, "f": F}
		run(sim, 1.6, [[0.0, "lock", true], [0.0, "x", dir[0]], [0.0, "y", dir[1]]], 120, func(s):
			if s.state == SkaterSim.S.GRIND:
				if r.n > 2:
					var step: Vector3 = s.pos - r.prev
					var off: Vector3 = step - s.vel * (1.0 / 120.0)
					r.worst = maxf(r.worst, off.length())
					r.turn = maxf(r.turn, rad_to_deg((r.f as Vector3).angle_to(s.fwd)))
				r.n += 1
				r.prev = s.pos
				r.f = s.fwd
			s.events.clear())
		check(r.n > 60, "no long grind over the kinks (%d ticks)" % r.n)
		# 25 mm is the corner itself: 50 mm of travel in a tick, turned 29 degrees
		check(r.worst < 0.030, "stick %s: the board jumped %.1f mm at a kink" % [str(dir), r.worst * 1000.0])
		check(r.turn < 9.0, "stick %s: the board turned %.1f degrees in one tick" % [str(dir), r.turn])
