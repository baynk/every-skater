extends RefCounted
## A few steps on foot: off the board and out of it, or after the board and on to it again. A foot that is put down stays where it is put
## down; the rest of him is a man who jogs, as far as he goes fast enough for that, and who stands, as far as he does not (anim/run.json,
## tools/anim/build_run.py). How people step off: research/track man_side_off, man_step_off, man_sketchy_off (first foot down after 0.13 to
## 0.30 s, the second 0.2 to 0.4 s later, upright after 0.8 to 1.0 s).

const UPWARD := Vector3.UP
const WIDE := 0.085              # how far a foot is put out to its side as he walks (people's ankles are 17 cm apart), and as he runs (10)
const NARROW := 0.055
## A foot on its way, from the one stand to the next, as people's go (CMU 16_35 and 09_01 running, 100STYLE and TH Koeln walking; tools/falls/legs.py): how far
## along it is, how high the ball of it is (m), how the heel is up (rad, the toes up below nought); in tenths of the time it is off the ground.
const WALK_E := [0.0, 0.047, 0.141, 0.258, 0.400, 0.553, 0.703, 0.832, 0.926, 0.977, 1.0]
const WALK_Y := [0.0, 0.030, 0.046, 0.042, 0.034, 0.027, 0.022, 0.020, 0.018, 0.010, 0.0]
const WALK_P := [0.80, 0.86, 0.87, 0.76, 0.56, 0.30, 0.03, -0.19, -0.33, -0.34, -0.28]
const RUN_E := [0.0, 0.012, 0.044, 0.101, 0.204, 0.345, 0.506, 0.688, 0.869, 0.976, 1.0]
const RUN_Y := [0.0, 0.032, 0.115, 0.235, 0.310, 0.300, 0.220, 0.115, 0.060, 0.025, 0.0]
const RUN_P := [0.75, 0.90, 1.00, 0.80, 0.60, 0.62, 0.80, 0.50, 0.05, -0.10, -0.06]
const SPEED_UP := 4.4            # m/s2
const FOOT_TURN := 14.0          # rad/s (13.4 degrees in a picture)
const UP_ON := 0.108              # m: the deck over the ground
const SLOW_DOWN := 3.4
const AROUND := 6.5
const KNEES := 0.10               # rad a tick
const KNEE_RATE := 14.0          # radians a second: how fast a knee bends (people running 13.6 at most, stopping 16.4; tools/falls/legs.py)
const ARMS_GO := 0.60            # so much of a runner's arms
const ARM_BONES := [RiderRig.LUA, RiderRig.LLA, RiderRig.LH, RiderRig.RUA, RiderRig.RLA, RiderRig.RH]
const CLEAR := 0.17              # so far from the middle of his board a foot is put down beside it
const TURN := 3.3                # radians a second

var rig: RiderRig
var wq: WorldQuery
var at := Vector3.ZERO           # on the ground, under his hips
var v := Vector3.ZERO            # along the ground
var yaw := 0.0                   # the way he faces (0: +z)
var t := 0.0
var boards: Array[Transform3D] = []     # his board, as it lies there and as it is going to be: he puts his feet down beside it
var hold_s := -1                 # the hand that takes his board and carries it (0 left, 1 right, -1 none), how much, and where it goes to take it (in the world; by how
var hold_w := 0.0                # ... much; the rest of it hangs at his side)
var hold_to := Vector3.ZERO
var hold_at := 0.0
var stoop := 0.0                 # bent over to take something (1: to the ground)
var wild := 0.0                  # arms out to keep his balance (1), going with the steps (0)
var feet: Array[Dictionary] = []
var phase := 0.0                 # of the stride: 0 the left foot comes down, 0.5 the right
var _late := 0.0                 # ... and how far it is from what his feet do
var q: Array[Quaternion] = []    # as he is: every bone turned from the T-pose, in the world; and his hips
var hips := Vector3.ZERO
var q_was: Array[Quaternion] = []
var hips_was := Vector3.ZERO
var stepped: Array = []          # [foot, how hard (m/s), where]: the feet that have come down in this tick, for whoever hears it
var slip := 0.0                  # tests: how far a foot that is down has moved at most in a tick (on the ground)
var short_who := ""
var short := 0.0                 # tests: how far a foot was out of a leg's reach at most
var _q0: Array[Quaternion] = []
var _tw := {}                    # how far each bone of an arm is turned about itself from the one to the other
var _r1: Array[Quaternion] = []  # where every joint is going and where it comes from, as they were in the last tick
var _r0: Array[Quaternion] = []
var _qw: Array[Quaternion] = []  # ... and how he would be, had all of it gone on turning for a moment
var _w0: Array[Vector3] = []     # how fast every bone was turning as he began
var _off := Vector3.ZERO
var _age := 0.0                  # so long ago he was like that
var _fell := 0.0                 # how fast he came down as he began (m/s): his knees take it
var _low := 0.0                  # how much lower his hips are for a foot that is far off
var _poles: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _acc := Vector3.ZERO
var _pace := -1.0                # m/s, as he goes
var _turns := 0.0
var _fade := 0.30
var _normal := UPWARD            # of the ground that was looked at last
var _high := 0.0                 # ... and how much higher for a board he treads on
var _thrown := 0.0               # he comes off his board bent over and low (people: 38 to 56 degrees at most, hips at 0.78 to 0.93 of standing; tools/falls/real_off.py)

static var _clips := {}


static func clips() -> Dictionary:
	if _clips.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://anim/run.json"))
		if d is Dictionary:
			var order := []
			for n in d.bones:
				order.append(RiderRig.CORE.find(n))
			for c in d.clips:
				var qs: Array = []
				var hip := PackedVector3Array()
				for k in c.q.size():
					var f: Array = c.q[k]
					var row: Array[Quaternion] = []
					row.resize(RiderRig.CORE.size())
					for j in order.size():
						row[order[j]] = Quaternion(f[j * 4], f[j * 4 + 1], f[j * 4 + 2], f[j * 4 + 3]).normalized()
					qs.append(row)
					hip.append(Vector3(c.hip[k][0], c.hip[k][1], c.hip[k][2]))
				_clips[c.name] = {"q": qs, "hip": hip, "speed": float(c.speed), "secs": float(c.secs)}
	return _clips


