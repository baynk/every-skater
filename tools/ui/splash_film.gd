extends SceneTree
## The film of the splash: our own engine, a tape, a camera that stands low where he comes down. Drawn, sixty pictures a second, whatever the machine does (--fixed-fps 60).
##   tools/ui/splash_film.py drives it.   -- --out=DIR --of=ABS.json --air=SECONDS [--plan] [--back=3.0 --side=-2.2 --up=0.6 --at=0.75 --fov=50 --aside=0.28 --dolly=0.6] [--before=0.03] [--long=1.75]
## --plan: at the top of the air nearest to that moment everything is held, and pictures are taken from a number of places. Otherwise the pictures of the film.

var main: Node
var out := ""


func _opt(k: String, d := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a == "--" + k:
			return "1"
		if a.begins_with("--" + k + "="):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	_go.call_deferred()


func _to(at: float) -> void:
	main.play_tape(_opt("of"))
	main.tape_wait = 0.0
	main.hud.modulate.a = 0.0
	while main.session.ticks / 120.0 < at:
		await process_frame


## Where the air begins, is highest, and ends: [s, pos, vel] each, looked for with the tape itself.
func _air(near: float) -> Dictionary:
	await _to(0.0)
	var best := {}
	var now := {}
	while main.session.ticks / 120.0 < near + 4.0 and not main.session.score.over:
		await process_frame
		var s: SkaterSim = main.session.sim
		var t: float = main.session.ticks / 120.0
		if s.state == SkaterSim.S.AIR:
			if now.is_empty():
				now = {"t0": t, "p0": s.pos, "v0": s.vel, "top": s.pos, "tt": t}
			if s.pos.y > (now.top as Vector3).y:
				now.top = s.pos
				now.tt = t
		elif not now.is_empty():
			now["t1"] = t
			now["p1"] = s.pos
			if t - float(now.t0) > 0.25 and (best.is_empty() or absf(float(now.t0) - near) < absf(float(best.t0) - near)):
				best = now
			now = {}
	return best


## Places to look from: [name, where, what is looked at, fov, how far to the side of the middle he is (halves of the picture)].
func _places(a: Dictionary) -> Array:
	var p0: Vector3 = a.p0
	var p1: Vector3 = a.p1
	var top: Vector3 = a.top + Vector3.UP * 0.95
	var h := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z).normalized()
	var s := h.cross(Vector3.UP)
	var o: Array = []
	for side: float in [1.0, -1.0]:
		o.append(["front%+d" % int(side), p1 + h * 3.2 + s * side * 1.5 + Vector3.UP * 0.45, top, 46.0])
		o.append(["near%+d" % int(side), p1 + h * 1.4 + s * side * 2.0 + Vector3.UP * 0.35, top, 58.0])
		o.append(["side%+d" % int(side), p0.lerp(p1, 0.62) + s * side * 4.2 + Vector3(0, minf(p1.y, p0.y) - p0.lerp(p1, 0.62).y + 0.5, 0), top, 44.0])
		o.append(["far%+d" % int(side), p1 + h * 8.0 + s * side * 3.0 + Vector3.UP * 0.9, top, 26.0])
		o.append(["behind%+d" % int(side), p0 - h * 3.0 + s * side * 2.2 + Vector3.UP * 0.6, top, 50.0])
	return o


func _look(cam: Camera3D, from: Vector3, at: Vector3, fov: float, aside := 0.28) -> void:
	cam.fov = fov
	cam.look_at_from_position(from, at, Vector3.UP)
	var asp := float(root.size.x) / root.size.y
	cam.rotate_object_local(Vector3.UP, atan(tan(deg_to_rad(fov) * 0.5) * asp * aside))


func _go() -> void:
	out = _opt("out")
	DirAccess.make_dir_recursive_absolute(out)
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("save_scores", false)
	root.add_child(main)
	for i in 60 * 240:
		if main.mode == "title" and main.placed:
			break
		await process_frame
	var near := float(_opt("air", "4.0"))
	var a: Dictionary = await _air(near)
	print("AIR ", a)
	if a.is_empty():
		quit(1)
		return
	var cam: Camera3D = main.title_cam
	var list := _places(a)
	if _opt("plan") == "1":
		for at: float in [float(a.t0) + 0.12, float(a.tt), lerpf(float(a.tt), float(a.t1), 0.7)]:
			await _to(at)
			main.session.hold(true)
			for k in list.size():
				_look(cam, list[k][1], list[k][2], list[k][3])
				cam.make_current()
				for i in 10:
					main.hud.visible = false
					await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg("%s/%s_%.2f_%d_%s.jpg" % [out, _opt("of").get_file().get_basename(), at, k, list[k][0]], 0.9)
			main.session.hold(false)
		quit(0)
		return
	# the camera stands behind where he pops, low, and goes after him a little: --back, --side, --up metres, --dolly metres in all of it
	var p0: Vector3 = a.p0
	var h := Vector3((a.p1 as Vector3).x - p0.x, 0.0, (a.p1 as Vector3).z - p0.z).normalized()
	var s := h.cross(Vector3.UP)
	var stand := p0 - h * float(_opt("back", "3.0")) + s * float(_opt("side", "-2.2")) + Vector3.UP * float(_opt("up", "0.6"))
	var eye: Vector3 = p0.lerp(a.p1, 0.35)
	eye.y = (a.top as Vector3).y + float(_opt("at", "0.75"))
	var from := float(a.t0) - float(_opt("before", "0.03"))
	var long := float(_opt("long", "1.75"))
	await _to(from - 0.5)
	var n := 0
	while n < int(long * 60.0):
		main.hud.visible = false
		var u := smoothstep(0.0, 1.0, n / (long * 60.0))
		_look(cam, stand + h * float(_opt("dolly", "0.6")) * u, eye, float(_opt("fov", "50")), float(_opt("aside", "0.28")))
		cam.make_current()
		await process_frame
		if main.session.ticks / 120.0 >= from:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/f_%03d.jpg" % [out, n], 0.96)
			n += 1
	print("FILM %d pictures" % n)
	quit(0)
