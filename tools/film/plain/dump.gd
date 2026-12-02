extends SceneTree
## Plays one motion of the game without a window and writes down, picture by picture, what would be drawn (README.md).
##   godot --headless --fixed-fps 60 --path work/snap/NAME -s ABS/tools/film/plain/dump.gd -- --job ABS/job.json
## The job is written by plain.py: {out: folder, kind: lot | audit | tape | list, ...}. The game's own Session is played (simulation, body, falls,
## camera, score), on the lot's shapes, on those of tests/motion_audit.gd or on the real level; nothing of the game is changed.
## Written: meta.json, mesh.bin (once), frames.bin (a row of floats per picture), ground.bin (triangles he may touch).

var job := {}
var out := ""
var session: Session
var stage: Stage
var script_: Array = []          # [seconds, field of SimInput, value]
var script_i := 0
var rec_from := 0                # pictures (60 a second) that are kept
var rec_to := 0
var rec_n := 0
var row := PackedFloat32Array()
var rows: FileAccess
var bones := 0
var skinned: Array = []          # [MeshInstance3D, number of blend shapes]
var rigid: Array = []            # MeshInstance3D
var fields: Array = []           # [name, how many floats]
var said: Array = []
var done := false
var seed_ := 1
var last_f := -1
var checks: Array = []           # pictures for which the engine's own skinning is written down too
var cpu: RefCounted              # what the cloth would have been told (cloth.gd)


class Rec extends Node:
	var f := Callable()
	func _process(_dt: float) -> void:
		if f.is_valid():
			f.call()


class Kit extends Stage:
	var named := ""
	func zone_at(_p: Vector3) -> Dictionary:
		return {"name": named}


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d := "") -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _say(s: String) -> void:
	print("plain: ", s)


func _fail(s: String) -> void:
	_say("FAILED " + s)
	quit(3)