## Begins with the pose he has (`q0`: every bone from the T-pose, in the world; `h0`: the hips; `ankles`, in the world), going at `vel`.
## `on`: what a foot stands on and goes with (the board), or null.
func begin(r: RiderRig, w: WorldQuery, q0: Array[Quaternion], h0: Vector3, ankles: Array, vel: Vector3, on: Array, how_wild: float, turns: Array[Vector3], secs: float, age: float, ankle_v := [Vector3.ZERO, Vector3.ZERO]) -> void:
	rig = r
	wq = w
	clips()
	v = Vector3(vel.x, 0, vel.z)
	_fell = maxf(0.0, -vel.y)
	_w0 = turns.duplicate()
	_fade = secs
	_age = age
	_low = 0.0
	_high = 0.0
	var f := q0[RiderRig.UCHEST] * Vector3.BACK + q0[RiderRig.HIPS] * Vector3.BACK
	yaw = atan2(f.x, f.z)
	wild = how_wild
	_thrown = how_wild
	at = h0
	if wq.ray(h0 + UPWARD * 0.2, h0 - UPWARD * 1.6):
		at = wq.hit_pos
	phase = 0.0
	feet.clear()
	for s in 2:
		var a: Vector3 = ankles[s]
		var d := q0[RiderRig.LF if s == 0 else RiderRig.RF] * Vector3.BACK
		feet.append({"p": a - UPWARD * rig.ankle_h, "y": atan2(d.x, d.z), "pitch": 0.0, "swing": false, "u": 0.0, "T": 0.3, "from": a, "to": a, "y0": 0.0, "y1": 0.0, "since": 9.0,
			"toe": 0.0, "py": lerp_angle(yaw, atan2(d.x, d.z), 0.5), "drop": false, "n": UPWARD, "n0": UPWARD, "n1": UPWARD, "yd": 0.0, "v": Vector3.ZERO, "V": Vector3.ZERO, "yb": atan2(d.x, d.z), "on": on[s], "local": (on[s] as Node3D).global_transform.affine_inverse() * (a - UPWARD * rig.ankle_h) if on[s] != null else Vector3.ZERO, "must": Vector3.INF, "lift": 0.0, "runs": 0.0})
	_q0 = q0.duplicate()
	t = 0.0
	_off = Vector3.ZERO
	for s in 2:
		var ul := RiderRig.LUL if s == 0 else RiderRig.RUL
		var hip := h0 + q0[RiderRig.HIPS] * (rig.rest_g[ul].origin - rig.rest_g[RiderRig.HIPS].origin)
		var knee := hip + q0[ul] * Vector3(0, -float(rig.len_ul[s]), 0)
		var n := ((ankles[s] as Vector3) - hip).normalized()
		_poles[s] = (knee - hip) - n * (knee - hip).dot(n)
	_pose()
	_off = h0 - hips
	# (a foot that is in the air comes down)
	for s in 2:
		if feet[s].on == null and (feet[s].p as Vector3).y - _ground(feet[s].p).y > 0.06:
			var behind := (_home(s) - (feet[s].p as Vector3))
			behind.y = 0.0
			if behind.length() > 0.30 and how_wild <= 0.0:
				# (far behind him, its heel up: it is the one that goes next)
				_lift(s, clampf(behind.length() / 1.05, 0.36, 0.56))
				feet[s].to = _ground(feet[s].p)
				# (it is on its way)
				feet[s].V = (ankle_v[s] as Vector3).limit_length(4.0)
				continue
			_lift(s, 0.16 if s == 0 or not feet[0].swing else 0.24)
			feet[s].to = _ground(feet[s].p)
			feet[s].drop = true
			feet[s].V = vel
	_pose()
	short = 0.0
	q_was = q.duplicate()
	hips_was = hips
	# (the first picture of it is on the way to the end of this tick, not at it: he was a tick ahead in it, all of him 2 to 3 cm)
	hips_was -= vel / 120.0
	for b in q.size():
		q_was[b] = (RiderAnimator._exp(_w0[b].limit_length(12.0) * (-1.0 / 120.0)) * q[b]).normalized()


## Where his foot `s` belongs when he stands here.
func _home(s: int) -> Vector3:
	return at + _left(yaw) * (_wide() if s == 0 else -_wide())


func _wide() -> float:
	return lerpf(WIDE, NARROW, clampf((v.length() - 1.0) / 1.8, 0.0, 1.0))


## The way to his left, when he faces like that.
static func _left(y: float) -> Vector3:
	return Vector3(cos(y), 0, -sin(y))


static func _tab(a: Array, u: float) -> float:
	var x := clampf(u, 0.0, 1.0) * 10.0
	var i := mini(int(x), 9)
	return cubic_interpolate(float(a[i]), float(a[i + 1]), float(a[maxi(i - 1, 0)]), float(a[mini(i + 2, 10)]), x - i)


func _ground(p: Vector3) -> Vector3:
	_normal = UPWARD
	if wq.ray(p + UPWARD * 0.45, p - UPWARD * 0.60) and wq.hit_n.y > 0.6:
		_normal = wq.hit_n
		return wq.hit_pos
	return Vector3(p.x, at.y, p.z)


const TOE := 0.19                # from the ankle to the end of the shoe, and a little

