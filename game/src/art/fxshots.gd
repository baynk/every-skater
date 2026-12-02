extends SceneTree
## Dust and stirred leaves at a few places, four moments each:
## godot --path game --resolution 1920x1080 --fixed-fps 60 -s res://src/art/fxshots.gd -- --out ABS_DIR --views ABS.json   (each view also has at, v, fx: land | scrape | grind | fell | leaves)

var out := ""
var views: Array = []
var cam: Camera3D
var stage: Node3D
var art: Node3D
var ready_ := false
var i := -1
var n := 0
const TAKE := [4, 10, 20, 36]


func _initialize() -> void:
	get_root().add_child.call_deferred((load("res://src/art/painter.gd") as GDScript).new())
	var a := OS.get_cmdline_user_args()
	for k in a.size():
		match a[k]:
			"--out": out = a[k + 1]
			"--views": views = JSON.parse_string(FileAccess.get_file_as_string(a[k + 1]))
	DirAccess.make_dir_recursive_absolute(out)
	_go.call_deferred()


func _go() -> void:
	stage = Node3D.new()
	get_root().add_child(stage)
	cam = Camera3D.new()
	cam.near = 0.06
	cam.far = 900.0
	stage.add_child(cam)
	cam.current = true
	art = await load("res://src/art/art_director.gd").dress(stage)
	art.setup_viewport(get_root())                   # as the game draws it: what is thin and fast must live through the frames being added up in time
	ready_ = true


func v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _process(dt: float) -> bool:
	if not ready_:
		return false
	if n <= 0:
		i += 1
		if i >= views.size():
			quit()
			return true
		n = 100
		var w: Dictionary = views[i]
		cam.fov = w.fov
		cam.look_at_from_position(v3(w.pos), v3(w.look), Vector3.UP)
		art.adapt_now()
	n -= 1
	var v: Dictionary = views[i]
	var k := 60 - n          # frames since it happened
	var p := v3(v.at)
	var s := v3(v.v)
	if v.fx == "leaves" and k >= 0 and k < 60:
		art.rider(p + s * (k - 14) / 60.0, s)
	if k == 0:
		match v.fx:
			"land": art.fx.landed(p, Vector3.UP, s, v.get("hard", 0.6), v.get("on", ""))
	if v.fx == "fell" and k >= 0 and k < 30 and k % 6 == 0:          # blow after blow, as a body comes down and slides
		art.fx.fell(p + s * k / 60.0, 0.9 - 0.02 * k, v.get("on", ""))
	if k >= 0 and k < 24:
		match v.fx:
			"scrape": art.fx.scraped(p + s * k / 60.0, s, dt, 0.8, v.get("on", ""))
			"grind": art.fx.grinding(p + s * k / 60.0, s, dt, v.get("on", ""))
	if k in TAKE:
		_take.call_deferred("%s_%02d" % [v.name, k])
	return false


func _take(nm: String) -> void:
	await RenderingServer.frame_post_draw
	get_root().get_texture().get_image().save_jpg(out.path_join(nm + ".jpg"), 0.93)
