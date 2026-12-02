extends SceneTree
## Twelve falls in the place itself as the player sees them (the game's own camera, the whole dressing), ten pictures a second, at the size
## a judge looks at them.
##   godot --fixed-fps 60 --audio-driver Dummy --resolution 800x450 --path game -s res://tests/t26_strip.gd -- --out ABS_DIR [--only flat,ledge] [--every 6] [--cols 6] [--cell 400x225] [--from -0.1] [--to 4.4] [--tag _x]
##   --pop flat:0.5,nose:1.2    he asks then to be put on his board (two taps, 0.22 s apart)
##   --late 1                   the pictures are made after everything of their moment (the moment he is put on his board is one of them)

## name, the number of a place of tests/t26_where.gd or a fall of its own
const EIGHT := [
	["flat", {"id": 9000, "name": "Plaza", "kind": "flat", "zone": "plaza", "way": "flat", "speed": 7.5, "air": false, "why": "Landed sideways", "bal": 1.0,
		"at": Vector3(-29.79, 5.0, -33.06), "dir": Vector3(0.951, 0.0, 0.309), "wait": 0.45}],
	["back", {"id": 9001, "name": "Plaza", "kind": "flat", "zone": "plaza", "way": "flat", "speed": 6.5, "air": false, "why": "Looped out of the manual", "bal": 1.0,
		"at": Vector3(-29.79, 5.0, -33.06), "dir": Vector3(0.951, 0.0, 0.309), "wait": 0.45}],
	["ledge", 186], ["rail", 59], ["stairs", 46], ["transition", 105], ["wall", 153], ["slow", 9], ["bank", 40],
	["crooked", {"id": 9002, "name": "Plaza", "kind": "flat", "zone": "plaza", "way": "flat", "speed": 8.0, "air": false, "why": "Came down crooked", "bal": 1.0,
		"at": Vector3(-29.79, 5.0, -33.06), "dir": Vector3(0.951, 0.0, 0.309), "wait": 0.45}],
	["nose", {"id": 9003, "name": "Plaza", "kind": "flat", "zone": "plaza", "way": "flat", "speed": 7.0, "air": false, "why": "Went over the nose", "bal": 1.0,
		"at": Vector3(-29.79, 5.0, -33.06), "dir": Vector3(0.951, 0.0, 0.309), "wait": 0.45}],
	["flip", {"id": 9004, "name": "Plaza", "kind": "flat", "zone": "plaza", "way": "flat", "speed": 6.0, "air": false, "why": "Board still turning", "bal": 1.0,
		"at": Vector3(-29.79, 5.0, -33.06), "dir": Vector3(0.951, 0.0, 0.309), "wait": 0.45}],
]

var w: RefCounted
var label: Label
var shots: Array[Image] = []
var every := 6
var t0 := -0.1
var t1 := 4.4
var k := 0
var due := false
var down := false        # he was down when the picture was made: one between, with the skater back on his board, would be neither
var now := 0.0
var rolls := 0.0
var due_t := 0.0
var rises := -1.0
var times: Array = []    # of the pictures, seconds since the fall began (-1: before it)


func _initialize() -> void:
	_run.call_deferred()