## ... and where a foot is put there: not beside the edge of what he stands on.
func _foothold(p: Vector3, points := INF) -> Vector3:
	# (nor on the other side of what stands there)
	for h: float in [0.22, 0.42]:
		var o := at + UPWARD * h
		var e := Vector3(p.x, o.y, p.z)
		var d := (e - o).normalized()
		if o.distance_to(e) > 0.02 and wq.ray(o, e + d * 0.13):
			e = wq.hit_pos - d * 0.13
			if (e - o).dot(d) < 0.0:
				e = o
			p = Vector3(e.x, p.y, e.z)
	# (nor on his board: beside it)
	for board: Transform3D in boards:
		var l := board.affine_inverse() * p
		if absf(l.x) < CLEAR and absf(l.z) < 0.47 and absf(l.y) < 0.4:
			l.x = CLEAR if (board.affine_inverse() * at).x >= 0.0 else -CLEAR
			p = board * l
	var g := _ground(p)
	var k := 0.35
	while (g.y - at.y > 0.175 or at.y - g.y > 0.36) and k < 1.01:
		g = _ground(Vector3(lerpf(p.x, at.x, k), p.y, lerpf(p.z, at.z, k)))
		k += 0.325
	# (nor, as it points, with the toes in what stands before them)
	if points < INF:
		var toe := Vector3(sin(points), 0, cos(points))
		var t_ := g + UPWARD * 0.05
		if wq.ray(t_, t_ + toe * TOE) and absf(wq.hit_n.y) < 0.5:
			g = _instead(g, g - toe * (TOE - t_.distance_to(wq.hit_pos)))
	# (nor with the toes against a step, or the shin is in its edge as he goes on over the foot)
	if v.length() > 0.3:
		var u_ := Vector3(v.x, 0, v.z).normalized()
		var o_ := g + UPWARD * 0.08
		if wq.ray(o_, o_ + u_ * 0.26) and absf(wq.hit_n.y) < 0.5:
			g = _instead(g, g - u_ * (0.26 - o_.distance_to(wq.hit_pos)))
		elif at.y - g.y > 0.07 and wq.ray(o_, o_ - u_ * 0.16) and absf(wq.hit_n.y) < 0.5:
			# (nor with the heel against the one he has come down from: the shin leans back over it)
			g = _instead(g, g + u_ * (0.16 - o_.distance_to(wq.hit_pos)))
	return g


## A foothold a little further on or back: where the ground is the same and nothing is between it and him (from inside a block the ground under it is seen).
func _instead(g: Vector3, to: Vector3) -> Vector3:
	var g_ := _ground(to)
	if absf(g_.y - g.y) >= 0.03 or wq.ray(at + UPWARD * 0.22, Vector3(g_.x, at.y + 0.22, g_.z)):
		return g
	return g_


## The foot `s` goes to `p` next, there and nowhere else (the board), turned like this.
func put(s: int, p: Vector3, turned: float, secs: float) -> void:
	var f := feet[s]
	# (from where it is, in the air or not: then it goes on as it was going)
	var as_it_was: Vector3 = f.v if f.swing else Vector3.ZERO
	_lift(s, secs)
	f.V = as_it_was.limit_length(5.0)
	f.must = p
	f.n1 = UPWARD
	f.y1 = turned
	f.to = p


func _lift(s: int, secs: float) -> void:
	var f := feet[s]
	f.swing = true
	f.u = 0.0
	f.T = secs
	f.from = f.p
	f.y0 = wrapf(f.y, -PI, PI)
	f.yd = 0.0
	f.n0 = f.n
	f.lift = f.pitch
	f.runs = clampf((v.length() - 1.1) / 1.9, 0.0, 1.0)
	f.V = Vector3.ZERO
	f.drop = false
	f.on = null


