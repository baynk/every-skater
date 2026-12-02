class_name RiderRig
extends Node3D
## Puts a Pose onto a humanoid Skeleton3D (Godot SkeletonProfileHumanoid names), any proportions.

const CORE := ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head",
	"LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftToes",
	"RightUpperLeg", "RightLowerLeg", "RightFoot", "RightToes"]
enum { HIPS, SPINE, CHEST, UCHEST, NECK, HEAD, LSH, LUA, LLA, LH, RSH, RUA, RLA, RH, LUL, LLL, LF, LT, RUL, RLL, RF, RT }

var skel: Skeleton3D
var idx := PackedInt32Array()
var parent := PackedInt32Array()      # parent in CORE order, -1 if none
var rest_g: Array[Transform3D] = []   # rest globals in skeleton space
var rest_dir: Array[Vector3] = []     # bone direction at rest (toward its child)
var corr: Array[Quaternion] = []      # from rest to T-pose (global)
var len_ua := [0.28, 0.28]
var len_la := [0.26, 0.26]
var len_ul := [0.43, 0.43]
var len_ll := [0.43, 0.43]
var ankle_h := 0.09
var foot_back_of_ball := 0.13
var sole_shift := 0.035               # ankle sits this far behind the middle of the sole
var hip_local := [Vector3.ZERO, Vector3.ZERO]
var g: Array[Transform3D] = []        # solved globals
var leg_gap := [0.0, 0.0]             # how far short a leg fell (should be 0)
var hand_ik: Array = [null, null]     # per side: null or [position, weight]
var dt := 0.0166
var hinge_c: Array = [null, null]     # which way each elbow folds, in chest space: it turns, it does not flip
var hinge_v := [0.0, 0.0]
var head_arm := 0.372                 # how far the head goes for a radian of the chest
var dress: Hero = null                # what the body wears and does with its hands; null for the stand-in

# what the arms keep out of: bone, two ends as they stand at rest, radius (flesh and cloth)
const BODY := [
	[HIPS, Vector3(-0.07, 0.975, 0.015), Vector3(0.07, 0.975, 0.015), 0.110],
	[SPINE, Vector3(-0.06, 1.10, 0.02), Vector3(0.06, 1.10, 0.02), 0.108],
	[CHEST, Vector3(-0.07, 1.25, 0.03), Vector3(0.07, 1.25, 0.03), 0.118],
	[UCHEST, Vector3(-0.075, 1.37, 0.04), Vector3(0.075, 1.37, 0.04), 0.114],
	[HEAD, Vector3(0, 1.69, 0.07), Vector3(0, 1.73, 0.07), 0.110],
]
const ARM_AT := [0.0, 0.35, 0.7, 1.0, 1.27, 1.52, -0.22, -0.45]       # along the forearm (over 1: the hand; less than 0: back along the upper arm)
const ARM_R := [0.044, 0.040, 0.035, 0.030, 0.034, 0.028, 0.046, 0.048]
const ARM_FORE := 5                   # (the first so many; the trunk and walls leave the fingers and the upper arm alone)
const THIGH := [0.098, 0.084]         # the trousers of a thigh, at the hip and at the knee
const SHIN := 0.060
var body_l: Array = []                # the ends in their bones
var keep_out := true                  # for tests
static var over_knees := true         # for tests
static var roll := 0.9                # how much of a hollow back the pelvis takes away by rolling under, when both thighs are up (0: for tests)
var rolled := 0.0                     # by so much it has (radians)
var arm_e := [Vector3.ZERO, Vector3.ZERO]     # how far elbow and wrist are held off what they would go into, in chest space
var arm_ev := [Vector3.ZERO, Vector3.ZERO]
var arm_w := [Vector3.ZERO, Vector3.ZERO]
var arm_wv := [Vector3.ZERO, Vector3.ZERO]
var fore_was := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]  # where each forearm (0, 1) and upper arm (2, 3) pointed (chest space), and how that went
var fore_v := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var fore_n := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var fore_on := [false, false, false, false]         # ... it is on its way to where it has to be
var sit_up := Vector3.ZERO            # how far the chest is turned back from the knees, in hip space
var sit_upv := Vector3.ZERO
var walls: Array = []                 # [point, normal] of what stands beside him, in rider space ([2]: so far before it is the point, for what is on its way there)
var hand_out := [0.0, 0.0]            # how much of an arm (left, right) is on its way to a wall: it is kept off the wall, not off where it will be
const KNEE_MOST := 0.75               # how far a knee goes out of the way of an arm (rad, round the line from hip to ankle)
const KNEE_STEPS := 10
const OVER_KNEE := 0.9                # m: so far above what it lets go of goes a hand on its way back
const ROUND := 0.28                   # m: so far round in front of his own leg goes a hand that reaches over it
const REACH := 0.32                   # s: for so long
const NEAR_S := 0.5                   # m: and not so near to its shoulder that the elbow would have to turn over
const HAND_MOST := 100.0              # m/s^2: no harder is a hand pushed on its way there and back
var reach_t := [0.0, 0.0]
var reach_round := [0.0, 0.0]
var reach_x := [Vector3.ZERO, Vector3.ZERO]
var reach_v := [Vector3.ZERO, Vector3.ZERO]
var let_over := [0.0, 0.0]
var hand_was := [0.0, 0.0]
var neck_k := 0.45                     # how far the neck goes along with the head, between the chest and it (a trunk that lies down with the eyes up needs more of it)
var letting := [0.0, 0.0]
var knee_fast := 0.0                    # rad/s: no knee goes round the line from hip to ankle faster (0: as it is asked); where leg and knee point the same way it is not said where the knee is, and it jumped
var knee_was := [Vector3.ZERO, Vector3.ZERO]
var elbow_fast := 0.0                   # the same of the elbow of a hand that holds, round the line from shoulder to hand
var elbow_was := [Vector3.ZERO, Vector3.ZERO]
var knee_way := [0.0, 0.0]
var knee_turn := [0.0, 0.0]
var knee_turnv := [0.0, 0.0]
var arms_known := false               # there is a frame before this one
var across_at := 0.0
const LEAD := 0.035                   # s
var arm_gap := [[0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0]]


