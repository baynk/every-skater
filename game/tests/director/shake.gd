extends SceneTree
## Is a run a knife edge? (lib/shaking.gd)
##   godot --headless --path SNAP -s res://tests/director/shake.gd -- --tapes A.json,B.json --out ABS.jsonl [--n 20] [--clock 1] [--most 4] [--cache DIR]

const World := preload("res://tests/prove/lib/world.gd")
const Watch := preload("res://tests/prove/lib/watch.gd")
const Places := preload("res://tests/director/lib/dplaces.gd")
const Shaking := preload("res://tests/director/lib/shaking.gd")
const TapeFile := preload("res://tests/director/lib/tapefile.gd")

var opt := {"tapes": "", "out": "", "n": "20", "clock": "1", "most": "4", "cache": "", "level": "res://level/"}
var watch := Watch.new()


func _initialize() -> void:
	OS.add_logger(watch)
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
	var s := Shaking.new()
	s.setup(w, pl)
	s.n = int(opt.n)
	s.most = int(opt.most)
	s.clock = opt.clock == "1"
	var done := {}
	if opt.out != "" and FileAccess.file_exists(opt.out):
		for l in FileAccess.get_file_as_string(opt.out).split("\n", false):
			var q = JSON.parse_string(l)
			if q is Dictionary:
				done[q.tape] = true
	for p in String(opt.tapes).split(",", false):
		if done.has(String(p).get_file()):
			continue
		var t0 := Time.get_ticks_msec()
		var d := TapeFile.read(p)
		var r := s.shake(d)
		r.tape = String(p).get_file()
		r.secs = (Time.get_ticks_msec() - t0) / 1000.0
		print("%s (%.0f s): %s" % [r.tape, r.secs, "" if r.same else "THE PLAN IS NOT THE TAPE AGAIN %s" % r.get("why", "")])
		for l: Dictionary in r.lines:
			print("   %6.1f-%6.1f  %6d x%d  by sight %d of %d (%.0f %% of its %d steps)%s   gone wrong: %s" % [l.t0, l.t1, l.value, l.mult, l.sight, l.n, 100.0 * l.sight_part, l.steps, "   by the clock %d, steered %d" % [l.get("clock", -1), l.get("steered", -1)] if s.clock else "", l.wrong])
		if opt.out != "":
			var f := FileAccess.open(opt.out, FileAccess.READ_WRITE) if FileAccess.file_exists(opt.out) else FileAccess.open(opt.out, FileAccess.WRITE)
			f.seek_end()
			f.store_line(JSON.stringify(r))
			f.close()
	quit(0 if watch.errors == 0 else 1)
