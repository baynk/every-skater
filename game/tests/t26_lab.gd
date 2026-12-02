extends RefCounted
## Falls, staged in a lot of their own and written down picture by picture: for tests/cases/t26_falls.gd, tests/t26_dump.gd and
## tests/t26_film.gd. Written before anything of the falls it judges was changed (the pair critic of round 1: "ours stops dead, no
## slide, one arm up like a flag", "he sits up as if pulled by a string", "the crash is late").

const F := Vector3(0, 0, -1)
const DT := 1.0 / 60.0
const G := 9.81
const CROWN := Vector3(0, 0.16, 0.02)

# what is drawn, as capsules: name, bone it begins at, bone it ends at (or -1: the middle of the head), radius
const PARTS := [
	["pelvis", RiderRig.HIPS, RiderRig.SPINE, 0.100], ["chest", RiderRig.CHEST, RiderRig.UCHEST, 0.105], ["head", RiderRig.HEAD, -1, 0.085],
	["upper arm", RiderRig.LUA, RiderRig.LLA, 0.040], ["upper arm", RiderRig.RUA, RiderRig.RLA, 0.040],
	["forearm", RiderRig.LLA, RiderRig.LH, 0.032], ["forearm", RiderRig.RLA, RiderRig.RH, 0.032],
	["thigh", RiderRig.LUL, RiderRig.LLL, 0.068], ["thigh", RiderRig.RUL, RiderRig.RLL, 0.068],
	["shin", RiderRig.LLL, RiderRig.LF, 0.046], ["shin", RiderRig.RLL, RiderRig.RF, 0.046],
]


# ---- the lot --------------------------------------------------------------------------------------------------

class Lot extends Stage:
	var seen := false                # meshes and light, for a film

	func build() -> void:
		var k := TestKit.new(self)
		k.plane("concrete", -60, -140, 360, 80)
		k.group = 1
		k.box("granite", Vector3(36, 0, -13), Vector3(46, 0.42, -11), true)          # a ledge across the way
		k.group = 2
		k.box("granite", Vector3(48, 0, -11.5), Vector3(58, 0.42, -11), true)         # a narrow one
		k.group = 3
		k.box("concrete", Vector3(60, 0, -40), Vector3(70, 0.30, -11), true)          # a kerb and what is behind it
		k.group = 4
		k.box("concrete", Vector3(72, 0, -40), Vector3(82, 0.22, -11), true)          # a pad
		k.group = 5
		k.rail("steel", PackedVector3Array([Vector3(84, 0.38, -11), Vector3(94, 0.38, -11)]))    # a bar across the way
		k.group = 6
		k.rail("steel", PackedVector3Array([Vector3(100, 0.38, -6), Vector3(100, 0.38, -40)]))   # one to ride
		k.group = 7
		k.box("concrete", Vector3(106, 0, 0), Vector3(114, 1.5, 16), false)
		k.group = 8
		k.box("concrete", Vector3(118, 0, 0), Vector3(126, 2.2, 16), false)
		k.group = 9
		k.box("concrete", Vector3(130, 0, 0), Vector3(138, 3.0, 16), false)
		k.box("concrete", Vector3(276, 0, 0), Vector3(284, 4.5, 16), false)
		k.group = 10
		k.bank("brick", Vector3(146, 0, -11), F, 10, 2.0, 24.0, 10.0)
		k.group = 11
		k.bank("concrete", Vector3(160, 0, -11), F, 10, 3.0, 40.0, 10.0)
		k.group = 12
		k.quarter("concrete", Vector3(176, 0, -11), F, 14, 2.4, 86.0, 8.0)
		k.group = 13
		k.box("brick", Vector3(186, 0, -13), Vector3(206, 4, -11), false)
		# twelve steps down from 1.8 m
		k.group = 14
		k.box("concrete", Vector3(212, 0, 0), Vector3(220, 1.8, 16), false)
		k.stairs("granite", Vector3(216, 1.8, 0), F, 8, 12, 0.15, 0.32)
		k.group = 15
		k.rail("steel", PackedVector3Array([Vector3(215, 2.35, 1.0), Vector3(215, 2.35, 0.0), Vector3(215, 0.70, -3.6), Vector3(215, 0.70, -4.6)]))
		# other ground
		k.group = 0
		k.plane("wood", 226, -100, 236, 40, 0.004)
		k.plane("brick", 238, -100, 248, 40, 0.004)
		k.plane("grass", 250, -100, 260, 40, 0.004)
		k.plane("smooth", 262, -100, 272, 40, 0.004)
		k.commit()
		for e in k.edges:
			edges.add_polyline(e.pts, e.kind, e.surf, e.out, e.up, e.width, false, "", e.group)
		edges.build()
		meta = {"spawns": [{"id": "start", "pos": [0.0, 0.0, 20.0], "dir": [0, 0, -1], "speed": 5.0}], "groups": {}, "gaps": [], "zones": []}
		for g: Array in [[1, "ledge"], [2, "ledge"], [3, "ledge"], [4, "ledge"], [5, "rail"], [6, "rail"], [10, "bank"], [11, "bank"], [12, "quarter"], [13, "wall"], [14, "stairs"], [15, "rail"]]:
			meta.groups[str(g[0])] = {"name": g[1], "kind": g[1]}
		if seen:
			_show(k)
		await get_tree().physics_frame
		await get_tree().physics_frame

	func _show(k: TestKit) -> void:
		var cols := {"concrete": Color(0.50, 0.50, 0.48), "granite": Color(0.36, 0.37, 0.40), "steel": Color(0.22, 0.22, 0.25), "brick": Color(0.42, 0.25, 0.19), "wood": Color(0.45, 0.36, 0.24), "grass": Color(0.25, 0.33, 0.15), "smooth": Color(0.6, 0.6, 0.6)}
		var sh := Shader.new()
		sh.code = "shader_type spatial; render_mode cull_disabled; uniform vec3 c : source_color; varying vec3 w; varying vec3 nn; void vertex(){ w = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; nn = NORMAL; } void fragment(){ vec2 p = abs(nn.y) > 0.5 ? w.xz : vec2(w.x + w.z, w.y); vec2 g = abs(fract(p) - 0.5); float l = step(0.48, max(g.x, g.y)); ALBEDO = c * (1.0 - 0.35*l); ROUGHNESS = 0.9; }"
		for s in k.tris:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for v in k.tris[s]:
				st.add_vertex(v)
			st.generate_normals()
			var mi := MeshInstance3D.new()
			mi.mesh = st.commit()
			var m := ShaderMaterial.new()
			m.shader = sh
			m.set_shader_parameter("c", cols.get(s, Color.GRAY))
			mi.material_override = m
			add_child(mi)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-48, 40, 0)
		sun.light_energy = 1.3
		sun.shadow_enabled = true
		sun.directional_shadow_max_distance = 25.0
		add_child(sun)
		var we := WorldEnvironment.new()
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.62, 0.68, 0.74)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.75, 0.80, 0.9)
		env.ambient_light_energy = 0.6
		we.environment = env
		add_child(we)


# ---- the falls ------------------------------------------------------------------------------------------------

## {name, kind, at, dir, speed, go: Callable(sim, inp, m)}: `go` holds the buttons, a tick at a time, until he is down.
static func cases() -> Array:
	var out: Array = []
	var flat := Vector3(0, 0, 24)
	for v: float in [4.0, 6.0, 8.0, 10.0]:
		out.append(_c("flat %d manual" % v, "flat", flat, F, v, _manual(1, "Looped out of the manual")))
		out.append(_c("flat %d nose" % v, "flat", flat, F, v, _manual(-1, "Went over the nose")))
		out.append(_c("flat %d sideways" % v, "flat", flat, F, v, _landing("Landed sideways", 1)))
		out.append(_c("flat %d crooked" % v, "flat", flat, F, v, _landing("Came down crooked", -1)))
		out.append(_c("flat %d flip" % v, "flip", flat, F, v, _late_flip()))
	for v: float in [5.6, 7.0, 9.0]:
		out.append(_c("ledge %.1f" % v, "hung", Vector3(41, 0, 2), F, v, _ride()))
		out.append(_c("narrow ledge %.1f" % v, "hung", Vector3(53, 0, 2), F, v, _ride()))
	for v: float in [6.0, 8.5]:
		out.append(_c("kerb %.1f" % v, "hung", Vector3(65, 0, 2), F, v, _ride()))
		out.append(_c("pad %.1f" % v, "hung", Vector3(77, 0, 2), F, v, _ride()))
		out.append(_c("bar %.1f" % v, "hung", Vector3(89, 0, 2), F, v, _ride()))
	for v: float in [5.0, 8.0]:
		for s: float in [-1.0, 1.0]:
			out.append(_c("rail %.0f %s" % [v, "left" if s < 0.0 else "right"], "rail", Vector3(100.1, 0, 3.0), F, v, _grind(s, -6.0)))
	for s: float in [-1.0, 1.0]:
		out.append(_c("handrail %s" % ("left" if s < 0.0 else "right"), "rail", Vector3(215.1, 1.8, 9.0), F, 5.0, _grind(s, 1.0, 0.35)))
	for d: Array in [[110.0, 1.5], [122.0, 2.2], [134.0, 3.0]]:
		for v: float in [4.0, 7.0]:
			out.append(_c("drop %.1f at %d" % [d[1], v], "drop", Vector3(d[0], d[1], 10), F, v, _drop(0.10, "Came down crooked")))
		out.append(_c("drop %.1f landed" % d[1], "drop", Vector3(d[0], d[1], 10), F, 5.5, _landing("Landed sideways", 0, 1.42)))
	for v: float in [5.0, 7.0]:
		out.append(_c("up bank %d" % v, "bank", Vector3(146, 0, 2), F, v, _when_up(0.8, "Board still turning")))
		out.append(_c("down bank %d" % v, "down", Vector3(146, 2.0, -24.0), -F, v, _when_up(-1.5, "Went over the nose")))
		out.append(_c("down steep %d" % v, "down", Vector3(160, 3.0, -22.0), -F, v, _when_up(-2.3, "Looped out of the manual")))
	out.append(_c("coping", "transition", Vector3(176, 2.3, -20.5), -F, 2.6, _when_past(-13.6, "Fell off the coping")))
	out.append(_c("drop in", "transition", Vector3(176, 2.3, -20.5), -F, 3.5, _when_up(-1.9, "Looped out of the manual")))
	out.append(_c("quarter air", "transition", Vector3(176, 0, 4), F, 8.5, _apex("Landed before the catch")))
	out.append(_c("quarter low", "transition", Vector3(176, 0, 4), F, 6.0, _when_up(0.9, "Board still turning")))
	for v: float in [5.6, 7.0, 9.0]:
		out.append(_c("wall %.1f" % v, "wall", Vector3(196, 0, 2), F, v, _ride()))
	for a: float in [-30.0, 30.0]:
		out.append(_c("wall slant %d" % a, "wall", Vector3(196 - 13.0 * tan(deg_to_rad(a)), 0, 2), F.rotated(Vector3.UP, deg_to_rad(-a)), 9.0, _into()))
	for v: float in [3.2, 5.0, 7.0]:
		out.append(_c("stairs %.1f" % v, "stairs", Vector3(217.5, 1.8, 8), F, v, _when_past(-0.25, "Fell down the stairs")))
	out.append(_c("stairs landed", "stairs", Vector3(217.5, 1.8, 8), F, 5.0, _landing("Came down on the stairs", 0, 0.9)))
	for w: Array in [["wood", 231.0], ["brick", 243.0], ["grass", 255.0], ["smooth", 267.0]]:
		out.append(_c("%s 7" % w[0], "ground", Vector3(w[1], 0.01, 24), F, 7.0, _landing("Landed sideways", -1)))
	out.append(_c("slow manual", "slow", flat, F, 2.5, _manual(1, "Looped out of the manual")))
	out.append(_c("slow nose", "slow", flat, F, 2.5, _manual(-1, "Went over the nose")))
	out.append(_c("slow flip", "slow", flat, F, 2.5, _late_flip()))
	out.append(_c("slow sideways", "slow", flat, F, 2.5, _landing("Landed sideways", 1)))
	# from as high as he gets
	for v: float in [4.0, 7.0]:
		out.append(_c("drop 4.5 at %d" % v, "drop", Vector3(280, 4.5, 10), F, v, _drop(0.10, "Came down crooked")))
	out.append(_c("quarter big air", "transition", Vector3(176, 0, 4), F, 9.7, _apex("Landed before the catch")))
	out.append(_c("drop 4.5 landed", "drop", Vector3(280, 4.5, 10), F, 6.0, _landing("Too far to flat", 0, 1.30)))
	# (other ground again: one fall on each says little, he may roll over it or slide)
	for w: Array in [["wood", 231.0], ["brick", 243.0], ["grass", 255.0], ["smooth", 267.0]]:
		out.append(_c("%s 7 manual" % w[0], "ground", Vector3(w[1], 0.01, 24), F, 7.0, _manual(1, "Looped out of the manual")))
		out.append(_c("%s 7 nose" % w[0], "ground", Vector3(w[1], 0.01, 24), F, 7.0, _manual(-1, "Went over the nose")))
		if w[0] == "grass":
			# (it slows him down so much that at seven he would step off)
			out[-1].speed = 9.5
			out[-2].speed = 9.5
		out.append(_c("%s 7 crooked" % w[0], "ground", Vector3(w[1], 0.01, 24), F, 7.0, _landing("Came down crooked", -1)))
	for k in out.size():
		out[k].id = k
	return out


