extends SceneTree
## Does anybody get out of the place where A's energy says that somebody could (ways_out.json: "had")? Looked for on purpose (lib/escape.gd), and what happens to him who does.
##   godot --headless --path game -s res://tests/prove/prove_escape.gd -- --out ABS_DIR --level DIR --lists wild_places_*.bin --reach GRID.json --at "67.66,8.93,17.10" [--tries 36000] [--seed 1] [--slack 0.6] [--turn S]
##   ... --mode ends        of the ways that were found (no more than --most 12, each rim place once): with the same hands in the game's own session, and then without any for ten seconds: the line of
##                          what happens (headless is drawn by nobody: --fixed-fps 60)
## Rows: escape_search_<level>_<sim>_v<programs>_0of1.jsonl (a round each), escape_ends_*.jsonl (a way each). GRID.json: crown_report.py --grid (C and D; nobody's own start counts).

const World := preload("res://tests/prove/lib/world.gd")
const Escape := preload("res://tests/prove/lib/escape.gd")
const Climb := preload("res://tests/prove/lib/climb.gd")
const Played := preload("res://tests/prove/lib/played.gd")
const Watch := preload("res://tests/prove/lib/watch.gd")
const Shares := preload("res://tests/prove/lib/shares.gd")
const ROUND := 1200

var opt := {"out": "", "level": "res://level/", "lists": "", "reach": "", "at": "", "mode": "search", "tries": "36000", "seed": "1", "turn": "0", "most": "12", "slack": "0.6"}
var watch := Watch.new()
var w
var head := ""
var more := false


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
	var src := FileAccess.get_md5("res://src/sim/skater_sim.gd") + FileAccess.get_md5("res://src/sim/world_query.gd") + FileAccess.get_md5("res://src/sim/edge_set.gd")
	var prog := FileAccess.get_md5("res://tests/prove/lib/escape.gd") + FileAccess.get_md5("res://tests/prove/lib/climb.gd")
	head = "%s_%s_v%s" % [w.key, src.md5_text().substr(0, 8), prog.md5_text().substr(0, 4)]
	DirAccess.make_dir_recursive_absolute(opt.out)
	Escape.OUT_SLACK = float(opt.slack)
	var at: PackedFloat64Array = String(opt.at).split_floats(",")
	var c := Escape.new()
	c.begin(w, [Vector3(at[0], at[1], at[2])], _reach(), 9.0, _lists())
	print("at %s: %d places to begin at, %d things to go for, the rim is %d places, the lowest top %.2f m" % [opt.at, c.floors[0].size(), c.aims[0].size(), c.b.trees[0].tops.size(), _lowest(c)])
	if opt.mode == "search":
		_search(c)
	else:
		await _ends(c)
	if watch.errors > 0:
		print("%d engine errors; the first: %s" % [watch.errors, watch.texts.slice(0, 3)])
	quit(Shares.MORE if more else (0 if watch.errors == 0 else 1))


func _lowest(c: Escape) -> float:
	var y := 1e9
	for q: Vector3 in c.b.trees[0].tops:
		y = minf(y, q.y)
	return y


func _lists() -> Dictionary:
	return FileAccess.open(opt.lists, FileAccess.READ).get_var() if opt.lists != "" else {}


func _reach() -> Dictionary:
	var g := {}
	if opt.reach != "":
		for c: Array in JSON.parse_string(FileAccess.get_file_as_string(opt.reach)):
			g[Vector2i(int(c[0]), int(c[1]))] = float(c[2])
	return g


## Rounds until as many tries are made as are wanted, bred from the best of the rounds before.
func _search(c: Escape) -> void:
	var path := String(opt.out).path_join("escape_search_" + head + "_0of1.jsonl")
	var tries := 0
	var round := 0
	var pool: Array = []
	for r: Array in Shares.rows(opt.out, "escape_search_" + head):
		tries += int(r[2].tries)
		round += 1
		for x: Array in r[2].pool:
			pool.append([float(x[0]), Escape.unkept(x[1])])
	pool = Climb._best(pool)
	var n := 0
	while tries < int(opt.tries):
		if n > 0 and Shares.over(opt.turn):
			more = true
			return
		n += 1
		var t0 := Time.get_ticks_msec()
		var rng := RandomNumberGenerator.new()
		rng.seed = int(opt.seed) * 1000003 + round
		var row: Dictionary = c.round_of(0, ROUND, rng, pool)
		pool = row.pool
		row.round = round
		row.at = opt.at
		row.slack = float(opt.slack)
		row.secs = (Time.get_ticks_msec() - t0) / 1000.0
		# (the pool as it is kept: the hands, so that it can be gone on with)
		row.pool = row.pool.slice(0, 16).map(func(x: Array) -> Array: return [x[0], {"tree": 0, "g": {"p": Climb._v(x[1].p), "n": Climb._v(x[1].n), "dir": x[1].dir, "speed": x[1].speed, "moves": x[1].moves.map(func(y): return Climb._plain(y))}}])
		round += 1
		tries += ROUND
		var f := Shares.open(path)
		f.store_line(JSON.stringify(row, "", true, true))
		f.close()
		print("round %d: nearest %.2f m, out %d, %d tries, %.0f s" % [row.round, row.best, row.on.size(), tries, row.secs])


