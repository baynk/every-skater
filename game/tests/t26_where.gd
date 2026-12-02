extends RefCounted
## Falls forced at every obstacle of the real level: run at it, over it, off it, along it, at 3 to 10 m/s, and somewhere in every zone.
## Looked at in every picture as it is drawn: how deep any part of him or of the board is in anything solid, what has gone through
## something from one picture to the next, and where and how he ends. tests/t26_places.gd runs all of them, tests/cases/t26_falls.gd some.
## Written before anything was mended ("Sometimes he falls through something", the person the game is made for, Nov 26).

const Lab := preload("res://tests/t26_lab.gd")
const VISIBLE := 0.03            # metres in something that can be seen
const BAD := 0.08
const FLOAT := 0.08              # at rest the trunk is this far off anything
const CROWN := Vector3(0, 0.155, 0.02)
const WHYS := ["Came down crooked", "Landed sideways", "Board still turning", "Went over the nose", "Looped out of the manual", "Landed off the board"]
## what is drawn: [name, from, to, how thick (the body without its clothes)]
const LIMBS := [
	["upper arm", RiderRig.LUA, RiderRig.LLA, 0.040], ["forearm", RiderRig.LLA, RiderRig.LH, 0.032], ["hand", RiderRig.LH, -1, 0.026],
	["upper arm", RiderRig.RUA, RiderRig.RLA, 0.040], ["forearm", RiderRig.RLA, RiderRig.RH, 0.032], ["hand", RiderRig.RH, -2, 0.026],
	["thigh", RiderRig.LUL, RiderRig.LLL, 0.066], ["shin", RiderRig.LLL, RiderRig.LF, 0.046], ["foot", RiderRig.LF, RiderRig.LT, 0.028],
	["thigh", RiderRig.RUL, RiderRig.RLL, 0.066], ["shin", RiderRig.RLL, RiderRig.RF, 0.046], ["foot", RiderRig.RF, RiderRig.RT, 0.028],
]

var tree: SceneTree
var opts := {}                   # seed, film, every, each, show
var session: Session
var stage: LevelStage
var wq: WorldQuery
var cur := {}
var falls: Array = []
var cam: Camera3D
var each := false                # print every picture with something deep
var spent := [0, 0]              # microseconds: looking, all
var seen := Callable()           # called with the session and the fall after every picture


func _opt(k: String, d: String) -> String:
	return String(opts.get(k, d))


## The level, and somebody to fall in it.
func open(holder: Node, t: SceneTree) -> void:
	tree = t
	stage = LevelStage.new()
	holder.add_child(stage)
	await stage.build()
	session = Session.new()
	holder.add_child(session)
	session.setup(stage, Hero.build())
	wq = session.sim.wq
	session.cam.make_current()
	if _opt("film", "") != "":
		cam = Camera3D.new()
		cam.fov = 48.0
		holder.add_child(cam)
	each = opts.has("each")


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


# ---- the falls -------------------------------------------------------------------------------------------------------

func _ground(p: Vector3, up_ := 1.2, down := 4.0) -> bool:
	return wq.ray(p + Vector3.UP * up_, p - Vector3.UP * down)


func _free(p: Vector3, d: Vector3, go: float) -> bool:
	for h: float in [0.42, 0.95, 1.45]:
		if wq.touch(p + Vector3.UP * h, 0.22):
			return false
	return go <= 0.0 or not wq.ray(p + Vector3.UP * 0.9, p + Vector3.UP * 0.9 + d * go)