static func _c(n: String, kind: String, at: Vector3, dir: Vector3, speed: float, go: Callable) -> Dictionary:
	return {"name": n, "kind": kind, "at": at, "dir": dir.normalized(), "speed": speed, "go": go}


static func _ride() -> Callable:
	return func(_sim: SkaterSim, _inp: SimInput, _m: Dictionary): pass


## Straight at something, and if it turns him aside he falls against it.
static func _into() -> Callable:
	return func(sim: SkaterSim, _inp: SimInput, m: Dictionary):
		if m.t > 0.4 and (sim.pos.z < -10.45 or sim.vel.normalized().dot(m.get("dir", sim.vel.normalized())) < 0.94):
			sim._bail("Hit the wall", Vector3(0, 0, -1))
		m.dir = m.get("dir", sim.vel.normalized())


static func _manual(which: int, why: String) -> Callable:
	return func(sim: SkaterSim, inp: SimInput, m: Dictionary):
		if m.t > 0.15 and m.t < 0.75 and which < 0:
			inp.y = 1.0
		inp.lock = m.t > 0.30
		if sim.manual != 0:
			m.man = float(m.get("man", 0.0)) + 1.0 / 120.0
			if m.man < 0.75:
				sim.bal = clampf(sim.bal, -0.3, 0.3)
			else:
				# he goes over, not all at once
				sim.bal = maxf(sim.bal, 0.3) + 2.2 / 120.0
				if sim.bal > 1.0:
					sim._bail(why)


static func _landing(why: String, turn: int, pop_at := 0.35) -> Callable:
	return func(sim: SkaterSim, inp: SimInput, m: Dictionary):
		if not m.get("been", false):
			inp.pop = m.t > pop_at and m.t < pop_at + 0.30
		if sim.state == SkaterSim.S.AIR:
			m.been = true
			inp.left = turn < 0 and sim.air_t > 0.03 and sim.air_t < 0.30
			inp.right = turn > 0 and sim.air_t > 0.03 and sim.air_t < 0.30
			if sim.air_t > 0.12 and sim.vel.y < -0.5 and sim.land_known and sim.land_t < 1.5 / 120.0:
				sim._bail(why)
		elif m.get("been", false) and sim.state == SkaterSim.S.RIDE:
			sim._bail(why)


static func _late_flip() -> Callable:
	return func(sim: SkaterSim, inp: SimInput, m: Dictionary):
		if not m.get("been", false):
			inp.pop = m.t > 0.35 and m.t < 0.70
		if sim.state == SkaterSim.S.AIR:
			m.been = true
			inp.flip = sim.vel.y < -0.6 and sim.air_t > 0.2
			if sim.flip_id != "" and sim.land_known and sim.land_t < 1.5 / 120.0:
				sim._bail("Board still turning")
		elif m.get("been", false) and sim.state == SkaterSim.S.RIDE:
			sim._bail("Landed before the catch")


static func _grind(side: float, z0: float, secs := 0.6) -> Callable:
	return func(sim: SkaterSim, inp: SimInput, m: Dictionary):
		if sim.state == SkaterSim.S.RIDE and not m.has("let"):
			inp.pop = m.t > 0.20
			if sim.pos.z - z0 < 0.43 * sim.vel.length():
				inp.pop = false
				m.let = m.t
		inp.lock = m.has("let") and m.t > float(m.let) + 0.10
		if sim.state == SkaterSim.S.GRIND:
			m.on = true
			if sim.grind_t > secs:
				sim.bal = signf(side) * maxf(absf(sim.bal), 0.4) + side * 2.5 / 120.0
				if absf(sim.bal) > 1.05:
					sim._bail("Fell off the rail")
		elif m.has("on") and m.t > 5.0:
			sim._bail("Fell off the rail")


static func _drop(after: float, why: String) -> Callable:
	return func(sim: SkaterSim, _inp: SimInput, _m: Dictionary):
		if sim.state == SkaterSim.S.AIR and sim.air_t > after:
			sim._bail(why)


## Up: the height is passed going up. Below zero: the height (of the number itself) is passed going down.
static func _when_up(y: float, why: String) -> Callable:
	return func(sim: SkaterSim, _inp: SimInput, m: Dictionary):
		if m.t < 0.15:
			return
		if (y > 0.0 and sim.pos.y > y) or (y < 0.0 and sim.pos.y < -y):
			sim._bail(why)


static func _when_past(z: float, why: String) -> Callable:
	return func(sim: SkaterSim, _inp: SimInput, _m: Dictionary):
		if (sim.vel.z < -0.1 and sim.pos.z < z) or (sim.vel.z > 0.1 and sim.pos.z > z):
			sim._bail(why)


static func _apex(why: String) -> Callable:
	return func(sim: SkaterSim, _inp: SimInput, _m: Dictionary):
		if sim.state == SkaterSim.S.AIR and sim.vel.y < 0.0:
			sim._bail(why)


# ---- staging and writing down -----------------------------------------------------------------------------------

## What touches what, and how fast it came: read once a tick, after everything else. And every picture as it was drawn.
class Probe extends Node:
	var lab: GDScript
	var session: Session
	var fall: Fall
	var hits: Array = []             # [time, part, speed it came at, impulse, where, normal's y]
	var touch := {}                  # part -> number of ticks on the world
	var pics: Array = []
	var each := Callable()
	var on := false
	var _v: Array = []
	var _w: Array = []
	var _c: Array = []
	var _dw := [Vector3.ZERO, Vector3.ZERO]
	var ticks := 0
	var rattles := 0                 # ticks in which hips or chest turned back what they had turned in the tick before

	func watch(s: Session) -> void:
		session = s
		fall = s.fall
		process_physics_priority = 1000
		process_priority = 1000
		for b in fall.bodies:
			b.max_contacts_reported = maxi(b.max_contacts_reported, 8)
		fall.board_body.max_contacts_reported = maxi(fall.board_body.max_contacts_reported, 8)
		_v.resize(Fall.N + 1)
		_w.resize(Fall.N + 1)
		_c.resize(Fall.N + 1)

	func begin() -> void:
		hits = []
		touch = {}
		pics = []
		_v.fill(Vector3.ZERO)
		_w.fill(Vector3.ZERO)
		_c.fill(Vector3.ZERO)
		_dw = [Vector3.ZERO, Vector3.ZERO]
		ticks = 0
		rattles = 0
		on = true

	func _physics_process(_dt: float) -> void:
		if not on or fall == null or not fall.active:
			return
		for i in Fall.N + 1:
			var b: RigidBody3D = fall.bodies[i] if i < Fall.N else fall.board_body
			if b.freeze:
				continue
			var st := PhysicsServer3D.body_get_direct_state(b.get_rid())
			if st == null:
				continue
			var came := 0.0
			var imp := 0.0
			var ny := 0.0
			for c in st.get_contact_count():
				if not st.get_contact_collider_object(c) is StaticBody3D:
					continue
				var n := st.get_contact_local_normal(c)
				var r: Vector3 = st.get_contact_local_position(c) - (_c[i] as Vector3)
				var v := -((_v[i] as Vector3) + (_w[i] as Vector3).cross(r)).dot(n)
				if v > came:
					came = v
					ny = n.y
				imp += st.get_contact_impulse(c).length()
			if st.get_contact_count() > 0 and imp > 0.0:
				touch[i] = int(touch.get(i, 0)) + 1
			if came > 0.4 and imp > 0.0:
				hits.append([session.sim.time, i, came, imp, b.global_position, ny])
			if i < 2 and not fall.rising and fall.walk == null:
				var d1 := b.angular_velocity - (_w[i] as Vector3)
				var d0: Vector3 = _dw[i]
				ticks += 1
				if d1.length() > 2.0 and d0.length() > 2.0 and d1.dot(d0) < -0.7 * d1.length() * d0.length():
					rattles += 1
				_dw[i] = d1
			_v[i] = b.linear_velocity
			_w[i] = b.angular_velocity
			_c[i] = b.global_position

	func _process(_dt: float) -> void:
		if not on:
			return
		pics.append(lab.look(session))
		if each.is_valid():
			each.call(session, pics.size())


static func open(holder: Node3D, seen := false) -> Dictionary:
	var st := Lot.new()
	st.seen = seen
	holder.add_child(st)
	await st.build()
	var s := Session.new()
	holder.add_child(s)
	s.setup(st, Hero.build())
	var pr := Probe.new()
	pr.lab = load("res://tests/t26_lab.gd")
	holder.add_child(pr)
	pr.watch(s)
	return {"stage": st, "session": s, "probe": pr}


static func _joint(s: Session, i: int) -> Vector3:
	return s.anim.global_transform * (s.anim.rig.g[i] as Transform3D).origin


static func _quat(s: Session, i: int) -> Quaternion:
	return (s.anim.global_transform.basis * (s.anim.rig.g[i] as Transform3D).basis).orthonormalized().get_rotation_quaternion()


static func _crown(s: Session) -> Vector3:
	var g: Transform3D = s.anim.rig.g[RiderRig.HEAD]
	var r: Transform3D = s.anim.rig.rest_g[RiderRig.HEAD]
	return s.anim.global_transform * (g * (r.basis.inverse() * CROWN))


static func _tip(s: Session, k: int) -> Vector3:
	var a := _joint(s, RiderRig.LLA if k == 0 else RiderRig.RLA)
	var b := _joint(s, RiderRig.LH if k == 0 else RiderRig.RH)
	return b + (b - a).normalized() * 0.09


## One picture: where everything is as drawn.
static func look(s: Session) -> Dictionary:
	var p := PackedVector3Array()
	var q: Array[Quaternion] = []
	for i in RiderRig.CORE.size():
		p.append(_joint(s, i))
		q.append(_quat(s, i))
	var apart := 0.0
	for i in RiderRig.CORE.size():
		var par: int = s.anim.rig.parent[i]
		if par >= 0:
			var rg := s.anim.rig
			apart = maxf(apart, (rg.g[i] as Transform3D).origin.distance_to((rg.g[par] as Transform3D) * ((rg.rest_g[par] as Transform3D).affine_inverse() * (rg.rest_g[i] as Transform3D).origin)))
	p.append(_crown(s))              # 22
	p.append(_tip(s, 0))             # 23
	p.append(_tip(s, 1))             # 24
	# (gathering is moving on purpose: "he pulls in his arms and legs, because there is no room to get up", fall.gd; what people's limbs do then is at `jerks` below. Without it the forearm of "drop 4.5 landed" is 1.5 degrees a picture, 1.0 asked, and "ledge 5.6" settles after 1.08 s)
	var f := {"t": s.sim.time, "acts": s.fall.active and float(s.fall.get("acting") if s.fall.get("acting") != null else 0.0) + float(s.fall.get("_gather") if s.fall.get("_gather") != null else 0.0) > 0.02, "p": p, "q": q, "board": s.anim.board.global_transform, "sim": s.sim.pos, "apart": apart, "active": s.fall.active, "rising": s.fall.active and (s.fall.rising or s.fall.walk != null), "vb": s.sim.vel}
	if OS.has_environment("T26_BOARD") and s.fall.active:
		f.bo = [snappedf(s.fall._touch[13], 0.01), s.fall._loose, (s.fall._off_u as Vector3).snapped(Vector3.ONE * 0.01), (s.fall._drawn_off as Vector3).snapped(Vector3.ONE * 0.01), (s.fall.board_body.linear_velocity as Vector3).snapped(Vector3.ONE * 0.1), (s.fall._off_limbs(s.anim.board.global_transform) as Vector3).snapped(Vector3.ONE * 0.001), s.fall._shown.distance_to(s.anim.board.global_position), s.fall._mode, s.fall._carry, s.fall._got.get("t", -1.0), s.fall._hop_t]
	if s.fall.active and s.fall.walk != null:
		f.walk = {"feet": s.fall.walk.feet.duplicate(true), "slip": s.fall.walk.slip, "short": s.fall.walk.short, "short_who": s.fall.walk.short_who, "mode": s.fall._mode, "at": s.fall.walk.at, "v": s.fall.walk.v, "carries": s.fall._carry > 0}
	if s.fall.active:
		f.v = [s.fall.bodies[0].linear_velocity, s.fall.bodies[1].linear_velocity, s.fall.bodies[0].angular_velocity, s.fall.bodies[1].angular_velocity]
		f.hard = s.fall.hard
		var r := s.fall.report()
		f.gap = r.gap
		f.ok = r.ok
		f.bv = s.fall.board_body.linear_velocity
		var pp := PackedVector3Array()
		for b in s.fall.bodies:
			pp.append(b.global_position)
		f.part = pp
	return f


