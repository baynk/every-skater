extends TestCase
## Hands and walls (the critic of round 2, section 9 number 5, "fixed when": before each wall contact above 2 m/s a hand or foot goes out at least
## six frames ahead). A hand is out before he meets it, it is at the wall when he does (a hand's thickness and a little, 12 cm, from its palm's
## middle and its fingertips: nobody sees a finger's breadth, and everybody sees one that goes through), it comes off again, and no part of him goes
## into it. Against the same ride in which he sees nothing (the simulation is the same one, tick for tick) where that is the measure.

const ST := preload("res://tests/stance.gd")
const WA := preload("res://tests/wall_audit.gd")
const F := Vector3(0, 0, -1)


## One ride: 60 drawn pictures a second. `hide`: events the picture is not told. `told`: called with every event and the time.
## `put`: called as put.call(t) before each picture, returns events to tell besides.
func _ride(sim: SkaterSim, goofy: bool, at: Vector3, dir: Vector3, speed: float, secs: float, script: Array, hide: Array, put := Callable(), near := false) -> Array:
	sim.goofy = goofy
	sim.reset(at, dir, speed, 7)
	sim.push_rest = 99.0
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.rig.dress = null
	an.teleport()
	var inp := SimInput.new()
	var out: Array = []
	var k := 0
	for f in int(secs * 60.0):
		var t := f / 60.0
		while k < script.size() and float(script[k][0]) <= t + 1e-6:
			inp.set(script[k][1], script[k][2])
			k += 1
		var tell: Array = []
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				tell.append(e)
				if not e.e in hide:
					an.on_event(e)
			sim.events.clear()
		if put.is_valid():
			for e: Dictionary in put.call(t, sim):
				tell.append(e)
				if not e.e in hide:
					an.on_event(e)
		an.update(1.0 / 60.0, 1.0)
		var d := ST.take(an, sim, t)
		var xf := an.global_transform
		d.events = tell
		d.state = sim.state
		d.loading = sim.loading
		var pel: Vector3 = xf * ((d.joints.hip_l + d.joints.hip_r) * 0.5)
		d.pel = pel
		d.trunk_w = (xf * (d.joints.neck as Vector3) - pel).normalized()
		d.sho_w = (xf.basis * ((d.joints.sho_r as Vector3) - (d.joints.sho_l as Vector3))).normalized()
		var P := WA.parts(an.rig)
		d.hands = [xf * (P["hand l"][0] as Vector3), xf * (P["hand l"][1] as Vector3), xf * (P["hand r"][0] as Vector3), xf * (P["hand r"][1] as Vector3)]
		d.feet_w = [xf * ((P["sole l"][0] as Vector3).lerp(P["sole l"][1], 0.5)), xf * ((P["sole r"][0] as Vector3).lerp(P["sole r"][1], 0.5))]
		var bx := xf * an.board.transform
		d.board = bx
		d.hips_b = bx.affine_inverse() * pel
		d.feet_b = [bx.affine_inverse() * (d.feet_w[0] as Vector3), bx.affine_inverse() * (d.feet_w[1] as Vector3)]
		d.sim = Transform3D(Basis(sim.fwd.cross(sim.up), sim.up, -sim.fwd), sim.pos)
		d.lead = sim.vel
		d.head_z = (xf * (((P["head"][0] as Vector3) + (P["head"][1] as Vector3)) * 0.5)).z
		d.deep = 0.0
		d.part = ""
		if near:
			for p: Array in WA.in_place(an, sim, sim.wq):
				if p[1] > d.deep:
					d.deep = p[1]
					d.part = p[0]
		out.append(d)
		if sim.state == SkaterSim.S.BAIL:
			break
	holder.remove_child(an)
	an.free()
	return out


func _first(fr: Array, ev: String) -> int:
	for i in fr.size():
		for e: Dictionary in fr[i].events:
			if e.e == ev:
				return i
	return -1


## Largest of what `f` gives over pictures a..b of both.
func _most(a: Array, b: Array, from: int, to: int, f: Callable) -> float:
	var m := -INF
	for i in range(maxi(from, 0), mini(to, mini(a.size(), b.size()))):
		m = maxf(m, f.call(a[i], b[i]))
	return m