func _case(id: int, g: Dictionary, way: String, rng: RandomNumberGenerator, edges: Array) -> Dictionary:
	var v := rng.randf_range(3.0, 10.0)
	for k in 40:
		var T: Vector3 = _v(g.pos)
		var out := Vector3(1, 0, 0).rotated(Vector3.UP, rng.randf_range(-PI, PI))
		var along := out.cross(Vector3.UP)
		if not edges.is_empty():
			var e: Dictionary = edges[rng.randi() % edges.size()]
			var n: int = e.pts.size()
			var i := rng.randi() % maxi(1, n - 1)
			var a := _v(e.pts[i])
			var b := _v(e.pts[mini(i + 1, n - 1)])
			T = a.lerp(b, rng.randf_range(0.1, 0.9))
			along = Vector3(b.x - a.x, 0, b.z - a.z).normalized() if Vector2(b.x - a.x, b.z - a.z).length() > 0.05 else along
			var o := Vector3(e.out[0], 0, e.out[2])
			out = o.normalized() if o.length() > 0.3 else along.cross(Vector3.UP) * (1.0 if rng.randf() < 0.5 else -1.0)
			if rng.randf() < 0.5:
				along = -along
		var c := {"id": id, "name": g.name, "kind": g.kind, "zone": g.zone, "way": way, "speed": v, "air": false, "why": WHYS[rng.randi() % WHYS.size()], "target": T, "bal": 1.0 if rng.randf() < 0.5 else -1.0}
		match way:
			"at":
				var d := (-out).rotated(Vector3.UP, rng.randf_range(-0.6, 0.6))
				c.wait = rng.randf_range(0.10, 0.22)
				var S := T - d * (v * float(c.wait) + rng.randf_range(0.35, 1.5))
				if not _ground(Vector3(S.x, T.y, S.z)) or wq.hit_n.y < 0.7:
					continue
				c.at = wq.hit_pos
				c.dir = d
				if not _free(c.at, d, v * float(c.wait) * 0.7):
					continue
			"over":
				var d := (-out if rng.randf() < 0.5 else out).rotated(Vector3.UP, rng.randf_range(-0.9, 0.9))
				c.wait = rng.randf_range(0.10, 0.22)
				c.air = true
				c.vy = rng.randf_range(-3.5, 2.5)
				c.dir = d
				c.at = T - d * (v * float(c.wait) + rng.randf_range(-0.2, 0.7)) + Vector3.UP * (rng.randf_range(0.15, 1.5) - minf(0.0, float(c.vy)) * 0.15)
				if wq.ray(c.at + Vector3.UP * 1.0, c.at - Vector3.UP * 0.12) or not _free(c.at, d, v * float(c.wait)):
					continue
			"off":
				var d := out.rotated(Vector3.UP, rng.randf_range(-0.5, 0.5))
				c.wait = rng.randf_range(0.10, 0.20)
				var S := T - d * (v * float(c.wait) + rng.randf_range(-0.3, 0.5))
				if not _ground(Vector3(S.x, T.y, S.z), 0.8, 0.5) or wq.hit_n.y < 0.5:
					continue
				c.at = wq.hit_pos
				c.dir = d
				if not _free(c.at, d, 0.0):
					continue
			"along":
				c.wait = 0.10
				c.air = true
				c.vy = 0.0
				c.dir = along.rotated(Vector3.UP, rng.randf_range(-0.12, 0.12))
				c.why = "Fell off the rail" if rng.randf() < 0.6 else c.why
				c.at = T - c.dir * v * 0.10 + out * rng.randf_range(-0.12, 0.12) + Vector3.UP * rng.randf_range(0.06, 0.25)
				if wq.ray(c.at + Vector3.UP * 1.0, c.at - Vector3.UP * 0.02) or not _free(c.at, c.dir, v * 0.1):
					continue
		return c
	return {}


