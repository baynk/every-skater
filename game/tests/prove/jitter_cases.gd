extends SceneTree
## Single presses of real lines that break them when they alone are moved by up to 0.1 s (lib/cases.gd): how many survive
## on the simulation as it is now?
##   godot --headless --path game -s res://tests/prove/jitter_cases.gd [-- --only CAUSE] [--each 1] [--file ABS.json] [--level DIR] [--log 0]
## Prints, for every cause: how many of its cases still work as they were on the tape, and how many of those survive with the
## one press moved. --each 1 tells every case. Every run adds a line to research/prove/jitter_cases_runs.jsonl (--log 0: not).
## The cases are never edited. Made by:
##   ... -- --mode gather --lines DIR_OF_find_lines --out DIR [--shard i/n] [--secs 300] [--skip LINES]     candidates
##   ... -- --mode join --out DIR --commit HASH [--n 20]                                       the file, if it is not there yet

const World := preload("res://tests/prove/lib/world.gd")
const LineFile := preload("res://tests/prove/lib/linefile.gd")
const Cases := preload("res://tests/prove/lib/cases.gd")
const Watch := preload("res://tests/prove/lib/watch.gd")

var opt := {"mode": "run", "only": "", "each": "0", "file": "", "level": "res://level/", "log": "1", "lines": "", "out": "", "shard": "0/1", "secs": "300", "n": "20", "commit": "", "skip": "0"}
var watch := Watch.new()
var w
var sim_key := ""
var home := ""


func _initialize() -> void:
	OS.add_logger(watch)
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i + 1 < args.size():
		opt[args[i].trim_prefix("--")] = args[i + 1]
		i += 2
	home = ProjectSettings.globalize_path("res://").path_join("../research/prove").simplify_path()
	if opt.file == "":
		opt.file = home.path_join("jitter_cases.json")
	_run.call_deferred()


func _run() -> void:
	await process_frame
	w = World.new()
	w.load_dir(root, opt.level)
	await physics_frame
	await physics_frame
	w.ready()
	var sim := ""
	for f: String in ["sim/skater_sim", "sim/world_query", "sim/edge_set"]:
		sim += FileAccess.get_md5("res://src/%s.gd" % f)
	sim_key = sim.md5_text().substr(0, 8)
	match opt.mode:
		"gather":
			_gather()
		"join":
			_join()
		_:
			_play()
	if watch.errors > 0:
		print("%d engine errors; the first: %s" % [watch.errors, watch.texts.slice(0, 3)])
	quit(0 if watch.errors == 0 else 1)


# ---- running them -----------------------------------------------------------------------------------

func _play() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(opt.file))
	if not (d is Dictionary):
		print("no cases in ", opt.file)
		return
	var t0 := Time.get_ticks_msec()
	var c := Cases.new()
	c.setup(w)
	print("%s: %d cases, made %s on %s, level %s; this is level %s, simulation %s" % [String(opt.file).get_file(), d.cases.size(), d.made, d.commit, d.level, w.key, sim_key])
	var by := {}
	var by_press := {}
	for q: Dictionary in d.cases:
		if opt.only != "" and q.cause != opt.only:
			continue
		if not by.has(q.cause):
			by[q.cause] = [0, 0, 0]
			by_press[q.cause] = {}
		var b: Array = by[q.cause]
		var as_it_was: Dictionary = c.play(q, false)
		var moved: Dictionary = c.play(q, true)
		b[0] += 1
		b[1] += int(as_it_was.ok)
		b[2] += int(as_it_was.ok and moved.ok)
		var pk := "%s %s" % [q.press, "early" if int(q.moved.by) < 0 else "late"]
		if not by_press[q.cause].has(pk):
			by_press[q.cause][pk] = [0, 0, 0]
		by_press[q.cause][pk][0] += 1
		by_press[q.cause][pk][1] += int(as_it_was.ok)
		by_press[q.cause][pk][2] += int(as_it_was.ok and moved.ok)
		if opt.each == "1":
			print("  %-24s %s%s   %s" % [q.id, "works" if as_it_was.ok else "NO LONGER WORKS (%s)" % as_it_was.why, ", survives" if moved.ok else ", breaks (%s)" % moved.why, q.what])
	print("%-22s %6s %20s %36s" % ["cause", "cases", "work as on the tape", "of those survive the moved press"])
	var sum := [0, 0, 0]
	for cause: String in by:
		var b: Array = by[cause]
		for i in 3:
			sum[i] += b[i]
		var parts: Array = []
		for pk: String in by_press[cause]:
			parts.append("%s %d of %d" % [pk, by_press[cause][pk][2], by_press[cause][pk][1]])
		print("%-22s %6d %20d %20d  (%3.0f%%)   %s" % [cause, b[0], b[1], b[2], 100.0 * b[2] / maxf(b[1], 1.0), "; ".join(parts)])
	print("%-22s %6d %20d %20d  (%3.0f%%)   %.0f s" % ["all", sum[0], sum[1], sum[2], 100.0 * sum[2] / maxf(sum[1], 1.0), (Time.get_ticks_msec() - t0) / 1000.0])
	if opt.log != "0" and opt.only == "":
		_add(home.path_join("jitter_cases_runs.jsonl"), {"when": Time.get_datetime_string_from_system(), "file": String(opt.file).get_file(), "level": w.key, "sim": sim_key, "by": by})


