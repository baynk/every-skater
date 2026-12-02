extends SceneTree
## Pictures of the place without anybody and anything written, with the title's own lens: for the one that stands behind the title on a first start.
##   godot --embedded --path game --resolution 1280x800 -s tools/ui/still.gd -- --out=DIR [--views=ABS.json]      (through tools/heavy.py and tools/gpu.py: still.py)
## views: [[name, [x, y, z], [x, y, z] looked at, degrees, shift]]; without it: the title's cameras and every start as it is seen when it is chosen.

func _initialize() -> void:
	_run.call_deferred()


func _opt(k: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.get_slice("=", 1)
	return ""


func _run() -> void:
	await process_frame
	var out := _opt("out")
	DirAccess.make_dir_recursive_absolute(out)
	var cam := Camera3D.new()
	cam.far = 900.0
	root.add_child(cam)
	cam.make_current()
	ArtDirector.setup_viewport(root)
	var st := LevelStage.new()
	root.add_child(st)
	await st.build()
	ArtDirector.setup_viewport(root)
	await ArtDirector.current.warm(null)
	cam.make_current()
	var views: Array = []
	if _opt("views") != "":
		views = JSON.parse_string(FileAccess.get_file_as_string(_opt("views")))
	else:
		var k := 0
		for c: Dictionary in st.meta.get("title_cams", []):
			views.append(["cam%d" % k, c.pos, c.look, 48.0])
			k += 1
		for s: Dictionary in st.meta.get("spawns", []):
			var d := Vector3(s.dir[0], s.dir[1], s.dir[2]).normalized()
			var e := Vector3(s.pos[0], s.pos[1], s.pos[2]) + Vector3.UP * 1.75 - d * 3.2
			var l := e + d * 10.0 + Vector3.DOWN * 0.9
			views.append([String(s.name if s.has("name") else s.id), [e.x, e.y, e.z], [l.x, l.y, l.z], 58.0])
	for v: Array in views:
		cam.fov = float(v[3])
		cam.look_at_from_position(Vector3(v[1][0], v[1][1], v[1][2]), Vector3(v[2][0], v[2][1], v[2][2]), Vector3.UP)
		# (to the left of the words there is nothing: what is looked at is turned to the right of the middle, as behind the title)
		if v.size() > 4:
			cam.rotate_object_local(Vector3.UP, deg_to_rad(float(v[4])))
		for i in 90:
			await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		im.save_png("%s/%s.png" % [out, String(v[0]).to_lower().replace(" ", "_").replace("'", "")])
		print("STILL ", v[0], " ", im.get_size())
	quit(0)