func cases() -> Array:
	var out: Array = []
	var by := {}
	for e: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://level/edges.json")):
		var g := int(e.group)
		if not by.has(g):
			by[g] = []
		by[g].append(e)
	var id := 0
	for s: Dictionary in stage.meta.spots:
		var g := int(s.group)
		var edges: Array = by.get(g, [])
		var ways := ["at", "over", "along" if s.kind in ["rail", "coping", "bar", "hubba"] or g % 2 == 0 else "off"]
		if edges.is_empty():
			ways = ["at", "over", "off"]
		for k in 3:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(Vector2i(g, k)) + int(_opt("seed", "0")) * 7919
			var c := _case(id, s, ways[k], rng, edges)
			id += 1
			if not c.is_empty():
				out.append(c)
	# and anywhere in every zone: walls, piers, floors, stairs that are no obstacle of their own
	for z: Dictionary in stage.meta.zones:
		for k in 8:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(String(z.name)) + k * 101 + int(_opt("seed", "0")) * 7919
			for _try in 60:
				var p := Vector3(rng.randf_range(z.min[0], z.max[0]), 0, rng.randf_range(z.min[2], z.max[2]))
				p.y = rng.randf_range(z.min[1], minf(float(z.min[1]) + 6.0, z.max[1]))
				if not _ground(p, 0.5, 6.0) or wq.hit_n.y < 0.6:
					continue
				var at := wq.hit_pos
				var d := Vector3(1, 0, 0).rotated(Vector3.UP, rng.randf_range(-PI, PI))
				var v := rng.randf_range(3.0, 10.0)
				# (near something)
				if not _free(at, d, 0.0) or not wq.ray(at + Vector3.UP * 0.5, at + Vector3.UP * 0.5 + d * (2.5 + v * 0.2)):
					continue
				out.append({"id": id, "name": z.display, "kind": "zone", "zone": z.name, "way": "anywhere", "speed": v, "air": false, "why": WHYS[rng.randi() % WHYS.size()], "target": wq.hit_pos, "bal": 1.0, "at": at, "dir": d, "wait": rng.randf_range(0.10, 0.20)})
				break
			id += 1
	return out


# ---- what is drawn ---------------------------------------------------------------------------------------------------

func _joint(i: int) -> Vector3:
	return session.anim.global_transform * (session.anim.rig.g[i] as Transform3D).origin


func _head() -> Array:
	var g: Transform3D = session.anim.rig.g[RiderRig.HEAD]
	var r: Transform3D = session.anim.rig.rest_g[RiderRig.HEAD]
	var top: Vector3 = session.anim.global_transform * (g * (r.basis.inverse() * CROWN))
	var base: Vector3 = session.anim.global_transform * g.origin
	return [base.lerp(top, 0.45), base.lerp(top, 0.62)]


## The way his chest looks, along the ground; zero: he lies.
func _faces() -> Vector3:
	var rg := session.anim.rig
	var rest := (Basis(rg.corr[RiderRig.UCHEST]) * (rg.rest_g[RiderRig.UCHEST] as Transform3D).basis).get_rotation_quaternion()
	var q := (session.anim.global_transform.basis * (rg.g[RiderRig.UCHEST] as Transform3D).basis).orthonormalized().get_rotation_quaternion() * rest.inverse()
	var f := q * Vector3.BACK
	f.y = 0.0
	return f.normalized() if f.length() > 0.5 else Vector3.ZERO


func _hand_dir(b: int) -> Vector3:
	var rg := session.anim.rig
	var x: Basis = session.anim.global_transform.basis * ((rg.g[b] as Transform3D).basis * (rg.rest_g[b] as Transform3D).basis.inverse())
	return (x * rg.rest_dir[b]).normalized()


func _note(part: String, depth: float, at: Vector3) -> void:
	if depth > cur.now:
		cur.now = depth
		cur.now_part = part
		cur.now_at = at
		cur.now_n = wq.hit_n
		cur.now_g = wq.hit_group
	if depth < 0.004 or not session.fall.active:
		return
	var key: String = part + (" rising" if session.fall.rising or session.fall.walk != null else "")
	if not cur.worst.has(key):
		cur.worst[key] = [0.0, 0, 0, 0.0]
	var w: Array = cur.worst[key]
	if depth > w[0]:
		w[0] = depth
		w[3] = session.fall.t
		cur.where[key] = at
	w[1] += int(depth > VISIBLE)
	w[2] += int(depth > BAD)


