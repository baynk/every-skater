extends RefCounted
## How he stands and moves between tricks, from the drawn skeleton, in what a critic counts by eye: upright with both hands
## hanging, one pose held, an arm straight ahead, hands over the head, knees. tools/anim/stance_people.py measures tracked
## skaters (research/track) with the same definitions; the limits of tests/cases/t24_stance.gd come from there.
## Frames are taken 60 times a second with take(); everything else works on lists of them.

const FPS := 60.0
const UPRIGHT := 12.0                   # trunk (middle of the hips to the neck) this near to upright (deg)
const STRAIGHT := 160.0                 # both knees straighter than this, taken together
const HIP_CM := 0.05                    # a hand lower than this over the hips is down ...
const TRUNK_R := 0.15                   # ... and hangs when it is within NEAR of the trunk, a capsule of this radius
const NEAR := 0.25
# what the eye calls "upright with hanging arms". Set on the critic's own counts in ten films of ten seconds (rounds/01/pairs/
# verdict.md: 1.2 1.3 5.8 1.8 3.6 4.7 6.7 1.5 2.7 1.0 s), on the same runs measured here: 0.9 1.1 5.8 1.6 3.7 4.8 6.8 1.8 2.1 0.8 s.
# So it is not straight knees that he sees: it is hips over seven tenths of standing and both hands under the waist.
const EYE_TRUNK := 40.0
const EYE_KNEES := 90.0
const EYE_HIP := 0.70
const EYE_HAND := 0.15
const EYE_NEAR := 0.45
const HOLD_DEG := 4.0                   # nothing in him moves by more than this ...
const HOLD_T := 0.7                     # ... for this long: one pose held
const AHEAD := 25.0                     # an upper arm this near to straight ahead
const AHEAD_T := 0.4
# "an arm hooked over the head": a wrist no lower than the mouth (this far under the top of the head) and this near to it (level).
# Set on films in which the critic saw it (crooked grind, 5-0): the wrist beside or in front of the head, the elbow up.
const HOOK_Y := 0.22
const HOOK_R := 0.36
# both arms held out before the chest, as someone who walks in his sleep: hands that far to the front of the shoulders (1: straight), and
# no lower than this under them (deg). People on an edge or on two wheels: 0 to 17 % of a ride, for 0.20 s at the longest; sliding on
# one, where the chest faces where they go: up to 46 %, for 0.38 s
const OUT := 0.7
const OUT_UP := -35.0
# one arm stretched out to where he goes: the hand that far along the way from the shoulder (1: straight), no lower than this under it
# (deg), the elbow straighter than this. People: rolling, pushing, turning 0 to 0.5 %, for 0.13 s at the longest; on an edge 6 % (0.10 s),
# over the nose 29 % (0.36 s), sliding on one 20 % (0.46 s); manual 22 %, nose manual 52 % (0.50 s)
const REACH := 0.7
const REACH_UP := -25.0
const REACH_ELB := 140.0
# How much of him works while he stands about: how far the hands, the trunk, the shoulders, the hips and the knees go within WORK_T, over
# what people's go on average while they stand about (tools/anim/stance_people.py --works; the hand that goes further, the other one, m;
# trunk, shoulders, deg; hips over the feet, m; knees, deg). Less than half of it is a post: people are that still for 0.0 to 0.4 % of
# rolling, pushing and getting ready and for 4.9 % of carving, 0.36 s at the longest (but for one man in one shot, who rolls along at his ease)
const WORK_T := 0.7
const WORK_MEAN := [0.231, 0.155, 12.96, 21.9, 0.224, 12.3]
const WORK_LEAST := 0.50
const SMOOTH := 0.06                    # what is differentiated is smoothed over this first (s), people too: tracking shakes

const PTS := ["hip_l", "hip_r", "knee_l", "knee_r", "ank_l", "ank_r", "sho_l", "sho_r", "elb_l", "elb_r", "wri_l", "wri_r", "neck", "head"]
const BONES := [RiderRig.LUL, RiderRig.RUL, RiderRig.LLL, RiderRig.RLL, RiderRig.LF, RiderRig.RF, RiderRig.LUA, RiderRig.RUA, RiderRig.LLA, RiderRig.RLA, RiderRig.LH, RiderRig.RH, RiderRig.NECK, RiderRig.HEAD]
const HEAD_TOP := 0.20                  # the top of the head over its joint (m)


