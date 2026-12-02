extends SceneTree
## Which goals do the programs' runs meet, and when? Whole runs of the proving programs' bots (those that press anything, those that hold everything, those that time it
## badly, those that go from thing to thing), taped runs, and the lines the search has found: each is played again from its tape with the goals looking on.
##   godot --headless --fixed-fps 60 --path game -s res://tests/goals_bots.gd -- --out ABS.jsonl [--plan "mash;POP held;varied@0.6"] [--seeds 1] [--first 0] [--wall 130]
##        [--at start: only from this start of the level] [--tapes "DIR_OR_FILE,..."] [--lines "ABS1.json.gz,..."] [--shard i/n]
## A row a run: {key, src, bot, at, secs, total, fell, met: {goal: second of the run}, most}. What is in --out already is not played again; nothing new is begun after --wall seconds.
## goals_table.py makes the table of it.

const World := preload("res://tests/prove/lib/world.gd")
const Rig := preload("res://tests/prove/lib/rig.gd")
const Bots := preload("res://tests/prove/lib/bots.gd")
const Places := preload("res://tests/prove/lib/places.gd")
const LineFile := preload("res://tests/prove/lib/linefile.gd")


## The game's score, with the goals told of everything in the order the game tells them (as in goals_try.gd).
class Watched extends LineScore:
	var goals: Goals
	var told := 0

	func on_event(e: Dictionary) -> void:
		goals.on_event(e)
		super.on_event(e)
		tell()

	func tick(dt: float) -> void:
		goals.tick(sim, dt)
		super.tick(dt)
		tell()

	func tell() -> void:
		if told > feed.size():
			told = 0
		while told < feed.size():
			told += 1
			goals.on_score(feed[told - 1])
		if told == feed.size():
			feed.clear()
			told = 0


var opt := {"out": "", "plan": "", "seeds": "1", "first": "0", "wall": "130", "tapes": "", "lines": "", "shard": "0/1", "at": ""}
var w
var rig
var atlas := Atlas.new()
var goals := Goals.new()
var met := {}
var done := {}
var t0 := 0
var count := 0
var made := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i + 1 < a.size():
		opt[a[i].trim_prefix("--")] = a[i + 1]
		i += 2
	_run.call_deferred()


func _score() -> LineScore:
	var sc := Watched.new()
	sc.goals = goals
	sc.setup(rig.sim, w.meta)
	goals.setup(sc, atlas)
	goals.got = {}
	return sc


func _run() -> void:
	await process_frame
	t0 = Time.get_ticks_msec()
	w = World.new()
	w.load_dir(root, "res://level/")
	await physics_frame
	await physics_frame
	w.ready()
	atlas.setup(w.meta, w.edges)
	rig = Rig.new()
	rig.make_score = _score
	rig.sim = SkaterSim.new()
	rig.setup(w, rig.sim)
	goals.done.connect(func(g: Dictionary) -> void:
		if not met.has(g.id):
			met[g.id] = snappedf(rig.sim.ticks / 120.0, 0.01))
	if FileAccess.file_exists(opt.out):
		for l in FileAccess.get_file_as_string(opt.out).split("\n", false):
			var d: Variant = JSON.parse_string(l)
			if d is Dictionary:
				done[d.key] = true
	for p: String in String(opt.tapes).split(",", false):
		_tapes(p)
	for p: String in String(opt.lines).split(",", false):
		_lines(p)
	if opt.plan != "":
		_bots()
	print("made: %d (%d ms)%s" % [made, Time.get_ticks_msec() - t0, "" if _time() else "; time is over, there is more to do"])
	quit()


func _time() -> bool:
	return Time.get_ticks_msec() - t0 < int(opt.wall) * 1000


func _mine(key: String) -> bool:
	count += 1
	var q: PackedStringArray = String(opt.shard).split("/")
	return count % int(q[1]) == int(q[0]) and not done.has(key) and _time()


