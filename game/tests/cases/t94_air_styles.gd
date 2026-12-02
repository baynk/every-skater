extends TestCase
## Every grab in an air that lasts is a trick of its own. Three blind judges of unnamed rows (rounds/02/airs_judges/verdicts.md, Nov 27: the airs of two weeks ago 11, the new ones 4):
## "a man hailing a cab": the free arm stood over his head for a second whatever he held, before that it ran the same clock in all of them and lay across his face at the top; "no peak: the
## tweak is there one or two pictures after the lip and then hardly grows"; "he squats bolt upright on a level board as on a floor"; "the two knees bend by the same amount"; "nothing of the
## grab is left over in the landing"; "the head does not lead". The numbers here are those words; tools/anim/air_style.py says the same of a dump.
## A second three (rounds/02/airs_judges_2/verdicts.md, Nov 28: the new ones 11, those of Nov 27 4), of airs that came down backwards: "no turn"; "the shape arrives by about 0.5 and is then a
## pose carried through the air: one more pull at the top"; "the free arm passes over the face"; "method: keep both knees pointing down and the board up behind"; "indy: the hips over the rear
## bolts"; "eyes on the coping by about 0.9, and kept"; "feet glued to the bolts with both ankles alike". Since then an air off a wall comes round by itself, so each grab is flown three ways: a
## regular's backside and frontside (the side of him that is seen at the top), and to fakie (S held).
## A third three (rounds/02/airs_judges_3/verdicts.md, Nov 28: to fakie 5, backside 6, frontside 4): "one clock in all fifteen: hand on by 0.30, off about 1.50 whatever the grab: a person reaches late
## on a stalefish and early on an indy, peaks once, and lets go when he sees the coping"; "head, shoulders, hips and board go round together or the head comes last"; frontside melon and method "a round
## back, bent double"; the backside tail "a tall man on two posts with a board hanging on end", stale "kneels on his own shins", indy "push the board out from under the hips and tilt it".

const A := preload("res://tests/air_audit.gd")
const FIVE := ["indy", "method", "stale", "melon", "tail"]
const ALL := ["indy", "method", "stale", "melon", "tail", "mute", "nose", "crail", "lien"]
const SIDES := ["bk", "fr", "fk"]
## where the free arm is at the top: least and most height over the horizon (degrees), least and most way round (0 straight out of its shoulder, + to the front, - behind him)
## (Nov 28: of the melon the judges now say "out behind at shoulder height, late": it was 20 to 100 to the front)
## WANT_TURNED is of an air that comes round. There the chest goes through all ways it can face under the arm, and what is in front of him for one of the two cameras is before his face for the
## other (worked out with tools/anim/big_air_play.py for both cameras, every grab and both sides: the measure "before the face" is empty only with the arm out or behind him, or under his chin where it
## comes through between him and who looks on). So: not over 40 degrees for any of them ("a man hailing a cab" is what it was under), no lower than 34 to 40 where it passes under the chin, and no
## further to the front than 20 to 40; which of them is where inside of that is what "five pairs, 14 degrees apart" asks. 80 behind is as far as a shoulder goes.
const WANT := {"indy": [14, 60, -40, 75], "method": [-6, 46, -75, 20], "stale": [16, 58, -30, 60], "melon": [-16, 30, -75, 30], "tail": [-12, 40, 5, 90]}
const WANT_TURNED := {"indy": [-10, 40, -65, 40], "method": [-34, 40, -80, 20], "stale": [-34, 45, -65, 40], "melon": [-40, 26, -80, 30], "tail": [-40, 26, -60, 40]}
const JOINTS := [RiderRig.HIPS, RiderRig.UCHEST, RiderRig.HEAD, RiderRig.LUA, RiderRig.LLA, RiderRig.LH, RiderRig.RUA, RiderRig.RLA, RiderRig.RH, RiderRig.LLL, RiderRig.RLL, RiderRig.LF, RiderRig.RF]


func _angle(a: Vector3, b: Vector3) -> float:
	return rad_to_deg(a.angle_to(b))


func _knee(an: RiderAnimator, s: int) -> float:
	var a: Vector3 = (an.rig.g[RiderRig.LUL if s == 0 else RiderRig.RUL] as Transform3D).origin
	var b: Vector3 = (an.rig.g[RiderRig.LLL if s == 0 else RiderRig.RLL] as Transform3D).origin
	var c: Vector3 = (an.rig.g[RiderRig.LF if s == 0 else RiderRig.RF] as Transform3D).origin
	return _angle(a - b, c - b)