## One tick: as fast as `want` as soon as he can, facing `face`.
func step(dt: float, want: Vector3, face: float) -> void:
	_pace = move_toward(_pace if _pace >= 0.0 else v.length(), v.length(), 30.0 * dt)
	t += dt
	stepped = []
	q_was = q.duplicate()
	hips_was = hips
	var dv := Vector3(want.x, 0, want.z) - v
	var most := (SPEED_UP if want.length() > v.length() else SLOW_DOWN) * dt
	# (a step to the side turns him sooner than it speeds him up)
	if want.length() > 0.2 and v.length() > 0.5:
		most = lerpf(most, AROUND * dt, clampf(v.angle_to(want) / 0.8, 0.0, 1.0))
	var was := v
	v += dv.limit_length(most)
	_acc = _acc.lerp((v - was) / dt, 1.0 - exp(-dt / 0.15))
	at += v * dt
	var g := _ground(at)
	# (he rises to a kerb as he comes to it, and goes down with the foot that goes down)
	if v.length() > 0.5:
		g.y = lerpf(g.y, _ground(at + v * 0.13).y, 0.6)
	at.y += clampf(g.y - at.y, -2.4 * dt, 1.3 * dt)
	var turn := wrapf(face - yaw, -PI, PI)
	# (no further round than the feet that stand let him)
	var free := 1.0
	for s in 2:
		if not feet[s].swing and feet[s].on == null:
			free = minf(free, 1.0 - smoothstep(0.50, 0.85, wrapf(yaw - float(feet[s].y), -PI, PI) * signf(turn)))
	_turns = move_toward(_turns, clampf(turn * 9.0, -TURN, TURN) * free, 40.0 * dt)
	yaw = wrapf(yaw + _turns * dt, -PI, PI)
	wild = move_toward(wild, 0.0, dt / 1.1)
	var sp := v.length()
	var u_ := v / sp if sp > 0.05 else Vector3(sin(yaw), 0, cos(yaw))
	var sw := lerpf(0.36, 0.54, clampf((sp - 0.4) / 2.4, 0.0, 1.0))
	var ct := lerpf(0.55, 0.25, clampf((sp - 0.5) / 2.2, 0.0, 1.0))
	var runs := clampf((sp - 1.1) / 1.9, 0.0, 1.0)
	var make_up := clampf(_late, -0.8 * dt, 1.2 * dt)
	_late -= make_up
	phase = fposmod(phase + dt / (sw + ct) + make_up, 1.0)
	for s in 2:
		var f := feet[s]
		f.since += dt
		var p0: Vector3 = f.p
		if f.swing:
			f.u += dt / float(f.T)
			var left := maxf(0.0, (1.0 - float(f.u)) * float(f.T))
			# (and out of the way of the one that goes on to his board until it is nearly down)
			var to_board: bool = feet[1 - s].must != Vector3.INF
			if f.must == Vector3.INF and f.u < (0.92 if to_board else 0.70):
				# (where he will be and face by then; beside the other foot, not across it)
				# (the foot on the far side of a turn is put beside the other first, and not across it)
				var sg := 1.0 if s == 0 else -1.0
				var round := TURN * (left + 0.10) if turn * sg > 0.0 or sp > 1.8 else minf(TURN * (left + 0.10), 0.30)
				var yp := yaw + clampf(turn, -round, round)
				var L := _left(yp)
				var n := at + L * (sg * _wide()) + v * left + (v * (ct * 0.5)).limit_length(0.42)
				var o: Dictionary = feet[1 - s]
				var oo := n - ((o.to if o.swing else o.p) as Vector3)
				var apart := oo.dot(L) * sg
				# (and who turns round as he goes sets them wide: people's ankles do not cross)
				var least := lerpf(0.13, 0.07, runs) + 0.30 * clampf((absf(turn) - 0.26) / 0.5, 0.0, 1.0) + (0.14 if to_board else 0.0)
				if apart < least and absf(oo.dot(Vector3(sin(yp), 0, cos(yp)))) < (1.1 if to_board else 0.6):
					n += L * (sg * minf(least - apart, 0.24))
				f.y1 = yp + sg * 0.09
				var there := _foothold(n, float(f.y1))
				# (nor, late, on to anything higher or lower, or behind anything)
				if to_board and f.u > 0.5 and (absf(there.y - (f.to as Vector3).y) > 0.03 or wq.ray((f.p as Vector3) + UPWARD * 0.10, there + UPWARD * 0.10)):
					there = f.to
				# (where it is going is not somewhere else all at once)
				f.to = there if f.u < 0.12 else (f.to as Vector3).move_toward(there, (3.6 * smoothstep(0.0, 0.07, float(feet[1 - s].u) * float(feet[1 - s].T)) if to_board else 3.2) * dt)
				f.n1 = _normal
			elif f.must != Vector3.INF and f.u > 0.88:
				# (it waits for him to be there)
				var gap := Vector3(f.to.x - at.x, 0, f.to.z - at.z).length()
				if gap > REACHES:
					f.u = 0.88
			var e := smoothstep(0.0, 1.0, clampf(f.u, 0.0, 1.0))
			var goes: bool = f.must == Vector3.INF and not f.drop
			# (the one that comes after the foot he puts on his board is no runner's)
			f.runs = move_toward(float(f.runs), runs if feet[1 - s].must == Vector3.INF else runs * 0.45, (9.0 if f.u < 0.05 else 1.6) * dt)
			var runs_ := float(f.runs)
			# (a short step is a small one)
			var big := clampf(Vector2(f.to.x - f.from.x, f.to.z - f.from.z).length() / lerpf(0.60, 1.5, runs_), 0.30, 1.0)
			if goes:
				e = lerpf(_tab(WALK_E, f.u), _tab(RUN_E, f.u), runs_)
			var p: Vector3 = (f.from as Vector3).lerp(f.to, e)
			if f.V != Vector3.ZERO:
				# (it goes on as it was going)
				var fu := clampf(f.u, 0.0, 1.0)
				p += (f.V as Vector3) * (fu * (1.0 - fu) * (1.0 - fu) * float(f.T))
			var down_ := (f.from as Vector3).y - (f.to as Vector3).y
			if down_ > 0.06 and not f.drop:
				# (over the edge first, then down)
				p.y = (f.from as Vector3).y - down_ * smoothstep(0.62, 1.0, clampf(f.u, 0.0, 1.0))
			elif down_ < -0.06 and not f.drop and f.must == Vector3.INF:
				# (up first, then over it)
				p.y = (f.from as Vector3).y - down_ * smoothstep(0.0, 0.45, clampf(f.u, 0.0, 1.0))
			if goes:
				p.y += lerpf(_tab(WALK_Y, f.u), _tab(RUN_Y, f.u), runs_) * lerpf(0.55, 1.0, big) * (1.0 - 0.65 * smoothstep(0.05, 0.25, down_))
			p.y += (0.10 * sin(PI * clampf(f.u, 0.0, 1.0)) if f.must != Vector3.INF else 0.0) + maxf(0.0, ((f.to as Vector3).y - (f.from as Vector3).y)) * 0.35 * sin(PI * clampf(f.u, 0.0, 1.0))
			f.p = p
			# (the way round it has begun to turn, also when he turns on beyond half a turn)
			var yd := wrapf(float(f.y1) - float(f.y0), -PI, PI)
			if absf(yd - float(f.yd)) > PI:
				yd += TAU * signf(float(f.yd) - yd)
			f.yd = yd
			# (as fast as a foot is turned about its leg, however suddenly he changes his mind: feet of people who go turn by 10 to 13 degrees in a picture, tools/falls/real_off.py)
			# (the one that is put on his board is turned as it is put there: it has to be there when he is on it)
			var most_ := (FOOT_TURN if f.must == Vector3.INF else 22.0) * dt
			f.y = float(f.y) + clampf(float(f.y0) + yd * e - float(f.y), -most_, most_)
			f.n = (f.n0 as Vector3).lerp(f.n1, e).normalized()
			if goes:
				f.pitch = lerpf(float(f.lift), lerpf(_tab(WALK_P, f.u), _tab(RUN_P, f.u), runs_) * big, smoothstep(0.0, 0.45, f.u))
			else:
				f.pitch = lerpf(float(f.lift), -0.20, smoothstep(0.05, 0.75, f.u)) * (1.0 - smoothstep(0.88, 1.0, f.u))
			if f.u >= 1.0:
				f.swing = false
				f.drop = false
				f.p = f.to
				# (on his heel, and down from that)
				f.pitch = minf(0.0, f.pitch) if goes else 0.0
				f.since = 0.0
				stepped.append([s, clampf(0.6 + 0.5 * sp, 0.6, 2.0), f.p])
				_late = wrapf((0.0 if s == 0 else 0.5) - phase, -0.5, 0.5) * 0.6
			f.v = (p - p0) / dt
		elif f.on != null:
			f.p = (f.on as Node3D).global_transform * (f.local as Vector3)
		else:
			# the heel comes up as he goes on over it
			var behind := (at - (f.p as Vector3)).dot(u_)
			f.pitch = move_toward(f.pitch, 0.80 * smoothstep(0.14, 0.46, behind) * clampf(sp / 0.8, 0.0, 1.0), 4.5 * dt)
			if f.must == Vector3.INF:
				f.p = Vector3(f.p.x, move_toward(float(f.p.y), _ground(f.p).y, 0.5 * dt), f.p.z)
			slip = maxf(slip, Vector2(p0.x - f.p.x, p0.z - f.p.z).length())
		# (which way his knee points: between hips and foot, over the foot that stands, and not at once another way)
		var ky := lerp_angle(yaw, float(f.y), 0.85 if f.must != Vector3.INF else (0.6 if f.swing else 0.75))
		f.py = float(f.py) + clampf(wrapf(ky - float(f.py), -PI, PI), -6.0 * dt, 6.0 * dt)
		# (the toes stay flat while the heel comes up, and go with the foot when it is off the ground)
		f.toe = move_toward(float(f.toe), 0.0 if not f.swing or f.u < 0.32 else float(f.pitch), 5.0 * dt)
	# which foot goes next
	var best := -1
	var need := 0.0
	var far := 0.0                # how far the foot that goes next is behind
	for s in 2:
		var f := feet[s]
		if f.swing or f.must != Vector3.INF:
			continue
		var h := _home(s)
		var off: Vector3 = h - (f.p as Vector3)
		off.y = 0.0
		var k := 0.0
		if f.on != null:
			# (a board that stays behind is let go of in time)
			k = 0.6 + maxf(off.dot(u_), 0.0) * 4.0
		elif sp > 0.30:
			k = off.dot(u_) / maxf(0.06, sp * ct * 0.5) - 1.0
			k = maxf(k, (off.length() - 0.42) * 6.0)
			k = maxf(k, absf(wrapf(yaw - float(f.y), -PI, PI)) / 0.60 - 1.0)
		else:
			k = maxf(off.length() / 0.13 - 1.0, absf(wrapf(yaw - float(f.y), -PI, PI)) / 0.45 - 1.0)
		# (who turns where he stands opens with the foot on that side; the other comes after it)
		if sp < 1.0 and absf(turn) > 0.35 and f.on == null:
			var opens := (s == 0) == (turn > 0.0)
			var lags := absf(wrapf(yaw + clampf(turn, -0.8, 0.8) - float(f.y), -PI, PI))
			if opens and lags > 0.45:
				k += 0.8
			elif not opens and absf(wrapf(float(feet[1 - s].y) - float(f.y), -PI, PI)) < 0.30 and lags > 0.45:
				k -= 0.6
		if k > need:
			need = k
			best = s
			far = off.length()
	if best >= 0:
		var o := feet[1 - best]
		if not o.swing and (float(o.since) > 0.05 or t < 0.05) or o.swing and sp > 1.7 and float(o.u) > 0.52 or o.swing and sp > 1.3 and (need > 1.2 and float(o.u) > 0.35 or need > 1.9 or far > 0.50 and float(o.u) > 0.12):
			_lift(best, sw if t > 0.25 or _thrown <= 0.0 else 0.22)
	# (who treads on to his board goes up on to it: his hips stayed where they were over the ground, and both his knees bent by that)
	var on_it := 0.0
	for s in 2:
		if feet[s].must != Vector3.INF:
			on_it += 1.0 if not feet[s].swing else smoothstep(0.20, 0.70, float(feet[s].u))
	_high = move_toward(_high, UP_ON * minf(on_it, 1.0), 1.0 * dt)
	# the hips come down as far as a foot that is down needs them to
	var need_low := 0.0
	for s in 2:
		# (and as one that is about to be does)
		if feet[s].swing and float(feet[s].u) < 0.80:
			continue
		var d := _ankle(s) - (hips + UPWARD * _low + q[RiderRig.HIPS] * (rig.rest_g[RiderRig.LUL if s == 0 else RiderRig.RUL].origin - rig.rest_g[RiderRig.HIPS].origin))
		var most_ := (float(rig.len_ul[s]) + float(rig.len_ll[s])) * 0.980
		var flat := Vector2(d.x, d.z).length()
		if d.length() > most_ and flat < most_:
			need_low = maxf(need_low, -d.y - sqrt(most_ * most_ - flat * flat))
	_low = move_toward(_low, minf(need_low, 0.28 + _high), (2.4 if need_low > _low else 1.15) * dt)
	_pose()