func bind(s: Skeleton3D) -> void:
	skel = s
	idx.resize(CORE.size())
	parent.resize(CORE.size())
	for i in CORE.size():
		idx[i] = s.find_bone(CORE[i])
		if idx[i] < 0:
			push_error("rig is missing bone " + CORE[i])
	for i in CORE.size():
		var p := s.get_bone_parent(idx[i])
		parent[i] = -1
		while p >= 0:
			var c := idx.find(p)
			if c >= 0:
				parent[i] = c
				break
			p = s.get_bone_parent(p)
	rest_g.resize(CORE.size())
	g.resize(CORE.size())
	corr.resize(CORE.size())
	rest_dir.resize(CORE.size())
	for i in CORE.size():
		rest_g[i] = s.get_bone_global_rest(idx[i]).orthonormalized()
	# directions at rest and what a clean T-pose would be
	var child := {HIPS: SPINE, SPINE: CHEST, CHEST: UCHEST, UCHEST: NECK, NECK: HEAD, LSH: LUA, LUA: LLA, LLA: LH, RSH: RUA, RUA: RLA, RLA: RH, LUL: LLL, LLL: LF, RUL: RLL, RLL: RF, LF: LT, RF: RT}
	var want := {LUA: Vector3.RIGHT, LLA: Vector3.RIGHT, RUA: Vector3.LEFT, RLA: Vector3.LEFT, LH: Vector3.RIGHT, RH: Vector3.LEFT,
		LUL: Vector3.DOWN, LLL: Vector3.DOWN, RUL: Vector3.DOWN, RLL: Vector3.DOWN}
	for i in CORE.size():
		corr[i] = Quaternion.IDENTITY
		if child.has(i):
			rest_dir[i] = (rest_g[child[i]].origin - rest_g[i].origin).normalized()
		else:
			rest_dir[i] = Vector3.UP
		if i == LH or i == RH:
			rest_dir[i] = rest_dir[LLA if i == LH else RLA]
		if want.has(i):
			corr[i] = _arc(rest_dir[i], want[i])
	len_ua = [rest_g[LUA].origin.distance_to(rest_g[LLA].origin), rest_g[RUA].origin.distance_to(rest_g[RLA].origin)]
	len_la = [rest_g[LLA].origin.distance_to(rest_g[LH].origin), rest_g[RLA].origin.distance_to(rest_g[RH].origin)]
	len_ul = [rest_g[LUL].origin.distance_to(rest_g[LLL].origin), rest_g[RUL].origin.distance_to(rest_g[RLL].origin)]
	len_ll = [rest_g[LLL].origin.distance_to(rest_g[LF].origin), rest_g[RLL].origin.distance_to(rest_g[RF].origin)]
	ankle_h = rest_g[LF].origin.y
	sole_shift = s.get_meta("sole_shift", sole_shift)
	dress = s.get_node_or_null("Dress") as Hero
	hip_local = [rest_g[LUL].origin - rest_g[HIPS].origin, rest_g[RUL].origin - rest_g[HIPS].origin]
	body_l.clear()
	for b: Array in BODY:
		body_l.append([b[0], rest_g[b[0]].affine_inverse() * (b[1] as Vector3), rest_g[b[0]].affine_inverse() * (b[2] as Vector3), b[3]])
	head_arm = 0.30 * rest_g[SPINE].origin.distance_to(rest_g[CHEST].origin) + 0.68 * rest_g[CHEST].origin.distance_to(rest_g[UCHEST].origin) + rest_g[UCHEST].origin.distance_to(rest_g[HEAD].origin)


## The body is somewhere else all of a sudden: nothing it was doing goes on.
func forget() -> void:
	for s in 2:
		hinge_c[s] = null
		hinge_v[s] = 0.0
		arm_e[s] = Vector3.ZERO
		arm_ev[s] = Vector3.ZERO
		arm_w[s] = Vector3.ZERO
		arm_wv[s] = Vector3.ZERO
		fore_was[s] = Vector3.ZERO
		fore_was[2 + s] = Vector3.ZERO
		knee_turn[s] = 0.0
		knee_turnv[s] = 0.0
		knee_was[s] = Vector3.ZERO
		elbow_was[s] = Vector3.ZERO
		knee_way[s] = 0.0
		hand_was[s] = 0.0
		letting[s] = 0.0
		reach_t[s] = 0.0
		reach_round[s] = 0.0
		reach_x[s] = Vector3.ZERO
		reach_v[s] = Vector3.ZERO
	arms_known = false
	sit_up = Vector3.ZERO
	sit_upv = Vector3.ZERO


## Where a shoulder is for these hips and this chest (arm not raised). Leaves the trunk of `g` put, the rest as it was.
func shoulder(hips: Vector3, q_hips: Quaternion, q_chest: Quaternion, s: int) -> Vector3:
	_put(HIPS, hips, q_hips)
	_chain(SPINE, q_hips.slerp(q_chest, 0.30))
	_chain(CHEST, q_hips.slerp(q_chest, 0.68))
	_chain(UCHEST, q_chest)
	var sh := LSH if s == 0 else RSH
	_chain(sh, q_chest)
	return g[sh] * (rest_g[sh].affine_inverse() * rest_g[LUA if s == 0 else RUA].origin)


## The same, and `g` stays as it was: between the pictures `g` is what is drawn, and a fall that begins there begins from it.
func shoulder_at(hips: Vector3, q_hips: Quaternion, q_chest: Quaternion, s: int) -> Vector3:
	var sh := LSH if s == 0 else RSH
	var was := [g[HIPS], g[SPINE], g[CHEST], g[UCHEST], g[sh]]
	var at := shoulder(hips, q_hips, q_chest, s)
	g[HIPS] = was[0]
	g[SPINE] = was[1]
	g[CHEST] = was[2]
	g[UCHEST] = was[3]
	g[sh] = was[4]
	return at


## Hips, spine, chest, neck, head and shoulders for these turns; legs and arms stay as they were in `g`.
func trunk(hips: Vector3, q_hips: Quaternion, q_chest: Quaternion, q_head: Quaternion) -> void:
	_put(HIPS, hips, q_hips)
	_chain(SPINE, q_hips.slerp(q_chest, 0.30))
	_chain(CHEST, q_hips.slerp(q_chest, 0.68))
	_chain(UCHEST, q_chest)
	_chain(NECK, q_chest.slerp(q_head, neck_k))
	_chain(HEAD, q_head)


