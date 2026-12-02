class_name Film
extends RefCounted
## What was drawn, picture by picture: the body, the board, the face, where the camera was, and of the simulation what the place
## and the sound listen to. Shown again it is the same, falls and all, at any speed and in any order: nothing is worked out a
## second time, so nothing can come out differently. The simulation itself is not touched.

const RATE := 75.0               # pictures kept a second, at most
const MOST := 60.0 * 5.0         # seconds kept in a run, at most

# where things are in a picture
enum { T, CUT, DOWN, BUSY, ROOT = 4, BOARD = 11, SPIN = 18, LEAN, CAM = 20, FOV = 27, POS = 28, VEL = 31, UP = 34, FWD = 37, SNAP = 40,
	STATE = 43, GROUND, MANUAL, SLIDE, SLIDE_YAW, LAT, PUSH, GRIND_V, BAL, SURF, SWITCHED, FACES = 54 }

var session: Session
var keep := MOST                 # seconds
var pics: Array[PackedFloat32Array] = []
var events: Array = []           # [t, kind, what]: what happened, for the sound and the dust
var closed := false              # nothing more is kept: the run is over, and what there is of it stays
var ghost := SkaterSim.new()     # reads like the simulation did then; nothing is ever worked out in it
var camera := Transform3D.IDENTITY     # of the picture shown last
var fov := 62.0
var down := false                # of the picture shown last: he lies there
var surfs: Array[String] = []
var _due: Array = []             # what has happened since the last picture, which is seen with the next: [kind, what]
var _cut := true                 # the next picture is another shot
var _up := 0.0                   # ... in which he comes up on to his board yet, for so long
var ups: Array = []              # [when it was, when he stands on his board]
var _size := 0
var _faces: Array = []           # names of the face's shapes
var _bones := 0
var _core: PackedInt32Array
var _hint := 0
var _shown := -1.0
var _saved := {}


func setup(s: Session) -> void:
	session = s
	var an := s.anim
	_core = an.rig.idx
	_bones = an.skel.get_bone_count()
	_faces = an.rig.dress.face.now.keys() if an.rig.dress != null and an.rig.dress.face != null else []
	_size = FACES + _faces.size() + 3 * _core.size() + 4 * _bones
	ghost.wq = s.sim.wq
	ghost.edges = s.sim.edges
	ghost.water = s.sim.water
	s.fall.thud.connect(func(k: float, at: Vector3, part: int): _knock("thud", [k, at, part]))
	s.fall.board_hit.connect(func(k: float, at: Vector3): _knock("board", [k, at]))
	s.fall.contact.connect(func(e: Dictionary): _knock("contact", [{"part": e.part, "v": e.v, "along": e.along, "surf": e.surf, "at": e.at}]))


func clear() -> void:
	pics.clear()
	events.clear()
	_due.clear()
	ups.clear()
	closed = false
	_cut = true
	_up = 0.0
	_hint = 0


func size() -> int:
	return pics.size()


func first_t() -> float:
	return pics[0][T] if not pics.is_empty() else 0.0


func last_t() -> float:
	return pics[-1][T] if not pics.is_empty() else 0.0


## The picture before and the picture after are not the same shot: put somewhere else, or up again after a fall.
## (`up`: seconds he is drawn coming up on to his board after it, where he lay. No cut to who skates, but the body is in another frame from one picture to the next, and a line that is
## seen again begins after it.)
func cut(up := 0.0) -> void:
	_cut = true
	_up = up


## What has happened is told with the picture in which it is seen: between two ticks the clock of the pictures is a little behind,
## and who is told of a grind looks whether there is one.
func note(e: Dictionary) -> void:
	if not closed:
		_due.append(["e", e])


func _knock(kind: String, what: Array) -> void:
	if session.running and not session.replay.on and not closed:
		_due.append([kind, what])


# ---- keeping ------------------------------------------------------------------------------------

