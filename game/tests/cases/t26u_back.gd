extends TestCase
## Getting back in haste (round 6: the pair judges of round 5 on r02, three of three: "hard cut from lying on his face to riding between two frames"). Who asks twice is on his board in that tick,
## wherever he lies; what is drawn goes on from how he is drawn then: he comes up on to it. Never dark and nothing of another picture over it (t38: two older panels). Written before it.

const Lab := preload("res://tests/t26_lab.gd")
const CASES := ["flat 6 nose", "flat 8 crooked", "flat 8 manual", "flat 6 sideways", "ledge 7.0", "kerb 6.0", "drop 1.5 at 7", "stairs 5.0", "rail 8 left", "wall 7.0", "down bank 5", "flat 4 flip"]
const DT := 1.0 / 60.0

static var _rows: Array = []


## Each twice: asked as he tumbles (0.3 and 0.55 s after the blow) and as he lies (1.2 and 1.45).
func _all() -> Array:
	if _rows.is_empty():
		var lab: Dictionary = await Lab.open(holder)
		var cams: Array = []
		lab.probe.each = func(ses: Session, _n: int) -> void:
			var c := ses.cam.global_transform
			var hips: Vector3 = ses.anim.global_transform * ses.anim.rig.g[RiderRig.HIPS].origin
			var p := c.affine_inverse() * hips
			var hh := tan(deg_to_rad(ses.cam.fov) * 0.5)
			cams.append([ses.sim.time, c, Vector2(p.x / maxf(-p.z, 0.01) / (hh * 16.0 / 9.0), p.y / maxf(-p.z, 0.01) / hh) if p.z < -0.2 else Vector2(9, 9), ses.fall.active])
		for c: Dictionary in Lab.cases():
			if not c.name in CASES:
				continue
			for at: float in [0.3, 1.2]:
				cams.clear()
				var rec: Dictionary = await Lab.stage(lab, c, tree, 9.0, at, 70)
				if rec.frames.is_empty() or rec.after.size() < 30 or not rec.note.has("up"):
					continue
				var wq: WorldQuery = lab.session.sim.wq
				var fr: Array = [rec.frames[-1]] + rec.after.slice(0, 60)
				var m := {"name": "%s at %.1f" % [c.name, at], "cut": rec.note.a_cut, "hips": 0.0, "hips_at": 0.0, "turn": 0.0, "turn_who": "", "turn_at": 0.0, "under": 0.0, "under_who": "", "far": 0.0, "on": -1.0, "up": -1.0}
				m.far = _flat(fr[0].p[RiderRig.HIPS] - rec.after[0].sim).length()
				m.board_far = minf(3.0, _flat((fr[0].board as Transform3D).origin - rec.after[0].sim).length())
				for i in range(1, fr.size()):
					var t := i * DT
					var h: float = (fr[i].p[RiderRig.HIPS] as Vector3).distance_to(fr[i - 1].p[RiderRig.HIPS])
					if h > m.hips:
						m.hips = h
						m.hips_at = t
					for k in RiderRig.CORE.size():
						var a := rad_to_deg((fr[i].q[k] as Quaternion).angle_to(fr[i - 1].q[k]))
						if a > m.turn:
							m.turn = a
							m.turn_who = RiderRig.CORE[k]
							m.turn_at = t
					if i >= 1:
						for k: int in [RiderRig.LH, RiderRig.RH, RiderRig.LLA, RiderRig.RLA, RiderRig.LLL, RiderRig.RLL, RiderRig.LF, RiderRig.RF, RiderRig.HIPS, RiderRig.UCHEST, 22]:
							var p: Vector3 = fr[i].p[k]
							if wq.ray(p + Vector3.UP * 1.2, p) and not wq.ray(p, p + Vector3.UP * 0.6):
								var d := wq.hit_pos.y - p.y
								if d > m.under:
									m.under = d
									m.under_who = "%s@%.2f" % [k, t]
						var b: Transform3D = fr[i].board
						var on := true
						for k: int in [RiderRig.LF, RiderRig.RF]:
							var l := b.affine_inverse() * (fr[i].p[k] as Vector3)
							on = on and absf(l.x) < 0.22 and absf(l.z) < 0.48 and l.y > 0.02 and l.y < 0.26
						if on and m.on < 0.0:
							m.on = t
						elif not on and t < 0.9:
							m.on = -1.0
						var u: float = ((fr[i].p[RiderRig.UCHEST] as Vector3) - fr[i].p[RiderRig.HIPS]).normalized().y
						if m.up < 0.0 and u > 0.75 and fr[i].p[RiderRig.HIPS].y - minf(fr[i].p[RiderRig.LF].y, fr[i].p[RiderRig.RF].y) > 0.60:
							m.up = t
				# what holds him up until both feet are on it, how quickly his hips go up, whether a hand pushes him, whether one foot is on it before the other; and the board on its way
				m.chain = rec.note.get("chain", false)
				m.lay = rec.frames[-1].p[RiderRig.HIPS].y - rec.after[0].sim.y < 0.40 and ((rec.frames[-1].p[RiderRig.HIPS] as Vector3) - (rec.frames[-2].p[RiderRig.HIPS] as Vector3)).length() < 0.025
				m.rises = 0.0
				m.floats = 0
				m.hands = 0
				m.one = 0
				m.tips = 0
				m.lifts = 0.0
				m.rolls = 0.0
				# (what one sees of a leg from a picture to the next, at 20 of them a second, while he steps on)
				m.knee = 0.0
				m.knee_at = 0.0
				m.ankle = 0.0
				m.ankle_at = 0.0
				for i in range(24, fr.size()):
					for k: int in [RiderRig.LLL, RiderRig.RLL, RiderRig.LF, RiderRig.RF]:
						var far := (fr[i].p[k] as Vector3).distance_to(fr[i - 3].p[k])
						var who := "knee" if k == RiderRig.LLL or k == RiderRig.RLL else "ankle"
						if far > m[who]:
							m[who] = far
							m[who + "_at"] = i * DT
				for i in range(1, fr.size()):
					var t := i * DT
					m.rises = maxf(m.rises, (fr[i].p[RiderRig.HIPS].y - fr[i - 1].p[RiderRig.HIPS].y) * 60.0)
					var b: Transform3D = fr[i].board
					var feet := 0
					for k: int in [RiderRig.LF, RiderRig.RF]:
						var l := b.affine_inverse() * (fr[i].p[k] as Vector3)
						feet += int(absf(l.x) < 0.22 and absf(l.z) < 0.48 and l.y > 0.14 and l.y < 0.26)
					var held := feet
					for e: Array in [[RiderRig.LH, 0.15], [RiderRig.RH, 0.15], [RiderRig.LLA, 0.13], [RiderRig.RLA, 0.13], [RiderRig.LLL, 0.17], [RiderRig.RLL, 0.17], [RiderRig.LF, 0.18], [RiderRig.RF, 0.18], [RiderRig.HIPS, 0.24], [RiderRig.UCHEST, 0.28]]:
						var p: Vector3 = fr[i].p[e[0]]
						if wq.ray(p + Vector3.UP * 0.1, p - Vector3.UP * float(e[1])):
							held += 1
							if e[0] == RiderRig.LH or e[0] == RiderRig.RH:
								m.hands += int(t < 0.9 and fr[i].p[RiderRig.HIPS].y - wq.hit_pos.y > 0.28)
					if t < 0.9 and held == 0:
						m.floats += 1
					m.one += int(feet == 1 and t < 1.1)
					var was: Transform3D = fr[i - 1].board
					m.rolls = maxf(m.rolls, _flat(was.origin - b.origin).length() * 60.0 if was.origin.distance_to(b.origin) < 1.5 else 0.0)
					if t > 0.25 and t < 1.2:
						m.tips += int(b.basis.y.normalized().y < 0.90)
						if wq.ray(b.origin + Vector3.UP * 0.3, b.origin - Vector3.UP * 0.6):
							m.lifts = maxf(m.lifts, b.origin.y - wq.hit_pos.y)
				# the camera from a picture before to a second after
				m.cam_turn = 0.0
				m.cam_move = 0.0
				m.off = 0.0
				for i in range(1, cams.size()):
					var t: float = cams[i][0] - rec.after[0].t
					if t < -0.02 or t > 1.0:
						continue
					m.cam_turn = maxf(m.cam_turn, rad_to_deg((cams[i][1] as Transform3D).basis.get_rotation_quaternion().angle_to((cams[i - 1][1] as Transform3D).basis.get_rotation_quaternion())))
					m.cam_move = maxf(m.cam_move, (cams[i][1] as Transform3D).origin.distance_to((cams[i - 1][1] as Transform3D).origin))
					m.off = maxf(m.off, maxf(absf((cams[i][2] as Vector2).x), absf((cams[i][2] as Vector2).y)))
				_rows.append(m)
		lab.probe.each = Callable()
	return _rows


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


