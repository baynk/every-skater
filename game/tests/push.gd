extends RefCounted
## The parts of a push on the drawn skeleton, in seconds and metres: foot off the board, down, on the ground, behind him, swung back,
## turned, on the board again. tools/anim/push_parts.py measures tracked skaters by the same rule (and these frames as well).
## Board space: x along travel, y up from the top of the deck, z to the toe side.

const ST := preload("res://tests/stance.gd")
const GROUND := 0.015          # the lower end of the shoe not higher than this over the ground: on it
const ON := 0.030              # ... over the deck, and inside its edges: on the board
const SHOE := 0.105            # heel and toe from the middle of the sole (the points that are tracked on people are 0.21 m apart)
const FLAT := 0.10             # a foot whose heel and toe are less apart than this, seen from above, hangs: it has no direction
const TAIL := 0.40             # the board's end from its middle


## One drawn frame.
static func take(an: RiderAnimator, sim: SkaterSim, t: float) -> Dictionary:
	var rig: RiderRig = an.rig
	var m: float = an.facing
	var b := 1 if m > 0.0 else 0
	var deck: Vector3 = an.board.transform * Vector3(0, RiderAnimator.DECK, 0)
	var f := ST.take(an, sim, t)
	f.deck = deck.y
	f.along = -(an.frame_pos.z + deck.z)      # (how far he has come: the skeleton is drawn in the frame that rolls along)
	f.push_t = sim.push_t
	f.push_on = sim.push_on
	f.hip_x = [_to((rig.g[RiderRig.LUL] as Transform3D).origin, deck, m), _to((rig.g[RiderRig.RUL] as Transform3D).origin, deck, m)]
	f.pel = ((f.hip_x[0] as Vector3) + f.hip_x[1]) * 0.5
	for k in 2:
		var bone: int = RiderRig.LF if k == 0 else RiderRig.RF
		var g: Transform3D = rig.g[bone]
		var q := (g.basis * rig.rest_g[bone].basis.inverse()).get_rotation_quaternion()
		var sole := g.origin - q * Vector3(0, rig.ankle_h, -rig.sole_shift)
		var tb: int = RiderRig.LT if k == 0 else RiderRig.RT
		var tq := (rig.g[tb].basis * rig.rest_g[tb].basis.inverse()).get_rotation_quaternion()
		# the shoe bends at the ball: what is in front of it goes with the toes
		var ball := sole + q * Vector3(0, 0, BALL)
		var j: Vector3 = rig.rest_g[tb].origin - rig.rest_g[bone].origin + Vector3(0, rig.ankle_h, -rig.sole_shift)
		j.x = 0.0
		var s := "p" if k == b else "s"
		f["sole_b" + s] = an.board.transform.affine_inverse() * sole - Vector3(0, RiderAnimator.DECK, 0)      # (on the board as it lies)
		f["ank_" + s + "x"] = _to(g.origin, deck, m)
		f["heel_" + s] = _to(sole - q * Vector3(0, 0, SHOE), deck, m)
		f["ball_" + s] = _to(ball, deck, m)
		f["toe_" + s] = _to(sole + q * Vector3(0, 0, SHOE), deck, m)
		var low := 9.0
		for e: Vector2 in SOLE:
			low = minf(low, (sole + q * Vector3(0, e.y, e.x)).y)
		for e: Vector2 in TOES:
			low = minf(low, (sole + q * j + tq * (Vector3(0, e.y, e.x) - j)).y)
		f["low_" + s] = low
		f["tip_" + s] = _to(sole + q * j + tq * (Vector3(0, TOES[2].y, TOES[2].x) - j), deck, m)
		f["arm_" + s] = [RiderRig.LUA, RiderRig.LLA, RiderRig.LH].map(func(x: int) -> Vector3: return _to(rig.g[x + (RiderRig.RUA - RiderRig.LUA if k == 1 else 0)].origin, deck, m))
	var v: Vector3 = f.toe_p - f.heel_p
	f.yaw = rad_to_deg(atan2(v.z, v.x))
	f.yaw_ok = Vector2(v.x, v.z).length() > FLAT
	f.pitch = rad_to_deg(atan2(v.y, Vector2(v.x, v.z).length()))
	f.low = f.low_p
	var mid: Vector3 = (f.heel_p + f.toe_p) * 0.5
	f.on = minf((f.heel_p as Vector3).y, (f.toe_p as Vector3).y) > -0.02 and maxf((f.heel_p as Vector3).y, (f.toe_p as Vector3).y) < ON + 0.03 and minf((f.heel_p as Vector3).y, (f.toe_p as Vector3).y) < ON and absf(mid.z) < 0.14 and absf(mid.x) < TAIL + 0.02
	f.knee_s = f.knee_l if b == 1 else f.knee_r
	f.knee_p = f.knee_r if b == 1 else f.knee_l
	return f


