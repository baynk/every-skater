extends TestCase
## The third blind pairs (rounds/02/pairs_3/verdict.md), street flips: "from crouch to one fixed tuck with the board turning under it, no leg flick, the same shape each time, then down on straight
## legs and bends a beat later". People's legs in 23 tracked flips (tools/anim/flip_people.py; the front knee / the back knee, medians): crouched 77/70 degrees, at the pop 109/130, 0.06 s after it 101/142
## (the back leg is the one that is stretched), 0.12 s after it the feet 0.66 m apart, in the middle 92/61 (the leg that has flicked is the longer one, the other one drawn up under him), at the catch
## 116/106, as the wheels come down 144/137, then down to 105/97.

const A := preload("res://tests/air_audit.gd")
const IDS := ["kickflip", "heelflip", "treflip", "shove", "fs_shove", "laser", "hardflip", "inward"]


func _knee(an: RiderAnimator, s: int) -> float:
	var a: Vector3 = (an.rig.g[RiderRig.LUL if s == 0 else RiderRig.RUL] as Transform3D).origin
	var b: Vector3 = (an.rig.g[RiderRig.LLL if s == 0 else RiderRig.RLL] as Transform3D).origin
	var c: Vector3 = (an.rig.g[RiderRig.LF if s == 0 else RiderRig.RF] as Transform3D).origin
	return rad_to_deg((a - b).angle_to(c - b))


func _fly(id: String, goofy: bool, x: float, hold: float, sim0: SkaterSim, jolt := 1.0) -> Dictionary:
	var sim := SkaterSim.new()
	sim.setup(sim0.wq, sim0.edges)
	sim.goofy = goofy
	sim.reset(Vector3(x, 0, 40), Vector3(0, 0, -1), 6.0, 7)
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	an.set("catch_jolt", jolt)
	var d: Array = A.FLIP_IDS[id]
	var p := 0.4 + hold
	var script := [[0.4, "pop", true], [p, "pop", false], [p + 0.04, "x", float(d[0])], [p + 0.04, "y", float(d[1])], [p + 0.06, "flip", true], [p + 0.18, "flip", false], [p + 0.20, "x", 0.0], [p + 0.20, "y", 0.0]]
	var inp := SimInput.new()
	var k := 0
	var fr: Array = []
	var tp := -1.0
	var tc := -1.0
	var tl := -1.0
	for f in 190:
		var t := f / 60.0
		while k < script.size() and float(script[k][0]) <= t + 1e-6:
			inp.set(script[k][1], script[k][2])
			k += 1
		for i in 2:
			sim.push_rest = 9.0
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
				match e.e:
					"pop":
						tp = t
					"catch":
						tc = t
					"land":
						tl = t
			sim.events.clear()
		an.update(1.0 / 60.0, 1.0)
		var front := 0 if an.facing > 0.0 else 1
		var gx := an.global_transform
		var P := func(j: int) -> Vector3: return gx * (an.rig.g[j] as Transform3D).origin
		var ff: Vector3 = P.call(RiderRig.LF if front == 0 else RiderRig.RF)
		var fb: Vector3 = P.call(RiderRig.RF if front == 0 else RiderRig.LF)
		var sh: float = 0.5 * ((P.call(RiderRig.LUA) as Vector3).y + (P.call(RiderRig.RUA) as Vector3).y)
		fr.append({"t": t, "front": _knee(an, front), "back": _knee(an, 1 - front), "apart": ff.distance_to(fb), "out": absf((an.board_xf.affine_inverse() * ff).x), "way": absf((ff - an.board_xf.origin).x), "hand": maxf((P.call(RiderRig.LH) as Vector3).y, (P.call(RiderRig.RH) as Vector3).y) - sh,
			"side": absf((ff - an.board_xf.origin).dot(Vector3(0, 1, 0).cross(sim.fwd).normalized())), "lies": (ff - an.board_xf.origin).y, "hip": (P.call(RiderRig.HIPS) as Vector3).y, "over": (P.call(RiderRig.HIPS) as Vector3).y - an.board_xf.origin.y, "nod": rad_to_deg(asin(clampf((P.call(RiderRig.NECK) as Vector3).y - (P.call(RiderRig.HIPS) as Vector3).y, -0.6, 0.6) / maxf((P.call(RiderRig.NECK) as Vector3).distance_to(P.call(RiderRig.HIPS)), 0.1))), "df": (an.board_xf.affine_inverse() * ff).y, "db": (an.board_xf.affine_inverse() * fb).y, "offf": ff.distance_to(an.board_xf * Vector3(0, 0, -0.20)), "offb": fb.distance_to(an.board_xf * Vector3(0, 0, 0.20)), "up": an.board_xf.basis.y.normalized().y, "phase": sim.flip_phase if sim.flip_id != "" else -1.0, "st": sim.state})
		if tl > 0.0 and t > tl + 0.45:
			break
		if sim.state == SkaterSim.S.BAIL:
			break
	an.queue_free()
	return {"fr": fr, "tp": tp, "tc": tc, "tl": tl, "goofy": goofy}


