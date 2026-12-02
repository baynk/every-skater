extends SceneTree
## What is on these tapes, second by second (lib/seconds.gd).
##   godot --headless --path SNAP -s res://tests/director/tape_seconds.gd -- --tapes LIST.txt --out ABS.jsonl [--level DIR] [--cache ABS_DIR] [--piece SECONDS]
## LIST.txt: "NAME<tab>FILE" a line. One line of --out a tape, with "tape" (NAME), "file" and "said" (the total the file says); what is in --out already is not done again.
## Ends with 3 when --piece was over before all were done (call it again), with 1 when a tape is not what its file says (it is told all the same).

const World := preload("res://tests/prove/lib/world.gd")
const Watch := preload("res://tests/prove/lib/watch.gd")
const Places := preload("res://tests/director/lib/dplaces.gd")
const Seconds := preload("res://tests/director/lib/seconds.gd")
const TapeFile := preload("res://tests/director/lib/tapefile.gd")

var opt := {"tapes": "", "out": "", "level": "res://level/", "cache": "", "piece": "0"}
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
	var done := {}
	if FileAccess.file_exists(opt.out):
		for l in FileAccess.get_file_as_string(opt.out).split("\n", false):
			done[JSON.parse_string(l).tape] = true
	for l in FileAccess.get_file_as_string(opt.tapes).split("\n", false):
		var q := l.split("\t")
		if done.has(q[0]):
			continue
		if float(opt.piece) > 0.0 and Time.get_ticks_msec() > int(float(opt.piece) * 1000.0):
			print("put aside: %d are done" % done.size())
			quit(3)
			return
		var d := TapeFile.read(q[1])
		if d.is_empty():
			print("%s: no tape in %s" % [q[0], q[1]])
			bad += 1
			continue
		var r := Seconds.play(w, d.at, float(d.seconds), d.bytes, pl, d.get("downs"))
		r.tape = q[0]
		r.file = q[1]
		r.said = int(d.total)
		r.at = d.at
		r.seconds = float(d.seconds)
		r.keys = d.get("hands", "") == "keys"
		r.downs = (d.get("downs", []) as Array).size()
		r.erase("state")
		bad += int(r.said >= 0 and int(r.total) != r.said)
		done[q[0]] = true
		print("%s: %d points (said %d), %d falls, %d tricks, %d seconds" % [r.tape, r.total, r.said, r.falls, r.tricks.size(), r.sec.size()])
		var f := FileAccess.open(opt.out, FileAccess.READ_WRITE) if FileAccess.file_exists(opt.out) else FileAccess.open(opt.out, FileAccess.WRITE)
		f.seek_end()
		f.store_line(JSON.stringify(r))
		f.close()
	if watch.errors > 0:
		print("%d engine errors; the first: %s" % [watch.errors, watch.texts.slice(0, 3)])
	quit(0 if bad == 0 and watch.errors == 0 else 1)