## Once a drawn picture, after everything in it has its place.
func record(frac: float, always := false) -> void:
	if closed:
		return
	var t := (session.ticks - 1 + frac) / 120.0
	if not pics.is_empty() and not _cut and not always and t - pics[-1][T] < 1.0 / RATE:
		return
	if not pics.is_empty() and t <= pics[-1][T]:
		if not _cut or pics.is_empty():
			return
		t = pics[-1][T] + 0.0005
	var an := session.anim
	var sk := an.skel
	var s := session.sim
	var f := PackedFloat32Array()
	f.resize(_size)
	f[T] = t
	f[CUT] = 1.0 if _cut else 0.0
	f[DOWN] = 1.0 if session.fall.active else 0.0
	var rolls := s.state == SkaterSim.S.RIDE and s.grounded and not s.loading and s.pop_wait < 0.0 and s.manual == 0 and s.slide_dir == 0 and s.stumble_t <= 0.0 and s.since_land > 0.22
	f[BUSY] = 0.0 if rolls else 1.0
	if _cut and _up > 0.0:
		ups.append([t, t + _up])
	_cut = false
	_up = 0.0
	_put_x(f, ROOT, an.global_transform)
	_put_x(f, BOARD, an.board.global_transform)
	f[SPIN] = an.board.spin
	f[LEAN] = an.board.trucks[0].rotation.y if an.board.trucks.size() > 0 else 0.0
	_put_x(f, CAM, session.cam.global_transform)
	f[FOV] = session.cam.fov
	_put_v(f, POS, s.pos)
	_put_v(f, VEL, s.vel)
	_put_v(f, UP, s.up)
	_put_v(f, FWD, s.fwd)
	_put_v(f, SNAP, s.snap_off)
	f[STATE] = s.state
	f[GROUND] = 1.0 if s.grounded else 0.0
	f[MANUAL] = s.manual
	f[SLIDE] = s.slide_dir
	f[SLIDE_YAW] = s.slide_yaw
	f[LAT] = s.lat_acc
	f[PUSH] = s.push_t
	f[GRIND_V] = s.grind_v
	f[BAL] = s.bal
	var k := surfs.find(s.surf)
	if k < 0:
		k = surfs.size()
		surfs.append(s.surf)
	f[SURF] = k
	f[SWITCHED] = 1.0 if s.switched else 0.0
	var i := FACES
	if not _faces.is_empty():
		var now: Dictionary = an.rig.dress.face.now
		for nm: String in _faces:
			f[i] = now[nm]
			i += 1
	for b in _core:
		var p := sk.get_bone_pose_position(b)
		f[i] = p.x
		f[i + 1] = p.y
		f[i + 2] = p.z
		i += 3
	for b in _bones:
		var q := sk.get_bone_pose_rotation(b)
		f[i] = q.x
		f[i + 1] = q.y
		f[i + 2] = q.z
		f[i + 3] = q.w
		i += 4
	pics.append(f)
	for d: Array in _due:
		events.append([f[T], d[0], d[1]])
	_due.clear()
	if pics.size() > 256 and t - pics[128][T] > keep:
		pics = pics.slice(128)
		_hint = 0
		var e := 0
		while e < events.size() and events[e][0] < pics[0][T]:
			e += 1
		events = events.slice(e)


static func _put_v(f: PackedFloat32Array, i: int, v: Vector3) -> void:
	f[i] = v.x
	f[i + 1] = v.y
	f[i + 2] = v.z


static func _put_x(f: PackedFloat32Array, i: int, x: Transform3D) -> void:
	var q := x.basis.get_rotation_quaternion()
	f[i] = x.origin.x
	f[i + 1] = x.origin.y
	f[i + 2] = x.origin.z
	f[i + 3] = q.x
	f[i + 4] = q.y
	f[i + 5] = q.z
	f[i + 6] = q.w


# ---- finding ------------------------------------------------------------------------------------

## The last picture at or before t.
func at(t: float) -> int:
	var n := pics.size()
	if n == 0:
		return -1
	var i := clampi(_hint, 0, n - 1)
	if pics[i][T] <= t and (i + 1 >= n or pics[i + 1][T] > t):
		return i
	if i + 2 < n and pics[i + 1][T] <= t and pics[i + 2][T] > t:
		_hint = i + 1
		return _hint
	var lo := 0
	var hi := n - 1
	while lo < hi:
		var m := (lo + hi + 1) / 2
		if pics[m][T] <= t:
			lo = m
		else:
			hi = m - 1
	_hint = lo
	return lo


func state_at(t: float) -> int:
	var i := at(t)
	return int(pics[i][STATE]) if i >= 0 else 0


func pos_at(t: float) -> Vector3:
	var i := at(t)
	if i < 0:
		return Vector3.ZERO
	var a := pics[i]
	if i + 1 >= pics.size() or pics[i + 1][CUT] > 0.5:
		return _v(a, POS)
	var b := pics[i + 1]
	return _v(a, POS).lerp(_v(b, POS), clampf((t - a[T]) / maxf(b[T] - a[T], 1e-5), 0.0, 1.0))