## What of him was in it, and when: {part: [pictures after the first frame of `from`, mm]}
func _parts(fr: Array, from := 0) -> Dictionary:
	var r := {}
	for i in range(from, fr.size()):
		if fr[i].deep > 0.030:
			if not r.has(fr[i].part):
				r[fr[i].part] = []
			r[fr[i].part].append("%d:%.0f" % [i - from, fr[i].deep * 1000.0])
	return r


func _elbows(fr: Array, from: int, to: int) -> Array:
	var v := 0.0
	for i in range(maxi(from, 1), mini(to, fr.size())):
		for s: String in ["wri_l", "wri_r"]:
			v = maxf(v, (fr[i].joints[s] as Vector3).distance_to(fr[i - 1].joints[s]) * 60.0)
	return [v]


## Before he runs into a wall at more than 2 m/s a hand is out, six pictures ahead at the least.
func test_a_hand_is_out_before_the_wall() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(-30, 0, -7), Vector3(30, 2.5, -6), false)
	var sim := await make_sim(k)
	for goofy: bool in [false, true]:
		for q: Array in [[0.0, 2.6], [0.0, 4.0], [35.0, 3.4], [-35.0, 3.4], [55.0, 4.6], [-55.0, 4.6]]:
			var dir := F.rotated(Vector3.UP, deg_to_rad(q[0]))
			sim.goofy = goofy
			sim.reset(Vector3(0, 0, -6) - dir * 4.0, dir, q[1], 7)
			var an := RiderAnimator.new()
			holder.add_child(an)
			an.setup(sim, Hero.build())
			an.rig.dress = null
			an.teleport()
			var inp := SimInput.new()
			var hands: Array = []
			var met := -1
			for f in 200:
				sim.push_rest = 9.0
				for i in 2:
					sim.tick(inp, 1.0 / 120.0)
					an.record_tick()
					for e in sim.events:
						an.on_event(e)
						if met < 0 and e.e in ["stumble", "knock", "brush", "bail"]:
							met = f
					sim.events.clear()
				an.update(1.0 / 60.0, 1.0)
				# how far in front of the chest a hand is, towards the wall
				var xf := an.global_transform
				var sh: Vector3 = xf * (((an.rig.g[RiderRig.LUA] as Transform3D).origin + (an.rig.g[RiderRig.RUA] as Transform3D).origin) * 0.5)
				var out := -9.0
				for b in [RiderRig.LH, RiderRig.RH]:
					out = maxf(out, sh.z - (xf * (an.rig.g[b] as Transform3D).origin).z)
				hands.append(out)
				if met >= 0 and f > met + 4:
					break
			holder.remove_child(an)
			an.free()
			var who := "%.0f deg, %.1f m/s, %s" % [q[0], q[1], "goofy" if goofy else "regular"]
			check(met > 20, who + ": he meets nothing")
			if met <= 20:
				continue
			var before: float = hands[met - 18]
			var six: float = hands[met - 6]
			info[who] = "a hand %.2f m towards the wall 0.3 s before, %.2f m 0.1 s before, %.2f as he meets it" % [before, six, hands[met]]
			check(six >= before + 0.04 or six >= 0.30, "%s: six pictures before the wall no hand is out (%.2f m, %.2f a fifth of a second earlier)" % [who, six, before])
			check(hands[met] >= 0.16, "%s: as he meets it the hand is %.2f m ahead" % [who, hands[met]])