## how far a point is from a line between two others, as seen: the first two or the last two of three numbers
func _off(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


## Every picture of one air: {t, lt, gw, el, az, dir, head, cross, kl, kr, tw, deck, off, lean, loc, wor, look}
func _fly(sim0: SkaterSim, g: String, way: String) -> Array:
	var sim := SkaterSim.new()
	sim.setup(sim0.wq, sim0.edges)
	sim.reset(A.PIPE + Vector3(0, 0, 2.5), Vector3(0, 0, -1), 8.5, 7)
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	var who := A.Piper.new()
	var put := g in ["lien", "nose", "mute", "crail"]
	who.grab = "indy" if put else g
	if "lip_told" in an:
		an.lip_told = {"bk": 1, "fr": -1, "fk": 0}[way]
	var inp := SimInput.new()
	var out: Array = []
	for f in 300:
		for i in 2:
			sim.push_rest = 99.0
			who.tick(sim, inp)
			if put and sim.grab_id == "indy":
				sim.grab_id = g
			sim.tick(inp, 1.0 / 120.0)
			if sim.state == SkaterSim.S.AIR and sim.vert_air and sim.air_t < 0.06:
				# (which way he comes round, or that he does not: what the stick or a held S says)
				sim.auto_turn_dir = {"bk": 1, "fr": -1, "fk": 0}[way]
				sim.auto_turn = 180.0 if way != "fk" else 0.0
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
			sim.events.clear()
		an.update(1.0 / 60.0, 1.0)
		if sim.state != SkaterSim.S.AIR or not sim.vert_air:
			if out.size() > 60:
				var aft: Array = _aft.get_or_add(g + " " + way, [])
				aft.append(0.5 * (_knee(an, 0) + _knee(an, 1)))
				if aft.size() >= 16 or sim.state == SkaterSim.S.BAIL:
					break
				continue
			out.clear()
			continue
		if (_aft.get(g + " " + way, []) as Array).size() > 0:
			break
		var gx := an.global_transform
		var P := {}
		for j: int in JOINTS + [RiderRig.NECK, RiderRig.LUL, RiderRig.RUL]:
			P[j] = gx * (an.rig.g[j] as Transform3D).origin
		var holds: int = an.grab_hand if an.grab_len > 0.0 else -1
		var s := 1 - holds if holds >= 0 else 0
		var chest: Basis = gx.basis * Basis(an.qc)
		var side := chest.x * (1.0 if s == 0 else -1.0)
		var fwd := chest.z
		var arm: Vector3 = P[RiderRig.LH if s == 0 else RiderRig.RH] - P[RiderRig.LUA if s == 0 else RiderRig.RUA]
		var sx := Vector3(side.x, 0, side.z)
		var fx := Vector3(fwd.x, 0, fwd.z)
		if sx.length() > fx.length():
			sx = sx.normalized()
			fx = sx.cross(Vector3.UP)
			fx *= signf(fx.dot(fwd)) if absf(fx.dot(fwd)) > 1e-5 else 1.0
		else:
			fx = fx.normalized()
			sx = Vector3.UP.cross(fx)
			sx *= signf(sx.dot(side)) if absf(sx.dot(side)) > 1e-5 else 1.0
		var d := arm.normalized()
		var spine: Vector3 = (P[RiderRig.NECK] - P[RiderRig.HIPS]).normalized()
		var hb: Basis = gx.basis * Basis(an.qh)
		var loc: Array = []
		var wor: Array = []
		for j: int in JOINTS:
			loc.append(hb.inverse() * (P[j] - P[RiderRig.HIPS]))
			wor.append(P[j] - P[RiderRig.HIPS])
		var rider: Basis = gx.basis * an.C.basis
		var head: Vector3 = P[RiderRig.HEAD]
		var face := (gx.basis * (an.rig.g[RiderRig.HEAD] as Transform3D).basis * (an.rig.rest_g[RiderRig.HEAD] as Transform3D).basis.inverse()) * Vector3.BACK
		var full: float = float(an.rig.len_ua[s]) + float(an.rig.len_la[s])
		# (as it is seen along the coping and from the ramp: an arm that points half up and half at the camera stands straight up in the picture)
		var seen := absf(arm.z) < arm.y * 0.466 and Vector2(arm.z, arm.y).length() > 0.5 * full
		var seen2 := absf(arm.x) < arm.y * 0.466 and Vector2(arm.x, arm.y).length() > 0.5 * full
		# (and a forearm stood up from a level elbow is a man hailing a cab as well)
		var fa: Vector3 = P[RiderRig.LH if s == 0 else RiderRig.RH] - P[RiderRig.LLA if s == 0 else RiderRig.RLA]
		var seenf := absf(fa.z) < fa.y * 0.40 and Vector2(fa.z, fa.y).length() > 0.6 * float(an.rig.len_la[s])
		# (and hand or forearm before the face, along the coping from the side he faces on the way up and from the ramp)
		var eb: Vector3 = P[RiderRig.LLA if s == 0 else RiderRig.RLA]
		var ha: Vector3 = P[RiderRig.LH if s == 0 else RiderRig.RH]
		var hc := head + (gx.basis * (an.rig.g[RiderRig.HEAD] as Transform3D).basis * (an.rig.rest_g[RiderRig.HEAD] as Transform3D).basis.inverse()) * Vector3(0, 0.08, 0.03)
		var over1 := _off(Vector2(hc.z, hc.y), Vector2(eb.z, eb.y), Vector2(ha.z, ha.y)) < 0.11 and (eb.x + ha.x) * 0.5 > hc.x
		var over2 := _off(Vector2(hc.x, hc.y), Vector2(eb.x, eb.y), Vector2(ha.x, ha.y)) < 0.11 and (eb.z + ha.z) * 0.5 > hc.z
		# (how much each shoe is tipped on the deck, along itself)
		var tip := []
		for i in 2:
			var fq: Quaternion = an.foot_q_now[i]
			tip.append(rad_to_deg(asin(clampf(-((an.board_local.basis.get_rotation_quaternion().inverse() * fq) * Vector3.BACK).y, -1.0, 1.0))))
		var bx := rider * an.board_local.basis
		var hip: Vector3 = P[RiderRig.HIPS]
		var ft2: Vector3 = (P[RiderRig.LF] + P[RiderRig.RF]) * 0.5
		# (round the wall's normal, the way he turns: how far the face is ahead of the nose of the board)
		var dirn := 1.0 if way == "bk" else -1.0
		var nose := -bx.z
		var lead := wrapf(rad_to_deg(atan2(dirn * face.x, face.y) - atan2(dirn * nose.x, nose.y)), -180.0, 180.0)
		var up_in: Vector3 = (an.qh as Quaternion).inverse() * ((an.qc as Quaternion) * Vector3.UP)
		var gpt: Vector3 = gx * (an.C * (an.board_local * an.grab_point))
		var gsh: Vector3 = P[RiderRig.LUA if holds == 0 else RiderRig.RUA]
		var osh: Vector3 = P[RiderRig.RUA if holds == 0 else RiderRig.LUA]
		# (where the hands are: over the middle of the shoulders, along him; the free one's distance to the face, the back one's to the axis of the back leg, and how far before that leg, to the toes, it is)
		var mid_sh: Vector3 = (P[RiderRig.LUA] + P[RiderRig.RUA]) * 0.5
		var up_him: Vector3 = (P[RiderRig.NECK] - P[RiderRig.HIPS]).normalized()
		var leg1 := Geometry3D.get_closest_point_to_segment(P[RiderRig.RH], P[RiderRig.RUL], P[RiderRig.RLL])
		var leg2 := Geometry3D.get_closest_point_to_segment(P[RiderRig.RH], P[RiderRig.RLL], P[RiderRig.RF])
		var leg: Vector3 = leg1 if leg1.distance_to(P[RiderRig.RH]) < leg2.distance_to(P[RiderRig.RH]) else leg2
		var by_leg: Vector3 = P[RiderRig.RH] - leg
		var where_ := {"hl": (P[RiderRig.LH] - mid_sh).dot(Vector3.UP), "hr": (P[RiderRig.RH] - mid_sh).dot(Vector3.UP), "bl": _angle(P[RiderRig.LUA] - P[RiderRig.LLA], P[RiderRig.LH] - P[RiderRig.LLA]), "br": _angle(P[RiderRig.RUA] - P[RiderRig.RLA], P[RiderRig.RH] - P[RiderRig.RLA]),
			"face_l": hc.distance_to(P[RiderRig.LH]), "face_r": hc.distance_to(P[RiderRig.RH]), "leg": by_leg.length(), "before": by_leg.dot(bx.x * an.facing)}
		var more := {"foldh": _angle(spine, ft2 - hip), "wall": _angle(spine, sim.land_n) if sim.land_known else 0.0, "dip": (osh - gsh).dot(rider.y) if holds >= 0 else 0.0, "toh": _angle(face, gpt - head) if holds >= 0 else 180.0, "near": (gx * (an.C * (an.board_local * Vector3(0, RiderAnimator.DECK, 0)))).distance_to(hip),
			"arms": [(an.ua[0] as Vector3).normalized(), (an.la[0] as Vector3).normalized(), (an.ua[1] as Vector3).normalized(), (an.la[1] as Vector3).normalized()],
			"twist": rad_to_deg((((P[RiderRig.LUL] - P[RiderRig.RUL]) as Vector3).slide(spine)).signed_angle_to((((P[RiderRig.LUA] - P[RiderRig.RUA]) as Vector3).slide(spine)), spine)), "bq": (rider * an.board_local.basis).get_rotation_quaternion(), "rq": rider.get_rotation_quaternion()}
		out.append({"legs": [(P[RiderRig.LLL] - P[RiderRig.LUL]).normalized(), (P[RiderRig.RLL] - P[RiderRig.RUL]).normalized(), (P[RiderRig.LF] - P[RiderRig.LLL]).normalized(), (P[RiderRig.RF] - P[RiderRig.RLL]).normalized()], "elbow": _angle(eb - (P[RiderRig.LUA if s == 0 else RiderRig.RUA] as Vector3), ha - eb), "lead": lead, "nosey": nose.y, "nosex": absf(nose.x), "flex": rad_to_deg(atan2(up_in.z, up_in.y)), "hup": head.y - 0.5 * (P[RiderRig.LUA].y + P[RiderRig.RUA].y),
			"kneeup": minf(P[RiderRig.LLL].y - P[RiderRig.LUL].y, P[RiderRig.RLL].y - P[RiderRig.RUL].y), "over1": over1, "over2": over2, "tip": absf(float(tip[0]) - float(tip[1])), "along": (hip - ft2).dot(bx.z) * 1.0, "high": (hip - ft2).dot(bx.y), "down": maxf(P[RiderRig.LLL].y - P[RiderRig.LUL].y, P[RiderRig.RLL].y - P[RiderRig.RUL].y), "behind": minf(P[RiderRig.LF].y - P[RiderRig.LLL].y, P[RiderRig.RF].y - P[RiderRig.RLL].y), "seen": seen, "seen2": seen2, "seenf": seenf, "t": sim.air_t, "lt": sim.land_t if sim.land_known else 9.0, "gw": an.grab_w, "el": rad_to_deg(asin(clampf(d.y, -1.0, 1.0))), "az": rad_to_deg(atan2(d.dot(fx), d.dot(sx))),
			"dir": Vector3(d.dot(sx), d.y, d.dot(fx)), "head": (P[RiderRig.LH if s == 0 else RiderRig.RH] as Vector3).distance_to(head), "cross": (P[RiderRig.LH if s == 0 else RiderRig.RH] - P[RiderRig.UCHEST]).dot(side),
			"kl": _knee(an, 0), "kr": _knee(an, 1), "deck": _angle((rider * an.board_local.basis).y, Vector3.UP), "off": _angle((rider * an.board_local.basis).y, rider.y), "lean": _angle(rider.y, Vector3.UP), "loc": loc, "wor": wor,
			"tw": _angle(((P[RiderRig.LUA] - P[RiderRig.RUA]) as Vector3).slide(spine), ((P[RiderRig.LUL] - P[RiderRig.RUL]) as Vector3).slide(spine)), "look": _angle(face, sim.land_pos - head) if sim.land_known else 0.0, "turned": absf(rad_to_deg(atan2(face.dot(chest.x), face.dot(chest.z))))})
		(out[-1] as Dictionary).merge(more)
		(out[-1] as Dictionary).merge(where_)
	an.queue_free()
	return out


static var _all := {}
static var _aft := {}


func _airs() -> Dictionary:
	if _all.is_empty():
		var k := TestKit.new(holder)
		k.plane("concrete", -80, -120, 80, 60)
		A.pipe_kit(k)
		var sim := await make_sim(k)
		for way: String in SIDES:
			for g: String in (ALL if way == "bk" else FIVE):
				_all[g + " " + way] = _fly(sim, g, way)
	return _all


func _hold(fr: Array) -> Array:
	return fr.filter(func(f): return float(f.gw) > 0.95 and float(f.lt) > 0.26)


func _mid(h: Array) -> Array:
	return h.slice(int(h.size() * 0.40), int(h.size() * 0.72))


func _median(a: Array, k: String) -> float:
	var v: Array = a.map(func(f): return float(f[k]))
	v.sort()
	return v[v.size() / 2]


## how often it goes up by so much and comes down by so much
func _throws(v: Array, least: float) -> int:
	var n := 0
	var up := true
	var lo: float = v[0]
	var hi: float = v[0]
	for x: float in v:
		if up:
			if x > hi:
				hi = x
			if x < lo and hi - lo < least:
				lo = x
				hi = x
			if hi - lo > least and hi - x > least:
				n += 1
				up = false
				lo = x
		else:
			lo = minf(lo, x)
			if x - lo > least:
				up = true
				hi = x
	return n


func _rms(a: Array, b: Array) -> float:
	var s := 0.0
	for i in a.size():
		s += ((a[i] as Vector3) - (b[i] as Vector3)).length_squared()
	return sqrt(s / a.size())


func test_the_free_arm_answers_what_the_other_one_holds() -> void:
	var airs := await _airs()
	for way: String in SIDES:
		var dirs := {}
		for g: String in ALL:
			if not airs.has(g + " " + way):
				continue
			var fr: Array = airs[g + " " + way]
			var nm := g + " " + way
			var h := _hold(fr)
			check(h.size() > 40, "%s: no hold" % nm)
			if h.size() <= 40:
				continue
			var up := fr.filter(func(f): return f.seen).size() / 60.0
			var up2 := fr.filter(func(f): return f.seen2).size() / 60.0
			var upf := h.filter(func(f): return f.seenf).size() / 60.0
			var face := fr.filter(func(f): return float(f.head) < 0.32 and float(f.gw) > 0.3).size() / 60.0
			var over := fr.filter(func(f): return f.over1 and float(f.t) > 0.15 and float(f.lt) > 0.05).size() / 60.0
			var over2 := fr.filter(func(f): return f.over2 and float(f.t) > 0.15 and float(f.lt) > 0.05).size() / 60.0
			var cross := 9.0
			for f: Dictionary in h:
				cross = minf(cross, float(f.cross))
			var th := _throws(fr.filter(func(f): return float(f.t) > 0.12 and float(f.lt) > 0.03).map(func(f): return float(f.el)), 25.0)
			var m := _mid(h)
			var el := _median(m, "el")
			var az := _median(m, "az")
			var dm := Vector3.ZERO
			for f: Dictionary in m:
				dm += f.dir
			dirs[g] = dm.normalized()
			info[nm] = "seen straight up %.2f s along the coping, %.2f s from the ramp, the forearm %.2f s; before the face %.2f s, %.2f s from the ramp; by the face %.2f s, across him %+.2f m at the least, thrown %d times; at the top %+.0f over the horizon, %+.0f round to the front" % [up, up2, upf, over, over2, face, cross, th, el, az]
			check(up <= 0.15 and up2 <= 0.15, "%s: the free arm is seen straight up for %.2f s along the coping and %.2f s from the ramp (an accent: 0.15)" % [nm, up, up2])
			check(upf <= 0.30, "%s: the forearm is seen straight up for %.2f s" % [nm, upf])
			# (six pictures of sixty: an arm that only passes; the judges named 0.12 to 0.5 s of it)
			check(over <= 0.10 and over2 <= 0.10, "%s: the free arm is before his face for %.2f s along the coping and %.2f s from the ramp" % [nm, over, over2])
			check(face <= 0.0, "%s: its hand is by the face for %.2f s" % [nm, face])
			check(cross >= 0.06, "%s: its hand is %.2f m past the middle of the chest" % [nm, -cross])
			check(th <= 1, "%s: thrown up %d times in one air" % [nm, th])
			var want: Dictionary = WANT if way == "fk" else WANT_TURNED
			if want.has(g):
				var w: Array = want[g]
				check(el >= float(w[0]) and el <= float(w[1]), "%s: %+.0f degrees over the horizon at the top (%d to %d)" % [nm, el, w[0], w[1]])
				check(az >= float(w[2]) and az <= float(w[3]), "%s: %+.0f degrees round to the front at the top (%d to %d)" % [nm, az, w[2], w[3]])
		var least := 999.0
		var which := ""
		for i in FIVE.size():
			for j in range(i + 1, FIVE.size()):
				if not dirs.has(FIVE[i]) or not dirs.has(FIVE[j]) or (FIVE[i] in ["method", "melon"]) != (FIVE[j] in ["method", "melon"]):
					continue
				var a := _angle(dirs[FIVE[i]], dirs[FIVE[j]])
				info["%s %s %s" % [FIVE[i], FIVE[j], way]] = "%.0f deg" % a
				if a < least:
					least = a
					which = "%s and %s" % [FIVE[i], FIVE[j]]
		check(least >= 14.0, "%s (%s): the same arm does the same at the top (%.0f degrees)" % [which, way, least])


func test_it_is_built_up_to_the_top_and_stays_there() -> void:
	var airs := await _airs()
	for nm: String in airs:
		var g := nm.get_slice(" ", 0)
		var h := _hold(airs[nm])
		if h.size() <= 40:
			continue
		var d: Array = []
		for f: Dictionary in h:
			d.append(_rms(f.loc, h[6].loc))
		var T: float = float(airs[nm][-1].t)
		# (the top of it; after it he opens to the landing, which takes him further from there than any grab)
		var k := 0
		for i in d.size():
			if float(h[i].t) > 0.38 * T and float(h[i].t) < 0.68 * T and (k == 0 or float(d[i]) > float(d[k])):
				k = i
		var early := 0.0
		var n := 0
		var before := 0.0
		var nb := 0
		for i in d.size():
			if float(h[i].t) > 0.38 and float(h[i].t) < 0.48:
				early += float(d[i])
				n += 1
			if float(h[i].t) > 0.36 * T and float(h[i].t) < 0.40 * T:
				before += float(d[i])
				nb += 1
		early /= maxi(n, 1)
		before /= maxi(nb, 1)
		var near := d.filter(func(x): return float(x) > 0.80 * float(d[k])).size() / 60.0
		var m := _mid(h)
		info[nm] = "%.2f m from how he was as the hand came, most at %.2f of the air; 0.43 s after the lip %.2f, at 0.38 of the air %.2f; within a fifth of it %.2f s; board %.0f deg off the line, knees %+.0f, shoulders against hips %.0f, one shoe %.0f deg against the other" % [d[k], float(h[k].t) / T, early, before, near, _median(m, "off"), _median(m, "kl") - _median(m, "kr"), _median(m, "tw"), _median(m, "tip")]
		check(float(d[k]) >= 0.20, "%s: he is %.2f m from how he was as the hand came, at the most" % [nm, d[k]])
		check(early <= 0.40 * float(d[k]), "%s: %.2f of %.2f m of it are there 0.43 s after the lip" % [nm, early, d[k]])
		# (a second pull that is not seen is none: a twelfth of the way is what two pictures of the sheets, 0.12 s apart, can show)
		check(before <= 0.92 * float(d[k]), "%s: no second pull: %.2f of %.2f m are there at 0.38 of the air" % [nm, before, d[k]])
		check(near >= 0.20, "%s: at its top for %.2f s (0.20)" % [nm, near])
		check(_median(m, "off") >= 28.0, "%s: the board is %.0f degrees off what the wall gives it" % [nm, _median(m, "off")])
		# (8 degrees: the heel of a shoe 3 cm off the grip, the least that is seen at the judges' size of picture)
		check(_median(m, "tip") >= 8.0, "%s: both shoes lie on the board the same way (%.0f degrees)" % [nm, _median(m, "tip")])
		if g in ["indy", "stale", "melon", "tail", "nose", "crail", "lien"]:
			check(absf(_median(m, "kl") - _median(m, "kr")) >= 18.0, "%s: the knees are %.0f and %.0f" % [nm, _median(m, "kl"), _median(m, "kr")])
		# ("both knees pointing down and the board up behind": bent past a right angle, both under their hips, the feet no more than a hand under the knees)
		if g == "method":
			check(maxf(_median(m, "kl"), _median(m, "kr")) <= 80.0, "%s: the knees are %.0f and %.0f: both are bent" % [nm, _median(m, "kl"), _median(m, "kr")])
		if nm == "method bk":
			check(_median(m, "down") <= -0.08, "%s: a knee is %+.2f m over its hip" % [nm, _median(m, "down")])
			check(_median(m, "behind") >= -0.06, "%s: a foot is %+.2f m over its knee: the board is not drawn up behind him" % [nm, _median(m, "behind")])
		# (of the backside and the fakie one the judges like the line, the back leg folded under him and all: "the only indy with a line of action"; there it is not asked)
		if nm == "indy fr":
			check(minf(_median(m, "kl"), _median(m, "kr")) >= 44.0 and _median(m, "along") <= 0.26 and _median(m, "high") >= 0.28, "%s: he sits on his heel: the back knee %.0f, the hips %.2f m towards the tail" % [nm, minf(_median(m, "kl"), _median(m, "kr")), _median(m, "along")])


func test_he_lies_over_with_the_wall_and_looks_for_it() -> void:
	var airs := await _airs()
	for nm: String in airs:
		if not nm.get_slice(" ", 0) in FIVE:
			continue
		var fr: Array = airs[nm]
		var T: float = float(fr[-1].t)
		var m := fr.filter(func(f): return float(f.t) > 0.40 * T and float(f.t) < 0.68 * T)
		# ("eyes on the coping by about 0.9 and kept": from 0.95 s of 1.7 on; it was 1.05)
		var l := fr.filter(func(f): return float(f.t) > 0.56 * T and float(f.lt) > 0.22)
		info[nm] = "board and man %.0f deg from level at the top (what he holds it by takes it to %.0f); the head %.0f deg from where he comes down, from 0.56 of the air on, and turned %.0f deg on the chest for it" % [_median(m, "lean"), _median(m, "deck"), _median(l, "look"), _median(l, "turned")]
		check(_median(m, "lean") >= 45.0, "%s: he sits on a board %.0f degrees from level" % [nm, _median(m, "lean")])
		# (who has it behind him, arched back in a method, looks over the shoulder for it as far as a neck goes; and no chin on the chest for what is right under him: his face would be gone)
		check(_median(l, "look") <= 58.0 or _median(l, "turned") >= 48.0, "%s: the head is %.0f degrees from where he comes down, and turned %.0f on the chest" % [nm, _median(l, "look"), _median(l, "turned")])


func test_something_of_it_is_left_as_he_comes_down() -> void:
	var airs := await _airs()
	for way: String in SIDES:
		var at := {}
		for g: String in FIVE:
			var nm := g + " " + way
			var e: Array = airs[nm].filter(func(f): return float(f.lt) >= 0.10)
			at[g] = e[-1].wor
			var b: Array = airs[nm].filter(func(f): return float(f.lt) >= 0.23)
			var kn := 0.5 * (float(b[-1].kl) + float(b[-1].kr))
			info[nm] = "knees %.0f 0.23 s before the wheels" % kn
			check(kn <= 80.0, "%s: he stands in the air, knees %.0f, 0.23 s before the wheels" % [nm, kn])
		var least := 9.0
		var which := ""
		for i in FIVE.size():
			for j in range(i + 1, FIVE.size()):
				var a := _rms(at[FIVE[i]], at[FIVE[j]])
				info["%s %s %s" % [FIVE[i], FIVE[j], way]] = "%.2f m" % a
				if a < least:
					least = a
					which = "%s and %s" % [FIVE[i], FIVE[j]]
		check(least >= 0.10, "%s (%s): %.2f m from each other a tenth of a second before the wheels" % [which, way, least])


func _between(fr: Array, a: float, b: float) -> Array:
	return fr.filter(func(f): return float(f.t) >= a and float(f.t) <= b)


func test_each_grab_has_its_own_clock() -> void:
	var airs := await _airs()
	for way: String in SIDES:
		var on := []
		var off := []
		for g: String in FIVE:
			var h: Array = (airs[g + " " + way] as Array).filter(func(f): return float(f.gw) > 0.95)
			check(h.size() > 20, "%s %s: no hold" % [g, way])
			if h.size() <= 20:
				continue
			on.append(float(h[0].t))
			off.append(float(h[-1].lt))
			info["%s %s" % [g, way]] = "the hand is on the board %.2f s after the lip and off it %.2f s before the wheels" % [on[-1], off[-1]]
			# (the judges: hand on at 0.28 to 0.5, off at 1.2 to 1.4 of 1.72)
			check(on[-1] >= 0.26 and on[-1] <= 0.54, "%s %s: the hand is there %.2f s after the lip" % [g, way, on[-1]])
			check(off[-1] >= 0.28 and off[-1] <= 0.54, "%s %s: the hand is off %.2f s before the wheels" % [g, way, off[-1]])
		if on.size() == FIVE.size():
			check(on.max() - on.min() >= 0.12, "%s: all hands are there within %.2f s" % [way, on.max() - on.min()])
			check(off.max() - off.min() >= 0.10, "%s: all hands are off within %.2f s" % [way, off.max() - off.min()])


func test_the_turn_is_led() -> void:
	var airs := await _airs()
	for way: String in ["bk", "fr"]:
		for g: String in FIVE:
			var l := _median(_between(airs[g + " " + way], 0.60, 0.90), "lead")
			info["%s %s" % [g, way]] = "the face is %.0f degrees ahead of the board's nose" % l
			# (a head turned a third of what a neck can, 25 degrees, is what is seen as looking ahead)
			check(l >= 25.0, "%s %s: the face is %.0f degrees ahead of the board's nose from 0.60 to 0.90" % [g, way, l])


## "Put some bend in the free arm, which is a straight rod"; "let that arm stretch and drift back with the turn rather than hang": three judges. A rod in the sheets is an arm bent less than about 25
## degrees; 35 is seen as bent. And it goes somewhere against the shoulders while he holds: 35 degrees, a third of a quarter turn seen from any side.
func test_the_free_arm_is_bent_and_goes_with_the_turn() -> void:
	var airs := await _airs()
	for way: String in ["bk", "fr"]:
		for g: String in FIVE:
			var m := _between(airs[g + " " + way], 0.55, 1.20)
			var far := 0.0
			for f: Dictionary in m:
				for f2: Dictionary in m:
					far = maxf(far, _angle(f.dir, f2.dir))
			info["%s %s" % [g, way]] = "bent %.0f degrees, goes %.0f" % [_median(m, "elbow"), far]
			check(_median(m, "elbow") >= 35.0, "%s %s: the free arm is bent %.0f degrees" % [g, way, _median(m, "elbow")])
			check(far >= 35.0, "%s %s: the free arm goes %.0f degrees against the chest from 0.55 to 1.20" % [g, way, far])


## No knee goes over. Tracked people in airs and grabs (tools/anim/people_legs.py, 738 pictures of thighs and of shins): 99 of 100 turn slower than 550 degrees a second, the fastest one 1542; what is
## over 1500 is 25 degrees from one picture to the next and is seen as a jump.
func test_no_knee_jumps() -> void:
	var airs := await _airs()
	for nm: String in airs:
		var worst := 0.0
		var what := ""
		var fr: Array = (airs[nm] as Array).filter(func(f): return float(f.t) > 0.10 and float(f.lt) > 0.10)
		for i in range(1, fr.size()):
			for j in 4:
				var v := _angle(fr[i].legs[j], fr[i - 1].legs[j]) * 60.0
				if v > worst:
					worst = v
					what = "%s at %.2f" % [["left thigh", "right thigh", "left shin", "right shin"][j], fr[i].t]
		info[nm] = "%.0f deg/s (%s)" % [worst, what]
		check(worst <= 1500.0, "%s: the %s turns %.0f degrees a second" % [nm, what, worst])


## The six that were worst of three.
func test_the_six_of_the_third_judges() -> void:
	var airs := await _airs()
	for nm: String in ["melon fr", "method fr"]:
		var m := _between(airs[nm], 0.65, 1.15)
		info[nm] = "chest %.0f degrees forward against the hips, the head %.2f m over the shoulders" % [_median(m, "flex"), _median(m, "hup")]
		check(_median(m, "flex") <= 22.0, "%s: folded %.0f degrees forward in the back" % [nm, _median(m, "flex")])
		check(_median(m, "hup") >= 0.11, "%s: the head hangs, %.2f m over the shoulders" % [nm, _median(m, "hup")])
	var t := _between(airs["tail bk"], 0.65, 1.12)
	var t2 := _between(airs["tail bk"], 0.88, 1.30)
	info["tail bk"] = "the nose %+.2f up, the front knee %.0f" % [_median(t, "nosey"), _median(t2, "kl")]
	check(_median(t, "nosey") >= -0.20, "tail bk: the nose points down (%+.2f)" % _median(t, "nosey"))
	check(_median(t2, "kl") <= 98.0, "tail bk: he stands on his front leg, knee %.0f" % _median(t2, "kl"))
	var st := _between(airs["stale bk"], 0.65, 0.95)
	info["stale bk"] = "the lower knee %+.2f m over its hip" % _median(st, "kneeup")
	check(_median(st, "kneeup") >= -0.16, "stale bk: he kneels, a knee %.2f m under its hip" % -_median(st, "kneeup"))
	var i := _between(airs["indy bk"], 0.70, 0.98)
	info["indy bk"] = "the board %.0f degrees off the line of the coping" % rad_to_deg(acos(clampf(_median(i, "nosex"), 0.0, 1.0)))
	check(_median(i, "nosex") <= 0.88, "indy bk: the board is seen end on, %.0f degrees off the coping's line" % rad_to_deg(acos(clampf(_median(i, "nosex"), 0.0, 1.0))))


## Three judges of the third pass, what is left in all ten airs, first: "from full fold to nearly straight legs in one or two pictures (1.35 to 1.58), then 0.2 to 0.3 s of standing and waiting, and all ten finish
## on the same straight-legged wide A, upright to the horizon and not to the wall. Wanted: opens slowly from letting go (about 0.45 s), meets it with bent knees that reach and then give, the torso leaning out
## to the flat with the wall's normal; a different arm in each grab."
func test_the_way_in_is_opened_slowly() -> void:
	var airs := await _airs()
	for way: String in ["bk", "fr"]:
		var arms := {}
		for g: String in FIVE:
			var nm := g + " " + way
			var fr: Array = airs[nm]
			var from := 0
			for i in fr.size():
				if float(fr[i].gw) > 0.95:
					from = i
			var kn := func(i: int) -> float: return 0.5 * (float(fr[i].kl) + float(fr[i].kr))
			var fast := 0.0
			var most := 0.0
			for i in range(from, fr.size()):
				most = maxf(most, kn.call(i))
				if i >= from + 6:
					fast = maxf(fast, (kn.call(i) - kn.call(i - 6)) / 0.1)
			var long := 0.0
			for i in range(from, fr.size()):
				if kn.call(i) > most - 8.0:
					long = float(fr[i].lt)
					break
			var end: Dictionary = fr[-1]
			for f: Dictionary in fr:
				if float(f.lt) >= 0.06:
					end = f
			var give: Array = _aft.get(nm, [999.0])
			info[nm] = "knees %.0f as he lets go, %.2f s before the wheels, %.0f at the most, as good as that %.2f s before them, at the fastest %.0f deg/s; %.0f as they touch, then down to %.0f; the trunk %.0f deg from the wall's normal" % [kn.call(from), fr[from].lt, most, long, fast, kn.call(fr.size() - 1), give.min(), end.wall]
			check(fast <= 250.0, "%s: his legs open at %.0f degrees a second (from a fold to straight in a tenth of a second is 400)" % [nm, fast])
			check(most <= 116.0, "%s: he meets the wall on straight legs, %.0f" % [nm, most])
			check(long <= 0.17, "%s: he stands and waits for it for %.2f s" % [nm, long])
			check(float(end.wall) <= 26.0, "%s: his trunk is %.0f degrees from the wall's normal" % [nm, end.wall])
			check(kn.call(fr.size() - 1) - float(give.min()) >= 15.0, "%s: the knees do not give, %.0f to %.0f" % [nm, kn.call(fr.size() - 1), give.min()])
			arms[g] = (_between(fr, float(fr[-1].t) - 0.14, float(fr[-1].t) - 0.06)[0] as Dictionary).arms
		for i in FIVE.size():
			for j in range(i + 1, FIVE.size()):
				var d := 0.0
				for k in 4:
					d += _angle(arms[FIVE[i]][k], arms[FIVE[j]][k]) / 4.0
				info["%s and %s %s, arms" % [FIVE[i], FIVE[j], way]] = "%.0f deg apart" % d
				check(d >= 14.0, "%s and %s (%s) come in with the same arms (%.0f degrees)" % [FIVE[i], FIVE[j], way, d])


## Three judges of the fifth round, first of all: "-0.05 to 0.18 is one picture in all ten airs: a plank leaning back, long legs, arms dangling, head thrown back. No compression, no shoulders winding, nothing
## announces which air is coming." People who leave a lip (work/tricks2/lip_people.py, five cuts of bowls): knees 78 degrees as they leave it (73 to 97: the stretch was before), 78 and 90 a tenth and 0.15 s
## later; the trunk over the legs at 132 degrees as they leave it (a plank is 180), 115 at 0.15 s (105 to 130); the shoulders 33 degrees (18 to 50) round against the hips, 13 by 0.15 s.
## (How straight his legs are as he leaves is said and not asked for: his are at 130 there, and t25 wants the stretch kept for the lip, knees over 135 in the 0.22 s before it.)
func test_he_leaves_the_lip_gathered_and_wound() -> void:
	var airs := await _airs()
	for g: String in FIVE:
		var tw := {}
		for way: String in SIDES:
			var fr: Array = airs[g + " " + way]
			var at := func(t: float) -> Dictionary:
				var b: Dictionary = fr[0]
				for f: Dictionary in fr:
					if absf(float(f.t) - t) < absf(float(b.t) - t):
						b = f
				return b
			var k := func(t: float) -> float: return 0.5 * (float(at.call(t).kl) + float(at.call(t).kr))
			tw[way] = float(at.call(0.07).twist)
			info["%s %s" % [g, way]] = "knees %.0f as he leaves, %.0f at 0.07 s, %.0f at 0.15 s; trunk over the legs %.0f, %.0f, %.0f; shoulders against hips %+.0f at 0.07 s" % [k.call(0.0), k.call(0.07), k.call(0.15), at.call(0.0).foldh, at.call(0.07).foldh, at.call(0.15).foldh, tw[way]]
			check(k.call(0.15) <= 96.0, "%s %s: 0.15 s after the lip his knees are at %.0f (people 78 to 100)" % [g, way, k.call(0.15)])
			check(float(at.call(0.0).foldh) <= 150.0, "%s %s: a plank leaves the lip, the trunk at %.0f to the legs (people 122 to 140)" % [g, way, at.call(0.0).foldh])
			check(float(at.call(0.15).foldh) <= 130.0, "%s %s: the trunk is at %.0f to the legs 0.15 s after it (people 105 to 130)" % [g, way, at.call(0.15).foldh])
		check(absf(wrapf(float(tw.bk) - float(tw.fr), -180.0, 180.0)) >= 24.0, "%s: backside and frontside begin with the same shoulders (%+.0f and %+.0f against the hips)" % [g, tw.bk, tw.fr])


## ... second: "the beginning is one and the same: head thrown back, straight legs, hand on the board at 0.30. Wanted: a coil, a look at the board, the shoulder drops towards the grab that comes, the board rises
## to the hand (differs by grab and by turn)."
func test_the_beginning_foretells_the_grab() -> void:
	var airs := await _airs()
	for way: String in ["bk", "fr"]:
		var looks := 0
		for g: String in FIVE:
			var nm := g + " " + way
			var fr: Array = airs[nm]
			var on := fr.size()
			for i in fr.size():
				if float(fr[i].gw) > 0.95:
					on = mini(on, i)
			check(on < fr.size(), "%s: no hold" % nm)
			if on >= fr.size():
				continue
			var eyes := 180.0
			var dip := 0.0
			var kn := 180.0
			for i in on + 1:
				eyes = minf(eyes, float(fr[i].toh))
				dip = maxf(dip, float(fr[i].dip))
				kn = 0.5 * (float(fr[i].kl) + float(fr[i].kr))
			var early: Dictionary = fr[mini(5, fr.size() - 1)]
			var before: Dictionary = fr[maxi(on - 5, 0)]
			info[nm] = "the hand is there %.2f s after the lip; before that he looks to within %.0f deg of it, its shoulder %.2f m under the other one, the board %.2f m from his hips 0.08 s before it (%.2f at the lip), knees %.0f" % [fr[on].t, eyes, dip, before.near, early.near, kn]
			check(float(fr[on].t) >= 0.30, "%s: the hand is on the board %.2f s after the lip" % [nm, fr[on].t])
			looks += int(eyes <= 50.0)
			check(eyes <= 50.0, "%s: he does not look at the board, %.0f degrees past it" % [nm, eyes])
			check(dip >= 0.06, "%s: the shoulder does not go down for it, %.2f m" % [nm, dip])
			check(float(before.near) <= 0.80 * float(early.near), "%s: the board does not come up to the hand, %.2f m from his hips (%.2f at the lip)" % [nm, before.near, early.near])
		check(looks >= 4, "%s: he looks at the board he takes hold of in %d of 5" % [way, looks])


## Three judges of the sixth round on the frontside airs: "both arms straight out in front like a sleepwalker at 0.03-0.17", "the free hand across the face" (method, melon, 0.27 to 0.42), "the grabbing hand
## goes over the front of the knee as for an indy and passes the legs to get behind" (stale). One hand is over the other as he goes up (people who leave a lip: 0.22 m over the shoulders and 0.26 under them),
## the arm that leads is bent, the free hand stays under the shoulders, and the way to a stale is a shin's and a hand's half thickness from the leg's axis.
func test_frontside_he_walks_not_in_his_sleep() -> void:
	var airs := await _airs()
	for g: String in FIVE:
		var fr: Array = airs[g + " fr"]
		var apart := INF
		var bend := 0.0
		var high := -INF
		var close := INF
		for f: Dictionary in fr:
			var t := float(f.t)
			if t > 0.09 and t < 0.18:
				apart = minf(apart, float(f.hl) - float(f.hr))
				bend = maxf(bend, float(f.bl))
			if t > 0.16 and t < 0.45:
				high = maxf(high, float(f.hr))
			if t > 0.14 and t < 0.35:
				close = minf(close, float(f.leg))
		info[g] = "from 0.10 to 0.17 s the front hand is %.2f m over the back one at the least, its elbow at %.0f at the most; the back hand %+.2f m over the shoulders at the most to 0.45 s, %.3f m from the axis of the back leg at the least to 0.35 s" % [apart, bend, high, close]
		check(apart >= 0.12, "%s: both hands before him, the front one %.2f m over the back one" % [g, apart])
		check(bend <= 130.0, "%s: the arm that leads is a rod, %.0f degrees" % [g, bend])
		if g in ["method", "melon"]:
			check(high <= 0.06, "%s: the free hand is %.2f m over his shoulders, before his face" % [g, high])
		if g == "stale":
			check(close >= 0.075, "%s: the hand goes through the leg, %.3f m from its axis" % [g, close])


## ... third: "the top has no accent (0.75 to 0.90): reached by 0.30 to 0.50 and carried round. Wanted: pulled to an extreme at 0.75 to 0.95 (tightens, the board drawn to the hand), held a beat, eased out; the trunk
## twisted against the hips."
func test_the_top_has_an_accent() -> void:
	var airs := await _airs()
	for way: String in ["bk", "fr"]:
		for g: String in FIVE:
			var nm := g + " " + way
			var fr: Array = airs[nm]
			var at := func(t: float) -> Dictionary:
				var b: Dictionary = fr[0]
				for f: Dictionary in fr:
					if absf(float(f.t) - t) < absf(float(b.t) - t):
						b = f
				return b
			var a: Dictionary = at.call(0.60)
			var top: Dictionary = at.call(0.90)
			var b: Dictionary = at.call(1.20)
			var up := _rms(a.loc, top.loc)
			var back := _rms(top.loc, b.loc)
			var turn := func(f: Dictionary) -> Quaternion: return ((f.rq as Quaternion).inverse() * (f.bq as Quaternion)).normalized()
			var bd: float = rad_to_deg((turn.call(a) as Quaternion).angle_to(turn.call(top)))
			info[nm] = "from 0.60 to 0.90 s the joints go %.2f m, the board %.0f deg, the twist %.0f deg; from there to 1.20 %.2f m" % [up, bd, absf(wrapf(float(top.twist) - float(a.twist), -180.0, 180.0)), back]
			check(up >= 0.12, "%s: nothing happens at the top, the joints go %.2f m" % [nm, up])
			check(back >= 0.10, "%s: it is not given back, %.2f m" % [nm, back])
			check(bd >= 10.0 or absf(wrapf(float(top.twist) - float(a.twist), -180.0, 180.0)) >= 15.0, "%s: the board goes %.0f degrees and the trunk twists %.0f" % [nm, bd, absf(wrapf(float(top.twist) - float(a.twist), -180.0, 180.0))])


## Up to the lip with GRAB pressed on the wall: how far the left shoulder is over the right one, along him, as he leaves it.
func _to_the_lip(sim0: SkaterSim, stick: Vector2, press: bool) -> float:
	var sim := SkaterSim.new()
	sim.setup(sim0.wq, sim0.edges)
	sim.reset(A.PIPE + Vector3(0, 0, 2.5), Vector3(0, 0, -1), 8.5, 7)
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	var who := A.Piper.new()
	var inp := SimInput.new()
	var got := 0.0
	var pressed := false
	for f in 120:
		for i in 2:
			sim.push_rest = 99.0
			who.tick(sim, inp)
			if press and sim.state == SkaterSim.S.RIDE and sim.up.y < 0.5 and sim.vel.y > 1.0:
				# (pressed with the stick that way, and let go of it: it steers)
				inp.x = stick.x if not pressed else 0.0
				inp.y = stick.y if not pressed else 0.0
				inp.grab = true
				pressed = true
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
			sim.events.clear()
		an.update(1.0 / 60.0, 1.0)
		if sim.state == SkaterSim.S.AIR and sim.vert_air:
			break
		got = ((an.rig.g[RiderRig.LUA] as Transform3D).origin - (an.rig.g[RiderRig.RUA] as Transform3D).origin).y
	an.queue_free()
	return got


## "He leaves as a straight leaning board and nothing in the body says which trick is coming. A real skater is already loading the grabbing shoulder at the lip."
func test_the_grab_is_in_him_at_the_lip() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	A.pipe_kit(k)
	var sim := await make_sim(k)
	var none := _to_the_lip(sim, Vector2.ZERO, false)
	var back := _to_the_lip(sim, Vector2.ZERO, true)
	var front := _to_the_lip(sim, Vector2(-1, 0), true)
	info["shoulders"] = "the left one %+.3f m over the right one as he leaves the lip; with an indy pressed on the wall %+.3f, with a melon %+.3f" % [none, back, front]
	# (4 cm: a shoulder 13 cm from the middle of him that is turned down 17 degrees, seen in a picture of 230 points as three of them)
	check(back >= none + 0.04, "indy: the shoulder of the hand that will hold is %.3f m down" % (back - none))
	check(front <= none - 0.04, "melon: the shoulder of the hand that will hold is %.3f m down" % (none - front))