## What he is doing: roll, push, carve, brake, land, manual, nose, slide, stumble, load, grind:KIND, or other.
static func kind_of(sim: SkaterSim) -> String:
	if sim.state == SkaterSim.S.GRIND:
		return "grind:" + sim.grind_type
	if sim.state != SkaterSim.S.RIDE:
		return "other"
	if sim.stumble_t > 0.0:
		return "stumble"
	if sim.manual != 0:
		return "manual" if sim.manual > 0 else "nose"
	if sim.slide_dir != 0:
		return "slide"
	if sim.loading or sim.pop_wait >= 0.0:
		return "load"
	if sim.since_land < 0.60:
		return "land"
	if sim.push_t >= 0.0:
		return "push"
	if sim.braking > 0.25:
		return "brake"
	if absf(sim.lat_acc) > 4.0:
		return "carve"
	return "roll"


## One drawn frame.
static func take(an: RiderAnimator, sim: SkaterSim, t: float) -> Dictionary:
	var P := {}
	for i in PTS.size():
		P[PTS[i]] = (an.rig.g[BONES[i]] as Transform3D).origin
	var up := (an.global_transform.basis.inverse() * Vector3.UP).normalized()
	var v := an.global_transform.basis.inverse() * sim.vel
	var ahead := (v - up * v.dot(up))
	ahead = ahead.normalized() if ahead.length() > 0.6 else Vector3(0, 0, -1)
	var bx := an.board.transform
	var deck: Vector3 = bx * Vector3(0, RiderAnimator.DECK, 0)
	var rig: RiderRig = an.rig
	var stand: float = float(rig.len_ul[0]) + float(rig.len_ll[0]) + rig.ankle_h
	P["head_top"] = (rig.g[RiderRig.HEAD] as Transform3D).origin + (rig.g[RiderRig.HEAD] as Transform3D).basis.y.normalized() * HEAD_TOP
	var f := measure(P, up, ahead)
	f.t = t
	f.kind = kind_of(sim)
	f.speed = sim.vel.length()
	f.hip = ((P.hip_l + P.hip_r) * 0.5 - deck).y / stand
	f.feet = absf(((P.ank_l as Vector3) - P.ank_r).dot(Vector3(0, 0, 1)))
	f.lat = sim.lat_acc
	f.steer = sim.steer
	f.bal = sim.bal
	f.since_land = sim.since_land
	f.pos = sim.pos
	f.up_y = sim.up.y
	f.push = sim.push_t >= 0.0
	return f


## The measures of one set of joints. `up`: which way is up; `ahead`: which way he goes (level).
static func measure(P: Dictionary, up: Vector3, ahead: Vector3) -> Dictionary:
	var pel: Vector3 = (P.hip_l + P.hip_r) * 0.5
	var tr: Vector3 = (P.neck - pel).normalized()
	var f := {}
	f.trunk = rad_to_deg(tr.angle_to(up))
	f.knee_l = _ang(P.hip_l, P.knee_l, P.ank_l)
	f.knee_r = _ang(P.hip_r, P.knee_r, P.ank_r)
	f.elb_l = _ang(P.sho_l, P.elb_l, P.wri_l)
	f.elb_r = _ang(P.sho_r, P.elb_r, P.wri_r)
	f.hand_l = (P.wri_l - pel).dot(up)
	f.hand_r = (P.wri_r - pel).dot(up)
	f.off_l = _seg(P.wri_l, pel, P.neck) - TRUNK_R
	f.off_r = _seg(P.wri_r, pel, P.neck) - TRUNK_R
	f.over_l = (P.wri_l - P.head_top).dot(up)
	f.over_r = (P.wri_r - P.head_top).dot(up)
	f.hook_l = hooked(P.wri_l, P.head_top, up)
	f.hook_r = hooked(P.wri_r, P.head_top, up)
	f.ahead_l = rad_to_deg((P.elb_l - P.sho_l).angle_to(ahead))
	f.ahead_r = rad_to_deg((P.elb_r - P.sho_r).angle_to(ahead))
	var front: Vector3 = (P.sho_l - P.sho_r).cross(up).normalized()
	for sd: String in ["l", "r"]:
		var arm: Vector3 = (P["wri_" + sd] - P["sho_" + sd]).normalized()
		f["out_" + sd] = arm.dot(front)
		f["rise_" + sd] = rad_to_deg(asin(clampf(arm.dot(up), -1.0, 1.0)))
		f["fore_" + sd] = arm.dot(ahead)
		f["lift_" + sd] = rad_to_deg(asin(clampf((P["elb_" + sd] - P["sho_" + sd]).normalized().dot(up), -1.0, 1.0)))
	# which way the bones point, in him: thighs and shins as the hips see them, arms as the chest does, and the chest as the hips do
	var hb := _frame(tr, P.hip_r - P.hip_l)
	var cb := _frame(tr, P.sho_r - P.sho_l)
	f.dirs = [hb.inverse() * (P.knee_l - P.hip_l).normalized(), hb.inverse() * (P.ank_l - P.knee_l).normalized(),
		hb.inverse() * (P.knee_r - P.hip_r).normalized(), hb.inverse() * (P.ank_r - P.knee_r).normalized(),
		hb.inverse() * cb.x,
		cb.inverse() * (P.elb_l - P.sho_l).normalized(), cb.inverse() * (P.wri_l - P.elb_l).normalized(),
		cb.inverse() * (P.elb_r - P.sho_r).normalized(), cb.inverse() * (P.wri_r - P.elb_r).normalized()]
	f.tr = tr
	f.cx = cb.x
	f.joints = P
	return f