## Where a knee is for these hips and this foot.
func knee(s: int, hips: Vector3, q_hips: Quaternion, sole: Vector3, qf: Quaternion, knee_dir: Vector3) -> Vector3:
	var ankle := sole + qf * Vector3(0, ankle_h, -sole_shift)
	var hip := hips + q_hips * (hip_local[s] as Vector3)
	var d := ankle - hip
	var l1: float = len_ul[s]
	var l2: float = len_ll[s]
	var dist := clampf(d.length(), absf(l1 - l2) + 0.02, (l1 + l2) * 0.9995)
	var dn := d.normalized()
	var kd := knee_dir - dn * knee_dir.dot(dn)
	if kd.length() < 0.05:
		kd = qf * Vector3.BACK
		kd = kd - dn * kd.dot(dn)
	var ca := clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
	return hip + dn * (l1 * ca) + kd.normalized() * (l1 * sqrt(maxf(0.0, 1.0 - ca * ca)))


static func _arc(a: Vector3, b: Vector3) -> Quaternion:
	var d := a.dot(b)
	if d > 0.99999:
		return Quaternion.IDENTITY
	if d < -0.99999:
		var ax := a.cross(Vector3.RIGHT)
		if ax.length() < 0.01:
			ax = a.cross(Vector3.UP)
		return Quaternion(ax.normalized(), PI)
	return Quaternion(a, b)


