extends TestCase
## Ryan (Nov 27): "The only issue is the guy looks a little bit weird as he rides with his arms up in the air for some reason ... just him riding around
## with his arms floating up just looks awkward. I just don't think that people really skate like that." So in all plain riding: arms down.
## Measured as of people (tools/anim/arms_people.py, 61 s of them): a hand is up when its wrist is higher than the waist (0.30 of the way from the hip joints
## to the neck: between the navel, 0.25, and the elbow of an arm that hangs, 0.34), an arm is off the trunk when shoulder to elbow is more than 35 degrees
## away from the trunk. The limits: people's share plus a quarter; the longest time of one hand: nine of ten of their pieces (where nine of ten have none at
## all, their longest). PEOPLE: [the higher hand up %, an arm off %, one hand up at the longest s].
##   rolling before anything is done (12 pieces, 11 s)   1.0   8.6  0.13
##   carving (4, 12 s)                                   8.5  15.0  0.54
##   pushing (7, 8.5 s)                                 29.6  66.8  0.44
##   the run-up, the roll-in (17, 15 s)                 24.0  46.5  0.58
##   rolling away from a trick (20, 14 s)               40.4  58.3  0.61
## What is plain: rolling, between pushes half a second after the foot is back, braking, waiting, up a bank and down it, and rolling away from a landing from
## eight tenths of a second after it on, have the first of these (who waits stands as who rolls does).

const ST := preload("res://tests/stance.gd")
const F := Vector3(0, 0, -1)
const WAIST := 0.30
const OFF := 35.0
const ROLL := [1.0, 8.6, 0.13]
const CARVE := [8.5, 15.0, 0.54]
const PUSH := [29.6, 66.8, 0.44]
const READY := [24.0, 46.5, 0.58]
const AFTER := [40.4, 58.3, 0.61]


func _place() -> TestKit:
	var k := TestKit.new(holder)
	k.plane("concrete", -200, -500, 200, 80)
	k.bank("concrete", Vector3(40, 0, 0), Vector3(0, 0, -1), 8.0, 2.0, 25.0, 60.0)
	k.box("granite", Vector3(17, 0, 0), Vector3(23, 0.6, 30), false)
	return k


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
	var pushed := 9.0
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
		pushed = 0.0 if sim.push_t >= 0.0 or an.push_w > 0.25 else pushed + 1.0 / 60.0
		var d := ST.take(an, sim, t)
		var P: Dictionary = d.joints
		var lv := (an.global_transform.basis.inverse() * Vector3.UP).normalized()
		var pel: Vector3 = (P.hip_l + P.hip_r) * 0.5
		var tr: Vector3 = P.neck - pel
		d.up = [(P.wri_l - pel - tr * WAIST).dot(lv), (P.wri_r - pel - tr * WAIST).dot(lv)]
		d.off = [rad_to_deg((P.elb_l - P.sho_l).angle_to(-tr)), rad_to_deg((P.elb_r - P.sho_r).angle_to(-tr))]
		var mid: Vector3 = (P.sho_l + P.sho_r) * 0.5
		var cb_ := ST._frame(tr.normalized(), P.sho_r - P.sho_l)
		d.wc = [cb_.inverse() * (P.wri_l - mid), cb_.inverse() * (P.wri_r - mid)]
		d.trunk_l = tr.length()
		d.line = [ST._seg(P.wri_l, pel, P.neck), ST._seg(P.wri_r, pel, P.neck)]
		d.side = [absf((P.wri_l - P.sho_l).dot(_across(an, sim))), absf((P.wri_r - P.sho_r).dot(_across(an, sim)))]
		d.on = sim.state == SkaterSim.S.RIDE and not sim.loading and sim.pop_wait < 0.0
		d.pushed = pushed
		d.landed = sim.since_land
		d.level = lv
		out.append(d)
	holder.remove_child(an)
	an.free()
	return out


## Level, across the way he goes (rider space).
func _across(an: RiderAnimator, sim: SkaterSim) -> Vector3:
	var go := sim.vel
	go.y = 0.0
	go = go.normalized() if go.length() > 0.5 else Vector3(sim.fwd.x, 0, sim.fwd.z).normalized()
	return (an.global_transform.basis.inverse() * go.cross(Vector3.UP)).normalized()


