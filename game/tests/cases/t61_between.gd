extends TestCase
## Between two tricks he is a person who rides, not a statue that rolls. The rehearsal's critic (rounds/02/rehearsal/verdict.md, section 5
## and worst things 8 to 10): "No glance at the board, no shuffle of the feet: between two tricks he is a rolling statue for seconds"; "if
## I hold on, he straightens"; "Landings. Uneven. Depth should follow the drop"; "he lies level and pushes, the foot waving in the air".
## Limits from tracked people where there are any (research/track, tools/anim/stance_people.py); they say so.

const ST := preload("res://tests/stance.gd")
const A := preload("res://tests/air_audit.gd")
const F := Vector3(0, 0, -1)


func _floor() -> TestKit:
	var k := TestKit.new(holder)
	k.plane("concrete", -120, -400, 120, 60)
	return k


## Frames of a ride: stance.gd's measures and where he looks and where his feet stand. `each` is called before every drawn frame.
func _ride(sim: SkaterSim, goofy: bool, at: Vector3, dir: Vector3, speed: float, secs: float, script: Array, each := Callable()) -> Array:
	sim.goofy = goofy
	sim.reset(at, dir, speed, 7)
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
		if each.is_valid():
			each.call(sim, inp, t)
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
			sim.events.clear()
		an.update(1.0 / 60.0, 1.0)
		if sim.state == SkaterSim.S.BAIL:
			break
		var d := ST.take(an, sim, t)
		var q: Vector3 = an.qd * Vector3.BACK
		d.look_yaw = rad_to_deg(atan2(-q.x, -q.z)) * -an.facing          # off where he goes, + to the side his chest faces
		d.look_up = rad_to_deg(asin(clampf(q.y, -1.0, 1.0)))
		d.ft = [an.ft[0], an.ft[1]]
		d.toe = [an.ft_toe[0], an.ft_toe[1]]
		d.on = [an.contact[0], an.contact[1]]
		d.att = [an.ft_att[0], an.ft_att[1]]
		d.loading = sim.loading
		d.ride = sim.state == SkaterSim.S.RIDE
		out.append(d)
	holder.remove_child(an)
	an.free()
	return out


func _median(list: Array, key: String) -> float:
	var v: Array = list.map(func(f): return float(f[key]))
	v.sort()
	return v[v.size() / 2] if not v.is_empty() else 0.0


## How often a foot was set anew on the deck: [times, the furthest (m), both at once]
func _sets(fr: Array) -> Array:
	var n := 0
	var far := 0.0
	var both := 0
	for i in 2:
		var a := -1
		for j in range(1, fr.size()):
			var off: bool = not fr[j].on[i] and fr[j].att[i] > 0.98
			if off and a < 0:
				a = j - 1
			elif not off and a >= 0:
				var d: float = (fr[j].ft[i] as Vector3).distance_to(fr[a].ft[i])
				var w := absf(wrapf(fr[j].toe[i] - fr[a].toe[i], -180.0, 180.0))
				if d > 0.015 or w > 7.0:
					n += 1
					far = maxf(far, d)
				a = -1
	for f in fr:
		if not f.on[0] and not f.on[1] and f.att[0] > 0.98 and f.att[1] > 0.98:
			both += 1
	return [n, far, both]


func _steady(v: float) -> Callable:
	return func(s: SkaterSim, _i, _t):
		s.push_rest = 9.0
		if s.state == SkaterSim.S.RIDE and s.vel.length() > 0.1:
			s.vel = s.vel.normalized() * v