const BALL := 0.060            # from the middle of the sole to its ball
# the sole of his shoe (measured on the mesh): so far in front of its middle, so high; the second list goes with the toes
const SOLE := [Vector2(-0.119, 0.008), Vector2(-0.099, 0.003), Vector2(-0.02, 0.0), Vector2(0.041, 0.001), Vector2(0.101, 0.002)]
const TOES := [Vector2(0.141, 0.005), Vector2(0.161, 0.009), Vector2(0.181, 0.0136), Vector2(0.190, 0.020)]


static func _to(p: Vector3, deck: Vector3, m: float) -> Vector3:
	return Vector3(-(p.z - deck.z), p.y - deck.y, (p.x - deck.x) * m)


## The pushes in a list of frames: [first frame off the board, first on the ground, first off it again, first on the board again].
static func find(L: Array) -> Array:
	var out: Array = []
	var n := L.size()
	var i := 1
	while i < n:
		if L[i - 1].on and not L[i].on:
			var k := i
			while k < n and not L[k].on and float(L[k].low) > GROUND:
				k += 1
			if k >= n or L[k].on:
				i = maxi(k, i + 1)
				continue
			var g := k
			while g + 1 < n and not L[g + 1].on and float(L[g + 1].low) <= GROUND:
				g += 1
			var e := g + 1
			# (two in a row: down again without having been on the board. What is told of people's pushes is told of one by itself: these are
			# left out here, `doubles` has them)
			var again := false
			while e < n and not L[e].on:
				if float(L[e].low) <= GROUND and e > g + 6:
					again = true
				e += 1
			if e >= n:
				break
			if not again:
				out.append([i, k, g + 1, e])
			i = e
		i += 1
	return out


## Pushes that follow one another without the foot on the board between them: [first frame off the board, how often it was down, first on it again].
static func doubles(L: Array) -> Array:
	var out: Array = []
	var i := 1
	while i < L.size():
		if L[i - 1].on and not L[i].on:
			var e := i
			var n := 0
			var was := false
			var up := 99
			while e < L.size() and not L[e].on:
				var down: bool = float(L[e].low) <= GROUND
				if down and not was and up > 6:
					n += 1
				up = 0 if down else up + 1
				was = down
				e += 1
			if n >= 2:
				out.append([i, n, e])
			i = e
		i += 1
	return out