## Plays one fall and gives back everything that was drawn from half a second before it until half a second after he rolls again.
## `pop_at`: so many seconds after the fall began he presses POP.
## A second to two and a half on from how a run begins, and each by ways of his own (which stance he stands in, which arms a jump has: with the first of
## them only, the hands are first in 70 % of the falls, with all of them in 85).
static func pose(s: Session, id: int, k: int) -> void:
	s.anim.vary(id + k)
	for i in 60 + (id * 37) % 90 + k * 12:
		s.anim.update(1.0 / 60.0, 1.0)


static func stage(lab: Dictionary, c: Dictionary, tree: SceneTree, most := 9.0, pop_at := -1.0, after := 30) -> Dictionary:
	var s: Session = lab.session
	var pr: Probe = lab.probe
	# (another throw of the same dice: so many times 0.7 mm to the side)
	var at: Vector3 = c.at + (c.dir as Vector3).cross(Vector3.UP) * 0.0007 * float(OS.get_environment("T26_THROW"))
	s.begin({"pos": [at.x, at.y, at.z], "dir": [c.dir.x, c.dir.y, c.dir.z], "speed": c.speed}, 9999.0)
	s.listening = false
	s.sim.rng.seed = 1000 + int(c.id)
	s.sim.water = c.get("water", [])
	s.sim.push_rest = 99.0
	s.sim.fell_at = Vector3(0, -999, 0)
	s.sim.fell_t = -99.0
	# (every fall from another pose, the same one every time: so long after the start in what he does with his arms, where he looks and how he stands; and with
	# T26_POSE from others)
	pose(s, int(c.id), int(OS.get_environment("T26_POSE")))
	var m := {"t": 0.0}
	s.ext = func(inp: SimInput, dt: float):
		m.t += dt
		inp.clear()
		if s.sim.state != SkaterSim.S.BAIL and not m.has("down"):
			c.go.call(s.sim, inp, m)
		if s.sim.state == SkaterSim.S.BAIL:
			m.down = float(m.get("down", 0.0)) + dt
			# (once, and a quarter of a second later once more)
			inp.pop = pop_at > 0.0 and (m.down > pop_at and m.down < pop_at + 0.1 or m.down > pop_at + 0.25 and m.down < pop_at + 0.35)
		elif m.has("down") and lab.has("hands"):
			# (what he does when he is on his board again: t26u)
			m.again = float(m.get("again", 0.0)) + dt
			(lab.hands as Callable).call(inp, float(m.again))
	var note := {}
	var hear := func(e: Dictionary):
		if e.e == "bail" and not note.has("bail"):
			note.bail = e.duplicate()
		elif e.e == "respawn" and not note.has("up"):
			note.up = e.duplicate()
			# (put on his board, with a cut or, since round 6, without: t26u looks at that. Not by a step on to it)
			note.cut = s.since_put < 0.02
			note.a_cut = s.since_cut < 0.02
			note.chain = s.fall.left_on.has("chain")
			note.why_not = s.fall.why_not
			note.up_at = s.sim.pos
			# (is there room to roll the way he looks?)
			if not pr.pics.is_empty():
				var ch := _flat((pr.pics[-1].q[RiderRig.UCHEST] as Quaternion) * (body_axes(s.anim.rig).chest as Vector3))
				if ch.length() > 0.3:
					note.tight = s.sim._room(s.sim.pos, ch.normalized().rotated(Vector3.UP, 0.66 if s.sim.left_foot_front() else -0.66), 3.8) < 3.8
	s.happened.connect(hear)
	var met: Array = []
	var told_: Array = []
	# (with how he goes at that moment, and whether he is on foot)
	var told := func(v: float, part: int, what: String): told_.append([s.sim.time, v, part, what, maxf(s.fall.bodies[0].linear_velocity.length(), s.fall.bodies[1].linear_velocity.length()), s.fall.walk != null])
	var feel := func(e: Dictionary):
		met.append(e.duplicate())
		told.call(float(e.v), int(e.part), "contact")
	var thud := func(v: float, _at: Vector3, part: int): told.call(v, part, "thud")
	s.fall.thud.connect(thud)
	if s.fall.has_signal("contact"):
		s.fall.connect("contact", feel)
	pr.begin()
	s.sound.played.clear()
	var got := 0
	for i in int((most + 8.0) * 60.0):
		await tree.process_frame
		if not note.has("bail"):
			if m.t > 6.0:
				break
			continue
		if note.has("up"):
			got += 1
			if got > after:
				break
		elif s.sim.time - float(note.bail.t) > most:
			break
	s.happened.disconnect(hear)
	s.fall.thud.disconnect(thud)
	if s.fall.has_signal("contact"):
		s.fall.disconnect("contact", feel)
	s.ext = Callable()
	pr.on = false
	var rec := {"case": c, "before": [], "frames": [], "after": [], "note": note, "contacts": met, "told": told_, "hits": pr.hits.duplicate(), "played": s.sound.played.duplicate(true), "touch": pr.touch.duplicate(), "rattle": pr.rattles / maxf(1.0, pr.ticks), "knee_ax": knee_axes(s.anim.rig), "ax": body_axes(s.anim.rig)}
	var part := 0
	for f: Dictionary in pr.pics:
		if part == 0 and f.active:
			part = 1
		elif part == 1 and not f.active:
			part = 2
		var into: Array = [rec.before, rec.frames, rec.after][part]
		into.append(f)
	if rec.before.size() > 40:
		rec.before = rec.before.slice(rec.before.size() - 40)
	return rec


# ---- what is asked ------------------------------------------------------------------------------------------------

static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


static func _angle(a: Vector3, b: Vector3, c: Vector3) -> float:
	return rad_to_deg((a - b).angle_to(c - b))


static func _trunk_speed(f: Dictionary) -> float:
	var a: Vector3 = f.v[0]
	var b: Vector3 = f.v[1]
	return maxf(a.length(), b.length())


static func _pt(f: Dictionary, i: int) -> Vector3:
	return f.p[i]


static func _q(f: Dictionary, i: int) -> Quaternion:
	return f.q[i]


## Where in each recording of a fall the blow is, in seconds (measured from the recordings by test_where_the_blow_is).
const HIT_AT := {"bail_01.wav": 0.338, "bail_02.wav": 0.098, "bail_03.wav": 0.042, "board_tumble_03.wav": 0.282, "board_tumble_06.wav": 0.052, "board_tumble_08.wav": 0.134}


static func part_kind(i: int) -> String:
	match i:
		-1:
			return "slide"
		Fall.PELVIS, Fall.CHEST:
			return "trunk"
		Fall.HEAD:
			return "head"
		Fall.LUA, Fall.RUA:
			return "shoulder"
		Fall.LLA, Fall.RLA:
			return "hand"
		Fall.LUL, Fall.RUL, Fall.LLL, Fall.RLL:
			return "knee"
		Fall.LFT, Fall.RFT:
			return "foot"
	return "board"


