extends SceneTree
## Is there a way on to a bough of a tree? (A's rows of the trees' crowns: the program puts him there; with the height and speed somebody had near there he could be there; this looks for a way.)
##   godot --headless --path game -s res://tests/prove/prove_crowns.gd -- --out ABS_DIR --level DIR --lists wild_places_*.bin --reach GRID.json [--mode search|wild|tapes] [--total SECONDS]
##        [--runs 1000] [--tapes FOLDER_OF_ROWS] [--seed 1] [--turn S]
## search: tree after tree, rounds of tries (lib/climb.gd), bred from the best of the rounds before; a row a round in climb_<level>_<sim>.jsonl.  wild: so many wild players (lib/wild.gd)
## of 20 s begun on the ground within 25 m of a tree, with guard.gd watching; climb_wild_*.jsonl.  tapes: every tape that D's bots (tapes_*.jsonl) and C's searches (lines_*.json.gz) kept: how
## near the board came to a bough and for how many ticks it was over one; climb_tapes_*.jsonl.
## GRID.json: [[x, z, metres], ...] 2 m cells (tools/prove/crown_report.py --grid makes it).   Report: tools/prove/crown_report.py

const World := preload("res://tests/prove/lib/world.gd")
const Boughs := preload("res://tests/prove/lib/boughs.gd")
const Climb := preload("res://tests/prove/lib/climb.gd")
const Wild := preload("res://tests/prove/lib/wild.gd")
const Rig := preload("res://tests/prove/lib/rig.gd")
const LineFile := preload("res://tests/prove/lib/linefile.gd")
const Watch := preload("res://tests/prove/lib/watch.gd")
const Shares := preload("res://tests/prove/lib/shares.gd")
const TRIES := 1200

var opt := {"out": "", "level": "res://level/", "lists": "", "reach": "", "mode": "search", "total": "5400", "runs": "1000", "tapes": "", "seed": "1", "turn": "0"}
var watch := Watch.new()
var w
var b
var more := false
var head := ""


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
	w = World.new()
	w.load_dir(root, opt.level)
	await physics_frame
	await physics_frame
	w.ready()
	b = Boughs.new()
	b.setup(w, 2.0)
	await physics_frame
	var src := FileAccess.get_md5("res://src/sim/skater_sim.gd") + FileAccess.get_md5("res://src/sim/world_query.gd") + FileAccess.get_md5("res://src/sim/edge_set.gd")
	var prog := FileAccess.get_md5("res://tests/prove/lib/climb.gd") + FileAccess.get_md5("res://tests/prove/lib/boughs.gd")
	head = "climb_%s_%s_%s_v%s" % [opt.mode, w.key, src.md5_text().substr(0, 8), prog.md5_text().substr(0, 4)]
	DirAccess.make_dir_recursive_absolute(opt.out)
	for k in b.trees.size():
		var t: Dictionary = b.trees[k]
		print("tree %d at (%.1f, %.1f), foot %.2f: %d triangles, %d of them up there, %d points one could stand on from %.2f to %.2f m" % [k, t.foot.x, t.foot.z, t.foot.y, t.tris, t.wood, t.tops.size(), t.lo.y, t.hi.y])
	match String(opt.mode):
		"search":
			_search()
		"wild":
			_wild()
		"tapes":
			_tapes()
		"again":
			_again()
		"from":
			_from()
		"tape":
			_tape()
	if watch.errors > 0:
		print("%d engine errors; the first: %s" % [watch.errors, watch.texts.slice(0, 3)])
	quit(_code if _code >= 0 else ((Shares.MORE if more else 0) if watch.errors == 0 else 1))


func _lists() -> Dictionary:
	return FileAccess.open(opt.lists, FileAccess.READ).get_var() if opt.lists != "" else {}


func _reach() -> Dictionary:
	var g := {}
	if opt.reach != "":
		for c: Array in JSON.parse_string(FileAccess.get_file_as_string(opt.reach)):
			g[Vector2i(int(c[0]), int(c[1]))] = float(c[2])
	return g


