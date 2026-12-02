extends SceneTree
## Pictures of a run that is played back, without what is written on it.   -- --tape=ABS.json --shots=5.7,8.2 --out=ABS_DIR --name=m01 --nosave=1        (tools/art/tape_shots.py)
## A picture's second is the run's own (sixty pictures a second); every one is saved as NAME_SECOND.png.

var out := ""
var name_ := ""
var shots: Array = []
var n := 0
var lum: Array = []                   ## --lum=FROM,TO: how light 16 x 9 parts of every picture are (linear light, shares of white), into NAME_lum.json: tools/art/flashes.py
var lum_at := Vector2(-1, -1)
var fixed: Camera3D = null           ## --fixed=x,y,z,tx,ty,tz: seen from there, looking there (the light's own changes, without the camera's)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.get_slice("=", 1)
		elif a.begins_with("--name="):
			name_ = a.get_slice("=", 1)
		elif a.begins_with("--shots="):
			for x in a.get_slice("=", 1).split(","):
				shots.append(float(x))
		elif a.begins_with("--fixed="):
			var v := Array(a.get_slice("=", 1).split(",")).map(func(x: String) -> float: return float(x))
			fixed = Camera3D.new()
			fixed.fov = 82.0
			fixed.look_at_from_position(Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5]), Vector3.UP)
			root.add_child(fixed)
			RenderingServer.frame_pre_draw.connect(func() -> void:
				if current_scene != null and current_scene.get("mode") == "run":
					fixed.make_current())
		elif a.begins_with("--lum="):
			lum_at = Vector2(float(a.get_slice("=", 1).get_slice(",", 0)), float(a.get_slice("=", 1).get_slice(",", 1)))
	shots.sort()
	root.add_child((load("res://src/art/painter.gd") as GDScript).new())
	change_scene_to_file.call_deferred("res://src/main.tscn")
	RenderingServer.frame_post_draw.connect(_drawn)


func _drawn() -> void:
	var m := current_scene
	if m == null or m.get("mode") == null or m.mode != "run" or m.session == null or m.session.playing.is_empty():
		return
	for l: CanvasLayer in root.find_children("*", "CanvasLayer", true, false):
		if l.name != &"Sharp" and l.visible:
			l.visible = false
	n += 1
	if n >= lum_at.x * 60.0 and n <= lum_at.y * 60.0:
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.srgb_to_linear()
		im.convert(Image.FORMAT_RGBF)
		im.resize(16, 9, Image.INTERPOLATE_TRILINEAR)
		var row: Array = []
		for y in 9:
			for x in 16:
				row.append(snappedf(im.get_pixel(x, y).get_luminance(), 0.0001))
		lum.append(row)
	elif not lum.is_empty() and lum_at.x >= 0.0:
		var f := FileAccess.open(out.path_join(name_ + "_lum.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify({"from": lum_at.x, "fps": 60, "rows": lum}))
		f.close()
		lum_at = Vector2(-1, -1)
	while not shots.is_empty() and n >= int(shots[0] * 60.0):
		root.get_texture().get_image().save_png(out.path_join("%s_%05.2f.png" % [name_, shots[0]]))
		var A: GDScript = load("res://src/art/art_director.gd")
		var d: Node3D = A.current
		if d != null and d.him.is_finite():
			var l: Color = A.ambient_at(d.him)
			print("STATE %s %.2f him %s light %.3f (%.3f %.3f %.3f) eye %.2f exposure %.2f shade %.2f inside %.2f front %.2f rim %.2f" % [name_, shots[0], d.him.snapped(Vector3.ONE * 0.1), l.r * 0.3 + l.g * 0.5 + l.b * 0.2, l.r, l.g, l.b, d._ev, d.env.tonemap_exposure, d._shade, A.inside(d.him), d._front, d.rim.light_energy if d.rim != null and d.rim.visible else 0.0])
		shots.pop_front()
	if shots.is_empty() and lum_at.x < 0.0:
		quit()