## Twenty-four seconds of nothing but rolling: he looks about. Down at his board, to one side, over the shoulder, and most of the time to
## where he goes; he sets his feet anew now and then. (People while they roll: head turned by 20 to 35 degrees rms within two seconds, its
## pitch by 8 to 13; feet move 5 to 17 cm on the deck within five seconds.)
func test_he_looks_about_and_sets_his_feet() -> void:
	var sim := await make_sim(_floor())
	for goofy: bool in [false, true]:
		for v: float in [4.0, 8.0]:
			var fr := _ride(sim, goofy, Vector3(0, 0, 40), F, v, 24.0, [], _steady(v)).slice(30)
			var who := "%s at %.0f m/s" % ["goofy" if goofy else "regular", v]
			check(fr.size() > 1300, who + ": %d pictures" % fr.size())
			var y0 := _median(fr, "look_yaw")
			var p0 := _median(fr, "look_up")
			var away := func(f): return absf(f.look_yaw - y0) > 22.0 or absf(f.look_up - p0) > 14.0
			var sp := ST.spells(fr, away, 3).filter(func(s): return s[1] - s[0] >= 8)
			var down := 0
			var aside := 0
			var back := 0
			var gaps: Array = []
			for i in sp.size():
				var lo := 0.0
				var yw := 0.0
				for j in range(sp[i][0], sp[i][1] + 1):
					lo = minf(lo, fr[j].look_up - p0)
					yw = fr[j].look_yaw - y0 if absf(fr[j].look_yaw - y0) > absf(yw) else yw
				down += 1 if lo < -18.0 else 0
				aside += 1 if absf(yw) > 25.0 and absf(yw) < 75.0 else 0
				back += 1 if absf(yw) >= 75.0 else 0
				if i > 0:
					gaps.append((sp[i][0] - sp[i - 1][0]) / 60.0)
			var mean := 0.0
			for g: float in gaps:
				mean += g / maxi(gaps.size(), 1)
			var sd := 0.0
			for g: float in gaps:
				sd += pow(g - mean, 2.0) / maxi(gaps.size(), 1)
			sd = sqrt(sd)
			var s := _sets(fr)
			info[who] = "looks away %d times (down %d, aside %d, back %d), every %.1f +- %.1f s, %.0f %% of the time, the longest %.2f s; a foot set anew %d times, at most %.0f cm" % [sp.size(), down, aside, back, mean, sd, 100.0 * ST.share(fr, away), ST.longest(sp), s[0], s[1] * 100.0]
			between(sp.size(), 5, 14, who + ": times he looks away in 24 s")
			check(down >= 2, "%s: looks at his board %d times" % [who, down])
			check(aside >= 1, "%s: looks to a side %d times" % [who, aside])
			check(ST.longest(sp) < 1.5, "%s: looks away for %.2f s" % [who, ST.longest(sp)])
			check(ST.share(fr, away) < 0.40, "%s: looks away for %.0f %% of the time" % [who, 100.0 * ST.share(fr, away)])
			check(sd > 0.25 * mean, "%s: looks away like a clock, every %.1f +- %.1f s" % [who, mean, sd])
			between(s[0], 4, 16, who + ": times a foot is set anew in 24 s")
			check(s[1] < 0.09, "%s: a foot set %.0f cm off" % [who, s[1] * 100.0])
			check(s[2] == 0, "%s: both feet off the deck at once in %d pictures" % [who, s[2]])


## Down from a jump he looks at what he stands on, and sets his feet back over the bolts before he rides on.
func test_after_a_landing_he_gets_his_feet_back() -> void:
	var sim := await make_sim(_floor())
	var looked := 0
	var setf := 0
	var all := 0
	for goofy: bool in [false, true]:
		for hold: float in [0.08, 0.2, 0.4, 0.6]:
			for flip: bool in [false, true]:
				var sc: Array = [[0.6, "pop", true], [0.6 + hold, "pop", false]]
				if flip:
					sc.append_array([[0.65 + hold, "flip", true], [0.80 + hold, "flip", false]])
				var fr := _ride(sim, goofy, Vector3(0, 0, 40), F, 6.0, 4.4, sc, func(s, _i, _t): s.push_rest = 9.0)
				var a := -1
				for j in range(1, fr.size()):
					if fr[j].ride and not fr[j - 1].ride:
						a = j
				if a < 0 or a + 110 > fr.size():
					continue
				all += 1
				var after := fr.slice(a + 4, a + 110)
				var p0 := _median(fr.slice(0, 30), "look_up")
				looked += 1 if ST.longest(ST.spells(after.slice(0, 80), func(f): return f.look_up < p0 - 14.0)) > 0.12 else 0
				setf += 1 if _sets(after)[0] > 0 else 0
	info["landings"] = "%d: looks down at his feet after %d, sets one anew after %d" % [all, looked, setf]
	check(all >= 12, "%d landings" % all)
	check(looked >= 0.6 * all, "looks at his feet after %d of %d landings" % [looked, all])
	check(setf >= 0.6 * all, "sets a foot anew after %d of %d landings" % [setf, all])