static func _at(fr: Array, t: float) -> Dictionary:
	var b: Dictionary = fr[0]
	for f: Dictionary in fr:
		if absf(float(f.t) - t) < absf(float(b.t) - t):
			b = f
	return b


func test_a_flip_is_done_with_the_legs() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	var sim := await make_sim(k)
	var shapes: Array = []
	var low: Array = []
	for i in 16:
		var id: String = IDS[i % IDS.size()]
		var o := _fly(id, i % 2 == 1, 0.37 * i, 0.36 if i < 8 else 0.20, sim)
		var nm := "%s%s%s" % [id, " goofy" if o.goofy else "", "" if i < 8 else " short"]
		check(o.tp > 0.0 and o.tl > 0.0, "%s: he does not come down" % nm)
		if o.tp < 0.0 or o.tl < 0.0:
			continue
		var fr: Array = o.fr
		var crouch := 999.0
		var snap := 0.0
		for f: Dictionary in fr:
			if float(f.t) > o.tp - 0.16 and float(f.t) <= o.tp + 0.01:
				crouch = minf(crouch, 0.5 * (float(f.front) + float(f.back)))
			if float(f.t) >= o.tp - 0.02 and float(f.t) <= o.tp + 0.10:
				snap = maxf(snap, float(f.back))
		var apart := 0.0
		var out := 0.0
		var mid := 0.0
		var leg := 0.0
		var most := 0.0
		var n := 0
		for f: Dictionary in fr:
			var u: float = (float(f.t) - o.tp) / (o.tl - o.tp)
			if u > 0.10 and u < 0.55:
				apart = maxf(apart, float(f.apart))
				out = maxf(out, float(f.way))
			if u > 0.22 and u < 0.62:
				mid += float(f.front) - float(f.back)
				leg += float(f.front)
				most = maxf(most, absf(float(f.front) - float(f.back)))
				n += 1
		mid /= maxi(n, 1)
		leg /= maxi(n, 1)
		var c := _at(fr, o.tc) if o.tc > 0.0 else {}
		var td := _at(fr, o.tl)
		var lowest := 999.0
		var lt := 0.0
		for f: Dictionary in fr:
			if float(f.t) >= o.tl and float(f.t) < o.tl + 0.40 and 0.5 * (float(f.front) + float(f.back)) < lowest:
				lowest = 0.5 * (float(f.front) + float(f.back))
				lt = float(f.t) - o.tl
		info[nm] = "air %.2f s; crouched %.0f; pop %.0f/%.0f, the back knee up to %.0f; feet apart %.2f m, the front one %.2f m off to a side; middle: front %.0f, longer than the back one by %.0f (most %.0f apart); catch %s; down %.0f/%.0f, lowest %.0f after %.2f s; hands at the pop %+.2f, 0.1 s later %+.2f" % [o.tl - o.tp, crouch, _at(fr, o.tp).front, _at(fr, o.tp).back, snap, apart, out, leg, mid, most, "%.0f/%.0f %.2f s before" % [c.front, c.back, o.tl - o.tc] if not c.is_empty() else "none", td.front, td.back, lowest, lt, _at(fr, o.tp).hand, _at(fr, o.tp + 0.1).hand]
		if i < 8:
			check(crouch <= 88.0, "%s: loads no lower than %.0f degrees (people 74)" % [nm, crouch])
		check(snap >= 118.0, "%s: the back leg is not stretched as he snaps it, %.0f (people 142, 130 at the pop; here the board leaves the ground 0.03 s after the key)" % [nm, snap])
		if id in ["kickflip", "heelflip", "treflip", "laser"]:
			check(most >= 25.0, "%s: no leg that has flicked: the front knee never more than %.0f degrees straighter than the back one (people 31 in the middle)" % [nm, most])
			check(apart >= 0.50, "%s: the feet are no more than %.2f m apart (people 0.66)" % [nm, apart])
		if o.tc > 0.0:
			check(0.5 * (float(c.front) + float(c.back)) <= 128.0, "%s: he catches it on straight legs, %.0f (people 111)" % [nm, 0.5 * (float(c.front) + float(c.back))])
		if i < 8:
			shapes.append([nm, _at(fr, lerpf(o.tp, o.tl, 0.45))])


