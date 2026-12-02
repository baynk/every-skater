extends SceneTree
## A moving camera, frame by frame, to judge shimmer, ghosting and pops:
## godot --path game --resolution 1920x1080 --fixed-fps 60 -s res://src/art/sweep.gd -- --out ABS_DIR --views ABS.json --only NAME [--mode none|taa|mfxt|mfxs|taa+mfxs|fsr2] [--sub 5120x2880] [--scale 0.75] [--msaa 0] [--frames 60] [--speed 4] [--yaw 0] [--every 1] [--crop x,y,w,h]

var out := ""
var views: Array = []
var only := ""
var mode := "taa"
var scale := 1.0
var msaa := 0
var frames := 60
var speed := 4.0
var yaw := 0.0
var every := 1
var crop := Rect2i()
var sub := Vector2i.ZERO
var bias := 0.0
var vp: Viewport
var cam: Camera3D
var stage: Node3D
var art: Node3D
var ready_ := false
var n := -45
var v: Dictionary


func _initialize() -> void:
	get_root().add_child.call_deferred((load("res://src/art/painter.gd") as GDScript).new())
	var a := OS.get_cmdline_user_args()
	for k in a.size():
		match a[k]:
			"--out": out = a[k + 1]
			"--views": views = JSON.parse_string(FileAccess.get_file_as_string(a[k + 1]))
			"--only": only = a[k + 1]
			"--mode": mode = a[k + 1]
			"--scale": scale = float(a[k + 1])
			"--msaa": msaa = int(a[k + 1])
			"--frames": frames = int(a[k + 1])
			"--speed": speed = float(a[k + 1])
			"--yaw": yaw = float(a[k + 1])
			"--every": every = int(a[k + 1])
			"--bias": bias = float(a[k + 1])
			"--sub": sub = Vector2i(int(a[k + 1].get_slice("x", 0)), int(a[k + 1].get_slice("x", 1)))
			"--crop":
				var c: PackedStringArray = a[k + 1].split(",")
				crop = Rect2i(int(c[0]), int(c[1]), int(c[2]), int(c[3]))
	DirAccess.make_dir_recursive_absolute(out)
	v = views.filter(func(q): return q.name.contains(only))[0]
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
	art = await A.dress(stage)
	vp = get_root()
	if sub.x > 0:
		var sv := SubViewport.new()
		sv.size = sub
		sv.world_3d = get_root().find_world_3d()
		sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		get_root().add_child(sv)
		cam.reparent(sv)
		cam.current = true
		get_root().disable_3d = true
		vp = sv
	vp.msaa_3d = msaa
	vp.use_taa = mode.contains("taa")
	vp.scaling_3d_mode = {"taa+mfxs": Viewport.SCALING_3D_MODE_METALFX_SPATIAL, "none": Viewport.SCALING_3D_MODE_BILINEAR, "taa": Viewport.SCALING_3D_MODE_BILINEAR, "mfxt": Viewport.SCALING_3D_MODE_METALFX_TEMPORAL, "mfxs": Viewport.SCALING_3D_MODE_METALFX_SPATIAL, "fsr2": Viewport.SCALING_3D_MODE_FSR2}[mode]
	vp.scaling_3d_scale = scale
	A.set_mip(bias)
	_place(0)
	art.adapt_now()
	ready_ = true


func _place(k: int) -> void:
	cam.fov = v.fov
	var p := Vector3(v.pos[0], v.pos[1], v.pos[2])
	var d := (Vector3(v.look[0], v.look[1], v.look[2]) - p).normalized()
	var f := Vector3(d.x, 0, d.z).normalized()
	p += f * speed * k / 60.0
	d = d.rotated(Vector3.UP, deg_to_rad(yaw) * k / 60.0)
	cam.look_at_from_position(p, p + d, Vector3.UP)


func _process(_d: float) -> bool:
	if not ready_:
		return false
	n += 1
	if n > 0 and (n - 1) % every == 0:
		var im := vp.get_texture().get_image()
		if crop.size.x > 0:
			im = im.get_region(crop)
		im.save_jpg(out.path_join("f%03d.jpg" % (n - 1)), 0.96)
	if n >= frames:
		quit()
		return true
	_place(maxi(n, 0))
	return false
