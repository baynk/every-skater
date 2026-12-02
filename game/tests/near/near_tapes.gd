extends SceneTree
## Tapes of the director in the game itself (its Session, its falls), with every picture of them looked at while he is on his board (eye.gd).
##   godot --headless --fixed-fps 60 --path game -s res://tests/near/near_tapes.gd -- --near ABS.json --tapes A.json,B.json

const Eye := preload("res://tests/near/eye.gd")
var opt := {"near": "", "tapes": ""}


class After extends Node:
	var eye
	var session

	func _init() -> void:
		process_priority = 1000

	func _process(_d: float) -> void:
		if session != null and not session.fall.active and session.sim.state != SkaterSim.S.BAIL:
			eye.look()




func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i + 1 < a.size():
		opt[a[i].trim_prefix("--")] = a[i + 1]
		i += 2
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var stage := LevelStage.new()
	root.add_child(stage)
	await stage.build()
	var session: Session
	var eye := Eye.new()
	var done: Array = []
	for p in String(opt.tapes).split(",", false):
		if session != null:
			root.remove_child(session)
			session.free()
		session = Session.new()
		root.add_child(session)
		session.setup(stage, Hero.build())
		await process_frame
		eye.an = session.anim
		eye.sim = session.sim
		eye.what = p.get_file()
		eye.jumped_at = eye.n.pictures
		session.happened.connect(func(e: Dictionary) -> void:
			if e.e == "bail":
				eye.n.bails += 1)
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(p))
		session.ext = Callable()
		session.begin(d.at, float(d.seconds))
		session.listening = false
		if d.get("downs") is Array:
			session.call("play", Marshalls.base64_to_raw(d.tape), d.downs)
		else:
			session.playing = Marshalls.base64_to_raw(d.tape)
		var before: int = eye.n.pictures
		# (after the session has drawn the picture, not between its ticks and its picture)
		var after := After.new()
		after.eye = eye
		after.session = session
		session.add_child(after)
		for f in int(session.playing.size() / 3 / 2) + 2:
			await process_frame
		after.session = null
		done.append([p.get_file(), eye.n.pictures - before])
	FileAccess.open(opt.near, FileAccess.WRITE).store_string(JSON.stringify({"tapes": done, "n": eye.n, "most": eye.most, "by_part": eye.by_part, "hips": eye.hips, "list": eye.list}, "\t"))
	print("NEAR ", JSON.stringify(done), " ", JSON.stringify(eye.n), " ", JSON.stringify(eye.most))
	quit(0)
