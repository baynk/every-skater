extends SceneTree
## Writes down what the filmer is told, picture by picture, over played tapes and wandering riders: the simulation, where his head, chest, hips,
## hands, knees, feet and board are drawn, falls. cam_see.gd plays it through the filmer again and looks at the pictures, without a body to
## work out: a minute of skating in about a second. The simulation never asks the camera, so what is written is the same whatever the camera does.
##   godot --headless --fixed-fps 60 --path game -s res://tests/cam_rec.gd -- --out ABSDIR [--tapes A,B] [--wander N] [--clumsy N] [--tester N] [--secs 45] [--shard 0/2]
## One file per play: ABSDIR/NAME.cam (var_to_bytes, deflated). A tape that ends differently from how it did is said so.

const FIELDS: Array[String] = ["state", "pos", "vel", "up", "fwd", "goofy", "switched", "grounded", "loading", "load_t", "manual", "slide_dir", "slide_yaw", "steer",
	"push_t", "since_land", "land_quality", "air_t", "takeoff_pos", "takeoff_vel", "takeoff_up", "takeoff_kind", "land_t", "land_pos", "land_n", "land_known", "vert_air", "stall",
	"grind_t", "grind_side", "grind_poly", "grind_s", "grind_dir", "grind_v", "wall_n", "wall_t", "stumble_t", "legs_t", "legs_T", "legs_A", "legs_mix", "snap_off",
	"spin_v", "spin_total", "coyote", "bail_t", "time", "drop_t", "drop_u", "drop_f", "stands", "stand_t"]

const Riders := preload("res://tests/cam_riders.gd")

var stage: LevelStage
var session: Session
var riders := Riders.new()


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _bone(b: int) -> Vector3:
	return session.anim.global_transform * session.anim.rig.bone_global(b).origin


func _run() -> void:
	await process_frame
	stage = LevelStage.new()
	root.add_child(stage)
	await stage.build()
	session = Session.new()
	root.add_child(session)
	session.setup(stage, Hero.build())
	session.cam.make_current()
	var late := Riders.Late.new()
	late.process_priority = 1000
	root.add_child(late)
	var out := _arg("--out", "")
	DirAccess.make_dir_recursive_absolute(out)
	var plays: Array = []
	for p in _arg("--tapes", "").split(",", false):
		plays.append(["tape", p])
	for i in int(_arg("--wander", "0")):
		plays.append(["wander", i])
	for i in int(_arg("--clumsy", "0")):
		plays.append(["clumsy", i])
	for i in int(_arg("--tester", "0")):
		plays.append(["tester", i])
	for i in int(_arg("--fallen", "0")):
		plays.append(["fallen", i])
	for i in int(_arg("--airs", "0")):
		plays.append(["airs", i])
	var sh := _arg("--shard", "0/1").split("/")
	for pi in plays.size():
		if pi % int(sh[1]) != int(sh[0]):
			continue
		var pl: Array = plays[pi]
		var nm := ""
		var secs := float(_arg("--secs", "45"))
		session.ext = Callable()
		var was_total := -1
		if pl[0] == "tape":
			var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(pl[1]))
			nm = String(pl[1]).get_base_dir().get_base_dir().get_file() + "_" + String(pl[1]).get_file().get_basename()
			session.begin(d.at, float(d.get("seconds", 120.0)))
			session.listening = false
			var raw := Marshalls.base64_to_raw(d.tape)
			session.play(raw, d.get("downs"))
			secs = minf(raw.size() / 3 / 120.0, 125.0)
			was_total = int(d.get("total", -1))
		else:
			riders.seed0 = int(_arg("--seed0", "0"))
			var sp: Dictionary = stage.meta.spawns[(int(pl[1]) + riders.seed0) % stage.meta.spawns.size()]
			if pl[0] == "airs":
				var all := Riders.bowls(session.sim)
				if int(pl[1]) >= all.size():
					continue
				sp = all[int(pl[1])]
				print("airs_%02d: %s" % [int(pl[1]), sp.name])
			if pl[0] == "fallen":
				sp = Riders.falls(stage.meta.spawns)[int(pl[1])]
			riders.begin(session, pl[0], int(pl[1]))
			nm = "%s_%02d" % [pl[0], pl[1]] if riders.seed0 == 0 else "%s_s%d_%02d" % [pl[0], riders.seed0, pl[1]]
			session.begin(sp, 9999.0)
			session.listening = false
			session.ext = riders.keys
		var sim := session.sim
		var rows: Array = []
		var was := {}
		var since := 99.0
		for f in int(secs * 60.0):
			await late.seen
			var row := {}
			for k: String in FIELDS:
				var v: Variant = sim.get(k)
				if not was.has(k) or was[k] != v:
					row[k] = v
					was[k] = v
			var an := session.anim
			var bt := an.board.global_transform
			var pts := PackedVector3Array([_bone(RiderRig.HEAD), _bone(RiderRig.CHEST), _bone(RiderRig.HIPS), _bone(RiderRig.LH), _bone(RiderRig.RH), _bone(RiderRig.LLL),
				_bone(RiderRig.RLL), _bone(RiderRig.LF), _bone(RiderRig.RF), bt * Vector3(0, 0.08, -0.38), bt * Vector3(0, 0.08, 0.38), an.frame_pos, an.frame_basis.y, sim.body_vel()])
			row["pts"] = pts
			row["legs"] = sim.legs_at(Engine.get_physics_interpolation_fraction())
			row["in"] = Vector2(session.inp.x, session.inp.y)
			row["tube"] = stage.tube_at(sim.pos)
			if session.fall.active:
				row["fall"] = session.fall.focus(Engine.get_physics_interpolation_fraction())
			if session.since_cut < since or f == 0:
				row["snap"] = true
			since = session.since_cut
			row["cam"] = session.cam.global_transform
			row["fov"] = session.cam.fov
			rows.append(row)
		var fa := FileAccess.open(out.path_join(nm + ".cam"), FileAccess.WRITE)
		var b := var_to_bytes(rows)
		fa.store_64(b.size())
		fa.store_buffer(b.compress(FileAccess.COMPRESSION_DEFLATE))
		fa.close()
		print("%s: %d pictures%s" % [nm, rows.size(), "" if was_total < 0 else ", total %d (was %d)%s" % [session.score.total, was_total, "" if session.score.total == was_total else ": it went its own way"]])
	quit(0)