## The numbers of one fall.
static func measure(rec: Dictionary, wq: WorldQuery) -> Dictionary:
	var fr: Array = rec.frames
	var out := {"name": rec.case.name, "kind": rec.case.kind, "id": rec.case.id}
	if fr.size() < 5 or not rec.note.has("bail"):
		out.fell = false
		return out
	out.fell = true
	out.why = rec.note.bail.why
	var e: Dictionary = rec.note.bail
	var t0: float = e.t
	var v0: Vector3 = e.vel
	out.v0 = _flat(v0).length()
	out.vy0 = v0.y
	var dir := _flat(v0).normalized() if out.v0 > 0.3 else F
	# --- rest: trunk slow for a while, or he is getting up already (a stop of a sixth of a second in the middle of a fall is no rest: who
	# slides or falls on from there, as fast as a man walks, has not come to lie yet)
	var rest := fr.size() - 1
	var calm := 0
	var on_again := 0
	var rise := -1
	for i in fr.size():
		if fr[i].rising:
			rise = i
			break
	var end := rise if rise >= 0 else fr.size()
	for i in end:
		var tsp := _trunk_speed(fr[i])
		on_again = on_again + 1 if tsp > 1.0 else 0
		if calm >= 9:
			if on_again < 3:
				continue
			calm = 0
		calm = calm + 1 if tsp < 0.40 else 0
		rest = i - 8 if calm >= 9 else i
	out.walked = fr[0].has("walk")                 # he has not fallen: he has stepped off
	# (or gets up out of the slide)
	out.rested = calm >= 9 or rise >= 0
	out.rattle = rec.rattle
	out.rest_t = fr[rest].t - t0
	out.rise_t = fr[rise].t - t0 if rise >= 0 else -1.0
	out.lie = out.rise_t - out.rest_t if rise >= 0 else -1.0
	out.hard = fr[rise].get("hard", -1.0) if rise >= 0 else -1.0
	out.down_t = fr[-1].t - t0
	var p0 := _pt(fr[0], RiderRig.HIPS)
	var p1 := _pt(fr[rest], RiderRig.HIPS)
	out.dist = _flat(p1 - p0).length()
	out.along = _flat(p1 - p0).dot(dir)
	out.down = p0.y - p1.y
	out.end_y = p1.y
	# --- tumbling
	var spun := 0.0
	var over := -9.0
	var up_side := -9.0
	for i in range(1, rest + 1):
		spun += rad_to_deg(_q(fr[i], RiderRig.UCHEST).angle_to(_q(fr[i - 1], RiderRig.UCHEST)))
		var p: PackedVector3Array = fr[i].p
		over = maxf(over, minf(p[RiderRig.LF].y, p[RiderRig.RF].y) - p[22].y)
		up_side = maxf(up_side, maxf(p[RiderRig.LF].y, p[RiderRig.RF].y) - p[RiderRig.HIPS].y)
	out.spun = spun
	out.over = over                  # the lower foot above the crown of the head
	out.foot_up = up_side            # the higher foot above the hips
	# --- first contacts
	var first := {}
	var head_v := 0.0
	var trunk_v := 0.0
	var all_slams: Array = []
	# (what is a slam on stone is none in grass: the sound's own number)
	var slam := 1.5
	if String(rec.case.name).begins_with("grass"):
		slam += float((load("res://src/audio/skate_sound.gd") as GDScript).get_script_constant_map().get("SOFT_BY", 0.0))
	for h: Array in rec.hits:
		var k := part_kind(int(h[1]))
		if k == "trunk":
			trunk_v = maxf(trunk_v, h[2])
		if k == "head":
			head_v = maxf(head_v, h[2])
		var ht := snappedf(h[0] - t0, 0.001)
		var hv := snappedf(h[2], 0.01)
		if not first.has(k):
			first[k] = [ht, hv]
		if k in ["trunk", "shoulder", "knee"] and hv > slam:
			all_slams.append([ht, hv, k])
			if not first.has("hard"):
				first.hard = [ht, hv, k]
		if k == "board" and hv > 1.2 and not first.has("board_hard"):
			first.board_hard = [ht, hv]
		if k in ["trunk", "shoulder", "knee", "head", "hand"] and not first.has("body"):
			first.body = [ht, hv, k]
	out.first = first
	# what the fall tells of it (Fall.contact): the first hard blow, how far off in time and speed; and how many contacts in all
	out.contacts = rec.contacts.size()
	# what is told of it that cannot be: a part that meets something while he is on foot and is no step, and one that does so faster than he goes himself
	var lies_ := []
	for tl: Array in rec.told:
		if int(tl[2]) < 0 or int(tl[2]) == 13:
			continue
		if bool(tl[5]) and not (int(tl[2]) in [9, 12] and float(tl[1]) <= 2.2):
			lies_.append("%s of part %d at %.1f m/s on foot (%.2f)" % [tl[3], tl[2], tl[1], float(tl[0]) - t0])
		else:
			# (his own speed: the most his trunk did in the quarter of a second before the limb was stopped, and what that part would have done if he were stiff:
			# hips and chest go and turn, and a foot is a metre off the one, a hand half a metre off the other. `told_rough`: against the trunk's speed and its turning
			# 0.35 m off it, as it was counted until Nov 27, 22:00)
			var own: float = maxf(float(tl[4]), out.v0 if float(tl[0]) - t0 < 0.05 else 0.0)
			var rough := own
			var b_ := 0 if int(tl[2]) == 0 or int(tl[2]) >= 7 else 1
			for i in range(1, fr.size()):
				if float(fr[i].t) > float(tl[0]) - 0.25 and float(fr[i].t) <= float(tl[0]) + 0.01 and fr[i].has("part"):
					rough = maxf(rough, _trunk_speed(fr[i]) + 0.35 * _q(fr[i], RiderRig.UCHEST).angle_to(_q(fr[i - 1], RiderRig.UCHEST)) / DT)
					var r_: Vector3 = fr[i].part[int(tl[2])] - fr[i].part[b_]
					own = maxf(own, maxf(_trunk_speed(fr[i]), ((fr[i].v[b_] as Vector3) + (fr[i].v[b_ + 2] as Vector3).cross(r_)).length()))
			if float(tl[1]) > rough + 3.0:
				out.told_rough = int(out.get("told_rough", 0)) + 1
			if float(tl[1]) > own + 3.0:
				lies_.append("%s of part %d at %.1f m/s, he goes %.1f (%.2f)" % [tl[3], tl[2], tl[1], own, float(tl[0]) - t0])
	out.told_wrong = lies_
	if first.has("hard"):
		# (two of that kind may be down in the same two ticks, hips and chest: the harder of them)
		var hardest: float = first.hard[1]
		for h: Array in rec.hits:
			if part_kind(int(h[1])) == first.hard[2] and absf(float(h[0]) - t0 - float(first.hard[0])) < 0.018:
				hardest = maxf(hardest, h[2])
		for ct: Dictionary in rec.contacts:
			# (of those of that kind within two ticks the hardest says how hard it was told to be: he has two shoulders. When it was told is asked of the one that is
			# told first: in all seven falls of Nov 30 that were 16.3 to 17.0 ms "late" (flat 6 nose, flat 8 crooked, drop 2.2 landed, wall 5.6, stairs landed, wood 7,
			# drop 4.5 landed; `_dbg94`: hits against what is told) the first hard blow itself had been told in the tick it came, and it was the harder one
			# two ticks after it, of the other knee or shoulder, that was taken for it)
			var late_ := float(ct.t) - t0 - float(first.hard[0])
			var v_ := float(ct.v) / hardest
			if part_kind(int(ct.part)) == first.hard[2] and absf(late_) < 0.018:
				if absf(late_) < absf(float(out.get("contact_late", 9.0))):
					out.contact_late = late_
				if v_ > float(out.get("contact_v", 0.0)):
					out.contact_v = v_
	out.head_v = head_v
	out.trunk_v = trunk_v
	out.slams = all_slams.slice(0, 12)
	# the hands before the trunk: by how much (positive: hands first)
	if first.has("trunk") and first.has("hand"):
		out.hand_lead = float(first.trunk[0]) - float(first.hand[0])
	# was he reaching: how much nearer to what he comes down on is the nearer hand than the trunk, 0.10 s before the trunk is on it
	if first.has("trunk"):
		var when: float = first.trunk[0]
		for f: Dictionary in fr:
			if float(f.t) - t0 >= when - 0.10:
				var tr := minf(_above(wq, _pt(f, RiderRig.HIPS)), _above(wq, _pt(f, RiderRig.UCHEST)))
				out.reach = tr - minf(_above(wq, _pt(f, 23)), _above(wq, _pt(f, 24)))
				break
	# --- a try to save it: how far the hands go about the chest in the first third of a second, before anything of him but the feet is down
	var tried := 0.0
	var body_t: float = float(first.body[0]) if first.has("body") else 9.0
	for k in 2:
		var h := RiderRig.LH if k == 0 else RiderRig.RH
		var sum := 0.0
		for i in range(1, end):
			if float(fr[i].t) - t0 > minf(0.35, body_t):
				break
			var a0 := _q(fr[i - 1], RiderRig.UCHEST).inverse() * (_pt(fr[i - 1], h) - _pt(fr[i - 1], RiderRig.UCHEST))
			var a1 := _q(fr[i], RiderRig.UCHEST).inverse() * (_pt(fr[i], h) - _pt(fr[i], RiderRig.UCHEST))
			sum += a0.distance_to(a1)
		tried = maxf(tried, sum)
	out.tried = tried
	out.try_time = minf(0.35, body_t)
	# --- the elbow gives when the hand is down: how much further it is bent within a fifth of a second
	if first.has("hand"):
		var ht: float = first.hand[0]
		var give := 0.0
		for k in 2:
			var a: int = RiderRig.LUA if k == 0 else RiderRig.RUA
			var b: int = RiderRig.LLA if k == 0 else RiderRig.RLA
			var c: int = RiderRig.LH if k == 0 else RiderRig.RH
			var most := -1.0
			for i in end:
				var dt: float = float(fr[i].t) - t0 - ht
				if dt < -0.02:
					continue
				if dt > 0.22:
					break
				var now := _angle(_pt(fr[i], a), _pt(fr[i], b), _pt(fr[i], c))
				most = maxf(most, now)
				give = maxf(give, most - now)
		out.give = give
	# --- arms up while the rest has stopped
	var flag := 0
	var flag_up := 0
	var flag_air := 0
	for i in end:
		if i == 0 or _trunk_speed(fr[i]) > 0.5:
			continue
		for k in 2:
			var h := RiderRig.LH if k == 0 else RiderRig.RH
			var hp := _pt(fr[i], h)
			var top := maxf(_pt(fr[i], RiderRig.LUA).y, _pt(fr[i], RiderRig.RUA).y)
			var rel := ((hp - _pt(fr[i - 1], h)) - (_pt(fr[i], RiderRig.UCHEST) - _pt(fr[i - 1], RiderRig.UCHEST))) / DT
			# (a hand that lies on a bank above its shoulder is not in the air)
			if hp.y > top + 0.05 and _above(wq, hp) > 0.10:
				flag_up += 1
				# (a hand on its way to what hurts is no flag: one that does not move is)
				if rel.length() < (0.2 if bool(fr[i].acts) else 0.5):
					flag += 1
					var on_him := 9.0
					# (his trunk, a thigh, his head, the other arm: an elbow is held with the other hand)
					for b: Array in [[RiderRig.HIPS, RiderRig.UCHEST], [RiderRig.LUL, RiderRig.LLL], [RiderRig.RUL, RiderRig.RLL], [RiderRig.UCHEST, RiderRig.HEAD],
							[RiderRig.RUA, RiderRig.RLA] if k == 0 else [RiderRig.LUA, RiderRig.LLA], [RiderRig.RLA, RiderRig.RH] if k == 0 else [RiderRig.LLA, RiderRig.LH]]:
						on_him = minf(on_him, Geometry3D.get_closest_point_to_segment(hp, _pt(fr[i], b[0]), _pt(fr[i], b[1])).distance_to(hp))
					if on_him > 0.21:
						flag_air += 1
						var hl := _q(fr[i], RiderRig.UCHEST) * Quaternion.IDENTITY
						var lo := (hl * (rec.ax.frame as Quaternion)).inverse() * (hp - _pt(fr[i], RiderRig.UCHEST))
						var el := (hl * (rec.ax.frame as Quaternion)).inverse() * (_pt(fr[i], RiderRig.LLA if k == 0 else RiderRig.RLA) - _pt(fr[i], RiderRig.UCHEST))
						out.flag_who = "%s %.2f..%.2f %s hand %s elbow %s up %s" % ["L" if k == 0 else "R", float(out.get("flag_t", float(fr[i].t) - t0)), float(fr[i].t) - t0, "acts" if bool(fr[i].acts) else "", lo.snapped(Vector3.ONE * 0.01), el.snapped(Vector3.ONE * 0.01), ((hl * (rec.ax.frame as Quaternion)).inverse() * Vector3.UP).snapped(Vector3.ONE * 0.01)]
						out.flag_t = out.get("flag_t", float(fr[i].t) - t0)
	out.flag = flag * DT
	out.flag_up = flag_up * DT
	out.flag_air = flag_air * DT     # ... and it does not lie on himself
	# ... and while the whole of him slides or lies: hips and chest down on something, a hand high over both shoulders and going with the chest
	var held := 0
	for i in range(1, end):
		if _above(wq, _pt(fr[i], RiderRig.HIPS)) > 0.30 or _above(wq, _pt(fr[i], RiderRig.UCHEST)) > 0.30:
			continue
		var up := false
		for k in 2:
			var h := RiderRig.LH if k == 0 else RiderRig.RH
			var top := maxf(_pt(fr[i], RiderRig.LUA).y, _pt(fr[i], RiderRig.RUA).y)
			var rel := ((_pt(fr[i], h) - _pt(fr[i - 1], h)) - (_pt(fr[i], RiderRig.UCHEST) - _pt(fr[i - 1], RiderRig.UCHEST))) / DT
			up = up or (_pt(fr[i], h).y > top + 0.20 and rel.length() < 0.6)
		held += int(up)
	out.flag_lie = held * DT
	# --- how he lies: highest hand and foot above the lower of hips and chest, at rest
	if rest < end:
		var r: Dictionary = fr[mini(rest + 12, end - 1)]
		var base := minf(_pt(r, RiderRig.UCHEST).y, _pt(r, RiderRig.HIPS).y)
		out.hand_high = maxf(_pt(r, RiderRig.LH).y, _pt(r, RiderRig.RH).y) - base
		var hi: int = RiderRig.LH if _pt(r, RiderRig.LH).y > _pt(r, RiderRig.RH).y else RiderRig.RH
		var fq := _q(r, RiderRig.UCHEST) * (rec.ax.frame as Quaternion)
		out.hand_high_who = "%s at %.2f %s hand %s up %s hips %.2f chest %.2f over" % [RiderRig.CORE[hi], float(r.t) - t0, "acts" if bool(r.acts) else "", (fq.inverse() * (_pt(r, hi) - _pt(r, RiderRig.UCHEST))).snapped(Vector3.ONE * 0.01), (fq.inverse() * Vector3.UP).snapped(Vector3.ONE * 0.01), _above(wq, _pt(r, RiderRig.HIPS)), _above(wq, _pt(r, RiderRig.UCHEST))]
		out.foot_high = maxf(_pt(r, RiderRig.LF).y, _pt(r, RiderRig.RF).y) - base
	# --- joints: knees and elbows as drawn
	var knee := 999.0
	var snap := 0.0
	var snap_who := ""
	for i in end:
		for k in 4:
			var a: int = [RiderRig.LUL, RiderRig.RUL, RiderRig.LUA, RiderRig.RUA][k]
			var b: int = [RiderRig.LLL, RiderRig.RLL, RiderRig.LLA, RiderRig.RLA][k]
			var c: int = [RiderRig.LF, RiderRig.RF, RiderRig.LH, RiderRig.RH][k]
			var now := _angle(_pt(fr[i], a), _pt(fr[i], b), _pt(fr[i], c))
			if k < 2:
				# positive: the way a knee bends
				var sh_ := _pt(fr[i], c) - _pt(fr[i], b)
				var th := _pt(fr[i], b) - _pt(fr[i], a)
				var ax: Vector3 = (_q(fr[i], a) * (rec.knee_ax[k] as Vector3)).normalized()
				knee = minf(knee, rad_to_deg(th.signed_angle_to(sh_, ax)))
			if i > 0:
				var was := _angle(_pt(fr[i - 1], a), _pt(fr[i - 1], b), _pt(fr[i - 1], c))
				if now > 168.0 and now - was > snap:
					snap = now - was
					snap_who = "knee" if k < 2 else "elbow"
	# ... and the thighs: how far out to the side of the hips the wider of them stands (degrees)
	var split := 0.0
	var split_rest := 0.0
	for i in end:
		var left := (_pt(fr[i], RiderRig.LUL) - _pt(fr[i], RiderRig.RUL)).normalized()
		var wide := maxf(asin(clampf((_pt(fr[i], RiderRig.LLL) - _pt(fr[i], RiderRig.LUL)).normalized().dot(left), -1.0, 1.0)), asin(clampf((_pt(fr[i], RiderRig.RLL) - _pt(fr[i], RiderRig.RUL)).normalized().dot(-left), -1.0, 1.0)))
		split = maxf(split, rad_to_deg(wide))
		if i >= rest:
			split_rest = maxf(split_rest, rad_to_deg(wide))
	out.split = split
	out.split_rest = split_rest
	out.knee = knee
	out.snap = snap
	out.snap_who = snap_who
	# --- at rest: first every limb comes down too (how long after the trunk has stopped), and from then on nothing moves again
	var turns := PackedFloat32Array()
	var turner := PackedInt32Array()
	turns.resize(end)
	turner.resize(end)
	# (what he moves on purpose is a twitch if it turns faster than people's limbs do as they get up, or back and forth from one picture to
	# the next: in four get-ups that were tracked, tools/falls/real.py, an upper arm turns 1.2 degrees in a sixtieth of a second in the
	# middle and more than 7.9 in one of a hundred, so "1.0 at most" is asked of one who lies there only, not of one who does something)
	var jerks := PackedFloat32Array()
	var jerker := PackedInt32Array()
	jerks.resize(end)
	jerker.resize(end)
	for i in range(rest + 1, end):
		for b in RiderRig.CORE.size():
			var a := rad_to_deg(_q(fr[i], b).angle_to(_q(fr[i - 1], b)))
			if a > turns[i]:
				turns[i] = a
				turner[i] = b
			if i >= rest + 2:
				var w1 := RiderAnimator._log((_q(fr[i], b) * _q(fr[i - 1], b).inverse()).normalized())
				var w0 := RiderAnimator._log((_q(fr[i - 1], b) * _q(fr[i - 2], b).inverse()).normalized())
				var j := maxf(rad_to_deg(w1.length()) - 7.0, rad_to_deg(minf(w1.length(), w0.length())) if w1.dot(w0) < 0.0 else 0.0)
				if j > jerks[i]:
					jerks[i] = j
					jerker[i] = b
	var quiet := end
	var calm_n := 0
	for i in range(rest + 1, end):
		calm_n = calm_n + 1 if turns[i] <= 1.0 or bool(fr[i].acts) and jerks[i] <= 1.0 else 0
		if calm_n >= 6:
			quiet = i - 5
			break
	var twitch := 0.0
	var twitch_who := ""
	for i in range(quiet, end):
		var tw: float = minf(turns[i], jerks[i]) if bool(fr[i].acts) else turns[i]
		if tw > twitch:
			twitch = tw
			twitch_who = RiderRig.CORE[turner[i] if not bool(fr[i].acts) else jerker[i]]
	_alive(rec, wq, out, rest, end, rise, t0)
	_limbs(rec, wq, out, end, t0)
	_slam(rec, wq, out, rest, rise, t0)
	out.settle = (quiet - rest) * DT
	out.twitch = twitch
	out.twitch_who = twitch_who
	var late := 0.0
	for i in range(rest + 15, end):
		late = maxf(late, turns[i])
	out.late_turn = late
	# --- joints apart, parts in the ground as drawn
	var gap := 0.0
	var apart := 0.0
	var deep := 0.0
	var deep_who := ""
	var deep_t := 0.0
	var deep_n := 0
	var deep_rise := 0.0
	var deep_rise_who := ""
	for i in fr.size():
		gap = maxf(gap, fr[i].gap)
		apart = maxf(apart, fr[i].apart)
		var worst := 0.0
		for pt: Array in PARTS:
			var a := _pt(fr[i], pt[1])
			var b := _pt(fr[i], pt[2]) if pt[2] >= 0 else _pt(fr[i], 22)
			if pt[2] < 0:
				a = a.lerp(b, 0.45)
				b = a
			for u: float in ([0.0, 0.5, 1.0] if a != b else [0.0]):
				var d := _in_ground(wq, a.lerp(b, u), pt[3])
				if d > worst:
					worst = d
					if i < end and d > deep:
						deep = d
						deep_who = pt[0]
						deep_t = fr[i].t - t0
					if i >= end and d > deep_rise:
						deep_rise = d
						deep_rise_who = "%s@%.2f%s" % [pt[0], fr[i].t - t0, " on foot" if fr[i].has("walk") else ""]
		if worst > 0.02 and i < end:
			deep_n += 1
	out.gap = gap
	out.apart = apart                # ... as drawn: a bone's end from where the next begins
	out.deep = deep
	out.deep_who = deep_who
	out.deep_t = deep_t
	out.deep_n = deep_n
	out.deep_rise = deep_rise
	out.deep_rise_who = deep_rise_who
	# --- the start: the last pictures skating, the first two falling
	if rec.before.size() >= 3:
		var b0: Dictionary = rec.before[-2]
		var b1: Dictionary = rec.before[-1]
		var jp := 0.0
		var jv := 0.0
		var jq := 0.0
		var who := ""
		var who_v := ""
		var jt := 0.0
		var h1 := maxf(float(b1.t) - float(b0.t), 1e-4)
		var h2 := maxf(float(fr[0].t) - float(b1.t), 1e-4)
		var h3 := maxf(float(fr[1].t) - float(fr[0].t), 1e-4)
		# (a leg whose shin runs into something that stands in its way in that very picture cannot be where it was going: that would be on
		# the other side of it, or in it)
		out.start_met = [false, false]
		for s in 2:
			var ends := [RiderRig.LLL, RiderRig.LF] if s == 0 else [RiderRig.RLL, RiderRig.RF]
			var a0 := _pt(b1, ends[0])
			var a1 := _pt(b1, ends[1])
			var g0 := (a0 - _pt(b0, ends[0])) / h1 * h2
			var g1 := (a1 - _pt(b0, ends[1])) / h1 * h2
			for j in 11:
				var a := a0.lerp(a1, j * 0.1)
				var g := g0.lerp(g1, j * 0.1)
				if g.length() > 0.02 and wq.ray(a - g.normalized() * 0.09, a + g * (1.0 + 0.05 / g.length())) and absf(wq.hit_n.y) < 0.95:
					out.start_met[s] = true
			# (nor can a foot that comes down on the board in it, as in the catch of a flip: in the deck)
			var bi := (fr[0].board as Transform3D).affine_inverse()
			for k: int in ([RiderRig.LF, RiderRig.LT] if s == 0 else [RiderRig.RF, RiderRig.RT]):
				var deck_ := bi * (_pt(b1, k) + (_pt(b1, k) - _pt(b0, k)) / h1 * h2)
				var was := bi * _pt(b1, k)
				if absf(deck_.x) < 0.17 and absf(deck_.z) < 0.50 and deck_.y < was.y and deck_.y < (0.14 if k == RiderRig.LT or k == RiderRig.RT else 0.19):
					out.start_met[s] = true
		for k in RiderRig.CORE.size():
			if k in [RiderRig.LLL, RiderRig.LF, RiderRig.LT] and out.start_met[0] or k in [RiderRig.RLL, RiderRig.RF, RiderRig.RT] and out.start_met[1]:
				continue
			var vv := (_pt(b1, k) - _pt(b0, k)) / h1
			var miss := (_pt(fr[0], k) - (_pt(b1, k) + vv * h2)).length()
			if miss > jp:
				jp = miss
				who = RiderRig.CORE[k]
			var dv := ((_pt(fr[1], k) - _pt(fr[0], k)) / h3 - vv).length()
			if dv > jv:
				jv = dv
				who_v = RiderRig.CORE[k]
			if k <= RiderRig.HEAD:
				jt = maxf(jt, dv)
			jq = maxf(jq, rad_to_deg(_q(fr[0], k).angle_to(_q(b1, k))))
		# (the board too is where it was going; what stands in its way stops it)
		var bo := (b1.board as Transform3D).origin
		var bg := (bo - (b0.board as Transform3D).origin) / h1 * h2
		out.start_b = ((fr[0].board as Transform3D).origin - (bo + bg)).length()
		out.start_b_met = bg.length() > 0.01 and (wq.ray(bo + Vector3.UP * 0.11, bo + Vector3.UP * 0.11 + bg.normalized() * (bg.length() + 0.45)) or wq.ray(bo + Vector3.UP * 0.05, bo + Vector3.UP * 0.05 + bg.normalized() * (bg.length() + 0.45)))
		# ... and how far it jumps out of its way in one of the next four pictures
		out.start_bj = 0.0
		for i in range(1, mini(5, fr.size())):
			var o2 := bo if i == 1 else (fr[i - 2].board as Transform3D).origin
			out.start_bj = maxf(out.start_bj, ((fr[i].board as Transform3D).origin - 2.0 * (fr[i - 1].board as Transform3D).origin + o2).length())
		out.start_p = jp
		out.start_who = who
		out.start_v = jv
		out.start_v_who = who_v
		out.start_vt = jt
		out.start_q = jq
	# --- getting up
	if rise >= 0:
		var sit := -1.0
		var sit0 := -1.0
		var stand := -1.0
		var turn := 0.0
		var turn_who := ""
		for i in range(rise, fr.size()):
			var p: PackedVector3Array = fr[i].p
			var up := (p[RiderRig.UCHEST] - p[RiderRig.HIPS]).normalized().y
			# (who sits up does that lying where he lies; that the trunk of one who is on his feet comes upright as he walks off is something else)
			if sit0 < 0.0 and up > 0.30 and not fr[i].has("walk"):
				sit0 = fr[i].t - fr[rise].t
			if sit < 0.0 and up > 0.75 and not fr[i].has("walk"):
				sit = fr[i].t - fr[rise].t
			if stand < 0.0 and p[RiderRig.HIPS].y - minf(p[RiderRig.LF].y, p[RiderRig.RF].y) > 0.62 and up > 0.6:
				stand = fr[i].t - fr[rise].t
			if i > rise:
				for k in RiderRig.CORE.size():
					var a := rad_to_deg(_q(fr[i], k).angle_to(_q(fr[i - 1], k)))
					if a > turn:
						turn = a
						turn_who = RiderRig.CORE[k]
		out.sit = sit                  # from the first movement until the trunk is up
		out.sit0 = sit0
		out.stand = stand
		out.rise_turn = turn
		out.rise_turn_who = turn_who
		out.rise_len = fr[-1].t - fr[rise].t
		# how fast the trunk came up: the quickest tenth of a second of it, degrees a second
		var quick := 0.0
		for i in range(rise + 6, fr.size()):
			var a1 := (_pt(fr[i], RiderRig.UCHEST) - _pt(fr[i], RiderRig.HIPS)).normalized()
			var a0 := (_pt(fr[i - 6], RiderRig.UCHEST) - _pt(fr[i - 6], RiderRig.HIPS)).normalized()
			if rad_to_deg(a1.angle_to(a0)) / 0.1 > quick:
				quick = rad_to_deg(a1.angle_to(a0)) / 0.1
				out.quick_at = "%.2f%s" % [float(fr[i].t) - float(fr[rise].t), " on foot" if fr[i].has("walk") else ""]
		out.rise_quick = quick
	# --- back on the board
	if rec.note.has("up") and rec.after.size() > 0:
		var last: Dictionary = fr[-1]
		var ua: Vector3 = rec.note.up_at
		var bo: Transform3D = last.board
		var ls: Vector3 = last.sim
		out.back = _flat(ua - _pt(last, RiderRig.HIPS)).length()
		out.back_board = _flat(ua - bo.origin).length()
		out.far = rec.note.up.far
		out.sim_off = _flat(ls - _pt(last, RiderRig.HIPS)).length()
		out.blocked = not wq_free(wq, _pt(last, RiderRig.HIPS))
		out.hops = fr[-1].has("walk") and not bool(rec.note.get("cut", true))
		# (cut in the middle of the step on to it, or with his board in his hand)
		out.cut_off = fr[-1].has("walk") and bool(rec.note.get("cut", false)) and String(fr[-1].walk.mode) in ["go", "fetch", "pick"] and (_puts_on(fr[-1].walk) or bool(fr[-1].walk.get("carries", false)))
		out.why_not = rec.note.get("why_not", "")
		if out.hops:
			_hop(rec, out)
	if out.walked:
		_stepped_off(rec, wq, out, t0)
	_board_in(rec, out, t0)
	_got_up(rec, wq, out, rise)
	# --- palms: getting up, a hand that stays where it is, low, while the hips are low too, carries him: on the ground (a wrist is 5.5 cm over
	# what its palm lies on), not over it
	var bears := 0
	var hovers := 0
	var run_h := [0, 0]
	out.hover = 0
	for i in range(1, fr.size()):
		if not bool(fr[i].rising) or fr[i].has("walk") or not bool(fr[i - 1].rising) or rise < 0 or float(fr[i].t) - float(fr[rise].t) < 0.5 or _above(wq, _pt(fr[i], RiderRig.HIPS)) > 0.50:
			run_h = [0, 0]
			continue
		for k in 2:
			var h: int = RiderRig.LH if k == 0 else RiderRig.RH
			var y := _above(wq, _pt(fr[i], h))
			var slow: bool = (_pt(fr[i], h) - _pt(fr[i - 1], h)).length() / DT < 0.30
			if slow and y < 0.19:
				bears += 1
				run_h[k] = int(run_h[k]) + 1 if y > 0.075 else 0
				hovers += int(y > 0.075)
				out.hover = maxi(out.hover, run_h[k])
			else:
				run_h[k] = 0
	out.bears = bears
	out.hovers = hovers
	# --- the board while he lies and gets up (when he has gone to it, it is under him)
	var lies := fr.size() - 1
	for i in fr.size():
		if fr[i].has("walk") and not out.walked:
			lies = maxi(0, i - 1)
			break
	out.walk_t = float(fr[-1].t) - float(fr[lies].t)
	var bx: Transform3D = fr[lies].board
	var bx0: Transform3D = fr[0].board
	out.board_dist = _flat(bx.origin - _pt(fr[lies], RiderRig.HIPS)).length()
	out.board_went = _flat(bx.origin - bx0.origin).length()
	out.board_up = bx.basis.y.normalized().y
	var lo := 9.0
	for k: int in [RiderRig.LF, RiderRig.RF]:
		lo = minf(lo, _flat(bx.origin - _pt(fr[lies], k)).length())
	out.board_shoe = lo
	out.parked = bx.basis.y.normalized().y > 0.9 and lo < 0.30
	# --- sound
	var snd := []
	var slam_t := -1.0
	var slam_db := 0.0
	var board_t := -1.0
	for pl: Dictionary in rec.played:
		if pl.t < t0 - 0.02:
			continue
		var file: String = String(pl.file).get_file()
		var at: float = float(pl.t) - t0 + maxf(0.0, float(HIT_AT.get(file, 0.0)) - float(pl.get("from", 0.0)))
		snd.append([pl.cat, snappedf(pl.t - t0, 0.001), snappedf(at, 0.001), snappedf(pl.db, 0.1), file])
		if pl.cat in ["bail"] and slam_t < 0.0:
			slam_t = at
			slam_db = pl.db
		if pl.cat in ["board_tumble", "board_hit_wall", "board_shoot"]:
			# (the one nearest to the blow: a softer one before it may be heard too)
			var when: float = first.board_hard[0] if first.has("board_hard") else 0.0
			if board_t < 0.0 or absf(at - when) < absf(board_t - when):
				board_t = at
	out.sounds = snd.slice(0, 24)
	out.slam_t = slam_t
	out.slam_db = slam_db
	if first.has("hard") and slam_t >= 0.0:
		out.slam_late = slam_t - float(first.hard[0])
		# (a blow that was just under what counts as one here may have been one for the sound: both look at their own number)
		for h: Array in rec.hits:
			if part_kind(int(h[1])) in ["trunk", "shoulder", "knee"] and h[2] > slam - 0.2 and snappedf(h[2], 0.01) <= slam and float(h[0]) - t0 < float(first.hard[0]) and absf(slam_t - (float(h[0]) - t0)) < absf(out.slam_late):
				out.slam_late = slam_t - (float(h[0]) - t0)
	if first.has("board_hard") and board_t >= 0.0:
		out.board_late = board_t - float(first.board_hard[0])
	return out