## How deep a ball at p is in anything, `from` being the last place on the way to it that is outside. Gives back the last such place.
func _ball(part: String, from: Vector3, p: Vector3, r: float) -> Vector3:
	if from.distance_squared_to(p) > 1e-6 and wq.ray(from, p):
		# on the other side of a surface
		_note(part, maxf(0.0, (wq.hit_pos - p).dot(wq.hit_n)) + r, p)
		return from
	if wq.touch(p, r):
		_note(part, r - p.distance_to(wq.hit_pos), p)
	return p


## From one picture to the next: has this point gone through a surface?
func _passed(key: String, p: Vector3) -> void:
	if cur.last.has(key):
		var was: Vector3 = cur.last[key]
		if was.distance_squared_to(p) > 1e-6 and wq.ray(was, p) and wq.ray(p, was):
			cur.through.append([key, snappedf(session.fall.t, 0.01), session.fall.rising or session.fall.walk != null, [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]])
	cur.last[key] = p


func _look() -> void:
	var fall := session.fall
	if not fall._sent.is_empty() and float(fall._sent.t) < 0.06 and session.anim.board.global_position.distance_to(fall._sent.from) < 0.6:
		# (his board was out of the picture and is sent back to him: that it was somewhere else before is no way it has gone. In the first picture
		# it is drawn yet where it lay: looked at from there, or it was found 22 to 37 cm deep in what it lay on, for that one picture)
		cur.last.erase("board")
		cur.erase("board_out")
	cur.frames += 1
	cur.now = 0.0
	cur.now_part = ""
	_bodyparts()
	_sweep()
	cur.over3 += int(cur.now > VISIBLE)
	cur.over8 += int(cur.now > BAD)
	if cur.now > BAD and String(cur.now_part).begins_with("board"):
		# (what it was doing then)
		print("      board %.3f deep in %d %s at %.3f: sent %s hop %.2f mode %s carry %s | drawn %s body %s %s off %s from outside %s, as it was looked at %s" % [cur.now, cur.get("id", -1), cur.get("name", ""), fall.t,
			str(fall._sent.get("t", "-")), fall._hop_t, fall._mode, str(fall.get("_carry")), session.anim.board.global_transform, fall._b0.origin, fall._b1.origin, fall._drawn_off, fall._b_out, cur.board_out])
	if each and cur.now > VISIBLE:
		print("      %.3f %s %.3f in group %s, %s n %s%s" % [fall.t, cur.now_part, cur.now, cur.now_g, cur.now_at.snapped(Vector3.ONE * 0.01), cur.now_n.snapped(Vector3.ONE * 0.01), " rising" if fall.rising else ""])
	var hips := _joint(RiderRig.HIPS)
	if fall.rising or fall.walk != null:
		cur.walked = fall.walk != null and not fall.rising
		cur.walks = fall.walk != null
		cur.faced = _faces()
		cur.stood = hips
		cur.rose = true
		cur.end_rise = [cur.now, cur.now_part]
	else:
		cur.end_lie = [cur.now, cur.now_part]
		var v := maxf(fall.bodies[0].linear_velocity.length(), fall.bodies[1].linear_velocity.length())
		cur.still = float(cur.still) + 1.0 / 60.0 if v < 0.35 else 0.0
		if cur.still > 0.3:
			var ch := _joint(RiderRig.UCHEST)
			var g := 9.0
			# (the trunk: who lies on his head and his knees with the rest of him in the air is held up by nothing anybody has there)
			for p: Array in [[hips, 0.115], [ch, 0.125]]:
				g = minf(g, (p[0] as Vector3).distance_to(wq.hit_pos) - float(p[1]) if wq.touch(p[0], 0.6) else 0.6)
			if g > FLOAT:
				cur.floats = maxf(cur.floats, g)
	if hips.y < cur.low:
		cur.low = hips.y


