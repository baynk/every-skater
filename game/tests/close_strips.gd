extends "res://tests/cloth_audit.gd"
## Contact sheets of the skater, close, from several sides at once (needs a window):
##   godot --fixed-fps 60 --path game --resolution 320x180 -s res://tests/close_strips.gd -- --set ABS.json --out ABS_DIR [--sheets a,b]
## The set: a list of {"name", "play" (one of motion_audit's, "(goofy)" after it for the other stance; or "fall NAME" of cloth_audit's),
##   "at": [frames], "from": [degrees round him, 0 = into his front, 90 = his left, 180 = behind],
##   "dist": 1.9, "look": 0.8, "over": 0.15, "fov": 40, "size": [320, 400], "shade": false, "head": false,
##   "hips": true or "bone": "RightUpperArm" (what they look at, "look" above it)}
## One sheet each: a row per side, a column per frame.

var sets: Array = []
var out_dir := ""
var only_sheets := ""
var vps: Array[SubViewport] = []
var lamp: DirectionalLight3D
var envr: Environment
var by_play := {}
var kept := {}
var world_made := false


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size() - 1:
		match a[i]:
			"--set":
				sets = JSON.parse_string(FileAccess.get_file_as_string(a[i + 1]))
			"--out":
				out_dir = a[i + 1]
			"--sheets":
				only_sheets = a[i + 1]
	part = "none"
	super._initialize()


func _light_up(kit: TestKit) -> void:
	lamp = DirectionalLight3D.new()
	lamp.rotation_degrees = Vector3(-38, 40, 0)
	lamp.shadow_enabled = true
	lamp.directional_shadow_max_distance = 14.0
	lamp.light_energy = 1.5
	lamp.light_color = Color(1.0, 0.94, 0.84)
	root.add_child(lamp)
	var we := WorldEnvironment.new()
	envr = Environment.new()
	envr.background_mode = Environment.BG_COLOR
	envr.background_color = Color(0.50, 0.56, 0.62)
	envr.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	envr.ambient_light_color = Color(0.72, 0.80, 0.92)
	envr.ambient_light_energy = 0.6
	envr.tonemap_mode = Environment.TONE_MAPPER_AGX
	we.environment = envr
	root.add_child(we)
	for s in kit.tris:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v in kit.tris[s]:
			st.add_vertex(v)
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.42, 0.41, 0.40)
		m.roughness = 0.9
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		root.add_child(mi)


func _eyes(n: int, size: Vector2i) -> void:
	while vps.size() < n:
		var v := SubViewport.new()
		v.msaa_3d = Viewport.MSAA_4X
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		v.positional_shadow_atlas_size = 0
		root.add_child(v)
		v.world_3d = root.world_3d
		var c := Camera3D.new()
		c.near = 0.05
		v.add_child(c)
		c.make_current()
		vps.append(v)
	for i in vps.size():
		vps[i].size = size
		vps[i].render_target_update_mode = SubViewport.UPDATE_ALWAYS if i < n else SubViewport.UPDATE_DISABLED


func _snap(sk: Skeleton3D, key: String, f: int) -> void:
	for s: Dictionary in by_play.get(key, []):
		var at: Array = s.at
		var col := -1
		for k in at.size():
			if int(at[k]) == f:
				col = k
		if col < 0:
			continue
		var size := Vector2i(int(s.get("size", [320, 400])[0]), int(s.get("size", [320, 400])[1]))
		var from: Array = s.from
		_eyes(from.size(), size)
		lamp.light_energy = 0.0 if s.get("shade", false) else 1.5
		envr.ambient_light_energy = 0.75 if s.get("shade", false) else 0.6
		var hips := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Hips")).origin
		var fw := sk.global_basis.z
		fw.y = 0.0
		if s.get("board", false) or fw.length() < 0.3:
			fw = Vector3(0, 0, 1)
		var p := Vector3(sk.global_position.x, sk.global_position.y, sk.global_position.z) + Vector3(0, float(s.get("look", 0.88)), 0)
		if s.get("hips", false):
			p = hips + Vector3(0, float(s.get("look", 0.0)), 0)
		if s.has("bone"):
			p = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(s.bone)).origin + Vector3(0, float(s.get("look", 0.0)), 0)
		for i in from.size():
			var c: Camera3D = vps[i].get_camera_3d()
			c.fov = float(s.get("fov", 40.0))
			c.global_position = p + fw.normalized().rotated(Vector3.UP, deg_to_rad(float(from[i]))) * float(s.get("dist", 2.55)) + Vector3(0, float(s.get("over", 0.15)), 0)
			c.look_at(p)
		await process_frame
		await process_frame
		RenderingServer.force_draw(true, 1.0 / 60.0)
		if not kept.has(s.name):
			kept[s.name] = Image.create(size.x * at.size(), size.y * from.size(), false, Image.FORMAT_RGB8)
		for i in from.size():
			var im := vps[i].get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			(kept[s.name] as Image).blit_rect(im, Rect2i(Vector2i.ZERO, size), Vector2i(col * size.x, i * size.y))


func _shoot(sk: Skeleton3D, nm: String, f: int) -> void:
	await _snap(sk, nm, f)


func _moves(_wq: WorldQuery, _es: EdgeSet) -> void:
	pass


func _run() -> void:
	await process_frame
	var kit := build()
	_light_up(kit)
	await physics_frame
	await physics_frame
	var es := EdgeSet.new()
	for e in last_edges:
		es.add_polyline(e.pts, e.kind, e.surf, e.out, e.up, e.width)
	es.build()
	var wq := WorldQuery.new(root.get_world_3d())
	DirAccess.make_dir_recursive_absolute(out_dir)
	var falls_wanted := false
	for s: Dictionary in sets:
		if only_sheets != "" and not (String(s.name) in only_sheets.split(",")):
			continue
		if not by_play.has(s.play):
			by_play[s.play] = []
		by_play[s.play].append(s)
		falls_wanted = falls_wanted or String(s.play).begins_with("fall ")
	for goofy: bool in [false, true]:
		for sc: Array in scenarios():
			var nm: String = sc[0] + (" (goofy)" if goofy else "")
			if not by_play.has(nm):
				continue
			every = 100000
			var last := 0
			for s: Dictionary in by_play[nm]:
				for f in s.at:
					last = maxi(last, int(f))
			var cut: Array = sc.duplicate()
			cut[4] = minf(float(sc[4]), (last + 2) / 60.0)
			await _move(cut, nm, goofy, wq, es, 60, Callable())
			for s: Dictionary in by_play[nm]:
				if kept.has(s.name):
					(kept[s.name] as Image).save_jpg("%s/%s.jpg" % [out_dir, s.name], 0.9)
					kept.erase(s.name)
					print("made ", s.name)
	if falls_wanted:
		every = 100000
		await _falls()
		for p: String in by_play:
			for s: Dictionary in by_play[p]:
				if kept.has(s.name):
					(kept[s.name] as Image).save_jpg("%s/%s.jpg" % [out_dir, s.name], 0.9)
					print("made ", s.name)
	for v in vps:
		v.queue_free()
	quit(0)