## ... and people's arms go up with the pop (tools/anim/arms_thrown.py, 53 arms in jumps on the flat: the hand is 0.43 m under the shoulder before it and at its highest 0.02 to 0.35 s after it, 0.15 to 0.17 m
## over the shoulder in the middle, one in ten under -0.02 (the front one) and -0.09 (the back one); half way it is 0.2 m under it again): "flips rise without a snap", "the arms open late".
func test_the_arms_are_thrown_up_with_the_pop() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	var sim := await make_sim(k)
	var tops: Array = []
	for i in 16:
		var id: String = IDS[i % IDS.size()]
		var o := _fly(id, i % 2 == 1, 0.37 * i, 0.36 if i < 8 else 0.20, sim)
		var nm := "%s%s%s" % [id, " goofy" if o.goofy else "", "" if i < 8 else " short"]
		if o.tp < 0.0 or o.tl < 0.0:
			check(false, "%s: he does not come down" % nm)
			continue
		var top := -9.0
		var at := 0.0
		for f: Dictionary in o.fr:
			if float(f.t) >= o.tp - 0.05 and float(f.t) <= o.tp + 0.36 and float(f.hand) > top:
				top = f.hand
				at = float(f.t) - o.tp
		var late := float(_at(o.fr, o.tl).hand)
		info[nm] = "the higher hand %+.2f m over the shoulders %.2f s after the pop; as the wheels come down %+.2f" % [top, at, late]
		tops.append(top)
		check(top >= -0.09, "%s: no hand is higher than %+.2f m over the shoulders (people +0.16, one in ten -0.09)" % [nm, top])
		check(top <= 0.34, "%s: a hand goes up to %+.2f m (people nine in ten 0.33)" % [nm, top])
		check(at <= 0.30, "%s: they are up only %.2f s after the pop" % [nm, at])
		check(late <= top - 0.05, "%s: they do not come down for the ground (%+.2f, then %+.2f)" % [nm, top, late])
	tops.sort()
	check(tops.size() > 8 and float(tops[tops.size() / 2]) >= 0.0, "in the middle the higher hand comes to %+.2f m (people +0.16)" % (tops[tops.size() / 2] if tops.size() > 0 else -9.0))