## Every part of him and the board: how deep it is in anything.
func _bodyparts() -> void:
	var hips := _joint(RiderRig.HIPS)
	if not cur.has("out") or hips.distance_to(cur.out) > 1.2:
		# (the first picture, or he has been put somewhere else)
		cur.out = hips
	var bm: Vector3 = session.anim.board.global_transform * Vector3(0, 0.11, 0)
	if not cur.has("board_out") or bm.distance_to(cur.board_out) > 1.2:
		cur.board_out = bm
	# hips: from where they were outside last; then up the back, then every limb
	var o: Vector3 = _ball("hips", cur.out, hips, 0.095)
	cur.out = o
	o = _ball("hips", o, _joint(RiderRig.SPINE), 0.095)
	o = _ball("chest", o, _joint(RiderRig.CHEST), 0.10)
	o = _ball("chest", o, _joint(RiderRig.UCHEST), 0.10)
	var chest := o
	for h: Vector3 in _head():
		o = _ball("head", o, h, 0.082)
	var root := chest
	for l: Array in LIMBS:
		var a := _joint(l[1])
		var b: Vector3
		if l[2] >= 0:
			b = _joint(l[2])
		else:
			b = a + _hand_dir(l[1]) * 0.085
		if l[0] == "upper arm":
			root = _ball(l[0], chest, a, l[3])
		elif l[0] == "thigh":
			root = _ball(l[0], cur.out, a, l[3])
		root = _ball(l[0], root, a.lerp(b, 0.5), l[3])
		root = _ball(l[0], root, b, l[3])
	# the board
	var bx: Transform3D = session.anim.board.global_transform
	var mid := bx * Vector3(0, 0.095, 0)
	var bo: Vector3 = _ball("board", cur.board_out, mid, 0.008)
	cur.board_out = bo
	for q: Vector3 in [Vector3(0, 0.135, 0.395), Vector3(0, 0.135, -0.395), Vector3(0.09, 0.095, 0), Vector3(-0.09, 0.095, 0)]:
		_ball("board", bo, bx * q, 0.008)
	for z: float in [-0.18, 0.18]:
		for x: float in [-0.08, 0.08]:
			_ball("board", bo, bx * Vector3(x, 0.027, z), 0.026)


## What has gone through something since the last picture: joints, the middles of the bones between them, the board.
func _sweep() -> void:
	var hips := _joint(RiderRig.HIPS)
	var bx: Transform3D = session.anim.board.global_transform
	for k: Array in [["hips", hips], ["chest", _joint(RiderRig.UCHEST)], ["head", _head()[0]], ["hand L", _joint(RiderRig.LH)], ["hand R", _joint(RiderRig.RH)],
			["knee L", _joint(RiderRig.LLL)], ["knee R", _joint(RiderRig.RLL)], ["foot L", _joint(RiderRig.LF)], ["foot R", _joint(RiderRig.RF)], ["board", bx * Vector3(0, 0.095, 0)]]:
		_passed(k[0], k[1])
	for l: Array in LIMBS:
		if l[2] < 0 or l[0] == "foot":
			continue
		var a := _joint(l[1])
		var b := _joint(l[2])
		for u: float in [0.34, 0.67]:
			_passed("%s %d %.2f" % [l[0], l[1], u], a.lerp(b, u))


func _is_out(p: Vector3) -> bool:
	# nothing under him for forty metres: out of the place
	return not wq.ray(p + Vector3.UP * 0.3, p - Vector3.UP * 40.0) and session.sim.in_water(p).is_empty()