## As long as POP is held he is down: on the flat, in a turn, along a bank, up a wall that he comes back from. (Up a wall the legs push in
## the second half of the curve, and before a lip they stretch: for three tenths of a second.)
func test_a_crouch_that_is_held_is_seen() -> void:
	var k := _floor()
	k.bank("concrete", Vector3(40, 0, 0), Vector3(0, 0, -1), 30.0, 2.0, 25.0, 6.0)
	k.quarter("concrete", Vector3(-40, 0, 0), Vector3(0, 0, -1), 30.0, 2.6, 80.0, 4.0)
	var sim := await make_sim(k)
	for goofy: bool in [false, true]:
		for q: Array in [["flat", Vector3(0, 0, 40), F, 6.0, 4.0, 0.0], ["turning", Vector3(0, 0, 40), F, 6.0, 4.0, 1.0], ["up a wall and back", Vector3(-40, 0, 5), F, 4.2, 4.0, 0.0],
				["along a wall", Vector3(-48, 0, 3), Vector3(1.0, 0, -0.55).normalized(), 5.5, 3.5, 0.0], ["up a bank and back", Vector3(40, 0, 5), F, 4.0, 4.0, 0.0]]:
			var fr := _ride(sim, goofy, q[1], q[2], q[3], q[4], [[0.3, "pop", true], [0.3, "x", q[5]]])
			var lo: Array = fr.filter(func(f): return f.loading and f.t > 0.55)
			var who := "%s, %s" % [q[0], "goofy" if goofy else "regular"]
			check(lo.size() > 60, "%s: held for %d pictures" % [who, lo.size()])
			var up := func(f): return f.hip > 0.74
			var long := ST.longest(ST.spells(lo, up, 0))
			info[who] = "%.1f s held: hips %.2f to %.2f, up for %.2f s at the longest, %.0f %% of it" % [lo.size() / 60.0, lo.map(func(f): return f.hip).min() if not lo.is_empty() else 0.0, lo.map(func(f): return f.hip).max() if not lo.is_empty() else 0.0, long, 100.0 * ST.share(lo, up)]
			check(long <= 0.40, "%s: stands up for %.2f s with POP held" % [who, long])


## The further he comes down the deeper he goes. (People: on the flat 0.62 to 0.90 of standing, the middle 0.80, down eight stairs and
## more 0.29 to 0.45 with the trunk 22 to 40 degrees over; the lowest is 0.13 to 0.40 s after the wheels, after a long drop 0.22 to 0.36.)
const DEPTH := [[0.25, 0.70, 0.90], [0.5, 0.64, 0.84], [1.0, 0.44, 0.66], [1.6, 0.34, 0.52], [2.4, 0.30, 0.47], [3.2, 0.28, 0.45]]

func test_how_deep_he_lands_follows_the_drop() -> void:
	var k := _floor()
	for i in DEPTH.size():
		k.box("granite", Vector3(-60 + i * 12, 0, 0), Vector3(-54 + i * 12, DEPTH[i][0], 20), false)
	var sim := await make_sim(k)
	for goofy: bool in [false, true]:
		var was := 9.0
		for i in DEPTH.size():
			var h: float = DEPTH[i][0]
			var fr := _ride(sim, goofy, Vector3(-57 + i * 12, h, 4), F, 6.0, 3.0, [], func(s, _i, _t): s.push_rest = 9.0)
			var a := -1
			for j in range(1, fr.size()):
				if fr[j].ride and not fr[j - 1].ride and fr[j].pos.y < 0.1:
					a = j
			var who := "%.2f m, %s" % [h, "goofy" if goofy else "regular"]
			check(a > 0, who + ": no landing")
			if a < 0:
				continue
			var low := 9.0
			var at := 0.0
			var kn := 180.0
			for j in range(a, mini(a + 40, fr.size())):
				if fr[j].hip < low:
					low = fr[j].hip
					at = (j - a) / 60.0
				kn = minf(kn, (fr[j].knee_l + fr[j].knee_r) * 0.5)
			info[who] = "touches with knees %.0f, hips %.2f; lowest %.2f after %.2f s, knees %.0f" % [(fr[a].knee_l + fr[a].knee_r) * 0.5, fr[a].hip, low, at, kn]
			between(low, DEPTH[i][1], DEPTH[i][2], who + ": hips at the lowest")
			if h >= 1.5:
				between(at, 0.15, 0.40, who + ": to the lowest (s)")
			check(low < was + 0.02, "%s: no deeper than from the last (%.2f, %.2f)" % [who, low, was])
			was = low


