extends TestCase
## The third blind pairs (rounds/02/pairs_3/verdict.md): "grinds and slides are stood on: legs nearly straight, hips not over the edge, no jolt at the lock-in, only arms move". Sixteen tracked cuts of people
## on an edge (tools/anim/knees_on_edges.py): knees half of them under 119 degrees (the cuts' middles 76 to 153), trunk over by 28 (16 to 54), and after the lock the knees give: least of them 4 to 37 degrees
## under their middle.

const ST := preload("res://tests/stance.gd")
const F := Vector3(0, 0, -1)


func _knee(an: RiderAnimator, s: int) -> float:
	var a: Vector3 = (an.rig.g[RiderRig.LUL if s == 0 else RiderRig.RUL] as Transform3D).origin
	var b: Vector3 = (an.rig.g[RiderRig.LLL if s == 0 else RiderRig.RLL] as Transform3D).origin
	var c: Vector3 = (an.rig.g[RiderRig.LF if s == 0 else RiderRig.RF] as Transform3D).origin
	return rad_to_deg((a - b).angle_to(c - b))


func _ride(sim0: SkaterSim, goofy: bool, X: float, x: float, y: float, lie: float) -> Array:
	var sim := SkaterSim.new()
	sim.setup(sim0.wq, sim0.edges)
	sim.goofy = goofy
	sim.reset(Vector3(X, 0, 12), F, 7.5, 7)
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	sim.pos = Vector3(X - lie, 0.66, 10.5)
	sim.state = SkaterSim.S.AIR
	sim.air_t = 0.3
	sim.takeoff_kind = "pop"
	sim.takeoff_pos = Vector3(X - 0.5, 0.0, 12.0)
	sim.vel = F * 7.5 - Vector3.UP * 0.6
	var inp := SimInput.new()
	inp.lock = true
	inp.x = x
	inp.y = y
	var fr: Array = []
	for f in 130:
		if f == 9:
			inp.x = 0.0
			inp.y = 0.0
		for i in 2:
			if sim.state == SkaterSim.S.GRIND and sim.grind_t > 0.2:
				inp.x = clampf(-4.0 * sim.bal - 1.2 * sim.bal_v, -1.0, 1.0)
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
			sim.events.clear()
		an.update(1.0 / 60.0, 1.0)
		if sim.state != SkaterSim.S.GRIND:
			if fr.size() > 0:
				break
			continue
		var gx := an.global_transform
		var P := func(j: int) -> Vector3: return gx * (an.rig.g[j] as Transform3D).origin
		var an_: Vector3 = 0.5 * (P.call(RiderRig.LF) + P.call(RiderRig.RF))
		var sp: Vector3 = P.call(RiderRig.NECK) - P.call(RiderRig.HIPS)
		var sh: Vector3 = P.call(RiderRig.RUA) - P.call(RiderRig.LUA)
		fr.append({"type": sim.grind_type, "t": sim.grind_t, "knee": 0.5 * (_knee(an, 0) + _knee(an, 1)), "trunk": rad_to_deg(sp.angle_to(Vector3.UP)), "hip": ((P.call(RiderRig.HIPS) as Vector3) - an_).y, "turn": rad_to_deg(atan2(sh.x, sh.z))})
	an.queue_free()
	return fr


func test_he_works_on_an_edge_with_his_legs() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -120, 60, 40)
	k.rail("steel", PackedVector3Array([Vector3(0, 0.5, 11), Vector3(0, 0.5, -60)]), 0.025, false)
	k.box("granite", Vector3(20.0, 0, -60), Vector3(20.6, 0.5, 11), true)
	var sim := await make_sim(k)
	for q: Array in [["5050", 0.0, 0.0, 0.0], ["50", 0.0, 0.0, -1.0], ["nose", 0.0, 0.0, 1.0], ["crook", 0.0, -1.0, 1.0], ["feeble", 0.0, 1.0, -1.0], ["smith", 20.0, 1.0, -1.0],
			["board", 0.0, 1.0, 0.0], ["lip", 0.0, -1.0, 0.0], ["noseslide", 0.0, 1.0, 1.0], ["tailslide", 0.0, -1.0, -1.0]]:
		for goofy: bool in [false, true]:
			var fr := _ride(sim, goofy, q[1], q[2] * (-1.0 if goofy and false else 1.0), q[3], float(SkaterSim.LIES_BAR[q[0]] if q[1] == 0.0 else SkaterSim.LIES[q[0]]))
			var on: Array = fr
			var nm := "%s%s" % [on[0].type if on.size() > 0 else q[0], " goofy" if goofy else ""]
			check(on.size() > 60, "%s: only %d pictures of it" % [nm, on.size()])
			if on.size() < 60:
				continue
			var mid := on.slice(30)
			var med := func(a: Array, key: String) -> float:
				var v: Array = a.map(func(f): return float(f[key]))
				v.sort()
				return v[v.size() / 2]
			var kn: float = med.call(mid, "knee")
			var tr: float = med.call(mid, "trunk")
			info[nm] = "knees %.0f, trunk %.0f deg over" % [kn, tr]
			check(kn <= 122.0, "%s: he stands on it, knees %.0f (people 119)" % [nm, kn])
			check(tr >= 16.0 and tr <= 54.0, "%s: his trunk is %.0f degrees over (people 16 to 54, half of them under 28)" % [nm, tr])