## Everything here is in skeleton space, which equals rider space.
## `feet` = two dictionaries {pos: sole centre, q: global rotation of the foot from T-pose, w: 1}
## index 0 = left foot, 1 = right foot. arms index 0 = left, 1 = right, in chest space (x outward).
func solve(hips: Vector3, q_hips: Quaternion, q_chest: Quaternion, q_head: Quaternion, ua: Array, la: Array, foot_pos: Array, foot_q: Array, knee_dir: Array, shrug: Array = [0.0, 0.0]) -> void:
	_put(HIPS, hips, q_hips)
	# --- legs
	for s in 2:
		var ul := LUL if s == 0 else RUL
		var ll := LLL if s == 0 else RLL
		var ft := LF if s == 0 else RF
		var to := LT if s == 0 else RT
		var qf: Quaternion = foot_q[s]
		var sole: Vector3 = foot_pos[s]
		# the ankle sits above and slightly behind the middle of the sole
		var ankle := sole + qf * Vector3(0, ankle_h, -sole_shift)
		var hip := g[HIPS].origin + q_hips * (hip_local[s] as Vector3)
		var d := ankle - hip
		var l1: float = len_ul[s]
		var l2: float = len_ll[s]
		var dist := d.length()
		var mx := (l1 + l2) * 0.9995
		leg_gap[s] = maxf(0.0, dist - mx)
		dist = clampf(dist, absf(l1 - l2) + 0.02, mx)
		var dn := d.normalized()
		var kd: Vector3 = knee_dir[s]
		kd = (kd - dn * kd.dot(dn))
		if kd.length() < 0.05:
			kd = qf * Vector3.BACK
			kd = kd - dn * kd.dot(dn)
		kd = kd.normalized()
		var ca := clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
		var sa := sqrt(maxf(0.0, 1.0 - ca * ca))
		var foot := hip + dn * dist
		if keep_out and over_knees:
			kd = _past_the_arms(s, hip, dn, kd, l1 * ca, l1 * sa, foot)
		if knee_fast > 0.0:
			kd = _goes_round(s, dn, kd)
		knee_was[s] = kd
		var knee := hip + dn * (l1 * ca) + kd * (l1 * sa)
		var d1 := (knee - hip).normalized()
		var d2 := (foot - knee).normalized()
		# hinge axis at rest: knees fold forward, so axis = DOWN x BACK(+Z) = ...
		var rest_h := Vector3.DOWN.cross(Vector3.BACK)
		# (from the line hip to ankle, not from the thigh: folded past a right angle the thigh crosses over where the knee points)
		var hinge := dn.cross(kd).normalized()
		_put(ul, hip, _frame(Vector3.DOWN, rest_h, d1, hinge))
		_put(ll, knee, _frame(Vector3.DOWN, rest_h, d2, hinge))
		_put(ft, foot, qf)
		_chain(to, qf)
	# --- trunk
	if keep_out:
		q_chest = _off_the_knees(q_hips, q_chest)
	var q1 := q_hips.slerp(q_chest, 0.30)
	var q2 := q_hips.slerp(q_chest, 0.68)
	_chain(SPINE, q1)
	_chain(CHEST, q2)
	_chain(UCHEST, q_chest)
	var q_neck := q_chest.slerp(q_head, neck_k)
	_chain(NECK, q_neck)
	_chain(HEAD, q_head)
	_roll_under(q_hips, q_chest)
	# --- arms
	for s in 2:
		var sh := LSH if s == 0 else RSH
		var up := LUA if s == 0 else RUA
		var lo := LLA if s == 0 else RLA
		var ha := LH if s == 0 else RH
		var sgn := 1.0 if s == 0 else -1.0
		var u: Vector3 = ua[s]
		var f: Vector3 = la[s]
		var u_c := Vector3(u.x * sgn, u.y, u.z).normalized()
		var f_c := Vector3(f.x * sgn, f.y, f.z).normalized()
		# the collar bone follows a raised or forward arm
		var at_ := u_c
		if arms_known and (fore_was[2 + s] as Vector3) != Vector3.ZERO and (fore_on[2 + s] or u_c.angle_to(((fore_was[2 + s] as Vector3) + (fore_v[2 + s] as Vector3) * dt).normalized()) > FLIP_U and hand_ik[s] == null):
			# (an arm that is still on its way there)
			at_ = fore_was[2 + s]
		var lift := clampf((at_.y + 0.25) * 22.0, -4.0, 26.0) + float(shrug[s])
		var fw := clampf(at_.z * 16.0, -10.0, 16.0)
		var q_sh := q_chest * Quaternion(Vector3.BACK, deg_to_rad(lift) * sgn) * Quaternion(Vector3.UP, -deg_to_rad(fw) * sgn)
		_chain(sh, q_sh)
		var du := (q_chest * u_c).normalized()
		var df := (q_chest * f_c).normalized()
		var tdir := Vector3.RIGHT * sgn
		if hand_ik[s] == null:
			hand_was[s] = 0.0
			letting[s] = 0.0
			reach_t[s] = 0.0
			reach_round[s] = 0.0
			reach_x[s] = Vector3.ZERO
			reach_v[s] = Vector3.ZERO
			elbow_was[s] = Vector3.ZERO
		else:
			# reach for a point
			var sp: Vector3 = g[sh] * (rest_g[sh].affine_inverse() * rest_g[up].origin)
			var w: float = hand_ik[s][1]
			var tgt: Vector3 = hand_ik[s][0]
			var wt := w
			if over_knees:
				var up_to := Vector3.ZERO
				# a hand that lets go comes back over the knee, not through it: up first, then out. (From behind the legs it comes the way it went.)
				if w > float(hand_was[s]) and float(letting[s]) > 0.5:
					reach_t[s] = 0.0
					reach_round[s] = 0.0
				letting[s] = move_toward(letting[s], 1.0 if w < float(hand_was[s]) else 0.0, dt * 8.0)
				var fr: Vector3 = q_hips * Vector3.BACK
				if float(letting[s]) < dt * 8.0 + 0.001:
					let_over[s] = smoothstep(-0.04, 0.06, (tgt - (g[LF].origin + g[RF].origin) * 0.5).dot(fr))
				var off := 1.0 - clampf(w, 0.0, 1.0)
				var k: float = float(letting[s]) * float(let_over[s])
				up_to = q_chest * Vector3.UP * (OVER_KNEE * k * off * off / (off + 0.06))
				wt = lerpf(w, smoothstep(0.0, 0.6, w), 0.7 * k)
				# and one that would go through a leg on its way there goes round in front of it
				reach_t[s] += dt
				var far := _inside(s, tgt)
				if far > 0.0 and float(reach_t[s]) < REACH and float(letting[s]) < 0.5:
					var to := _reach(s, sp, tgt, du, q_chest)
					var deep := -1.0
					for part: float in [0.3, 0.5, 0.65, 0.8, 0.9]:
						var el := sp + SkaterSim._turn(du, to[0], part) * float(len_ua[s])
						var arm: Array = [[sp, el, el + SkaterSim._turn(df, to[1], part) * (float(len_la[s]) + 0.06)]]
						for q in 2:
							deep = maxf(deep, _in_the_way(g[LUL if q == 0 else RUL].origin, g[LLL if q == 0 else RLL].origin, g[LF if q == 0 else RF].origin, arm))
					# (once it goes round it goes round: the knee gives way meanwhile, and would call it back)
					reach_round[s] = maxf(reach_round[s], far * clampf((deep - 0.05) / 0.04, 0.0, 1.0))
				fr.y = 0.0
				var swing := sin(PI * minf(float(reach_t[s]) / REACH, 1.0))
				up_to += (fr.normalized() * 0.95 + Vector3.UP * 0.31) * (ROUND * float(reach_round[s]) * (1.0 - float(letting[s])) * swing * swing / maxf(w, 0.5))
				# (in chest space: the space of the whole rider turns about at once where he changes direction)
				var by := _follow(reach_x[s], reach_v[s], q_chest.inverse() * up_to, HAND_MOST, dt)
				reach_x[s] = by[0]
				reach_v[s] = by[1]
				tgt += q_chest * (reach_x[s] as Vector3)
				if float(reach_round[s]) > 0.0 and (tgt - sp).length() < NEAR_S:
					tgt = sp + (tgt - sp).normalized() * minf(NEAR_S, ((hand_ik[s][0] as Vector3) - sp).length())
			hand_was[s] = w
			var to := _reach(s, sp, tgt, du, q_chest)
			if elbow_fast > 0.0:
				to = _elbow_round(s, sp, tgt, to, q_chest)
			else:
				elbow_was[s] = Vector3.ZERO
			du = SkaterSim._turn(du, to[0], wt)
			df = SkaterSim._turn(df, to[1], wt)
		if keep_out:
			var kept := _off_the_body(s, g[sh] * (rest_g[sh].affine_inverse() * rest_g[up].origin), du, df, q_chest)
			du = kept[0]
			df = kept[1]
		du = _no_flip(2 + s, s, du, q_chest, FLIP_U, UPPER_MOST)
		df = _no_flip(s, s, df, q_chest, FLIP, FORE_MOST)
		# hinge: the elbow folds toward the front of the arm. A nearly straight arm keeps the fold it had, and a
		# new one is turned to at the speed an upper arm can roll.
		var raw := du.cross(df)
		var bend := raw.length()
		var rest_h := (q_chest * tdir.cross(Vector3.BACK)).normalized()
		var prev: Vector3 = q_chest * (hinge_c[s] as Vector3) if hinge_c[s] != null else rest_h
		prev = prev - du * prev.dot(du)
		if prev.length() < 0.05:
			prev = rest_h - du * rest_h.dot(du)
		if prev.length() < 0.05:
			prev = (q_chest * Vector3.UP) - du * (q_chest * Vector3.UP).dot(du)
		prev = prev.normalized()
		var hinge := prev
		if bend > 0.02:
			var to := raw / bend
			var ang := prev.signed_angle_to(to, du)
			if hinge_c[s] == null:
				hinge = to
				hinge_v[s] = 0.0
			else:
				var y := 1.386294 / lerpf(0.50, 0.055, smoothstep(0.02, 0.35, bend))
				y = minf(y, sqrt(160.0 / maxf(absf(ang), 0.05)))
				var j: float = hinge_v[s] - ang * y
				var ex := exp(-y * dt)
				var e1 := (-ang + j * dt) * ex
				hinge_v[s] = (hinge_v[s] - j * y * dt) * ex
				hinge = prev.rotated(du.normalized(), ang + e1)
		hinge_c[s] = q_chest.inverse() * hinge
		var q_up := _frame(tdir, tdir.cross(Vector3.BACK), du, hinge)
		_chain(up, q_up)
		var q_lo := (_arc(q_up * tdir, df) * q_up).normalized()
		_chain(lo, q_lo)
		_chain(ha, q_lo)
	arms_known = true
	_write()