## The arms of `q` from how they are in `was` to how they are in `now` (w: 1 to 0): where an upper arm and a forearm point goes over the shortest way,
## and what they are turned about themselves goes over by itself, the way round it has begun. (Joint by joint an arm that has been turned over
## about its length on the way folds up and opens again.)
static func arms(q: Array[Quaternion], now: Array, was: Array, w: float, kept: Dictionary) -> void:
	for s in 2:
		var ax := Vector3(1.0 - 2.0 * s, 0, 0)
		var sh := RiderRig.LSH if s == 0 else RiderRig.RSH
		for b: int in ([RiderRig.LUA, RiderRig.LLA, RiderRig.LH] if s == 0 else [RiderRig.RUA, RiderRig.RLA, RiderRig.RH]):
			var qa: Quaternion = (q[sh] * ((now[sh] as Quaternion).inverse() * (now[b] as Quaternion))).normalized()
			var qb: Quaternion = (q[sh] * ((was[sh] as Quaternion).inverse() * (was[b] as Quaternion))).normalized()
			var d1 := qa * ax
			var d0 := qb * ax
			var dir := d1.slerp(d0, w).normalized() if d1.dot(d0) > -0.995 else d1
			var q1 := (RiderRig._arc(d1, dir) * qa).normalized()
			var q0 := (RiderRig._arc(d0, dir) * qb).normalized()
			var r := (q0 * q1.inverse()).normalized()
			var tau := 2.0 * atan2(Vector3(r.x, r.y, r.z).dot(dir), r.w)
			tau = wrapf(tau, -PI, PI) if not kept.has(b) else float(kept[b]) + wrapf(tau - float(kept[b]), -PI, PI)
			kept[b] = tau
			q[b] = (Quaternion(dir, tau * w) * q1).normalized()


