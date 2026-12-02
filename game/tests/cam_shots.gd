extends SceneTree
## Moments of a play as the filmer shows them (no words on the picture), a sheet of each. Draws, so (a turn of the card, a heavy slot):
##   godot --embedded -d --ignore-error-breaks --audio-driver Dummy --fixed-fps 60 --resolution 640x360 --path game -s res://tests/cam_shots.gd -- --out ABSDIR
##       (--tape ABS.json | --wander N | --clumsy N | --stand SPAWN) --moments "FROM:EVERY:COUNT[:NAME],..." [--cols 6] [--crop] [--set NAME=VALUE,...] [--cam ABS.gd] [--frames]      frames as cam_see.gd counts them
## --say (headless): no pictures, a line for each: where the lens is when the game itself plays the tape (a replay of a .cam has another history).
## --crop draws the judges' crop of the pairs over every picture. --set: values of the filmer, as in cam_see.gd; --cam: another filmer, from a file. --frames writes every picture by itself
## (OUT/NAME_0000.jpg, ...: for a film) instead of sheets.

const Riders := preload("res://tests/cam_riders.gd")

var session: Session
var stage: LevelStage
var riders := Riders.new()


func _initialize() -> void:
	_run.call_deferred()


## (--turns SPEED: rolls on, holds D for two seconds, lets go, holds A for two, lets go, and again: a person's hands; more in cam_keys.gd)
var _hands := preload("res://tests/cam_keys.gd").new()
var _hands_of := false


func _turns(inp: SimInput, dt: float) -> void:
	if not _hands_of:
		_hands_of = true
		_hands.setup(_arg)
	_hands.press(inp, session.sim, float(_arg("--turns", "5")), dt)


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


var _stood := -1.0


func _stands(inp: SimInput, dt: float) -> void:
	inp.clear()
	if _stood < 0.0:
		inp.y = -1.0
		if bool(session.sim.get("stands")):
			_stood = 0.0
		return
	_stood += dt
	if _stood > 2.5 and _stood <= 2.5 + 360.0 / 140.0:
		inp.x = 1.0
	elif _stood > 6.5:
		inp.y = 1.0