## Whether the way of this hand to what it holds goes over its own side's leg to the toe side (0 to 1).
func _inside(s: int, tgt: Vector3) -> float:
	var own := g[LF if s == 0 else RF]
	var other := g[RF if s == 0 else LF]
	var along := (other.origin - own.origin).normalized()
	var toes := Vector3.ZERO
	for f in [LF, RF]:
		toes += (g[f].basis * rest_g[f].basis.inverse()) * Vector3.BACK
	toes = (toes - along * toes.dot(along)).normalized()
	var d := tgt - own.origin
	return smoothstep(0.12, 0.20, d.dot(along)) * smoothstep(0.0, 0.05, (tgt - (own.origin + other.origin) * 0.5).dot(toes))


## The upper arm and the forearm of a hand at tgt: two bones, the elbow kept on the side the pose already had.
func _reach(s: int, sp: Vector3, tgt: Vector3, du: Vector3, q_chest: Quaternion) -> Array:
	var dv := tgt - sp
	var a1: float = len_ua[s]
	var a2: float = len_la[s] + 0.06
	# an arm comes up to its full length gently, it does not hit it
	var full := (a1 + a2) * 0.998
	var soft := full * 0.90
	var dl := dv.length()
	if dl > soft:
		dl = soft + (full - soft) * (1.0 - exp(-(dl - soft) / (full - soft)))
	dl = maxf(dl, absf(a1 - a2) + 0.02)
	var dn := dv.normalized()
	var pole := (du - dn * du.dot(dn)) + (q_chest * Vector3(0.5 if s == 0 else -0.5, -0.2, -0.4))
	if (hand_ik[s] as Array).size() > 2 and (hand_ik[s][2] as Vector3) != Vector3.ZERO:
		pole = pole * 0.25 + (hand_ik[s][2] as Vector3)
	pole = (pole - dn * pole.dot(dn)).normalized()
	var ca := clampf((a1 * a1 + dl * dl - a2 * a2) / (2.0 * a1 * dl), -1.0, 1.0)
	var el := sp + dn * (a1 * ca) + pole * (a1 * sqrt(maxf(0.0, 1.0 - ca * ca)))
	return [(el - sp).normalized(), (sp + dn * dl - el).normalized()]


## The elbow of a hand that holds goes round the line from shoulder to hand at no more than elbow_fast (chest space): where the side it is asked to lies along that line it jumped to the other one.
func _elbow_round(s: int, sp: Vector3, tgt: Vector3, to: Array, q_chest: Quaternion) -> Array:
	var dn := (tgt - sp).normalized()
	var u: Vector3 = to[0]
	var out := u - dn * u.dot(dn)
	if out.length() < 0.03:
		return to
	var was: Vector3 = (q_chest * (elbow_was[s] as Vector3)).slide(dn)
	var on := out.normalized()
	if was.length() > 0.05:
		was = was.normalized()
		var a := was.signed_angle_to(on, dn)
		var most := elbow_fast * dt
		if absf(a) > most:
			on = was.rotated(dn, signf(a) * most)
	elbow_was[s] = q_chest.inverse() * on
	var a1: float = len_ua[s]
	var a2: float = len_la[s] + 0.06
	var hand := u * a1 + (to[1] as Vector3) * a2
	var el := (dn * u.dot(dn) + on * out.length()).normalized() * a1
	return [el.normalized(), (hand - el).normalized()]


static func _near(p: Vector3, a: Vector3, b: Vector3) -> Vector3:
	var d := b - a
	return a + d * clampf((p - a).dot(d) / maxf(d.length_squared(), 1e-9), 0.0, 1.0)


## (an elbow weighs something: however far it has to go, it is not flung there. most = m/s^2)
static func _ease_to(x: Vector3, v: Vector3, goal: Vector3, half: float, h: float, most := 1.0e9) -> Array:
	var y := minf(1.386294 / half, sqrt(most / maxf((x - goal).length(), 0.001)))
	var j0 := x - goal
	var j1 := v + j0 * y
	var e := exp(-y * h)
	return [(j0 + j1 * h) * e + goal, (v - j1 * (y * h)) * e]


## What follows `goal` as fast as it can that is never pushed harder than `most` (m/s^2), and stops there.
static func _follow(x: Vector3, v: Vector3, goal: Vector3, most: float, h: float) -> Array:
	var d := goal - x
	var l := d.length()
	var to := (d / l * minf(l / h, sqrt(1.6 * most * l)) if l > 1e-6 else Vector3.ZERO) - v
	v += to.limit_length(most * h)
	return [x + v * h, v]


## A knee that is asked to be on the other side of the line from hip to ankle goes round it, the way it has begun.
func _goes_round(s: int, dn: Vector3, kd: Vector3) -> Vector3:
	var was: Vector3 = (knee_was[s] as Vector3).slide(dn)
	if was.length() < 0.05:
		return kd
	was = was.normalized()
	var a := was.signed_angle_to(kd, dn)
	var most := knee_fast * dt
	if absf(a) <= most:
		knee_way[s] = 0.0
		return kd
	if absf(a) > 2.2 and float(knee_way[s]) != 0.0:
		a = absf(a) * float(knee_way[s])
	knee_way[s] = signf(a)
	return was.rotated(dn, signf(a) * most)