## Plays a tape with the goals looking on and writes the row.
func _look(row: Dictionary, at: Dictionary, secs: float, tape: PackedByteArray) -> void:
	met = {}
	rig.replay(at, secs, tape)
	rig.inp.clear()
	rig.inp.y = -1.0
	for k in 120 * 6:
		if rig.score.over or not rig.score.open:
			break
		rig.step()
	# what is asked of a whole run is looked at when it is over: he stands until then
	if secs < 121.0 and (rig.score.total >= 3000 or row.src == "bot"):
		for k in 120 * 125:
			if rig.score.over:
				break
			rig.step()
	row["secs"] = snappedf(tape.size() / 360.0, 0.01)
	row["total"] = rig.score.total
	row["fell"] = rig.bails
	row["met"] = met
	# (how near some of them come, for whoever has to choose their number)
	var most := {"switch": 0, "places": 0, "value": 0}
	for l: Dictionary in rig.score.lines:
		var on := {}
		for i: Dictionary in l.items:
			if int(i.spot) != 0 and String(i.name).begins_with("Switch"):
				on[int(i.spot)] = true
		most.switch = maxi(most.switch, on.size())
		most.places = maxi(most.places, (l.spots as Array).size())
		most.value = maxi(most.value, int(l.value))
	row["most"] = most
	var f := FileAccess.open(opt.out, FileAccess.READ_WRITE) if FileAccess.file_exists(opt.out) else FileAccess.open(opt.out, FileAccess.WRITE)
	f.seek_end()
	f.store_line(JSON.stringify(row))
	f.close()
	made += 1


func _tapes(p: String) -> void:
	if DirAccess.dir_exists_absolute(p):
		for d in DirAccess.get_directories_at(p):
			_tapes(p.path_join(d))
		for f in DirAccess.get_files_at(p):
			if f.ends_with(".json"):
				_tapes(p.path_join(f))
		return
	if not p.ends_with(".json"):
		return
	var key := "tape|" + p
	if done.has(key):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	if not (d is Dictionary) or not d.has("tape") or not d.has("at") or not _mine(key):
		return
	var t := Marshalls.base64_to_raw(String(d.tape))
	_look({"key": key, "src": "tape", "bot": p.get_base_dir().get_file() + "/" + p.get_file(), "at": ""}, d.at, float(d.get("seconds", 120.0)), t)


func _lines(p: String) -> void:
	var file := LineFile.read(p)
	for l: Dictionary in file.get("lines", []):
		var key := "line|%s|%s" % [p.get_file(), ">".join(LineFile.ints(l.seq).map(func(x): return str(x)))]
		if not _mine(key):
			continue
		var chain: Array = []
		var id := int(l.node)
		while id >= 0:
			var nd: Array = file.nodes[str(id)]
			chain.push_front(Marshalls.base64_to_raw(nd[1]))
			id = int(nd[0])
		var t := PackedByteArray()
		for s: PackedByteArray in chain:
			t.append_array(s)
		_look({"key": key, "src": "line", "bot": "planned line", "at": String(l.start.get("name", "")), "value": l.value, "places": l.seq.size()}, l.start, 120.0, t)


func _bots() -> void:
	var pl := Places.new()
	pl.setup(w)
	var b := Bots.new()
	b.setup(w, Callable(), pl)
	for s in int(opt.seeds):
		for who: String in String(opt.plan).split(";", false):
			var name := who.get_slice("@", 0)
			var vs: Array = b.variants(name)
			for i in vs.size():
				var key := "bot|%s|%d|%d" % [who, i, int(opt.first) + s]
				if opt.at != "" and String(w.meta.spawns[int(vs[i].get("spawn", 0))].id) != opt.at or not _mine(key):
					continue
				var v: Dictionary = (vs[i] as Dictionary).duplicate()
				if who.contains("@"):
					v["skill"] = float(who.get_slice("@", 1))
				b.play(name, v, 1000 * (int(opt.first) + s) + i + 1, 120.0)
				var at: Dictionary = b.pl.rig.start
				var row := {"key": key, "src": "bot", "bot": who, "at": String(at.get("id", at.get("name", v.get("at", "")))), "own": b.pl.rig.score.total, "aims": v.get("things", name.contains("at things") or name.begins_with("poor") or not (name in Bots.MASHERS or name in Bots.HOLDERS or name in Bots.TAPPERS or name in Bots.OTHERS))}
				_look(row, at, 120.0, b.pl.rig.tape)