static func _frame(y: Vector3, x: Vector3) -> Basis:
	var xx := (x - y * x.dot(y)).normalized()
	return Basis(xx, y, xx.cross(y))


static func _ang(a: Vector3, b: Vector3, c: Vector3) -> float:
	return rad_to_deg((a - b).angle_to(c - b))


## From p to the stretch a..b.
static func _seg(p: Vector3, a: Vector3, b: Vector3) -> float:
	var d := b - a
	var u := clampf((p - a).dot(d) / maxf(d.length_squared(), 1e-9), 0.0, 1.0)
	return p.distance_to(a + d * u)


static func hooked(w: Vector3, top: Vector3, up: Vector3) -> bool:
	var d := w - top
	var y := d.dot(up)
	return y > 0.0 or y > -HOOK_Y and (d - up * y).length() < HOOK_R


static func hangs(f: Dictionary, near := NEAR, high := HIP_CM) -> bool:
	return f.hand_l < high and f.hand_r < high and f.off_l < near and f.off_r < near


static func sleepwalks(f: Dictionary) -> bool:
	return minf(f.out_l, f.out_r) > OUT and minf(f.rise_l, f.rise_r) > OUT_UP


static func reaches(f: Dictionary) -> bool:
	return f.fore_l > REACH and f.rise_l > REACH_UP and f.elb_l > REACH_ELB or f.fore_r > REACH and f.rise_r > REACH_UP and f.elb_r > REACH_ELB


## Upright, knees nearly straight, both hands hanging.
static func stands(f: Dictionary) -> bool:
	return f.trunk < UPRIGHT and minf(f.knee_l, f.knee_r) > STRAIGHT and hangs(f)


## ... as the eye counts it.
static func stands_about(f: Dictionary) -> bool:
	return f.trunk < EYE_TRUNK and (f.knee_l + f.knee_r) * 0.5 > EYE_KNEES and f.hip > EYE_HIP and hangs(f, EYE_NEAR, EYE_HAND)


## The spells (first, last) for which `yes` holds without a break; a break of up to `gap` frames does not count.
static func spells(list: Array, yes: Callable, gap := 2) -> Array:
	var out: Array = []
	var a := -1
	var last := -1
	for i in list.size():
		if yes.call(list[i]):
			if a < 0 or i - last > gap + 1:
				if a >= 0:
					out.append([a, last])
				a = i
			last = i
	if a >= 0:
		out.append([a, last])
	return out


static func longest(sp: Array) -> float:
	var m := 0.0
	for s: Array in sp:
		m = maxf(m, (s[1] - s[0] + 1) / FPS)
	return m


static func share(list: Array, yes: Callable) -> float:
	var n := 0
	for f in list:
		if yes.call(f):
			n += 1
	return n / float(maxi(list.size(), 1))


