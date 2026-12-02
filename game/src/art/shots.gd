extends SceneTree
## Render the art viewpoints: godot --path game --resolution 1920x1080 -s res://src/art/shots.gd -- --out ABS_DIR --views ABS.json [--only a,b] [--time] [--set con=1.34,sc=0.34,sl=0.34,...]

var views: Array = []
var out := ""
var only := PackedStringArray()
var timing := false
var hide := PackedStringArray()
var ev := 0.0
var off := PackedStringArray()
var sets := {}
var pick := Vector2(-1, -1)
var i := -1
var wait := 0
var cam: Camera3D
var stage: Node3D
var art: Node3D
var ready_ := false
var rows: Array = []


func _initialize() -> void:
	get_root().add_child.call_deferred((load("res://src/art/painter.gd") as GDScript).new())
	var a := OS.get_cmdline_user_args()
	for k in a.size():
		match a[k]:
			"--out": out = a[k + 1]
			"--views": views = JSON.parse_string(FileAccess.get_file_as_string(a[k + 1]))
			"--only": only = a[k + 1].split(",")
			"--time": timing = true
			"--hide": hide = a[k + 1].split(",")
			"--ev": ev = float(a[k + 1])
			"--no": off = a[k + 1].split(",")
			"--set":
				for q in a[k + 1].split(","):
					sets[q.get_slice("=", 0)] = float(q.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(out)
	if only.size() > 0:
		views = views.filter(func(v): return Array(only).any(func(o): return v.name.contains(o)))
	_go.call_deferred()


func _go() -> void:
	stage = Node3D.new()
	get_root().add_child(stage)
	cam = Camera3D.new()
	cam.near = 0.06
	cam.far = 900.0
	stage.add_child(cam)
	cam.current = true
	var A: GDScript = load("res://src/art/art_director.gd")
	var t := Time.get_ticks_msec()
	art = await A.dress(stage)
	print("dressed in ", Time.get_ticks_msec() - t, " ms")
	for n in art.find_children("*", "Node3D", true, false):
		for h in hide:
			if String(n.name).contains(h):
				n.visible = false
	if sets.has("ang"):
		art.sun.light_angular_distance = sets.ang
	if sets.has("blur"):
		art.sun.shadow_blur = sets.blur
	if sets.has("bias"):
		art.sun.shadow_bias = sets.bias
	if sets.has("nb"):
		art.sun.shadow_normal_bias = sets.nb
	if sets.has("q"):
		RenderingServer.directional_soft_shadow_filter_set_quality(int(sets.q))
	if sets.has("far"):
		art.sun.directional_shadow_max_distance = sets.far
	if sets.has("con"):
		art.env.tonemap_agx_contrast = sets.con
	if sets.has("sc") or sets.has("sl") or sets.has("sat"):
		art.env.adjustment_color_correction = A.grade(sets.get("sc", 0.36), sets.get("sat", 1.13), 1.0, sets.get("sl", 0.25))
	if sets.has("worldcast"):                      # every solid throws its own shadow, not the casters made for it
		for n in art.mesh_nodes:
			if not String(n.name).begins_with("x_skin") and not String(n.name).begins_with("x_windowpanes"):
				n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if sets.worldcast > 1.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		art.get_node("Casters").visible = false
	if sets.has("lens"):                           # nothing that grows nearer to the lens than this, at once (0: all of it, however near)
		for m in art.mats.values():
			if m is ShaderMaterial and m.get_shader_parameter("lens") != null or m is ShaderMaterial and m.shader.code.contains("lens_off"):
				m.set_shader_parameter("lens", Vector2(sets.lens, sets.lens + 0.001))
	if off.has("ssao"):
		art.env.ssao_enabled = false
	if off.has("sun"):
		art.sun.visible = false
	if off.has("glow"):
		art.env.glow_enabled = false
	if off.has("fog"):
		art.env.fog_enabled = false
	var dd := {"unshaded": Viewport.DEBUG_DRAW_UNSHADED, "lighting": Viewport.DEBUG_DRAW_LIGHTING, "overdraw": Viewport.DEBUG_DRAW_OVERDRAW, "wire": Viewport.DEBUG_DRAW_WIREFRAME, "normal": Viewport.DEBUG_DRAW_NORMAL_BUFFER}
	for k in dd:
		if off.has(k):
			get_root().debug_draw = dd[k]
	var vp := get_root()
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.use_taa = true
	RenderingServer.viewport_set_measure_render_time(get_root().get_viewport_rid(), true)
	ready_ = true


func _process(_d: float) -> bool:
	if not ready_:
		return false
	if wait > 0:
		wait -= 1
		if wait == 0:
			_take()
		return false
	i += 1
	if i >= views.size():
		if timing:
			var f := FileAccess.open(out.path_join("timing.json"), FileAccess.WRITE)
			f.store_string(JSON.stringify(rows, " "))
		quit()
		return true
	var v: Dictionary = views[i]
	cam.fov = v.fov
	cam.look_at_from_position(Vector3(v.pos[0], v.pos[1], v.pos[2]), Vector3(v.look[0], v.look[1], v.look[2]), Vector3.UP)
	art.set_process(false)
	art.adapt_now()
	if ev > 0.0:
		art.env.tonemap_exposure *= ev
	wait = 60 if i == 0 else 40
	return false


func _take() -> void:
	var vp := get_root().get_viewport_rid()
	var im := get_root().get_texture().get_image()
	var p := out.path_join(views[i].name + ".jpg")
	im.save_jpg(p, 0.93)
	var r := {"name": views[i].name, "gpu_ms": RenderingServer.viewport_get_measured_render_time_gpu(vp), "cpu_ms": RenderingServer.viewport_get_measured_render_time_cpu(vp),
		"vis_draws": RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"vis_prims": RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		"sh_draws": RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"sh_prims": RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		"tex_mb": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0,
		"buf_mb": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0,
		"draws": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"prims": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		"vram_mb": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0}
	rows.append(r)
	print(r)