func _run() -> void:
	await process_frame
	job = JSON.parse_string(FileAccess.get_file_as_string(_arg("--job")))
	out = job.out
	var t0 := Time.get_ticks_msec()
	var at := {}
	var secs := 10.0
	match String(job.kind):
		"list":
			var o: Object = _audit_script()
			var names: Array = []
			if o != null:
				for s: Array in o.scenarios():
					names.append([s[0], s[4]])
			_store_json("list.json", {"audit": names})
			quit()
			return
		"lot":
			var lot: Node3D = (load("res://src/lot.tscn") as PackedScene).instantiate()
			root.add_child(lot)
			for i in 60:
				await process_frame
				if lot.get("cam") != null:
					break
			lot.set_physics_process(false)
			lot.set_process(false)
			stage = Kit.new()
			stage.named = "the empty lot"
			stage.edges = lot.sim.edges
			lot.anim.free()
			lot.cam.free()
			root.add_child(stage)
			var p: Array = job.place
			var deg := float(job.get("deg", 0.0))
			at = {"pos": [p[0], 0.0, p[1]], "dir": [sin(deg_to_rad(deg)), 0.0, -cos(deg_to_rad(deg))], "speed": float(p[2])}
			script_ = job.script
			secs = float(job.secs)
		"audit":
			var o: Object = _audit_script()
			if o == null:
				_fail("no tests/motion_audit.gd in this copy")
				return
			var sc: Array = []
			for s: Array in o.scenarios():
				if String(s[0]) == String(job.name):
					sc = s
			if sc.is_empty():
				_fail("no such scenario: " + String(job.name))
				return
			stage = Kit.new()
			stage.named = "the plain shapes of motion_audit"
			root.add_child(stage)
			o.host = stage
			var kit: TestKit = o.build()
			for e: Dictionary in kit.edges:
				stage.edges.add_polyline(e.pts, e.kind, e.surf, e.out, e.up, e.width)
			stage.edges.build()
			var d := Vector3(sin(deg_to_rad(sc[2])), 0, -cos(deg_to_rad(sc[2])))
			at = {"pos": [sc[1].x, sc[1].y, sc[1].z], "dir": [d.x, d.y, d.z], "speed": float(sc[3])}
			script_ = sc[5].duplicate()
			script_.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
			secs = float(sc[4])
			seed_ = 7
		"tape":
			stage = LevelStage.new()
			root.add_child(stage)
			await stage.build()
			at = job.at
			secs = float(job.seconds)
		_:
			_fail("what is a " + String(job.kind))
			return
	await physics_frame
	await physics_frame
	_say("the place is there after %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	session = Session.new()
	root.add_child(session)
	session.setup(stage, Hero.build())
	session.cam.make_current()
	session.happened.connect(_on_event)
	session.scored.connect(_on_score)
	if bool(job.get("goofy", false)):
		session.sim.goofy = true
	rec_from = maxi(0, roundi(float(job.get("from", 0.0)) * 60.0))
	rec_to = roundi(float(job.get("to", secs)) * 60.0)
	for c: float in job.get("checks", []):
		checks.append(int(c))
	DirAccess.make_dir_recursive_absolute(out)
	_meshes()
	rows = FileAccess.open(out + "/frames.bin", FileAccess.WRITE)
	var r := Rec.new()
	r.process_priority = 100000
	r.f = _record
	root.add_child(r)
	session.begin(at, secs)
	session.listening = false
	if String(job.kind) == "tape":
		if session.has_method("play"):
			session.call("play", Marshalls.base64_to_raw(job.tape), job.get("downs"))
		else:
			session.playing = Marshalls.base64_to_raw(job.tape)
	else:
		session.ext = _drive
		if seed_ != 1:
			session.sim.reset(Vector3(at.pos[0], at.pos[1], at.pos[2]), Vector3(at.dir[0], at.dir[1], at.dir[2]), float(at.speed), seed_)
			session.sim.events.clear()
			session.anim.teleport()
			session.cam.snap()
	_say("ready after %.1f s; pictures %d to %d" % [(Time.get_ticks_msec() - t0) / 1000.0, rec_from, rec_to])
	while not done:
		await process_frame
	rows.close()
	_ground()
	_meta()
	_say("%d pictures after %.1f s" % [rec_n, (Time.get_ticks_msec() - t0) / 1000.0])
	quit()


## The scenarios and shapes of this copy's tests/motion_audit.gd, without starting it: only the functions that say what is played.
func _audit_script() -> Object:
	var src := FileAccess.get_file_as_string("res://tests/motion_audit.gd")
	if src == "":
		return null
	var text := "extends RefCounted\nvar host: Node\n"
	var on := false
	for l: String in src.split("\n"):
		if l.begins_with("func "):
			on = l.begins_with("func scenarios(") or l.begins_with("func wall_scenarios(") or l.begins_with("func build(")
		elif l != "" and not l.begins_with("\t") and not l.begins_with("#"):
			on = false
		if on:
			text += l.replace("root.add_child(holder)", "host.add_child(holder)") + "\n"
	var gs := GDScript.new()
	gs.source_code = text
	if gs.reload() != OK:
		return null
	return gs.new()


func _drive(inp: SimInput, _dt: float) -> void:
	var t := session.ticks / 120.0
	while script_i < script_.size() and float(script_[script_i][0]) <= t + 1e-6:
		var v: Variant = script_[script_i][2]
		var f := String(script_[script_i][1])
		inp.set(f, float(v) if f == "x" or f == "y" else bool(v))
		script_i += 1


func _frame() -> int:
	return session.ticks / 2 - 1


func _on_event(e: Dictionary) -> void:
	var d := {"f": session.ticks / 2.0 - 1.0, "e": e.get("e", "")}
	for k: String in e:
		var v: Variant = e[k]
		if k == "e" or k == "pos":
			continue
		if v is float or v is int or v is String or v is bool:
			d[k] = v
	said.append(d)


func _on_score(f: Dictionary) -> void:
	var d := {"f": session.ticks / 2.0 - 1.0, "e": "score"}
	for k: String in f:
		var v: Variant = f[k]
		if v is float or v is int or v is String or v is bool:
			d[k] = v
	said.append(d)


# ---- once -----------------------------------------------------------------------------------------

func _mat_of(mi: MeshInstance3D, s: int) -> Dictionary:
	var d := {}
	var m := mi.get_active_material(s)
	var b := mi.mesh.surface_get_material(s)
	if b != null:
		d.name = b.resource_name
	if m is ShaderMaterial:
		var sm: ShaderMaterial = m
		for k: String in ["tint", "under", "lift", "lift_low", "inside", "sink", "fore", "lining", "rough", "metal", "hollow", "n_amount"]:
			var v: Variant = sm.get_shader_parameter(k)
			if v is Color:
				d[k] = [v.r, v.g, v.b, v.a]
			elif v is float or v is int or v is bool:
				d[k] = v
		for k: String in ["tex_a", "tex_n", "tex_orm"]:
			var t: Variant = sm.get_shader_parameter(k)
			if t is Texture2D:
				d[k] = (t as Texture2D).resource_path
		if sm.shader != null:
			d.shader = sm.shader.resource_path.get_file()
	elif m is BaseMaterial3D:
		var bm: BaseMaterial3D = m
		d.tint = [bm.albedo_color.r, bm.albedo_color.g, bm.albedo_color.b, bm.albedo_color.a]
		if bm.albedo_texture != null:
			d.tex_a = bm.albedo_texture.resource_path
		d.shader = "standard"
	return d


var mesh_meta: Array = []
var bake_meta: Array = []


func _put(f: FileAccess, b: PackedByteArray) -> Array:
	var at := f.get_position()
	f.store_buffer(b)
	return [at, b.size()]


func _floats(a: Variant) -> PackedByteArray:
	if a is PackedVector3Array:
		return (a as PackedVector3Array).to_byte_array()
	if a is PackedVector2Array:
		return (a as PackedVector2Array).to_byte_array()
	if a is PackedColorArray:
		return (a as PackedColorArray).to_byte_array()
	if a is PackedFloat32Array:
		return (a as PackedFloat32Array).to_byte_array()
	if a is PackedFloat64Array:
		var o := PackedFloat32Array(Array(a))
		return o.to_byte_array()
	if a is PackedInt32Array:
		return (a as PackedInt32Array).to_byte_array()
	return PackedByteArray()


func _meshes() -> void:
	var f := FileAccess.open(out + "/mesh.bin", FileAccess.WRITE)
	var sk := session.anim.skel
	bones = sk.get_bone_count()
	for n: Node in session.anim.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh == null:
			continue
		var is_skin := mi.skin != null
		var m := {"name": String(mi.name), "skinned": is_skin, "surfaces": [], "shapes": [], "shape_mode": 0, "path": String(session.anim.get_path_to(mi))}
		if is_skin:
			m.row = skinned.size()
			var bi := PackedInt32Array()
			var bp := PackedFloat32Array()
			for k in mi.skin.get_bind_count():
				var b := mi.skin.get_bind_bone(k)
				if b < 0 or mi.skin.get_bind_name(k) != &"":
					var q := sk.find_bone(mi.skin.get_bind_name(k))
					b = q if q >= 0 else b
				bi.append(b)
				_xf(bp, mi.skin.get_bind_pose(k))
			m.bind_bone = _put(f, bi.to_byte_array())
			m.bind_pose = _put(f, bp.to_byte_array())
			for k in mi.mesh.get_blend_shape_count():
				m.shapes.append(String(mi.mesh.get_blend_shape_name(k)))
			if mi.mesh is ArrayMesh:
				m.shape_mode = (mi.mesh as ArrayMesh).blend_shape_mode
			skinned.append([mi, m.shapes.size()])
		else:
			m.row = rigid.size()
			rigid.append(mi)
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s)
			var d := {"mat": _mat_of(mi, s)}
			for k: Array in [["v", Mesh.ARRAY_VERTEX], ["n", Mesh.ARRAY_NORMAL], ["uv", Mesh.ARRAY_TEX_UV], ["col", Mesh.ARRAY_COLOR], ["bones", Mesh.ARRAY_BONES], ["w", Mesh.ARRAY_WEIGHTS], ["idx", Mesh.ARRAY_INDEX]]:
				if a[k[1]] != null:
					d[k[0]] = _put(f, _floats(a[k[1]]))
			if is_skin and m.shapes.size() > 0:
				d.shapes = []
				for b: Array in mi.mesh.surface_get_blend_shape_arrays(s):
					d.shapes.append(_put(f, _floats(b[Mesh.ARRAY_VERTEX])))
			m.surfaces.append(d)
		mesh_meta.append(m)
	f.close()