## Three judges of the flips (rounds/02/flips_judges_1): "he unfolds in the air from 0.45 and is at his tallest and straightest as the wheels meet the ground, taller than he rode in, then sinks a hand's width
## slowly": wanted knees and hips bent at the touch, shorter than he rode in, going on sinking hard in the first 0.10 s, the chest a beat later. (People's knees at the touch of 23 flips: 140, and 105 and 97 at
## the lowest; the one thing of theirs that is not followed. What he may not be under is 108, t25.)
func test_he_comes_down_bent_and_goes_on_down() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	var sim := await make_sim(k)
	for i in 16:
		var id: String = IDS[i % IDS.size()]
		var o := _fly(id, i % 2 == 1, 0.37 * i, 0.36 if i < 8 else 0.20, sim)
		var nm := "%s%s%s" % [id, " goofy" if o.goofy else "", "" if i < 8 else " short"]
		if o.tp < 0.0 or o.tl < 0.0:
			check(false, "%s: he does not come down" % nm)
			continue
		var fr: Array = o.fr
		var ride := _at(fr, 0.36)
		var td := _at(fr, o.tl)
		var tall := -9.0
		for f: Dictionary in fr:
			if float(f.t) >= o.tl - 0.16 and float(f.t) <= o.tl + 0.005:
				tall = maxf(tall, f.over)
		var early := 0.5 * (float(_at(fr, o.tl - 0.10).front) + float(_at(fr, o.tl - 0.10).back))
		var sunk := float(td.over) - float(_at(fr, o.tl + 0.10).over)
		var low := 9.0
		var low_t := 0.0
		var nod := 99.0
		var nod_t := 0.0
		for f: Dictionary in fr:
			if float(f.t) >= o.tl and float(f.t) <= o.tl + 0.44:
				if float(f.over) < low:
					low = f.over
					low_t = float(f.t) - o.tl
				if float(f.nod) < nod:
					nod = f.nod
					nod_t = float(f.t) - o.tl
		info[nm] = "rides %.2f m over the board; %.2f at the most in the last 0.16 s, %.2f as the wheels touch, knees %.0f (%.0f 0.1 s before); %.2f m down after 0.10 s, lowest %.2f after %.2f s; the trunk %.0f deg from level at the touch, %.0f at the least after %.2f s" % [ride.over, tall, td.over, 0.5 * (float(td.front) + float(td.back)), early, sunk, low, low_t, td.nod, nod, nod_t]
		check(tall <= float(ride.over) + 0.02, "%s: he comes down %.2f m taller than he rode (%.2f)" % [nm, tall - float(ride.over), ride.over])
		check(0.5 * (float(td.front) + float(td.back)) <= 116.0, "%s: he comes down on straight legs, %.0f" % [nm, 0.5 * (float(td.front) + float(td.back))])
		check(early <= 104.0, "%s: he stands on his board in the air, knees %.0f 0.1 s before the touch (people 102, work/tricks2/touch_people.py)" % [nm, early])
		# (the hit: the second judges of the flips, "in the first tenth of a second; lowest by 0.68")
		check(sunk >= 0.16, "%s: he goes down %.2f m in the first tenth of a second (0.16 and more: what falls goes 0.29)" % [nm, sunk])
		check(low_t <= 0.21, "%s: lowest only %.2f s after the touch" % [nm, low_t])
		check(float(_at(fr, o.tl + 0.42).over) >= low + 0.06, "%s: 0.42 s after it he is still down" % nm)
		check(sunk >= 0.10, "%s: he goes down %.2f m in the first tenth of a second" % [nm, sunk])
		check(low <= float(td.over) - 0.15, "%s: he sinks %.2f m in all" % [nm, float(td.over) - low])
		# (the hips do most of it in the first tenth of a second: a beat later is after that)
		check(nod_t >= 0.12, "%s: the chest is down %.2f s after the touch already, the hips %.2f" % [nm, nod_t, low_t])


## "The catch is a cut: from on edge to flat with both shoes on it in one 0.05 s" (the same judges): the back foot has it first, the front one is on it a beat later.
func test_the_back_foot_catches_first() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	var sim := await make_sim(k)
	for i in 8:
		var o := _fly(IDS[i], i % 2 == 1, 0.37 * i, 0.36, sim)
		var nm := "%s%s" % [IDS[i], " goofy" if o.goofy else ""]
		if o.tc < 0.0 or o.tl < 0.0:
			check(false, "%s: no catch" % nm)
			continue
		var on := [-1.0, -1.0]
		for f: Dictionary in o.fr:
			if float(f.t) < o.tc - 0.10 or float(f.t) > o.tc + 0.14:
				continue
			for q in 2:
				# (from when on it stays: the board comes by under it once more as it rolls)
				if absf(float(f["df" if q == 0 else "db"]) - 0.20) >= 0.012 or float(f.up) < 0.9:
					on[q] = -1.0
				elif on[q] < 0.0:
					on[q] = float(f.t)
		info[nm] = "the back foot is on it %.3f s from the catch, the front one %.3f; %.2f s before the ground" % [on[1] - o.tc, on[0] - o.tc, o.tl - o.tc]
		check(on[0] > 0.0 and on[1] > 0.0, "%s: a foot never is on it" % nm)
		check(on[0] - on[1] >= 0.030 and on[0] - on[1] <= 0.11, "%s: the front foot is on it %.3f s after the back one (0.03 to 0.05 wanted)" % [nm, on[0] - on[1]])