func play(c: Dictionary, most: float) -> void:
	var s := session
	var at: Vector3 = c.at
	var d: Vector3 = c.dir
	s.begin({"pos": [at.x, at.y, at.z], "dir": [d.x, d.y, d.z], "speed": c.speed}, 9999.0)
	s.listening = false
	s.sim.rng.seed = 1000 + int(c.id)
	s.sim.push_rest = 99.0
	s.sim.fell_at = Vector3(0, -999, 0)
	s.sim.fell_t = -99.0
	if c.air:
		s.sim.pos = at
		s.sim.up = Vector3.UP
		s.sim.fwd = d
		s.sim.vel = d * float(c.speed) + Vector3.UP * float(c.vy)
		s.sim._to_air("drop")
		s.sim.events.clear()
		s.anim.teleport()
		s.fall.forget()
	# (every place from another pose, the same one every time)
	Lab.pose(s, int(c.id), 0)
	var m := {"t": 0.0}
	s.ext = func(inp: SimInput, dt: float):
		m.t += dt
		inp.clear()
		if s.sim.state != SkaterSim.S.BAIL and m.t >= float(c.wait) and not m.has("down"):
			s.sim.bal = c.bal
			s.sim._bail(c.why)
		if s.sim.state == SkaterSim.S.BAIL:
			m.down = true
			# (--pop 0.9: asks to be put on his board then, twice)
			if opts.has("pop") and s.fall.active:
				var p := float(opts.pop)
				inp.pop = s.fall.t > p and s.fall.t < p + 0.08 or s.fall.t > p + 0.22 and s.fall.t < p + 0.30
	cur = {"id": int(c.id), "name": c.name, "worst": {}, "where": {}, "through": [], "last": {}, "frames": 0, "pics": 0, "over3": 0, "over8": 0, "rose": false, "still": 0.0, "floats": 0.0, "low": 99.0, "now": 0.0, "now_part": "", "end_lie": [0.0, ""], "end_rise": [0.0, ""]}
	var began := false
	var n := 0
	var film: Array = []
	var every := int(_opt("every", "6"))
	while n < int((most + 1.0) * 60.0):
		await tree.process_frame
		n += 1
		if seen.is_valid():
			seen.call(s, c)
		if s.fall.active and s.sim.state == SkaterSim.S.BAIL:
			if not began:
				began = true
				c.v = snappedf(s.sim.bail_vel.length(), 0.1)
				c.fell = s.sim.bail_why
				# (what is to be seen at this moment was drawn before he fell: the fall began in the ticks since)
				cur.now = 0.0
				cur.now_part = ""
				_bodyparts()
				cur.before = [cur.now, cur.now_part, cur.get("now_at", Vector3.ZERO)]
				continue
			var us := Time.get_ticks_usec()
			_look()
			spent[0] += Time.get_ticks_usec() - us
			if cam != null and cur.frames % every == 1:
				_frame_cam(c)
				await tree.process_frame
				n += 1
				if s.fall.active:
					_look()
				film.append([s.fall.t, tree.root.get_texture().get_image()])
			if s.fall.t > most:
				break
		elif began:
			cur.hop = s.since_cut > 0.1
			cur.put = s.since_put < 0.1        # (put on his board, with a cut or drawn coming up on to it)
			# (how far a cut turns the picture, and how near he is in the one before it and the one after)
			var cx0 := s.cam.global_transform
			var near0 := cx0.origin.distance_to(_joint(RiderRig.HIPS))
			# (he rolls again: the way he looked as he stood there? and is there room?)
			if s.sim.state == SkaterSim.S.RIDE and cur.get("faced", Vector3.ZERO) != Vector3.ZERO:
				var was: Vector3 = cur.faced
				var pn := s.sim.pos
				var dn := Vector3(s.sim.fwd.x, 0, s.sim.fwd.z).normalized()
				var like := was.rotated(Vector3.UP, 0.66 if s.sim.left_foot_front() else -0.66)
				cur.free = s.sim._room(pn, dn, 9.0)
				cur.tight = s.sim._room(pn, like, 3.8) < 3.8 or Vector3(pn.x - cur.stood.x, 0, pn.z - cur.stood.z).length() > 0.3
				cur.back = Vector3(pn.x - cur.stood.x, 0, pn.z - cur.stood.z).length()
				await tree.process_frame
				await tree.process_frame
				cur.turned = rad_to_deg(was.angle_to(_faces()))
				cur.cut_turn = rad_to_deg(Vector3(cx0.basis.z.x, 0, cx0.basis.z.z).angle_to(Vector3(s.cam.global_basis.z.x, 0, s.cam.global_basis.z.z)))
				cur.cut_near = [near0, s.cam.global_position.distance_to(_joint(RiderRig.HIPS))]
				# (what it sees: his head, his hips, his board; and is the lens in anything?)
				var C: Vector3 = s.cam.global_position
				cur.cut_sees = []
				for p_: Vector3 in [_joint(RiderRig.HEAD), _joint(RiderRig.HIPS), s.anim.board.global_position + Vector3.UP * 0.1]:
					cur.cut_sees.append(s.cam.is_position_in_frustum(p_) and (not wq.ray(C, p_) or wq.hit_pos.distance_to(p_) < 0.20))
				cur.cut_in = wq.touch_capsule(C, C + Vector3.UP * 0.02, 0.06)
			# (for pictures: how it goes on)
			for j in int(float(_opt("after", "0")) * 60.0):
				await tree.process_frame
				if seen.is_valid():
					seen.call(s, c)
			break
		elif m.t > 1.5:
			break
		elif s.sim.state != SkaterSim.S.BAIL:
			cur.now = 0.0
			cur.now_part = ""
			_bodyparts()
			cur.pics += 1
			cur.before = [cur.now, cur.now_part, cur.get("now_at", Vector3.ZERO)]
	s.ext = Callable()
	var r := {"id": c.id, "name": c.name, "kind": c.kind, "zone": c.zone, "way": c.way, "v": c.get("v", -1.0), "why": c.get("fell", ""), "at": [snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01)], "began": began, "staged": began and int(cur.pics) < 2, "frames": cur.frames,
		"over3": cur.over3, "over8": cur.over8, "worst": {}, "through": cur.through, "rose": cur.rose, "floats": snappedf(cur.floats, 0.01), "end_lie": [snappedf(cur.end_lie[0], 0.001), cur.end_lie[1]], "end_rise": [snappedf(cur.end_rise[0], 0.001), cur.end_rise[1]], "before": [snappedf(cur.before[0], 0.001), cur.before[1], [snappedf(cur.before[2].x, 0.01), snappedf(cur.before[2].y, 0.01), snappedf(cur.before[2].z, 0.01)]] if cur.has("before") else [0.0, "", []], "secs": snappedf(s.fall.t, 0.01), "stays": s.fall.stays if not cur.rose else "", "walked": bool(cur.get("walked", false)), "hop": bool(cur.get("hop", false)), "put": bool(cur.get("put", false)), "why_not": s.fall.why_not}
	for k: String in cur.worst:
		var w: Array = cur.worst[k]
		if w[0] > 0.01:
			var p: Vector3 = cur.where[k]
			r.worst[k] = [snappedf(w[0], 0.001), w[1], w[2], snappedf(w[3], 0.01), [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]]
	if cur.has("turned"):
		r.turned = snappedf(cur.turned, 0.1)
		r.tight = cur.tight
		r.free = snappedf(cur.free, 0.1)
		r.back = snappedf(cur.back, 0.01)
		r.cut_turn = snappedf(cur.cut_turn, 0.1)
		r.cut_sees = cur.get("cut_sees", [])
		r.cut_in = cur.get("cut_in", false)
		r.cut_near = [snappedf(cur.cut_near[0], 0.01), snappedf(cur.cut_near[1], 0.01)]
	if began:
		var h := _joint(RiderRig.HIPS)
		r.ends = [snappedf(h.x, 0.01), snappedf(h.y, 0.01), snappedf(h.z, 0.01)]
		r.out = _is_out(s.fall.part_pos(0)) if s.fall.active else false
	falls.append(r)
	if not film.is_empty():
		_strip(c, film)
	if opts.has("show"):
		print("%3d %-26s %-8s %-9s v %.1f %-22s over3 %3d over8 %3d of %3d  through %d %s  worst %s  float %.2f %s" % [r.id, r.name, r.kind, r.way, r.v, r.why, r.over3, r.over8, r.frames, r.through.size(), r.through.slice(0, 2), r.worst, r.floats, "OUT" if r.get("out", false) else ""])


