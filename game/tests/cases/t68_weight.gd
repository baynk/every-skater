extends TestCase
## The weight of him: walls, pushes, what he does before he meets a wall, landings, powerslides. (See t67_plain.gd: the critic of round 2's "fixed when".)

const ST := preload("res://tests/stance.gd")
const PU := preload("res://tests/push.gd")
const F := Vector3(0, 0, -1)


func _floor() -> TestKit:
	var k := TestKit.new(holder)
	k.plane("concrete", -200, -500, 200, 80)
	return k


## On a wall of more than 45 degrees the knees are bent by sixty degrees and the head is over the front foot or ahead of it, up and down and along
## (the critic: "he leans away with straight knees and arched back, chin up"); and what he is lower in the foot of it than on it can be seen.
func test_on_walls() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 100, 60)
	for i in 2:
		k.quarter("smooth", Vector3(40.0 * i, 0, -8), F, 30.0, [2.4, 3.2][i], [80.0, 76.0][i], 4.0, 0.0)
	var sim := await make_sim(k)
	for goofy: bool in [false, true]:
		for i in 2:
			for q: Array in [[0.0, 5.4], [0.0, 6.4], [35.0, 6.2], [-35.0, 6.2], [58.0, 6.6]]:
				var dir := F.rotated(Vector3.UP, deg_to_rad(q[0]))
				var at := Vector3(40.0 * i, 0, -8) - dir * 5.0
				var on: Array = []
				var low: Array = []
				var rec := func(s: SkaterSim, _inp, _t):
					s.push_rest = 9.0
				sim.goofy = goofy
				var fr := _walls(sim, goofy, at, dir, q[1], rec)
				for f in fr:
					if f.state != SkaterSim.S.RIDE or f.speed < 1.2:
						continue
					if f.th > 45.0:
						on.append(f)
					elif f.th > 4.0 and f.th < 36.0:
						low.append(f)
				var who := "wall %d, %+.0f deg, %.1f m/s, %s" % [i, q[0], q[1], "goofy" if goofy else "regular"]
				if on.size() < 8:
					info[who] = "%d pictures on it" % on.size()
					continue
				var kn: Array = on.map(func(f): return (f.knee_l + f.knee_r) * 0.5)
				kn.sort()
				# up and along; down (people as they drop in: the head 0.7, 0.5, 0.0 m behind the front foot, for the board points down under them)
				var hd: Array = on.filter(func(f): return f.vy > -0.3).map(func(f): return f.head_f - f.front_f)
				hd.sort()
				var dn: Array = on.filter(func(f): return f.vy <= -0.3).map(func(f): return f.head_f - f.front_f)
				dn.sort()
				var hi: Array = on.map(func(f): return f.hip)
				hi.sort()
				var lo: Array = low.map(func(f): return f.hip)
				lo.sort()
				var arch: Array = on.map(func(f): return f.arch)
				arch.sort()
				info[who] = "knees 10, 50, 90 of 100: %.0f %.0f %.0f; head ahead of the front foot %.2f %.2f m (10, 50 of 100), on the way down %.2f; hips on it %.2f, in the foot of it %.2f at the lowest; hip angle at most %.0f (%d pictures)" % [kn[kn.size() / 10], kn[kn.size() / 2], kn[int(kn.size() * 0.9)], hd[hd.size() / 10] if not hd.is_empty() else 0.0, hd[hd.size() / 2] if not hd.is_empty() else 0.0, dn[dn.size() / 2] if not dn.is_empty() else 0.0, hi[int(hi.size() * 0.9)], lo[0] if not lo.is_empty() else -1.0, arch[int(arch.size() * 0.9)], on.size()]
				check(kn[kn.size() / 2] <= 115.0 and kn[int(kn.size() * 0.80)] <= 122.0, "%s: knees %.0f in the middle, %.0f at the 80th of 100" % [who, kn[kn.size() / 2], kn[int(kn.size() * 0.80)]])
				if hd.size() > 4:
					check(hd[int(hd.size() * 0.2)] >= -0.06, "%s: the head is %.2f m behind the front foot (a fifth of the time or more)" % [who, -hd[int(hd.size() * 0.2)]])
				if dn.size() > 4:
					check(dn[dn.size() / 2] >= -0.64, "%s: on the way down the head is %.2f m behind the front foot" % [who, -dn[dn.size() / 2]])
				check(arch[int(arch.size() * 0.9)] <= 160.0, "%s: arched: %.0f degrees between trunk and thighs" % [who, arch[int(arch.size() * 0.9)]])
				if not lo.is_empty() and absf(q[0]) < 40.0:
					check(hi[int(hi.size() * 0.9)] - lo[0] >= 0.10, "%s: hips %.2f in the foot of it, %.2f on it" % [who, lo[0], hi[int(hi.size() * 0.9)]])