## Nothing jumps: from no picture to the next do his hips go further than a tenth of a metre, or a part of him turn by more than people's do (24 degrees, as on foot).
func test_he_comes_up_and_is_not_put_there() -> void:
	var rows := await _all()
	check(rows.size() >= 16, "only %d" % rows.size())
	var cuts := 0
	for m: Dictionary in rows:
		if m.cut:
			cuts += 1
			check(m.far > 1.7, "%s: a cut, and he is put %.2f m from where he lay" % [m.name, m.far])
			continue
		check(m.hips <= 0.10, "%s: his hips go %.3f m in a picture (%.2f s)" % [m.name, m.hips, m.hips_at])
		check(m.turn <= 24.0, "%s: %s turns %.0f degrees in a picture (%.2f s)" % [m.name, m.turn_who, m.turn, m.turn_at])
	info["of_cuts"] = [rows.size(), cuts]
	info["hips_turn_worst"] = [rows.map(func(m: Dictionary) -> float: return m.hips).max(), rows.map(func(m: Dictionary) -> float: return m.turn).max()]


## ... nothing of him goes under the ground on the way.
func test_not_through_the_ground() -> void:
	for m: Dictionary in await _all():
		check(m.under <= 0.03, "%s: %s %.3f m under the ground" % [m.name, m.under_who, m.under])