func _search() -> void:
	var c := Climb.new()
	c.setup(w, b, _reach(), 9.0, _lists())
	for k in b.trees.size():
		print("tree %d: %d places to begin at, %d things to go for" % [k, c.floors[k].size(), c.aims[k].size()])
	var path := String(opt.out).path_join(head + "_0of1.jsonl")
	var pools := {}
	var used := 0.0
	var rounds := {}
	for r: Array in Shares.rows(opt.out, head):
		var row: Dictionary = r[2]
		used += float(row.secs)
		var k := int(row.tree)
		rounds[k] = int(rounds.get(k, 0)) + 1
		for x: Array in row.pool:
			pools.get_or_add(k, []).append([float(x[0]), Climb.unkept(x[1])])
	for k: int in pools:
		pools[k] = Climb._best(pools[k])
	var n := 0
	while used < float(opt.total):
		var k := 0
		for x in b.trees.size():
			if int(rounds.get(x, 0)) < int(rounds.get(k, 0)):
				k = x
		if n > 0 and Shares.over(opt.turn):
			more = true
			return
		n += 1
		var t0 := Time.get_ticks_msec()
		var rng := RandomNumberGenerator.new()
		rng.seed = int(opt.seed) * 1000003 + k * 1009 + int(rounds.get(k, 0))
		var row: Dictionary = c.round_of(k, TRIES, rng, pools.get(k, []))
		pools[k] = row.pool
		row.round = int(rounds.get(k, 0))
		rounds[k] = int(rounds.get(k, 0)) + 1
		row.secs = (Time.get_ticks_msec() - t0) / 1000.0
		used += row.secs
		var p: Array = []
		for x: Array in row.pool.slice(0, 16):
			p.append([x[0], {"tree": k, "g": {"p": Climb._v(x[1].p), "n": Climb._v(x[1].n), "dir": x[1].dir, "speed": x[1].speed, "moves": x[1].moves.map(func(y): return Climb._plain(y))}}])
		row.pool = p
		var f := Shares.open(path)
		f.store_line(JSON.stringify(row, "", true, true))
		f.close()
		print("tree %d round %d: nearest %.2f m, on it %d, %.0f s" % [k, row.round, row.best, row.on.size(), row.secs])


## Wild hands that begin on the ground near a tree, watched by the guard.
func _wild() -> void:
	var c := Climb.new()
	var lists := _lists()
	c.setup(w, b, _reach(), 9.0, lists)
	var wild := Wild.new()
	wild.setup(w)
	wild.read(lists)
	var path := String(opt.out).path_join(head + "_0of1.jsonl")
	var done := Shares.done(opt.out, head, "run")
	var n := 0
	for r in int(opt.runs):
		if done.has(r):
			continue
		if n > 0 and Shares.over(opt.turn):
			more = true
			return
		n += 1
		var k: int = r % b.trees.size()
		wild.fresh(int(opt.seed) * 100003 + r)
		wild.fps = [30, 60, 120][r % 3]
		var q: Dictionary = c.floors[k][wild.rng.randi() % c.floors[k].size()]
		var a := wild.rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a)).slide(q.n).normalized()
		wild._use({"kind": "ride", "pos": q.p + q.n * 0.001, "up": q.n, "fwd": d, "vel": d * c.allowed(q.p) * sqrt(wild.rng.randf_range(0.1, 1.0)), "seed": 7})
		wild.guard.begin()
		wild.inp.clear()
		wild._goal = {}
		wild._goal_t = 0
		wild._win = {"name": "none", "left": 0}
		c.sim = wild.sim
		var m := {"d": 99.0, "on": false, "head": false, "hips": false, "board": false, "through": [], "ticks": 0, "above": 0, "high": -1e9}
		var was := PackedVector3Array()
		var through: Array = []
		var per := 120 / wild.fps
		for t in 2400:
			if t % per == 0:
				wild._hands(per)
			wild._record()
			wild.guard.before()
			wild.sim.tick(wild.inp, Wild.DT)
			wild.guard.after()
			wild.sim.events.clear()
			m.ticks += 1
			if wild.sim.state != SkaterSim.S.BAIL:
				c._look(m, k, t, was)
			else:
				was.clear()
			for e: Dictionary in wild.guard.events:
				if through.size() < 5 and str(e).contains("Tree"):
					through.append(str(e).left(300))
			wild.guard.events = []
		var f := Shares.open(path)
		f.store_line(JSON.stringify({"run": r, "tree": k, "d": m.d, "on": m.on, "head": m.head, "hips": m.hips, "board": m.board, "crossed": m.through.size(), "guard": through, "above": m.above, "ticks": m.ticks, "errors": watch.errors}))
		f.close()


