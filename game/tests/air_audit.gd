extends "res://tests/motion_audit.gd"
## What the body does between the crouch and the ride away, measured on the drawn skeleton: how long and how deep a crouch is
## seen, what the knees give in a landing, whether he bends and stretches up a wall or stands there, how much of him moves in an
## air and whether any pose is held, where each shoe is in a flip, arms over the head, arms and head beside walls and pillars, the
## wallride. (The same of tracked people: work/bodyb/air_people.py.)
##   godot --headless --path game -s res://tests/air_audit.gd -- [--json ABS.json] [--only PART] [--frames NAME]

const WALL := preload("res://tests/wall_audit.gd")
const LOW := 0.12                # metres lower than rolling: a crouch that can be seen
const STILL := 8.0               # degrees: as long as nothing is further off than this, it is the same pose
const FLIP_IDS := {"kickflip": [0, 0], "heelflip": [1, 0], "shove": [0, -1], "fs_shove": [0, 1], "treflip": [-1, -1], "laser": [1, -1], "hardflip": [-1, 1], "inward": [1, 1]}
const PX := -70.0                # the row of pillars
const PIPE := Vector3(0, 0, 200)  # the middle of a halfpipe (the one of cases/t28_pump.gd: 2.23 m to the coping, 6 m of flat)
const COPING := 2.233

var rep := {}
var extra: Array = []            # kits added to the one of motion_audit.gd


func build() -> TestKit:
	var k := super()
	# pillars to go past: 0.6 m square, the first 10 m on, then every 7 m
	var holder := Node3D.new()
	root.add_child(holder)
	var p := TestKit.new(holder)
	for i in 8:
		p.box("concrete", Vector3(PX - 0.3, 0, -6.0 - i * 7.0), Vector3(PX + 0.3, 4.0, -5.4 - i * 7.0), false)
	# a bigger wall to ride on and a quarter high enough for a long air
	p.quarter("concrete", Vector3(-20, 0, 40), Vector3(0, 0, 1), 16, 2.6, 88.0, 3.0)
	pipe_kit(p)
	p.commit()
	extra.append(p)
	return k


static func pipe_kit(p: TestKit) -> void:
	p.plane("smooth", PIPE.x - 30, PIPE.z - 3, PIPE.x + 30, PIPE.z + 3)
	p.quarter("smooth", PIPE + Vector3(0, 0, -3), Vector3(0, 0, -1), 60.0, 2.4, 86.0, 6.0)
	p.quarter("smooth", PIPE + Vector3(0, 0, 3), Vector3(0, 0, 1), 60.0, 2.4, 86.0, 6.0)


# ---- what is measured -----------------------------------------------------------------------

static func _deg(a: Vector3, b: Vector3) -> float:
	return rad_to_deg(a.angle_to(b))


static func _bend(a: Vector3, b: Vector3, c: Vector3) -> float:
	return rad_to_deg((a - b).angle_to(c - b))


## One drawn frame.
static func body(an: RiderAnimator, sim: SkaterSim, t: float) -> Dictionary:
	var rig: RiderRig = an.rig
	var G: Array = rig.g
	var W := an.global_transform
	var P := {}
	for b: Array in [["hip_l", RiderRig.LUL], ["hip_r", RiderRig.RUL], ["knee_l", RiderRig.LLL], ["knee_r", RiderRig.RLL], ["ank_l", RiderRig.LF], ["ank_r", RiderRig.RF],
			["sho_l", RiderRig.LUA], ["sho_r", RiderRig.RUA], ["elb_l", RiderRig.LLA], ["elb_r", RiderRig.RLA], ["wri_l", RiderRig.LH], ["wri_r", RiderRig.RH], ["neck", RiderRig.NECK]]:
		P[b[0]] = (G[b[1]] as Transform3D).origin
	var top: Vector3 = G[RiderRig.HEAD] * (rig.rest_g[RiderRig.HEAD].affine_inverse() * Vector3(0, 1.82, 0.03))
	var mid: Vector3 = G[RiderRig.HEAD] * (rig.rest_g[RiderRig.HEAD].affine_inverse() * Vector3(0, 1.70, 0.05))
	var pel: Vector3 = (P.hip_l + P.hip_r) * 0.5
	var bx := an.board.transform
	var deck: Vector3 = bx * Vector3(0, RiderAnimator.DECK, 0)
	var up: Vector3 = (P.neck - pel).normalized()
	var sh: Vector3 = P.sho_r - P.sho_l
	var x := (sh - up * sh.dot(up)).normalized()
	var z := x.cross(up)
	var f := "l" if an.facing > 0.0 else "r"
	var b := "r" if an.facing > 0.0 else "l"
	var Fx: Vector3 = (an.C.basis * Vector3.RIGHT).normalized() * an.facing      # to his toe side
	var Fu: Vector3 = (an.C.basis * Vector3.UP).normalized()
	var Fz: Vector3 = (an.C.basis * Vector3.FORWARD).normalized()
	var o := {"t": t, "st": sim.state, "air_t": sim.air_t, "land_t": sim.land_t, "hip": (pel - deck).y, "len": pel.distance_to(deck), "theta": rad_to_deg(sim.up.angle_to(Vector3.UP)),
		"y": sim.pos.y, "flip": sim.flip_id, "p": sim.flip_phase, "grab": sim.grab_id, "gw": an.grab_w, "grind": sim.grind_type if sim.state == SkaterSim.S.GRIND else "",
		"trunk": up, "trunk_w": rad_to_deg((W.basis * up).angle_to(Vector3.UP)), "face": (W.basis * ((G[RiderRig.HEAD] as Transform3D).basis.orthonormalized() * (rig.rest_g[RiderRig.HEAD].basis.inverse() * Vector3.BACK))).y,
		"curve": sim.curve_acc, "loading": sim.loading, "spin": sim.spin_v, "over": sim.pos.y - COPING,
		"hip_side": (pel - deck).dot(Fx), "hip_along": (pel - deck).dot(Fz), "board_up": (W.basis * bx.basis.y).y, "board_yaw": rad_to_deg(Vector3(0, 0, -1).signed_angle_to((an.C.basis.inverse() * -bx.basis.z * Vector3(1, 0, 1)).normalized() * (-1.0 if sim.board_rev else 1.0), Vector3.UP))}
	var ahead: Vector3 = W.basis * (an.C.basis * Vector3.FORWARD)
	o["frame_yaw"] = rad_to_deg(Vector3.FORWARD.signed_angle_to(Vector3(ahead.x, 0.0, ahead.z).normalized(), Vector3.UP))
	# how far over the level the chest's side with the front arm points, and its front (degrees)
	var cq := (G[RiderRig.UCHEST] as Transform3D).basis.orthonormalized() * rig.rest_g[RiderRig.UCHEST].basis.orthonormalized().inverse()
	o["chest_out"] = rad_to_deg(asin(clampf((W.basis * (cq * Vector3(an.facing, 0, 0))).y, -1.0, 1.0)))
	o["chest_fwd"] = rad_to_deg(asin(clampf((W.basis * (cq * Vector3.BACK)).y, -1.0, 1.0)))
	# where the hips and the board are in the world, and how far legs have brought the board up (a simulation that has no legs: 0)
	o["hipw"] = (W * pel).y
	o["deckw"] = (W * deck).y
	o["legs"] = float(sim.call("legs")) if sim.has_method("legs") else 0.0
	o["hy"] = an.h.y - an.comp_now
	# which way the board, the shoulders and the face are turned, about the line through him (degrees, + to the left)
	var along: Vector3 = (an.C.basis.inverse() * -bx.basis.z * (-1.0 if sim.board_rev else 1.0)).normalized()
	o["yaw_board"] = rad_to_deg(Vector3(0, 0, -1).signed_angle_to((along * Vector3(1, 0, 1)).normalized(), Vector3.UP))
	var hq := (G[RiderRig.HEAD] as Transform3D).basis.orthonormalized() * rig.rest_g[RiderRig.HEAD].basis.orthonormalized().inverse()
	var look: Vector3 = hq * Vector3.BACK
	var sho_n := sh.cross(Vector3.UP)
	o["yaw_sho"] = rad_to_deg(Vector3.BACK.signed_angle_to(Vector3(-sho_n.x, 0.0, -sho_n.z).normalized(), Vector3.UP))
	o["yaw_look"] = rad_to_deg(Vector3.BACK.signed_angle_to(Vector3(look.x, 0.0, look.z).normalized(), Vector3.UP))
	var LW: Vector3 = (W.basis * look).normalized()
	o["look"] = LW
	o["eyes_off"] = rad_to_deg(LW.angle_to((sim.land_pos - W * mid).normalized())) if sim.state == SkaterSim.S.AIR and sim.land_known else -1.0
	for s: Array in [["f", f], ["b", b]]:
		var k: String = s[0]
		var q: String = s[1]
		o["knee_" + k] = _bend(P["hip_" + q], P["knee_" + q], P["ank_" + q])
		o["fold_" + k] = _bend(P.neck, P["hip_" + q], P["knee_" + q])
		o["elb_" + k] = _bend(P["sho_" + q], P["elb_" + q], P["wri_" + q])
		var ua: Vector3 = (P["elb_" + q] - P["sho_" + q]).normalized()
		o["ua_" + k] = Vector3(ua.dot(x), ua.dot(up), ua.dot(z))
		o["uaw_" + k] = rad_to_deg(asin(clampf((W.basis * ua).y, -1.0, 1.0)))
		o["uad_" + k] = W.basis * ua
		o["whs_" + k] = (W.basis * (P["wri_" + q] - P["sho_" + q])).y
		o["faw_" + k] = rad_to_deg(asin(clampf((W.basis * (P["wri_" + q] - P["elb_" + q]).normalized()).y, -1.0, 1.0)))
		# (a hand that holds the board has no say in how its arm lies)
		o["held_" + k] = (sim.grab_id != "" or an.get("grab_kept") == true) and an.grab_w > 0.05 and an.grab_hand == (0 if q == "l" else 1)
		var w: Vector3 = W * (P["wri_" + q] as Vector3)
		o["over_" + k] = w.y - (W * top).y
		o["near_" + k] = Vector2(w.x - (W * mid).x, w.z - (W * mid).z).length()
		# the same along the body itself: an arm over the head of one who lies in the air
		var rel: Vector3 = P["wri_" + q] - mid
		o["bover_" + k] = (P["wri_" + q] - top).dot(up)
		o["bnear_" + k] = (rel - up * rel.dot(up)).length()
		# a hand by the head on a bent arm: "like a man being sworn in"
		o["hd_" + k] = rel.length()
		o["wn_" + k] = w.y - (W * (P.neck as Vector3)).y
		var i := 0 if q == "l" else 1
		if sim.grab_id != "" and an.grab_w > 0.9 and an.grab_hand == i:
			# how far the hand that holds the board is from what it holds
			o["gap"] = maxf(0.0, (G[RiderRig.LH if i == 0 else RiderRig.RH] as Transform3D).origin.distance_to(an.C * (an.board_local * an.grab_point)) - 0.10)
		var fg: Transform3D = G[RiderRig.LF if i == 0 else RiderRig.RF]
		var fq := (fg.basis * (rig.rest_g[RiderRig.LF if i == 0 else RiderRig.RF].basis.inverse())).get_rotation_quaternion()
		var sole: Vector3 = fg.origin - fq * Vector3(0, rig.ankle_h, -rig.sole_shift)
		var d := sole - deck
		o["shoe_" + k] = Vector3(d.dot(Fx), d.dot(Fu), d.dot(Fz))
		var kn: Vector3 = P["knee_" + q] - P["hip_" + q]
		o["kn_side_" + k] = kn.dot(Fx)
		o["wri_" + k] = W * (P["wri_" + q] as Vector3)
		o["hnd_" + k] = W * ((P["wri_" + q] as Vector3) + (P["wri_" + q] - P["elb_" + q]).normalized() * 0.10)
	return o