## Along a wall, his shoulder against it: the hand of that side is between, for a moment.
func test_a_brush_has_a_hand_between() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(0, 0, -50), Vector3(1, 2.5, 20), false)
	k.box("granite", Vector3(-41, 0, -50), Vector3(-40, 2.5, 20), false)
	var sim := await make_sim(k)
	for goofy: bool in [false, true]:
		for right: bool in [true, false]:
			for sp: float in [2.5, 4.5]:
				for into: float in [0.7, 1.3]:
					var sd := 1.0 if right else -1.0
					var a := asin(minf(into / sp, 0.55))
					var d := Vector3(sin(a) * sd, 0, -cos(a))
					var at := Vector3(0.0 if right else -40.0, 0, 2.0) - d * 2.0 - Vector3(0.25 * sd, 0, 0)
					var on := _ride(sim, goofy, at, d, sp, 2.2, [], [], Callable(), true)
					var off := _ride(sim, goofy, at, d, sp, 2.2, [], ["brush"], Callable(), true)
					var who := "%s, wall %s, %.1f m/s, %.1f into it" % ["goofy" if goofy else "regular", "right" if right else "left", sp, into]
					var b := _first(on, "brush")
					check(b > 0, who + ": no brush")
					if b < 0:
						continue
					var face := 0.0 if right else -40.0
					# how far up and before the chest the near hand is, against the ride he does not feel
					var near := 9.0
					var up := -9.0
					for i in range(b, mini(b + 24, on.size())):
						for j in 4:
							var x := absf((on[i].hands[j] as Vector3).x - face)
							if x < 0.20:
								near = minf(near, x)
								up = maxf(up, (on[i].hands[j] as Vector3).y - (on[i].pel as Vector3).y)
					# (at his back nobody's hand gets there flat: it is out to that side, a forearm's breadth off)
					var most := 0.12 if right != goofy else 0.20
					info[who] = "hand %.3f m from it, %.2f m over the hips" % [near, up]
					check(near < most, who + ": no hand within %.0f cm of the wall (%.0f)" % [most * 100, near * 100])
					check(up > 0.05, who + ": the hand at the wall is %.2f m over the hips" % up)
					var bad := on.filter(func(p): return p.deep > 0.030).size() - off.filter(func(p): return p.deep > 0.030).size()
					check(bad <= 2, who + ": %d pictures more in the wall %s" % [bad, _parts(on, b)])
					var v: float = _elbows(on, b, b + 60)[0]
					check(v < 6.0, who + ": a hand at %.1f m/s" % v)
					var later := _most(on, off, b + 60, b + 70, func(p, q): return maxf((p.joints.wri_l as Vector3).distance_to(q.joints.wri_l), (p.joints.wri_r as Vector3).distance_to(q.joints.wri_r)))
					check(later < 0.14, who + ": a second later a hand is still %.2f m elsewhere" % later)


## Straight into a wall: a hand goes to it, and he does not go into it.
func test_straight_into_a_wall_a_hand_meets_it() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(-5, 0, -6), Vector3(5, 2.5, -5), false)
	var sim := await make_sim(k)
	var got := {}
	for goofy: bool in [false, true]:
		for sp: float in [3.4, 4.4]:
			var on := _ride(sim, goofy, Vector3(0, 0, 0), F, sp, 3.4, [], [], Callable(), true)
			var who := "%s, %.1f m/s" % ["goofy" if goofy else "regular", sp]
			var b := _first(on, "stumble")
			check(b > 0, who + ": no stumble")
			if b < 0:
				continue
			var there := [0, 0]
			# (from a quarter of a second before he meets it to half a second after)
			for i in range(b - 15, mini(b + 30, on.size())):
				for h in 2:
					var z := minf(absf((on[i].hands[2 * h] as Vector3).z + 5.0), absf((on[i].hands[2 * h + 1] as Vector3).z + 5.0))
					there[h] += 1 if z < 0.12 else 0
			got[who] = there + [_parts(on, b)]
			check(maxi(there[0], there[1]) >= 4, who + ": hands on it for %s pictures" % [there])
			check(maxi(there[0], there[1]) <= 34, who + ": hands on it for %s of 45 pictures" % [there])
			check(on.slice(b).filter(func(p): return p.deep > 0.030).size() <= 4, who + ": in the wall for %s pictures" % _parts(on, b))
	info["hands (pictures), in it"] = got


