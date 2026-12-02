extends SceneTree
## Frame times at the art viewpoints with vsync off:
## godot --path game --resolution 2560x1440 --disable-vsync -s res://src/art/bench.gd -- --out ABS.json --views ABS.json [--only a,b] [--no ssao,...] [--hide names] [--frames 150] [--scale 0.75] [--mode none|taa|mfxt|mfxs|fsr2]
## Each row: median and 95th percentile of the time between frames (ms), draws and primitives, visible and shadow.

var out := ""
var views: Array = []
var only := PackedStringArray()
var off := PackedStringArray()
var hide := PackedStringArray()
var frames := 150
var scale := 1.0
var mode := "none"
var stage: Node3D
var cam: Camera3D
var art: Node3D
var ready_ := false
var i := -1
var n := 0
var last := 0
var dts := PackedFloat32Array()
var rows: Array = []


func _initialize() -> void:
	get_root().add_child.call_deferred((load("res://src/art/painter.gd") as GDScript).new())
	var a := OS.get_cmdline_user_args()
	for k in a.size():
		match a[k]:
			"--out": out = a[k + 1]
			"--views": views = JSON.parse_string(FileAccess.get_file_as_string(a[k + 1]))
			"--only": only = a[k + 1].split(",")
			"--no": off = a[k + 1].split(",")
			"--hide": hide = a[k + 1].split(",")
			"--frames": frames = int(a[k + 1])
			"--scale": scale = float(a[k + 1])
			"--mode": mode = a[k + 1]
	if only.size() > 0:
		views = views.filter(func(v): return Array(only).any(func(o): return v.name.contains(o)))
	_go.call_deferred()


func _go() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	stage = Node3D.new()
	get_root().add_child(stage)
	cam = Camera3D.new()
	cam.near = 0.06
	cam.far = 900.0
	stage.add_child(cam)
	cam.current = true
	var A: GDScript = load("res://src/art/art_director.gd")
	art = await A.dress(stage)
	for q in art.find_children("*", "Node3D", true, false):
		for h in hide:
			if String(q.name).contains(h):
				q.visible = false
	var vp := get_root()
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.use_taa = mode == "taa"
	vp.scaling_3d_mode = {"none": Viewport.SCALING_3D_MODE_BILINEAR, "taa": Viewport.SCALING_3D_MODE_BILINEAR, "mfxt": Viewport.SCALING_3D_MODE_METALFX_TEMPORAL, "mfxs": Viewport.SCALING_3D_MODE_METALFX_SPATIAL, "fsr2": Viewport.SCALING_3D_MODE_FSR2}[mode]
	vp.scaling_3d_scale = scale
	if off.has("ssao"):
		art.env.ssao_enabled = false
	if off.has("shadow"):
		art.sun.shadow_enabled = false
	if off.has("glow"):
		art.env.glow_enabled = false
	if off.has("fog"):
		art.env.fog_enabled = false
	if off.has("sun"):
		art.sun.visible = false
	if off.has("pcss"):
		art.sun.light_angular_distance = 0.0
	if off.has("softq"):
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
	if off.has("hardq"):
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
	if off.has("blend"):
		art.sun.directional_shadow_blend_splits = false
	if off.has("sh2k"):
		RenderingServer.directional_shadow_atlas_set_size(2048, true)
	if off.has("sh16"):
		RenderingServer.directional_shadow_atlas_set_size(4096, true)
	if off.has("far90"):
		art.sun.directional_shadow_max_distance = 90.0
	if off.has("ssaoq"):
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 1, 50.0, 300.0)
	if off.has("grade"):
		art.env.adjustment_enabled = false
	ready_ = true


func _process(_d: float) -> bool:
	if not ready_:
		return false
	var now := Time.get_ticks_usec()
	if n > 0:
		n -= 1
		if n < frames:
			dts.append((now - last) / 1000.0)
		last = now
		if n == 0:
			_row()
		return false
	i += 1
	if i >= views.size():
		var f := FileAccess.open(out, FileAccess.WRITE)
		f.store_string(JSON.stringify(rows, " "))
		f.close()
		quit()
		return true
	var v: Dictionary = views[i]
	cam.fov = v.fov
	cam.look_at_from_position(Vector3(v.pos[0], v.pos[1], v.pos[2]), Vector3(v.look[0], v.look[1], v.look[2]), Vector3.UP)
	dts.clear()
	n = frames + (60 if i == 0 else 25)
	last = now
	return false


func _row() -> void:
	dts.sort()
	var vp := get_root().get_viewport_rid()
	var g := func(t, k): return RenderingServer.viewport_get_render_info(vp, t, k)
	var V := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
	var S := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
	var D := RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME
	var P := RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME
	var r := {"name": views[i].name, "ms": snappedf(dts[dts.size() / 2], 0.01), "p95": snappedf(dts[int(dts.size() * 0.95)], 0.01), "min": snappedf(dts[0], 0.01),
		"vis_draws": g.call(V, D), "vis_prims": g.call(V, P), "sh_draws": g.call(S, D), "sh_prims": g.call(S, P)}
	rows.append(r)
	print(r)