func _arg(a_: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(a_)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _run() -> void:
	await process_frame
	every = int(_arg("--every", "6"))
	t0 = float(_arg("--from", "-0.1"))
	t1 = float(_arg("--to", "4.4"))
	w = (load("res://tests/t26_where.gd") as GDScript).new()
	w.opts["show"] = "1"
	w.opts["after"] = _arg("--after", "0")
	await w.open(root, self)
	var s: Session = w.session
	if ArtDirector.current != null:
		ArtDirector.setup_viewport(root)
		ArtDirector.current.follow(s)
	s.cam.make_current()
	label = Label.new()
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	label.position = Vector2(8, 4)
	root.add_child(label)
	for i in 20:
		await process_frame
	RenderingServer.render_loop_enabled = false
	if _arg("--late", "0") == "1":
		var dr := Drawer.new()
		dr.process_priority = 5000
		dr.of = self
		root.add_child(dr)
	else:
		process_frame.connect(_draw_due)
	var by := {}
	for c: Dictionary in w.cases():
		by[int(c.id)] = c
	w.seen = _seen
	var only := _arg("--only", "")
	# (--ids 538,633: places of t26_where by their number, with how deep what was in something before the fall)
	var all_: Array = EIGHT.duplicate()
	for n: String in _arg("--ids", "").split(",", false):
		all_.append([n, int(n)])
		only += "," + n
	for e: Array in all_:
		if only != "" and not String(e[0]) in only.split(","):
			continue
		var c: Dictionary = e[1] if e[1] is Dictionary else by[int(e[1])]
		shots.clear()
		times.clear()
		rises = -1.0
		k = 0
		now = 0.0
		rolls = 0.0
		w.opts.erase("pop")
		for m: String in _arg("--pop", "").split(",", false):
			if m.get_slice(":", 0) == String(e[0]):
				w.opts["pop"] = m.get_slice(":", 1)
		await w.play(c.duplicate(), t1 + 0.1)
		await process_frame
		_sheet(e[0])
	quit(0)


func _seen(s: Session, _c: Dictionary) -> void:
	var t: float = s.fall.t if s.fall.active else t0
	if not s.fall.active and not shots.is_empty() and now > 0.1:
		# (he rolls again)
		rolls += 1.0 / 60.0
		if rolls > float(_arg("--after", "0")):
			return
		t = now + rolls
	elif t > t1:
		return
	if s.fall.active:
		now = t
		if s.fall.rising and rises < 0.0:
			rises = t
	k += 1
	if (k - 1) % every != 0:
		return
	if not s.fall.active and now < 0.1 and _arg("--ids", "") != "":
		print("%s before %.3f s: %s %.3f at %s | hips %s hands %s %s board %s" % [_c.id, s.sim.time, w.cur.get("now_part", ""), float(w.cur.get("now", 0.0)), w.cur.get("now_at", Vector3.ZERO), w._joint(RiderRig.HIPS), w._joint(RiderRig.LH), w._joint(RiderRig.RH), s.anim.board.global_position])
	label.text = "%.2f%s" % [t, (" on foot" if s.fall.walk != null else (" up" if s.fall.rising else ""))] if s.fall.active else ("%.2f rolls" % t if now > 0.1 else "")
	due = true
	due_t = t if s.fall.active or now > 0.1 else -1.0
	down = s.fall.active


func _draw_due() -> void:
	if not due:
		return
	due = false
	if down and not (w.session as Session).fall.active and _arg("--late", "0") != "1":
		return
	# (a picture made here is made before the moved nodes are told to the renderer: without this he was drawn a metre over his clothes in the picture he is put on his board)
	if _arg("--late", "0") == "1":
		_moved((w.session as Session).anim)
		(w.session as Session).cam.force_update_transform()
	RenderingServer.force_draw(false, float(every) / 60.0)
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var cs := _arg("--cell", "400x225").split("x")
	img.resize(int(cs[0]), int(cs[1]), Image.INTERPOLATE_LANCZOS)
	shots.append(img)
	times.append(snappedf(due_t, 0.01))


func _moved(n: Node) -> void:
	if n is Node3D:
		(n as Node3D).force_update_transform()
	if n is Skeleton3D:
		n.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)
	for c in n.get_children():
		_moved(c)


func _sheet(name: String) -> void:
	if shots.is_empty():
		return
	var cols := int(_arg("--cols", "6"))
	var sz := shots[0].get_size()
	var rows := int(ceil(shots.size() / float(cols)))
	var out := Image.create(sz.x * cols, sz.y * rows, false, Image.FORMAT_RGB8)
	for i in shots.size():
		out.blit_rect(shots[i], Rect2i(Vector2i.ZERO, sz), Vector2i((i % cols) * sz.x, (i / cols) * sz.y))
	var f := _arg("--out", "/tmp").path_join(name + _arg("--tag", "") + ".jpg")
	out.save_jpg(f, 0.82)
	var ft := FileAccess.open(f.get_basename() + ".txt", FileAccess.WRITE)
	ft.store_string(JSON.stringify({"cell": [sz.x, sz.y], "cols": cols, "times": times, "rises": snappedf(rises, 0.01)}))
	ft.close()
	print("saved ", f, " ", shots.size(), " pictures")


class Drawer extends Node:
	var of: SceneTree
	func _process(_dt: float) -> void:
		of._draw_due()