## The real sim and the real animator with scripted buttons. {frames, events: [[name, time, event]...], an}
static func play(holder: Node, wq: WorldQuery, es: EdgeSet, pos: Vector3, deg: float, speed: float, secs: float, script: Array, goofy := false, walls := false, prep := Callable(), brain := Callable()) -> Dictionary:
	var sim := SkaterSim.new()
	sim.setup(wq, es)
	sim.goofy = goofy
	sim.reset(pos, Vector3(sin(deg_to_rad(deg)), 0, -cos(deg_to_rad(deg))), speed, 7)
	sim.push_rest = 9.0
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	if prep.is_valid():
		prep.call(sim)
	an.teleport()
	var inp := SimInput.new()
	var sc := script.duplicate()
	sc.sort_custom(func(a, b): return a[0] < b[0])
	var k := 0
	var out := {"frames": [], "events": [], "in": {}}
	for f in int(secs * FPS):
		var t := f / float(FPS)
		while k < sc.size() and float(sc[k][0]) <= t + 1e-6:
			inp.set(sc[k][1], sc[k][2])
			k += 1
		for i in 2:
			if brain.is_valid():
				brain.call(sim, inp)
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
				out.events.append([e.e, t, e])
			sim.events.clear()
		an.update(1.0 / FPS, 1.0)
		if sim.state == SkaterSim.S.BAIL:
			out.events.append(["fell", t, {"why": sim.bail_why}])
			break
		var o := body(an, sim, t)
		if sim.state == SkaterSim.S.AIR:
			o["guess"] = float(sim.lock_guess().get("t", -1.0))
		if sim.state == SkaterSim.S.WALL:
			for s: String in ["f", "b"]:
				o["hand_" + s] = ((o["hnd_" + s] as Vector3) - sim.pos).dot(sim.wall_n)
			o["wall_lean"] = rad_to_deg((an.global_transform.basis * (o.trunk as Vector3)).angle_to(sim.wall_n))
		if walls:
			o["in"] = []
			for q: Array in WALL.in_place(an, sim, wq):
				if q[1] > WALL.IN:
					o["in"].append(q)
		out.frames.append(o)
	an.queue_free()
	return out


static func at(r: Dictionary, e: String, after := -1.0) -> float:
	for x: Array in r.events:
		if x[0] == e and x[1] > after:
			return x[1]
	return -1.0


static func span(r: Dictionary, t0: float, t1: float) -> Array:
	return r.frames.filter(func(f): return f.t >= t0 - 1e-6 and f.t <= t1 + 1e-6)


static func mean(fr: Array, key: String) -> float:
	if fr.is_empty():
		return 0.0
	var s := 0.0
	for f: Dictionary in fr:
		s += float(f[key])
	return s / fr.size()


static func least(fr: Array, key: String) -> float:
	var m := INF
	for f: Dictionary in fr:
		m = minf(m, float(f[key]))
	return m


static func most(fr: Array, key: String) -> float:
	var m := -INF
	for f: Dictionary in fr:
		m = maxf(m, float(f[key]))
	return m


static func knees(f: Dictionary) -> float:
	return (float(f.knee_f) + float(f.knee_b)) * 0.5


## How far two poses are from one another: the worst of everything, degrees.
static func apart(a: Dictionary, b: Dictionary) -> float:
	var d := 0.0
	for k: String in ["knee_f", "knee_b", "fold_f", "fold_b", "elb_f", "elb_b"]:
		d = maxf(d, absf(float(a[k]) - float(b[k])))
	for k: String in ["trunk", "ua_f", "ua_b"]:
		d = maxf(d, _deg(a[k], b[k]))
	return d


## [longest time in one pose, when it began]
static func still(fr: Array) -> Array:
	var best := 0.0
	var when := 0.0
	for i in fr.size():
		var j := i
		while j + 1 < fr.size() and apart(fr[i], fr[j + 1]) < STILL:
			j += 1
		var d := (j - i) / float(FPS)
		if d > best:
			best = d
			when = float(fr[i].t)
	return [best, when]


## How much of him moves at every moment: the speeds of nine parts together (both knees, hip joints, elbows, upper arms against the chest,
## the trunk), degrees a second, over a twelfth of a second.  (Tracked skaters in the air: work/bodyb/air_speeds.py, 37 airs, 714 moments:
## 2 % of them under 560, 5 % under 730, the middle 1650.)
static func moves(fr: Array) -> Array:
	var out: Array = []
	for i in range(2, fr.size() - 3):
		var a: Dictionary = fr[i - 2]
		var b: Dictionary = fr[i + 3]
		var s := 0.0
		for k: String in ["knee_f", "knee_b", "fold_f", "fold_b", "elb_f", "elb_b"]:
			s += absf(float(a[k]) - float(b[k]))
		for k: String in ["trunk", "ua_f", "ua_b"]:
			s += _deg(a[k], b[k])
		out.append([float(fr[i].t), s * FPS / 5.0])
	return out