## A knee that is in the way of an arm that holds on to something goes round the line from hip to ankle, as far as it has to and
## no further than a knee goes. (The arm is where it was a frame ago: it is solved after the legs. One that is on its way there is
## also where it will be.)
func _past_the_arms(s: int, hip: Vector3, dn: Vector3, kd: Vector3, al: float, out: float, foot: Vector3) -> Vector3:
	var want := 0.0
	for a in 2:
		var hold: float = clampf(hand_ik[a][1], 0.0, 1.0) if hand_ik[a] != null else 0.0
		if hold < 0.02 or not arms_known:
			continue
		var sh: Vector3 = g[LUA if a == 0 else RUA].origin
		var el: Vector3 = g[LLA if a == 0 else RLA].origin
		var ha: Vector3 = g[LH if a == 0 else RH].origin
		var arms: Array = [[sh, el, ha + (ha - el).normalized() * 0.06]]
		if float(hand_ik[a][1]) > float(hand_was[a]) and hold < 0.9:
			var dv: Vector3 = (hand_ik[a][0] as Vector3) - sh
			var l1: float = len_ua[a]
			var l2: float = float(len_la[a]) + 0.06
			var dl := clampf(dv.length(), absf(l1 - l2) + 0.02, (l1 + l2) * 0.998)
			var ax := dv.normalized()
			var pole: Vector3 = el - sh
			if (hand_ik[a] as Array).size() > 2 and (hand_ik[a][2] as Vector3) != Vector3.ZERO:
				pole = pole * 0.25 + (hand_ik[a][2] as Vector3)
			pole = (pole - ax * pole.dot(ax)).normalized()
			var cs := clampf((l1 * l1 + dl * dl - l2 * l2) / (2.0 * l1 * dl), -1.0, 1.0)
			arms.append([sh, sh + ax * (l1 * cs) + pole * (l1 * sqrt(maxf(0.0, 1.0 - cs * cs))), sh + ax * dl])
		if _in_the_way(hip, hip + dn * al + kd.rotated(dn, knee_turn[s]) * out, foot, arms) <= 0.0 and _in_the_way(hip, hip + dn * al + kd * out, foot, arms) <= 0.0:
			continue
		var best := 0.0
		var least := 1e9
		for k in range(-KNEE_STEPS, KNEE_STEPS + 1):
			var phi := KNEE_MOST * k / KNEE_STEPS
			var c := maxf(_in_the_way(hip, hip + dn * al + kd.rotated(dn, phi) * out, foot, arms), 0.0) * 10.0 + absf(phi) * 0.30 + absf(phi - float(knee_turn[s])) * 0.20
			if c < least:
				least = c
				best = phi
		if absf(best * hold) > absf(want):
			want = best * smoothstep(0.02, 0.40, hold)
	var e := RiderAnimator.spring_f(knee_turn[s], knee_turnv[s], want, 0.045 if absf(want) > absf(knee_turn[s]) else 0.09, dt)
	knee_turn[s] = e[0]
	knee_turnv[s] = e[1]
	return kd.rotated(dn, knee_turn[s]) if absf(knee_turn[s]) > 0.0005 else kd


## How far a leg is inside an arm (m; less than 0: clear of it).
static func _in_the_way(hip: Vector3, kn: Vector3, foot: Vector3, arms: Array) -> float:
	var deep := -1.0
	var th := hip.lerp(kn, 0.35)
	var an := kn.lerp(foot, 0.70)
	for m: Array in arms:
		for k in 4:
			var r := Geometry3D.get_closest_points_between_segments(th if k < 2 else kn, kn if k < 2 else an, m[k % 2], m[k % 2 + 1])
			deep = maxf(deep, (0.092 if k < 2 else 0.076) + (0.050 if k % 2 == 0 else 0.042) - r[0].distance_to(r[1]))
	return deep


## Nobody folds at the hips with a hollow back: where the thighs are up and the chest is turned back over them, the pelvis rolls under, about the
## line of its two joints (the legs, the chest and all that hangs from it stay where they are).
func _roll_under(q_hips: Quaternion, q_chest: Quaternion) -> void:
	var inv := q_hips.inverse()
	var up := inv * (q_chest * Vector3.UP)
	var hollow := atan2(-up.z, maxf(up.y, 0.1))
	var lift := 0.0
	for s in 2:
		var t := inv * (g[LLL if s == 0 else RLL].origin - g[LUL if s == 0 else RUL].origin).normalized()
		lift += 0.5 * atan2(t.z, -t.y)
	rolled = roll * smoothstep(0.7, 1.3, lift) * (hollow if hollow > 0.10 else (hollow + 0.10) * (hollow + 0.10) / 0.40 if hollow > -0.10 else 0.0)
	var mid := (g[LUL].origin + g[RUL].origin) * 0.5
	var turn := Basis((q_hips * Vector3.RIGHT).normalized(), -rolled)
	g[HIPS] = Transform3D(turn * g[HIPS].basis, mid + turn * (g[HIPS].origin - mid))


## Knees that come up to the chest turn it back rather than going into it.
func _off_the_knees(q_hips: Quaternion, q_chest: Quaternion) -> Quaternion:
	var want := Vector3.ZERO
	var o := g[HIPS].origin
	# where the ribs and the chest would be
	_chain(SPINE, q_hips.slerp(q_chest, 0.30))
	_chain(CHEST, q_hips.slerp(q_chest, 0.68))
	_chain(UCHEST, q_chest)
	for k in [2, 3]:
		var b: Array = body_l[k]
		var a0: Vector3 = g[b[0]] * (b[1] as Vector3)
		var a1: Vector3 = g[b[0]] * (b[2] as Vector3)
		for s in 2:
			var hip: Vector3 = g[LUL if s == 0 else RUL].origin
			var kn: Vector3 = g[LLL if s == 0 else RLL].origin
			var r := Geometry3D.get_closest_points_between_segments(a0, a1, hip.lerp(kn, 0.5), kn)
			var d: Vector3 = r[0] - r[1]
			var l := d.length()
			var deep: float = float(b[3]) - 0.012 + 0.066 - l
			if deep > 0.0 and l > 0.01:
				var arm: Vector3 = r[0] - o
				var ax := arm.cross(d / l)
				if ax.length() > 0.02:
					var w := ax.normalized() * minf(deep / arm.length(), 0.45)
					if w.length() > want.length():
						want = w
	var inv := q_hips.inverse()
	var e := _ease_to(sit_up, sit_upv, inv * want, 0.040, dt, 60.0)
	sit_up = e[0]
	sit_upv = e[1]
	var turn := q_hips * sit_up
	if turn.length() < 0.0005:
		return q_chest
	return (Quaternion(turn.normalized(), turn.length()) * q_chest).normalized()


