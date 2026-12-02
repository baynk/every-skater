extends SceneTree
## Why lines of a fixed set do not land with hands that are off (lib/why.gd): of every line that lands in half of its plays or less, one play of each of
## the commonest ways of going wrong, and of that play the presses that did it, and how far each of them may be off before it does.
##   godot --headless --path game -s res://tests/prove/why_lines.gd -- --out ABS_DIR --set ABS.json.gz --rows DIR_OF_jitter_set [--level DIR] [--shard i/n]
##        [--hands sight|steered] [--samples 20] [--plays 4] [--all 0]
## --rows: what jitter_set.gd has written of the same set on the same simulation (which plays did not land, and what went wrong first).
## One line of why_<level>_<sim>_<hands>_v<programs>_<i>of<n>.jsonl a line of the set. Read: tools/prove/why.py

const World := preload("res://tests/prove/lib/world.gd")
const Jitter := preload("res://tests/prove/lib/jitter.gd")
const Why := preload("res://tests/prove/lib/why.gd")
const Again := preload("res://tests/prove/lib/again.gd")
const Shares := preload("res://tests/prove/lib/shares.gd")
const Watch := preload("res://tests/prove/lib/watch.gd")

var opt := {"out": "", "set": "", "rows": "", "level": "res://level/", "shard": "0/1", "hands": "sight", "samples": "20", "plays": "4", "all": "0", "turn": "0"}
var more := false                       # (the turn was over, and there is more to do)
var watch := Watch.new()


func _initialize() -> void:
	OS.add_logger(watch)
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i + 1 < args.size():
		opt[args[i].trim_prefix("--")] = args[i + 1]
		i += 2
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var t0 := Time.get_ticks_msec()
	var w := World.new()
	w.load_dir(root, opt.level)
	await physics_frame
	await physics_frame
	w.ready()
	var sim := ""
	for f: String in ["sim/skater_sim", "sim/world_query", "sim/edge_set"]:
		sim += FileAccess.get_md5("res://src/%s.gd" % f)
	var prog := FileAccess.get_md5("res://src/score/line_score.gd")
	for f: String in ["rig", "jitter", "why"]:
		prog += FileAccess.get_md5("res://tests/prove/lib/%s.gd" % f)
	var d = JSON.parse_string(FileAccess.get_file_as_bytes(opt.set).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8())
	var sim_key := sim.md5_text().substr(0, 8)
	DirAccess.make_dir_recursive_absolute(opt.out)
	var rows := {}
	for r: Array in _rows(opt.rows, "jitter_%s_%s_v" % [w.key, sim_key]):
		rows[int(r[2].i)] = r[2]
	var q: PackedStringArray = String(opt.shard).split("/")
	var head := "why_%s_%s_%s_v%s" % [w.key, sim_key, opt.hands, prog.md5_text().substr(0, 4)]
	var done := Shares.done(opt.out, head, "i")
	var o := Shares.open(String(opt.out).path_join("%s_%sof%s.jsonl" % [head, q[0], q[1]]))
	var mode: int = Jitter.SIGHT if opt.hands == "sight" else Jitter.STEERED
	print("%d lines, %d played before, %d done" % [d.lines.size(), rows.size(), done.size()])
	var n_done := 0
	for i in d.lines.size():
		if i % int(q[1]) != int(q[0]) or done.has(i) or not rows.has(i):
			continue
		var r: Dictionary = rows[i]
		if r.again == "":
			continue
		if n_done > 0 and Shares.over(opt.turn):
			more = true
			break
		n_done += 1
		var l: Dictionary = d.lines[i]
		var n: Array = r["line_" + String(opt.hands)]
		var row := {"i": i, "key": l.key, "hands": opt.hands, "of": n, "spots": l.seq.size(), "tricks": r.names.size(), "secs": l.secs, "causes": []}
		if (float(n[0]) * 2.0 <= float(n[1]) or opt.all == "1") and int(n[0]) < int(n[1]) and r.again == "by tape":
			var t1 := Time.get_ticks_msec()
			var t := Marshalls.base64_to_raw(l.tape).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
			var j := Jitter.new()
			j.setup(w)
			j.line_of(l.seq)
			j._record(l.start, t)
			j.begin_at = int(r.begin)
			var y := Why.new()
			y.setup(j, l.start, t)
			# the plays, as they were thrown
			var rng := RandomNumberGenerator.new()
			rng.seed = String(l.key).hash()
			var by: Array = []
			for k in int(opt.samples):
				by.append(Why.draw(t, rng, Jitter.MOST, j.begin_at))
			var ways := {}
			for f: Array in r["first_" + String(opt.hands)]:
				ways.get_or_add("%d|%s" % [int(f[0]), f[2]], []).append(int(f[4]))
			var names: Array = ways.keys()
			names.sort_custom(func(a, b): return ways[a].size() > ways[b].size())
			for x: String in names.slice(0, int(opt.plays)):
				var c: Dictionary = y.cause(by[ways[x][0]], mode)
				if c.is_empty():
					c = {"what": "lands now", "guilty": [], "trick": 0, "kind": ""}
				c.merge({"play": ways[x][0], "plays": ways[x].size(), "told": x})
				row.causes.append(c)
			row.left_out = names.slice(int(opt.plays)).map(func(x): return ways[x].size()).reduce(func(a, b): return a + b, 0)
			row.tried = y.plays
			row.took = (Time.get_ticks_msec() - t1) / 1000.0
		row.errors = watch.errors
		o.store_line(JSON.stringify(row))
		o.flush()
	print("%.0f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	if watch.errors > 0:
		print("%d engine errors; the first: %s" % [watch.errors, watch.texts.slice(0, 3)])
	quit((Shares.MORE if more else 0) if watch.errors == 0 else 1)


## (of whatever version of the programs)
static func _rows(dir: String, begin: String) -> Array:
	var got: Array = []
	var heads := {}
	for f in DirAccess.get_files_at(dir):
		if f.begins_with(begin) and f.ends_with(".jsonl"):
			heads[f.substr(0, f.rfind("_"))] = true
	for h: String in heads:
		got.append_array(Shares.rows(dir, h))
	return got