## His limbs and trunk: [name, from, to, how thick]
const FLESH := [["trunk", RiderRig.HIPS, RiderRig.UCHEST, 0.105], ["head", RiderRig.HEAD, 22, 0.085],
	["thigh", RiderRig.LUL, RiderRig.LLL, 0.072], ["thigh", RiderRig.RUL, RiderRig.RLL, 0.072], ["shin", RiderRig.LLL, RiderRig.LF, 0.050], ["shin", RiderRig.RLL, RiderRig.RF, 0.050],
	["foot", RiderRig.LF, RiderRig.LT, 0.020], ["foot", RiderRig.RF, RiderRig.RT, 0.020], ["upper arm", RiderRig.LUA, RiderRig.LLA, 0.043], ["upper arm", RiderRig.RUA, RiderRig.RLA, 0.043],
	["forearm", RiderRig.LLA, RiderRig.LH, 0.036], ["forearm", RiderRig.RLA, RiderRig.RH, 0.036], ["hand", RiderRig.LH, 23, 0.020], ["hand", RiderRig.RH, 24, 0.020]]


static func deck() -> PackedVector3Array:
	var out := PackedVector3Array()
	for k in 11:
		var z := lerpf(-0.40, 0.40, k / 10.0)
		for x: float in [-0.085, 0.0, 0.085]:
			out.append(Vector3(x, 0.100 + maxf(0.0, absf(z) - 0.25) * 0.32, z))
	return out