## An arm that would go into the trunk, the head or a leg lies against it instead. Where a hand holds on to something only
## the elbow gives way.
func _off_the_body(s: int, sp: Vector3, du: Vector3, df: Vector3, q_chest: Quaternion) -> Array:
	var l1: float = len_ua[s]
	var l2: float = len_la[s]
	var e0 := sp + du * l1
	var w0 := e0 + df * l2
	var hold: float = clampf(hand_ik[s][1], 0.0, 1.0) if hand_ik[s] != null else 0.0
	var loose := 1.0 - smoothstep(0.10, 0.90, hold)
	var e := e0
	var w := w0
	var touched := false
	# on which side of each thigh and shin this forearm was (it is solved after the legs: what is known of it is a frame old)
	var side := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	if over_knees and arms_known and loose > 0.5:
		var pe: Vector3 = g[LLA if s == 0 else RLA].origin
		var pw: Vector3 = g[LH if s == 0 else RH].origin
		for k in 4:
			var c := _across(pe, pw, k)
			if c.w > 0.0 and c.w < 0.30:
				side[k] = Vector3(c.x, c.y, c.z) / c.w
	for pass_ in 3:
		var hit := false
		for k in 9:
			var a: Vector3
			var b: Vector3
			var r0: float
			var r1: float
			var deep := 0.0
			var at := 0.0
			var n := Vector3.ZERO
			if k < 5:
				var c: Array = body_l[k]
				a = g[c[0]] * (c[1] as Vector3)
				b = g[c[0]] * (c[2] as Vector3)
				r0 = c[3]
				r1 = r0
			else:
				var leg := (k - 5) / 2
				var kn: Vector3 = g[LLL if leg == 0 else RLL].origin
				if (k - 5) % 2 == 0:
					a = g[LUL if leg == 0 else RUL].origin
					b = kn
					r0 = THIGH[0]
					r1 = THIGH[1]
				else:
					a = kn
					b = g[LF if leg == 0 else RF].origin
					r0 = SHIN
					r1 = SHIN
				var was: Vector3 = side[k - 5]
				if was != Vector3.ZERO:
					var c := _across(e, w, k - 5)
					if c.w > 0.0 and c.w < 0.22 and Vector3(c.x, c.y, c.z).dot(was) < 0.0:
						# it would have to go through the leg to be there: it stays on its side
						n = was
						deep = r1 + 0.038 - Vector3(c.x, c.y, c.z).dot(was)
						at = across_at
			if deep == 0.0:
				deep = -0.2
				for j in ARM_AT.size() if k >= 5 else ARM_FORE:
					var t: float = ARM_AT[j]
					var p := e + (w - e) * t if t >= 0.0 else e + (e - sp) * t
					var q := _near(p, a, b)
					var d := p - q
					var l := d.length()
					var r := lerpf(r0, r1, clampf((q - a).dot(b - a) / maxf((b - a).length_squared(), 1e-9), 0.0, 1.0)) if r0 != r1 else r0
					var dd: float = r + float(ARM_R[j]) - l
					# (the hand of an arm that holds on is where it has to be)
					if t > 0.9 and dd > 0.0:
						dd *= loose
					if dd > deep and l > 0.004:
						deep = dd
						at = t
						n = d / l
				if k >= 5 and pass_ == 0 and over_knees:
					# what comes at it fast is met before it is there
					var lead := clampf((deep - float(arm_gap[s][k - 5])) / maxf(dt, 0.004) * LEAD, 0.0, 0.06) if arms_known else 0.0
					arm_gap[s][k - 5] = deep
					deep += lead * (loose if at > 0.9 else 1.0)
			if deep > 0.0:
				hit = true
				var we := clampf(1.0 - at, 0.0, 1.0) if at >= 0.0 else 1.0 + at
				var ww := clampf(at, 0.0, 1.0)
				var sum := we * we + ww * ww
				e += n * (deep * we / sum)
				w += n * (deep * ww / sum)
				e = sp + (e - sp).normalized() * l1
				w = w.lerp(w0, 1.0 - loose)
				w = e + (w - e).normalized() * l2
		for wl: Array in walls:
			var deep := 0.0
			var at := 0.0
			var ahead := float(wl[2]) * float(hand_out[s]) if wl.size() > 2 else 0.0
			for j in ARM_FORE:
				var t: float = ARM_AT[j]
				var p := e + (w - e) * t
				var dd: float = (float(ARM_R[j]) + 0.012 - ahead - (p - (wl[0] as Vector3)).dot(wl[1])) * (loose if t > 0.9 else 1.0)
				if dd > deep:
					deep = dd
					at = t
			if deep > 0.0:
				hit = true
				var n: Vector3 = wl[1]
				var we := clampf(1.0 - at, 0.0, 1.0)
				var ww := minf(at, 1.0)
				var sum := we * we + ww * ww
				e += n * (deep * we / sum)
				w += n * (deep * ww / sum)
				e = sp + (e - sp).normalized() * l1
				w = w.lerp(w0, 1.0 - loose)
				w = e + (w - e).normalized() * l2
		touched = touched or hit
		if not hit:
			break
	var inv := q_chest.inverse()
	var x := _ease_to(arm_e[s], arm_ev[s], inv * (e - e0), 0.030 if touched else 0.06, dt, lerpf(50.0, 90.0, loose))
	arm_e[s] = x[0]
	arm_ev[s] = x[1]
	x = _ease_to(arm_w[s], arm_wv[s], inv * (w - w0) * loose, 0.030 if touched else 0.06, dt, 90.0)
	arm_w[s] = x[0]
	arm_wv[s] = x[1]
	if (arm_e[s] as Vector3).length() + (arm_w[s] as Vector3).length() < 0.0005:
		return [du, df]
	e = sp + (e0 + q_chest * (arm_e[s] as Vector3) - sp).normalized() * l1
	w = w0 + q_chest * (arm_w[s] as Vector3)
	var nu := (e - sp).normalized()
	var nf := (w - e).normalized()
	if loose < 1.0:
		# a hand that holds on stays: the elbow goes round the line from the shoulder to it
		var dv := w0 - sp
		var dl := clampf(dv.length(), absf(l1 - l2) + 0.02, (l1 + l2) * 0.999)
		var dn := dv.normalized()
		var pole := e - sp
		pole = pole - dn * pole.dot(dn)
		if pole.length() > 0.01:
			var ca := clampf((l1 * l1 + dl * dl - l2 * l2) / (2.0 * l1 * dl), -1.0, 1.0)
			var e2 := sp + dn * (l1 * ca) + pole.normalized() * (l1 * sqrt(maxf(0.0, 1.0 - ca * ca)))
			nu = SkaterSim._turn(nu, (e2 - sp).normalized(), 1.0 - loose)
			nf = SkaterSim._turn(nf, (w0 - e2).normalized(), 1.0 - loose)
	return [nu, nf]