# ---- every picture --------------------------------------------------------------------------------

func _xf(a: PackedFloat32Array, t: Transform3D) -> void:
	var b := t.basis
	var o := t.origin
	a.append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z]))


func _v(a: PackedFloat32Array, v: Vector3) -> void:
	a.append(v.x)
	a.append(v.y)
	a.append(v.z)


func _f(name_: String, n: int) -> void:
	if rec_n == 0:
		fields.append([name_, n])


func _num(o: Object, k: String) -> float:
	var v: Variant = o.get(k)
	return float(v) if v is float or v is int or v is bool else 0.0


var places: Array = []
var bake_file: FileAccess


func _record() -> void:
	if done or session == null or session.ticks < 2:
		return
	var f := _frame()
	if f == last_f:
		return
	last_f = f
	if f < rec_from:
		return
	if f > rec_to:
		done = true
		return
	var sim := session.sim
	var an := session.anim
	var sk := an.skel
	var a := PackedFloat32Array()
	_f("frame", 1)
	a.append(f)
	_f("t", 1)
	a.append(session.ticks / 120.0)
	_f("state", 1)
	a.append(sim.state)
	_f("pos", 3)
	_v(a, sim.pos)
	_f("up", 3)
	_v(a, sim.up)
	_f("fwd", 3)
	_v(a, sim.fwd)
	_f("vel", 3)
	_v(a, sim.vel)
	_f("frame_pos", 3)
	_v(a, an.frame_pos)
	for k: String in ["manual", "push_t", "air_t", "grind_t", "bal", "time"]:
		_f(k, 1)
		a.append(_num(sim, k))
	_f("planted", 1)
	a.append(1.0 if an.planted else 0.0)
	_f("falling", 1)
	a.append(1.0 if session.fall.active else 0.0)
	_f("cam", 12)
	_xf(a, session.cam.global_transform)
	_f("fov", 1)
	a.append(session.cam.fov)
	_f("cut", 1)
	a.append(session.since_cut)
	_f("board", 12)
	_xf(a, an.board.global_transform)
	_f("skel", 12)
	_xf(a, sk.global_transform)
	_f("bones", bones * 12)
	for b in bones:
		_xf(a, sk.get_bone_global_pose(b))
	_f("skinned", skinned.size() * 13)
	for s: Array in skinned:
		var mi: MeshInstance3D = s[0]
		_xf(a, mi.global_transform)
		a.append(1.0 if mi.is_visible_in_tree() else 0.0)
	_f("rigid", rigid.size() * 13)
	for mi: MeshInstance3D in rigid:
		_xf(a, mi.global_transform)
		a.append(1.0 if mi.is_visible_in_tree() else 0.0)
	var ns := 0
	for s: Array in skinned:
		for k in int(s[1]):
			a.append((s[0] as MeshInstance3D).get_blend_shape_value(k))
			ns += 1
	_f("shapes", ns)
	rows.store_buffer(a.to_byte_array())
	var pl: String = stage.zone_at(sim.pos).get("name", "")
	if places.is_empty() or places[-1][1] != pl:
		places.append([f, pl])
	if f in checks:
		_bake(f)
	rec_n += 1