func _run() -> void:
	await process_frame
	stage = LevelStage.new()
	root.add_child(stage)
	await stage.build()
	session = Session.new()
	root.add_child(session)
	session.setup(stage, Hero.build())
	session.cam.make_current()
	if _arg("--cam", "") != "":
		# (another filmer, from a file: it must not be called FilmerCam too)
		var g := GDScript.new()
		g.source_code = FileAccess.get_file_as_string(_arg("--cam", "")).replace("class_name FilmerCam", "")
		if g.source_code == "" or g.reload() != OK:
			printerr("no such filmer: ", _arg("--cam", ""))
			quit(2)
			return
		session.cam.set_script(g)
		session.cam.set("sim", session.sim)
		session.cam.set("tube_of", stage.tube_at)
		if "room_of" in session.cam:
			session.cam.set("room_of", stage.room_at)
		print("the filmer of ", _arg("--cam", ""))
	for kv in _arg("--set", "").split(",", false):
		if not kv.get_slice("=", 0) in session.cam:
			printerr("it has no ", kv)
		session.cam.set(kv.get_slice("=", 0), float(kv.get_slice("=", 1)))
	var late: Node = Riders.Late.new()
	late.process_priority = 1000
	root.add_child(late)
	DirAccess.make_dir_recursive_absolute(_arg("--out", ""))
	var moments: Array = []
	var last := 0
	for m in _arg("--moments", "0:1:1").split(",", false):
		var p := m.split(":")
		moments.append({"from": int(p[0]), "every": int(p[1]), "n": int(p[2]), "name": p[3] if p.size() > 3 else "f%05d" % int(p[0])})
		last = maxi(last, int(p[0]) + int(p[1]) * (int(p[2]) - 1))
	if _arg("--tape", "") != "":
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_arg("--tape", "")))
		session.begin(d.at, float(d.get("seconds", 120.0)))
		session.listening = false
		session.play(Marshalls.base64_to_raw(d.tape), d.get("downs"))
	elif _arg("--turns", "") != "":
		session.begin(stage.meta.spawns[int(_arg("--from", "0"))], 9999.0)
		session.listening = false
		session.ext = _turns
	elif _arg("--bail", "") != "":
		# (--bail "SPAWN:SPEED:PICTURE:why": rolls from there, falls, and nobody presses anything: how he gets up and on again)
		var b := _arg("--bail", "").split(":")
		var at: Dictionary = stage.meta.spawns[int(b[0])].duplicate()
		at.speed = float(b[1])
		session.begin(at, 9999.0)
		session.listening = false
	elif _arg("--stand", "") != "":
		# (--stand SPAWN: brakes from there to a standstill, stands 2.5 s, turns once round on the spot, pushes off)
		var at: Dictionary = stage.meta.spawns[int(_arg("--stand", "0"))].duplicate()
		at.speed = 3.0
		session.begin(at, 9999.0)
		session.listening = false
		session.ext = _stands
	elif _arg("--fallen", "") != "":
		var i := int(_arg("--fallen", "0"))
		riders.begin(session, "fallen", i)
		session.begin(Riders.falls(stage.meta.spawns)[i], 9999.0)
		session.listening = false
		session.ext = riders.keys
	elif _arg("--airs", "") != "":
		# (the same as airs_NN of cam_rec.gd)
		var i := int(_arg("--airs", "0"))
		riders.begin(session, "airs", i)
		session.begin(Riders.bowls(session.sim)[i], 9999.0)
		session.listening = false
		session.ext = riders.keys
	else:
		var kind := "wander" if _arg("--wander", "") != "" else "clumsy"
		var i := int(_arg("--" + kind, "0"))
		# (the riders of cam_rec.gd)
		riders.seed0 = int(_arg("--seed0", "0"))
		riders.begin(session, kind, i)
		session.begin(stage.meta.spawns[(i + riders.seed0) % stage.meta.spawns.size()], 9999.0)
		session.listening = false
		session.ext = riders.keys
	var size := root.get_visible_rect().size
	var cols := int(_arg("--cols", "6"))
	var sheets := {}
	var up := -1
	RenderingServer.render_loop_enabled = false
	for f in last + 1:
		await late.seen
		if _arg("--bail", "") != "":
			var b := _arg("--bail", "").split(":")
			if f == int(b[2]):
				session.sim._bail(b[3])
			elif f > int(b[2]) and up < 0 and session.sim.state != SkaterSim.S.BAIL:
				up = f
				print("up at %d: %s" % [f, "a cut" if session.since_cut < 0.1 else "he hops on"])
		var soon := false
		for m: Dictionary in moments:
			# (a few pictures before, for what is kept from picture to picture)
			soon = soon or f >= int(m.from) - 8 and f <= int(m.from) + int(m.every) * (int(m.n) - 1) + 1
		RenderingServer.render_loop_enabled = soon
		for m: Dictionary in moments:
			var k: int = f - int(m.from)
			if k < 0 or k % int(m.every) != 0 or k / int(m.every) >= int(m.n):
				continue
			k /= int(m.every)
			if "--say" in OS.get_cmdline_user_args():
				# (headless: where the lens is, as the game itself plays the tape; nothing is drawn)
				var c := session.cam.global_transform
				var w9 := -c.basis.z
				print("SAY %s %d %s yaw %.1f pitch %.1f fov %.1f eye %.2f %.2f %.2f v %.1f near %.2f w %.2f" % [m.name, f, SkaterSim.S.keys()[session.sim.state], rad_to_deg(atan2(w9.x, w9.z)), rad_to_deg(asin(w9.y)), session.cam.fov, c.origin.x, c.origin.y, c.origin.z, session.sim.vel.length(), c.origin.distance_to(session.sim.pos + Vector3.UP), float(session.cam.get("speed_w")) if "speed_w" in session.cam else 0.0] + "".join(Array(_arg("--vars", "").split(",", false)).map(func(n: String) -> String: return " %s %.2f" % [n, float(session.cam.get(n)) if n in session.cam else 0.0])))
				continue
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			var w := im.get_width()
			var h := im.get_height()
			if "--crop" in OS.get_cmdline_user_args():
				for x in range(int(w * 0.2), int(w * 0.8)):
					im.set_pixel(x, int(h * 0.17), Color.WHITE)
					im.set_pixel(x, int(h * 0.80), Color.WHITE)
				for y in range(int(h * 0.17), int(h * 0.80)):
					im.set_pixel(int(w * 0.2), y, Color.WHITE)
					im.set_pixel(int(w * 0.8), y, Color.WHITE)
			if "--frames" in OS.get_cmdline_user_args():
				im.save_jpg(_arg("--out", "").path_join("%s_%04d.jpg" % [m.name, k]), 0.9)
				continue
			if not sheets.has(m.name):
				sheets[m.name] = Image.create(w * cols, h * ((int(m.n) + cols - 1) / cols), false, Image.FORMAT_RGB8)
			(sheets[m.name] as Image).blit_rect(im, Rect2i(0, 0, w, h), Vector2i(k % cols * w, k / cols * h))
	for nm: String in sheets:
		(sheets[nm] as Image).save_jpg(_arg("--out", "").path_join(nm + ".jpg"), 0.88)
		print("made ", nm)
	quit(0)