## What lives of the arms (tools/anim/arms_people.py, life): the elbow in the middle, how far it opens and closes within 0.7 s, how far a hand goes within it
## (in the chest), how high the higher hand is (over the waist, his trunk = 1), how far a hand is from the line of the trunk, and how much the two differ in height:
## each the middle of all of it.
func _life(fr: Array) -> Dictionary:
	var n := int(round(0.7 * 60.0))
	var rg: Array = []
	var tr: Array = []
	for i in 2:
		var el: Array = ST._smooth(fr.map(func(f): return Vector3(f.elb_l if i == 0 else f.elb_r, 0, 0)))
		var ws: Array = ST._smooth(fr.map(func(f): return f.wc[i]))
		for q in range(0, fr.size() - n, 3):
			# (frames one after the other)
			if float(fr[q + n].t) - float(fr[q].t) > 0.75:
				continue
			var lo := 999.0
			var hi := 0.0
			var far := 0.0
			for a in range(q, q + n + 1, 2):
				lo = minf(lo, (el[a] as Vector3).x)
				hi = maxf(hi, (el[a] as Vector3).x)
				for c in range(a + 2, q + n + 1, 2):
					far = maxf(far, (ws[a] as Vector3).distance_to(ws[c]))
			rg.append(hi - lo)
			tr.append(far)
	var mid := func(v: Array) -> float:
		v.sort()
		return float(v[v.size() / 2]) if not v.is_empty() else -1.0
	var el2: Array = []
	var line: Array = []
	for f: Dictionary in fr:
		el2.append_array([f.elb_l, f.elb_r])
		line.append_array([f.line[0], f.line[1]])
	return {"elbow": mid.call(el2), "range": mid.call(rg), "travel": mid.call(tr), "high": mid.call(fr.map(func(f): return maxf(f.up[0], f.up[1]) / f.trunk_l)), "line": mid.call(line),
		"differ": mid.call(fr.map(func(f): return absf(f.up[0] - f.up[1])))}


## `lim`: least and most of each.
func _lives(who: String, fr: Array, lim: Dictionary) -> void:
	fr = fr.filter(func(f): return f.on)
	var o := _life(fr)
	var lead := 0.0
	for f: Dictionary in fr:
		lead += (f.up[0] - f.up[1]) / fr.size()
	info[who + ", left over right"] = "%.3f m; elbows left %.0f right %.0f" % [lead, fr.map(func(f): return f.elb_l).reduce(func(a, b): return a + b, 0.0) / fr.size(), fr.map(func(f): return f.elb_r).reduce(func(a, b): return a + b, 0.0) / fr.size()]
	info[who + ", alive"] = "elbow %.0f deg, %.0f within 0.7 s; a hand goes %.2f m; the higher %.2f trunks over the waist; %.2f m off the trunk's line; they differ by %.2f m" % [o.elbow, o.range, o.travel, o.high, o.line, o.differ]
	for k: String in lim:
		check(float(o[k]) >= float(lim[k][0]) and float(o[k]) <= float(lim[k][1]), "%s: %s %.2f (%.2f to %.2f)" % [who, k, o[k], lim[k][0], lim[k][1]])


# three judges of Nov 27: "the arms hang in the right place but verge on dead". People, the middle: rolling at their ease elbow 144, 13 degrees and 0.10 m within 0.7 s, the
# higher hand 0.36 trunks under the waist, 0.26 m off the line, 0.05 m apart in height; all rolling 140, 17, 0.16, 0.29, 0.31, 0.08; carving 156, 18, 0.12, 0.34, 0.30, 0.08;
# pushing 112, 40, 0.31, 0.12, 0.34, 0.12. Ours from the easiest people's middle (0.052 m between the
# two hands, so nine tenths of it: 0.046) to a half over the liveliest's (the line: to where
# nine of ten of theirs are: 0.40 to 0.48)
const LIVE_ROLL := {"elbow": [132.0, 150.0], "range": [13.0, 26.0], "travel": [0.10, 0.24], "high": [-0.42, -0.24], "line": [0.25, 0.42], "differ": [0.046, 0.16]}
const LIVE_CARVE := {"elbow": [132.0, 162.0], "range": [13.0, 28.0], "travel": [0.10, 0.24], "high": [-0.40, -0.18], "line": [0.26, 0.45], "differ": [0.046, 0.18]}
const LIVE_PUSH := {"elbow": [100.0, 130.0], "range": [24.0, 60.0], "travel": [0.20, 0.45], "high": [-0.34, 0.0], "line": [0.25, 0.48], "differ": [0.06, 0.25]}


