extends TestCase
## Round 5's pairs (rounds/05/briefs/judges_on_our_movement_2.md), his riding.
## r10: "stands straight 1.3 to 2.4 doing nothing": a foot that had swung through for a second push that did not come (the simulation will not push at a wall) hung beside the board for a second, and
## nothing of him moved meanwhile. r04, r06, r09: "the carve is a straight plank tilted over, knees hardly bent": three judges of three.

const PU := preload("res://tests/push.gd")
const ST := preload("res://tests/stance.gd")
const F := Vector3(0, 0, -1)


func _floor() -> TestKit:
	var k := TestKit.new(holder)
	k.plane("concrete", -200, -300, 200, 160)
	return k


## The foot that pushed is on the board again when there is no second push to wait for, as soon as it is after a push that is the only one (people 0.36 to 0.57 s from the ground, PEOPLE.air_s of t44;
## and 0.10 s in which it could still come).
func test_no_foot_hangs_beside_the_board() -> void:
	var sim := await make_sim(_floor())
	var worst := 0.0
	var waits := 0
	for goofy: bool in [false, true]:
		sim.goofy = goofy
		sim.reset(Vector3(0, 0, 40), F, 3.0, 7)
		var an := RiderAnimator.new()
		holder.add_child(an)
		an.setup(sim, Hero.build())
		an.rig.dress = null
		an.teleport()
		var inp := SimInput.new()
		var off := 0.0
		var since := 9.0
		for f in 60 * 40:
			# a push, and then for a second and a half nothing that lets him push again
			if sim.push_t < 0.0:
				since += 1.0 / 60.0
				if since > 1.0 / 60.0 and since < 1.5:
					sim.push_rest = 0.12 if sim.push_rest <= 0.02 or sim.push_rest > 0.12 else sim.push_rest
				elif since >= 1.5:
					sim.push_rest = 0.0
					sim.vel = sim.vel.normalized() * 2.0
			else:
				since = 0.0
			inp.push = true
			for i in 2:
				sim.tick(inp, 1.0 / 120.0)
				an.record_tick()
				for e in sim.events:
					an.on_event(e)
				sim.events.clear()
			an.update(1.0 / 60.0, 1.0)
			waits += 1 if an.push_again and sim.push_t < 0.0 else 0
			var at: Vector3 = PU.take(an, sim, 0.0).sole_bp
			off = off + 1.0 / 60.0 if sim.push_t < 0.0 and (at.y > 0.05 or absf(at.x) > 0.14) else 0.0
			worst = maxf(worst, off)
		holder.remove_child(an)
		an.free()
	info["off the board after a push at the most (s)"] = snappedf(worst, 0.01)
	info["pictures he waits for a second one"] = waits
	check(waits > 0, "no second push is waited for")
	check(worst <= 0.45, "his foot is off the board for %.2f s after a push" % worst)


## In a turn at speed his knees are bent on both sides, and the trunk is nearer upright than the legs (t70_life has how much nearer at the most).
func test_a_fast_turn_is_no_plank() -> void:
	var sim := await make_sim(_floor())
	for goofy: bool in [false, true]:
		for x: float in [-0.9, 0.9]:
			for v: float in [6.0, 8.0]:
				sim.goofy = goofy
				sim.reset(Vector3(0, 0, 40), F, v, 7)
				var an := RiderAnimator.new()
				holder.add_child(an)
				an.setup(sim, Hero.build())
				an.rig.dress = null
				an.teleport()
				var inp := SimInput.new()
				var kn: Array = []
				var ds: Array = []
				for f in 150:
					inp.x = x if f > 24 else 0.0
					sim.push_rest = 9.0
					if sim.state == SkaterSim.S.RIDE and sim.vel.length() > 0.1:
						sim.vel = sim.vel.normalized() * v
					for i in 2:
						sim.tick(inp, 1.0 / 120.0)
						an.record_tick()
						for e in sim.events:
							an.on_event(e)
						sim.events.clear()
					an.update(1.0 / 60.0, 1.0)
					if f > 60:
						var m := ST.take(an, sim, 0.0)
						kn.append(maxf(m.knee_l, m.knee_r))
						var J: Dictionary = m.joints
						var leg: Vector3 = ((J.hip_l as Vector3) + J.hip_r) - ((J.ank_l as Vector3) + J.ank_r)
						var side := sim.fwd.cross(Vector3.UP).normalized()
						var b: Basis = an.global_transform.basis
						var la := rad_to_deg(atan2((b * leg).dot(side), (b * leg).y))
						var ta := rad_to_deg(atan2((b * (m.tr as Vector3)).dot(side), (b * (m.tr as Vector3)).y))
						ds.append((la - ta) * signf(la))
				holder.remove_child(an)
				an.free()
				kn.sort()
				ds.sort()
				var who := "%s, %s, %.0f m/s" % ["goofy" if goofy else "regular", "right" if x > 0.0 else "left", v]
				info[who] = "the straighter knee %.0f %.0f %.0f (10, 50, 90 of 100), the trunk %.0f degrees less over than the legs (50)" % [kn[kn.size() / 10], kn[kn.size() / 2], kn[kn.size() * 9 / 10], ds[ds.size() / 2]]
				check(kn[kn.size() / 2] <= 130.0, "%s: the straighter knee is at %.0f degrees in the middle" % [who, kn[kn.size() / 2]])
				check(kn[kn.size() * 9 / 10] <= 141.0, "%s: ... and at %.0f in one picture of ten" % [who, kn[kn.size() * 9 / 10]])
				check(ds[ds.size() / 2] >= 2.0, "%s: the trunk is only %.0f degrees less over than the legs" % [who, ds[ds.size() / 2]])