## Where the middle of him is: over the board, or wherever he lies.
func body_at(t: float) -> Vector3:
	var i := at(t)
	if i < 0:
		return Vector3.ZERO
	if pics[i][DOWN] > 0.5:
		return _v(pics[i], ROOT)
	return pos_at(t) + Vector3.UP * 0.9


## 0 rolling (the picture can be cut here), 1 busy, 2 down.
func kind_at(t: float) -> int:
	var i := at(t)
	if i < 0:
		return 1
	return 2 if pics[i][DOWN] > 0.5 or int(pics[i][STATE]) == SkaterSim.S.BAIL else int(pics[i][BUSY])


## The places in (a, b) where the picture cuts to somewhere else.
func cuts(a: float, b: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in range(maxi(at(a), 0), pics.size()):
		if pics[i][T] > b:
			break
		if pics[i][CUT] > 0.5 and pics[i][T] > a:
			out.append(pics[i][T])
	return out


## When he stands on his board after the cut at `c`.
func settled(c: float) -> float:
	for e: Array in ups:
		if absf(float(e[0]) - c) < 0.002:
			return e[1]
	return c


## What happened in (a, b].
func between(a: float, b: float) -> Array:
	return events.filter(func(e): return e[0] > a and e[0] <= b)


## The last of these events that was seen by t.
func last_of(names: Array, t: float) -> Dictionary:
	for i in range(events.size() - 1, -1, -1):
		if events[i][0] <= t and events[i][1] == "e" and names.has(events[i][2].e):
			return events[i][2]
	return {}


static func _v(f: PackedFloat32Array, i: int) -> Vector3:
	return Vector3(f[i], f[i + 1], f[i + 2])


static func _q(f: PackedFloat32Array, i: int) -> Quaternion:
	return Quaternion(f[i], f[i + 1], f[i + 2], f[i + 3])


# ---- showing ------------------------------------------------------------------------------------

## Before the first picture is shown: what the nodes hold now, so that they can have it back.
func begin_showing() -> void:
	var an := session.anim
	var sk := an.skel
	_saved = {"root": an.global_transform, "board": an.board.transform, "top": an.board.top_level, "board_g": an.board.global_transform, "spin": an.board.spin, "lean": [],
		"g": an.rig.g.duplicate(), "pos": [], "rot": [], "face": {}}
	for tr in an.board.trucks:
		_saved.lean.append(tr.rotation.y)
	for b in _bones:
		_saved.pos.append(sk.get_bone_pose_position(b))
		_saved.rot.append(sk.get_bone_pose_rotation(b))
	if not _faces.is_empty():
		_saved.face = (an.rig.dress.face.now as Dictionary).duplicate()
	_shown = -1.0


func end_showing() -> void:
	if _saved.is_empty():
		return
	var an := session.anim
	var sk := an.skel
	an.global_transform = _saved.root
	an.board.top_level = _saved.top
	if _saved.top:
		an.board.global_transform = _saved.board_g
	else:
		an.board.transform = _saved.board
	an.board.spin = _saved.spin
	an.board.roll(0.0)
	for i in an.board.trucks.size():
		an.board.trucks[i].rotation.y = _saved.lean[i]
	an.rig.g = _saved.g
	for b in _bones:
		sk.set_bone_pose_position(b, _saved.pos[b])
		sk.set_bone_pose_rotation(b, _saved.rot[b])
	if not _faces.is_empty():
		_face(_saved.face.values())
	_cloth(0.0, true)
	_saved = {}


## Everything as it was drawn at t; between two pictures, in between. `dt`: how long ago, in the time of the film, the last one was.
func show(t: float, dt := 0.0) -> void:
	var i := at(t)
	if i < 0:
		return
	var a := pics[i]
	var b := a
	var post := a
	var u := 0.0
	if i + 1 < pics.size() and pics[i + 1][CUT] < 0.5:
		b = pics[i + 1]
		u = clampf((t - a[T]) / maxf(b[T] - a[T], 1e-5), 0.0, 1.0)
		post = pics[i + 2] if i + 2 < pics.size() and pics[i + 2][CUT] < 0.5 else b
	var pre := pics[i - 1] if i > 0 and a[CUT] < 0.5 else a
	var an := session.anim
	var sk := an.skel
	an.global_transform = _x(pre, a, b, post, ROOT, u)
	an.board.global_transform = _x(pre, a, b, post, BOARD, u)
	camera = _x(pre, a, b, post, CAM, u)
	fov = lerpf(a[FOV], b[FOV], u)
	down = a[DOWN] > 0.5
	an.board.spin = lerp_angle(a[SPIN], b[SPIN], u)
	an.board.roll(0.0)
	var lean := lerpf(a[LEAN], b[LEAN], u)
	for k in an.board.trucks.size():
		an.board.trucks[k].rotation.y = lean if k == 0 else -lean
	_haunt(a, b, u)
	var j := FACES
	if not _faces.is_empty():
		var vals: Array = []
		for k in _faces.size():
			vals.append(lerpf(a[j], b[j], u))
			j += 1
		_face(vals)
	for c in _core:
		sk.set_bone_pose_position(c, Vector3(a[j] + (b[j] - a[j]) * u, a[j + 1] + (b[j + 1] - a[j + 1]) * u, a[j + 2] + (b[j + 2] - a[j + 2]) * u))
		j += 3
	if u < 0.001:
		for k in _bones:
			sk.set_bone_pose_rotation(k, Quaternion(a[j], a[j + 1], a[j + 2], a[j + 3]).normalized())
			j += 4
	else:
		for k in _bones:
			sk.set_bone_pose_rotation(k, Quaternion(a[j], a[j + 1], a[j + 2], a[j + 3]).normalized().slerp(Quaternion(b[j], b[j + 1], b[j + 2], b[j + 3]).normalized(), u))
			j += 4
	for k: int in [RiderRig.HIPS, RiderRig.CHEST, RiderRig.HEAD]:
		an.rig.g[k] = sk.get_bone_global_pose(_core[k])
	var jump := _shown < 0.0 or absf(t - _shown) > 0.2 or t < _shown or (a[CUT] > 0.5 and _shown < a[T])
	_cloth(dt, jump)
	_shown = t


## A way through four pictures, of which the second and third are the ones to be between.
static func _x(p: PackedFloat32Array, a: PackedFloat32Array, b: PackedFloat32Array, n: PackedFloat32Array, i: int, u: float) -> Transform3D:
	var q := _q(a, i + 3).normalized()
	var o := _v(a, i)
	if u > 0.0005:
		o = o.cubic_interpolate(_v(b, i), _v(p, i), _v(n, i), u)
		q = q.slerp(_q(b, i + 3).normalized(), u)
	return Transform3D(Basis(q), o)


func _face(vals: Array) -> void:
	var fc = session.anim.rig.dress.face
	for k in _faces.size():
		fc.now[_faces[k]] = vals[k]
	for e: Array in fc.meshes:
		for nm: String in e[1]:
			(e[0] as MeshInstance3D).set_blend_shape_value(e[1][nm], fc.now[nm])
			fc.set_to[nm + str(e[1].size())] = fc.now[nm]


## The clothes: they move by themselves, at the film's own pace; after a jump they start again from how they hang.
func _cloth(dt: float, jump: bool) -> void:
	var d: Hero = session.anim.rig.dress
	if d == null:
		return
	var w := d.weights()
	for e: Array in d.shaped:
		for k: String in e[1]:
			if w.has(k):
				(e[0] as MeshInstance3D).set_blend_shape_value(e[1][k], w[k])
	if d.cloth != null:
		if jump:
			d.cloth.reset()
		d.cloth.pose(dt, w)


## What reads the simulation reads this instead.
func _haunt(a: PackedFloat32Array, b: PackedFloat32Array, u: float) -> void:
	var g := ghost
	g.pos = _v(a, POS).lerp(_v(b, POS), u)
	g.vel = _v(a, VEL).lerp(_v(b, VEL), u)
	g.up = _v(a, UP).lerp(_v(b, UP), u).normalized()
	g.fwd = _v(a, FWD).slerp(_v(b, FWD), u) if _v(a, FWD).dot(_v(b, FWD)) > -0.9 else _v(a, FWD)
	g.snap_off = _v(a, SNAP).lerp(_v(b, SNAP), u)
	g.state = int(a[STATE])
	g.grounded = a[GROUND] > 0.5
	g.manual = int(a[MANUAL])
	g.slide_dir = int(a[SLIDE])
	g.slide_yaw = a[SLIDE_YAW]
	g.lat_acc = a[LAT]
	g.push_t = a[PUSH]
	g.grind_v = a[GRIND_V]
	g.bal = a[BAL]
	g.surf = surfs[int(a[SURF])]
	g.switched = a[SWITCHED] > 0.5
	g.time = a[T]
	if down:
		# the board lies wherever it has gone
		var x := session.anim.board.global_transform
		g.up = x.basis.y if x.basis.y.y > 0.0 else -x.basis.y
		g.pos = x.origin - g.up * 0.02
		g.fwd = -x.basis.z
		g.snap_off = Vector3.ZERO
		g.grounded = false