func _walls(sim: SkaterSim, goofy: bool, at: Vector3, dir: Vector3, speed: float, each: Callable) -> Array:
	sim.goofy = goofy
	sim.reset(at, dir, speed, 7)
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.rig.dress = null
	an.teleport()
	var inp := SimInput.new()
	var out: Array = []
	for f in 170:
		each.call(sim, inp, f / 60.0)
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
			sim.events.clear()
		an.update(1.0 / 60.0, 1.0)
		if sim.state == SkaterSim.S.BAIL:
			break
		var d := ST.take(an, sim, f / 60.0)
		var P: Dictionary = d.joints
		d.state = sim.state
		d.vy = sim.vel.y
		d.th = rad_to_deg(acos(clampf(sim.up.y, -1.0, 1.0)))
		var T := Transform3D(Basis(sim.fwd.cross(sim.up), sim.up, -sim.fwd), sim.pos).affine_inverse() * an.global_transform
		d.head_f = -(T * (P.head as Vector3)).z
		var front: String = "ank_l" if sim.left_foot_front() else "ank_r"
		d.front_f = -(T * (P[front] as Vector3)).z
		var pel: Vector3 = (P.hip_l + P.hip_r) * 0.5
		d.arch = rad_to_deg((P.neck - pel).normalized().angle_to(((P.knee_l + P.knee_r) * 0.5 - pel).normalized()))
		out.append(d)
	holder.remove_child(an)
	an.free()
	return out