## Does he stand, both feet down and nothing left to do?
func stands() -> bool:
	return v.length() < 0.12 and not feet[0].swing and not feet[1].swing and feet[0].on == null and feet[1].on == null and minf(feet[0].since, feet[1].since) > 0.12


func _pose() -> void:
	var leg := float(rig.len_ul[0]) + float(rig.len_ll[0])
	var jog: Dictionary = _clips.jog
	var stand: Dictionary = _clips.stand
	var n: int = jog.q.size()
	var x := phase * n
	var i := int(x) % n
	var j := (i + 1) % n
	var u := x - floorf(x)
	# (what he is stopped by stops him, and not how he goes: from a run to standing in one tick his head went round by 60 degrees at a handrail)
	var sp := _pace if _pace >= 0.0 else v.length()
	var k := clampf((sp - 0.15) / 2.2, 0.0, 1.0)
	var Y := Quaternion(UPWARD, yaw)
	q.resize(RiderRig.CORE.size())
	for b in q.size():
		var a: Quaternion = (jog.q[i][b] as Quaternion).slerp(jog.q[j][b], u)
		# (his arms hang, and swing as he goes: a few steps are no race)
		q[b] = (stand.q[0][b] as Quaternion).slerp(a, k * (ARMS_GO if b in ARM_BONES else 1.0))
	# who speeds up leans into it, and who slows down out of it
	var ax := UPWARD.cross(Y.inverse() * _acc)
	var tilt := clampf(ax.length() * 0.050, 0.0, 0.24)
	if tilt > 0.002:
		var L := Quaternion(ax.normalized(), tilt)
		var H := Quaternion(ax.normalized(), tilt * 0.45)
		for b in q.size():
			if b in LEGS:
				continue
			q[b] = ((H if b == RiderRig.HIPS else L) * q[b]).normalized()
	var bent := _thrown * smoothstep(0.0, 0.22, t) * (1.0 - smoothstep(0.32, 1.0, t))
	if bent > 0.002:
		var B1 := Quaternion(Vector3.RIGHT, 0.65 * bent)
		var B0 := Quaternion(Vector3.RIGHT, 0.39 * bent)
		var B2 := Quaternion(Vector3.RIGHT, 0.28 * bent)
		for b in q.size():
			if b in LEGS:
				continue
			q[b] = ((B0 if b == RiderRig.HIPS else (B2 if b == RiderRig.HEAD else B1)) * q[b]).normalized()
	if wild > 0.0:
		for s in 2:
			# (out to the sides and low, one after the other, to keep his balance: not up)
			var sg := 1.0 - 2.0 * s
			var sway := 0.20 * sin(t * 11.0 + PI * s)
			var up_ := Quaternion(Vector3(sg, 0, 0), Vector3(sg * 0.56, -0.74 + sway, 0.24).normalized())
			var lo_ := up_ * Quaternion(Vector3(sg, 0, 0).cross(Vector3.BACK), 0.45)
			var w := wild * 0.7
			for e: Array in [[RiderRig.LUA if s == 0 else RiderRig.RUA, up_], [RiderRig.LLA if s == 0 else RiderRig.RLA, lo_], [RiderRig.LH if s == 0 else RiderRig.RH, lo_]]:
				q[e[0]] = (q[e[0]] as Quaternion).slerp(q[RiderRig.UCHEST] * (e[1] as Quaternion), w).normalized()
	if stoop > 0.002:
		var S1 := Quaternion(Vector3.RIGHT, 1.05 * stoop)
		var S0 := Quaternion(Vector3.RIGHT, 0.55 * stoop)
		var S2 := Quaternion(Vector3.RIGHT, 0.70 * stoop)
		for b in q.size():
			if b in LEGS:
				continue
			q[b] = ((S0 if b == RiderRig.HIPS else (S2 if b == RiderRig.HEAD else S1)) * q[b]).normalized()
	for b in q.size():
		q[b] = (Y * q[b]).normalized()
	# (who stands has his knees nearly straight; the recording of it is of one who has just stopped running: 40 degrees)
	var h0 := (stand.hip[0] as Vector3) * leg
	h0.y = leg + rig.ankle_h - 0.010
	# (and who walks: only who runs goes on bent knees)
	var h: Vector3 = h0.lerp((jog.hip[i] as Vector3).lerp(jog.hip[j], u) * leg, smoothstep(1.2, 2.5, sp))
	hips = at + Y * h
	hips.y -= 0.02 * clampf(_acc.length() / 4.0, 0.0, 1.0) + 0.12 * bent
	hips -= Y * Vector3(0, 0, 0.07) * bent
	hips -= Y * Vector3(0, 0, 0.16) * stoop + UPWARD * 0.16 * stoop
	hips.y += _high
	hips.y -= _low + minf(_fell, 4.0) * t * exp(-t / 0.09)
	# from how he was
	var w0 := 1.0 - smoothstep(0.0, _fade, t)
	if w0 > 0.0 and _q0.size() == q.size():
		var now := q.duplicate()
		# (what turned goes on turning for a moment)
		var was := _q0.duplicate()
		if _w0.size() == q.size():
			for b in q.size():
				was[b] = (RiderAnimator._exp(_w0[b].limit_length(12.0) * 0.07 * (1.0 - exp(-(t + _age) / 0.07))) * _q0[b]).normalized()
		_qw = was
		# (never the other way round from one tick to the next, however far apart they are)
		var fresh := _r1.size() != q.size()
		if fresh:
			_r1.resize(q.size())
			_r0.resize(q.size())
		for b in q.size():
			var p: int = rig.parent[b]
			var r1: Quaternion = now[b]
			var r0: Quaternion = was[b]
			if p >= 0:
				r1 = ((now[p] as Quaternion).inverse() * r1).normalized()
				r0 = ((was[p] as Quaternion).inverse() * r0).normalized()
			if fresh:
				if r1.dot(r0) < 0.0:
					r0 = -r0
			else:
				if r1.dot(_r1[b]) < 0.0:
					r1 = -r1
				if r0.dot(_r0[b]) < 0.0:
					r0 = -r0
			_r1[b] = r1
			_r0[b] = r0
			var r := r1.slerpni(r0, w0).normalized()
			q[b] = r if p < 0 else ((q[p] as Quaternion) * r).normalized()
		arms(q, now, was, w0, _tw)
		# (who comes up out of a crouch goes on coming up: from a standstill of a tenth of a second he went off on two bent knees)
		var up_ := exp(-t / 0.18) * (1.0 - smoothstep(_fade * 0.45, _fade, t)) if _off.y < 0.0 else 1.0 - smoothstep(0.0, _fade * 0.65, t)
		hips += Vector3(_off.x, 0, _off.z) * w0 + UPWARD * _off.y * up_
	# legs: the feet are where they are
	for s in 2:
		_leg(s, w0)
	if hold_s >= 0 and hold_w > 0.001:
		_hand(hold_s)


