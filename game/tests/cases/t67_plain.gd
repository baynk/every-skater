extends TestCase
## Plain skating, nothing done: what the critic of round 2 asks before he calls it a person (rounds/02/critic/verdict.md, sections 3 and 9, number
## 2: "The body between tricks: front arm held out for seconds (even standing 8 s), straight knees, one push, a frozen crouch, arched back on
## walls ... nothing between the tricks feels like weight"). His own "fixed when", as he gave it, and what tracked people do by the same measure
## (rounds/02/body/plain.py: a wrist within 8 cm of one place of the chest for 0.4 to 1.0 s at the longest, 2 to 3 s in three pieces of people who
## roll at their ease; the hand under the breastbone 90 to 100 % of the time; knees 21, 38, 56 degrees within 2 s rolling, carving, pushing).

const ST := preload("res://tests/stance.gd")
const F := Vector3(0, 0, -1)
const PLACE := 0.08
const PLACE_T := 1.0
const UNDER := 80.0
const KNEE := 15.0


func _floor() -> TestKit:
	var k := TestKit.new(holder)
	k.plane("concrete", -200, -500, 200, 80)
	return k


func _ride(sim: SkaterSim, goofy: bool, speed: float, secs: float, script: Array, each := Callable(), at := Vector3(0, 0, 40), dir := F, seed := 7) -> Array:
	sim.goofy = goofy
	sim.reset(at, dir, speed, seed)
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
		var P: Dictionary = d.joints
		var pel: Vector3 = (P.hip_l + P.hip_r) * 0.5
		var up: Vector3 = (P.neck - pel).normalized()
		var cb := ST._frame(up, P.sho_r - P.sho_l)
		var mid: Vector3 = (P.sho_l + P.sho_r) * 0.5
		d.w = [cb.inverse() * (P.wri_l - mid), cb.inverse() * (P.wri_r - mid)]
		var bone: Vector3 = pel + (P.neck - pel) * 0.62
		var lv := (an.global_transform.basis.inverse() * Vector3.UP).normalized()
		var front: String = "wri_l" if sim.left_foot_front() else "wri_r"
		d.under = (P[front] - bone).dot(lv) < 0.0
		d.knee = [d.knee_l, d.knee_r]
		d.load = sim.loading
		var bx: Transform3D = an.board.transform
		d.head_b = bx.affine_inverse() * (P.head as Vector3)
		d.ft = [an.ft[0], an.ft[1]]
		d.look = an.qd * Vector3.BACK
		out.append(d)
	holder.remove_child(an)
	an.free()
	return out


func _steady(v: float) -> Callable:
	return func(s: SkaterSim, _i, _t):
		s.push_rest = 9.0
		if s.state == SkaterSim.S.RIDE and s.vel.length() > 0.1:
			s.vel = s.vel.normalized() * v


## The longest time a wrist stays at one place (seconds, at), in the chest: within PLACE of the middle of where it was.
func _stays(fr: Array, side: int) -> Array:
	var best := 0.0
	var at := 0.0
	var i := 0
	while i < fr.size():
		var lo: Vector3 = fr[i].w[side]
		var hi := lo
		var j := i
		while j + 1 < fr.size():
			var l2 := lo.min(fr[j + 1].w[side])
			var h2 := hi.max(fr[j + 1].w[side])
			if (h2 - l2).length() * 0.5 > PLACE:
				break
			lo = l2
			hi = h2
			j += 1
		if (j - i + 1) / 60.0 > best:
			best = (j - i + 1) / 60.0
			at = fr[i].t
		i += 2
	return [best, at]


## The least that the knees go within 2 s, and when: the knee that goes further.
func _knees(fr: Array) -> Array:
	var least := 999.0
	var at := 0.0
	for i in range(0, fr.size() - 120, 6):
		var m := 0.0
		for s in 2:
			var lo := 999.0
			var hi := 0.0
			for j in range(i, i + 120, 2):
				lo = minf(lo, fr[j].knee[s])
				hi = maxf(hi, fr[j].knee[s])
			m = maxf(m, hi - lo)
		if m < least:
			least = m
			at = fr[i].t
	return [least, at]