## A player of the game's own session that is begun and steered as the hands say, with what he does written down at every quarter of a second and at every event.
class Seen extends Played:
	var said: Array = []
	var _from := 0
	var out_at := -1
	var gone := Callable()

	func after() -> void:
		super.after()
		for e: Dictionary in sim.events:
			if e.e in ["bail", "respawn", "land", "stumble", "air", "lock", "wall"]:
				said.append([snappedf(_k / 120.0, 0.01), String(e.e), String(e.get("why", e.get("kind", "")))])
		if out_at < 0 and gone.call(sim.pos):
			out_at = _k
			said.append([snappedf(_k / 120.0, 0.01), "OUT", ""])
		if _k % 30 == 0 or (out_at >= 0 and _k % 10 == 0 and _k - out_at < 120):
			said.append([snappedf(_k / 120.0, 0.01), SkaterSim.S.keys()[sim.state], "%.2f %.2f %.2f" % [sim.pos.x, sim.pos.y, sim.pos.z], snappedf(sim.vel.length(), 0.1)])


func _ends(c: Escape) -> void:
	var found: Array = []
	var seen := {}
	for r: Array in Shares.rows(opt.out, "escape_search_" + head):
		for q: Dictionary in r[2].on:
			var res: Dictionary = c.play_kept(q)
			if not res.on:
				print("a way that is kept is not the same again: told, not used")
				continue
			var out_at := c.sim.pos
			var cell := Vector2i(int(floor(out_at.x / 2.0)), int(floor(out_at.z / 2.0)))
			if seen.has(cell):
				continue
			seen[cell] = true
			found.append([q, c.sim.pos, c.tape.duplicate()])
	found = found.slice(0, int(opt.most))
	if found.is_empty():
		print("no way was found: nothing to play")
		return
	var path := String(opt.out).path_join("escape_ends_" + head + "_0of1.jsonl")
	var p := Seen.new()
	p.open(w, root)
	p.read(_lists())
	for k in found.size():
		var q: Dictionary = found[k][0]
		var g: Dictionary = Escape.unkept(q)
		var t: PackedByteArray = found[k][2]
		var n: Vector3 = g.n
		var to: Vector3 = (g.moves[0].aim - g.p).slide(n)
		var dir := (to.normalized() if to.length() > 0.2 else Vector3.RIGHT.slide(n).normalized()).rotated(n, float(g.dir))
		p.clear()
		p.said = []
		p.out_at = -1
		p.gone = c.gone
		var st := {"kind": "ride", "pos": g.p + n * 0.001, "up": n, "fwd": dir, "vel": dir * float(g.speed), "seed": 7}
		await p.one(st, t.size() / 3 + 1200, func(i: int, inp: SimInput) -> void:
			inp.clear()
			if i < t.size() / 3:
				inp.x = (t[i * 3] - 128) / 100.0
				inp.y = (t[i * 3 + 1] - 128) / 100.0
				inp.set_bits(t[i * 3 + 2]))
		var row := {"way": k, "begins": [g.p.x, g.p.y, g.p.z], "speed": g.speed, "moves": g.moves.size(), "out_where": [found[k][1].x, found[k][1].y, found[k][1].z], "out_at_s": p.out_at / 120.0, "said": p.said, "ends": SkaterSim.S.keys()[p.sim.state], "ends_at": [p.sim.pos.x, p.sim.pos.y, p.sim.pos.z], "falls": p.falls}
		var f := Shares.open(path)
		f.store_line(JSON.stringify(row))
		f.close()
		print("way %d: begins at (%.1f, %.1f, %.1f) with %.1f m/s, %d moves; out at (%.1f, %.1f, %.1f); ends %s at (%.1f, %.1f, %.1f)" % [k, g.p.x, g.p.y, g.p.z, g.speed, g.moves.size(), found[k][1].x, found[k][1].y, found[k][1].z, row.ends, row.ends_at[0], row.ends_at[1], row.ends_at[2]])
		for x: Array in p.said:
			print("      ", x)
