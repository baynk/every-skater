extends SceneTree
## What one material costs the first time (pipelines, libraries, ms), by how it comes into the picture. Every step has a shader text that has never been (a new uniform).
##   godot --embedded ... --path GAME -s tools/art/gd/shader_cost.gd -- --out=ABS.json [--steps=a,b,...]
## Read with tools/art/shader_cost.py, which counts in the system's log what was compiled in each step.

var rows: Array = []
var art: GDScript
var n := 0


func _initialize() -> void:
	_go.call_deferred()


func _opt(k: String, d := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.get_slice("=", 1)
	return d


func kinds() -> Array:
	return [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION].map(func(m: int) -> int: return int(Performance.get_monitor(m)))


func salted(path: String) -> ShaderMaterial:
	n += 1
	var s := Shader.new()
	s.code = (load(path) as Shader).code + "\n\nuniform float never_seen_%d_%d;\n" % [int(Time.get_unix_time_from_system()), n]
	var m := ShaderMaterial.new()
	m.shader = s
	return m


func step(name: String, pictures: int, act: Callable, each := Callable()) -> void:
	var t0 := Time.get_unix_time_from_system()
	var k0 := kinds()
	var u := Time.get_ticks_usec()
	act.call()
	var made := (Time.get_ticks_usec() - u) / 1000.0
	var ms: Array = []
	var last := Time.get_ticks_usec()
	for i in pictures:
		if each.is_valid():
			each.call(i)
		await process_frame
		var now := Time.get_ticks_usec()
		ms.append((now - last) / 1000.0)
		last = now
	var k1 := kinds()
	var d: Array = []
	for i in 5:
		d.append(k1[i] - k0[i])
	rows.append({"step": name, "from": t0, "to": Time.get_unix_time_from_system(), "made_ms": made, "late": ms.filter(func(x: float) -> bool: return x > 30.0), "kinds": d})
	print("STEP ", JSON.stringify(rows[-1]))


func box(m: Material, shadow := true, at := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	mi.material_override = m
	mi.position = at
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func rest(s: float) -> void:
	await create_timer(s).timeout


func _go() -> void:
	art = load("res://src/art/art_director.gd")
	art.setup_viewport(root)
	if _opt("prime") == "1":
		await art.prime(root)
	var a: Node3D = art.new()
	root.add_child(a)
	a._light()
	var c := Camera3D.new()
	root.add_child(c)
	c.look_at_from_position(Vector3(0, 2, 6), Vector3.ZERO)
	c.make_current()
	var path := _opt("shader", "res://art/shaders/world_panel.gdshader")
	for i in 60:
		await process_frame
	# what is common is there: a first one
	await step("first", 60, func() -> void: root.add_child(box(salted("res://art/shaders/prop.gdshader"))))
	await rest(3.0)
	if _opt("only") == "turn":
		# what is shown, what comes into a camera that turns, what a camera that sees nothing is followed by
		for kind: String in ["hidden and shown", "a camera that turns", "another camera"]:
			var b := box(salted(path), true, Vector3(0.0, 0.0, 14.0 if kind != "hidden and shown" else 1.0))
			b.visible = kind != "hidden and shown"
			var blind := Camera3D.new()
			blind.far = 0.06
			root.add_child(blind)
			blind.position = Vector3(0, -50, 0)
			if kind == "another camera":
				b.position = Vector3(-1.0, 0.0, 1.0)
				blind.make_current()
			await step(kind + ": added", 300, func() -> void: root.add_child(b))
			await step(kind + ": seen after 5 s", 60, func() -> void:
				if kind == "hidden and shown":
					b.visible = true
				elif kind == "a camera that turns":
					c.look_at_from_position(Vector3(0, 2, 6), Vector3(0, 0, 14))
				else:
					c.look_at_from_position(Vector3(0, 2, 6), Vector3.ZERO)
					c.make_current())
			await rest(2.0)
			c.look_at_from_position(Vector3(0, 2, 6), Vector3.ZERO)
			b.queue_free()
		_end()
		return
	await step("in view, throws a shadow", 60, func() -> void: root.add_child(box(salted(path), true, Vector3(1, 0, 0))))
	await rest(3.0)
	if _opt("only") != "fade":
		await step("in view, no shadow", 60, func() -> void: root.add_child(box(salted(path), false, Vector3(-1, 0, 0))))
	await rest(3.0)
	var h := box(salted(path), true, Vector3(2, 0, 0))
	h.visible = false
	await step("hidden, added", 300, func() -> void: root.add_child(h))
	await step("hidden, shown after 5 s", 60, func() -> void: h.visible = true)
	await rest(3.0)
	var o := box(salted(path), true, Vector3(0, 0, 60))
	await step("behind the camera, added", 300, func() -> void: root.add_child(o))
	await step("behind the camera, brought into view", 60, func() -> void: o.position = Vector3(-2, 0, 0))
	await rest(3.0)
	var l := box(salted(path), false, Vector3(0, 1, 0))
	l.layers = 1 << 18
	await step("on a layer nobody looks at, added", 300, func() -> void: root.add_child(l))
	await step("on a layer, shown after 5 s", 60, func() -> void: l.layers = 1)
	await rest(3.0)
	var v := box(salted(path), true, Vector3(0, -1, 0))
	await step("moving", 60, func() -> void: root.add_child(v), func(i: int) -> void: v.position.x = 0.03 * i)
	await rest(3.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = BoxMesh.new()
	mm.instance_count = 4
	for i in 4:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(i - 2, 2, 0)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = salted(path)
	await step("many", 60, func() -> void: root.add_child(mi))
	await rest(3.0)
	var p := ReflectionProbe.new()
	p.size = Vector3.ONE * 8.0
	p.enable_shadows = true
	p.update_mode = ReflectionProbe.UPDATE_ONCE
	await step("a mirror for what is there", 60, func() -> void: root.add_child(p))
	var h2 := box(salted(path), true, Vector3(2, 1, 0))
	h2.visible = false
	await step("with a mirror: hidden, added", 300, func() -> void: root.add_child(h2))
	await step("with a mirror: shown after 5 s", 60, func() -> void: h2.visible = true)
	await rest(2.0)
	var lf := box(salted("res://art/shaders/leaf.gdshader"), true, Vector3(2, 2, 0))
	lf.visible = false
	await step("a leaf: hidden, added", 300, func() -> void: root.add_child(lf))
	await step("a leaf: shown after 5 s", 60, func() -> void: lf.visible = true)
	await rest(2.0)
	# what fades out by distance (seen while it fades: 6 to 9 m)
	var fade := func(m: MeshInstance3D) -> void:
		m.visibility_range_end = 6.0
		m.visibility_range_end_margin = 3.0
		m.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	var f1 := box(salted(path), false, Vector3(1.0, 0.5, -0.8))
	f1.visible = false
	fade.call(f1)
	await step("fading by distance: hidden, added", 300, func() -> void: root.add_child(f1))
	await step("fading by distance: shown after 5 s", 60, func() -> void: f1.visible = true)
	await rest(2.0)
	var mat := salted(path)
	var f2 := box(mat, false, Vector3(1.0, 1.0, -0.8))
	f2.visible = false
	fade.call(f2)
	var twin := box(mat, false, Vector3(1.0, 1.0, -0.8))
	twin.visible = false
	twin.transparency = 0.5
	await step("the same with a half transparent twin: hidden, added", 300, func() -> void: root.add_child(f2); root.add_child(twin))
	await step("the same with a half transparent twin: shown after 5 s", 60, func() -> void: f2.visible = true)
	await rest(2.0)
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	root.use_taa = false
	root.scaling_3d_scale = 1.0
	await step("no scaler (what is there already)", 60, func() -> void: pass)
	await rest(3.0)
	await step("no scaler, in view, throws a shadow", 60, func() -> void: root.add_child(box(salted(path), true, Vector3(3, 0, 0))))
	await rest(2.0)
	_end()


func _end() -> void:
	var f := FileAccess.open(_opt("out"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"pid": OS.get_process_id(), "rows": rows}))
	f.close()
	quit()