func _frame_cam(c: Dictionary) -> void:
	var h := _joint(RiderRig.HIPS)
	var d: Vector3 = c.dir
	var side := d.cross(Vector3.UP)
	var best := Vector3.ZERO
	var far := -1.0
	for k: Array in [[-1.6, 2.0, 1.1], [1.6, -2.0, 1.1], [-2.2, -1.2, 1.4], [2.2, 1.2, 1.4], [-0.4, 2.6, 1.6], [-0.4, -2.6, 1.6]]:
		var p := h + d * float(k[0]) + side * float(k[1]) + Vector3.UP * float(k[2])
		var f := 1.0
		if wq.ray(h + Vector3.UP * 0.3, p):
			f = h.distance_to(wq.hit_pos) / h.distance_to(p)
		if f > far + 0.1:
			far = f
			best = h + (p - h) * maxf(0.15, f * 0.95)
	if far > 0.0:
		cam.look_at_from_position(best, h, Vector3.UP)
	cam.make_current()


func _strip(c: Dictionary, film: Array) -> void:
	var cw := 240
	var ch := 180
	var cols := mini(10, film.size())
	var rows := ceili(film.size() / float(cols))
	var sheet := Image.create(cw * cols, ch * rows, false, Image.FORMAT_RGB8)
	for i in film.size():
		var im: Image = film[i][1]
		im.convert(Image.FORMAT_RGB8)
		im.resize(cw, ch)
		sheet.blit_rect(im, Rect2i(0, 0, cw, ch), Vector2i((i % cols) * cw, (i / cols) * ch))
	sheet.save_jpg("%s/%03d_%s.jpg" % [_opt("film", "."), c.id, String(c.name).to_lower().replace(" ", "_").replace(".", "")], 0.8)