const DULL := 560.0              # less than this and he stands still in the air


## [the longest time he stands still, when it began, the least he moves]
static func dull(fr: Array) -> Array:
	var m := moves(fr)
	var best := 0.0
	var when := 0.0
	var least_ := INF
	var run := 0
	for i in m.size():
		least_ = minf(least_, m[i][1])
		run = run + 1 if float(m[i][1]) < DULL else 0
		if run / float(FPS) > best:
			best = run / float(FPS)
			when = float(m[i - run + 1][0])
	return [best, when, least_]


## The frames of the air that begins at `ta`.
static func air_frames(r: Dictionary, ta: float) -> Array:
	var fr: Array = []
	for f: Dictionary in r.frames:
		if float(f.t) < ta - 1e-6:
			continue
		if int(f.st) != SkaterSim.S.AIR:
			if fr.size() > 4:
				break
			continue
		fr.append(f)
	return fr


## How the hips fall (metres a second squared, over five frames) from `a` seconds after the first of these frames to `b` before the last:
## least and most, and how far they get from the arc of the body (m).
static func falls(fr: Array, a: float, b: float) -> Dictionary:
	var o := {"lo": INF, "hi": -INF, "off": 0.0, "n": 0}
	if fr.size() < 8:
		return o
	var t0 := float(fr[0].t)
	var t1 := float(fr[-1].t)
	var base: Array = []
	for i in range(3, fr.size() - 3):
		var t := float(fr[i].t)
		if t < t0 + a - 1e-6 or t > t1 - b + 1e-6:
			continue
		var v1: float = (float(fr[i + 3].hipw) - float(fr[i + 1].hipw)) * FPS * 0.5
		var v0: float = (float(fr[i - 1].hipw) - float(fr[i - 3].hipw)) * FPS * 0.5
		var g := -(v1 - v0) / (4.0 / FPS)
		o.lo = minf(o.lo, g)
		o.hi = maxf(o.hi, g)
		o.n += 1
		base.append(float(fr[i].hipw) - float(fr[i].y) + float(fr[i].legs))
	if not base.is_empty():
		var m := 0.0
		for x: float in base:
			m += x / base.size()
		for x: float in base:
			o.off = maxf(o.off, absf(x - m))
	return o


static func per_s(fr: Array) -> Dictionary:
	var o := {"trunk": 0.0, "arm_f": 0.0, "arm_b": 0.0, "knee_f": 0.0, "knee_b": 0.0}
	for i in fr.size() - 1:
		o.trunk += _deg(fr[i].trunk, fr[i + 1].trunk)
		o.arm_f += _deg(fr[i].ua_f, fr[i + 1].ua_f)
		o.arm_b += _deg(fr[i].ua_b, fr[i + 1].ua_b)
		o.knee_f += absf(float(fr[i].knee_f) - float(fr[i + 1].knee_f))
		o.knee_b += absf(float(fr[i].knee_b) - float(fr[i + 1].knee_b))
	var T := maxf((fr.size() - 1) / float(FPS), 0.01)
	for k: String in o:
		o[k] = snappedf(o[k] / T, 1.0)
	return o


# ---- moves -----------------------------------------------------------------------------------

## POP held for `hold` seconds while he rolls along: what is seen of it, and what the landing does.
static func pop(holder: Node, wq: WorldQuery, es: EdgeSet, hold: float, goofy := false) -> Dictionary:
	# (no push in it: half a second after a landing one would be measured as the legs' own way back)
	var r := play(holder, wq, es, Vector3(13, 0, 40), 0.0, 6.0, 1.5 + hold + 2.2, [[1.5, "pop", true], [1.5 + hold, "pop", false]], goofy, false, Callable(), no_push)
	return pop_of(r, 1.5)


static func no_push(sim: SkaterSim, _inp: SimInput) -> void:
	sim.push_rest = 99.0


static func pop_of(r: Dictionary, press: float) -> Dictionary:
	var tp := at(r, "pop", press - 0.01)
	var tl := at(r, "land", tp)
	var roll := mean(span(r, press - 0.30, press), "hip")
	var pre := span(r, press, tp)
	var seen := 0
	for f: Dictionary in pre:
		if float(f.hip) < roll - LOW:
			seen += 1
	var low := least(span(r, press, tp + 0.04), "hip")
	var kmin := INF
	for f: Dictionary in span(r, press, tp + 0.04):
		kmin = minf(kmin, knees(f))
	var first := -1.0
	for f: Dictionary in pre:
		if float(f.hip) < roll - LOW:
			first = float(f.t) - press
			break
	var o := {"roll": roll, "pop_after": tp - press, "seen": seen / float(FPS), "from": first, "deep": roll - low, "knees": kmin}
	if tl > 0.0:
		o.merge(landing_of(r, tl))
	return o


static func landing_of(r: Dictionary, tl: float) -> Dictionary:
	var fr := span(r, tl, tl + 1.4)
	if fr.size() < 40:
		return {}
	var touch := float(fr[0].hip)
	var low := INF
	var tlow := 0.0
	var kmin := INF
	for f: Dictionary in fr:
		if float(f.t) - tl > 0.7:
			break
		if float(f.hip) < low:
			low = float(f.hip)
			tlow = float(f.t) - tl
		kmin = minf(kmin, knees(f))
	var end := mean(span(r, tl + 0.95, tl + 1.25), "hip")
	var back := -1.0
	for f: Dictionary in fr:
		if float(f.t) - tl > tlow and float(f.hip) > low + 0.85 * (end - low):
			back = float(f.t) - tl
			break
	var e: Dictionary = {}
	for x: Array in r.events:
		if x[0] == "land" and absf(x[1] - tl) < 0.001:
			e = x[2]
	# (the knees as the wheels meet the ground: the last frame in the air. The frame of the landing is drawn after one or two ticks of
	# the legs giving, which is 10 to 20 degrees of knee when it is a hard one)
	var air := span(r, tl - 1.5 / FPS, tl - 0.5 / FPS)
	return {"impact": float(e.get("impact", 0.0)), "touch": touch, "touch_knees": knees(air[-1] if not air.is_empty() else fr[0]), "gives": touch - low, "under": end - low, "low_at": tlow, "back_at": back, "land_knees": kmin}


## Up a quarter pipe: the pelvis's distance from the deck and the knees by how steep it is under the wheels.
static func wall(holder: Node, wq: WorldQuery, es: EdgeSet, speed: float, script: Array = [], goofy := false) -> Dictionary:
	var r := play(holder, wq, es, Vector3(-20, 0, -19), 0.0, speed, 6.5, script, goofy)
	return wall_of(r)


static func wall_of(r: Dictionary) -> Dictionary:
	var tin := -1.0
	var tout := -1.0
	var air := at(r, "air")
	var prev := 0.0
	for f: Dictionary in r.frames:
		if tin < 0.0 and float(f.theta) > 4.0:
			tin = f.t
		if tin > 0.0 and tout < 0.0:
			if air > 0.0 and float(f.t) >= air:
				tout = air
			elif float(f.theta) < prev - 0.3 and float(f.t) > tin + 0.15:
				tout = f.t          # the highest he gets without leaving it
		prev = maxf(prev, float(f.theta))
	var o := {"in": tin, "out": tout, "air": air > 0.0}
	if tin < 0.0 or tout < 0.0:
		return o
	o["roll"] = mean(span(r, tin - 0.75, tin - 0.45), "len")
	var foot: Array = []
	var upper: Array = []
	var rows: Array = []
	for f: Dictionary in span(r, tin - 0.40, tout):
		if float(f.theta) < 38.0:
			foot.append(f)
		else:
			upper.append(f)
	for f: Dictionary in span(r, tin - 0.40, tout + 0.35):
		rows.append([snappedf(float(f.t) - tin, 0.001), int(f.theta), snappedf(float(f.len), 0.001), int(knees(f)), snappedf(float(f.y), 0.01), int(f.st)])
	o["rows"] = rows
	o["foot"] = least(foot, "len")
	var kf := INF
	for f: Dictionary in foot:
		kf = minf(kf, knees(f))
	o["foot_knees"] = kf
	o["tall"] = most(upper, "len")
	var ku := 0.0
	var tu := 0.0
	for f: Dictionary in upper:
		if knees(f) > ku:
			ku = knees(f)
		if float(f.len) >= float(o.tall) - 1e-6:
			tu = float(f.t)
	o["tall_knees"] = ku
	o["tall_before_lip"] = tout - tu
	o["stretch"] = float(o.tall) - float(o.foot)
	o["lip"] = float(span(r, tout - 0.02, tout + 0.02)[0].len) if not span(r, tout - 0.02, tout + 0.02).is_empty() else 0.0
	o["after"] = least(span(r, tout, tout + 0.40), "len")
	if air > 0.0:
		var tl := at(r, "land", air)
		if tl > 0.0:
			o["T"] = tl - air
			o["land_len"] = float(span(r, tl, tl + 0.02)[0].len)
			o["press"] = least(span(r, tl, tl + 0.75), "len")
			o["tall_again"] = most(span(r, tl + 0.35, tl + 1.3), "len")
	return o


