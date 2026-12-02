extends SceneTree
## Is the simulation the same in another build of Godot (the release template, the editor)? Plays a tape with the rig and tells its end.
##   ... -- --tape ABS.json [--cache ABS_DIR]

const World := preload("res://tests/prove/lib/world.gd")
const Places := preload("res://tests/director/lib/dplaces.gd")
const Dress := preload("res://tests/director/lib/dress.gd")
const TapeFile := preload("res://tests/director/lib/tapefile.gd")

var opt := {"tape": "", "cache": "", "level": "res://level/"}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i + 1 < a.size():
		opt[a[i].trim_prefix("--")] = a[i + 1]
		i += 2
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var w = World.new()
	w.load_dir(root, opt.level)
	await physics_frame
	await physics_frame
	w.ready()
	var pl := Places.new()
	pl.setup_kept(w, opt.cache)
	var d := TapeFile.read(opt.tape)
	for k in 2:
		var t := Time.get_ticks_usec()
		var r := Dress.play(w, d.at, float(d.seconds), d.bytes, pl)
		print("debug %s: total %d (said %d), falls %d, %.1f s: %s" % [OS.is_debug_build(), r.total, int(d.total), r.falls, (Time.get_ticks_usec() - t) / 1e6, r.state])
	quit(0)