## Where a joint is.
func joint(b: int) -> Vector3:
	var p := hips
	var up_: Array[int] = []
	var i := b
	while i != RiderRig.HIPS and i >= 0:
		up_.append(i)
		i = rig.parent[i]
	i = RiderRig.HIPS
	for k in range(up_.size() - 1, -1, -1):
		p += q[i] * (rig.rest_g[up_[k]].origin - rig.rest_g[i].origin)
		i = up_[k]
	return p


## Where the hand is that carries his board: at his side, a little off his thigh, not swinging.
func at_side(s: int) -> Vector3:
	var sg := 1.0 - 2.0 * s
	var Y := Quaternion(UPWARD, yaw)
	var sh := joint(RiderRig.LUA if s == 0 else RiderRig.RUA)
	return sh + Y * Vector3(sg * 0.12, 0, 0.05) - UPWARD * ((float(rig.len_ua[s]) + float(rig.len_la[s])) * 0.955)


## The arm that takes it or carries it: shoulder to hand, the elbow out behind.
func _hand(s: int) -> void:
	var sg := 1.0 - 2.0 * s
	var ua := RiderRig.LUA if s == 0 else RiderRig.RUA
	var la := RiderRig.LLA if s == 0 else RiderRig.RLA
	var ha := RiderRig.LH if s == 0 else RiderRig.RH
	var l1 := float(rig.len_ua[s])
	var l2 := float(rig.len_la[s])
	var S := joint(ua)
	var T := at_side(s).lerp(hold_to, hold_at)
	var d := T - S
	var D := clampf(d.length(), absf(l1 - l2) + 0.04, (l1 + l2) * 0.998)
	var n := d.normalized()
	var pole := Quaternion(UPWARD, yaw) * Vector3(sg * 0.45, 0.0, -1.0)
	pole -= n * pole.dot(n)
	pole = pole.normalized()
	var ca := clampf((l1 * l1 + D * D - l2 * l2) / (2.0 * l1 * D), -1.0, 1.0)
	var E := S + n * (l1 * ca) + pole * (l1 * sqrt(1.0 - ca * ca))
	var end := S + n * D
	# (the elbow turns about this; in the T-pose that is straight up or down)
	var h := pole.cross(n).normalized()
	var qu := _arm_bone(E - S, h, sg)
	var ql := _arm_bone(end - E, h, sg)
	var w := hold_w
	for e: Array in [[ua, qu], [la, ql], [ha, ql]]:
		q[e[0]] = (q[e[0]] as Quaternion).slerp(e[1], w).normalized()


static func _arm_bone(d: Vector3, hinge: Vector3, sg: float) -> Quaternion:
	var x := d.normalized() * sg
	var y := hinge * -sg
	y = (y - x * y.dot(x)).normalized()
	return Basis(x, y, x.cross(y)).orthonormalized().get_rotation_quaternion()


const LEGS := [RiderRig.LUL, RiderRig.LLL, RiderRig.LF, RiderRig.LT, RiderRig.RUL, RiderRig.RLL, RiderRig.RF, RiderRig.RT]
const HEEL := 0.065
const REACHES := 0.44            # so far before his hips a foot is put on the board


## Where the ankle is: the heel comes up about the ball of the foot.
func _ankle(s: int) -> Vector3:
	var f := feet[s]
	# (on ground that leans it leans with it)
	var Qn := RiderRig._arc(UPWARD, f.n)
	var fw := Qn * Vector3(sin(f.y), 0, cos(f.y))
	var base: Vector3 = f.p
	var pit := float(f.pitch)
	var Q := Qn * Quaternion(UPWARD, f.y) * Quaternion(Vector3.RIGHT, pit)
	if pit <= 0.0:
		# (toes up: on the heel)
		return base - fw * HEEL + Q * Vector3(0, rig.ankle_h, HEEL)
	# (heel up: about where the toes begin, which stay where they are)
	var toes: Vector3 = rig.rest_g[RiderRig.LT if s == 0 else RiderRig.RT].origin - rig.rest_g[RiderRig.LF if s == 0 else RiderRig.RF].origin
	return base + Qn * Quaternion(UPWARD, f.y) * (Vector3(0, rig.ankle_h, 0) + toes) - Q * toes


