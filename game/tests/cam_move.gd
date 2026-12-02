extends SceneTree
## How the camera moves as the game itself plays a tape: a line for every picture at sixty a second (tools/check/cam_calm.py makes the tables and the worst moments of it). Headless:
##   godot --headless --fixed-fps 60 --path SNAP -s res://tests/cam_move.gd -- --tapes A.json,B.json --out ABSDIR [--set NAME=VALUE,...] [--vars NAME,NAME] [--keep]
## OUT/NAME.csv: picture, state, cut (a cut, or he lies, or nothing is drawn of him yet), yaw, pitch, roll (degrees), lens (degrees), eye, his place, his way, how upright he is, two wheels, an air off a
## wall, where the stick is, his head, how high the lens is over what is under it, and the filmer's own values asked for.

var session: Session
var stage: LevelStage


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


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	stage = LevelStage.new()
	root.add_child(stage)
	await stage.build()
	DirAccess.make_dir_recursive_absolute(_arg("--out", ""))
	RenderingServer.render_loop_enabled = false
	var vars := _arg("--vars", "").split(",", false)
	var list := _arg("--tapes", "").split(",", false)
	if _arg("--turns", "") != "":
		list = PackedStringArray(["turns"])
	for p in list:
		# (--keep: the same session for all of them, as film_check.gd has it)
		if session != null and not "--keep" in OS.get_cmdline_user_args():
			root.remove_child(session)
			session.free()
			session = null
		if session == null:
			session = Session.new()
			root.add_child(session)
			session.setup(stage, Hero.build())
			if _arg("--cam", "") != "":
				# (another filmer, from a file, as cam_shots.gd has it)
				var g := GDScript.new()
				g.source_code = FileAccess.get_file_as_string(_arg("--cam", "")).replace("class_name FilmerCam", "")
				g.reload()
				session.cam.set_script(g)
				session.cam.set("sim", session.sim)
				session.cam.set("tube_of", stage.tube_at)
				if "room_of" in session.cam:
					session.cam.set("room_of", stage.room_at)
		session.cam.make_current()
		for kv in _arg("--set", "").split(",", false):
			if kv.get_slice("=", 0) in session.cam:
				session.cam.set(kv.get_slice("=", 0), float(kv.get_slice("=", 1)))
		await process_frame
		var d: Dictionary = {}
		var n := 1100
		if p == "turns":
			session.begin(stage.meta.spawns[int(_arg("--from", "0"))], 9999.0)
			session.listening = false
			session.ext = _turns
		else:
			d = JSON.parse_string(FileAccess.get_file_as_string(p))
			session.ext = Callable()
			session.begin(d.at, float(d.get("seconds", 120.0)))
			session.listening = false
			session.play(Marshalls.base64_to_raw(d.tape), d.get("downs"))
			n = int(Marshalls.base64_to_raw(d.tape).size() / 3 / 2) + 2
		var f := FileAccess.open(_arg("--out", "").path_join(p.get_file().get_basename() + ".csv"), FileAccess.WRITE)
		f.store_line("f,state,cut,yaw,pitch,roll,fov,ex,ey,ez,px,py,pz,vx,vy,vz,upy,manual,vert,stick,hx,hy,hz,ground" + "".join(Array(vars).map(func(v: String) -> String: return "," + v)))
		var c := session.cam
		var cuts := c.cuts
		for i in n:
			await process_frame
			var sim := session.sim
			var b := c.global_transform.basis
			var fw := -b.z
			var cut := int(c.cuts != cuts or session.since_cut < 0.05 or sim.state == SkaterSim.S.BAIL)
			cuts = c.cuts
			var e := c.global_position
			var hd: Vector3 = session.anim.global_transform * session.anim.rig.bone_global(RiderRig.HEAD).origin
			f.store_line("%d,%s,%d,%.3f,%.3f,%.3f,%.2f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.2f,%.2f,%.2f,%.3f,%d,%d,%.2f,%.3f,%.3f,%.3f,%.3f" % [i, SkaterSim.S.keys()[sim.state], cut, rad_to_deg(atan2(fw.x, fw.z)), rad_to_deg(asin(clampf(fw.y, -1.0, 1.0))), rad_to_deg(asin(clampf(b.x.y, -1.0, 1.0))), c.fov,
				e.x, e.y, e.z, sim.pos.x, sim.pos.y, sim.pos.z, sim.vel.x, sim.vel.y, sim.vel.z, sim.up.y, sim.manual, int(sim.vert_air), sim._in.x if sim._in != null else 0.0, hd.x, hd.y, hd.z, e.y - (sim.wq.hit_pos.y if sim.wq.ray(e + Vector3.UP * 0.05, e + Vector3.DOWN * 8.0) else e.y - 8.0)] + "".join(Array(vars).map(func(v: String) -> String: return ",%.3f" % float(c.get(v)) if v in c else ",0")))
		f.close()
		print("%s: %d pictures" % [p.get_file(), n])
	quit(0)