func _long(fr: Array, side: int) -> float:
	var best := 0
	var run := 0
	var last := -1.0
	for f: Dictionary in fr:
		run = run + 1 if f.up[side] > 0.0 and (last < 0.0 or f.t - last < 0.02) else (1 if f.up[side] > 0.0 else 0)
		last = f.t
		best = maxi(best, run)
	return best / 60.0


func _down(who: String, fr: Array, lim: Array) -> void:
	fr = fr.filter(func(f): return f.on)
	if fr.size() < 20:
		check(false, "%s: only %d pictures" % [who, fr.size()])
		return
	var up := 100.0 * ST.share(fr, func(f): return maxf(f.up[0], f.up[1]) > 0.0)
	var off := 100.0 * ST.share(fr, func(f): return maxf(f.off[0], f.off[1]) > OFF)
	var long := maxf(_long(fr, 0), _long(fr, 1))
	var hi: Array = fr.map(func(f): return maxf(f.up[0], f.up[1]))
	hi.sort()
	var of: Array = fr.map(func(f): return maxf(f.off[0], f.off[1]))
	of.sort()
	var elb: Array = fr.map(func(f): return minf(f.elb_l, f.elb_r))
	elb.sort()
	info[who] = "%.1f s: a hand up %.1f %%, one for %.2f s at the longest; an arm off %.1f %%; the higher hand %.2f %.2f m over the waist, an arm %.0f %.0f deg off (50, 97 of 100), the elbow more bent %.0f" % [fr.size() / 60.0, up, long, off, hi[hi.size() / 2], hi[hi.size() * 97 / 100], of[of.size() / 2], of[of.size() * 97 / 100], elb[elb.size() / 2]]
	check(up <= float(lim[0]) * 1.25, "%s: a hand is above the waist %.1f %% of the time (people %.1f)" % [who, up, lim[0]])
	check(off <= float(lim[1]) * 1.25, "%s: an upper arm is more than 35 degrees off the trunk %.1f %% of the time (people %.1f)" % [who, off, lim[1]])
	check(long <= float(lim[2]) + 0.001, "%s: one hand is above the waist for %.2f s (people %.2f)" % [who, long, lim[2]])
	# (down, and not dead straight: an elbow that gives)
	check(elb[elb.size() / 2] < 172.0, "%s: arms like sticks (%.0f)" % [who, elb[elb.size() / 2]])


func _steady(v: float) -> Callable:
	return func(s: SkaterSim, _i, _t):
		s.push_rest = 9.0
		if s.state == SkaterSim.S.RIDE and s.vel.length() > 0.1:
			s.vel = s.vel.normalized() * v


func test_rolling() -> void:
	var sim := await make_sim(_place())
	for goofy: bool in [false, true]:
		var w := "goofy" if goofy else "regular"
		for v: float in [3.0, 6.0, 9.0]:
			var fr := _ride(sim, goofy, Vector3(0, 0, 40), F, v, 11.0, [], _steady(v)).slice(40)
			_down("rolling at %.0f m/s, %s" % [v, w], fr, ROLL)
			_lives("rolling at %.0f m/s, %s" % [v, w], fr, LIVE_ROLL)