## Whoever rides at a wall has his head before it (Hall East Gable, Nov 28: drawn with the head 0.15 and then 0.48 m in the wall in the last pictures before "Hit the wall"; drawn,
## he leaned 0.35 m ahead of the simulation's head). Every picture until he meets it and a fifth of a second on, however he comes: his skin is not in it, and from the middle of his
## head to the face of the wall it is 12 cm at the least.
func test_his_head_stays_before_the_wall() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(-30, 0, -8), Vector3(30, 4.0, -5), false)
	var sim := await make_sim(k)
	var worst := {}
	for goofy: bool in [false, true]:
		for q: Array in [["rolling", []], ["pushing", [[0.0, "push", true]]], ["crouched", [[0.3, "pop", true]]], ["turning in", [[0.2, "x", 0.5]]]]:
			for v: float in [3.0, 4.5, 6.0, 8.0]:
				for deg: float in [0.0, 25.0]:
					for start: float in [2.6, 4.1]:
						var dir := F.rotated(Vector3.UP, deg_to_rad(deg))
						var fr := _ride(sim, goofy, Vector3(0, 0, -5) - dir * (v * 0.9 + start), dir, v, 2.4, q[1], [], Callable(), true)
						var met := -1
						var near := 9.0
						var deep := 0.0
						for i in fr.size():
							for e: Dictionary in fr[i].events:
								if met < 0 and e.e in ["stumble", "knock", "brush", "bail"]:
									met = i
							if met >= 0 and i > met + 12 or fr[i].state == SkaterSim.S.BAIL:
								break
							near = minf(near, float(fr[i].head_z) + 5.0)
							if fr[i].part == "head":
								deep = maxf(deep, fr[i].deep)
						var who := "%s at %.1f m/s, %.0f deg, %s" % [q[0], v, deg, "goofy" if goofy else "regular"]
						if not worst.has(who) or near < float(worst[who][0]):
							worst[who] = [near, deep]
	for who: String in worst:
		info[who] = "head %.2f m from it, %.0f mm in it" % [worst[who][0], worst[who][1] * 1000.0]
		check(worst[who][1] <= 0.010, "%s: the head is %.0f mm in the wall" % [who, worst[who][1] * 1000.0])
		check(worst[who][0] >= 0.12, "%s: the head is %.2f m from the wall" % [who, worst[who][0]])


## The same in the air, and at thirty pictures a second: he flies at it and meets it.
func test_his_head_stays_before_it_in_the_air() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(-30, 0, -8), Vector3(30, 9.0, -5), false)
	var sim := await make_sim(k)
	for goofy: bool in [false, true]:
		for v: float in [5.0, 8.0, 11.5]:
			# (leaning: he turns with the board to a slope that he is told he comes down on, 23 degrees by the time he meets the wall: the gable of Nov 28)
			for q: Array in [[0.0, 0.0], [30.0, 0.0], [0.0, 0.42]]:
				var deg: float = q[0]
				for ticks: int in [2, 4]:
					var dir := F.rotated(Vector3.UP, deg_to_rad(deg))
					var worst := 0.0
					var near := 9.0
					for start: float in [0.35, 0.5, 0.65]:
						var me := SkaterSim.new()
						me.setup(sim.wq, sim.edges)
						me.goofy = goofy
						me.reset(Vector3(0, 4.0, -5) - dir * (v * start + 0.3), dir, v, 7)
						var an := RiderAnimator.new()
						holder.add_child(an)
						an.setup(me, Hero.build())
						an.rig.dress = null
						an.teleport()
						var inp := SimInput.new()
						for f in int(1.2 * 120.0 / ticks):
							for i in ticks:
								me.tick(inp, 1.0 / 120.0)
								if q[1] > 0.0:
									me.up = (Vector3.UP + dir * (float(q[1]) * minf(f * ticks / 120.0 / start, 1.0))).normalized()
									me.fwd = me.up.cross(dir.cross(Vector3.UP)).normalized() * 1.0 if absf(me.up.cross(dir.cross(Vector3.UP)).dot(dir)) > 0.1 else me.fwd
									if me.fwd.dot(dir) < 0.0:
										me.fwd = -me.fwd
								an.record_tick()
								for e in me.events:
									an.on_event(e)
								me.events.clear()
							an.update(ticks / 120.0, 1.0)
							# (to where the simulation meets it)
							if me.state == SkaterSim.S.BAIL or me.state == SkaterSim.S.RIDE and f > 6 or me.pos.z < -4.72 or me.vel.dot(dir) < 0.8 * v:
								break
							var xf := an.global_transform
							var A: Array = WA.parts(an.rig)["head"]
							near = minf(near, (xf * (((A[0] as Vector3) + (A[1] as Vector3)) * 0.5)).z + 5.0)
							for p: Array in WA.in_place(an, me, me.wq):
								if p[0] == "head":
									worst = maxf(worst, p[1])
						holder.remove_child(an)
						an.free()
					var who := "%.1f m/s, %.0f deg%s, %d pictures a second, %s" % [v, deg, ", leaning" if q[1] > 0.0 else "", 120 / ticks, "goofy" if goofy else "regular"]
					info[who] = "head %.2f m from it, %.0f mm in it" % [near, worst * 1000.0]
					check(worst <= 0.010, "%s: the head is %.0f mm in the wall" % [who, worst * 1000.0])