func _plain(who: String, fr: Array, still := false) -> void:
	var l := _stays(fr, 0)
	var r := _stays(fr, 1)
	var under := 100.0 * ST.share(fr, func(f): return f.under)
	var k := _knees(fr)
	info[who] = "a wrist at one place for %.2f s (left, at %.1f), %.2f s (right, at %.1f); the front hand under the breastbone %.0f %%; knees at least %.0f deg within 2 s (at %.1f)" % [l[0], l[1], r[0], r[1], under, k[0], k[1]]
	# (the critic asks for one second, of an arm that was held out. Arms that hang, as Ryan wants them, stay a little longer: tracked people who roll at their ease
	# have a wrist within 8 cm of one place for 2.08 s at the longest, in a carve for 3.0, in a push for 0.7: rounds/02/body/plain.py)
	# (their pieces of rolling are 2.4 and 2.7 s long and end there; the carve is 5.3 s: so 3.0 s)
	# (who stands shifts and reaches about as well: nobody filmed has a hand at one place for longer)
	var most := PLACE_T if who.begins_with("pushing") else 3.0
	check(l[0] <= most and r[0] <= most, "%s: a wrist within 8 cm of one place for %.2f s (at %.1f)" % [who, maxf(l[0], r[0]), l[1] if l[0] > r[0] else r[1]])
	check(under >= UNDER, "%s: the front hand is under the breastbone %.0f %% of the time" % [who, under])
	# (his ten seconds are ten seconds of rolling: who waits stands on straight legs, and shifts: the hips, below)
	check(still or k[0] >= KNEE, "%s: the knees go only %.0f degrees within 2 s (at %.1f s)" % [who, k[0], k[1]])


## Ten seconds of rolling, slow and fast, and as it is played (a push, a turn, a push).
func test_rolling() -> void:
	var sim := await make_sim(_floor())
	for goofy: bool in [false, true]:
		var w := "goofy" if goofy else "regular"
		_plain("rolling at 3 m/s, " + w, _ride(sim, goofy, 3.0, 11.0, [], _steady(3.0)).slice(40))
		_plain("rolling at 6 m/s, " + w, _ride(sim, goofy, 6.0, 11.0, [], _steady(6.0)).slice(40))
		_plain("rolling at 9 m/s, " + w, _ride(sim, goofy, 9.0, 11.0, [], _steady(9.0)).slice(40))
		_plain("from 2 m/s, as it comes, " + w, _ride(sim, goofy, 2.0, 12.0, []).slice(40))
		_plain("pushing on, " + w, _ride(sim, goofy, 4.0, 11.0, [[0.2, "push", true]]).slice(40))
		_plain("wide turns, " + w, _ride(sim, goofy, 6.0, 11.0, [[0.4, "x", 0.5], [3.4, "x", -0.5], [6.4, "x", 0.8], [8.6, "x", -0.8]], _steady(6.0)).slice(40))