## ... and it is over soon. Who is put on it as he tumbles has both feet on it after four tenths of a second and stands soon after. (It was three tenths: the panel that took it, 28 to 0, named "from
## propped up or sitting to squatting on the board, too fast and without a visible step on"; rounds/06/back_judges.) Who lies there gets up by a chain that is seen, and that takes a second (the last
## critic of round 6: "he floats up"; the brief of round 7: what is drawn may be up to about a second behind the simulation).
func test_he_is_on_it_soon() -> void:
	for m: Dictionary in await _all():
		if m.cut:
			continue
		# (who is put a metre off and more needs longer: no hips go faster than the first test lets them)
		# (nor has whose board has to come two or three metres it under his feet before it is there)
		var more := 0.30 * maxf(0.0, float(m.far) - 0.8) + 0.12 * maxf(0.0, float(m.board_far) - 1.6)
		var lag := 0.48 if m.chain else 0.0
		check(m.on >= 0.0 and m.on <= 0.42 + lag + more, "%s: both feet on the board after %.2f s (%.2f m off)" % [m.name, m.on, m.far])
		check(m.up >= 0.0 and m.up <= 0.62 + lag + more, "%s: upright on it after %.2f s (%.2f m off)" % [m.name, m.up, m.far])
	info["on_up"] = (await _all()).map(func(m: Dictionary) -> Array: return [m.name, snappedf(m.on, 0.01), snappedf(m.up, 0.01)])


## ... and the camera goes on: it neither turns by more than five degrees a picture nor goes further than 0.3 m, and he stays in the middle of the picture.
func test_the_camera_goes_on() -> void:
	var rows := (await _all()).filter(func(m: Dictionary) -> bool: return not m.cut)
	for m: Dictionary in rows:
		check(m.cam_turn <= 5.0, "%s: the camera turns by %.1f degrees in a picture" % [m.name, m.cam_turn])
		check(m.cam_move <= 0.30, "%s: the camera goes %.2f m in a picture" % [m.name, m.cam_move])
		check(m.off <= 0.75, "%s: he is %.2f from the middle of the picture (1 is its edge)" % [m.name, m.off])
	info["cam_turn_move_off"] = [snappedf(rows.map(func(m: Dictionary) -> float: return m.cam_turn).max(), 0.1), snappedf(rows.map(func(m: Dictionary) -> float: return m.cam_move).max(), 0.01), snappedf(rows.map(func(m: Dictionary) -> float: return m.off).max(), 0.01)]


## Round 7 (the last critic of round 6: "from lying flat at 3.1 s to squatting on the board at 3.3 s: he floats up and the board slides under him"): who lies there gets up by a chain that is
## seen: something of him is on the ground or on his board all the way, his hips go up no quicker than he pushes them, a hand is down while they go up, one foot is on it before the other.
func test_a_chain_that_is_seen() -> void:
	var rows := (await _all()).filter(func(m: Dictionary) -> bool: return not m.cut and m.lay)
	check(rows.size() >= 8, "only %d lie there" % rows.size())
	for m: Dictionary in rows:
		check(m.rises <= 2.6, "%s: his hips go up at %.1f m/s" % [m.name, m.rises])
		# (one foot for the other)
		check(m.floats <= 3, "%s: nothing holds him up in %d pictures" % [m.name, m.floats])
		check(m.one >= 4, "%s: one foot on the board for %d pictures" % [m.name, m.one])
	var hands := rows.filter(func(m: Dictionary) -> bool: return m.hands >= 5)
	check(hands.size() >= rows.size() * 0.7, "a hand pushes him up in %d of %d" % [hands.size(), rows.size()])
	info["rises_floats_hands_one"] = rows.map(func(m: Dictionary) -> Array: return [m.name, snappedf(m.rises, 0.1), m.floats, m.hands, m.one])