## Bones that stay within `deg` of where they were, over the longest stretches: [share of time inside stretches longer than
## `secs`, the longest stretch]. The list has to be frames one after the other.
static func held(list: Array, deg := HOLD_DEG, secs := HOLD_T) -> Array:
	var n := list.size()
	var most := 0.0
	var inside := PackedByteArray()
	inside.resize(n)
	var c := cos(deg_to_rad(deg))
	var need := int(round(secs * FPS))
	for i in n:
		var j := i
		while j + 1 < n and _same(list[i].dirs, list[j + 1].dirs, c):
			j += 1
		most = maxf(most, (j - i + 1) / FPS)
		if j - i >= need:
			for k in range(i, j + 1):
				inside[k] = 1
	var got := 0
	for q in inside:
		got += q
	return [got / float(maxi(n, 1)), most]


static func _same(a: Array, b: Array, c: float) -> bool:
	for i in a.size():
		if (a[i] as Vector3).dot(b[i]) < c:
			return false
	return true


## How fast the trunk (in space), and the arms (in the chest; the mean of four bones), turn: RMS, degrees a second.
static func alive(list: Array) -> Dictionary:
	var n := list.size()
	if n < 8:
		return {"trunk": 0.0, "arms": 0.0, "knees": 0.0}
	var D: Array = []
	for k in 6:
		var col: Array = []
		for f in list:
			col.append(f.tr if k == 0 else (f.cx if k == 1 else f.dirs[3 + k]))
		D.append(_smooth(col))
	var kn: Array = []
	for f in list:
		kn.append(Vector3((f.knee_l + f.knee_r) * 0.5, 0, 0))
	kn = _smooth(kn)
	var tr := 0.0
	var ar := 0.0
	var ks := 0.0
	var m := 0
	var cut := {}                       # his frame of reference turned round under him (rolling back down a bank): nothing moved
	var r := int(ceil(SMOOTH * 2.5 * FPS))
	for i in range(1, n):
		if (list[i].cx as Vector3).angle_to(list[i - 1].cx) > 0.9:
			for k in range(i - r, i + r + 1):
				cut[k] = true
	for i in range(1, n):
		if cut.has(i):
			continue
		var a := maxf((D[0][i] as Vector3).normalized().angle_to((D[0][i - 1] as Vector3).normalized()), (D[1][i] as Vector3).normalized().angle_to((D[1][i - 1] as Vector3).normalized()))
		tr += a * a
		for k in [2, 3, 4, 5]:
			var b := (D[k][i] as Vector3).normalized().angle_to((D[k][i - 1] as Vector3).normalized())
			ar += b * b / 4.0
		ks += pow(kn[i].x - kn[i - 1].x, 2.0)
		m += 1
	m = maxi(m, 1)
	return {"trunk": rad_to_deg(sqrt(tr / m)) * FPS, "arms": rad_to_deg(sqrt(ar / m)) * FPS, "knees": sqrt(ks / m) * FPS}


## How far he moves within `secs`, whichever way and back: [the hand that goes further, the other (m, against the hips), trunk, shoulders
## (deg), hips over the feet (m)], the mean over all such stretches of the list. A pose that is held shows here, however it trembles.
static func travel(list: Array, secs: float) -> Array:
	var n := int(round(secs * FPS))
	var sum := [0.0, 0.0, 0.0, 0.0, 0.0]
	if list.size() < n + 1:
		return sum
	var col: Array = [[], [], [], [], []]
	for f in list:
		var J: Dictionary = f.joints
		var pel: Vector3 = (J.hip_l + J.hip_r) * 0.5
		col[0].append(J.wri_l - pel)
		col[1].append(J.wri_r - pel)
		col[2].append(f.tr)
		col[3].append((J.sho_r - J.sho_l).normalized())
		col[4].append(pel - (J.ank_l + J.ank_r) * 0.5)
	for k in 5:
		col[k] = _smooth(col[k])
	var m := 0
	for i in range(0, list.size() - n, 3):
		var d := [0.0, 0.0, 0.0, 0.0, 0.0]
		for k in 5:
			var v: Array = col[k]
			for a in range(i, i + n + 1, 2):
				for b in range(a + 2, i + n + 1, 2):
					d[k] = maxf(d[k], (v[a] as Vector3).normalized().angle_to((v[b] as Vector3).normalized()) if k == 2 or k == 3 else (v[a] as Vector3).distance_to(v[b]))
		sum[0] += maxf(d[0], d[1])
		sum[1] += minf(d[0], d[1])
		sum[2] += rad_to_deg(d[2])
		sum[3] += rad_to_deg(d[3])
		sum[4] += d[4]
		m += 1
	for k in 5:
		sum[k] /= m
	return sum