## Not one push, always the same: short ones, long ones, two in a row; the leg that stands bends; the foot that pushes is always the back one.
func test_pushes_are_not_one_push() -> void:
	var sim := await make_sim(_floor())
	for goofy: bool in [false, true]:
		sim.goofy = goofy
		var who := "goofy" if goofy else "regular"
		var parts: Array = []
		var twice := 0
		for run: Array in [[0.0, 7.0, true], [2.0, 9.0, true], [3.0, 9.0, false], [1.0, 7.0, false]]:
			sim.reset(Vector3(0, 0, 60), F, run[0], 7)
			var an := RiderAnimator.new()
			holder.add_child(an)
			an.setup(sim, Hero.build())
			an.rig.dress = null
			an.pushes = int(float(run[0]) * 3.0)
			an.teleport()
			var inp := SimInput.new()
			var L: Array = []
			for f in int(float(run[1]) * 60.0):
				inp.push = run[2]
				for i in 2:
					if sim.vel.length() > 5.2:
						sim.vel = sim.vel.normalized() * 2.6
					sim.tick(inp, 1.0 / 120.0)
					an.record_tick()
					for e in sim.events:
						an.on_event(e)
					sim.events.clear()
				an.update(1.0 / 60.0, 1.0)
				L.append(PU.take(an, sim, f / 60.0))
				# (the front foot is never the one that pushes)
				check(absf((L[-1].sole_bs as Vector3).x) < 0.14 and (L[-1].sole_bs as Vector3).y < 0.06 or L[-1].push_t < 0.0, "%s: the front foot is off the board in a push (%.1f s)" % [who, f / 60.0])
			twice += PU.doubles(L).size()
			for ev: Array in PU.find(L):
				parts.append(PU.parts(L, ev))
			holder.remove_child(an)
			an.free()
		check(parts.size() >= 8, "%s: only %d pushes" % [who, parts.size()])
		var r := {}
		for key: String in ["high_heel", "hip_min", "trunk_off", "knee_s_min"]:
			var v: Array = parts.map(func(q): return float(q[key]))
			v.sort()
			r[key] = [snappedf(v[0], 0.01), snappedf(v[v.size() / 2], 0.01), snappedf(v[-1], 0.01)]
		# one after the other: how different
		var alike := 0
		for i in range(1, parts.size()):
			var a: Dictionary = parts[i - 1]
			var b: Dictionary = parts[i]
			if absf(a.high_heel - b.high_heel) < 0.02 and absf(a.hip_min - b.hip_min) < 0.015 and absf(a.trunk_off - b.trunk_off) < 4.0:
				alike += 1
		info[who] = "%d pushes, %d times two in a row; the heel goes %s m high, hips down to %s, the trunk over %s deg, the standing knee %s; %d of %d like the one before" % [parts.size(), twice, r.high_heel, r.hip_min, r.trunk_off, r.knee_s_min, alike, parts.size() - 1]
		check(float(r.high_heel[2]) - float(r.high_heel[0]) >= 0.08, "%s: the heel goes %.2f to %.2f m high" % [who, r.high_heel[0], r.high_heel[2]])
		check(float(r.high_heel[0]) <= 0.43, "%s: every push throws the foot up behind him (%.2f m at the least)" % [who, r.high_heel[0]])
		check(float(r.hip_min[2]) - float(r.hip_min[0]) >= 0.04, "%s: hips go down to %.2f to %.2f" % [who, r.hip_min[0], r.hip_min[2]])
		check(float(r.knee_s_min[2]) <= 118.0, "%s: a standing knee bends to %.0f only" % [who, r.knee_s_min[2]])
		check(twice >= 1, "%s: never two in a row" % who)
		check(alike <= (parts.size() - 1) / 3, "%s: %d of %d pushes are like the one before" % [who, alike, parts.size() - 1])


## Down from two metres is not down from a kerb: how low, the hand, and what he has to do to stay up.
func test_landings_tell_the_drop() -> void:
	var low := {}
	var hand := {}
	var sway := {}
	for drop: float in [0.15, 0.6, 1.2, 2.1, 2.8]:
		var k := TestKit.new(holder)
		k.plane("concrete", -60, -120, 60, 60)
		k.box("granite", Vector3(-6, 0, 0), Vector3(6, drop, 20), false)
		var sim := await make_sim(k)
		sim.goofy = false
		sim.reset(Vector3(0, drop + 0.01, 5), F, 6.0, 7)
		var an := RiderAnimator.new()
		holder.add_child(an)
		an.setup(sim, Hero.build())
		an.rig.dress = null
		an.teleport()
		var inp := SimInput.new()
		var landed := -1
		var lo := 9.0
		var hd := 9.0
		var tr: Array = []
		for f in 170:
			sim.push_rest = 9.0
			for i in 2:
				sim.tick(inp, 1.0 / 120.0)
				an.record_tick()
				for e in sim.events:
					an.on_event(e)
					if e.e == "land":
						landed = f
				sim.events.clear()
			an.update(1.0 / 60.0, 1.0)
			if landed >= 0 and f <= landed + 42:
				var d := ST.take(an, sim, f / 60.0)
				lo = minf(lo, d.hip)
				var P: Dictionary = d.joints
				hd = minf(hd, minf((P.wri_l as Vector3).y, (P.wri_r as Vector3).y))
				tr.append(d.tr)
		holder.remove_child(an)
		an.free()
		check(landed > 0, "%.2f m: no landing" % drop)
		low[drop] = lo
		hand[drop] = hd
		var w := 0.0
		for v: Vector3 in tr:
			w = maxf(w, rad_to_deg(v.angle_to(tr[-1])))
		sway[drop] = w
		for c in holder.get_children():
			if c is StaticBody3D:
				c.queue_free()
		await get_tree_frame()
	info["hips at the lowest (of standing)"] = low
	info["the lower hand over the deck's ground (m)"] = hand
	info["the trunk goes (deg)"] = sway
	check(low[0.15] >= 0.70, "off a kerb he goes down to %.2f" % low[0.15])
	check(low[0.15] - low[1.2] >= 0.08 and low[1.2] - low[2.1] >= 0.03, "hips: %s" % low)
	check(hand[2.1] <= hand[0.6] - 0.15, "hands: %s" % hand)


