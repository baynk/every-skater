extends SceneTree
## What each wet patch mirrors: five sides of a box photographed from just over the middle of it, in the light as it is (half floats, nothing done to them).
## ART_WORK=... godot --path GAME --resolution 320x320 -s tools/art/gd/mirror.gd        -> work/art/wet/<n>_<side>.bin

const FACE := 320
const SIDES := {"px": [Vector3(1, 0, 0), Vector3(0, 1, 0)], "nx": [Vector3(-1, 0, 0), Vector3(0, 1, 0)], "pz": [Vector3(0, 0, 1), Vector3(0, 1, 0)], "nz": [Vector3(0, 0, -1), Vector3(0, 1, 0)],
	"py": [Vector3(0, 1, 0), Vector3(0, 0, 1)]}
var work := OS.get_environment("ART_WORK")
var vp: SubViewport
var cam: Camera3D
var art: Node3D
var spots: Array = []
var jobs: Array = []
var wait := -1


func _initialize() -> void:
	spots = JSON.parse_string(FileAccess.get_file_as_string(work + "/geo/wet.json"))
	DirAccess.make_dir_recursive_absolute(work + "/wet")
	_go.call_deferred()


func _go() -> void:
	var stage := Node3D.new()
	get_root().add_child(stage)
	var c := Camera3D.new()
	stage.add_child(c)
	c.current = true
	art = await (load("res://src/art/art_director.gd") as GDScript).dress(stage)
	for n in art.find_children("x_skin_wet*", "Node3D", true, false):
		n.visible = false
	vp = SubViewport.new()
	vp.size = Vector2i(FACE, FACE)
	vp.use_hdr_2d = true
	vp.own_world_3d = false
	vp.world_3d = get_root().world_3d
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	get_root().add_child(vp)
	cam = Camera3D.new()
	cam.fov = 90.0
	cam.near = 0.03
	cam.far = 900.0
	var e: Environment = art.env.duplicate()
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.tonemap_exposure = 1.0
	e.glow_enabled = false
	e.adjustment_enabled = false
	cam.environment = e
	vp.add_child(cam)
	cam.current = true
	for k in spots.size():
		for s: String in SIDES:
			jobs.append([k, s])
	art.set_process(false)
	_next()


func _next() -> void:
	if jobs.is_empty():
		print("mirrors done")
		quit()
		return
	var j: Array = jobs[0]
	var q: Dictionary = spots[j[0]]
	var p := Vector3(q.c[0], q.c[1] + 0.05, q.c[2])
	var s: Array = SIDES[j[1]]
	cam.look_at_from_position(p, p + s[0], s[1])
	# the main camera stays near, so that what is drawn by distance is drawn here too
	get_root().get_camera_3d().global_position = p + Vector3(0, 1.5, 0)
	wait = 6


func _process(_dt: float) -> bool:
	if wait > 0:
		wait -= 1
		if wait == 0:
			wait = -1
			_take()
	return false


func _take() -> void:
	await RenderingServer.frame_post_draw
	var j: Array = jobs.pop_front()
	var im := vp.get_texture().get_image()
	if im.get_format() != Image.FORMAT_RGBAH:
		im.convert(Image.FORMAT_RGBAH)
	var f := FileAccess.open(work + "/wet/%d_%s.bin" % [j[0], j[1]], FileAccess.WRITE)
	f.store_buffer(im.get_data())
	f.close()
	_next()