## What is kept of the search, played again with the guard and laid open:  --mode again --what on|through|nearest [--tree K] [--most N]
func _again() -> void:
	var want: String = opt.get("what", "on")
	var c := Climb.new()
	c.setup(w, b, _reach(), 9.0, _lists())
	var Guard := load("res://tests/prove/lib/guard.gd")
	var n := 0
	var rows: Array = Shares.rows(opt.out, "climb_search_%s_" % w.key + head.split("_")[3] + "_" + head.split("_")[4])
	rows.sort_custom(func(x, y): return float(x[2].best) < float(y[2].best))
	for r: Array in rows:
		var row: Dictionary = r[2]
		if opt.has("tree") and int(row.tree) != int(opt.tree):
			continue
		var list: Array = [row.nearest] if want == "nearest" else (row.on if want == "on" else row.through_at.map(func(x): return x[1]))
		for q: Dictionary in list:
			n += 1
			if n > int(opt.get("most", "6")):
				return
			var k := int(q.tree)
			var g: Dictionary = Climb.unkept(q)
			var res: Dictionary = c.play(g, k)
			print("=== tree %d round %s, %s: begun at (%.2f, %.2f, %.2f), %.1f m/s, %d moves; nearest %.2f m, on it %s, through %s, touched board %s hips %s head %s" % [k, row.round, want, g.p.x, g.p.y, g.p.z, g.speed, g.moves.size(), res.d, res.on, res.through, res.board, res.hips, res.head])
			# the same tape again, watched
			var t: PackedByteArray = c.tape.duplicate()
			var guard = Guard.new()
			guard.setup(w, c.sim)
			c.sim.restore(c._fresh)
			_put(c, g)
			guard.begin()
			var st := -1
			var told := 0
			for i in t.size() / 3:
				c.inp.x = (t[i * 3] - 128) / 100.0
				c.inp.y = (t[i * 3 + 1] - 128) / 100.0
				c.inp.set_bits(t[i * 3 + 2])
				guard.before()
				c.sim.tick(c.inp, Climb.DT)
				guard.after()
				var ev := ""
				for e: Dictionary in c.sim.events:
					if not (e.e in ["push", "foot", "aim"]):
						ev += " " + String(e.e) + (":" + String(e.why) if e.has("why") else "")
				c.sim.events.clear()
				var near: Array = b.nearest(c.sim.pos, k, 3.0)
				if c.sim.state != st or ev != "" or float(near[1]) < 0.12 and told < 60:
					told += 1
					print("  %3d %-5s (%.2f, %.2f, %.2f) %.1f m/s head %.2f, bough %.2f m%s" % [i, SkaterSim.S.keys()[c.sim.state], c.sim.pos.x, c.sim.pos.y, c.sim.pos.z, c.sim.vel.length(), c.sim.head, near[1], ev])
					st = c.sim.state
				for e: Dictionary in guard.events:
					print("      GUARD ", str(e).left(260))
				guard.events = []