static func air_of(r: Dictionary, after := 0.0) -> Dictionary:
	var ta := at(r, "air", after)
	var tl := at(r, "land", ta)
	if ta < 0.0 or tl < 0.0:
		return {}
	var fr := span(r, ta, tl)
	var s := still(fr)
	var o := {"T": tl - ta, "still": s[0], "still_at": s[1] - ta, "per_s": per_s(fr), "trunk_w": most(fr, "trunk_w"), "flat": 0.0, "down": 0.0, "knees_min": INF, "knees_end": knees(fr[-2]),
		"hand_off": -1.0, "held": 0.0, "upside": 0.0}
	for f: Dictionary in fr:
		if float(f.trunk_w) > 75.0:
			o.flat += 1.0 / FPS
		if float(f.trunk_w) > 100.0:
			o.upside += 1.0 / FPS
		if float(f.face) < -0.80:
			o.down += 1.0 / FPS
		o.knees_min = minf(o.knees_min, knees(f))
		o["gap"] = maxf(float(o.get("gap", 0.0)), float(f.get("gap", 0.0)))
		if float(f.gw) > 0.90:
			o.held += 1.0 / FPS
			o.hand_off = tl - float(f.t)
	return o


## Who rides a halfpipe: POP held through the bottom and up the wall and let go at the lip (cases/t28_pump.gd), or nothing held.
## In the air: the board held, the turn held.
class Piper:
	var pump := true
	var grab := ""                   # "", or which: indy, melon, ...
	var hold_to := 0.20              # seconds before the landing the thumb comes off the grab
	var turn := 0                    # -1 left, 1 right
	var turn_for := 9.0
	var flip := ""
	const DIRS := {"indy": [0, 0], "melon": [-1, 0], "mute": [1, 1], "stale": [-1, -1], "nose": [0, 1], "tail": [0, -1], "method": [1, -1], "crail": [-1, 1]}

	func tick(sim: SkaterSim, inp: SimInput) -> void:
		sim.push_rest = 99.0
		var ride: bool = sim.state == SkaterSim.S.RIDE
		var up_wall: bool = ride and sim.vel.y > 0.3
		var at_lip: bool = ride and sim.pos.y > COPING - 0.30 and sim.vel.y > 0.0
		inp.pop = pump and ride and (sim.up.y > 0.30 or up_wall) and not at_lip
		var a: float = sim.air_t
		var air: bool = sim.state == SkaterSim.S.AIR and sim.pos.y > COPING - 0.6 and a + maxf(sim.land_t, 0.0) > 0.7
		var d: Array = DIRS.get(grab, [0, 0])
		inp.x = float(d[0]) if air and a > 0.04 and a < 0.20 else 0.0
		inp.y = float(d[1]) if air and a > 0.04 and a < 0.20 else 0.0
		inp.grab = grab != "" and air and a > 0.10 and (sim.land_t > hold_to or not sim.land_known)
		inp.left = turn < 0 and air and a > 0.05 and a < turn_for
		inp.right = turn > 0 and air and a > 0.05 and a < turn_for
		if flip != "":
			var fd: Array = FLIP_IDS[flip]
			inp.flip = air and a > 0.30 and a < 0.46
			if air and a > 0.22 and a < 0.52:
				inp.x = float(fd[0])
				inp.y = float(fd[1])


static func pipe(holder: Node, wq: WorldQuery, es: EdgeSet, v: float, secs: float, who: Piper, goofy := false) -> Dictionary:
	return play(holder, wq, es, PIPE + Vector3(0, 0, 2.5), 0.0, v, secs, [], goofy, false, Callable(), who.tick)


## Of the first air of a ride in the pipe that goes over the coping by `least` m: what air_of says, how high, how he came to the lip,
## how he opens for the wall, how deep he is pressed, whether he sees where he comes down.
static func big_air_of(r: Dictionary, high: float) -> Dictionary:
	var ta := -1.0
	var tl := -1.0
	for x: Array in r.events:
		if x[0] == "air" and tl < 0.0:
			ta = x[1]
		elif x[0] == "land" and ta >= 0.0 and tl < 0.0:
			if most(span(r, ta, x[1]), "over") >= high:
				tl = x[1]
	if tl < 0.0:
		return {}
	var o := air_of(r, ta - 0.01)
	var fr := span(r, ta, tl)
	o["ta"] = ta
	o["tl"] = tl
	o["high"] = most(fr, "over")
	o["tuck"] = least(fr, "len")
	for q: Array in [["open_30", 0.30], ["open_15", 0.15], ["open_0", 0.017]]:
		var at_: Array = span(r, tl - float(q[1]) - 0.009, tl - float(q[1]) + 0.009)
		o[q[0]] = float(at_[0].len) if not at_.is_empty() else 0.0
	o["press"] = least(span(r, tl, tl + 0.75), "len")
	var eyes: Array = span(r, tl - 0.60, tl - 0.05).filter(func(f): return float(f.eyes_off) >= 0.0)
	o["eyes"] = mean(eyes, "eyes_off") if not eyes.is_empty() else -1.0
	# in a turn: how far shoulders and face are ahead of the board, in the first half of it
	var turning: Array = fr.filter(func(f): return absf(float(f.spin)) > 120.0)
	if turning.size() > 8:
		var a := 0.0
		var b := 0.0
		var n := 0
		for f: Dictionary in turning.slice(0, turning.size() / 2):
			var sg := -signf(float(f.spin))
			a += wrapf(float(f.yaw_sho) - float(turning[0].yaw_sho) - (float(f.yaw_board) - float(turning[0].yaw_board)), -180.0, 180.0) * sg
			b += wrapf(float(f.yaw_look) - float(turning[0].yaw_look) - (float(f.yaw_board) - float(turning[0].yaw_board)), -180.0, 180.0) * sg
			n += 1
		o["lead_sho"] = a / n
		o["lead_look"] = b / n
	# up the wall before it
	var up := span(r, ta - 1.2, ta)
	var foot: Array = up.filter(func(f): return float(f.theta) < 38.0)
	var wall_: Array = up.filter(func(f): return float(f.theta) >= 38.0)
	o["foot"] = least(foot, "len")
	o["tall"] = most(wall_, "len")
	var early: Array = up.filter(func(f): return float(f.theta) >= 4.0 and float(f.theta) < 30.0)
	var late: Array = up.filter(func(f): return float(f.theta) >= 60.0)
	o["first_half"] = mean(early, "len")
	o["second_half"] = mean(late, "len")
	return o


static func flip_run(holder: Node, wq: WorldQuery, es: EdgeSet, id: String, goofy := false) -> Dictionary:
	var d: Array = FLIP_IDS[id]
	return play(holder, wq, es, Vector3(13, 0, 30), 0.0, 6.0, 2.4, [[0.4, "pop", true], [0.8, "pop", false], [0.84, "x", float(d[0])], [0.84, "y", float(d[1])], [0.86, "flip", true], [0.98, "flip", false],
		[1.0, "x", 0.0], [1.0, "y", 0.0]], goofy)