## The parts of one push.
static func parts(L: Array, ev: Array) -> Dictionary:
	var r := {}
	var off: Dictionary = L[ev[0]]
	var pl: Dictionary = L[ev[1]]
	var to: Dictionary = L[ev[2]]
	var on: Dictionary = L[ev[3]]
	r.off_s = pl.t - off.t
	r.ground_s = to.t - pl.t
	r.ground_m = (pl.ball_p as Vector3).x - (to.ball_p as Vector3).x
	r.plant_x = (pl.ank_px as Vector3).x
	r.plant_to_stand = (pl.ank_px as Vector3).x - (pl.ank_sx as Vector3).x
	r.plant_z = (pl.ank_px as Vector3).z
	r.off_x = (to.ank_px as Vector3).x
	r.off_to_stand = (to.ank_px as Vector3).x - (to.ank_sx as Vector3).x
	r.back_x = 9.0
	r.high_heel = -9.0
	r.high_low = -9.0
	r.behind_s = 0.0
	r.pitch_back = 90.0
	r.knee_p_min = 180.0
	var fast := 0.0
	for k in range(int(ev[2]), int(ev[3]) + 1):
		var f: Dictionary = L[k]
		var a: Vector3 = f.ank_px
		if a.x < r.back_x:
			r.back_x = a.x
			r.back_s = f.t - to.t
		if (f.heel_p as Vector3).y + f.deck > r.high_heel:
			r.high_heel = (f.heel_p as Vector3).y + f.deck
			r.high_s = f.t - to.t
			r.high_x = a.x
		r.high_low = maxf(r.high_low, f.low)
		if a.x < -TAIL:
			r.behind_s = f.t - to.t
		r.pitch_back = minf(r.pitch_back, f.pitch)
		r.knee_p_min = minf(r.knee_p_min, f.knee_p)
		if k >= int(ev[2]) + 4:
			var d: Vector3 = (L[k].ank_px as Vector3) - (L[k - 4].ank_px as Vector3)
			fast = maxf(fast, d.length() * 15.0)
	r.fast = fast
	r.back_tail = -r.back_x - TAIL
	r.air_s = on.t - to.t
	r.swing_s = r.air_s - r.back_s
	r.land_x = (on.ank_px as Vector3).x
	r.land_to_stand = (on.ank_px as Vector3).x - (on.ank_sx as Vector3).x
	# the direction of the foot: on the ground, and on the board; when has it gone half of the way from one to the other?
	var mid: Dictionary = L[int(lerpf(float(ev[1]), float(ev[2]), 0.6))]
	r.yaw_ground = mid.yaw
	var fin := 0.0
	var nf := 0
	for k in range(int(ev[3]), mini(int(ev[3]) + 6, L.size())):
		fin += L[k].yaw
		nf += 1
	fin /= maxf(nf, 1)
	r.yaw_land = fin
	r.yaw_touch = on.yaw
	var half: float = (float(mid.yaw) + fin) / 2.0
	for k in range(int(ev[2]), int(ev[3]) + 1):
		if L[k].yaw_ok and (float(L[k].yaw) < half) == (float(mid.yaw) < half):
			r.turn_before_s = on.t - L[k].t
			r.turn_after_s = L[k].t - to.t
			r.turn_x = (L[k].ank_px as Vector3).x
	r.knee_s_plant = pl.knee_s
	r.knee_s_min = 180.0
	r.hip_min = 9.0
	r.knee_p_off = 0.0
	for k in range(int(ev[1]), mini(int(ev[2]) + 8, L.size())):
		r.knee_s_min = minf(r.knee_s_min, L[k].knee_s)
		r.hip_min = minf(r.hip_min, L[k].hip)
		if k <= int(ev[2]) + 4:
			r.knee_p_off = maxf(r.knee_p_off, L[k].knee_p)
	r.knee_s_land = on.knee_s
	r.pel_plant = _pel(pl) - (pl.ank_sx as Vector3).x
	r.pel_off = _pel(to) - (to.ank_sx as Vector3).x
	r.hip_plant = pl.hip
	r.hip_off = to.hip
	r.hip_land = on.hip
	r.trunk_plant = pl.trunk
	r.trunk_off = to.trunk
	r.trunk_land = on.trunk
	r.speed = pl.speed
	r.push_on = pl.push_on
	r.whole_s = on.t - off.t
	# the arms: the hands ahead of and under their shoulders at the toe-off, and how far ahead at most
	r.reach_most = -9.0
	for s: String in ["p", "s"]:
		var arm: Array = to["arm_" + s]
		var sh: Vector3 = arm[0]
		var el: Vector3 = arm[1]
		var wr: Vector3 = arm[2]
		var n := "p" if s == "p" else "o"      # (the pushing side, the other)
		r["reach_" + n] = wr.x - sh.x
		r["drop_" + n] = sh.y - wr.y
		r["elbow_" + n] = rad_to_deg((sh - el).angle_to(wr - el))
		for k in range(int(ev[1]), mini(int(ev[2]) + 16, L.size())):
			var b: Array = L[k]["arm_" + s]
			r.reach_most = maxf(r.reach_most, (b[2] as Vector3).x - (b[0] as Vector3).x)
	return r


## How far the middle of the hips is ahead of the board's.
static func _pel(f: Dictionary) -> float:
	return f.pel.x


## Frames in the form of research/track/*.json, for tools/anim/push_parts.py.
static func as_track(L: Array, name: String) -> Dictionary:
	var out := {"name": name, "fps": 60, "board": {"length": TAIL * 2.0, "deck_height_rolling": L[0].deck}, "frames": []}
	var v3 := func(p: Vector3) -> Array: return [snappedf(p.x, 0.0001), snappedf(p.y, 0.0001), snappedf(p.z, 0.0001)]
	for f: Dictionary in L:
		out.frames.append({"t": f.t, "joints": {"ankle_r": v3.call(f.ank_px), "heel_r": v3.call(f.heel_p), "toe_r": v3.call(f.toe_p), "ankle_l": v3.call(f.ank_sx), "heel_l": v3.call(f.heel_s), "toe_l": v3.call(f.toe_s),
			"shoulder_r": v3.call(f.arm_p[0]), "elbow_r": v3.call(f.arm_p[1]), "wrist_r": v3.call(f.arm_p[2]), "shoulder_l": v3.call(f.arm_s[0]), "elbow_l": v3.call(f.arm_s[1]), "wrist_l": v3.call(f.arm_s[2]), "hip_l": v3.call(f.hip_x[0]), "hip_r": v3.call(f.hip_x[1])},
			"angles": {"knee_l": f.knee_s, "knee_r": f.knee_p, "trunk_lean": f.trunk, "trunk_along": 0.0, "hip_height": f.hip},
			"foot_contact": {"front": true, "back": f.on}, "speed": f.speed, "push_t": f.push_t})
	return out
