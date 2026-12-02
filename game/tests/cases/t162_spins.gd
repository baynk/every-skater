extends TestCase
## Spins of more than half round out of a transition. Three judges of the blind pairs (m50): "the 720 stands upright on the board, legs nearly straight, arms up, turning at one even speed, a figure on a rope".
## Knees to the chest as he leaves the lip, the hands low (at the board, by a knee), the shoulders and the head ahead of the board in the first third and no longer ahead after the middle, the body opens a
## quarter of a second before the wheels and the legs reach for the wall.

const A := preload("res://tests/air_audit.gd")
const J := [RiderRig.HIPS, RiderRig.NECK, RiderRig.HEAD, RiderRig.LUA, RiderRig.RUA, RiderRig.LH, RiderRig.RH, RiderRig.LUL, RiderRig.RUL, RiderRig.LLL, RiderRig.RLL, RiderRig.LF, RiderRig.RF]
const NEUTRAL := 62.0                # degrees: how far to his toes a chest faces that leads nothing

static var _all := {}


func _ang(a: Vector3, b: Vector3) -> float:
	return rad_to_deg(a.angle_to(b))


func _fly(sim0: SkaterSim, v: float, turn: int, grab: String, goofy: bool) -> Array:
	var sim := SkaterSim.new()
	sim.setup(sim0.wq, sim0.edges)
	sim.goofy = goofy
	sim.reset(A.PIPE + Vector3(0, 0, 2.5), Vector3(0, 0, -1), v, 7)
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	var who := A.Piper.new()
	who.grab = grab
	who.turn = turn
	var inp := SimInput.new()
	var out: Array = []
	for f in 420:
		for i in 2:
			sim.push_rest = 99.0
			who.tick(sim, inp)
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
			sim.events.clear()
		an.update(1.0 / 60.0, 1.0)
		if sim.state != SkaterSim.S.AIR or not sim.vert_air:
			if out.size() > 60:
				break
			out.clear()
			continue
		var gx := an.global_transform
		var P := {}
		for j: int in J:
			P[j] = gx * (an.rig.g[j] as Transform3D).origin
		var up: Vector3 = (P[RiderRig.NECK] - P[RiderRig.HIPS]).normalized()
		var sh: Vector3 = (P[RiderRig.LUA] + P[RiderRig.RUA]) * 0.5
		var bd: Vector3 = an.board.global_position
		var m: float = an.facing
		var yaw := func(q: Quaternion) -> float:
			var fw: Vector3 = (an.C.basis * an.board_local.basis).inverse() * (q * Vector3.BACK)
			return rad_to_deg(atan2(m * fw.x, -fw.z))
		var near := INF
		for h: Vector3 in [P[RiderRig.LH], P[RiderRig.RH]]:
			near = minf(near, minf(h.distance_to(bd), minf(h.distance_to(P[RiderRig.LLL]), h.distance_to(P[RiderRig.RLL]))))
		out.append({"t": sim.air_t, "lt": sim.land_t if sim.land_known else 9.0, "spin": absf(sim.spin_total),
			"knee": 0.5 * (_ang(P[RiderRig.LUL] - P[RiderRig.LLL], P[RiderRig.LF] - P[RiderRig.LLL]) + _ang(P[RiderRig.RUL] - P[RiderRig.RLL], P[RiderRig.RF] - P[RiderRig.RLL])),
			"fold": 180.0 - 0.5 * (_ang(up, P[RiderRig.LLL] - P[RiderRig.LUL]) + _ang(up, P[RiderRig.RLL] - P[RiderRig.RUL])),
			"high": maxf((P[RiderRig.LH] - sh).y, (P[RiderRig.RH] - sh).y), "near": near, "gw": an.grab_w,
			"chest": turn * m * wrapf(float(yaw.call(an.qc)) - NEUTRAL, -180.0, 180.0), "head": turn * m * wrapf(float(yaw.call(an.qd)) - NEUTRAL, -180.0, 180.0)})
	an.queue_free()
	return out


func _spins() -> Dictionary:
	if _all.is_empty():
		var k := TestKit.new(holder)
		k.plane("concrete", -80, -120, 80, 60)
		A.pipe_kit(k)
		var sim := await make_sim(k)
		for v: float in [8.5, 9.6]:
			for turn: int in [-1, 1]:
				_all["%.1f %s" % [v, "right" if turn > 0 else "left"]] = _fly(sim, v, turn, "", false)
		_all["8.5 right goofy"] = _fly(sim, 8.5, 1, "", true)
		_all["8.5 left indy"] = _fly(sim, 8.5, -1, "indy", false)
		_all["9.6 right melon"] = _fly(sim, 9.6, 1, "melon", false)
	return _all