## The engine's own answer to where the skinned vertices are (for the tests).
func _bake(f: int) -> void:
	if bake_file == null:
		bake_file = FileAccess.open(out + "/bake.bin", FileAccess.WRITE)
	for m: Dictionary in mesh_meta:
		if not m.skinned:
			continue
		var mi: MeshInstance3D = skinned[m.row][0]
		var am: ArrayMesh = mi.bake_mesh_from_current_skeleton_pose()
		for s in am.get_surface_count():
			bake_meta.append({"f": f, "mesh": m.name, "surface": s, "v": _put(bake_file, _floats(am.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]))})


# ---- afterwards -----------------------------------------------------------------------------------

var ground_meta: Array = []
var edge_meta: Array = []


func _ground() -> void:
	var f := FileAccess.open(out + "/ground.bin", FileAccess.WRITE)
	for n: Node in root.find_children("*", "CollisionShape3D", true, false):
		var cs: CollisionShape3D = n
		var b := cs.get_parent()
		if not (b is StaticBody3D) or cs.shape == null or cs.disabled:
			continue
		var fa := PackedVector3Array()
		if cs.shape is ConcavePolygonShape3D:
			fa = (cs.shape as ConcavePolygonShape3D).get_faces()
		else:
			fa = cs.shape.get_debug_mesh().get_faces()
		var g := cs.global_transform
		if not g.is_equal_approx(Transform3D.IDENTITY):
			for i in fa.size():
				fa[i] = g * fa[i]
		ground_meta.append({"surf": String(b.get_meta("surf", "")), "group": int(b.get_meta("group", 0)), "tris": fa.size() / 3, "at": _put(f, fa.to_byte_array())})
	f.close()
	for p: Variant in stage.edges.polys if stage.edges.get("polys") != null else []:
		var pts: Variant = p.get("pts") if p is Object else (p.get("pts", null) if p is Dictionary else null)
		if pts is PackedVector3Array:
			var l: Array = []
			for q: Vector3 in pts:
				l.append([q.x, q.y, q.z])
			edge_meta.append({"kind": String(p.get("kind")) if p is Object else String(p.get("kind", "")), "pts": l})


func _store_json(name_: String, d: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var f := FileAccess.open(out + "/" + name_, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()


func _meta() -> void:
	var sk := session.anim.skel
	var names: Array = []
	var parents: Array = []
	for b in bones:
		names.append(sk.get_bone_name(b))
		parents.append(sk.get_bone_parent(b))
	_store_json("meta.json", {"fields": fields, "frames": rec_n, "first": rec_from, "bones": names, "parents": parents, "meshes": mesh_meta, "ground": ground_meta,
		"edges": edge_meta, "said": said, "places": places, "bake": bake_meta, "states": SkaterSim.S.keys(), "goofy": session.sim.goofy,
		"cloth": "skinned"})