static func flip(holder: Node, wq: WorldQuery, es: EdgeSet, id: String, goofy := false) -> Dictionary:
	return flip_of(flip_run(holder, wq, es, id, goofy))


## Shoes to the toe side of the board's middle line (cm), and what the knees do, between a fifth and two thirds of the turn.
static func flip_of(r: Dictionary) -> Dictionary:
	var o := {"rows": [], "gap": 0.0, "front": 0.0, "back": 0.0, "same": 0, "n": 0, "knee_b": INF, "up_f": 0.0, "up_b": 0.0, "along": 0.0, "hip_side": 0.0}
	for f: Dictionary in r.frames:
		if f.flip == "":
			continue
		var a: Vector3 = f.shoe_f
		var b: Vector3 = f.shoe_b
		o.rows.append([snappedf(float(f.p), 0.01), int(a.x * 100), int(a.y * 100), int(a.z * 100), int(b.x * 100), int(b.y * 100), int(b.z * 100), int(f.knee_f), int(f.knee_b), int(float(f.kn_side_f) * 100), int(float(f.kn_side_b) * 100), int(float(f.hip_side) * 100), int(float(f.hip_along) * 100)])
		o.knee_b = minf(o.knee_b, float(f.knee_b))
		o.up_f = maxf(o.up_f, a.y)
		o.up_b = maxf(o.up_b, b.y)
		if float(f.p) > 0.20 and float(f.p) < 0.66:
			o.n += 1
			o.front += a.x
			o.back += b.x
			o.along += a.z - b.z
			o.hip_side += float(f.hip_side)
			if a.x * b.x > 0.0 and minf(absf(a.x), absf(b.x)) > 0.06:
				o.same += 1
	if o.n > 0:
		for k: String in ["front", "back", "along", "hip_side"]:
			o[k] /= o.n
		o.gap = absf(o.front - o.back)
		o.same = o.same / float(o.n)
	return o


## Where a play with these buttons has to begin so that it locks as `type`: nobody is moved to an edge any more who does not lean to it, so the start is moved across the way
## (x) until he comes down by himself where the board lies in that. (Simulation only; the start as it is if nothing does.)
static func start_for(wq: WorldQuery, es: EdgeSet, pos: Vector3, deg: float, speed: float, script: Array, type: String, goofy := false, secs := 2.2) -> Vector3:
	var sc := script.duplicate()
	sc.sort_custom(func(a, b): return a[0] < b[0])
	for over: float in [0.0, -0.06, 0.06, -0.12, 0.12, -0.18, 0.18, -0.24, 0.24, -0.30, 0.30]:
		var sim := SkaterSim.new()
		sim.setup(wq, es)
		sim.goofy = goofy
		sim.reset(pos + Vector3(over, 0, 0), Vector3(sin(deg_to_rad(deg)), 0, -cos(deg_to_rad(deg))), speed, 7)
		sim.push_rest = 9.0
		var inp := SimInput.new()
		var k := 0
		var got := ""
		for i in int(secs * 120.0):
			while k < sc.size() and float(sc[k][0]) <= (i / 2) / 60.0 + 1e-6:
				inp.set(sc[k][1], sc[k][2])
				k += 1
			sim.tick(inp, 1.0 / 120.0)
			for e in sim.events:
				if e.e == "lock" and got == "":
					got = String(e.get("type", ""))
			sim.events.clear()
			if got != "":
				break
		if got == type:
			return pos + Vector3(over, 0, 0)
	return pos


## How a board comes round for a slide. {} if there was none.
static func slide_of(r: Dictionary) -> Dictionary:
	var tk := at(r, "lock")
	if tk < 0.0 or span(r, tk + 0.30, tk + 0.33).is_empty():
		return {}
	var fr := span(r, tk - 0.45, tk + 0.35)
	var step := 0.0
	var t10 := -1.0
	var t90 := -1.0
	var end: float = absf(wrapf(float(span(r, tk + 0.30, tk + 0.33)[0].board_yaw), -180.0, 180.0))
	for i in fr.size() - 1:
		# (in the world: at the lock what is ahead for him is the edge, and all that the stick has turned him on the way there goes at once)
		step = maxf(step, absf(wrapf(float(fr[i + 1].board_yaw) + float(fr[i + 1].frame_yaw) - float(fr[i].board_yaw) - float(fr[i].frame_yaw), -180.0, 180.0)))
	for f: Dictionary in fr:
		var y := absf(wrapf(float(f.board_yaw), -180.0, 180.0))
		if t10 < 0.0 and y > 0.10 * end:
			t10 = f.t
		if t90 < 0.0 and y > 0.90 * end:
			t90 = f.t
	return {"grind": span(r, tk + 0.1, tk + 0.12)[0].grind, "at_lock": absf(wrapf(float(span(r, tk - 0.001, tk + 0.02)[0].board_yaw), -180.0, 180.0)), "end": end, "step": step, "over": t90 - t10, "begins": tk - t10}


## What he does on a wall. {} if he was not on one.
static func wallride_of(r: Dictionary) -> Dictionary:
	var fr: Array = r.frames.filter(func(f): return f.st == SkaterSim.S.WALL)
	if fr.is_empty():
		return {}
	var hand := 0
	var bad := 0
	for f: Dictionary in fr:
		if minf(float(f.hand_f), float(f.hand_b)) < 0.06:
			hand += 1
	for f: Dictionary in r.frames:
		if not (f.get("in", []) as Array).is_empty():
			bad += 1
	var tail := span(r, float(fr[0].t) + 0.12, float(fr[-1].t))
	# (people: 28 to 32 degrees from the vertical on a wall, brc_wallride; which is how far off upright he is, and not how far off
	# the wall's normal: that also counts a lean along the wall. Once he is on it: from a quarter of a second)
	var on := span(r, float(fr[0].t) + 0.25, float(fr[-1].t))
	# the way on to it, and off it (people: the trunk stays at 29 to 32 degrees from the first picture to the last, the deeper knee 84 at the
	# touch, the hips 0.66 m from the board there, above it, and 0.95 when the wheels leave it)
	var t0: float = fr[0].t
	var enter := span(r, t0 - 0.05, t0 + 0.25)
	var late := span(r, t0 + 0.20, float(fr[-1].t))
	var above := INF
	for f: Dictionary in enter:
		above = minf(above, float(f.hipw) - float(f.deckw))
	return {"in_trunk": most(enter, "trunk_w"), "in_knee": minf(least(enter, "knee_f"), least(enter, "knee_b")), "above": above, "low": least(enter, "len"), "tall": most(late, "len"), "up_min": least(on, "trunk_w"), "up_max": most(on, "trunk_w"), "T": fr.size() / float(FPS), "hand": hand / float(fr.size()), "lean_min": least(tail, "wall_lean"), "lean_max": most(tail, "wall_lean"), "still": still(fr)[0], "in_wall": bad, "n": r.frames.size(), "knees_min": least(fr, "knee_f"), "knees_max": most(fr, "knee_f")}


## Share of frames with an arm over the head, with a hand by the head on a bent arm (within 45 cm of it, above the neck, the
## elbow under 120 degrees: 3.1 % of 8580 tracked arms), and with an upper arm far above level.
static func arms_of(fr: Array, o: Dictionary) -> void:
	for f: Dictionary in fr:
		o.n = int(o.get("n", 0)) + 1
		var hook := false
		var hi := false
		for k: String in ["f", "b"]:
			if float(f["hd_" + k]) < 0.45 and float(f["wn_" + k]) > 0.0 and float(f["elb_" + k]) < 120.0:
				o.bent = int(o.get("bent", 0)) + 1
				o["bent_" + k] = int(o.get("bent_" + k, 0)) + 1
			if float(f["over_" + k]) > 0.0 and float(f["near_" + k]) < 0.30 or float(f["bover_" + k]) > 0.0 and float(f["bnear_" + k]) < 0.30:
				hook = true
			if float(f["uaw_" + k]) > 35.0:
				hi = true
			o.top = maxf(float(o.get("top", -9.0)), float(f["over_" + k]))
		o.hook = int(o.get("hook", 0)) + (1 if hook else 0)
		o.hi = int(o.get("hi", 0)) + (1 if hi else 0)
		o.bent = int(o.get("bent", 0))


# ---- the report ------------------------------------------------------------------------------

func _wants(p: String) -> bool:
	return only == "" or p.begins_with(only)


