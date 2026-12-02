extends SceneTree
## The columns and the ledge of cases/t62_filmer.gd, drawn: the same grounds (boxes of a kit, far above the level), the same rides, the game's own skater and filmer, and cam_judge.gd
## looking on. For pictures of what the judge calls a fault "in front" (rounds/04/limits/put_back.md, rows 34, 36, 57).
##   godot --embedded -d --ignore-error-breaks --audio-driver Dummy --fixed-fps 60 --resolution 1280x720 --path game -s res://tests/cam_columns.gd -- --out ABSDIR --rides I,J,... [--every 3] [--set NAME=VALUE,...] [--cam ABS.gd] [--dry]
##   --list: the rides and their numbers. --dry: nothing is drawn, only the judge's faults. One line FAULT|ride|kind|from|to|n|worst|words for each.

const J := preload("res://tests/cam_judge.gd")
const Riders := preload("res://tests/cam_riders.gd")
const AT := Vector3(0, 80, 0)
const F := Vector3(0, 0, -1)

var session: Session
var stage: LevelStage


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _bone(b: int) -> Vector3:
	return session.anim.global_transform * session.anim.rig.bone_global(b).origin


## The rides of test_by_a_column, test_round_a_column, test_between_columns, test_along_a_ledge: {name, ground, pos, speed, secs, keys}.
func _rides() -> Array:
	var out: Array = []
	var cols: Array = []
	for off: float in [-1.5, -1.0, -0.7, 0.7, 1.0, 1.5, -1.3, -0.8, 0.8, 1.3]:
		for wide: float in [0.16, 0.7]:
			cols.append([cols.size() * 14.0 - 60.0, off, wide])
	for r: Array in cols:
		for v: float in [3.0, 6.0]:
			out.append({"name": "column %.2f wide at %.1f, %.0f m/s" % [r[2], r[1], v], "ground": "columns", "cols": [r], "pos": Vector3(r[0], 0, 5.0 + v * 0.6), "speed": v, "secs": 1.0 + 12.0 / v, "keys": func(_i: SimInput, _t: float, _s: SkaterSim): pass})
	for r: Array in cols:
		for q: Vector2 in [Vector2(3.0, 1.0), Vector2(5.5, 1.0), Vector2(6.0, 1.0), Vector2(3.0, -1.0), Vector2(6.0, -1.0)]:
			var v := q.x
			var turn := q.y * signf(float(r[1]))
			out.append({"name": "round a column %.2f wide at %.1f, %.1f m/s%s" % [r[2], r[1], v, ", away from it" if q.y < 0.0 else ""], "ground": "columns", "cols": [r], "pos": Vector3(r[0], 0, 2.0 + v * 0.6), "speed": v, "secs": 1.0 + 9.0 / v,
				"keys": func(i: SimInput, _t: float, s: SkaterSim): i.x = turn * 0.8 if s.pos.z - AT.z < -4.4 and s.pos.z - AT.z > -14.0 else 0.0})
	for x: float in [-1.0, 0.0, 1.0]:
		for v: float in [3.5, 6.5]:
			out.append({"name": "between columns at %.0f, %.1f m/s" % [x, v], "ground": "rows", "pos": Vector3(x, 0, 16.0), "speed": v, "secs": 22.0 / v, "keys": func(_i: SimInput, _t: float, _s: SkaterSim): pass})
			out.append({"name": "slalom from %.0f, %.1f m/s" % [x, v], "ground": "rows", "pos": Vector3(x, 0, 16.0), "speed": v, "secs": 22.0 / v, "keys": func(i: SimInput, t: float, _s: SkaterSim): i.x = 0.7 * sin(t * 2.0)})
	var k := 0
	for h: float in [0.35, 0.6, 1.0, 1.6]:
		var x0 := k * 24.0
		k += 1
		for v: float in [3.0, 6.0]:
			for came: float in [-1.0, 1.0]:
				out.append({"name": "along a %.2f m ledge, %.0f m/s (%+.0f)" % [h, v, came], "ground": "ledge", "ledge": [x0, h], "pos": Vector3(x0 + 0.3 + came * 0.95, 0, 14.0), "speed": v, "secs": 24.0 / v, "keys": func(_i: SimInput, _t: float, _s: SkaterSim): pass})
				out.append({"name": "round the end of a %.2f m ledge, %.0f m/s (%+.0f)" % [h, v, came], "ground": "ledge", "ledge": [x0, h], "pos": Vector3(x0 + 0.3 + came * 2.2, 0, 12.0), "speed": v, "secs": 22.0 / v,
					"keys": func(i: SimInput, _t: float, s: SkaterSim):
						var p := s.pos - AT
						var want: float = (x0 + 0.3 - came * 1.1) if p.z < 9.5 else (x0 + 0.3 + came * 2.2)
						i.x = clampf((want - p.x) * 0.9 - s.vel.x * 0.55, -1.0, 1.0)})
	return out