## A swing with a push, and down again within half a second.
func test_pushing() -> void:
	var sim := await make_sim(_place())
	for goofy: bool in [false, true]:
		var w := "goofy" if goofy else "regular"
		for q: Array in [["as it comes", 2.0, []], ["pushing on", 4.0, [[0.2, "push", true]]], ["one push", 3.0, [[0.6, "push", true], [0.9, "push", false]]]]:
			var fr := _ride(sim, goofy, Vector3(0, 0, 40), F, q[1], 11.0, q[2]).slice(40)
			_down("%s: the pushes, %s" % [q[0], w], fr.filter(func(f): return f.pushed < 0.5), PUSH)
			if q[0] == "pushing on":
				_lives("pushing on, " + w, fr, LIVE_PUSH)
				# (and not out to the side: people's hands 0.10 m to the side of the shoulder in the middle, 0.24 in nine of ten, 0.36 at the most)
				var sd: Array = []
				for f: Dictionary in fr:
					sd.append_array([f.side[0], f.side[1]])
				sd.sort()
				info["pushing on, %s, to the side" % w] = "%.2f %.2f %.2f m (50, 90, 97 of 100)" % [sd[sd.size() / 2], sd[sd.size() * 9 / 10], sd[sd.size() * 97 / 100]]
				check(float(sd[sd.size() * 9 / 10]) <= 0.24 * 1.25 and float(sd[sd.size() * 97 / 100]) <= 0.36, "pushing on, %s: hands %.2f m to the side (97 of 100: %.2f)" % [w, sd[sd.size() * 9 / 10], sd[sd.size() * 97 / 100]])
			var rest := fr.filter(func(f): return f.pushed >= 0.5)
			if rest.size() > 40:
				_down("%s: between them, %s" % [q[0], w], rest, ROLL)


func test_carving() -> void:
	var sim := await make_sim(_place())
	for goofy: bool in [false, true]:
		var w := "goofy" if goofy else "regular"
		for v: float in [4.0, 6.5]:
			for x: float in [0.5, 1.0]:
				var fr := _ride(sim, goofy, Vector3(0, 0, 40), F, v, 11.0, [[0.4, "x", x], [2.6, "x", -x], [5.2, "x", x], [7.4, "x", -x], [9.6, "x", 0.0]], _steady(v)).slice(40)
				_down("carving at %.1f m/s, stick %.1f, %s" % [v, x, w], fr, CARVE)
				_lives("carving at %.1f m/s, stick %.1f, %s" % [v, x, w], fr, LIVE_CARVE)


func test_braking_and_waiting() -> void:
	var sim := await make_sim(_place())
	for goofy: bool in [false, true]:
		var w := "goofy" if goofy else "regular"
		var fr := _ride(sim, goofy, Vector3(0, 0, 40), F, 5.0, 14.0, [[0.5, "y", -1.0]])
		_down("braking, " + w, fr.filter(func(f): return f.t > 0.6 and f.speed > 0.4), READY)
		_down("waiting, " + w, fr.filter(func(f): return f.t > 5.0 and f.speed < 0.3), ROLL)


func test_a_bank() -> void:
	var sim := await make_sim(_place())
	for goofy: bool in [false, true]:
		var w := "goofy" if goofy else "regular"
		var up := _ride(sim, goofy, Vector3(40, 0, 8), F, 7.0, 3.4, [], func(s, _i, _t): s.push_rest = 9.0).slice(30)
		_down("to a bank and up it, " + w, up.filter(func(f): return f.pos.z > -6.5), READY)
		var dn := _ride(sim, goofy, Vector3(40, 2.0, -10), -F, 3.0, 4.5, [], func(s, _i, _t): s.push_rest = 9.0).slice(30)
		_down("down a bank and away, " + w, dn, READY)
		_lives("down a bank and away, " + w, dn, LIVE_ROLL)


func test_away_from_a_landing() -> void:
	var sim := await make_sim(_place())
	for goofy: bool in [false, true]:
		var w := "goofy" if goofy else "regular"
		for q: Array in [["an ollie", Vector3(0, 0, 40), [[0.4, "pop", true], [0.7, "pop", false]]], ["a drop of 0.6 m", Vector3(20, 0.6, 12), []]]:
			var fr := _ride(sim, goofy, q[1], F, 6.0, 6.0, q[2], func(s, _i, _t): s.push_rest = 9.0)
			var first := -1.0
			for f in fr:
				if f.t > 0.8 and f.landed < 0.1:
					first = f.t
			check(first > 0.0, q[0] + ": no landing")
			_down("the 0.8 s after %s, %s" % [q[0], w], fr.filter(func(f): return f.t >= first and f.t < first + 0.8), AFTER)
			_down("on from %s, %s" % [q[0], w], fr.filter(func(f): return f.t >= first + 0.8 and f.t < first + 4.0), ROLL)