## Round 6's last critic: "standing straight as a post between tricks", "standing on the ledge like a figure on a stand". Over four metres a second, rolling on, and once he is up from a landing: not one stretch
## of 0.6 s in twenty in which hips, shoulders and knees all go less than they do in a quarter of people's (LIFE: the quarters of t70_life, of tools/anim/life_people.py); and the faster the lower.
const LF := preload("res://tests/life.gd")
const LIFE := {"hips_z": 0.030, "sho_z": 0.040, "knee": 8.9}


func _posts(list: Array) -> Array:
	var n := 0
	var all := {"hips_z": [], "hips_y": [], "sho_z": [], "knee": []}
	var posts := 0
	for i in range(0, list.size() - 36, 6):
		if float(list[i + 36].t) - float(list[i].t) > 0.65:
			continue
		n += 1
		var part: Array = list.slice(i, i + 37)
		var go := {}
		for c: String in ["hips_z", "hips_y", "sho_z"]:
			var v: Array = part.map(func(f): return f[c])
			go[c] = v.max() - v.min()
		go["knee"] = 0.0
		for s in 2:
			var v: Array = part.map(func(f): return f.kn[s])
			go["knee"] = maxf(go["knee"], v.max() - v.min())
		for c: String in all:
			all[c].append(go[c])
		posts += 1 if go["hips_z"] < LIFE["hips_z"] and go["sho_z"] < LIFE["sho_z"] and go["knee"] < LIFE["knee"] else 0
	var tell := ""
	for c: String in all:
		all[c].sort()
		if n > 9:
			tell += ", %s %.3f %.3f" % [c, all[c][n / 10], all[c][n / 2]]
	return [posts, n, tell + " (within 0.6 s; 10, 50 of 100)"]


func test_he_is_no_post_between_tricks() -> void:
	var k := _floor()
	k.box("granite", Vector3(-3, 0, 10), Vector3(3, 0.6, 60), false)
	var sim := await make_sim(k)
	for goofy: bool in [false, true]:
		var who := "goofy" if goofy else "regular"
		var low := {}
		for v: float in [5.0, 7.5, 10.5]:
			var list: Array = []
			var hp: Array = []
			var kn: Array = []
			var an := _an(sim, goofy, Vector3(0, 0, 0), v, 0.0)
			var inp := SimInput.new()
			for f in 60 * 24:
				_on(sim, an, inp, v)
				if f > 90:
					var d := ST.take(an, sim, f / 60.0)
					list.append(LF.take(an, sim, d))
					hp.append(d.hip)
					kn.append((float(d.knee_l) + d.knee_r) * 0.5)
			holder.remove_child(an)
			an.free()
			var p := _posts(list)
			hp.sort()
			kn.sort()
			low[v] = hp[hp.size() / 2]
			info["%s, %.1f m/s" % [who, v]] = "a post in %d of %d stretches; hips %.3f, knees %.0f %.0f (50, 90 of 100)%s" % [p[0], p[1], hp[hp.size() / 2], kn[kn.size() / 2], kn[kn.size() * 9 / 10], p[2]]
			check(p[0] * 20 <= p[1], "%s, %.1f m/s: a post in %d of %d stretches of 0.6 s" % [who, v, p[0], p[1]])
		check(low[10.5] <= low[5.0] - 0.030, "%s: as high at 10.5 m/s (%.3f) as at 5 (%.3f)" % [who, low[10.5], low[5.0]])
		for v: float in [6.0, 10.0]:
			var posts := 0
			var n := 0
			for seed_ in 8:
				var an := _an(sim, goofy, Vector3(0, 0.6, 10.0 + v * 0.35), v, 1.7 + 2.3 * seed_)
				var inp := SimInput.new()
				var list: Array = []
				for f in 60 * 4:
					_on(sim, an, inp, v)
					if f > 40 and sim.state == SkaterSim.S.RIDE and sim.since_land > 0.6 and sim.since_land < 2.2:
						list.append(LF.take(an, sim, ST.take(an, sim, f / 60.0)))
				holder.remove_child(an)
				an.free()
				var p := _posts(list)
				posts += p[0]
				n += p[1]
			info["%s, 0.6 to 2.2 s after a drop of 0.6 m at %.0f m/s" % [who, v]] = "a post in %d of %d stretches" % [posts, n]
			check(n > 60, "%s, after a drop at %.0f m/s: only %d stretches" % [who, v, n])
			check(posts * 20 <= n, "%s, after a drop at %.0f m/s: a post in %d of %d stretches" % [who, v, posts, n])


func _an(sim: SkaterSim, goofy: bool, at: Vector3, v: float, seed_: float) -> RiderAnimator:
	sim.goofy = goofy
	sim.reset(at, F, v, 7)
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.rig.dress = null
	an.teleport()
	an.t = seed_
	return an


func _on(sim: SkaterSim, an: RiderAnimator, inp: SimInput, v: float) -> void:
	sim.push_rest = 9.0
	if sim.state == SkaterSim.S.RIDE and sim.vel.length() > 0.1:
		sim.vel = sim.vel.normalized() * v
	for i in 2:
		sim.tick(inp, 1.0 / 120.0)
		an.record_tick()
		for e in sim.events:
			an.on_event(e)
		sim.events.clear()
	an.update(1.0 / 60.0, 1.0)
