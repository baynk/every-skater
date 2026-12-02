extends SceneTree
## Did anything break in these runs? Plays tapes once more under the provers' eyes (lib/watched.gd) and tells.
##   godot --headless --path SNAP -s res://tests/director/guard_tape.gd -- --tapes A.json,B.json --out ABS.jsonl [--level DIR] [--cache ABS_DIR]
## One line of --out a tape: what lib/watched.gd says, with "tape" and "said" (the total the file says). Ends with 1 when something broke.

const World := preload("res://tests/prove/lib/world.gd")
const Watch := preload("res://tests/prove/lib/watch.gd")
const Places := preload("res://tests/director/lib/dplaces.gd")
const Watched := preload("res://tests/director/lib/watched.gd")
const TapeFile := preload("res://tests/director/lib/tapefile.gd")

var opt := {"tapes": "", "out": "", "level": "res://level/", "cache": ""}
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
	var bad := 0
	for p in String(opt.tapes).split(",", false):
		var d := TapeFile.read(p)
		if d.is_empty():
			print("%s: no tape" % p)
			bad += 1
			continue
		var r := Watched.play(w, d.at, float(d.seconds), d.bytes, pl, null, d.get("downs"))
		r.tape = String(p).get_file()
		r.said = int(d.total)
		bad += int(not r.broke.is_empty())
		print("%s: %d points (said %d), %d ticks, %d falls, %d stumbles, %s; lowest %.2f m; %s" % [r.tape, r.total, r.said, r.ticks, r.falls, r.stumbles, "over" if r.over else "NOT OVER", r.lowest, "nothing broke" if r.broke.is_empty() else "BROKE: %s" % [r.broke]])
		if opt.out != "":
			var f := FileAccess.open(opt.out, FileAccess.READ_WRITE) if FileAccess.file_exists(opt.out) else FileAccess.open(opt.out, FileAccess.WRITE)
			f.seek_end()
			f.store_line(JSON.stringify(r))
			f.close()
	if watch.errors > 0:
		print("%d engine errors; the first: %s" % [watch.errors, watch.texts.slice(0, 3)])
	quit(0 if bad == 0 and watch.errors == 0 else 1)
