extends SceneTree
## Contact sheets of the falls of the lab, ten pictures a second, to lay beside real ones.
##   godot --fixed-fps 60 --resolution 320x240 --path game -s res://tests/t26_film.gd -- --only NAME[,NAME] --out DIR [--every 6] [--cols 10] [--cell 220x165] [--from -0.3] [--to 4.5] [--view side|game|front|back] [--near 4.2]

var L: GDScript
var lab := {}
var cam: Camera3D
var label: Label
var shots: Array[Image] = []
var eye := Vector3.ZERO
var look := Vector3.ZERO
var side := Vector3.RIGHT
var t_bail := 0.0
var t0 := 0.0
var t1 := 0.0
var n := 0
var every := 6
var view := "side"
var near := 4.2
var cell := Vector2i(220, 165)
var due := false
var down := false


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	await process_frame
	every = int(_arg("--every", "6"))
	view = _arg("--view", "side")
	near = float(_arg("--near", "4.2"))
	var cs := _arg("--cell", "220x165").split("x")
	cell = Vector2i(int(cs[0]), int(cs[1]))
	root.size = cell
	root.msaa_3d = Viewport.MSAA_4X
	L = load("res://tests/t26_lab.gd")
	var holder := Node3D.new()
	root.add_child(holder)
	lab = await L.open(holder, true)
	cam = Camera3D.new()
	cam.fov = 38.0
	root.add_child(cam)
	label = Label.new()
	label.add_theme_font_size_override("font_size", 72)
	label.add_theme_color_override("font_color", Color.BLACK)
	label.position = Vector2(3, 0)
	root.add_child(label)
	process_frame.connect(_draw_due)
	var only := _arg("--only", "")
	for c: Dictionary in L.cases():
		var hit := only == ""
		for w in only.split(","):
			hit = hit or String(c.name) == w
		if not hit:
			continue
		lab.probe.each = Callable()
		var first: Dictionary = await L.stage(lab, c, self, 0.04)
		if not first.note.has("bail"):
			print(c.name, " did not fall")
			continue
		t_bail = first.note.bail.t
		t0 = t_bail + float(_arg("--from", "-0.3"))
		t1 = t_bail + float(_arg("--to", "4.5"))
		shots.clear()
		n = 0
		var d: Vector3 = first.note.bail.vel
		d.y = 0.0
		if d.length() < 0.3:
			d = c.dir
		side = d.normalized().cross(Vector3.UP)
		if view == "front":
			side = d.normalized()
		if view == "back":
			side = -d.normalized()
		if view == "game":
			lab.session.cam.make_current()
		else:
			cam.make_current()
		lab.probe.each = _shot
		var rec: Dictionary = await L.stage(lab, c, self, float(_arg("--to", "4.5")) + 0.1)
		var m: Dictionary = L.measure(rec, lab.session.sim.wq)
		print((load("res://tests/t26_dump.gd") as GDScript).line(m))
		_sheet(c.name)
	quit(0)


func _shot(s: Session, _k: int) -> void:
	var t := s.sim.time
	if t < t0 or t > t1:
		return
	var hips: Vector3 = s.anim.global_transform * (s.anim.rig.g[RiderRig.HIPS] as Transform3D).origin
	if n == 0:
		look = hips
	look = hips if look.distance_to(hips) > 2.0 else look.lerp(hips, 0.16)
	n += 1
	if (n - 1) % every != 0:
		return
	if view != "game":
		cam.global_position = look + side * near + Vector3.UP * 0.75
		cam.look_at(look + Vector3.UP * 0.05)
	label.text = "%.2f%s" % [t - t_bail, " up" if s.fall.active and s.fall.rising else ""]
	due = true
	down = s.fall.active


## The picture is taken when everything of it is in place: at the beginning of the next (not the one on which he is put back on his board).
func _draw_due() -> void:
	if not due:
		return
	due = false
	if down and not (lab.session as Session).fall.active:
		return
	RenderingServer.force_draw(false, float(every) / 60.0)
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	shots.append(img)


func _sheet(name: String) -> void:
	var cols := int(_arg("--cols", "10"))
	if shots.is_empty():
		return
	var sz := shots[0].get_size()
	var rows := int(ceil(shots.size() / float(cols)))
	var out := Image.create(sz.x * cols, sz.y * rows, false, Image.FORMAT_RGB8)
	for i in shots.size():
		out.blit_rect(shots[i], Rect2i(Vector2i.ZERO, sz), Vector2i((i % cols) * sz.x, (i / cols) * sz.y))
	var f := _arg("--out", "/tmp").path_join(name.replace(" ", "_").replace(".", "") + _arg("--tag", "") + ".jpg")
	out.save_jpg(f, 0.78)
	print("saved ", f, " ", shots.size(), " pictures")