## On to it with an ollie, as one gets there: metal on stone is felt. From the moment it locks the hips go down on the legs and come up again, and the trunk is moved by it.
func test_the_lock_is_felt() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -120, 60, 60)
	k.box("granite", Vector3(20.0, 0, -60), Vector3(20.6, 0.45, 16), true)
	k.rail("steel", PackedVector3Array([Vector3(30, 0.45, 16), Vector3(30, 0.45, -60)]), 0.025, false)
	var sim0 := await make_sim(k)
	for X: float in [20.0, 30.0]:
		for q: Array in [["5050", 0.0, 0.0], ["50", 0.0, -1.0], ["nose", 0.0, 1.0], ["board", 1.0, 0.0]]:
			for goofy: bool in [false, true]:
				var sim := SkaterSim.new()
				sim.setup(sim0.wq, sim0.edges)
				sim.goofy = goofy
				sim.reset(Vector3(X - 0.62, 0, 14.0), Vector3(sin(deg_to_rad(4.0)), 0, -cos(deg_to_rad(4.0))), 6.5, 7)
				var an := RiderAnimator.new()
				holder.add_child(an)
				an.setup(sim, Hero.build())
				an.teleport()
				var inp := SimInput.new()
				var script := [[0.3, "pop", true], [0.7, "pop", false], [0.80, "x", q[1]], [0.80, "y", q[2]], [0.85, "lock", true], [1.35, "x", 0.0], [1.35, "y", 0.0]]
				var j := 0
				var fr: Array = []
				var pre: Array = []
				for f in 150:
					while j < script.size() and float(script[j][0]) <= f / 60.0 + 1e-6:
						inp.set(script[j][1], script[j][2])
						j += 1
					for i in 2:
						sim.push_rest = 9.0
						sim.tick(inp, 1.0 / 120.0)
						an.record_tick()
						for e in sim.events:
							an.on_event(e)
						sim.events.clear()
					an.update(1.0 / 60.0, 1.0)
					if sim.state == SkaterSim.S.BAIL or fr.size() > 45:
						break
					var gx := an.global_transform
					var P := func(b: int) -> Vector3: return gx * (an.rig.g[b] as Transform3D).origin
					var an_: Vector3 = 0.5 * (P.call(RiderRig.LF) + P.call(RiderRig.RF))
					var sp: Vector3 = P.call(RiderRig.NECK) - P.call(RiderRig.HIPS)
					var d := {"t": sim.grind_t, "type": sim.grind_type, "knee": 0.5 * (_knee(an, 0) + _knee(an, 1)), "hip": ((P.call(RiderRig.HIPS) as Vector3) - an_).y, "trunk": rad_to_deg(sp.angle_to(Vector3.UP))}
					if sim.state == SkaterSim.S.GRIND:
						fr.append(d)
					elif fr.is_empty():
						pre.append(d)
				an.queue_free()
				var nm := "%s, %s%s" % ["ledge" if X < 25.0 else "rail", q[0], " goofy" if goofy else ""]
				check(fr.size() > 30, "%s: he does not get on (%d pictures)" % [nm, fr.size()])
				if fr.size() <= 30:
					continue
				var from: float = maxf(float(fr[0].hip), float(pre[pre.size() - 1].hip))
				var k0: float = maxf(float(fr[0].knee), float(pre[pre.size() - 1].knee))
				var low := 9.0
				var lowk := 999.0
				var t_low := 0.0
				for d: Dictionary in fr:
					if float(d.t) <= 0.24:
						lowk = minf(lowk, float(d.knee))
						if float(d.hip) < low:
							low = d.hip
							t_low = d.t
				var back := 0.0
				for d: Dictionary in fr:
					if float(d.t) > t_low and float(d.t) < t_low + 0.32:
						back = maxf(back, float(d.hip) - low)
				info[nm] = "%s: at the lock knees %.0f, hips %.2f m over the ankles; down by %.3f m (knees %.0f) after %.2f s, and up again by %.3f m" % [fr[fr.size() / 2].type, k0, from, from - low, lowk, t_low, back]
				check(from - low >= 0.045, "%s: no jolt as it locks, the hips go down %.3f m" % [nm, from - low])
				check(t_low >= 0.05, "%s: he is lowest %.2f s after it" % [nm, t_low])
				check(back >= 0.030, "%s: he stays down after the lock, up again %.3f m" % [nm, back])