## Standing: he is a person who waits, not one who points. Arms hang, the weight goes over, he looks about.
func test_standing() -> void:
	var sim := await make_sim(_floor())
	for goofy: bool in [false, true]:
		var fr := _ride(sim, goofy, 1.2, 16.0, [[0.0, "y", -1.0]]).slice(5 * 60)
		var who := "standing, " + ("goofy" if goofy else "regular")
		var v := 0.0
		for f in fr:
			v = maxf(v, f.speed)
		check(v < 0.4, who + ": he is rolling (%.1f m/s)" % v)
		_plain(who, fr, true)
		# both hands hang: lower than the hips and a little more, most of the time; and never a hand higher than the elbow of a bent arm before him
		var up := func(f): return maxf(f.hand_l, f.hand_r) > 0.18
		var hi := 100.0 * ST.share(fr, up)
		var long := ST.longest(ST.spells(fr, up))
		# the weight: hips over the board, within 4 s
		var go := 0.0
		for i in range(0, fr.size() - 240, 30):
			var lo := Vector3(9, 9, 9)
			var h2 := -lo
			for j in range(i, i + 240, 3):
				var P: Dictionary = fr[j].joints
				var p: Vector3 = (P.hip_l + P.hip_r - P.ank_l - P.ank_r) * 0.5
				lo = lo.min(p)
				h2 = h2.max(p)
			go = maxf(go, 0.0)
			go = (h2 - lo).length() if i == 0 else minf(go, (h2 - lo).length())
		var hy: Array = fr.map(func(f): return f.hip)
		info[who] += "; hips %.3f to %.3f of standing" % [hy.min(), hy.max()]
		info[who] += "; a hand higher than 18 cm over the hips %.0f %% (longest %.1f s); hips go %.3f m within 4 s at the least" % [hi, long, go]
		check(hi <= 15.0 and long <= 1.2, "%s: a hand is up %.0f %% of the time, once for %.1f s" % [who, hi, long])
		check(go >= 0.06, "%s: the hips go %.3f m within 4 s" % [who, go])


## A crouch that is held bounces and shifts: wrists, knees and hips (people crouch for half a second and more; whatever they do, they are not still).
func test_a_held_crouch() -> void:
	var sim := await make_sim(_floor())
	for goofy: bool in [false, true]:
		for x: float in [0.0, 0.6]:
			var fr := _ride(sim, goofy, 6.0, 7.0, [[0.3, "pop", true]], func(s, inp, _t):
				s.push_rest = 9.0
				inp.x = x).slice(80)
			var who := "crouch%s, %s" % [" in a turn" if x > 0.0 else "", "goofy" if goofy else "regular"]
			var w := ST.works(fr)
			var lows := Array(w)
			lows.sort()
			var l := _stays(fr, 0)
			var r := _stays(fr, 1)
			var k := _knees(fr)
			info[who] = "work 5, 25, 50 of 100: %.2f %.2f %.2f; a wrist at one place %.2f, %.2f s; knees at least %.0f deg within 2 s" % [lows[int(lows.size() * 0.05)], lows[int(lows.size() * 0.25)], lows[int(lows.size() * 0.5)], l[0], r[0], k[0]]
			check(float(lows[int(lows.size() * 0.05)]) >= 0.5, "%s: there are moments when nothing much of him works (%.2f)" % [who, lows[int(lows.size() * 0.05)]])
			check(l[0] <= 1.0 and r[0] <= 1.0, "%s: a wrist at one place for %.2f s" % [who, maxf(l[0], r[0])])
			check(k[0] >= 12.0, "%s: the knees go only %.0f degrees within 2 s" % [who, k[0]])


## Ten stretches of two seconds of rolling are told apart: no two of them are the same movement (the bones of nine limbs, wherever they begin).
func test_ten_clips_are_not_one_clip() -> void:
	var sim := await make_sim(_floor())
	for v: float in [4.0, 7.0]:
		var fr := _ride(sim, false, v, 42.0, [], _steady(v)).slice(60)
		var C: Array = []
		for i in 10:
			C.append(fr.slice(i * 240, i * 240 + 120))
		var least := 999.0
		var at := ""
		for a in 10:
			for b in range(a + 1, 10):
				var best := 999.0
				for sh: int in [-18, -9, 0, 9, 18]:
					var d := 0.0
					var n := 0
					for j in range(18, 102, 4):
						var da: Array = C[a][j].dirs
						var db: Array = C[b][j + sh].dirs
						var m := 0.0
						for q in da.size():
							m += rad_to_deg((da[q] as Vector3).angle_to(db[q])) / da.size()
						d += m
						n += 1
					best = minf(best, d / n)
				if best < least:
					least = best
					at = "%d and %d" % [a, b]
		info["%.0f m/s" % v] = "the two nearest of ten clips are %.1f deg apart (%s)" % [least, at]
		check(least >= 6.0, "%.0f m/s: clips %s are %.1f degrees apart only" % [v, at, least])
