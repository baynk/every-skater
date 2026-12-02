extends SceneTree
## E. (with prove_wild.gd): a fall on every square metre that can be ridden, at every wall and off every edge (lib/falls.gd), every
## tick of it watched (lib/guard.gd): nobody who has fallen goes through anything, is held in it, or gets up in it.
##   godot --headless --path game -s res://tests/prove/prove_falls.gd -- --out ABS_DIR [--level DIR] [--shard i/n]
##        [--chunks FIRST,COUNT] [--only TEXT|TEXT] [--steep 1 (only what is steeper than 34 degrees)]
##   ... -- --show FILE.jsonl --match "check|object" [--nth 0] [--level DIR]     one of them again, tick by tick
## Patches are done in chunks, every chunk an even sample of the whole level, one line of
## OUT/falls_<level>_<sim>_v<checks>_<i>of<n>.jsonl each; the edges go with them.

const World := preload("res://tests/prove/lib/world.gd")
const Falls := preload("res://tests/prove/lib/falls.gd")
const Watch := preload("res://tests/prove/lib/watch.gd")
const Shares := preload("res://tests/prove/lib/shares.gd")
const PER_CHUNK := 200
const CHECKS := ["world", "driver", "guard", "falls"]

var opt := {"out": "", "level": "res://level/", "shard": "0/1", "chunks": "", "only": "", "steep": "0", "show": "", "match": "", "nth": "0", "turn": "0"}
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


static func wanted(label: String, only: String) -> bool:
	return only == "" or Array(only.split("|", false)).any(func(q: String) -> bool: return label.contains(q))


func _run() -> void:
	await process_frame
	var t0 := Time.get_ticks_msec()
	var w := World.new()
	w.load_dir(root, opt.level)
	await physics_frame
	await physics_frame
	w.ready()
	var f := Falls.new()
	f.setup(w)
	if opt.show != "":
		_show(w, f)
		quit(0)
		return
	var src := FileAccess.get_md5("res://src/sim/skater_sim.gd") + FileAccess.get_md5("res://src/sim/world_query.gd") + FileAccess.get_md5("res://src/sim/edge_set.gd")
	var sim_key := src.md5_text().substr(0, 8)
	var chk := ""
	for c: String in CHECKS:
		chk += FileAccess.get_md5("res://tests/prove/lib/%s.gd" % c)
	chk = chk.md5_text().substr(0, 4)
	var out: String = opt.out
	DirAccess.make_dir_recursive_absolute(out)
	var patches: Array = w.patches()
	var n_chunks := int(ceil(patches.size() / float(PER_CHUNK)))
	print("level %s sim %s: %d patches, %d edges, %d chunks, ready in %.1f s" % [w.key, sim_key, patches.size(), w.edges.polys.size(), n_chunks, (Time.get_ticks_msec() - t0) / 1000.0])
	var sh: PackedStringArray = String(opt.shard).split("/")
	var me := int(sh[0])
	var of := int(sh[1])
	var path := out.path_join("falls_%s_%s_v%s_%dof%d.jsonl" % [w.key, sim_key, chk, me, of])
	var done := Shares.done(out, "falls_%s_%s_v%s" % [w.key, sim_key, chk], "chunk")
	var first := 0
	var count := n_chunks
	if opt.chunks != "":
		var c: PackedStringArray = String(opt.chunks).split(",")
		first = int(c[0])
		count = int(c[1])
	var o := Shares.open(path)
	var n := 0
	for c in range(first, mini(first + count, n_chunks)):
		if c % of != me or done.has(c):
			continue
		if n > 0 and Shares.over(opt.turn):
			more = true
			break
		n += 1
		var t := Time.get_ticks_msec()
		f.clear()
		var n_p := 0
		for i in range(c, patches.size(), n_chunks):
			if wanted(w.label(patches[i].o), opt.only) and (opt.steep == "0" or float(patches[i].n.y) <= Falls.STEEP):
				n_p += 1
				f.do_patch(patches[i])
		if opt.steep == "0":
			for e in range(c, w.edges.polys.size(), n_chunks):
				var P: EdgeSet.Poly = w.edges.polys[e]
				if wanted("%s/%s" % [P.get_meta("zone", ""), P.name], opt.only):
					f.do_edge(e)
		var r := f.result()
		for k: String in r.faults:
			for e: Dictionary in r.faults[k].examples:
				# (to the last bit: what is rounded soon is another fall)
				e.exact = Marshalls.raw_to_base64(var_to_bytes(e.start))
		r.chunk = c
		r.chunks = n_chunks
		r.patches = n_p
		r.all_patches = patches.size()
		r.level = w.key
		r.sim = sim_key
		r.secs = (Time.get_ticks_msec() - t) / 1000.0
		r.errors = watch.errors
		r.error_texts = watch.texts
		o.store_line(JSON.stringify(_js(r)))
		o.flush()
		print("chunk %d of %d: %d patches, %d falls, %d ticks, %.1f s, %d kinds of fault" % [c, n_chunks, n_p, r.falls, r.ticks, r.secs, r.faults.size()])
	if watch.errors > 0:
		print("SCRIPT ERRORS: %d: %s" % [watch.errors, watch.texts])
	quit(1 if watch.errors > 0 else (Shares.MORE if more else 0))


func _show(w, f) -> void:
	var pick := []
	for line in FileAccess.get_file_as_string(opt.show).split("\n", false):
		var r = JSON.parse_string(line)
		if r is Dictionary:
			for k: String in r.faults:
				if Array(String(opt.match).split("|", false)).all(func(q: String) -> bool: return k.contains(q)):
					for e: Dictionary in r.faults[k].examples:
						pick.append([k, e])
	print(pick.size(), " such falls are kept")
	if pick.is_empty():
		return
	var e: Dictionary = pick[clampi(int(opt.nth), 0, pick.size() - 1)][1]
	var s: Dictionary = bytes_to_var(Marshalls.base64_to_raw(e.exact))
	print(pick[clampi(int(opt.nth), 0, pick.size() - 1)][0], "\nstart ", s)
	var was := [-1]
	f.again(s, func(k: int) -> void:
		var sim: SkaterSim = f.d.sim
		var ev := ""
		for q: Dictionary in sim.events:
			ev += String(q.e) + (":" + String(q.why) if q.has("why") else "") + " "
		if sim.state != was[0] or k % 12 == 0 or not f.g.events.is_empty() or ev != "":
			var m: Vector3 = f.g.middle()
			print("%3d %-5s pos (%.3f, %.3f, %.3f) v (%.2f, %.2f, %.2f) up (%.2f, %.2f, %.2f) middle (%.3f, %.3f, %.3f) inside %s | %s| %s" % [k, SkaterSim.S.keys()[sim.state], sim.pos.x, sim.pos.y, sim.pos.z, sim.vel.x, sim.vel.y, sim.vel.z, sim.up.x, sim.up.y, sim.up.z, m.x, m.y, m.z, w.inside(m), ev, f.g.events.map(func(q): return q.check)])
		was[0] = sim.state
		f.g.events = [])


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