## The deck and he, as drawn: how deep a point of it is in a limb of him at most, and for how many pictures on end by more than a centimetre.
static func _board_in(rec: Dictionary, out: Dictionary, t0: float) -> void:
	var pts := deck()
	var run := 0
	out.board_in = 0
	out.board_in_d = 0.0
	out.board_in_who = ""
	var runs: Array = []             # [from, to, how deep, what of him, lying (0), getting up (1), on foot (2)]
	for f: Dictionary in rec.frames:
		var bx: Transform3D = f.board
		var inv := bx.affine_inverse()
		var worst := 0.0
		var who := ""
		for l: Array in FLESH:
			var a := inv * _pt(f, l[1])
			var b := inv * _pt(f, l[2])
			var r: float = l[3]
			if Geometry3D.get_closest_point_to_segment(Vector3(0, 0.1, 0), a, b).length() > 0.75 + r:
				continue
			for p in pts:
				var d := r - p.distance_to(Geometry3D.get_closest_point_to_segment(p, a, b))
				if d > worst:
					worst = d
					who = l[0]
		run = run + 1 if worst > 0.01 else 0
		if run > 0 and OS.has_environment("T26_BOARD"):
			print("   %.3f %s %.3f up %s nose %s at %s of hips %s %s" % [float(f.t) - t0, who, worst, bx.basis.y.snapped(Vector3.ONE * 0.01), bx.basis.z.snapped(Vector3.ONE * 0.01), bx.origin.snapped(Vector3.ONE * 0.01), (bx.origin - _pt(f, 0)).snapped(Vector3.ONE * 0.01), f.get("bo", [])])
		if run == 1:
			runs.append([snappedf(float(f.t) - t0, 0.01), 0.0, 0.0, who, 2 if f.has("walk") else (1 if bool(f.rising) else 0)])
		if run > 0:
			runs[-1][1] = snappedf(float(f.t) - t0, 0.01)
			runs[-1][2] = maxf(runs[-1][2], snappedf(worst, 0.001))
		if run > out.board_in:
			out.board_in = run
			out.board_in_who = "%s@%.2f%s" % [who, float(f.t) - t0, " on foot" if f.has("walk") else (" up" if bool(f.rising) else "")]
		out.board_in_d = maxf(out.board_in_d, worst)
	out.board_runs = runs.filter(func(r: Array) -> bool: return float(r[1]) - float(r[0]) > 0.045)


## How he gets up (Ryan, Nov 27: "he does this really weird squat position where his knees go way out"), as it is drawn, from where he begins to
## until he stands or is on his way: is there a squat in it, is one foot before the other, how long from the last hand to upright, do knees go the way
## feet point, is a pose held.
static func _got_up(rec: Dictionary, wq: WorldQuery, out: Dictionary, rise: int) -> void:
	var fr: Array = rec.frames
	if rise < 0:
		return
	const WIDE := 0.34               # knees: the hips' width (0.22 in the rig) and 12 cm
	var squat := 0
	var squat_at := ""
	var knees_most := 0.0
	var fore := -1.0
	var hand_last := -1.0
	var upright := -1.0
	var off_most := 0.0
	var off_who := ""
	var lean := 0.0
	var held := 0.0
	var held_at := -1.0
	var rows: Array = []
	var last_low := false
	var t0: float = fr[rise].t
	for i in range(rise, fr.size()):
		var f: Dictionary = fr[i]
		var p: PackedVector3Array = f.p
		var ul: Array[Vector3] = [p[RiderRig.LUL], p[RiderRig.RUL]]
		var kn: Array[Vector3] = [p[RiderRig.LLL], p[RiderRig.RLL]]
		var an: Array[Vector3] = [p[RiderRig.LF], p[RiderRig.RF]]
		var to: Array[Vector3] = [p[RiderRig.LT], p[RiderRig.RT]]
		var mid := (ul[0] + ul[1]) * 0.5
		var gy := _above(wq, mid)
		# (over an edge it is the ground his feet are on)
		var under_feet := maxf(an[0].y - _above(wq, an[0]), an[1].y - _above(wq, an[1]))
		var floor_y := maxf(mid.y - gy, minf(an[0].y, an[1].y) - 0.12)
		# (who stands stands on what his feet are on, not on what lies between them)
		var stands := mid.y - minf(floor_y, under_feet)
		gy = mid.y - floor_y
		var lat := ul[0] - ul[1]
		lat.y = 0.0
		lat = lat.normalized()
		var fwd := lat.cross(Vector3.UP)
		var trunk := (p[RiderRig.UCHEST] - p[RiderRig.HIPS]).normalized()
		var hand := minf(p[RiderRig.LH].y, p[RiderRig.RH].y) - floor_y
		var down := [false, false]
		for s in 2:
			down[s] = minf(an[s].y - 0.097, to[s].y - 0.052) - floor_y < 0.035
		var t: float = float(f.t) - t0
		# (a) both feet carry him, hands and knees off the ground, he does not sit: how far his knees are apart. (Who sits has his body behind his feet,
		# on a slope with his hips well up: in all 108 pictures of the squats of CMU's nine it is 0.05 m behind the ankles to 0.33 m before them)
		var apart := absf((kn[0] - kn[1]).dot(lat))
		var body := (p[RiderRig.UCHEST].lerp(p[RiderRig.HIPS], 0.45) - (an[0] + an[1]) * 0.5).dot(fwd)
		if body > -0.15 and down[0] and down[1] and hand > 0.13 and gy > 0.22 and gy < 0.55 and minf(kn[0].y, kn[1].y) - floor_y > 0.16:
			knees_most = maxf(knees_most, apart)
			if apart > WIDE:
				squat += 1
				if squat_at == "":
					squat_at = "%.2f (%.2f m, hips %.2f)" % [t, apart, gy]
		# (b) as the hips come up through 0.45 m: how far one foot is before the other
		if gy > 0.45 and last_low and fore < 0.0 and not f.has("walk"):
			fore = absf((an[0] - an[1]).dot(fwd))
		last_low = gy <= 0.45
		# (c) the last of a hand on the ground, and upright
		if hand < 0.11 and not f.has("walk"):
			hand_last = t
		# (who takes up the board that lies beside him is bent for that before he has been upright)
		if upright < 0.0 and f.has("walk") and String(f.walk.mode) == "pick":
			hand_last = -1.0
			break
		if upright < 0.0 and hand_last >= 0.0 and stands > 0.80 and trunk.y > 0.90:
			upright = t
		# (d) which way a knee points and which way its foot does
		if gy > 0.30 and gy < 0.85 and not f.has("walk"):
			for s in 2:
				# (a foot he stands on, not one on its way)
				if not down[s] or i > 0 and an[s].distance_to(_pt(fr[i - 1], RiderRig.LF if s == 0 else RiderRig.RF)) > 0.008:
					continue
				var ax := (an[s] - ul[s]).normalized()
				var b := kn[s] - ul[s]
				b -= ax * b.dot(ax)
				b.y = 0.0
				# (the way a foot points: square to the hinge of its ankle, so that one that stands straight up on its toes points somewhere too)
				var ft := (kn[s] - an[s]).cross(to[s] - an[s]).cross(Vector3.UP)
				ft.y = 0.0
				if b.length() > 0.08 and ft.length() > 0.05 and kn[s].y - floor_y > 0.16:
					var a := rad_to_deg(b.angle_to(ft))
					if a > off_most:
						off_most = a
						off_who = "%s@%.2f (hips %.2f)" % ["left" if s == 0 else "right", t, gy]
			# the trunk over the foot that is before the other
			var front := 0 if (an[0] - an[1]).dot(fwd) > 0.0 else 1
			if gy > 0.45 and gy < 0.75 and absf((an[0] - an[1]).dot(fwd)) > 0.2:
				var c := p[RiderRig.UCHEST].lerp(p[RiderRig.HIPS], 0.4)
				lean = maxf(lean, absf((c - an[front]).dot(fwd)))
		# (e) held
		rows.append([float(f.t), gy, trunk, rad_to_deg((kn[0] - ul[0]).angle_to(an[0] - kn[0])), rad_to_deg((kn[1] - ul[1]).angle_to(an[1] - kn[1])), p[RiderRig.LH] - mid, p[RiderRig.RH] - mid])
		if f.has("walk") and upright >= 0.0 or t > 3.5:
			break
	for i in rows.size():
		var j := i
		while j + 1 < rows.size():
			var a: Array = rows[i]
			var b: Array = rows[j + 1]
			if absf(a[1] - b[1]) > 0.02 or (a[2] as Vector3).angle_to(b[2]) > 0.06 or absf(a[3] - b[3]) > 4.0 or absf(a[4] - b[4]) > 4.0 or (a[5] as Vector3).distance_to(b[5]) > 0.05 or (a[6] as Vector3).distance_to(b[6]) > 0.05:
				break
			j += 1
		var d: float = float(rows[j][0]) - float(rows[i][0])
		# (from where he has begun to move to where he stands)
		if d > held and float(rows[i][1]) < 0.80 and float(rows[i][0]) - t0 > 0.35:
			held = d
			held_at = float(rows[i][0]) - t0
	out.got_up = {"squat": squat, "squat_at": squat_at, "knees": knees_most, "fore": fore, "hand": hand_last, "upright": upright, "knee_off": off_most, "knee_who": off_who, "lean": lean, "held": held, "held_at": held_at, "t": rows.size() * DT}