## The ways that were found, as tapes, on the simulation as it is now: is there a tick in which he skates on a tree (RIDE, GRIND, WALL on its wood)? Ends with 1 if there is.
##   --mode tape --file research/prove/crown_ways.json
func _tape() -> void:
	var c := Climb.new()
	c.setup(w, b, {}, 9.0)
	var n := 0
	var on_wood := 0
	for q: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(opt.file)):
		var g: Dictionary = Climb.unkept(q)
		var t := Marshalls.base64_to_raw(q.tape).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
		c.sim.restore(c._fresh)
		_put(c, g)
		var ticks := 0
		var first := -1
		var what := ""
		var ended := ""
		for i in t.size() / 3 + 240:
			if i < t.size() / 3:
				c.inp.x = (t[i * 3] - 128) / 100.0
				c.inp.y = (t[i * 3 + 1] - 128) / 100.0
				c.inp.set_bits(t[i * 3 + 2])
			else:
				c.inp.clear()
			c.sim.tick(c.inp, Climb.DT)
			c.sim.events.clear()
			if c.sim.state == SkaterSim.S.BAIL:
				ended = "fell at tick %d (%s)" % [i, c.sim.bail_why]
				break
			if b.on(c.sim):
				ticks += 1
				if first < 0:
					first = i
					what = SkaterSim.S.keys()[c.sim.state]
		n += 1
		on_wood += int(ticks > 0)
		print("way %d (tree %s), %s: %s%s" % [n - 1, q.tree, "skates on the tree for %d ticks from tick %d on (%s)" % [ticks, first, what] if ticks > 0 else "is never on the tree", ended, "" if ended != "" else "rolls on"])
	print("%d ways, %d of them on a tree" % [n, on_wood])
	if on_wood > 0:
		_code = 1


var _code := -1


## From the bough he has got on to, with many hands (none, forward, all sorts), three seconds each, watched as A watches: does anything of him go through the wood?
##   --mode from [--hands 60] [--most 40]        climb_from_*.jsonl: one row a way on to a bough
func _from() -> void:
	var c := Climb.new()
	c.setup(w, b, _reach(), 9.0, _lists())
	var Driver := load("res://tests/prove/lib/driver.gd")
	var path := String(opt.out).path_join(head + "_0of1.jsonl")
	var done := Shares.done(opt.out, head, "way")
	var rows: Array = Shares.rows(opt.out, "climb_search_%s_%s_%s" % [w.key, head.split("_")[3], head.split("_")[4]])
	var way := -1
	var n := 0
	for r: Array in rows:
		for q: Dictionary in r[2].on:
			way += 1
			if done.has(way) or way >= int(opt.get("most", "40")):
				continue
			if n > 0 and Shares.over(opt.turn):
				more = true
				return
			n += 1
			var res: Dictionary = c.play(Climb.unkept(q), int(q.tree))
			var at := {"kind": "ride", "pos": c.sim.pos, "vel": c.sim.vel, "up": c.sim.up, "fwd": c.sim.fwd}
			var row := {"way": way, "tree": int(q.tree), "on": res.on, "state": SkaterSim.S.keys()[c.sim.state], "at": [c.sim.pos.x, c.sim.pos.y, c.sim.pos.z], "v": c.sim.vel.length(), "runs": 0, "found": {}, "examples": []}
			for k in int(opt.get("hands", "60")):
				var d = Driver.new()
				d.setup(w)
				var start := at.duplicate()
				start.seed = 1000 * way + k
				d.start_again(start)
				var rng := RandomNumberGenerator.new()
				rng.seed = start.seed
				var mode: String = ["mash", "mash", "mash", "neutral", "fwd"][k % 5]
				d.run(360, mode, [30, 120][k % 2], rng)
				row.runs += 1
				for f: Dictionary in d.found:
					var key := "%s|%s" % [f.check, f.get("object", "")]
					row.found[key] = int(row.found.get(key, 0)) + 1
					if String(f.check).begins_with("through") or f.check in ["inside", "sunk", "below"]:
						if row.examples.size() < 4:
							row.examples.append({"fault": str(f).left(300), "seed": start.seed, "mode": mode, "fps": [30, 120][k % 2]})
			var o := Shares.open(path)
			o.store_line(JSON.stringify(row, "", true, true))
			o.close()
			print("way %d (tree %d) at (%.2f, %.2f, %.2f): %d runs, %s" % [way, row.tree, row.at[0], row.at[1], row.at[2], row.runs, row.found])


func _put(c, g: Dictionary) -> void:
	var sim: SkaterSim = c.sim
	var n: Vector3 = g.n
	var to: Vector3 = (g.moves[0].aim - g.p).slide(n)
	var dir := (to.normalized() if to.length() > 0.2 else Vector3.RIGHT.slide(n).normalized()).rotated(n, float(g.dir))
	sim.reset(g.p, dir if absf(dir.y) < 0.99 else Vector3.RIGHT, 0.0, 7)
	sim.pos = g.p + n * 0.001
	sim.up = n
	sim.fwd = dir
	sim.vel = dir * float(g.speed)
	sim.grounded = true
	sim._contact_prev = true
	sim.events.clear()
	c.inp.clear()