## For every frame how much of him works in the WORK_T about it (1: as much as people's does; 9: not known, the list is too short or his
## frame of reference turned round in it). The frames have to follow one another.
static func works(list: Array) -> PackedFloat32Array:
	var n := int(round(WORK_T * FPS))
	var out := PackedFloat32Array()
	out.resize(list.size())
	out.fill(9.0)
	if list.size() < n + 1:
		return out
	var col: Array = [[], [], [], [], [], []]
	var cut := PackedInt32Array()
	cut.resize(list.size() + 1)
	for i in list.size():
		var f: Dictionary = list[i]
		var J: Dictionary = f.joints
		var pel: Vector3 = (J.hip_l + J.hip_r) * 0.5
		col[0].append(J.wri_l - pel)
		col[1].append(J.wri_r - pel)
		col[2].append(f.tr)
		col[3].append((J.sho_r - J.sho_l).normalized())
		col[4].append(pel - (J.ank_l + J.ank_r) * 0.5)
		col[5].append(Vector3((f.knee_l + f.knee_r) * 0.5, 0, 0))
		var turned: bool = i > 0 and (f.cx as Vector3).angle_to(list[i - 1].cx) > 0.9
		cut[i + 1] = cut[i] + (1 if turned else 0)
	for k in 6:
		col[k] = _smooth(col[k])
	# (every third stretch; each frame has the nearest whole one about it)
	var win := PackedFloat32Array()
	for i in range(0, list.size() - n, 3):
		var d := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
		for k in 6:
			var v: Array = col[k]
			for a in range(i, i + n + 1, 3):
				for b in range(a + 3, i + n + 1, 3):
					d[k] = maxf(d[k], (v[a] as Vector3).normalized().angle_to((v[b] as Vector3).normalized()) if k == 2 or k == 3 else (v[a] as Vector3).distance_to(v[b]))
		var got := [maxf(d[0], d[1]), minf(d[0], d[1]), rad_to_deg(d[2]), rad_to_deg(d[3]), d[4], d[5]]
		var w := 0.0
		for k in 6:
			w += got[k] / float(WORK_MEAN[k]) / 6.0
		win.append(w if cut[i + n + 1] == cut[i + 1] else 9.0)
	for i in list.size():
		out[i] = win[clampi(int(round((i - n / 2) / 3.0)), 0, win.size() - 1)]
	return out


static func _smooth(v: Array) -> Array:
	var r := int(ceil(SMOOTH * 2.5 * FPS))
	var out: Array = []
	for i in v.size():
		var s := Vector3.ZERO
		var w := 0.0
		for k in range(-r, r + 1):
			var j := i + k
			if j < 0 or j >= v.size():
				continue
			var q := exp(-0.5 * pow(k / FPS / SMOOTH, 2.0))
			s += (v[j] as Vector3) * q
			w += q
		out.append(s / w)
	return out


## Stretches of frames one after the other for which `yes` holds, each at least `least` long (s).
static func stretches(list: Array, yes: Callable, least := 0.3) -> Array:
	var out: Array = []
	for s: Array in spells(list, yes, 0):
		if (s[1] - s[0] + 1) / FPS >= least:
			out.append(list.slice(s[0], s[1] + 1))
	return out


## From touching down to standing as he will stand: [to the lowest, and from there until his hips have come 85 % of the way to
## where they are a second and a half later]. Frames from the landing on. Nothing if something else happens meanwhile.
static func landing(list: Array, i: int) -> Array:
	var a := i
	var b := mini(i + int(1.8 * FPS), list.size())
	for k in range(a, b):
		if not (list[k].kind in ["land", "roll", "push", "carve", "brake"]):
			return []
	if b - a < int(1.7 * FPS):
		return []
	var low := a
	for k in range(a, mini(a + int(0.7 * FPS), b)):
		if list[k].hip < list[low].hip:
			low = k
	var end: float = 0.0
	for k in range(b - 12, b):
		end += list[k].hip / 12.0
	for k in range(low, b):
		if list[k].hip >= list[low].hip + 0.85 * (end - list[low].hip):
			return [(low - a) / FPS, (k - low) / FPS, list[low].hip, end]
	return []