func get_tree_frame() -> void:
	await holder.get_tree().physics_frame


## A powerslide: he leans back against it, hips behind the board as it goes, the trunk over the knees.
func test_a_powerslide_leans_against_it() -> void:
	var sim := await make_sim(_floor())
	for goofy: bool in [false, true]:
		for key: String in ["left", "right"]:
			for v: float in [5.0, 7.5]:
				var who := "%s, %s, %.1f m/s" % ["goofy" if goofy else "regular", key, v]
				sim.goofy = goofy
				sim.reset(Vector3(0, 0, 40), F, v, 7)
				var an := RiderAnimator.new()
				holder.add_child(an)
				an.setup(sim, Hero.build())
				an.rig.dress = null
				an.teleport()
				var inp := SimInput.new()
				var lean: Array = []
				for f in 70:
					sim.push_rest = 9.0
					inp.set(key, f > 20)
					for i in 2:
						sim.tick(inp, 1.0 / 120.0)
						an.record_tick()
						for e in sim.events:
							an.on_event(e)
						sim.events.clear()
					an.update(1.0 / 60.0, 1.0)
					if f > 34 and absf(sim.slide_yaw) > 55.0 and sim.vel.length() > 2.5:
						var P: Dictionary = ST.take(an, sim, 0.0).joints
						var w: Vector3 = an.global_transform.basis * (((P.hip_l + P.hip_r) - (P.ank_l + P.ank_r)) * 0.5)
						lean.append(rad_to_deg(atan2(-w.dot(sim.vel.normalized()), w.y)))
				holder.remove_child(an)
				an.free()
				check(lean.size() >= 6, who + ": no slide (%d pictures)" % lean.size())
				if lean.size() < 6:
					continue
				lean.sort()
				info[who] = "hips lean back against it %.0f %.0f %.0f deg (10, 50, 90 of 100; %d pictures)" % [lean[lean.size() / 10], lean[lean.size() / 2], lean[int(lean.size() * 0.9)], lean.size()]
				check(lean[lean.size() / 2] >= 9.0, "%s: he leans %.0f degrees against the slide" % [who, lean[lean.size() / 2]])