## What was kept on tape of C and D, played again.
func _tapes() -> void:
	var path := String(opt.out).path_join(head + "_0of1.jsonl")
	var done := {}
	for r: Array in Shares.rows(opt.out, head):
		done[String(r[2].what)] = true
	var rig := Rig.new()
	rig.setup(w)
	rig.keep = false
	var names: Array = []
	for f in DirAccess.get_files_at(opt.tapes):
		if f.begins_with("tapes_%s" % w.key) or f.begins_with("lines_%s" % w.key) and f.ends_with(".json.gz"):
			names.append(f)
	names.sort()
	var n := 0
	for f: String in names:
		var parts := 12 if f.begins_with("tapes_") else 1
		for part in parts:
			var what := "%s %d/%d" % [f, part, parts]
			if done.has(what):
				continue
			if n > 0 and Shares.over(opt.turn):
				more = true
				return
			n += 1
			var sum := {"what": what, "ticks": 0, "above": 0, "tapes": 0, "trees": b.trees.map(func(_t): return {"d": 99.0, "at": [], "above": 0})}
			if parts > 1:
				var i := 0
				for l in FileAccess.get_file_as_string(String(opt.tapes).path_join(f)).split("\n", false):
					i += 1
					if i % parts != part:
						continue
					var d = JSON.parse_string(l)
					if d is Dictionary and d.has("tape"):
						rig.begin(d.start, 120.0)
						_skate(rig, Marshalls.base64_to_raw(d.tape).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP), sum)
						sum.tapes += 1
			else:
				_tree_of_lines(rig, LineFile.read(String(opt.tapes).path_join(f)), sum)
			var o := Shares.open(path)
			o.store_line(JSON.stringify(sum))
			o.close()
			print("%s: %.1f h" % [what, sum.ticks / 432000.0])


## Every stretch of tape once: from where the one before it ended.
func _tree_of_lines(rig: Rig, d: Dictionary, sum: Dictionary) -> void:
	var start := {}                      # root stretch -> where it begins
	var kids := {}
	for id: String in d.nodes:
		var p := int(d.nodes[id][0])
		kids.get_or_add(p, []).append(int(id))
	for l: Dictionary in d.lines:
		var id := int(l.node)
		while int(d.nodes[str(id)][0]) >= 0:
			id = int(d.nodes[str(id)][0])
		start[id] = l.start
	for r: int in kids.get(-1, []):
		if not start.has(r):
			continue
		rig.begin(start[r], 120.0)
		var stack: Array = [[r, rig.save()]]
		while not stack.is_empty():
			var x: Array = stack.pop_back()
			rig.restore(x[1])
			_skate(rig, Marshalls.base64_to_raw(d.nodes[str(x[0])][1]), sum)
			sum.tapes += 1
			var s: Dictionary = {}
			for c: int in kids.get(x[0], []):
				if s.is_empty():
					s = rig.save()
				stack.append([c, s])


func _skate(rig: Rig, t: PackedByteArray, sum: Dictionary) -> void:
	var sim := rig.sim
	for i in t.size() / 3:
		rig.inp.x = (t[i * 3] - 128) / 100.0
		rig.inp.y = (t[i * 3 + 1] - 128) / 100.0
		rig.inp.set_bits(t[i * 3 + 2])
		rig.step()
		sum.ticks += 1
		if i % 3 == 0 and sim.state != SkaterSim.S.BAIL:
			var p := sim.pos
			for k in b.trees.size():
				var tr: Dictionary = b.trees[k]
				var box := p.distance_to(p.clamp(tr.lo, tr.hi))
				if box >= 4.0:
					continue
				var m: Dictionary = sum.trees[k]
				if box < float(m.d):
					var q: Array = b.nearest(p, k)
					if int(q[0]) >= 0 and float(q[1]) < float(m.d):
						m.d = snappedf(float(q[1]), 0.001)
						m.at = [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01), SkaterSim.S.keys()[sim.state]]
				if box < 0.6 and b.above(p):
					m.above += 3
					sum.above += 3