static func summary(list: Array) -> void:
	var n := 0
	var fr := 0
	var o3 := 0
	var o8 := 0
	var thr := 0
	var fl := 0
	var out := 0
	var lie := 0
	var parts := {}
	var ridden: Array[String] = []
	for f: Dictionary in list:
		# (put down where he fell at once, before he was seen to stand there at all: that was the test's doing)
		if not f.began or bool(f.get("staged", false)):
			continue
		n += 1
		if float(f.before[0]) > VISIBLE:
			ridden.append("%d %s, %s at %.1f m/s (%s): %s %.3f m in something at %s" % [f.id, f.name, f.way, f.v, f.why, f.before[1], f.before[0], f.before[2]])
		fr += int(f.frames)
		o3 += int(f.over3)
		o8 += int(f.over8)
		thr += int(not (f.through as Array).is_empty())
		fl += int(f.floats > 0.0)
		out += int(f.get("out", false))
		lie += int(f.end_lie[0] > VISIBLE)
		for k: String in f.worst:
			if not parts.has(k):
				parts[k] = [0.0, 0, 0, ""]
			var w: Array = f.worst[k]
			if w[0] > parts[k][0]:
				parts[k][0] = w[0]
				parts[k][3] = "%d %s %s" % [f.id, f.name, f.way]
			parts[k][1] += w[1]
			parts[k][2] += w[2]
	print("\n%d falls, %d pictures: %.2f %% with something deeper than 3 cm, %.2f %% deeper than 8 cm; something went through something in %d falls; lies in something in %d; hangs in %d; out of the place in %d" % [n, fr, 100.0 * o3 / maxf(fr, 1), 100.0 * o8 / maxf(fr, 1), thr, lie, fl, out])
	print("  more than 3 cm in something BEFORE they fell (riding, not falling): %d of %d" % [ridden.size(), n])
	for l in ridden:
		print("    " + l)
	var ks := parts.keys()
	ks.sort_custom(func(a, b): return parts[a][1] > parts[b][1])
	for k: String in ks:
		print("  %-18s deepest %.3f m  pictures over 3 cm %5d  over 8 cm %5d   worst at %s" % [k, parts[k][0], parts[k][1], parts[k][2], parts[k][3]])
