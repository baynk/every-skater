extends SceneTree
## E. (beside prove_wild and prove_falls): somebody brakes to a standstill and stands (lib/stand.gd), near walls, in corners, on and beside kerbs; turns 720 degrees both ways on the spot, at 30,
## 60 and 120 frames a second, and pushes off: nothing of him goes through anything, he stays where he stands, he turns, and he gets away in five seconds.
##   godot --headless --path game -s res://tests/prove/prove_stand.gd -- --out ABS_DIR [--level DIR] [--shard i/n] [--places 300] [--turn S]
##   ... -- --show FILE.jsonl --match "check|kind" [--nth 0] [--level DIR]     one of them again, tick by tick
## One line of OUT/stand_<level>_<sim>_v<checks>_<i>of<n>.jsonl for every place.

const World := preload("res://tests/prove/lib/world.gd")
const Stand := preload("res://tests/prove/lib/stand.gd")
const Watch := preload("res://tests/prove/lib/watch.gd")
const Shares := preload("res://tests/prove/lib/shares.gd")
const CHECKS := ["world", "driver", "guard", "stand"]

var opt := {"out": "", "level": "res://level/", "shard": "0/1", "places": "300", "show": "", "match": "", "nth": "0", "turn": "0"}
var more := false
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
	var w := World.new()
	w.load_dir(root, opt.level)
	await physics_frame
	await physics_frame
	w.ready()
	var s := Stand.new()
	s.setup(w)
	if opt.show != "":
		_show(s)
		quit(0)
		return
	if not s.has_it():
		print("this simulation has no standing (SkaterSim.stands): nothing to run")
		quit(0)
		return
	var src := FileAccess.get_md5("res://src/sim/skater_sim.gd") + FileAccess.get_md5("res://src/sim/world_query.gd") + FileAccess.get_md5("res://src/sim/edge_set.gd")
	var key := src.md5_text().substr(0, 8)
	var chk := ""
	for c: String in CHECKS:
		chk += FileAccess.get_md5("res://tests/prove/lib/%s.gd" % c)
	chk = chk.md5_text().substr(0, 4)
	var out: String = opt.out
	DirAccess.make_dir_recursive_absolute(out)
	var sh: PackedStringArray = String(opt.shard).split("/")
	var me := int(sh[0])
	var of := int(sh[1])
	var head := "stand_%s_%s_v%s" % [w.key, key, chk]
	var path := out.path_join("%s_%dof%d.jsonl" % [head, me, of])
	var done := Shares.done(out, head, "i")
	print("level %s sim %s: %d flat places, %d wanted" % [w.key, key, s._flat.size(), int(opt.places)])
	var o := Shares.open(path)
	var n := 0
	for i in int(opt.places):
		if i % of != me or done.has(i):
			continue
		if n > 0 and Shares.over(opt.turn):
			more = true
			break
		n += 1
		var t := Time.get_ticks_msec()
		var p: Dictionary = s.place(i)
		var row := {"i": i, "kind": p.kind, "fps": p.get("fps", 0), "level": w.key, "sim": key, "places": int(opt.places)}
		if p.has("skip"):
			row.skip = p.skip
		else:
			var r: Dictionary = s.go(p)
			row.merge(r)
			row.hands = p.hands
			row.start = {"pos": [p.pos.x, p.pos.y, p.pos.z], "fwd": [p.fwd.x, p.fwd.y, p.fwd.z], "speed": p.speed, "seed": p.seed, "first": p.first, "fps": p.fps}
			# (exact, to be had again)
			row.exact = Marshalls.raw_to_base64(var_to_bytes(p))
		row.secs = (Time.get_ticks_msec() - t) / 1000.0
		row.errors = watch.errors
		row.error_texts = watch.texts
		o.store_line(JSON.stringify(_js(row)))
		o.flush()
		if n % 25 == 0:
			print("%d places" % n)
	if watch.errors > 0:
		print("SCRIPT ERRORS: %d: %s" % [watch.errors, watch.texts])
	quit(1 if watch.errors > 0 else (Shares.MORE if more else 0))


func _show(s) -> void:
	var pick := []
	for line in FileAccess.get_file_as_string(opt.show).split("\n", false):
		var r = JSON.parse_string(line)
		if r is Dictionary and r.has("exact"):
			var hit: bool = opt.match == "" or Array(String(opt.match).split("|", false)).all(func(q: String) -> bool: return String(r.kind).contains(q) or r.faults.any(func(f): return String(f.check).contains(q)))
			if hit:
				pick.append(r)
	print(pick.size(), " such places are kept")
	if pick.is_empty():
		return
	var r: Dictionary = pick[clampi(int(opt.nth), 0, pick.size() - 1)]
	print("place ", r.i, " kind ", r.kind, " fps ", r.fps, " end ", r.end)
	var p: Dictionary = bytes_to_var(Marshalls.base64_to_raw(r.exact))
	print("start ", p)
	var was := ""
	s.go(p, func(k: int, phase: String) -> void:
		var sim: SkaterSim = s.d.sim
		if phase != was or k % 24 == 0:
			print("%4d %-7s %-5s stands %s pos (%.3f, %.3f, %.3f) v %.2f heading %.0f" % [k, phase, SkaterSim.S.keys()[sim.state], s.stands(), sim.pos.x, sim.pos.y, sim.pos.z, sim.vel.length(), rad_to_deg(Stand.heading(sim.fwd))])
		was = phase)
	print("again: ", s.go(p))


func _js(v):
	if v is Vector3:
		return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]
	if v is Array:
		return v.map(func(q): return _js(q))
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _js(v[k])
		return d
	return v