## "Full kick at 0.20-0.25, knee drawn in at 0.30, shoe over the front bolts at 0.35 waiting for the board, contact at 0.40, from above" (the third judges of the flips; a treflip's board is caught 0.1 s later and
## so is all of that).
func test_the_flicking_foot_is_out_and_comes_down_on_it() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	var sim := await make_sim(k)
	for i in 12:
		var id: String = ["kickflip", "heelflip", "treflip", "laser", "hardflip", "inward"][i % 6]
		var o := _fly(id, i >= 6, 0.37 * i, 0.36, sim)
		var nm := "%s%s" % [id, " goofy" if o.goofy else ""]
		if o.tc < 0.0:
			check(false, "%s: no catch" % nm)
			continue
		var out := 0.0
		var out_t := 0.0
		for f: Dictionary in o.fr:
			if float(f.t) > o.tp + 0.08 and float(f.t) < o.tc - 0.05 and float(f.way) > out:
				out = f.way
				out_t = float(f.t) - o.tp
		var b4 := _at(o.fr, o.tc - 0.05)
		var b8 := _at(o.fr, o.tp + (0.29 if id in ["treflip", "laser"] else 0.25))
		info[nm] = "the front foot is furthest out, %.2f m, %.2f s after the pop (%.2f before the catch), %.2f m out %.2f s after it; 0.05 s before the catch %.2f m to a side and %.2f m over the board's middle" % [out, out_t, o.tc - o.tp - out_t, b8.way, float(b8.t) - o.tp, b4.side, b4.lies]
		# (and it is out as long as it was in what the judges liked: 0.84 of it and more; a heelflip's 0.52 to 0.57)
		check(float(b8.way) >= (0.50 if id == "heelflip" else 0.80) * out, "%s: it is on its way back before the board has turned (%.2f of %.2f m)" % [nm, b8.way, out])
		check(float(b4.side) <= 0.16, "%s: 0.05 s before the catch the front foot is %.2f m beside the board" % [nm, b4.side])
		check(float(b4.lies) >= 0.20, "%s: ... and %.2f m over its middle (0.20 is the ankle of a shoe that stands on it)" % [nm, b4.lies])


## "The catch as an event: the board stops against the shoe, arms and chest answer" (the second judges of the flips). What it does is told by a jump with it beside the same one without.
func test_the_catch_is_felt() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	var sim := await make_sim(k)
	for id: String in ["kickflip", "heelflip", "shove"]:
		var a := _fly(id, false, 0.8, 0.36, sim, 0.0)
		var b := _fly(id, false, 0.8, 0.36, sim, 1.0)
		if a.tc < 0.0 or b.tc < 0.0:
			check(false, "%s: no catch" % id)
			continue
		var most := {"nod": 0.0, "hand": 0.0, "over": 0.0}
		for i in mini(a.fr.size(), b.fr.size()):
			var t: float = float(b.fr[i].t) - float(b.tc)
			if t > 0.03 and t < 0.16 and float(b.fr[i].t) < float(b.tl) - 0.02:
				for q: String in most:
					most[q] = maxf(most[q], (float(b.fr[i][q]) - float(a.fr[i][q])) * (1.0 if q == "over" else -1.0))
		var left := absf(float(_at(a.fr, a.tl).over) - float(_at(b.fr, b.tl).over))
		info[id] = "with the front foot's stamp the board goes %.3f m down, the trunk nods %.1f deg, the higher hand drops %.3f m; %.3f m of it are left as the wheels touch" % [most.over, most.nod, most.hand, left]
		check(most.over >= 0.008, "%s: the board does not give under the foot, %.3f m" % [id, most.over])
		check(most.nod >= 2.0, "%s: the chest does not feel it, %.1f degrees" % [id, most.nod])
		check(most.hand >= 0.015, "%s: nor do the hands, %.3f m" % [id, most.hand])
		check(left <= 0.012, "%s: %.3f m of it are left as the wheels touch" % [id, left])