## Nobody pushes on a wall: where it stands at more than 35 degrees both feet are on the board, or on their way to it.
func test_no_push_on_a_wall() -> void:
	var k := TestKit.new(holder)
	A.pipe_kit(k)
	var sim := await make_sim(k)
	for goofy: bool in [false, true]:
		for v: float in [1.0, 2.0, 3.0, 4.0]:
			for x: float in [0.0, 0.4]:
				var fr := _ride(sim, goofy, A.PIPE + Vector3(-25, 0, 2.5), Vector3(x, 0, -1).normalized(), v, 8.0, [[0.0, "y", 1.0]])
				var off: Array = fr.filter(func(f): return f.ride and f.up_y < 0.82 and minf(f.att[0], f.att[1]) < 0.5)
				var who := "%s %.0f m/s %.1f" % ["goofy" if goofy else "regular", v, x]
				var long := ST.longest(ST.spells(fr, func(f): return f.ride and f.up_y < 0.82 and minf(f.att[0], f.att[1]) < 0.5, 0))
				info[who] = "a foot off the board on the wall in %d of %d pictures, %.2f s at once" % [off.size(), fr.filter(func(f): return f.up_y < 0.82).size(), long]
				check(long <= 0.12, "%s: a foot off the board on the wall for %.2f s" % [who, long])


## After a push the arms fall: nobody rolls on with one held out straight and level (people who push: an elbow straighter than 140 and a
## forearm within 20 degrees of level 1 % of the second after it, 0.1 s at once).
func test_after_a_push_the_arms_fall() -> void:
	var sim := await make_sim(_floor())
	for goofy: bool in [false, true]:
		for v: float in [1.5, 3.0, 4.5]:
			var fr := _ride(sim, goofy, Vector3(0, 0, 40), F, v, 8.0, [])
			var after: Array = fr.filter(func(f): return f.kind in ["roll", "push"] and f.t > 0.5)
			var level := func(f):
				for s: String in ["l", "r"]:
					var fo: Vector3 = (f.joints["wri_" + s] - f.joints["elb_" + s]).normalized()
					if fo.y > -0.34 and f["elb_" + s] > 140.0 and f["rise_" + s] > -35.0:
						return true
				return false
			var who := "%s from %.1f m/s" % ["goofy" if goofy else "regular", v]
			var long := ST.longest(ST.spells(after, level))
			info[who] = "an arm straight and level %.1f %% of the time, %.2f s at once" % [100.0 * ST.share(after, level), long]
			check(ST.share(after, level) <= 0.03 and long <= 0.20, "%s: an arm held out straight and level %.0f %% of the time, once for %.2f s" % [who, 100.0 * ST.share(after, level), long])


## On two wheels he steers with his body: the hips go to the inside of the turn and the shoulders lead it.
func test_a_manual_is_leant_into_its_turn() -> void:
	var sim := await make_sim(_floor())
	for goofy: bool in [false, true]:
		for nose: bool in [false, true]:
			var mean := {}
			for x: float in [-1.0, 0.0, 1.0]:
				var past: Array = []
				var each := func(s: SkaterSim, inp: SimInput, t: float):
					if t > 0.60:
						past.append(s.bal + 0.30 * s.bal_v)
						var q: float = past[maxi(0, past.size() - 7)]
						inp.y = 0.0 if absf(q) < 0.10 else signf(q) * float(s.manual)
						inp.x = x if t > 0.8 else 0.0
				var sc := [[0.5, "y", 1.0], [0.52, "lock", true], [0.60, "y", 0.0]] if nose else [[0.52, "lock", true]]
				var fr := _ride(sim, goofy, Vector3(0, 0, 40), F, 6.0, 2.6, sc, each).filter(func(f): return f.kind in ["manual", "nose"] and f.t > 1.2)
				var hx := 0.0
				var sh := 0.0
				for f in fr:
					var J: Dictionary = f.joints
					hx += (((J.hip_l as Vector3) + J.hip_r) * 0.5 - ((J.ank_l as Vector3) + J.ank_r) * 0.5).x / fr.size()
					sh += rad_to_deg(atan2((J.sho_l - J.sho_r).z, (J.sho_l - J.sho_r).x)) / fr.size()
				mean[x] = [hx, sh, fr.size()]
			var who := "%s, %s" % ["nose manual" if nose else "manual", "goofy" if goofy else "regular"]
			var dl: float = mean[-1.0][0] - mean[0.0][0]
			var dr: float = mean[1.0][0] - mean[0.0][0]
			info[who] = "hips %.3f m to the left in a left turn, %.3f to the right in a right one (%d, %d, %d pictures)" % [-dl, dr, mean[-1.0][2], mean[0.0][2], mean[1.0][2]]
			check(dl < -0.035, "%s: hips %.3f m to the inside of a left turn" % [who, -dl])
			check(dr > 0.035, "%s: hips %.3f m to the inside of a right turn" % [who, dr])