## He steps off: when the feet come down, whether they stay where they are put, whether he stays up and how soon he stands.
static func _stepped_off(rec: Dictionary, wq: WorldQuery, out: Dictionary, t0: float) -> void:
	var fr: Array = rec.frames
	var downs: Array = []
	var low := 9.0
	var up := 9.0
	var slip := 0.0
	var short := 0.0
	var still := -1.0
	var turn := 0.0
	var turn_who := ""
	var jump := 0.0
	for i in fr.size():
		if not fr[i].has("walk"):
			continue
		var w: Dictionary = fr[i].walk
		var p: PackedVector3Array = fr[i].p
		low = minf(low, _above(wq, p[RiderRig.HIPS]))
		up = minf(up, (p[RiderRig.UCHEST] - p[RiderRig.HIPS]).normalized().y)
		short = maxf(short, w.short)
		if still < 0.0 and (w.v as Vector3).length() < 0.5:
			still = fr[i].t - t0
		if i == 0 or not fr[i - 1].has("walk"):
			continue
		for k in RiderRig.CORE.size():
			var tn := rad_to_deg(_q(fr[i], k).angle_to(_q(fr[i - 1], k)))
			if tn > turn:
				turn = tn
				turn_who = "%s@%.2f" % [RiderRig.CORE[k], fr[i].t - t0]
			jump = maxf(jump, p[k].distance_to(_pt(fr[i - 1], k)))
		for s in 2:
			var a: Dictionary = fr[i - 1].walk.feet[s]
			var b: Dictionary = w.feet[s]
			if bool(a.swing) and not bool(b.swing):
				downs.append(snappedf(fr[i].t - t0, 0.001))
			# (what is drawn, the toes: the heel comes up about them)
			if not bool(a.swing) and not bool(b.swing) and a.on == null and b.on == null and float(a.pitch) <= 0.0 and float(b.pitch) <= 0.0:
				var f: int = RiderRig.LF if s == 0 else RiderRig.RF
				slip = maxf(slip, _flat(p[f] - _pt(fr[i - 1], f)).length())
	out.off = {"downs": downs, "low": low, "up": up, "slip": slip, "short": short, "still": still, "turn": turn, "turn_who": turn_who, "jump": jump, "steps": downs.size(), "end": fr[-1].t - t0}


## He has gone to his board and on to it without a cut: what jumps as he rolls again.
## Has he begun to put a foot on his board?
static func _puts_on(w: Dictionary) -> bool:
	for f: Dictionary in w.feet:
		if f.must != Vector3.INF:
			return true
	return false


static func _hop(rec: Dictionary, out: Dictionary) -> void:
	var fr: Array = rec.frames
	var af: Array = rec.after
	var a0: Dictionary = fr[-2]
	var a1: Dictionary = fr[-1]
	var b: Dictionary = af[0]
	var h1 := maxf(float(a1.t) - float(a0.t), 1e-4)
	var h2 := maxf(float(b.t) - float(a1.t), 1e-4)
	var jp := 0.0
	var who := ""
	var turn := 0.0
	var turn_who := ""
	for k in RiderRig.CORE.size():
		var miss := (_pt(b, k) - (_pt(a1, k) + (_pt(a1, k) - _pt(a0, k)) / h1 * h2)).length()
		if miss > jp:
			jp = miss
			who = RiderRig.CORE[k]
	for i in range(0, mini(af.size(), 30)):
		var was: Dictionary = af[i - 1] if i > 0 else a1
		for k in RiderRig.CORE.size():
			var t_ := rad_to_deg(_q(af[i], k).angle_to(_q(was, k)))
			if t_ > turn:
				turn = t_
				turn_who = "%s+%d" % [RiderRig.CORE[k], i]
	var bx: Transform3D = a1.board
	var by: Transform3D = b.board
	var short := 0.0
	var short_who := ""
	var w_turn := 0.0
	var w_who := ""
	for i in range(1, fr.size()):
		if not fr[i].has("walk"):
			continue
		short = maxf(short, fr[i].walk.short)
		short_who = fr[i].walk.short_who
		for k in RiderRig.CORE.size():
			var t_ := rad_to_deg(_q(fr[i], k).angle_to(_q(fr[i - 1], k)))
			if t_ > w_turn:
				w_turn = t_
				w_who = "%s@%.2f" % [RiderRig.CORE[k], fr[i].t - fr[0].t]
				if t_ > 24.0 and fr[i - 1].has("walk"):
					for j in [i - 1, i]:
						w_who += " {at %s v %s hips %s" % [(fr[j].walk.at as Vector3).snapped(Vector3.ONE * 0.01), (fr[j].walk.v as Vector3).snapped(Vector3.ONE * 0.01), _pt(fr[j], 0).snapped(Vector3.ONE * 0.01)]
						for s in 2:
							var F: Dictionary = fr[j].walk.feet[s]
							w_who += " %s p %s y %.2f py %.2f pit %.2f %s u %.2f%s" % ["L" if s == 0 else "R", (F.p as Vector3).snapped(Vector3.ONE * 0.01), F.y, F.py, F.pitch, "swing" if F.swing else "down", F.u, " must" if F.must != Vector3.INF else ""]
						w_who += "}"
	out.hop = {"p": jp, "who": who, "turn": turn, "turn_who": turn_who, "board": bx.origin.distance_to(by.origin), "board_turn": rad_to_deg(minf(bx.basis.orthonormalized().get_rotation_quaternion().angle_to(by.basis.orthonormalized().get_rotation_quaternion()), (bx.basis.orthonormalized() * Basis(Vector3.UP, PI)).get_rotation_quaternion().angle_to(by.basis.orthonormalized().get_rotation_quaternion()))), "down": float(a1.t) - float(fr[0].t), "far": _flat((fr[0].board as Transform3D).origin - bx.origin).length(), "short": short, "short_who": short_who, "walk_turn": w_turn, "walk_turn_who": w_who}


## Is it a person? Nobody who has been filmed falling (tools/falls/real.py) holds his hips and knees for more than 0.08 s as they are, or lies
## there for a moment without anything of him moving; nobody's face takes it; nobody is turned over from one picture to the next.
static func _alive(rec: Dictionary, wq: WorldQuery, out: Dictionary, rest: int, end: int, rise: int, t0: float) -> void:
	var fr: Array = rec.frames
	# --- the longest time his hips and knees stay as they are (within 4 degrees) while he is still going (seconds), and the arms at the shoulders
	var legs: Array = []
	for i in rest + 1:
		var row := PackedFloat32Array()
		for k in 2:
			var a: int = RiderRig.LUL if k == 0 else RiderRig.RUL
			var b: int = RiderRig.LLL if k == 0 else RiderRig.RLL
			var c: int = RiderRig.LF if k == 0 else RiderRig.RF
			row.append(rad_to_deg((_pt(fr[i], RiderRig.UCHEST) - _pt(fr[i], RiderRig.HIPS)).angle_to(_pt(fr[i], b) - _pt(fr[i], a))))
			row.append(_angle(_pt(fr[i], a), _pt(fr[i], b), _pt(fr[i], c)))
		legs.append(row)
	# (who lies still for a moment and then slides on is not going in that moment)
	var lies := PackedByteArray()
	lies.resize(legs.size())
	var calm_ := 0
	for i in legs.size():
		calm_ = calm_ + 1 if _trunk_speed(fr[i]) < 0.40 else 0
		if calm_ >= 9:
			for j in range(i - calm_ + 1 if calm_ == 9 else i, i + 1):
				lies[j] = 1
	var posed := 0.0
	for i in legs.size():
		var j := i
		while j + 1 < legs.size():
			var same := lies[j + 1] == 0 or j + 1 == rest
			for k in 4:
				same = same and absf(legs[j + 1][k] - legs[i][k]) <= 4.0
			if not same:
				break
			j += 1
		posed = maxf(posed, float(fr[j].t) - float(fr[i].t))
	out.posed = posed
	# --- like a plank: the longest time he slides or lies on his front, hips and knees straight, before he begins to get up (seconds)
	var plank := 0.0
	var flat_ := 0
	for i in (rise if rise >= 0 else end):
		var row := [0.0, 0.0, 0.0, 0.0]
		for k in 2:
			var a: int = RiderRig.LUL if k == 0 else RiderRig.RUL
			var b: int = RiderRig.LLL if k == 0 else RiderRig.RLL
			var c: int = RiderRig.LF if k == 0 else RiderRig.RF
			row[k * 2] = rad_to_deg((_pt(fr[i], RiderRig.UCHEST) - _pt(fr[i], RiderRig.HIPS)).angle_to(_pt(fr[i], b) - _pt(fr[i], a)))
			row[k * 2 + 1] = _angle(_pt(fr[i], a), _pt(fr[i], b), _pt(fr[i], c))
		var prone := (_q(fr[i], RiderRig.UCHEST) * (rec.ax.chest as Vector3)).y < -0.60 and (_pt(fr[i], RiderRig.UCHEST) - _pt(fr[i], RiderRig.HIPS)).normalized().y < 0.5
		var straight: bool = row.min() > 138.0
		flat_ = flat_ + 1 if prone and straight else 0
		if flat_ * DT > plank:
			plank = flat_ * DT
			out.plank_at = float(fr[i].t) - t0
	out.plank = plank
	# --- the trunk turned over: the most of it in one picture (degrees)
	var flip := 0.0
	for i in range(1, end):
		for b: int in [RiderRig.HIPS, RiderRig.UCHEST]:
			var a := rad_to_deg(_q(fr[i], b).angle_to(_q(fr[i - 1], b)))
			if a > flip:
				flip = a
				out.flip_who = "%s@%.2f" % [RiderRig.CORE[b], float(fr[i].t) - t0]
	out.flip = flip
	# --- the face: how long it is on the ground while he goes, and how long he lies on it (nose down)
	var face := 0
	var face_rest := 0
	for i in end:
		var base := _pt(fr[i], RiderRig.HEAD)
		var fwd := (_q(fr[i], RiderRig.HEAD) * (rec.ax.head as Vector3)).normalized()
		var f := base.lerp(_pt(fr[i], 22), 0.45) + fwd * 0.085
		if not wq.touch(f, 0.030):
			continue
		var down := -fwd.dot((f - wq.hit_pos).normalized()) if f.distance_to(wq.hit_pos) > 0.002 else 1.0
		if i < rest and _trunk_speed(fr[i]) > 0.6 and down > 0.5:
			face += 1
		elif i >= rest and down > 0.75:
			face_rest += 1
	out.face = face * DT
	out.face_rest = face_rest * DT
	# --- lying there: the longest time in which nothing of him moves at all
	var dead := 0
	var run := 0
	for i in range(rest + 1, end):
		var most := 0.0
		for b in RiderRig.CORE.size():
			most = maxf(most, rad_to_deg(_q(fr[i], b).angle_to(_q(fr[i - 1], b))))
		run = run + 1 if most < 0.12 else 0
		dead = maxi(dead, run)
	out.dead = dead * DT
	# --- when the trunk comes down: are the hands before him (between chest and what he comes down on, or beside the head), or behind his back?
	var behind := 0
	var n := 0
	for i in end:
		if float(fr[i].t) - t0 < 0.15 or i > rest:
			continue
		n += 1
		for k in 2:
			var h := _q(fr[i], RiderRig.UCHEST).inverse() * (_pt(fr[i], RiderRig.LH if k == 0 else RiderRig.RH) - _pt(fr[i], RiderRig.UCHEST))
			var z := h.dot(rec.ax.chest)
			if z < -0.22:
				behind += 1
	out.behind = behind / maxf(1.0, 2.0 * n)
	# --- how he faces when he is up, and how he faces when he rolls (degrees)
	if rise >= 0 and rec.after.size() > 2 and rec.note.has("up"):
		var a := _flat(_q(fr[-1], RiderRig.UCHEST) * (rec.ax.chest as Vector3))
		var b := _flat(_q(rec.after[2], RiderRig.UCHEST) * (rec.ax.chest as Vector3))
		var hips_up := _pt(fr[-1], RiderRig.HIPS).y - minf(_pt(fr[-1], RiderRig.LF).y, _pt(fr[-1], RiderRig.RF).y)
		out.tight = bool(rec.note.get("tight", false))
		if a.length() > 0.3 and b.length() > 0.3 and hips_up > 0.55:
			out.faces = rad_to_deg(a.angle_to(b))
			out.rolls = rad_to_deg(a.angle_to(_flat(rec.after[2].vb)))
	# --- the board at rest: not across anything, not on its edge
	var spins := 0
	var spins_most := 0
	for i in range(1, fr.size()):
		# (on its wheels, and not in his hand or under his foot: how long it turns on the spot by over two radians a second)
		var bz0: Vector3 = (fr[i - 1].board as Transform3D).basis.z
		var bz1: Vector3 = (fr[i].board as Transform3D).basis.z
		var on_wheels := (fr[i].board as Transform3D).basis.y.normalized().y > 0.95 and _above(wq, (fr[i].board as Transform3D).origin + Vector3.UP * 0.02) < 0.06
		var turns_ := Vector3(bz0.x, 0, bz0.z).angle_to(Vector3(bz1.x, 0, bz1.z)) / DT
		spins = spins + 1 if on_wheels and turns_ > 2.0 and not fr[i].has("walk") else 0
		spins_most = maxi(spins_most, spins)
	out.board_spins = spins_most * DT
	var bx: Transform3D = fr[-1].board
	var mid := bx * Vector3(0, 0.09, 0)
	var low := 9.0
	for z: float in [-0.36, 0.0, 0.36]:
		var q := bx * Vector3(0, 0.10, z)
		low = minf(low, q.y - wq.hit_pos.y if wq.ray(q, q - Vector3.UP * 3.0) else 3.0)
	var hang: float = minf(bx_low(wq, bx, 0.36), bx_low(wq, bx, -0.36))
	out.board_hangs = hang
	out.board_edge = absf(bx.basis.x.normalized().y) > 0.80 and (fr[-1].get("bv", Vector3.ZERO) as Vector3).length() < 0.1
	out.board_mid = mid.y
	out.board_low = low