func _at(fr: Array, t: float) -> Dictionary:
	var b: Dictionary = fr[0]
	for f: Dictionary in fr:
		if absf(float(f.t) - t) < absf(float(b.t) - t):
			b = f
	return b


func _mean(fr: Array, key: String, ok: Callable) -> float:
	var s := 0.0
	var n := 0
	for f: Dictionary in fr:
		if ok.call(f):
			s += float(f[key])
			n += 1
	return s / maxi(n, 1)


func test_he_is_drawn_in_and_opens_late() -> void:
	var all := await _spins()
	for nm: String in all:
		var fr: Array = all[nm]
		check(fr.size() > 60, "%s: no air" % nm)
		if fr.size() <= 60:
			continue
		var total: float = fr[-1].spin
		check(total > 300.0, "%s: he turns %.0f degrees" % [nm, total])
		var early := _at(fr, 0.22)
		var mid := fr.filter(func(f): return float(f.t) > 0.26 and float(f.lt) > 0.34)
		var most := 0.0
		for f: Dictionary in mid:
			most = maxf(most, float(f.knee))
		var fold := _mean(mid, "fold", func(_f): return true)
		var knee_25: Dictionary = fr.filter(func(f): return float(f.lt) >= 0.27)[-1]
		var end: Dictionary = fr[-1]
		info[nm] = "%.0f degrees in %.2f s; knees %.0f and trunk over the thighs %.0f at 0.22 s; in the turn knees %.0f at the most, the thighs %.0f to the trunk; knees %.0f 0.27 s before the wheels, %.0f as they touch" % [total, fr[-1].t, early.knee, early.fold, most, fold, knee_25.knee, end.knee]
		check(float(early.knee) <= 100.0, "%s: 0.22 s after the lip his knees are at %.0f" % [nm, early.knee])
		check(most <= 75.0, "%s: he stands in the turn, knees %.0f" % [nm, most])
		check(fold >= (78.0 if nm.contains("indy") or nm.contains("melon") else 105.0), "%s: the thighs are bent %.0f degrees in the turn" % [nm, fold])
		check(float(knee_25.knee) <= 100.0, "%s: he is open already 0.27 s before the wheels, knees %.0f" % [nm, knee_25.knee])
		check(float(end.knee) >= 104.0, "%s: the legs do not reach for the wall, knees %.0f" % [nm, end.knee])


func test_the_hands_are_low() -> void:
	var all := await _spins()
	for nm: String in all:
		var fr: Array = all[nm]
		if fr.size() <= 60 or nm.contains("indy") or nm.contains("melon"):
			continue
		var mid := fr.filter(func(f): return float(f.t) > 0.30 and float(f.lt) > 0.38)
		var up := 0
		var when := []
		var high := -INF
		var near := INF
		for f: Dictionary in mid:
			if float(f.high) > 0.15:
				up += 1
				when.append(snappedf(f.t, 0.01))
			high = maxf(high, float(f.high))
			near = minf(near, float(f.near))
		info[nm] = "the higher hand %.2f m over the shoulders at the most, over 0.15 m in %.2f s; a hand comes within %.2f m of the board or a knee; up at %s" % [high, up / 60.0, near, when]
		check(up / 60.0 <= 0.10, "%s: arms up for %.2f s of the turn (%.2f m over the shoulders)" % [nm, up / 60.0, high])
		check(near <= 0.24, "%s: no hand is nearer to the board or a knee than %.2f m" % [nm, near])


func test_shoulders_and_head_lead_and_stop_leading() -> void:
	var all := await _spins()
	for nm: String in all:
		var fr: Array = all[nm]
		if fr.size() <= 60:
			continue
		var total: float = fr[-1].spin
		var third := func(f: Dictionary) -> bool: return float(f.t) > 0.12 and float(f.spin) < 0.34 * total
		var late := func(f: Dictionary) -> bool: return float(f.spin) > 0.56 * total and float(f.spin) < 0.85 * total
		var c1 := _mean(fr, "chest", third)
		var h1 := _mean(fr, "head", third)
		var c2 := _mean(fr, "chest", late)
		info[nm] = "in the first third the shoulders are %.0f degrees ahead of the board, the head %.0f; after the middle %.0f and %.0f" % [c1, h1, c2, _mean(fr, "head", late)]
		if not (nm.contains("indy") or nm.contains("melon")):
			check(c1 >= 18.0 and c1 <= 60.0, "%s: the shoulders are %.0f degrees ahead in the first third" % [nm, c1])
			check(h1 >= 20.0, "%s: the head is %.0f degrees ahead in the first third" % [nm, h1])
		# (with a hand on the board the shoulders are where the hand has them)
		check(nm.contains("indy") or nm.contains("melon") or c1 - c2 >= 14.0, "%s: the shoulders lead as much after the middle (%.0f) as before (%.0f)" % [nm, c2, c1])