static func _add(path: String, d: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.READ_WRITE) if FileAccess.file_exists(path) else FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line(JSON.stringify(d))
	f.close()


# ---- making them ------------------------------------------------------------------------------------

func _gather() -> void:
	var t0 := Time.get_ticks_msec()
	var m := LineFile.merge(opt.lines, "lines_%s_%s" % [w.key, sim_key])
	var keys: Array = m.lines.keys()
	keys.sort_custom(func(a, b): return String(a).md5_text() < String(b).md5_text())
	var q: PackedStringArray = String(opt.shard).split("/")
	DirAccess.make_dir_recursive_absolute(opt.out)
	var path := String(opt.out).path_join("cand_%s_%s_%sof%s_%s.jsonl" % [w.key, sim_key, q[0], q[1], opt.skip])
	var c := Cases.new()
	c.setup(w)
	var n := 0
	for i in keys.size():
		if i % int(q[1]) != int(q[0]):
			continue
		if Time.get_ticks_msec() - t0 > int(opt.secs) * 1000:
			break
		if i / int(q[1]) < int(opt.skip):
			continue
		var l: Dictionary = LineFile.cut(c.rig, m, m.lines[keys[i]])
		var had := c.found.size()
		c.gather({"key": keys[i]}, l.start, l.tape, LineFile.ints(m.lines[keys[i]].seq), int(l.line_tick) - 1)
		for x: Dictionary in c.found.slice(had):
			_add(path, x)
		n += 1
		print("line %d of %d: %d tried, %s; left out %s" % [n, keys.size(), c.tried, c.by_cause, c.unsound])


func _join() -> void:
	if FileAccess.file_exists(opt.file):
		print(opt.file, " is there already: cases are never edited")
		return
	var c := Cases.new()
	c.setup(w)
	var files: Array = []
	for f in DirAccess.get_files_at(opt.out):
		if f.begins_with("cand_%s_%s_" % [w.key, sim_key]) and f.ends_with(".jsonl"):
			files.append(f)
	files.sort()
	for f: String in files:
		for l in FileAccess.get_file_as_string(String(opt.out).path_join(f)).split("\n", false):
			var d = JSON.parse_string(l)
			if d is Dictionary:
				c.found.append(d)
	var all := c.take(int(opt.n))
	var n := {}
	for x: Dictionary in all:
		n[x.cause] = int(n.get(x.cause, 0)) + 1
	var out := {"made": Time.get_date_string_from_system(), "commit": opt.commit, "level": w.key, "sim": sim_key, "n": n, "what": "stretches of real lines: start (what differs from a simulation after reset), hands by tick (gzipped, three bytes a tick: 128 + 100 x, 128 + 100 y, buttons), the way they went (for steering), and one press or release that is moved by so many ticks of 1/120 s. Never edit a case.", "cases": all}
	var f := FileAccess.open(opt.file, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, " ", true, true))
	f.close()
	print("%d cases of %d candidates: %s; not taken %s" % [all.size(), c.found.size(), n, c.unsound])