## On two wheels: "arms wave before the face: balance from the hips and knees, arms low and wide, smaller". (People's hands are as high as they like there, half of a metre over their shoulders in the one cut and
## 0.13 m under them in another; Ryan, who played it, does not want arms in the air.) What t24 asks, that he works for it, stays.
func test_a_manual_is_held_with_low_arms() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -120, -260, 120, 60)
	var sim0 := await make_sim(k)
	for goofy: bool in [false, true]:
		for nose: bool in [false, true]:
			var sim := SkaterSim.new()
			sim.setup(sim0.wq, sim0.edges)
			sim.goofy = goofy
			sim.reset(Vector3(0, 0, 40), F, 7.0, 7)
			var an := RiderAnimator.new()
			holder.add_child(an)
			an.setup(sim, Hero.build())
			an.teleport()
			var inp := SimInput.new()
			var past: Array = []
			var n := 0
			var face := 0
			var high: Array = []
			var hips: Array = []
			var apart: Array = []
			var run := 0
			var run_most := 0
			for f in 240:
				var t := f / 60.0
				if f == 30:
					inp.y = 1.0 if nose else 0.0
				if f == 31:
					inp.lock = true
				if f == 36:
					inp.y = 0.0
				if sim.manual != 0 and sim.manual_t > 0.12:
					past.append(sim.bal + 0.30 * sim.bal_v)
					var q: float = past[maxi(0, past.size() - 7)]
					inp.y = (0.0 if absf(q) < 0.10 else signf(q)) * float(sim.manual)
				for i in 2:
					sim.tick(inp, 1.0 / 120.0)
					an.record_tick()
					for e in sim.events:
						an.on_event(e)
					sim.events.clear()
				an.update(1.0 / 60.0, 1.0)
				if sim.manual == 0 or sim.manual_t < 0.35:
					continue
				var gx := an.global_transform
				var P := func(j: int) -> Vector3: return gx * (an.rig.g[j] as Transform3D).origin
				var sh: Vector3 = 0.5 * (P.call(RiderRig.LUA) + P.call(RiderRig.RUA))
				var fw: Vector3 = (gx.basis * (an.rig.g[RiderRig.HEAD] as Transform3D).basis * (an.rig.rest_g[RiderRig.HEAD] as Transform3D).basis.inverse()) * Vector3.BACK
				fw.y = 0.0
				fw = fw.normalized()
				var hd: Vector3 = P.call(RiderRig.HEAD)
				var before := false
				var top := -9.0
				for s in 2:
					var w: Vector3 = P.call(RiderRig.LH if s == 0 else RiderRig.RH)
					top = maxf(top, w.y - sh.y)
					var r := w - hd
					var ahead := r.dot(fw)
					var side := Vector2((r - fw * ahead).x, (r - fw * ahead).z).length()
					before = before or ahead > 0.1 and side < 0.22 and w.y > sh.y - 0.12
				n += 1
				face += int(before)
				high.append(top)
				run = run + 1 if top > -0.06 else 0
				run_most = maxi(run_most, run)
				apart.append(((P.call(RiderRig.LH) as Vector3) - (P.call(RiderRig.RH) as Vector3)).length())
				var an_: Vector3 = 0.5 * (P.call(RiderRig.LF) + P.call(RiderRig.RF))
				hips.append(((P.call(RiderRig.HIPS) as Vector3) - an_).y)
			an.queue_free()
			var nm := ("nose manual" if nose else "manual") + (" goofy" if goofy else "")
			check(n > 100, "%s: only %d pictures" % [nm, n])
			if n < 60:
				continue
			high.sort()
			apart.sort()
			hips.sort()
			info[nm] = "%d pictures: a hand before his face in %.1f %%; the higher hand half the time under %+.2f m from the shoulders, nine tenths under %+.2f, over -0.06 for %.2f s at once; hands %.2f m apart; hips %.2f to %.2f m over the ankles" % [n, 100.0 * face / n, high[n / 2], high[n * 9 / 10], run_most / 60.0, apart[n / 2], hips[n / 10], hips[n * 9 / 10]]
			check(face <= n * 0.02, "%s: a hand before his face in %.0f %% of the pictures" % [nm, 100.0 * face / n])
			check(float(high[n * 9 / 10]) <= -0.06 and run_most <= 9, "%s: a hand at the height of his shoulders, nine tenths under %+.2f m, %.2f s at once" % [nm, high[n * 9 / 10], run_most / 60.0])
			check(float(apart[n / 2]) >= 0.75, "%s: his arms are not out, the hands %.2f m apart" % [nm, apart[n / 2]])