## A manual is sat in (three judges: "standing straight with one arm waving"): people's knees 116 and 119 in the middle (99 to 140), hips 0.82 of
## standing (0.77 to 0.89), both hands 0.15 to 0.58 m over them (rounds/02/body/manuals.py).
func test_a_manual_is_sat_in() -> void:
	var sim := await make_sim(_floor())
	for goofy: bool in [false, true]:
		var who := "goofy" if goofy else "regular"
		sim.goofy = goofy
		sim.reset(Vector3(0, 0, 40), F, 7.0, 7)
		var an := RiderAnimator.new()
		holder.add_child(an)
		an.setup(sim, Hero.build())
		an.rig.dress = null
		an.teleport()
		var inp := SimInput.new()
		var fr: Array = []
		var past: Array = []
		for f in 200:
			inp.lock = f > 30
			# (a tenth of a second late, all or nothing)
			past.append(sim.bal + 0.30 * sim.bal_v)
			var q: float = past[maxi(0, past.size() - 7)]
			inp.y = (0.0 if absf(q) < 0.10 else signf(q)) * float(sim.manual) if sim.manual != 0 and sim.manual_t > 0.12 else 0.0
			for i in 2:
				sim.tick(inp, 1.0 / 120.0)
				an.record_tick()
				for e in sim.events:
					an.on_event(e)
				sim.events.clear()
			an.update(1.0 / 60.0, 1.0)
			if sim.manual != 0 and sim.manual_t > 0.5:
				fr.append(ST.take(an, sim, f / 60.0))
		holder.remove_child(an)
		an.free()
		check(fr.size() > 60, "%s: a manual of %d pictures" % [who, fr.size()])
		if fr.size() < 30:
			continue
		var kn: Array = fr.map(func(f): return (f.knee_l + f.knee_r) * 0.5)
		kn.sort()
		var hp: Array = fr.map(func(f): return f.hip)
		hp.sort()
		var hd: Array = fr.map(func(f): return maxf(f.rise_l, f.rise_r))
		hd.sort()
		info[who] = "knees %.0f %.0f %.0f, hips %.2f %.2f %.2f (10, 50, 90 of 100), the higher hand against its shoulder %.0f %.0f deg (50, 90)" % [kn[kn.size() / 10], kn[kn.size() / 2], kn[int(kn.size() * 0.9)], hp[hp.size() / 10], hp[hp.size() / 2], hp[int(hp.size() * 0.9)], hd[hd.size() / 2], hd[int(hd.size() * 0.9)]]
		check(kn[kn.size() / 2] <= 128.0, "%s: the knees %.0f in the middle" % [who, kn[kn.size() / 2]])
		check(hp[hp.size() / 2] <= 0.87, "%s: hips %.2f of standing" % [who, hp[hp.size() / 2]])
		check(hd[int(hd.size() * 0.9)] <= 12.0, "%s: an arm %.0f degrees over the level" % [who, hd[int(hd.size() * 0.9)]])


## Shins do not lie down in a turn (people in carves 30 degrees off the upright in the middle, 47 and 51 in nine of ten and 97 of 100 pictures).
func test_shins_do_not_lie_down_in_a_turn() -> void:
	var sim := await make_sim(_floor())
	for goofy: bool in [false, true]:
		for x: float in [-1.0, 1.0]:
			for v: float in [5.0, 7.5]:
				sim.goofy = goofy
				sim.reset(Vector3(0, 0, 40), F, v, 7)
				var an := RiderAnimator.new()
				holder.add_child(an)
				an.setup(sim, Hero.build())
				an.rig.dress = null
				an.teleport()
				var inp := SimInput.new()
				var a: Array = []
				var leg: Array = []
				for f in 130:
					inp.x = x if f > 30 else 0.0
					sim.push_rest = 9.0
					for i in 2:
						sim.tick(inp, 1.0 / 120.0)
						an.record_tick()
						for e in sim.events:
							an.on_event(e)
						sim.events.clear()
					an.update(1.0 / 60.0, 1.0)
					if f > 60:
						var P: Dictionary = ST.take(an, sim, 0.0).joints
						for s: String in ["l", "r"]:
							a.append(rad_to_deg((an.global_transform.basis * ((P["knee_" + s] as Vector3) - P["ank_" + s])).normalized().angle_to(Vector3.UP)))
						leg.append(rad_to_deg((an.global_transform.basis * ((P.hip_l + P.hip_r) - (P.ank_l + P.ank_r))).normalized().angle_to(Vector3.UP)))
				holder.remove_child(an)
				an.free()
				a.sort()
				leg.sort()
				var who := "%s, %s, %.1f m/s" % ["goofy" if goofy else "regular", "right" if x > 0.0 else "left", v]
				info[who] = "shins %.0f %.0f %.0f deg off the upright (50, 90, 97 of 100), the legs %.0f" % [a[a.size() / 2], a[int(a.size() * 0.9)], a[int(a.size() * 0.97)], leg[leg.size() / 2]]
				check(a[int(a.size() * 0.9)] <= 54.0, "%s: shins %.0f degrees off the upright" % [who, a[int(a.size() * 0.9)]])