## The critic of round 3 (rounds/03/critic/verdict.md, worst thing 3): "lies on his back with one leg straight up and stays so for half a second", "dives over
## a crest, stands on his hands with both legs up, and folds", "lies flat with both feet stiff in the air, moving no more". How long (seconds)
##   leg_up: his trunk is down (hips and chest no more than 0.34 m over something) and a leg stands up: its foot 0.55 m and more over what is under it and 0.30 m
##     over his hips, its knee open (120 degrees)
##   leg_stiff: his trunk is down and goes no faster than a man walks, a foot is 0.30 m and more over what is under it and over his hips' height less 0.02, and
##     hardly moves (under 0.5 m/s, seen from his hips)
##   upside: his hips are over his head, upright (the trunk within 40 degrees of it), a hand or the head within 0.35 m of something, both feet over his hips, both knees open (100
##     degrees)
static func _limbs(rec: Dictionary, wq: WorldQuery, out: Dictionary, end: int, t0: float) -> void:
	var fr: Array = rec.frames
	var up := [0, 0]
	var stiff := [0, 0]
	var best := {"leg_up": 0, "leg_stiff": 0, "upside": 0}
	var at := {"leg_up": "", "leg_stiff": "", "upside": ""}
	var over := 0
	for i in range(1, end):
		var f: Dictionary = fr[i]
		if f.has("walk"):
			break
		var hips := _pt(f, RiderRig.HIPS)
		var chest := _pt(f, RiderRig.UCHEST)
		var down := true
		for p: Vector3 in [hips, chest]:
			down = down and wq.ray(p, p + Vector3.DOWN * 0.34)
		var slow := _trunk_speed(f) < 1.5
		var open_ := 0
		for k in 2:
			var ft := _pt(f, RiderRig.LF if k == 0 else RiderRig.RF)
			var kn := _angle(_pt(f, RiderRig.LUL if k == 0 else RiderRig.RUL), _pt(f, RiderRig.LLL if k == 0 else RiderRig.RLL), ft)
			open_ += int(kn > 100.0)
			var high := ft.y - wq.hit_pos.y if wq.ray(ft + Vector3.UP * 0.05, ft + Vector3.DOWN * 3.0) else 3.0
			var rel := ((ft - _pt(fr[i - 1], RiderRig.LF if k == 0 else RiderRig.RF)) - (hips - _pt(fr[i - 1], RiderRig.HIPS))) / DT
			up[k] = up[k] + 1 if down and high > 0.55 and ft.y > hips.y + 0.30 and kn > 120.0 else 0
			# (a foot that lies on something is not in the air: at "ledge 5.6" both lie across the edge of the ledge, sole and toes on it, the ankle 4 cm before it, and the ray
			# down from the ankle goes past the ledge to the floor 0.47 m below; Fall._touch said so in every tick of it)
			var lies_on := _above(wq, ft) < 0.11 or _above(wq, _pt(f, RiderRig.LT if k == 0 else RiderRig.RT)) < 0.07
			stiff[k] = stiff[k] + 1 if down and slow and high > 0.30 and not lies_on and ft.y > hips.y - 0.02 and rel.length() < 0.5 else 0
			for e: Array in [["leg_up", up[k]], ["leg_stiff", stiff[k]]]:
				if int(e[1]) > int(best[e[0]]):
					best[e[0]] = e[1]
					at[e[0]] = "%s at %.2f (%.2f m over it, knee %.0f)" % ["left" if k == 0 else "right", float(f.t) - t0, high, kn]
		var head := _pt(f, 22)
		var by := minf(minf(_above(wq, _pt(f, RiderRig.LH)), _above(wq, _pt(f, RiderRig.RH))), _above(wq, head))
		over = over + 1 if (hips - chest).normalized().y > 0.766 and by < 0.35 and open_ == 2 and minf(_pt(f, RiderRig.LF).y, _pt(f, RiderRig.RF).y) > hips.y else 0
		if over > int(best.upside):
			best.upside = over
			at.upside = "at %.2f" % (float(f.t) - t0)
	for w: String in best:
		out[w] = int(best[w]) * DT
		out[w + "_at"] = at[w]


## How high an end of the board is over whatever is under it.
static func bx_low(wq: WorldQuery, bx: Transform3D, z: float) -> float:
	var q := bx * Vector3(0, 0.12, z)
	return q.y - wq.hit_pos.y if wq.ray(q + Vector3.UP * 0.02, q - Vector3.UP * 3.0) else 3.0


## The way the chest and the face look, in the bones' own frames.
static func body_axes(rig: RiderRig) -> Dictionary:
	var f := func(b: int) -> Vector3:
		return ((Basis(rig.corr[b]) * rig.rest_g[b].basis).get_rotation_quaternion()).inverse() * Vector3.BACK
	return {"head": f.call(RiderRig.HEAD), "chest": f.call(RiderRig.UCHEST), "hips": f.call(RiderRig.HIPS), "frame": ((Basis(rig.corr[RiderRig.UCHEST]) * rig.rest_g[RiderRig.UCHEST].basis).get_rotation_quaternion()).inverse()}


## How far it is from here to anything.
static func _above(wq: WorldQuery, p: Vector3) -> float:
	return p.distance_to(wq.hit_pos) if wq.touch(p, 2.5) else 2.5


## Level ground and room to stand where he lies?
static func wq_free(wq: WorldQuery, at: Vector3) -> bool:
	if not wq.ray(at + Vector3.UP * 0.5, at - Vector3.UP * 1.2) or wq.hit_n.y < 0.985:
		return false
	var p := wq.hit_pos
	return not wq.touch_capsule(p + Vector3.UP * 0.34, p + Vector3.UP * 1.45, 0.26)


## How far a ball is in anything solid (0 when it is clear). Inside: an odd number of surfaces above it.
static func _in_ground(wq: WorldQuery, p: Vector3, r: float) -> float:
	var near := wq.touch(p, r)
	var d := p.distance_to(wq.hit_pos) if near else r
	var n := 0
	var top := -1.0
	var a := p
	for k in 6:
		if not wq.ray(a, p + Vector3.UP * 12.0):
			break
		n += 1
		if top < 0.0:
			top = wq.hit_pos.y - p.y
		a = wq.hit_pos + Vector3.UP * 0.0015
	if n % 2 == 1:
		return r + (d if near else minf(top, 0.5))
	return maxf(0.0, r - d) if near else 0.0


static func knee_axes(rig: RiderRig) -> Array:
	# the axis about which a knee bends (shin goes back), in the thigh bone's own frame: T-pose x (left)
	var out := []
	for b: int in [RiderRig.LUL, RiderRig.RUL]:
		var rq := (Basis(rig.corr[b]) * rig.rest_g[b].basis).get_rotation_quaternion()
		out.append(rq.inverse() * Vector3.RIGHT)
	return out


## The judges of round 4 (rounds/05/briefs/judges_on_our_movement.md, p10): "a rigid straight body", "straightens like a board", "lies straight", "hands hardly brace". What people who were
## filmed falling do: tools/falls/real_rest.py (how bent they lie) and real_loose.py (how fast hands and feet go past the hips before the hips are down, and after).
##   laid: how long (s) he lies or slides laid out: his trunk down, both knees and both hips over 150 degrees (people: in 0 of 218 pictures of seven falls; 0.29 of one getting up)
##   long: how long he is from the crown to the farther ankle over how long he is stood up, in the middle of the pictures in which he lies (people: 0.55 to 0.97, 0.69 in the middle)
##   hands_b, hands_a, feet_b, feet_a: m/s past the hips, in the middle of the 0.35 s before his hips are under 0.42 m and of the 0.5 s after it (people 2.8, 2.2, 2.2, 1.5)
static func _slam(rec: Dictionary, wq: WorldQuery, out: Dictionary, rest: int, rise: int, t0: float) -> void:
	var fr: Array = rec.frames
	var till := rise if rise > 0 else mini(rest + 30, fr.size() - 1)
	var tall := 0.0
	var down_i := -1
	var f0: Dictionary = fr[0]
	tall = _pt(f0, 22).distance_to(_pt(f0, RiderRig.UCHEST)) + _pt(f0, RiderRig.UCHEST).distance_to(_pt(f0, RiderRig.HIPS)) + (_pt(f0, RiderRig.LUL).distance_to(_pt(f0, RiderRig.LLL)) + _pt(f0, RiderRig.LLL).distance_to(_pt(f0, RiderRig.LF)))
	var laid := 0
	var most := 0
	var lies := 0
	var flat_ := 0
	var longs: Array[float] = []
	for i in range(0, till):
		var f: Dictionary = fr[i]
		if f.has("walk"):
			break
		var hips := _pt(f, RiderRig.HIPS)
		var chest := _pt(f, RiderRig.UCHEST)
		if down_i < 0 and wq.ray(hips, hips + Vector3.DOWN * 0.42):
			down_i = i
		if not (wq.ray(hips, hips + Vector3.DOWN * 0.34) and wq.ray(chest, chest + Vector3.DOWN * 0.40)):
			laid = 0
			continue
		lies += 1
		var ok := true
		var far := 0.0
		for k in 2:
			var ul := _pt(f, RiderRig.LUL if k == 0 else RiderRig.RUL)
			var ll := _pt(f, RiderRig.LLL if k == 0 else RiderRig.RLL)
			var ft := _pt(f, RiderRig.LF if k == 0 else RiderRig.RF)
			ok = ok and _angle(ul, ll, ft) > 150.0 and _angle(chest, ul, ll) > 150.0
			far = maxf(far, _pt(f, 22).distance_to(ft))
		longs.append(far / tall)
		laid = laid + 1 if ok else 0
		flat_ += int(ok)
		most = maxi(most, laid)
	longs.sort()
	out.laid = most * DT
	out.laid_share = float(flat_) / maxf(1.0, float(lies))
	out.lies_pics = lies
	out.long = longs[longs.size() / 2] if not longs.is_empty() else -1.0
	# how fast he folds (degrees a second over a tenth of one, the mean of both legs: hips, knees, both), and how far (the hip's angle, 180 straight): tools/falls/real_fold.py
	var fold: Array = []
	for i in range(0, till):
		if fr[i].has("walk"):
			break
		var h := 0.0
		var kn := 0.0
		var nearer := 180.0
		for k in 2:
			var ul := _pt(fr[i], RiderRig.LUL if k == 0 else RiderRig.RUL)
			var ll := _pt(fr[i], RiderRig.LLL if k == 0 else RiderRig.RLL)
			var a := rad_to_deg((_pt(fr[i], RiderRig.NECK) - _pt(fr[i], RiderRig.HIPS)).angle_to(ll - ul))
			nearer = minf(nearer, a)
			h += a * 0.5
			kn += _angle(ul, ll, _pt(fr[i], RiderRig.LF if k == 0 else RiderRig.RF)) * 0.5
		fold.append([h, kn, nearer])
	out.fold_hip = 0.0
	out.fold_knee = 0.0
	out.fold_both = 0.0
	out.fold_least = 180.0
	out.fold_hip_at = 0.0
	out.fold_both_at = 0.0
	for i in range(0, fold.size()):
		out.fold_least = minf(out.fold_least, fold[i][2])
		if i + 6 < fold.size():
			var dh: float = (float(fold[i][0]) - float(fold[i + 6][0])) / 0.1
			var dk: float = (float(fold[i][1]) - float(fold[i + 6][1])) / 0.1
			if dh + dk > float(out.fold_both):
				out.fold_both_at = float(fr[i].t) - t0
			if dh > float(out.fold_hip):
				out.fold_hip_at = float(fr[i].t) - t0
			out.fold_hip = maxf(out.fold_hip, dh)
			out.fold_knee = maxf(out.fold_knee, dk)
			out.fold_both = maxf(out.fold_both, dh + dk)
	var rows := {"hands_b": [], "hands_a": [], "feet_b": [], "feet_a": []}
	for i in range(1, till):
		if down_i < 0:
			break
		var t := float(fr[i].t) - float(fr[down_i].t)
		for e: Array in [["hands", RiderRig.LH, RiderRig.RH], ["feet", RiderRig.LF, RiderRig.RF]]:
			for k in [1, 2]:
				var v := ((_pt(fr[i], e[k]) - _pt(fr[i], RiderRig.HIPS)) - (_pt(fr[i - 1], e[k]) - _pt(fr[i - 1], RiderRig.HIPS))).length() / DT
				if t >= -0.35 and t < 0.0:
					(rows[e[0] + "_b"] as Array).append(v)
				elif t >= 0.0 and t < 0.5:
					(rows[e[0] + "_a"] as Array).append(v)
	for k: String in rows:
		var v: Array = rows[k]
		v.sort()
		out[k] = v[v.size() / 2] if not v.is_empty() else -1.0
		out[k + "90"] = v[int(v.size() * 0.9)] if not v.is_empty() else -1.0
