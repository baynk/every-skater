extends SceneTree
## B. Reads every grind edge of the level and brings a skater down on all of it.
##   godot --headless --path game -s res://tests/prove/prove_edges.gd -- --out ABS_DIR [--level DIR] [--shard i/n]
##        [--only TEXT|TEXT] [--first N --count N]
## One line per edge in OUT/edges_<level>_<sim>_v<checks>_<i>of<n>.jsonl; edges already there are not done again.

const World := preload("res://tests/prove/lib/world.gd")
const Edges := preload("res://tests/prove/lib/edges.gd")
const Watch := preload("res://tests/prove/lib/watch.gd")
const Shares := preload("res://tests/prove/lib/shares.gd")
const CHECKS := ["world", "driver", "edges"]

var opt := {"out": "", "level": "res://level/", "shard": "0/1", "only": "", "first": "0", "count": "1000000", "turn": "0"}
var more := false                       # (the turn was over, and there is more to do)
var watch := Watch.new()


func _initialize() -> void:
	OS.add_logger(watch)
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		opt[args[i].trim_prefix("--")] = args[i + 1]
		i += 2
	_run.call_deferred()


static func sim_key() -> String:
	var src := ""
	for f: String in ["skater_sim", "world_query", "edge_set"]:
		src += FileAccess.get_md5("res://src/sim/%s.gd" % f)
	return src.md5_text().substr(0, 8)


func _run() -> void:
	await process_frame
	var w := World.new()
	w.load_dir(root, opt.level)
	await physics_frame
	await physics_frame
	w.ready()
	var out: String = opt.out
	DirAccess.make_dir_recursive_absolute(out)
	var sh: PackedStringArray = String(opt.shard).split("/")
	var me := int(sh[0])
	var of := int(sh[1])
	var key := sim_key()
	print("level %s sim %s: %d edges" % [w.key, key, w.edges.polys.size()])
	var chk := ""
	for c: String in CHECKS:
		chk += FileAccess.get_md5("res://tests/prove/lib/%s.gd" % c)
	chk = chk.md5_text().substr(0, 4)
	var path := out.path_join("edges_%s_%s_v%s_%dof%d.jsonl" % [w.key, key, chk, me, of])
	var done := Shares.done(out, "edges_%s_%s_v%s" % [w.key, key, chk], "id")
	var f := Shares.open(path)
	var e := Edges.new()
	e.setup(w)
	var n := 0
	# every third edge of the list goes to the third shard: neighbours differ, so the work is even
	for i in range(int(opt.first), mini(int(opt.first) + int(opt.count), w.edges.polys.size())):
		if i % of != me or done.has(i):
			continue
		var P: EdgeSet.Poly = w.edges.polys[i]
		if opt.only != "" and not Array(String(opt.only).split("|", false)).any(func(q: String) -> bool: return ("%s/%s" % [P.get_meta("zone", ""), P.name]).contains(q)):
			continue
		if n > 0 and Shares.over(opt.turn):
			more = true
			break
		n += 1
		var t := Time.get_ticks_msec()
		var r := e.do_edge(i)
		r.secs = (Time.get_ticks_msec() - t) / 1000.0
		r.level = w.key
		r.sim = key
		r.all_edges = w.edges.polys.size()
		r.angles = [0.0] + Edges.ANGLES
		r.speeds = Edges.SPEEDS
		r.errors = watch.errors
		r.error_texts = watch.texts
		f.store_line(JSON.stringify(r))
		f.flush()
		print("%d %s/%s %s %.1f m: %s %d/%d, ground %d/%d, %d kinds of fault, %.1f s" % [i, r.zone, r.name, r.kind, r.length, r.verdict, r.tries.all[1], r.tries.all[0], r.ground.locked, r.ground.n, r.faults.size(), r.secs])
	if watch.errors > 0:
		print("SCRIPT ERRORS: %d: %s" % [watch.errors, watch.texts])
	quit(1 if watch.errors > 0 else (Shares.MORE if more else 0))