const FORE_MOST := 520.0               # rad/s2: so hard a forearm is thrown round
const UPPER_MOST := 230.0              # ... and an upper arm
const FLIP_U := 0.14                   # rad: ... and an upper arm's (the wrist is 0.54 m from the shoulder)
const FLIP := 0.30                    # rad: a forearm's way bends by no more than that in a picture of a sixtieth (the wrist: the 75 mm of motion_audit)


## A forearm that has to be somewhere else at once (what it was in is left on the other side, the elbow's own point lies between) goes on as it went and turns there as fast as an arm does. A hand that
## holds on to something is where that is.
func _no_flip(k: int, s: int, d: Vector3, q_chest: Quaternion, jump: float, most: float) -> Vector3:
	var n := (q_chest.inverse() * d).normalized()
	var was: Vector3 = fore_was[k]
	if was == Vector3.ZERO or not arms_known or dt > 0.1 or dt <= 0.0:
		fore_was[k] = n
		fore_n[k] = n
		fore_v[k] = Vector3.ZERO
		fore_on[k] = false
		return d
	# (a hand on its way to what it takes has a way of its own)
	var hold: float = clampf(hand_ik[s][1], 0.0, 1.0) if hand_ik[s] != null else 0.0
	if not fore_on[k] and hold < 0.02 and n.angle_to((was + (fore_v[k] as Vector3) * dt).normalized()) > jump * maxf(dt * dt * 3600.0, 0.25):
		fore_on[k] = true
	if not fore_on[k]:
		fore_v[k] = (n - was) / dt
		fore_was[k] = n
		fore_n[k] = n
		return d
	# (the long way round it is gone by the side, not through the elbow)
	var goal := n
	var a := was.angle_to(n)
	if a > 1.7:
		var ax := was.cross(n)
		ax = ax.normalized() if ax.length() > 0.05 else was.cross(Vector3.UP if absf(was.y) < 0.8 else Vector3.RIGHT).normalized()
		goal = was.rotated(ax, 1.7)
	var r := _follow(was, fore_v[k], goal, most, dt)
	var out := (r[0] as Vector3).normalized()
	if hold > 0.3:
		out = SkaterSim._turn(out, n, smoothstep(0.30, 0.90, hold))
	# (there, and going as that goes)
	if out.angle_to(n) < 0.02 and ((out - was) - (n - (fore_n[k] as Vector3))).length() < 0.05:
		fore_on[k] = false
	fore_n[k] = n
	fore_v[k] = (out - was) / dt
	fore_was[k] = out
	return (q_chest * out).normalized()


## A forearm (with its hand) across a leg (0 left thigh, 1 left shin, 2, 3 the right one's): the way from the leg to it where they are nearest, w: how
## far that is, or 0 if that is at an end of either, where it can go round. `across_at`: where along the forearm.
func _across(e: Vector3, w: Vector3, k: int) -> Vector4:
	var kn: Vector3 = g[LLL if k < 2 else RLL].origin
	var a: Vector3 = g[LUL if k < 2 else RUL].origin if k % 2 == 0 else kn
	var b: Vector3 = kn if k % 2 == 0 else g[LF if k < 2 else RF].origin
	var f := e + (w - e) * 1.2
	var r := Geometry3D.get_closest_points_between_segments(e, f, a, b)
	var u: float = (r[0] as Vector3).distance_to(e) / maxf(e.distance_to(f), 1e-6)
	var v: float = (r[1] as Vector3).distance_to(a) / maxf(a.distance_to(b), 1e-6)
	across_at = u * 1.2
	if u < 0.02 or u > 0.98 or (v < 0.02 and k % 2 == 1) or v > 0.98:
		return Vector4.ZERO
	var d: Vector3 = r[0] - r[1]
	return Vector4(d.x, d.y, d.z, d.length())


## Rotation taking the frame (a0, h0) to (a1, h1), both a and h unit and orthogonal.
static func _frame(a0: Vector3, h0: Vector3, a1: Vector3, h1: Vector3) -> Quaternion:
	var b0 := Basis(a0, h0, a0.cross(h0))
	var hh := (h1 - a1 * h1.dot(a1)).normalized()
	var b1 := Basis(a1, hh, a1.cross(hh))
	return (b1 * b0.transposed()).get_rotation_quaternion()


func _put(i: int, origin: Vector3, q: Quaternion) -> void:
	g[i] = Transform3D(Basis(q * corr[i]) * rest_g[i].basis, origin)


func _chain(i: int, q: Quaternion) -> void:
	var p := parent[i]
	var pg := g[p]
	var local := rest_g[p].affine_inverse() * rest_g[i].origin
	g[i] = Transform3D(Basis(q * corr[i]) * rest_g[i].basis, pg * local)


func _write() -> void:
	for i in CORE.size():
		var p := parent[i]
		var bone := idx[i]
		if p < 0:
			var bp := skel.get_bone_parent(bone)
			var l := g[i]
			if bp >= 0:
				l = skel.get_bone_global_rest(bp).affine_inverse() * g[i]
			skel.set_bone_pose_position(bone, l.origin)
			skel.set_bone_pose_rotation(bone, l.basis.get_rotation_quaternion())
		else:
			var l := g[p].affine_inverse() * g[i]
			skel.set_bone_pose_rotation(bone, l.basis.get_rotation_quaternion())
			if i == LUL or i == RUL or i == LLL or i == RLL or i == LF or i == RF or i == SPINE:
				skel.set_bone_pose_position(bone, l.origin)


## Every bone exactly where g[] says, positions too (a body that has come apart from its rest lengths).
func write_all() -> void:
	for i in CORE.size():
		var p := parent[i]
		var bone := idx[i]
		var l: Transform3D
		if p < 0:
			var bp := skel.get_bone_parent(bone)
			l = skel.get_bone_global_rest(bp).affine_inverse() * g[i] if bp >= 0 else g[i]
		else:
			l = g[p].affine_inverse() * g[i]
		skel.set_bone_pose_position(bone, l.origin)
		skel.set_bone_pose_rotation(bone, l.basis.get_rotation_quaternion())


func bone_global(i: int) -> Transform3D:
	return g[i]
