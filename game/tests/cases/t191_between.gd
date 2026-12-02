extends TestCase
## What comes between the big airs, after the three judges of round 5's pairs (rounds/05/briefs/judges_on_our_movement_2.md): "drops in as a step off the edge with legs straight", "hovers above the floor with
## hanging legs", "the half turn swings round a pole", "jerks". Asked: an edge he rolls off he goes down to with his knees, they are bent all the way and go out for the ground at the last; off a lip with a pop the
## board goes another way at once and hips, chest and head do not (the motion audit's limits, which a pop at a lip was never measured by); in half a turn of a hop the arms are thrown and his line leans.

const A := preload("res://tests/air_audit.gd")


func _ang(a: Vector3, b: Vector3) -> float:
	return rad_to_deg(a.angle_to(b))


func _joints(an: RiderAnimator) -> Dictionary:
	var gx := an.global_transform
	var P := {}
	for j: int in [RiderRig.HIPS, RiderRig.UCHEST, RiderRig.NECK, RiderRig.HEAD, RiderRig.LUL, RiderRig.LLL, RiderRig.LF, RiderRig.RUL, RiderRig.RLL, RiderRig.RF, RiderRig.LH, RiderRig.RH, RiderRig.LUA, RiderRig.RUA]:
		P[j] = gx * (an.rig.g[j] as Transform3D).origin
	P["knee"] = 0.5 * (_ang(P[RiderRig.LUL] - P[RiderRig.LLL], P[RiderRig.LF] - P[RiderRig.LLL]) + _ang(P[RiderRig.RUL] - P[RiderRig.RLL], P[RiderRig.RF] - P[RiderRig.RLL]))
	return P


func _who(sim: SkaterSim) -> RiderAnimator:
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	return an


func test_off_an_edge_he_goes_down_with_his_knees() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	k.box("concrete", Vector3(-60, 0, 0), Vector3(-48, 1.5, 20), false)
	var sim0 := await make_sim(k)
	for v: float in [3.5, 6.0]:
		for goofy: bool in [false, true]:
			var sim := SkaterSim.new()
			sim.setup(sim0.wq, sim0.edges)
			sim.goofy = goofy
			sim.reset(Vector3(-54, 1.5, 6), Vector3(0, 0, -1), v, 7)
			var an := _who(sim)
			var inp := SimInput.new()
			var left := -1
			var worst := {"hips": 0.0, "head": 0.0}
			var at := {}
			var hist: Array = []
			var edge := 999.0
			var landed := -1
			for f in 150:
				for i in 2:
					sim.push_rest = 99.0
					sim.tick(inp, 1.0 / 120.0)
					an.record_tick()
					for e in sim.events:
						an.on_event(e)
					sim.events.clear()
				an.update(1.0 / 60.0, 1.0)
				var P := _joints(an)
				hist.append(P)
				var air: bool = sim.state == SkaterSim.S.AIR
				if air and left < 0:
					left = f
				if left < 0:
					edge = P.knee
				if left >= 0:
					at[f - left] = P.knee
					if hist.size() > 3 and f - left <= 40:
						for c: Array in [["hips", RiderRig.HIPS], ["head", RiderRig.HEAD]]:
							var n := hist.size()
							worst[c[0]] = maxf(worst[c[0]], (hist[n - 1][c[1]] - 2.0 * hist[n - 2][c[1]] + hist[n - 3][c[1]]).length())
					if not air and landed < 0:
						landed = f - left
				if landed >= 0 and f > left + landed + 12:
					break
			an.queue_free()
			var nm := "%.1f m/s%s" % [v, " goofy" if goofy else ""]
			info[nm] = "knees %.0f at the edge, %.0f, %.0f and %.0f at 0.05, 0.10 and 0.20 s, wheels at %.2f s; hips %.0f mm, head %.0f mm" % [edge, at.get(3, 0.0), at.get(6, 0.0), at.get(12, 0.0), landed / 60.0, worst.hips * 1000.0, worst.head * 1000.0]
			check(landed > 10, "%s: he does not come off it" % nm)
			check(edge <= 108.0, "%s: straight legs at the edge (%.0f)" % [nm, edge])
			check(at.get(6, 180.0) <= 96.0, "%s: knees %.0f a tenth of a second after it" % [nm, at.get(6, 180.0)])
			check(at.get(12, 180.0) <= 90.0, "%s: knees %.0f two tenths after it" % [nm, at.get(12, 180.0)])
			check(worst.hips <= 0.030, "%s: the hips jump %.0f mm" % [nm, worst.hips * 1000.0])


## Off a lip with a pop.
func test_a_pop_at_a_lip_does_not_jerk_him() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	A.pipe_kit(k)
	var sim0 := await make_sim(k)
	for v: float in [8.0, 9.2, 10.0]:
		for goofy: bool in [false, true]:
			var sim := SkaterSim.new()
			sim.setup(sim0.wq, sim0.edges)
			sim.goofy = goofy
			sim.reset(A.PIPE + Vector3(0, 0, 2.5), Vector3(0, 0, -1), v, 7)
			var an := _who(sim)
			var who := A.Piper.new()
			var inp := SimInput.new()
			var hist: Array = []
			var worst := {"hips": 0.0, "chest": 0.0, "head": 0.0}
			var lip := -1
			var kind := ""
			for f in 260:
				for i in 2:
					sim.push_rest = 99.0
					who.tick(sim, inp)
					# (the pop: held up the wall and let go a little before its end)
					var up_wall: bool = sim.state == SkaterSim.S.RIDE and sim.up.y < 0.75 and sim.vel.y > 2.0
					inp.pop = up_wall and sim.up.y > 0.18
					sim.tick(inp, 1.0 / 120.0)
					an.record_tick()
					for e in sim.events:
						an.on_event(e)
					sim.events.clear()
				an.update(1.0 / 60.0, 1.0)
				var P := _joints(an)
				hist.append(P)
				if sim.state == SkaterSim.S.AIR and sim.vert_air and lip < 0:
					lip = f
					kind = sim.takeoff_kind
				if lip >= 0 and f > lip + 8:
					break
				if lip >= 0 and hist.size() > 3:
					var n := hist.size()
					for c: Array in [["hips", RiderRig.HIPS], ["chest", RiderRig.UCHEST], ["head", RiderRig.HEAD]]:
						worst[c[0]] = maxf(worst[c[0]], (hist[n - 1][c[1]] - 2.0 * hist[n - 2][c[1]] + hist[n - 3][c[1]]).length())
			an.queue_free()
			var nm := "%.1f m/s%s" % [v, " goofy" if goofy else ""]
			info[nm] = "%s: hips %.0f, chest %.0f, head %.0f mm" % [kind, worst.hips * 1000.0, worst.chest * 1000.0, worst.head * 1000.0]
			check(lip > 0, "%s: no air" % nm)
			if kind in ["pop", "hop"]:
				check(worst.hips <= 0.030, "%s: the hips jump %.0f mm off the lip" % [nm, worst.hips * 1000.0])
				check(worst.chest <= 0.034, "%s: the chest jumps %.0f mm off the lip" % [nm, worst.chest * 1000.0])
				check(worst.head <= 0.040, "%s: the head jumps %.0f mm off the lip" % [nm, worst.head * 1000.0])
