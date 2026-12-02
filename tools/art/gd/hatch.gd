extends SceneTree
## Is there a pattern in soft shadows? The same short rides of the lens past still things, drawn with each quality of the shadows' filter; pictures of the same places of the rides, as the game makes them (scaler, sharpener).
## godot --embedded -d --ignore-error-breaks --fixed-fps 60 --resolution 1920x1080 --path game -s ABS/tools/art/gd/hatch.gd -- --out=DIR [--sets=low,medium,high,ultra]   (tools/art/hatch.py reads them)

var RIDES := [["channel", Vector3(-2.0, 1.5, 27.0), Vector3(-5.0, 0.0, 22.0), Vector3(-4.0, 0.0, 0.0)],
	["hall", Vector3(14.0, 4.2, -4.0), Vector3(20.0, 2.6, -6.5), Vector3(3.0, 0.0, 0.0)],
	["yard", Vector3(-12.0, 6.2, -36.0), Vector3(-14.0, 5.0, -38.0), Vector3(-4.0, 0.0, 0.0)],
	["bay", Vector3(28.2, 0.9, 3.5), Vector3(28.9, -0.3, 8.0), Vector3(0.0, 0.0, 2.0)]]
const N := 64                          ## pictures a ride
const SHOTS := [60, 61, 62, 63]
const Q := {"hard": 0, "verylow": 1, "low": 2, "medium": 3, "high": 4, "ultra": 5}

var out := ""
var sets := PackedStringArray(["low", "medium", "high", "ultra"])
var cam: Camera3D
var art: Node3D
var ready_ := false
var k := 0                             ## which set
var r := 0                             ## which ride
var n := -30
var gpu := PackedFloat32Array()
var rows: Array = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rides="):
			RIDES = RIDES.filter(func(q: Array) -> bool: return a.substr(8).split(",").has(q[0]))
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--sets="):
			sets = a.substr(7).split(",")
	DirAccess.make_dir_recursive_absolute(out)
	get_root().add_child.call_deferred((load("res://src/art/painter.gd") as GDScript).new())
	_go.call_deferred()


func _go() -> void:
	var stage := Node3D.new()
	get_root().add_child(stage)
	cam = Camera3D.new()
	cam.near = 0.06
	cam.far = 900.0
	cam.fov = 62
	stage.add_child(cam)
	cam.current = true
	var A: GDScript = load("res://src/art/art_director.gd")
	art = await A.dress(stage)
	A.setup_viewport(get_root())
	art.set_process(false)
	if art.get("rectifier") != null:
		art.rectifier.set_process(false)
		art.rectifier.look(Vector3(29, 1, 4))
		art.rectifier.step(0.01)
	RenderingServer.viewport_set_measure_render_time(get_root().get_viewport_rid(), true)
	await process_frame
	_use()
	ready_ = true


func _use() -> void:
	var w := sets[k]
	var q: int = Q[w.get_slice(":", 0)]
	RenderingServer.directional_soft_shadow_filter_set_quality(q)
	RenderingServer.positional_soft_shadow_filter_set_quality(q)
	art.sun.shadow_blur = float(w.get_slice(":", 1)) if w.contains(":") else 1.6
	if art.get("rectifier") != null:
		art.rectifier.out_.shadow_blur = 4.2 / 1.6 * art.sun.shadow_blur


func _process(_dt: float) -> bool:
	if not ready_:
		return false
	var ride: Array = RIDES[r]
	if n == -30:
		cam.look_at_from_position(ride[1], ride[2], Vector3.UP)
		art.adapt_now()
	# what was drawn is taken before the lens goes on
	if n - 1 in SHOTS:
		get_root().get_texture().get_image().save_png(out.path_join("%s_%s_%d.png" % [ride[0], sets[k].replace(":", "_"), n - 1]))
	if n > 20:
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(get_root().get_viewport_rid()))
	if n > N:
		gpu.sort()
		rows.append({"ride": ride[0], "set": sets[k], "gpu_ms": gpu[gpu.size() / 2]})
		gpu.clear()
		n = -30
		r += 1
		if r >= RIDES.size():
			r = 0
			k += 1
			if k >= sets.size():
				var f := FileAccess.open(out.path_join("rows.json"), FileAccess.WRITE)
				f.store_string(JSON.stringify(rows, " "))
				f.close()
				quit()
				return true
			_use()
		return false
	var d: Vector3 = ride[3] * (maxf(n, 0.0) / 60.0)
	cam.look_at_from_position(ride[1] + d, ride[2] + d, Vector3.UP)
	n += 1
	return false