func _leg(s: int, w0: float) -> void:
	var ul := RiderRig.LUL if s == 0 else RiderRig.RUL
	var ll := RiderRig.LLL if s == 0 else RiderRig.RLL
	var ft := RiderRig.LF if s == 0 else RiderRig.RF
	var to := RiderRig.LT if s == 0 else RiderRig.RT
	var l1 := float(rig.len_ul[s])
	var l2 := float(rig.len_ll[s])
	var f := feet[s]
	var H := hips + q[RiderRig.HIPS] * (rig.rest_g[ul].origin - rig.rest_g[RiderRig.HIPS].origin)
	var A := _ankle(s)
	var Qn := RiderRig._arc(UPWARD, f.n)
	var Fq := Qn * Quaternion(UPWARD, f.y) * Quaternion(Vector3.RIGHT, f.pitch)
	var T := Qn * Quaternion(UPWARD, f.y) * Quaternion(Vector3.RIGHT, f.toe if float(f.pitch) > 0.0 or f.swing else float(f.pitch))
	if w0 > 0.0 and _q0.size() == q.size():
		# (however far it has turned since)
		var Yf := Quaternion(UPWARD, f.y)
		var Yb := Quaternion(UPWARD, f.yb).inverse()
		Fq = Yf * (Yf.inverse() * Fq).slerp(Yb * _qw[ft], w0)
		T = Yf * (Yf.inverse() * T).slerp(Yb * _qw[to], w0)
		# (and its toes are not in what it stands on meanwhile)
		if f.on == null:
			var toes: Vector3 = rig.rest_g[to].origin - rig.rest_g[ft].origin
			var put_: bool = f.must != Vector3.INF
			var low: float = float(rig.ankle_h) + toes.y - (A - (_ground(f.p) if not put_ else f.p) + Fq * toes).dot(f.n)
			A += (f.n as Vector3) * clampf(low, 0.0, 0.12) * (1.0 if not put_ or not f.swing else smoothstep(0.4, 0.8, f.u))
	var d := A - H
	var D := reach(d.length(), l1, l2, 0.970, 0.025)
	# (nor does a knee open or close faster than people's do, whatever the foot does: what it is late by it makes up for as it stands)
	var bent := PI - acos(clampf((l1 * l1 + l2 * l2 - D * D) / (2.0 * l1 * l2), -1.0, 1.0))
	if f.has("bent") and w0 <= 0.0:
		var can := KNEE_RATE / 120.0 * (1.0 if f.swing else 1.0 + float(f.since) / 0.02)
		var b_ := clampf(bent, float(f.bent) - can, float(f.bent) + can)
		if b_ != bent:
			D = sqrt(l1 * l1 + l2 * l2 + 2.0 * l1 * l2 * cos(b_))
			bent = b_
	f.bent = bent
	if not f.swing:
		if d.length() - D > short:
			short = d.length() - D
			short_who = "%s t %.2f%s since %.2f v %.2f d %s low %.2f" % ["L" if s == 0 else "R", t, " must" if f.must != Vector3.INF else "", f.since, v.length(), d.snapped(Vector3.ONE * 0.01), _low]
	var n := d.normalized()
	var fy := float(f.py)
	var pole := Vector3(sin(fy), 0.12, cos(fy))
	pole -= n * pole.dot(n)
	pole = pole.normalized() if pole.length() > 0.01 else (q[RiderRig.HIPS] * Vector3.BACK)
	if w0 > 0.0 and _poles[s].length() > 0.005:
		# from how the knee pointed, round the leg
		var old := _poles[s] - n * _poles[s].dot(n)
		if old.length() > 0.003:
			# (always the same way round)
			var pa := pole.signed_angle_to(old.normalized(), n)
			if f.has("pa"):
				pa = float(f.pa) + wrapf(pa - float(f.pa), -PI, PI)
			f.pa = pa
			pole = pole.rotated(n, pa * w0)
	# (a knee does not swing round faster than that, whatever the leg does)
	if f.has("pw"):
		var was: Vector3 = (f.pw as Vector3) - n * (f.pw as Vector3).dot(n)
		if was.length() > 0.08:
			was = was.normalized()
			var turn_ := was.signed_angle_to(pole, n)
			if absf(turn_) > KNEES:
				pole = was.rotated(n, KNEES * signf(turn_))
	f.pw = pole
	var ca := clampf((l1 * l1 + D * D - l2 * l2) / (2.0 * l1 * D), -1.0, 1.0)
	var K := H + n * (l1 * ca) + pole * (l1 * sqrt(1.0 - ca * ca))
	var end := H + n * D
	var ax := pole.cross(n)
	q[ul] = _bone(K - H, ax)
	q[ll] = _bone(end - K, ax)
	q[ft] = Fq.normalized()
	q[to] = T.normalized()


## How far apart the ends of a leg are that ought to be `d`: as it gets straight it goes there ever more slowly (a knee that is straight one moment bends all
## at once in the next).
static func reach(d: float, l1: float, l2: float, from: float, over: float) -> float:
	var L := l1 + l2
	if d > L * from:
		d = L * (from + over * (1.0 - exp(-(d - L * from) / (L * over))))
	return maxf(d, absf(l1 - l2) + 0.05)


## A bone of the leg that points along `d`, its knee turning about `axis`, turned from the T-pose (where it hangs down and the axis is x).
static func _bone(d: Vector3, axis: Vector3) -> Quaternion:
	var y := -d.normalized()
	var x := axis - y * axis.dot(y)
	x = x.normalized() if x.length() > 0.001 else Vector3.RIGHT
	return Basis(x, y, x.cross(y)).orthonormalized().get_rotation_quaternion()


## As it is to be drawn, between the last tick and this.
func drawn(frac: float) -> Array:
	var out: Array[Quaternion] = []
	out.resize(q.size())
	for b in q.size():
		out[b] = q_was[b].slerp(q[b], frac).normalized()
	return [out, hips_was.lerp(hips, frac)]