func _ground(k: TestKit, r: Dictionary) -> void:
	k.plane("concrete", -120, -140, 420, 80)
	if r.ground == "columns":
		for c: Array in r.cols:
			k.box("brick", Vector3(c[0] + c[1] - c[2] * 0.5, 0, -4.0 - c[2] * 0.5), Vector3(c[0] + c[1] + c[2] * 0.5, 4.0, -4.0 + c[2] * 0.5), false)
	elif r.ground == "rows":
		for z in 12:
			for x: float in [-2.0, 2.0]:
				k.box("brick", Vector3(x - 0.35, 0, 4.0 - z * 5.0 - 0.35), Vector3(x + 0.35, 3.0, 4.0 - z * 5.0 + 0.35), false)
	else:
		k.box("brick", Vector3(r.ledge[0], 0, -60), Vector3(r.ledge[0] + 0.6, r.ledge[1], 4.0), false)


func _draw(k: TestKit) -> void:
	for surf: String in k.tris:
		var v: PackedVector3Array = k.tris[surf]
		var n := PackedVector3Array()
		for i in range(0, v.size(), 3):
			var m := (v[i + 1] - v[i]).cross(v[i + 2] - v[i]).normalized() * -1.0
			n.append_array(PackedVector3Array([m, m, m]))
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.46, 0.45, 0.43) if surf == "concrete" else Color(0.20, 0.195, 0.185)
		mat.roughness = 0.9
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		if surf == "concrete":
			# (a grid a metre wide, for the ground to be seen going by)
			var im := Image.create(64, 64, false, Image.FORMAT_RGB8)
			im.fill(Color(0.46, 0.45, 0.43))
			for q in 64:
				im.set_pixel(q, 0, Color(0.36, 0.35, 0.34))
				im.set_pixel(0, q, Color(0.36, 0.35, 0.34))
			mat.albedo_texture = ImageTexture.create_from_image(im)
			mat.albedo_color = Color.WHITE
			mat.uv1_triplanar = true
			mat.uv1_world_triplanar = true
			mat.uv1_scale = Vector3(0.5, 0.5, 0.5)
		mesh.surface_set_material(0, mat)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		k.root.add_child(mi)


func _run() -> void:
	await process_frame
	var all := _rides()
	if "--list" in OS.get_cmdline_user_args():
		for i in all.size():
			print("%d %s" % [i, all[i].name])
		quit(0)
		return
	stage = LevelStage.new()
	root.add_child(stage)
	await stage.build()
	session = Session.new()
	root.add_child(session)
	session.setup(stage, Hero.build())
	session.cam.make_current()
	for kv in _arg("--set", "").split(",", false):
		session.cam.set(kv.get_slice("=", 0), float(kv.get_slice("=", 1)))
	var dry := "--dry" in OS.get_cmdline_user_args()
	var late: Node = Riders.Late.new()
	late.process_priority = 1000
	root.add_child(late)
	DirAccess.make_dir_recursive_absolute(_arg("--out", ""))
	var every := int(_arg("--every", "3"))
	var world := Node3D.new()
	root.add_child(world)
	RenderingServer.render_loop_enabled = false
	for which in _arg("--rides", "0").split(",", false):
		var r: Dictionary = all[int(which)]
		var k := TestKit.new(world)
		k.root.position = AT
		_ground(k, r)
		k.commit()
		if not dry:
			_draw(k)
		await physics_frame
		await physics_frame
		await physics_frame
		var p: Vector3 = AT + (r.pos as Vector3)
		session.begin({"pos": [p.x, p.y, p.z], "dir": [0.0, 0.0, -1.0], "speed": r.speed}, 9999.0)
		session.listening = false
		var m := {"t": 0.0}
		session.ext = func(inp: SimInput, dt: float):
			inp.clear()
			session.sim.push_rest = 9.0
			(r.keys as Callable).call(inp, m.t, session.sim)
			m.t += dt
		# (--judge res://tests/...: another judge, an older one)
		var judge: Variant = (J if _arg("--judge", "") == "" else load(_arg("--judge", ""))).new()
		judge.setup(session.sim.wq, {})
		judge.every = 1
		judge.play(r.name)
		RenderingServer.render_loop_enabled = not dry
		for f in int(float(r.secs) * 60.0):
			await late.seen
			var an := session.anim
			var bt := an.board.global_transform
			var pts := PackedVector3Array([_bone(RiderRig.HEAD), _bone(RiderRig.CHEST), _bone(RiderRig.HIPS), _bone(RiderRig.LH), _bone(RiderRig.RH), _bone(RiderRig.LLL),
				_bone(RiderRig.RLL), _bone(RiderRig.LF), _bone(RiderRig.RF), bt * Vector3(0, 0.08, -0.38), bt * Vector3(0, 0.08, 0.38), an.frame_pos, an.frame_basis.y, session.sim.body_vel()])
			if f >= 30:
				judge.frame(session.sim, session.cam.global_transform, session.cam.fov, pts, session.fall.active)
			else:
				judge.f += 1
			if not dry and f % every == 0:
				await RenderingServer.frame_post_draw
				var im := root.get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				im.save_jpg(_arg("--out", "").path_join("r%03d_%04d.jpg" % [int(which), f]), 0.9)
		judge.cut()
		RenderingServer.render_loop_enabled = false
		for x: Dictionary in judge.faults:
			print("FAULT|%s|%s|%s|%d|%d|%d|%.2f|%s" % [which, r.name, x.kind, x.from, x.to, x.n, x.worst, x.words])
		print("RIDE|%s|%s|%d pictures" % [which, r.name, int(float(r.secs) * 60.0)])
		session.ext = Callable()
		k.root.queue_free()
		await process_frame
		await physics_frame
	quit(0)