func _run() -> void:
	await process_frame
	var kit := build()
	await physics_frame
	await physics_frame
	var es := EdgeSet.new()
	for e in kit.edges:
		es.add_polyline(e.pts, e.kind, e.surf, e.out, e.up, e.width)
	es.build()
	var wq := WorldQuery.new(root.get_world_3d())
	var arms := {"air": {}, "grind": {}, "ride": {}}
	var took := func(r: Dictionary) -> void:
		arms_of(r.frames.filter(func(f): return f.st == SkaterSim.S.AIR), arms.air)
		arms_of(r.frames.filter(func(f): return f.st == SkaterSim.S.GRIND), arms.grind)
		arms_of(r.frames.filter(func(f): return f.st == SkaterSim.S.RIDE), arms.ride)
	if _wants("pop"):
		print("POP held: the crouch that is seen (hips more than %.0f cm lower than rolling), how deep; the landing" % (LOW * 100.0))
		rep["pop"] = {}
		for hold: float in [0.02, 0.1, 0.2, 0.3, 0.6]:
			var r := play(root, wq, es, Vector3(13, 0, 40), 0.0, 6.0, 1.5 + hold + 2.2, [[1.5, "pop", true], [1.5 + hold, "pop", false]])
			var o := pop_of(r, 1.5)
			rep.pop["%.2f" % hold] = o
			took.call(r)
			print("  %.2f s: pop after %.3f  seen %.3f s (from %.3f)  deep %4.1f cm  knees %3.0f | land %.1f m/s: knees at touch %3.0f, gives %4.1f cm (%.1f under the ride), lowest after %.2f, back after %.2f, knees %3.0f" % [
				hold, o.pop_after, o.seen, o.from, o.deep * 100, o.knees, o.get("impact", 0.0), o.get("touch_knees", 0.0), o.get("gives", 0.0) * 100, o.get("under", 0.0) * 100, o.get("low_at", 0.0), o.get("back_at", 0.0), o.get("land_knees", 0.0)])
			if frames_of == "pop %.2f" % hold:
				for f: Dictionary in span(r, 1.4, 1.5 + hold + 1.6):
					print("     t %.3f st %d hip %.3f knees %3.0f %3.0f fold %3.0f %3.0f trunk %4.0f elb %3.0f %3.0f ua %4.0f %4.0f" % [f.t - 1.5, f.st, f.hip, f.knee_f, f.knee_b, f.fold_f, f.fold_b, f.trunk_w, f.elb_f, f.elb_b, f.uaw_f, f.uaw_b])
	if _wants("drop"):
		print("drops: what the knees give and when they are back")
		rep["drop"] = {}
		for d: Array in [["drop 1.6 m", Vector3(-34, 1.6, 6), 6.0], ["drop 3 m", Vector3(-54, 3.0, 6), 6.5]]:
			var r := play(root, wq, es, d[1], 0.0, d[2], 3.6, [])
			took.call(r)
			var o := air_of(r)
			o.merge(landing_of(r, at(r, "land", 0.3)))
			rep.drop[d[0]] = o
			print("  %-11s air %.2f s still %.2f | %.1f m/s: knees at touch %3.0f, gives %4.1f cm (%.1f under the ride), lowest after %.2f, back after %.2f, knees %3.0f" % [d[0], o.get("T", 0), o.get("still", 0), o.get("impact", 0.0), o.get("touch_knees", 0.0), o.get("gives", 0.0) * 100, o.get("under", 0.0) * 100, o.get("low_at", 0.0), o.get("back_at", 0.0), o.get("land_knees", 0.0)])
	if _wants("wall up"):
		print("up a quarter pipe 2.4 m high: pelvis from the deck (m) and knees; foot = below 38 degrees, tall = above it")
		rep["up"] = {}
		for v: float in [6.0, 8.0, 10.0]:
			var r := play(root, wq, es, Vector3(-20, 0, -19), 0.0, v, 6.5, [])
			took.call(r)
			var o := wall_of(r)
			rep.up["%.0f" % v] = o
			print("  %.0f m/s: rolling %.2f  foot %.2f (knees %3.0f)  tall %.2f (knees %3.0f, %.2f s before the lip)  stretch %4.1f cm  at the lip %.2f  after it %.2f | air %.2f s, down at %.2f, pressed to %.2f, up again to %.2f" % [
				v, o.get("roll", 0.0), o.get("foot", 0.0), o.get("foot_knees", 0.0), o.get("tall", 0.0), o.get("tall_knees", 0.0), o.get("tall_before_lip", 0.0), o.get("stretch", 0.0) * 100.0, o.get("lip", 0.0), o.get("after", 0.0), o.get("T", 0.0), o.get("land_len", 0.0), o.get("press", 0.0), o.get("tall_again", 0.0)])
			if frames_of == "up %.0f" % v:
				for x: Array in o.get("rows", []):
					print("     %+.3f  %3d deg  len %.3f  knees %3d  y %.2f st %d" % x)
			o.erase("rows")
	if _wants("air"):
		print("airs: longest time in one pose (nothing further off than %.0f degrees), trunk from the vertical, face down, degrees a second" % STILL)
		rep["air"] = {}
		var list: Array = []
		for v: float in [7.4, 8.6, 10.0, 11.4]:
			list.append(["quarter %.1f" % v, Vector3(-20, 0, -19), 0.0, v, 6.0, []])
			list.append(["quarter %.1f indy" % v, Vector3(-20, 0, -19), 0.0, v, 6.0, "grab"])
		list.append(["quarter 10.0 melon", Vector3(-20, 0, -19), 0.0, 10.0, 6.0, "melon"])
		list.append(["quarter 10.0 method", Vector3(-20, 0, -19), 0.0, 10.0, 6.0, "method"])
		list.append(["quarter 10.0 stale", Vector3(-20, 0, -19), 0.0, 10.0, 6.0, "stale"])
		list.append(["quarter 10.0 across", Vector3(-25, 0, -19), 24.0, 10.0, 6.0, []])
		list.append(["bank ollie", Vector3(0, 0, -12), 0.0, 9.0, 3.4, [[0.9, "pop", true], [1.32, "pop", false]]])
		list.append(["bank ollie indy", Vector3(0, 0, -12), 0.0, 9.0, 3.4, [[0.9, "pop", true], [1.32, "pop", false], [1.5, "grab", true], [2.0, "grab", false]]])
		list.append(["drop 3 m", Vector3(-54, 3.0, 6), 0.0, 6.5, 3.2, []])
		list.append(["drop 3 m ollie", Vector3(-54, 3.0, 10), 0.0, 6.5, 3.4, [[0.6, "pop", true], [1.22, "pop", false]]])
		list.append(["drop 3 m ollie melon", Vector3(-54, 3.0, 10), 0.0, 6.5, 3.4, [[0.6, "pop", true], [1.22, "pop", false], [1.30, "x", -1.0], [1.34, "grab", true], [1.40, "x", 0.0], [1.85, "grab", false]]])
		list.append(["ollie full", Vector3(13, 0, 40), 0.0, 6.0, 3.4, [[1.5, "pop", true], [1.95, "pop", false]]])
		for a: Array in list:
			var sc: Array = a[5] if a[5] is Array else []
			if a[5] is String:
				# grabbed as soon as he is off it and held to half a second before he is down (or given up by himself before he lands)
				var pre := play(root, wq, es, a[1], a[2], a[3], a[4], [])
				var ta := at(pre, "air")
				var tl := at(pre, "land", ta)
				if ta < 0.0 or tl < 0.0:
					continue
				var dir := {"grab": [0, 0], "melon": [-1, 0], "method": [1, -1], "stale": [-1, -1]}[a[5]] as Array
				sc = [[ta + 0.06, "x", float(dir[0])], [ta + 0.06, "y", float(dir[1])], [ta + 0.10, "grab", true], [ta + 0.16, "x", 0.0], [ta + 0.16, "y", 0.0], [tl - 0.20, "grab", false]]
			var r := play(root, wq, es, a[1], a[2], a[3], a[4], sc)
			took.call(r)
			var o := air_of(r)
			if o.is_empty():
				print("  %-22s no landing (%s)" % [a[0], r.events[-1][2].get("why", r.events[-1][0]) if not r.events.is_empty() else ""])
				continue
			rep.air[a[0]] = o
			print("  %-22s T %.2f  still %.2f (at %.2f)  trunk to %3.0f (over 75: %.2f s, over 100: %.2f s, face down %.2f s)  knees min %3.0f end %3.0f  held %.2f s, hand off %.2f before, hand from the board up to %.1f cm  %s" % [
				a[0], o.T, o.still, o.still_at, o.trunk_w, o.flat, o.upside, o.down, o.knees_min, o.knees_end, o.held, o.hand_off, float(o.get("gap", 0.0)) * 100.0, o.per_s])
			if frames_of == a[0]:
				for f: Dictionary in r.frames:
					if f.t > at(r, "air") - 0.2 and f.t < at(r, "land", at(r, "air")) + 0.3:
						print("     t %.3f st %d len %.3f hip %.3f knees %3.0f %3.0f fold %3.0f %3.0f trunkw %4.0f face %.2f bup %.2f elb %3.0f %3.0f ua %4.0f %4.0f over %.2f %.2f near %.2f %.2f gw %.2f" % [f.t - at(r, "air"), f.st, f.len, f.hip, f.knee_f, f.knee_b, f.fold_f, f.fold_b, f.trunk_w, f.face, f.board_up, f.elb_f, f.elb_b, f.uaw_f, f.uaw_b, f.over_f, f.over_b, f.near_f, f.near_b, f.gw])
	if _wants("pipe"):
		print("halfpipe: POP held through the curve and let go at the lip; pelvis from the deck (m) in the first half of the curve and above 60 degrees, at the lip; the air; open 0.30 s, 0.15 s before the wheels and as they touch, pressed to")
		rep["pipe"] = {}
		for w: Array in [["roll 6", 6.0, false, "", 0], ["pump 6", 6.0, true, "", 0], ["pump 8.5", 8.5, true, "", 0], ["pump 9.6", 9.6, true, "", 0], ["indy", 8.5, true, "indy", 0], ["melon", 8.5, true, "melon", 0], ["method", 8.5, true, "method", 0], ["tail", 8.5, true, "tail", 0],
				["turn left", 8.5, true, "", -1], ["turn right", 8.5, true, "", 1], ["indy turn", 8.5, true, "indy", 1]]:
			for goofy: bool in [false, true]:
				if goofy and not (w[0] in ["pump 8.5", "indy", "turn left"]):
					continue
				var who := Piper.new()
				who.pump = w[2]
				who.grab = w[3]
				who.turn = w[4]
				var r := pipe(root, wq, es, w[1], 4.6 if float(w[1]) > 8.0 else 9.0, who, goofy)
				took.call(r)
				var nm := String(w[0]) + (" goofy" if goofy else "")
				var o := big_air_of(r, 0.35)
				if o.is_empty():
					var up: Array = r.frames.filter(func(f): return f.st == SkaterSim.S.RIDE and float(f.theta) >= 4.0 and float(f.theta) < 30.0)
					var top: Array = r.frames.filter(func(f): return f.st == SkaterSim.S.RIDE and float(f.theta) >= 60.0)
					print("  %-14s no air over the coping; in the curve %.2f, above 60 degrees %.2f; %s" % [nm, mean(up, "len"), mean(top, "len"), r.events[-1][0] if not r.events.is_empty() else ""])
					continue
				rep.pipe[nm] = o
				print("  %-14s %.1f m over it, T %.2f | curve %.2f then %.2f, foot %.2f tall %.2f | still %.2f (at %.2f) trunk to %3.0f (over 75: %.2f s, over 100: %.2f s, face down %.2f s) knees min %3.0f end %3.0f | tuck %.2f open %.2f %.2f %.2f pressed to %.2f | held %.2f off %.2f gap %.0f cm | eyes off the landing %.0f deg%s | %s" % [
					nm, o.high, o.T, o.first_half, o.second_half, o.foot, o.tall, o.still, o.still_at, o.trunk_w, o.flat, o.upside, o.down, o.knees_min, o.knees_end, o.tuck, o.open_30, o.open_15, o.open_0, o.press, o.held, o.hand_off, float(o.get("gap", 0.0)) * 100.0, o.eyes,
					" | leads: shoulders %.0f, face %.0f" % [o.lead_sho, o.lead_look] if o.has("lead_sho") else "", o.per_s])
				if frames_of == "pipe " + nm:
					for f: Dictionary in span(r, float(o.ta) - 0.9, float(o.tl) + 0.9):
						print("     t %+.3f st %d th %3.0f cv %4.1f len %.3f knees %3.0f %3.0f fold %3.0f %3.0f trunkw %3.0f face %+.2f elb %3.0f %3.0f uaw %3.0f %3.0f gw %.2f over %.2f spin %4.0f yaw b %4.0f s %4.0f l %4.0f eyes %3.0f" % [
							f.t - float(o.ta), f.st, f.theta, f.curve, f.len, f.knee_f, f.knee_b, f.fold_f, f.fold_b, f.trunk_w, f.face, f.elb_f, f.elb_b, f.uaw_f, f.uaw_b, f.gw, f.over, f.spin, f.yaw_board, f.yaw_sho, f.yaw_look, f.eyes_off])
	if _wants("flip"):
		print("flips: shoes to the toe side of the board's middle line between a fifth and two thirds of the turn, cm")
		rep["flip"] = {}
		for id: String in FLIP_IDS:
			var d: Array = FLIP_IDS[id]
			var r := play(root, wq, es, Vector3(13, 0, 30), 0.0, 6.0, 2.4, [[0.4, "pop", true], [0.8, "pop", false], [0.84, "x", float(d[0])], [0.84, "y", float(d[1])], [0.86, "flip", true], [0.98, "flip", false], [1.0, "x", 0.0], [1.0, "y", 0.0]])
			took.call(r)
			var o := flip_of(r)
			rep.flip[id] = o
			print("  %-9s front %5.1f  back %5.1f  apart %4.1f  both on one side %3.0f %%  front ahead of back %4.1f  highest %4.1f %4.1f  back knee to %3.0f  hips %5.1f" % [id, o.front * 100, o.back * 100, o.gap * 100, o.same * 100, o.along * 100, o.up_f * 100, o.up_b * 100, o.knee_b, o.hip_side * 100])
			if frames_of == "flip " + id:
				for x: Array in o.rows:
					print("     p %.2f front %4d %4d %4d  back %4d %4d %4d  knees %3d %3d  knee to the toe side of the hip %4d %4d  hips %4d %4d" % x)
			o.erase("rows")
	if _wants("slide"):
		print("board round before a slide: degrees at the lock, the most in one frame, and over how long it comes round (10 to 90 %)")
		rep["slide"] = {}
		for k: Array in [["board", 1, 0], ["lip", -1, 0], ["noseslide", 1, 1], ["tailslide", -1, -1]]:
			for when: String in ["with lock", "late"]:
				var sc := [[0.45, "pop", true], [0.85, "pop", false], [0.95, "x", float(k[1])], [0.95, "y", float(k[2])], [1.0, "lock", true], [1.75, "x", 0.0], [1.75, "y", 0.0], [2.6, "lock", false]]
				if when == "late":
					sc = [[0.45, "pop", true], [0.85, "pop", false], [1.0, "lock", true], [1.2, "x", float(k[1])], [1.2, "y", float(k[2])], [1.75, "x", 0.0], [1.75, "y", 0.0], [2.6, "lock", false]]
				var r := play(root, wq, es, Vector3(19.35, 0, 9.0), 4.0, 6.5, 2.6, sc)
				took.call(r)
				var tk := at(r, "lock")
				if tk < 0.0:
					print("  %-10s %s: no lock" % [k[0], when])
					continue
				var fr := span(r, tk - 0.45, tk + 0.35)
				var o := slide_of(r)
				rep.slide["%s %s" % [k[0], when]] = o
				print("  %-10s %-9s %-10s ends at %3.0f, at the lock %3.0f, most in a frame %4.1f, over %.2f s, begins %.2f s before the lock" % [k[0], when, o.grind, o.end, o.at_lock, o.step, o.over, o.begins])
				if frames_of == "slide %s %s" % [k[0], when]:
					for f: Dictionary in fr:
						print("     %+.3f st %d board %4.0f trunkw %4.0f" % [f.t - tk, f.st, f.board_yaw, f.trunk_w])
	if _wants("wallride"):
		print("wallride: on it, a hand within 6 cm of the wall, trunk from the wall's normal, longest in one pose, inside the wall")
		rep["wallride"] = {}
		for w: Array in [["toes", Vector3(38.2, 0, 0), 14.0, 7.5, false], ["fast", Vector3(38.0, 0, 6), 12.0, 9.0, false], ["heels", Vector3(38.2, 0, 0), 14.0, 7.5, true], ["back along it", Vector3(38.4, 0, -30), 166.0, 7.5, false]]:
			var r := play(root, wq, es, w[1], w[2], w[3], 3.2, [[0.4, "pop", true], [0.75, "pop", false], [0.8, "lock", true], [1.9, "lock", false]], w[4], true)
			took.call(r)
			var fr: Array = r.frames.filter(func(f): return f.st == SkaterSim.S.WALL)
			if fr.is_empty():
				print("  %-14s no wallride" % w[0])
				continue
			var o := wallride_of(r)
			rep.wallride[w[0]] = o
			print("  %-14s on to it: trunk to %.0f, knees %.0f, hips %.2f from the board and %.2f above it at the least; later %.2f from it" % [w[0], o.in_trunk, o.in_knee, o.low, o.above, o.tall])
			print("  %-14s on it %.2f s, hand %3.0f %% of it, trunk %2.0f to %2.0f deg from the vertical (from 0.25 s on), %3.0f to %3.0f deg from its normal, knees %3.0f to %3.0f, still %.2f, inside %d of %d frames" % [w[0], o.T, o.hand * 100, o.up_min, o.up_max, o.lean_min, o.lean_max, o.knees_min, o.knees_max, o.still, o.in_wall, r.frames.size()])
			if frames_of == "wallride " + w[0]:
				for f: Dictionary in r.frames:
					if f.st == SkaterSim.S.WALL or not (f["in"] as Array).is_empty():
						print("     %.3f st %d hand %.2f %.2f lean %3.0f trunkw %3.0f knees %3.0f %3.0f y %.2f in %s" % [f.t, f.st, f.get("hand_f", 9), f.get("hand_b", 9), f.get("wall_lean", -1), f.trunk_w, f.knee_f, f.knee_b, f.y, f["in"]])
	if _wants("pillar"):
		print("beside pillars and walls: frames with something more than %.0f mm inside" % (WALL.IN * 1000.0))
		rep["pillar"] = {}
		for goofy: bool in [false, true]:
			for off: float in [0.22, 0.32, 0.45]:
				for v: float in [1.2, 3.0, 6.0]:
					_pillar("roll %.2f at %.1f%s" % [off, v, " goofy" if goofy else ""], Vector3(PX + 0.3 + off, 0, 2), 0.0, v, minf(26.0 / v, 8.0), [], goofy, wq, es, took)
			_pillar("ollies%s" % (" goofy" if goofy else ""), Vector3(PX + 0.62, 0, 2), 0.0, 5.0, 4.0, [[0.6, "pop", true], [1.0, "pop", false], [2.2, "pop", true], [2.6, "pop", false]], goofy, wq, es, took)
			_pillar("ollies and grabs%s" % (" goofy" if goofy else ""), Vector3(PX + 0.62, 0, 2), 0.0, 5.0, 4.0, [[0.6, "pop", true], [1.0, "pop", false], [1.1, "grab", true], [1.45, "grab", false], [2.2, "pop", true], [2.6, "pop", false], [2.7, "x", -1.0], [2.72, "grab", true], [2.8, "x", 0.0], [3.0, "grab", false]], goofy, wq, es, took)
			_pillar("carve round them%s" % (" goofy" if goofy else ""), Vector3(PX + 1.5, 0, 2), 0.0, 4.0, 6.0, [[0.5, "x", -0.6], [1.5, "x", 0.6], [2.6, "x", -0.6], [3.8, "x", 0.6]], goofy, wq, es, took)
			_pillar("into one%s" % (" goofy" if goofy else ""), Vector3(PX + 0.2, 0, 2), 0.0, 2.0, 5.0, [[2.5, "x", 1.0], [4.0, "x", 0.0]], goofy, wq, es, took)
			_pillar("walls: ollies along it%s" % (" goofy" if goofy else ""), Vector3(39.72, 0, 14), 0.0, 5.0, 3.0, [[0.3, "pop", true], [0.7, "pop", false], [1.6, "pop", true], [2.0, "pop", false]], goofy, wq, es, took)
			_pillar("walls: grabs along it%s" % (" goofy" if goofy else ""), Vector3(39.72, 0, 14), 0.0, 5.0, 3.0, [[0.3, "pop", true], [0.7, "pop", false], [0.78, "grab", true], [1.1, "grab", false]], goofy, wq, es, took)
			_pillar("walls: wallride%s" % (" goofy" if goofy else ""), Vector3(38.2, 0, 0), 14.0, 7.5, 3.0, [[0.4, "pop", true], [0.75, "pop", false], [0.8, "lock", true], [1.6, "lock", false]], goofy, wq, es, took)
		var n := 0
		var bad := 0
		for k: String in rep.pillar:
			n += int(rep.pillar[k].n)
			bad += int(rep.pillar[k].bad)
		print("  all: %d of %d frames (%.1f %%)" % [bad, n, 100.0 * bad / maxi(n, 1)])
	if _wants("arms"):
		rep["by_move"] = {}
		for goofy: bool in [false, true]:
			for sc: Array in scenarios():
				var nm := String(sc[0])
				if goofy and not (nm.begins_with("rail") or nm.begins_with("ledge") or nm.contains("flip out")):
					continue
				if nm.contains("180") or nm.contains("360") or nm.begins_with("rail") or nm.begins_with("ledge") or nm.contains("grind to") or nm.contains("grab") or nm.contains("ollie") or nm.contains("flip"):
					var r := play(root, wq, es, sc[1], sc[2], sc[3], sc[4], sc[5], goofy)
					took.call(r)
					var one := {}
					arms_of(r.frames.filter(func(f): return f.st == SkaterSim.S.AIR or f.st == SkaterSim.S.GRIND), one)
					if int(one.get("bent", 0)) > 0 or int(one.get("hook", 0)) > 0:
						rep.by_move[nm + (" goofy" if goofy else "")] = one
						print("  %-34s a hand by the head on a bent arm: front %d, back %d of %d frames, over the head %d" % [nm + (" goofy" if goofy else ""), one.get("bent_f", 0), one.get("bent_b", 0), one.n, one.hook])
	rep["arms"] = arms
	for k: String in arms:
		var o: Dictionary = arms[k]
		if not o.is_empty():
			print("arms, %s: over the head %d of %d frames (%.1f %%), a hand by the head on a bent arm %.1f %% of %d arms, upper arm over 35 degrees above level %.1f %%, highest wrist %.2f m over the top of the head" % [k, o.hook, o.n, 100.0 * o.hook / o.n, 50.0 * o.bent / o.n, o.n * 2, 100.0 * o.hi / o.n, o.top])
	if json_out != "":
		var fa := FileAccess.open(json_out, FileAccess.WRITE)
		fa.store_string(JSON.stringify(rep, " "))
		fa.close()
	quit(0)


func _pillar(nm: String, pos: Vector3, deg: float, v: float, secs: float, sc: Array, goofy: bool, wq: WorldQuery, es: EdgeSet, took: Callable) -> void:
	var r := play(root, wq, es, pos, deg, v, secs, sc, goofy, true)
	took.call(r)
	var bad := 0
	var worst := {}
	for f: Dictionary in r.frames:
		if not (f["in"] as Array).is_empty():
			bad += 1
			for q: Array in f["in"]:
				worst[q[0]] = maxf(float(worst.get(q[0], 0.0)), q[1])
	rep.pillar[nm] = {"n": r.frames.size(), "bad": bad, "worst": worst}
	if bad > 0:
		print("  %-34s %3d of %3d  %s" % [nm, bad, r.frames.size(), ", ".join(worst.keys().map(func(k): return "%s %.0f mm" % [k, worst[k] * 1000.0]))])
	if frames_of == nm:
		for f: Dictionary in r.frames:
			if not (f["in"] as Array).is_empty():
				print("     %.3f st %d  %s" % [f.t, f.st, f["in"]])