## A hand that is up is never up at one height and angle: nothing of that arm further than six degrees from where it was for half a second
## at the most, while he rolls, pushes and carves. (A hand that hangs may hang; people's do, for two seconds.)
func test_no_arm_is_held_up_like_a_post() -> void:
	var sim := await make_sim(_floor())
	for goofy: bool in [false, true]:
		for q: Array in [["rolling from 2 m/s", 2.0, 12.0, [], false], ["rolling at 5 m/s", 5.0, 12.0, [], true], ["rolling at 9 m/s", 9.0, 10.0, [], true], ["after ollies", 6.0, 12.0, [[0.6, "pop", true], [1.0, "pop", false], [4.0, "pop", true], [4.3, "pop", false], [8.0, "pop", true], [8.5, "pop", false]], false]]:
			var fr := _ride(sim, goofy, Vector3(0, 0, 40), F, q[1], q[2], q[3], _steady(q[1]) if q[4] else Callable())
			var who := "%s, %s" % [q[0], "goofy" if goofy else "regular"]
			var most := 0.0
			var at := 0.0
			for k in 2:
				var sd := "l" if k == 0 else "r"
				for i in fr.size():
					if not (fr[i].kind in ["roll", "push", "carve", "land"]) or fr[i]["hand_" + sd] < 0.10:
						continue
					var j := i
					while j + 1 < fr.size() and fr[j + 1]["hand_" + sd] >= 0.10 and fr[j + 1].kind in ["roll", "push", "carve", "land"] and _near(fr[i], fr[j + 1], sd):
						j += 1
					if (j - i + 1) / 60.0 > most:
						most = (j - i + 1) / 60.0
						at = fr[i].t
			info[who] = "a raised arm still for %.2f s (at %.1f)" % [most, at]
			check(most <= 0.5, "%s: a raised arm is held for %.2f s (at %.1f s)" % [who, most, at])


func _near(a: Dictionary, b: Dictionary, sd: String) -> bool:
	for w: Array in [["sho_", "elb_"], ["elb_", "wri_"]]:
		var u: Vector3 = (a.joints[w[1] + sd] - a.joints[w[0] + sd]).normalized()
		var v: Vector3 = (b.joints[w[1] + sd] - b.joints[w[0] + sd]).normalized()
		if u.dot(v) < cos(deg_to_rad(6.0)):
			return false
	return true


## A crouch that is held for seconds and a long carve are no stills. (People: one pose for 0.40 s at the longest while they roll, 0.28 s in
## a carve; hips move 0.09 m within 0.7 s while they roll.)
func test_a_held_crouch_and_a_long_carve_live() -> void:
	var sim := await make_sim(_floor())
	for goofy: bool in [false, true]:
		for q: Array in [["crouch", [[0.3, "pop", true]], 0.0], ["crouch in a turn", [[0.3, "pop", true]], 0.7], ["carve right", [], 1.0], ["carve left", [], -1.0], ["half a carve", [], 0.5]]:
			var x: float = q[2]
			var fr := _ride(sim, goofy, Vector3(0, 0, 40), F, 6.0, 6.0, q[1], func(s, inp, t):
				s.push_rest = 9.0
				inp.x = x if t > 0.4 else 0.0)
			var st: Array = fr.filter(func(f): return f.t > 1.3)
			var who := "%s, %s" % [q[0], "goofy" if goofy else "regular"]
			var h := ST.held(st)
			var d := ST.travel(st, 0.7)
			var a := ST.alive(st)
			info[who] = "one pose %.2f s; within 0.7 s a hand %.2f m, the other %.2f, trunk %.0f deg, shoulders %.0f, hips %.3f m; trunk %.0f arms %.0f deg/s" % [h[1], d[0], d[1], d[2], d[3], d[4], a.trunk, a.arms]
			check(h[1] <= 0.40, "%s: one pose for %.2f s" % [who, h[1]])
			check(d[4] >= 0.045, "%s: hips move %.3f m within 0.7 s" % [who, d[4]])
			check(d[0] >= 0.10, "%s: hands move %.2f m within 0.7 s" % [who, d[0]])