## ... and the legs go over the board and do not jump on to it: in none of 20 pictures a second does a knee go further than a quarter of a metre, or an ankle (three judges of round 7 on the
## version that won 30 to 0: "the legs jump from stretched or kneeling to a squat on the board in one picture"; it was 0.29 m in the middle and 0.34 at most).
func test_the_legs_do_not_jump() -> void:
	var rows := (await _all()).filter(func(m: Dictionary) -> bool: return not m.cut and m.chain)
	check(rows.size() >= 8, "only %d" % rows.size())
	for m: Dictionary in rows:
		check(m.knee <= 0.25, "%s: a knee goes %.2f m in a twentieth of a second (%.2f s)" % [m.name, m.knee, m.knee_at])
		check(m.ankle <= 0.25, "%s: an ankle goes %.2f m in a twentieth of a second (%.2f s)" % [m.name, m.ankle, m.ankle_at])
	var kn: Array = rows.map(func(m: Dictionary) -> float: return snappedf(m.knee, 0.01))
	var an: Array = rows.map(func(m: Dictionary) -> float: return snappedf(m.ankle, 0.01))
	kn.sort()
	an.sort()
	info["knees"] = kn
	info["ankles"] = an


## ... also who comes down on the ground just then and slides a little faster: r02 on the joined tree of round 7 (3.3 m/s, 1.6 m/s down, 0.34 m over the ground; in the version the judges saw he
## lay flat) was drawn as in round 6 again, lying to squatting in three pictures.
func test_who_still_slides() -> void:
	for m: Dictionary in await _all():
		if m.name in ["flat 8 crooked at 0.3", "wall 7.0 at 0.3"]:
			check(m.chain, "%s: not by the chain" % m.name)


## ... and his board comes on its wheels, along the ground.
func test_the_board_rolls_to_him() -> void:
	var rows := (await _all()).filter(func(m: Dictionary) -> bool: return not m.cut)
	for m: Dictionary in rows:
		check(m.tips == 0, "%s: on its side in %d pictures" % [m.name, m.tips])
		check(m.lifts <= 0.06, "%s: %.2f m over the ground" % [m.name, m.lifts])
		check(m.rolls <= 9.0, "%s: it rolls at %.1f m/s" % [m.name, m.rolls])
	info["tips_lifts_rolls"] = rows.map(func(m: Dictionary) -> Array: return [m.name, m.tips, snappedf(m.lifts, 0.01), snappedf(m.rolls, 0.1)])


## ... and whoever pushes at once, or pops again, is not held up (the simulation knows nothing of it) and not put anywhere: what is drawn is there the sooner.
func test_who_pushes_at_once() -> void:
	var lab: Dictionary = await Lab.open(holder)
	var out: Array = []
	for how: String in ["push", "pop"]:
		lab.hands = func(inp: SimInput, t: float) -> void:
			if how == "push":
				lab.session.sim.push_rest = 0.0
				inp.y = 1.0
			else:
				inp.pop = t > 0.12 and t < 0.32
		for c: Dictionary in Lab.cases():
			if not c.name in ["flat 6 nose", "flat 8 manual", "flat 6 sideways", "kerb 6.0", "stairs 5.0"]:
				continue
			var rec: Dictionary = await Lab.stage(lab, c, tree, 9.0, 1.2, 80)
			if rec.after.size() < 40 or not rec.note.has("up") or not rec.note.get("chain", false):
				continue
			var fr: Array = [rec.frames[-1]] + rec.after.slice(0, 70)
			var hips := 0.0
			var turn := 0.0
			var who := ""
			var late := 0.0
			for i in range(1, fr.size()):
				var go: Vector3 = fr[i].sim - fr[i - 1].sim
				hips = maxf(hips, ((fr[i].p[RiderRig.HIPS] - fr[i - 1].p[RiderRig.HIPS]) as Vector3).length() - go.length())
				for k in RiderRig.CORE.size():
					var a := rad_to_deg((fr[i].q[k] as Quaternion).angle_to(fr[i - 1].q[k]))
					if a > turn:
						turn = a
						who = "%s %.2f" % [RiderRig.CORE[k], i * DT]
				var away := _flat(fr[i].p[RiderRig.HIPS] - fr[i].sim).length()
				if i * DT > 0.95:
					late = maxf(late, away)
			var v: float = _flat(fr[-1].sim - fr[-2].sim).length() * 60.0
			out.append([how, c.name, snappedf(hips, 0.01), snappedf(turn, 1.0), who, snappedf(late, 0.01), snappedf(v, 0.1)])
			check(hips <= 0.13, "%s, %s: his hips go %.2f m further than he does in a picture" % [how, c.name, hips])
			check(turn <= 34.0, "%s, %s: %s turns %.0f degrees in a picture" % [how, c.name, who, turn])
			check(late <= 0.45, "%s, %s: %.2f m from his board after a second" % [how, c.name, late])
			if how == "push":
				check(v > 0.5, "%s: he does not go (%.1f m/s)" % [c.name, v])
	lab.erase("hands")
	info["hips_turn_late"] = out
	check(out.size() >= 8, "only %d" % out.size())