## The middle of his shoulders, turned about the upright against the board (deg), in the pictures of a ride.
func _turned(f: Dictionary) -> float:
	var c: Vector3 = f.cx
	return rad_to_deg(atan2(c.z, c.x))


## A spin is seen coming: TURN with the legs loaded turns the shoulders the other way at once, however late it comes, and in the air they are
## round. (The simulation counts it as wound up after a tenth of a second and more; that is what it is worth, not
## what is seen.) Against the same jump with TURN pressed as he leaves the ground.
func test_the_shoulders_wind_up_as_soon_as_he_knows() -> void:
	var sim := await make_sim(_floor())
	for goofy: bool in [false, true]:
		for key: String in ["left", "right"]:
			var up := 1.00
			var plain := _ride(sim, goofy, Vector3(0, 0, 40), F, 6.0, 1.6, [[0.4, "pop", true], [up, "pop", false]], _steady(6.0))
			for lead: Array in [[0.40, 18.0], [0.24, 13.0], [0.14, 8.0], [0.08, 3.0]]:
				var fr := _ride(sim, goofy, Vector3(0, 0, 40), F, 6.0, 1.6, [[0.4, "pop", true], [up - float(lead[0]), key, true], [up, "pop", false]], _steady(6.0))
				var who := "%s, %s %.2f s before the pop" % ["goofy" if goofy else "regular", key, lead[0]]
				# (clockwise from above is +; a turn to the right is clockwise)
				var s := 1.0 if key == "right" else -1.0
				var off := -1
				for i in mini(fr.size(), plain.size()):
					if off < 0 and not fr[i].ride:
						off = i
				check(off > 0, who + ": no jump")
				if off < 0:
					continue
				var ser: Array = []
				for i in mini(fr.size(), plain.size()):
					ser.append(s * wrapf(_turned(fr[i]) - _turned(plain[i]), -180.0, 180.0))
				var most := 0.0
				for i in range(0, off):
					most = maxf(most, -ser[i])
				var air := -180.0
				for i in range(off, mini(off + 16, ser.size())):
					air = maxf(air, ser[i])
				info[who] = "back %.0f deg, as he leaves the ground %+.0f, then %+.0f" % [most, ser[off], air]
				check(most >= float(lead[1]), "%s: the shoulders go back %.1f degrees" % [who, most])
				check(most < 6.0 or air >= -0.5 * most, "%s: a quarter of a second after he has left the ground they are still back by %.0f of %.0f degrees" % [who, -air, most])


## In a turn nobody holds an arm out level: people's higher hand is 65 degrees under its shoulder in the middle, 38 in nine of ten pictures and
## never less than 23 (12 s of four carves, rounds/02/body/levels.py).
func test_no_arm_is_level_in_a_turn() -> void:
	var sim := await make_sim(_floor())
	for goofy: bool in [false, true]:
		for x: float in [1.0, -1.0, 0.55, -0.55]:
			for pause: float in [0.4, 1.7]:
				var fr := _ride(sim, goofy, Vector3(0, 0, 40), F, 6.0, 4.6, [], func(s, inp, t):
					s.push_rest = 9.0
					inp.x = x if t > pause else 0.0)
				var st: Array = fr.filter(func(f): return f.t > pause + 0.35)
				var who := "%s, stick %+.2f from %.1f s on" % ["goofy" if goofy else "regular", x, pause]
				var up := func(f): return maxf(f.rise_l, f.rise_r) > -20.0
				var pc := 100.0 * ST.share(st, up)
				var long := ST.longest(ST.spells(st, up))
				var hi: Array = st.map(func(f): return maxf(f.rise_l, f.rise_r))
				hi.sort()
				info[who] = "higher hand against its shoulder 50, 90, 100 of 100: %.0f %.0f %.0f deg; over -20: %.1f %%, %.2f s" % [hi[hi.size() / 2], hi[int(hi.size() * 0.9)], hi[-1], pc, long]
				check(pc <= 4.0 and long <= 0.15, "%s: a hand higher than 20 degrees under its shoulder for %.1f %% of it, once for %.2f s" % [who, pc, long])
