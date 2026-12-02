extends SceneTree
## Can every goal be met? Plays taped runs and lines again with the goals looking on, and for what none of them does goes for
## it itself, with the moves of the proving programs. The simulation, the score and the place are the game's.
##   godot --headless --path game -s res://tests/goals_try.gd -- --out ABS.jsonl [--tapes "ABS1.json,ABS2.json"] [--set ABS.json.gz]
##        [--tries 80] [--secs 900] [--only id,id] [--shard i/n] [--seed 0] [--plans "ABS1.json.gz,ABS2.json.gz" [--keys "62>64>63,..."]]
##        [--side 1: off a grind to the side of it] [--order 1: what is asked for all of, one thing after the other as it is said, each tried until it comes off] [--chain 1: gaps, too, by one move after another] [--tries_of_a_plan 8]
##        (--plans: files as jitter_set writes them, or as the search does, work/prove/*/lines_*.json.gz)
## One line of --out a goal that was met, the first time by each kind of way: {"goal", "by", "on" (md5s), "at", "secs", "value", "tape"}.
##   ... -- --again "ABS1.jsonl,ABS2.jsonl.gz" --out ABS.json     do the tapes of earlier --outs still meet their goals, on the
##        simulation as it is now? Nothing is gone for; --out says of every goal by which tape.
##   ... -- --count 1 --tries 30 --counts ABS.json     every goal one move can do is gone for so many times whatever comes of it: how many of them met it
##   ... -- --shake 20 --from "ABS1.jsonl,..." --shaken ABS.json [--only ..] [--shard i/n]     the tapes that meet a goal, played by hands that are up to 0.1 s early or
##        late with every press (lib/jitter.gd; "sight": the steering corrected and the presses made at the place, "plain": by the clock): how many still meet it

const World := preload("res://tests/prove/lib/world.gd")
const Rig := preload("res://tests/prove/lib/rig.gd")
const Skills := preload("res://tests/prove/lib/skills.gd")
const Places := preload("res://tests/prove/lib/places.gd")
const LineFile := preload("res://tests/prove/lib/linefile.gd")
const Again := preload("res://tests/prove/lib/again.gd")
const BowlTry := preload("res://tests/bowl_try.gd")
const Jitter := preload("res://tests/prove/lib/jitter.gd")

## The game's score, with the goals told of everything in the order the game tells them.
class Watched extends LineScore:
	var goals: Goals
	var told := 0
	var hush := false            # moves are being tried and taken back: the goals are told nothing

	func on_event(e: Dictionary) -> void:
		if hush:
			super.on_event(e)
			return
		goals.on_event(e)
		if OS.get_cmdline_user_args().has("--show") and not e.e in ["load", "push", "foot"]:
			print("      %.2f %s" % [now, e])
		super.on_event(e)
		tell()

	func tick(dt: float) -> void:
		if hush:
			super.tick(dt)
			feed.clear()
			return
		goals.tick(sim, dt)
		super.tick(dt)
		tell()

	func tell() -> void:
		if told > feed.size():
			told = 0
		while told < feed.size():
			told += 1
			goals.on_score(feed[told - 1])
		# (the rig empties it at the end of every tick)
		if told == feed.size():
			feed.clear()
			told = 0

var opt := {"out": "", "tapes": "", "set": "", "tries": "80", "secs": "900", "only": "", "shard": "0/1", "seed": "0", "plans": "", "keys": "", "chain": "0", "again": "", "count": "0", "counts": "", "order": "0", "side": "0", "shake": "0", "from": "", "shaken": "", "tries_of_a_plan": "8"}
var w
var rig
var atlas := Atlas.new()
var goals := Goals.new()
var met := {}                    # goal -> times
var most := {}                   # goal -> how near it came (metres on the thing, for manuals)
var by := ""
var hush := false
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i + 1 < args.size():
		opt[args[i].trim_prefix("--")] = args[i + 1]
		i += 2
	_run.call_deferred()


func _score() -> LineScore:
	var sc := Watched.new()
	sc.goals = goals
	sc.hush = hush
	sc.setup(rig.sim, w.meta)
	goals.setup(sc, atlas)
	goals.got = {}
	return sc


func _run() -> void:
	await process_frame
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
	goals.done.connect(_on_done)
	var bad := Goals.problems(atlas)
	if not bad.is_empty():
		print("not there: ", bad)
	if opt.again != "":
		_again()
		quit()
		return
	if int(opt.shake) > 0:
		_shake()
		quit()
		return
	for p: String in String(opt.tapes).split(",", false):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
		if not (d is Dictionary) or not d.has("tape"):
			continue
		by = "tape " + p.get_base_dir().get_base_dir().get_file() + "/" + p.get_file()
		_play(d.at, float(d.seconds), Marshalls.base64_to_raw(d.tape))
	if opt.set != "":
		var d := LineFile.read(opt.set)
		var n := 0
		var same := 0
		for l: Dictionary in d.get("lines", []):
			n += 1
			by = "line " + String(l.key)
			var t := Marshalls.base64_to_raw(l.tape).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
			var r: Dictionary = _play(l.start, 120.0, t)
			same += int(int(r.value) == int(l.value))
		print("%d lines of the set, %d to the point as when they were found" % [n, same])
	if opt.plans != "":
		_plans()
	print("met by tapes: %d of %d: %s" % [met.size(), Goals.LIST.size(), met])
	if int(opt.tries) > 0:
		_tries()
	print("met: %d of %d" % [met.size(), Goals.LIST.size()])
	print("not met: ", Goals.LIST.filter(func(g): return not met.has(g.id)).map(func(g): return g.id))
	quit()


func _on_done(g: Dictionary) -> void:
	var first := not met.has(g.id)
	met[g.id] = int(met.get(g.id, 0)) + 1
	if not first and int(met[g.id]) > 3:
		return
	if opt.out == "" or opt.again != "":
		return
	var f := FileAccess.open(opt.out, FileAccess.READ_WRITE) if FileAccess.file_exists(opt.out) else FileAccess.open(opt.out, FileAccess.WRITE)
	f.seek_end()
	f.store_line(JSON.stringify({"goal": g.id, "by": by, "on": _on(), "at": rig.start, "secs": snappedf(rig.sim.ticks / 120.0, 0.01), "value": rig.score.lines[-1].value if not rig.score.lines.is_empty() else 0, "tape": Marshalls.raw_to_base64(rig.tape.compress(FileAccess.COMPRESSION_GZIP))}))
	f.close()


## Which simulation, score, goals and level it is done on.
func _on() -> Dictionary:
	var sums := {}
	for p: String in ["sim/skater_sim.gd", "score/line_score.gd", "game/goals.gd"]:
		sums[p] = FileAccess.get_md5("res://src/" + p)
	sums["level/meta.json"] = FileAccess.get_md5("res://level/meta.json")
	return sums


## A taped run, and then long enough for the line to be banked.
func _play(at: Dictionary, secs: float, tape: PackedByteArray, brake := false) -> Dictionary:
	var r: Dictionary = rig.replay(at, secs, tape)
	rig.inp.clear()
	if brake:
		rig.inp.y = -1.0
	for k in 120 * 4:
		if rig.score.over or not rig.score.open:
			break
		rig.step()
	return r


## What is asked of a whole run is looked at when it is over: he stands until then.
func _stand() -> void:
	for i in 120 * 125:
		if rig.score.over:
			return
		rig.step()


# ---- what has been met once ------------------------------------------------------------------------

## The tapes of earlier --outs by goal.
func _taped(files: String) -> Dictionary:
	var of := {}
	for p: String in files.split(",", false):
		var raw := FileAccess.get_file_as_bytes(p)
		if p.ends_with(".gz"):
			raw = raw.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
		for l: String in raw.get_string_from_utf8().split("\n", false):
			var d: Variant = JSON.parse_string(l)
			if d is Dictionary and d.has("tape"):
				if not of.has(d.goal):
					of[d.goal] = []
				of[d.goal].append(d)
	return of


## The tapes of every goal, the shortest first, until one of them meets it.
func _again() -> void:
	var of := _taped(opt.again)
	var rows := {}
	var t0 := Time.get_ticks_msec()
	for g: Dictionary in Goals.LIST:
		var list: Array = of.get(g.id, [])
		list.sort_custom(func(a, b): return float(a.secs) < float(b.secs))
		var row := {"tapes": list.size(), "played": 0, "by": "", "secs": 0.0}
		for d: Dictionary in list:
			if Time.get_ticks_msec() - t0 > int(opt.secs) * 1000:
				break
			row.played += 1
			met = {}
			var t := Marshalls.base64_to_raw(d.tape).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
			var run: bool = g.need.k in ["clean", "total"]
			_play(d.at, 120.0 if run or float(d.secs) < 119.0 else 1.0e9, t)
			if run:
				_stand()
			if met.has(g.id):
				row.by = d.by
				row.secs = d.secs
				break
		rows[g.id] = row
		print("%-16s %s" % [g.id, row.by if row.by != "" else "not met by any of %d tapes (%d played)" % [row.tapes, row.played]])
	var not_: Array = rows.keys().filter(func(k): return rows[k].by == "")
	print("%d of %d goals are met by a tape of theirs on the simulation as it is; not: %s" % [rows.size() - not_.size(), rows.size(), not_])
	if opt.out != "":
		var f := FileAccess.open(opt.out, FileAccess.WRITE)
		f.store_string(JSON.stringify({"of": _on(), "met": rows.size() - not_.size(), "goals": rows, "not_met": not_}, "\t"))
		f.close()


# ---- lines of an earlier simulation ---------------------------------------------------------------

## They are skated again on this one, with the presses they were found with or with the moves they were planned of.
func _plans() -> void:
	var ag := Again.new()
	ag.setup(w)
	var keys := String(opt.keys).split(",", false)
	var t0 := Time.get_ticks_msec()
	for p: String in String(opt.plans).split(",", false):
		var file := LineFile.read(p)
		for l: Dictionary in file.get("lines", []):
			if not l.has("key"):
				l.key = ">".join(LineFile.ints(l.seq).map(func(x): return str(x)))
			if not keys.is_empty() and not keys.has(String(l.key)) or Time.get_ticks_msec() - t0 > int(opt.secs) * 1000:
				continue
			var a: Dictionary
			var begin: Dictionary = l.start
			if l.has("tape"):
				var t := Marshalls.base64_to_raw(l.tape).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
				var plan: Array = bytes_to_var(Marshalls.base64_to_raw(l.plan).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP))
				a = ag.again(l.start, t, l.way, plan, l.seq, String(l.key).hash() + int(opt.seed))
			else:
				a = _by_moves(ag, file, l)
				begin = a.start
			if a.how == "":
				print("  line %s: not skated again (%s)" % [l.key, String(a.why).left(160)])
				continue
			by = "line %s, %s" % [l.key, a.how]
			var before := met.keys()
			_play(begin, 120.0, a.tape, true)
			# (what is asked of a whole run is looked at when it is over: he stands until then)
			if rig.score.total >= 30000:
				_stand()
			print("  %s: %d points (%d then); met: %s" % [by, rig.score.total, int(l.value), met.keys().filter(func(x): return not before.has(x))])


## A line as the search keeps it: all that led to it, from where he began; or its own moves, from the one that opens it, begun where
## that one is gone for.
func _by_moves(ag: Again, file: Dictionary, l: Dictionary) -> Dictionary:
	var chain: Array = []
	var id := int(l.node)
	while id >= 0:
		chain.push_front(file.nodes[str(id)])
		id = int(file.nodes[str(id)][0])
	var ticks := 0
	var plan: Array = []
	var whole: Array = []
	for nd: Array in chain:
		var n: int = Marshalls.base64_to_raw(nd[1]).size() / 3
		if ticks < int(l.line_tick) and ticks + n >= int(l.line_tick):
			plan = []
		ticks += n
		if nd.size() > 2 and nd[2] != "":
			var of: Array = bytes_to_var(Marshalls.base64_to_raw(nd[2]))
			plan.append_array(of)
			whole.append_array(of)
	while not plan.is_empty() and plan[0].do != "move":
		plan.pop_front()
	if plan.is_empty():
		return {"how": "", "why": "no moves were kept", "start": l.start, "tape": PackedByteArray()}
	var e: Dictionary = plan[0].e
	var start := {"pos": [e.gate.x, e.gate.y + 0.02, e.gate.z], "dir": [e.d.x, 0.0, e.d.z], "speed": float(plan[0].prm.v)}
	var why: Array = []
	for c: Array in [[l.start, whole], [start, plan]]:
		for k in int(opt.tries_of_a_plan):
			var r: Dictionary = ag.by_plan(c[0], c[1], LineFile.ints(l.seq), String(l.key).hash() + int(opt.seed) + k, 24)
			if r.ok and ag._makes(c[0], r.tape, LineFile.ints(l.seq)):
				return {"how": "by plan", "why": "", "start": c[0], "tape": r.tape}
			if k == 0:
				why.append(r.why if not r.ok else "not all of it when played again")
	return {"how": "", "why": "; ".join(why), "start": start, "tape": PackedByteArray()}


# ---- going for it --------------------------------------------------------------------------------

func _tries() -> void:
	var t0 := Time.get_ticks_msec()
	var pl := Places.new()
	pl.setup(w)
	var sk := Skills.new()
	sk.setup(rig, pl)
	var q: PackedStringArray = String(opt.shard).split("/")
	var k := -1
	for g: Dictionary in Goals.LIST:
		k += 1
		if met.has(g.id) or k % int(q[1]) != int(q[0]) or (opt.only != "" and not String(opt.only).split(",").has(g.id)):
			continue
		var ways := _ways(g, pl)
		if g.need.k in ["grinds", "clean", "all", "some", "places", "differ", "zones", "value", "total", "switch"] or g.need.k == "gap" and opt.chain == "1":
			if opt.count != "1" and opt.order == "1" and g.need.k == "all":
				_flights(g, sk, t0)
				if not met.has(g.id):
					_in_order(g, pl, sk, t0)
			elif opt.count != "1":
				_chain(g, pl, sk, t0)
			continue
		if ways.is_empty():
			print("%s: no way to it by one move" % g.id)
			continue
		rng.seed = hash(g.id) + int(opt.seed)
		if g.need.k == "air" and g.need.has("on"):
			_from_starts(g)
		var n := 0
		var fell := 0
		if opt.count == "1":
			if g.need.k == "air" and g.need.has("m"):
				ways = _rims(g)
			_counted(g, ways, sk, t0)
			continue
		while n < int(opt.tries) and not met.has(g.id) and Time.get_ticks_msec() - t0 < int(opt.secs) * 1000:
			var e: Dictionary = ways[rng.randi() % ways.size()]
			n += 1
			by = "try %d: %s %s" % [n, e.how, pl.name_of(int(e.group))]
			_one(g, e, sk)
			fell += rig.bails
		print("%s: %s in %d tries (%d falls, %d ways)%s" % [g.id, "met" if met.has(g.id) else "not met", n, fell, ways.size(), "  most: %.2f" % most[g.id] if most.has(g.id) else ""])


## From one of the level's starts, forward and nothing else, until he flies out of the thing; then again with a jump at the lip, and what
## is asked for done in the air. (The moves begin near a thing, and not with the speed a line brings.)
func _from_starts(g: Dictionary) -> void:
	var ids: Array = Goals._of_kind(g.need, atlas)
	for s: Dictionary in w.meta.spawns:
		var at := {"pos": s.pos, "dir": s.dir, "speed": s.speed}
		var lip := -1
		hush = true
		rig.begin(at, 120.0)
		for i in 120 * 20:
			rig.inp.clear()
			rig.inp.y = 1.0
			rig.step()
			for e: Dictionary in rig.events:
				if e.e == "air" and e.get("vert", false) and ids.has(int(e.get("group", 0))):
					lip = i
			if lip >= 0 or rig.bails > 0:
				break
		hush = false
		for k in 12 if lip >= 0 else 0:
			var up := lip - rng.randi() % 20
			var down := up - 40 - rng.randi() % 50
			var dir: Array = (Skills.GRABS if g.need.get("grab", false) else Skills.FLICKS)[rng.randi() % 8]
			var off := -1
			by = "try %d: from %s, forward, a jump at the lip" % [k + 1, s.id]
			rig.begin(at, 120.0)
			for i in lip + 120 * 8:
				rig.inp.clear()
				rig.inp.pop = i >= down and i < up
				if off < 0:
					rig.inp.y = 1.0
				elif g.need.get("grab", false) and i > off + 24 and i < off + 100:
					rig.inp.grab = true
					rig.inp.x = dir[0]
					rig.inp.y = dir[1]
				elif g.need.get("flip", false) and i > off + 12 and i < off + 36:
					rig.inp.flip = true
					rig.inp.x = dir[0]
					rig.inp.y = dir[1]
				rig.step()
				if off < 0 and rig.sim.state == SkaterSim.S.AIR and i > down:
					off = i
				if rig.bails > 0 or rig.score.over or off >= 0 and i > off + 60 and not rig.score.open and rig.sim.state == SkaterSim.S.RIDE:
					break
			if met.has(g.id):
				return


## So many goes at it, whatever comes of them; what is known already is not gone for again.
func _counted(g: Dictionary, ways: Array, sk, t0: int) -> void:
	var all: Dictionary = {}
	if FileAccess.file_exists(opt.counts):
		all = JSON.parse_string(FileAccess.get_file_as_string(opt.counts))
	if all.has(g.id) or Time.get_ticks_msec() - t0 > int(opt.secs) * 1000:
		return
	# (a chain that met nothing leaves them deaf: the counts of Nov 28 16:40 for what came after court_line are no counts)
	hush = false
	var n := 0
	var did := 0
	var fell := 0
	while n < int(opt.tries) and Time.get_ticks_msec() - t0 < int(opt.secs) * 1000:
		var e: Dictionary = ways[rng.randi() % ways.size()]
		n += 1
		met.erase(g.id)
		by = "go %d: %s" % [n, e.how]
		_one(g, e, sk)
		did += int(met.has(g.id))
		fell += rig.bails
	if n < int(opt.tries):
		return
	all[g.id] = {"goes": n, "met": did, "falls": fell, "ways": ways.size(), "on": _on()["sim/skater_sim.gd"]}
	var f := FileAccess.open(opt.counts, FileAccess.WRITE)
	f.store_string(JSON.stringify(all, "\t"))
	f.close()
	print("%s: met in %d of %d goes (%d falls)" % [g.id, did, n, fell])


## The shortest tapes of every goal, by hands that are not quite on time, with the goals looking on.
func _shake() -> void:
	var of := _taped(opt.from)
	var j := Jitter.new()
	j.setup(w, SkaterSim.new())
	j.rig.make_score = func() -> LineScore:
		var sc := Watched.new()
		sc.goals = goals
		sc.setup(j.rig.sim, w.meta)
		goals.setup(sc, atlas)
		goals.got = {}
		return sc
	var rows := {}
	if FileAccess.file_exists(opt.shaken):
		rows = JSON.parse_string(FileAccess.get_file_as_string(opt.shaken))
	var t0 := Time.get_ticks_msec()
	var q: PackedStringArray = String(opt.shard).split("/")
	var i := -1
	for g: Dictionary in Goals.LIST:
		i += 1
		if i % int(q[1]) != int(q[0]) or rows.has(g.id) or not of.has(g.id) or g.need.k in ["clean", "total"] or (opt.only != "" and not String(opt.only).split(",").has(g.id)):
			continue
		var list: Array = of[g.id]
		list.sort_custom(func(a, b): return float(a.secs) < float(b.secs))
		var best := {"n": 0, "sight": 0, "plain": 0, "secs": 0.0, "by": "", "tapes": 0}
		for d: Dictionary in list:
			# (2 until 038ca1f7; of two the one that comes off more often was told, so one, the shortest, is not the easier)
			if Time.get_ticks_msec() - t0 > int(opt.secs) * 1000 or best.tapes >= 1:
				break
			var t := Marshalls.base64_to_raw(d.tape).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
			met = {}
			j._record(d.at, t)
			_close(j.rig)
			if not met.has(g.id):
				continue
			best.tapes += 1
			var got := {"plain": 0, "sight": 0}
			rng.seed = hash(g.id)
			for k in int(opt.shake):
				var u := Jitter.move_presses(t, rng, Jitter.MOST, 0)
				for m: String in got:
					met = {}
					j._play(d.at, u, Jitter.MODES.find(m))
					if j.rig.bails == 0:
						_close(j.rig)
					got[m] += int(met.has(g.id))
			if int(best.n) == 0 or maxi(got.sight, got.plain) > maxi(best.sight, best.plain):
				best.merge({"n": int(opt.shake), "sight": got.sight, "plain": got.plain, "secs": d.secs, "by": d.by}, true)
		if int(best.n) == 0:
			print("%s: none of the %d tapes meets it here" % [g.id, list.size()])
			continue
		rows[g.id] = best
		print("%-16s %s" % [g.id, best])
		var f := FileAccess.open(opt.shaken, FileAccess.WRITE)
		f.store_string(JSON.stringify(rows, "\t"))
		f.close()


## He brakes until what he has is banked.
func _close(r) -> void:
	r.inp.clear()
	r.inp.y = -1.0
	for k in 120 * 6:
		if r.score.over or not r.score.open or r.bails > 0:
			break
		r.step()


## What one move cannot do: moves drawn at random one after the other, each from where the last one ended; one that fails is taken
## back and another drawn. What comes of it is played again from its tape with the goals looking on.
func _chain(g: Dictionary, pl, sk, t0: int) -> void:
	var n: Dictionary = g.need
	rng.seed = hash(g.id) + int(opt.seed)
	var want := _wanted(n)
	# (no jumps over things and no walls: they seldom lead on)
	var ways: Array = pl.entries.filter(func(e): return e.how in ["grind", "slappy", "pad", "gap", "lip", "up"])
	var first: Array = ways.filter(func(e): return want.is_empty() or want.has(int(e.group)))
	if n.k == "all" or n.k == "zones" and n.has("all"):
		# in the order it is said in
		var lead := _wanted({"k": "all", "on": [n.on[0]]} if n.k == "all" else {"k": "zones", "all": [n.all[0]]})
		var of := first.filter(func(e): return lead.has(int(e.group)))
		first = of if not of.is_empty() else first
	if n.k == "grinds":
		ways = first
	if n.k == "gap":
		# from anywhere round about it
		var mid := Vector3.ZERO
		for q: Dictionary in first:
			mid += q.at / first.size()
		ways = ways.filter(func(q): return q.at.distance_to(mid) < 24.0)
		first = ways
	if first.is_empty():
		print("%s: no way to it" % g.id)
		return
	var a_line: bool = not n.k in ["clean", "total"]
	var most_of := 0.0
	var tries := 0
	while tries < int(opt.tries) and not met.has(g.id) and Time.get_ticks_msec() - t0 < int(opt.secs) * 1000:
		tries += 1
		var e: Dictionary = first[rng.randi() % first.size()]
		var prm: Dictionary = Skills.draw(e, rng)
		hush = true
		var at := {"pos": [e.gate.x, e.gate.y + 0.02, e.gate.z], "dir": [e.d.x, 0.0, e.d.z], "speed": float(prm.get("v", 7.0))}
		if n.k == "switch":
			at["vars"] = {"switched": true}
		rig.begin(at, 120.0)
		var s: Dictionary = rig.save()
		var bad := 0
		var idle := 0
		while bad < 24 and idle < 6 and not rig.score.over and _come(n) < _enough(n):
			rig.restore(s)
			var had := _come(n)
			var n_had: int = rig.score.spots.size() if rig.score.open else 0
			var began: bool = rig.score.open
			# of what lies before him, rather what is wanted and has not been done; if nothing does, something wanted anywhere
			var near: Array = ways.filter(func(q): return _ahead(q))
			var left: Array = near.filter(func(q): return want.has(int(q.group)) and not rig.score.spots.has(_spot(int(q.group))))
			if not left.is_empty() and rng.randf() < 0.75:
				near = left
			elif near.is_empty():
				near = first
			elif n.k == "zones" and n.has("all") and rig.score.open:
				# towards the district that is not in it yet
				var to: Array = []
				for z: String in n.all:
					if not rig.score.spots.keys().any(func(i): return atlas.zone_of(int(i)) == z):
						to.append_array((atlas.zone(z).groups as Array).map(func(i): return atlas.groups[i].at))
				if not to.is_empty():
					var far := {}
					for q: Dictionary in near:
						var d := 1.0e9
						for p: Vector3 in to:
							d = minf(d, q.at.distance_to(p))
						far[q.id] = d
					near.sort_custom(func(a, b): return far[a.id] < far[b.id])
					near = near.slice(0, maxi(6, near.size() / 4))
			e = near[rng.randi() % near.size()]
			prm = Skills.draw(e, rng)
			var fell := false
			# (gone to first, or made for straight away: then he keeps the line open on the way)
			if e.gate.distance_to(rig.sim.pos) > 1.5 and rng.randf() < 0.5:
				fell = sk.go_to(e.gate, 6.4, 5.0, 1.2).fell
			if not fell:
				fell = sk.run(e, prm).fell
			# (a line that was there must still be there, and have more in it than before)
			var more: bool = _come(n) > had
			var other: bool = not more and a_line and n.k in ["all", "some", "zones", "gap"] and rig.score.open and rig.score.spots.size() > n_had
			if fell or rig.bails > 0 or (a_line and not rig.score.open) or (not more and not other) or (a_line and began and had > _come(n)):
				bad += 1
				continue
			bad = 0
			idle = 0 if more else idle + 1
			s = rig.save()
			most_of = maxf(most_of, _come(n))
		rig.restore(s)
		if _come(n) < _enough(n):
			continue
		# he brakes, and stands until the line is banked or the time is up
		rig.inp.clear()
		rig.inp.y = -1.0
		for i in 120 * (10 if a_line else 125):
			if rig.score.over or (a_line and not rig.score.open) or rig.bails > 0:
				break
			rig.step()
		by = "try %d: one move after another" % tries
		var tape: PackedByteArray = rig.tape.duplicate()
		var total: int = rig.score.total
		hush = false
		_play(rig.start, 120.0, tape)
		# (what is asked of a whole run is looked at when it is over: he stands until then)
		if rig.score.total >= 30000:
			_stand()
		print("  %s: %d points, %d when played again, %d falls" % [by, total, rig.score.total, rig.bails])
	print("%s: %s by one move after another in %d tries; most: %s of %s" % [g.id, "met" if met.has(g.id) else "not met", tries, most_of, _enough(n)])


## Flights one after the other, straight down the way they lie: PUSH held, POP held for a moment before every lip and let go of near it, as somebody does who goes down them.
func _flights(g: Dictionary, sk, t0: int) -> void:
	var lips: Array = []
	for nm: String in g.need.on:
		var of: Array = w.meta.gaps.filter(func(x): return x.name == nm and x.has("from_box"))
		if of.is_empty():
			return
		lips.append(Vector3((of[0].from_box[0][0] + of[0].from_box[1][0]) / 2.0, of[0].from_box[0][1] + 0.2, of[0].from_box[1][2]))
	rng.seed = hash(g.id) + int(opt.seed)
	var tries := 0
	var fell := 0
	var most_of := 0
	var did := 0
	var air := 0
	hush = false
	while tries < int(opt.tries) and Time.get_ticks_msec() - t0 < int(opt.secs) * 500:
		tries += 1
		var a: Vector3 = lips[0] + Vector3(rng.randf_range(-0.8, 0.8), 0.02, -rng.randf_range(6.0, 9.0))
		var load := rng.randf_range(0.14, 0.40)
		var early := rng.randf_range(0.02, 0.10)
		var v := rng.randf_range(4.6, 6.6)
		met.erase(g.id)
		rig.begin({"pos": [a.x, a.y, a.z], "dir": [0.0, 0.0, 1.0], "speed": v}, 120.0)
		for i in 120 * 25:
			rig.inp.clear()
			var left := 99.0
			var at := a
			for q: Vector3 in lips:
				if q.z - rig.sim.pos.z > -0.3 and q.z - rig.sim.pos.z < left:
					left = q.z - rig.sim.pos.z
					at = q
			if rig.sim.state == SkaterSim.S.RIDE:
				rig.inp.x = sk.point_x(Vector3(a.x, at.y, rig.sim.pos.z + 5.0))
				var eta: float = left / maxf(rig.sim.vel.length(), 1.0)
				rig.inp.pop = eta < load + early and eta > early
				rig.inp.push = not rig.inp.pop and rig.sim.vel.length() < v + 0.6
			# (a plain hop down a small drop is no obstacle in a line: a flick over each)
			air = air + 1 if rig.sim.state == SkaterSim.S.AIR else 0
			if air >= 12 and air < 28:
				var dir: Array = Skills.FLICKS[(lips.find(at) + tries) % Skills.FLICKS.size()]
				rig.inp.flip = true
				rig.inp.x = dir[0]
				rig.inp.y = dir[1]
			rig.step()
			if rig.bails > 0 or rig.score.over or (rig.sim.pos.z > lips[-1].z + 9.0 and rig.sim.state == SkaterSim.S.RIDE):
				break
		most_of = maxi(most_of, _come(g.need))
		fell += rig.bails
		rig.inp.clear()
		rig.inp.y = -1.0
		for i in 120 * 10:
			if rig.score.over or not rig.score.open or rig.bails > 0:
				break
			rig.step()
		by = "try %d: straight down the flights" % tries
		did += int(met.has(g.id))
		if OS.get_cmdline_user_args().has("--show"):
			print("    lines: %s" % str(rig.score.lines.map(func(l): return [l.value, l.spots, (l.items as Array).map(func(x): return x.name)])))
	if opt.counts != "":
		var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(opt.counts)) if FileAccess.file_exists(opt.counts) else {}
		all[g.id] = {"goes": tries, "met": did, "falls": fell, "ways": 1, "on": _on()["sim/skater_sim.gd"]}
		var f := FileAccess.open(opt.counts, FileAccess.WRITE)
		f.store_string(JSON.stringify(all, "\t"))
		f.close()
	print("%s: straight down them met in %d of %d goes (%d falls); most %d of %d" % [g.id, did, tries, fell, most_of, lips.size()])


## All of them, in the order they are said in: each by a move drawn anew until one lands it with the line still open; then the next, from where that one ended.
func _in_order(g: Dictionary, pl, sk, t0: int) -> void:
	rng.seed = hash(g.id) + int(opt.seed)
	var by_name: Array = []
	for nm: String in g.need.on:
		var ids := _wanted({"k": "all", "on": [nm]})
		by_name.append(pl.entries.filter(func(e): return ids.has(int(e.group)) and e.how in ["gap", "grind", "lip", "up", "pad", "slappy"]))
	var tries := 0
	var most_of := 0
	while tries < int(opt.tries) and not met.has(g.id) and Time.get_ticks_msec() - t0 < int(opt.secs) * 1000:
		tries += 1
		hush = true
		var first: Dictionary = by_name[0][rng.randi() % by_name[0].size()]
		rig.begin({"pos": [first.gate.x, first.gate.y + 0.02, first.gate.z], "dir": [first.d.x, 0.0, first.d.z], "speed": [5.6, 6.2, 7.2][rng.randi() % 3]}, 120.0)
		var s: Dictionary = rig.save()
		var done := 0
		for k in by_name.size():
			var ok := false
			for t in 40:
				rig.restore(s)
				var e: Dictionary = first if k == 0 and t == 0 else by_name[k][rng.randi() % by_name[k].size()]
				if k > 0 and not _ahead(e):
					continue
				if k > 0 and e.gate.distance_to(rig.sim.pos) > 1.5 and rng.randf() < 0.5:
					if sk.go_to(e.gate, [5.6, 6.4, 7.2][rng.randi() % 3], 5.0, 1.2).fell:
						continue
				if sk.run(e, Skills.draw(e, rng)).fell or rig.bails > 0 or not rig.score.open:
					continue
				if (g.need.on as Array).slice(0, k + 1).all(func(nm): return _wanted({"k": "all", "on": [nm]}).any(func(i): return rig.score.spots.has(i))):
					ok = true
					s = rig.save()
					break
			if not ok:
				break
			done += 1
		most_of = maxi(most_of, done)
		if done < by_name.size():
			continue
		rig.restore(s)
		rig.inp.clear()
		rig.inp.y = -1.0
		for i in 120 * 10:
			if rig.score.over or not rig.score.open or rig.bails > 0:
				break
			rig.step()
		by = "try %d: in order" % tries
		var tape: PackedByteArray = rig.tape.duplicate()
		hush = false
		_play(rig.start, 120.0, tape)
		print("  %s: %d points, %d falls" % [by, rig.score.total, rig.bails])
	hush = false
	print("%s: %s in order in %d tries; most: %d of %d" % [g.id, "met" if met.has(g.id) else "not met", tries, most_of, by_name.size()])


## The number an entry's obstacle goes by in a line.
func _spot(g: int) -> int:
	if g >= 10000 and w.meta.gaps[g - 10000].get("group") != null and int(w.meta.gaps[g - 10000].group) != 0:
		return int(w.meta.gaps[g - 10000].group)
	return g


## The obstacles it is done on; none: any.
func _wanted(n: Dictionary) -> Array:
	var out: Array = []
	match n.k:
		"all":
			for nm: String in n.on:
				out.append_array(atlas.spots_named(nm))
				# (the way over a flight goes by the number of the gap)
				for i in w.meta.gaps.size():
					if w.meta.gaps[i].name == nm:
						out.append(10000 + i)
		"some":
			out = Goals._of_kind(n, atlas)
		"grinds":
			out = (atlas.zone(n.zone).groups as Array).duplicate()
		"gap":
			for i in w.meta.gaps.size():
				if w.meta.gaps[i].name == n.name:
					out.append(int(w.meta.gaps[i].group) if w.meta.gaps[i].get("group") != null and int(w.meta.gaps[i].group) != 0 else 10000 + i)
		"zones":
			for z: String in n.get("all", []):
				out.append_array(atlas.zone(z).groups)
	return out


## How much of it there is, in the line he is in (or the run, for what is asked of a run).
func _come(n: Dictionary) -> float:
	var sc: LineScore = rig.score
	if n.k in ["clean", "total"]:
		return sc.total + (sc.value() if sc.open else 0)
	if not sc.open:
		return 0.0
	match n.k:
		"all":
			return (n.on as Array).filter(func(nm): return atlas.spots_named(nm).any(func(i): return sc.spots.has(i))).size()
		"some", "gap":
			return _wanted(n).filter(func(i): return sc.spots.has(i)).size()
		"places":
			return sc.spots.size()
		"value":
			return sc.value()
		"switch":
			var on := {}
			for x: Dictionary in sc.items:
				if int(x.spot) != 0 and String(x.name).begins_with("Switch"):
					on[int(x.spot)] = true
			return on.size()
		"differ":
			var names := {}
			for x: Dictionary in sc.items:
				if names.has(x.name):
					return -1.0
				names[x.name] = true
			return names.size()
		"zones":
			var z := {}
			for i in sc.spots:
				var id := atlas.zone_of(int(i))
				if id != "" and (not n.has("all") or (n.all as Array).has(id)):
					z[id] = true
			return z.size()
		"grinds":
			var kinds := {}
			for x: Dictionary in sc.items:
				if atlas.zone_of(int(x.get("spot", 0))) == n.zone:
					for t: String in SkaterSim.GRINDS:
						if String(x.name).contains(String(SkaterSim.GRINDS[t].name)):
							kinds[t] = true
			return kinds.size()
	return 0.0


func _enough(n: Dictionary) -> float:
	return 1.0 if n.k == "gap" else float(n.n) if n.has("n") else float((n.get("on", n.get("all", [])) as Array).size())


## Which is before him, and not far.
func _ahead(q: Dictionary) -> bool:
	var to: Vector3 = q.gate - rig.sim.pos
	var v: Vector3 = rig.sim.vel
	to.y = 0.0
	v.y = 0.0
	# (down a flight or into a pit, but not up one)
	var up: float = q.gate.y - rig.sim.pos.y
	return up < 1.2 and up > -4.5 and to.length() < 26.0 and (to.length() < 1.5 or to.normalized().dot(v.normalized()) > 0.3) and Vector3(q.d.x, 0.0, q.d.z).normalized().dot(v.normalized()) > -0.2


## The ways of the places that could do it.
func _ways(g: Dictionary, pl) -> Array:
	var n: Dictionary = g.need
	var ids: Array = []
	for nm: String in n.get("on", []):
		ids.append_array(atlas.spots_named(nm))
	if n.has("kinds"):
		ids.append_array(Goals._of_kind(n, atlas))
	var how: Array = []
	match n.k:
		"whole", "grind", "into":
			how = ["grind", "slappy", "lip"]
		"manual":
			how = ["pad"]
		"wall":
			how = ["wall"]
		"air":
			how = ["lip", "up"]
		"gap":
			how = ["gap", "over", "up", "lip", "grind"]
			for i in w.meta.gaps.size():
				if w.meta.gaps[i].name == n.name:
					ids.append(10000 + i)
					for f: String in ["from_group", "group"]:
						if w.meta.gaps[i].get(f) != null and int(w.meta.gaps[i][f]) != 0:
							ids.append(int(w.meta.gaps[i][f]))
	var out: Array = []
	if n.k == "through":
		# (the pipes lie north and south; from either end)
		for i: int in ids:
			for side: float in [-1.0, 1.0]:
				out.append({"how": "through", "group": i, "side": side})
		return out
	for e: Dictionary in pl.entries:
		if ids.has(int(e.group)) and how.has(e.how):
			out.append(e)
	return out


## The decks round the bowls of a goal that asks for a height: where one can stand and roll in (goal_airs.gd).
func _rims(g: Dictionary) -> Array:
	var out: Array = []
	var zones: Array = g.need.get("on", []).map(func(nm): return atlas.zone_of(int(atlas.spots_named(nm)[0]))) + ([g.need.zone] if g.need.has("zone") else [])
	var wq: WorldQuery = rig.sim.wq
	for P in w.edges.polys:
		if P.kind != "coping" or P.length < 2.5 or not atlas.groups.has(P.group) or not zones.has(atlas.groups[P.group].zone):
			continue
		for k in maxi(1, mini(6, int(P.length / 2.0))):
			var s: float = P.length * (k + 0.5) / maxi(1, mini(6, int(P.length / 2.0)))
			var c: Vector3 = w.edges.at(P.id, s)[0]
			var o: Vector3 = P.out_at(s)
			if o.length() < 0.5 or not BowlTry._floor(wq, c, o).is_finite():
				continue
			if wq.ray(c - o * 1.4 + Vector3.UP * 0.5, c - o * 1.4 - Vector3.UP * 0.5) and wq.hit_n.y > 0.97 and absf(wq.hit_pos.y - c.y) < 0.12:
				out.append({"how": "rim", "group": P.group, "deck": wq.hit_pos, "o": o})
	return out


## Rolls in from there and goes up and down the walls: POP held in the bowl and let go of up to a tenth of a second before the moment that is best, a grab while he is up
## if it is asked for; after five airs he brakes, and it is banked.
func _airs(g: Dictionary, e: Dictionary) -> void:
	var deck: Vector3 = e.deck
	var way: Vector3 = (e.o as Vector3).rotated(Vector3.UP, deg_to_rad([-30.0, -15.0, 0.0, 15.0, 30.0][rng.randi() % 5]))
	rig.begin({"pos": [deck.x, deck.y, deck.z], "dir": [way.x, way.y, way.z], "speed": [4.5, 6.5][rng.randi() % 2]}, 120.0)
	var early := rng.randf_range(0.0, 0.1)
	var airs := 0
	for i in 120 * 16:
		rig.inp.clear()
		var sim: SkaterSim = rig.sim
		if sim.state == SkaterSim.S.RIDE:
			rig.inp.pop = sim.pos.y < deck.y - 0.15 and BowlTry._to_lip(sim) > 0.025 + early
		elif sim.state == SkaterSim.S.AIR and g.need.get("grab", false):
			rig.inp.grab = sim.air_t > 0.12 and sim.pos.y > deck.y - 2.0 and sim.vel.y > -2.5
		rig.step()
		for ev: Dictionary in rig.events:
			if ev.e == "land":
				airs += 1
				early = rng.randf_range(0.0, 0.1)
		if rig.bails > 0 or airs >= 5:
			break
	rig.inp.clear()
	rig.inp.y = -1.0
	for k in 120 * 10:
		if rig.score.over or not rig.score.open or rig.bails > 0:
			break
		rig.step()


## Straight through a pipe from 8 to 16 m before its middle: a flip on the way to it, and one when he is in it or has come out.
func _rides(e: Dictionary) -> void:
	var c: Vector3 = atlas.groups[int(e.group)].at
	var from := Vector3(c.x + rng.randf_range(-0.5, 0.5), c.y, c.z - float(e.side) * rng.randf_range(8.0, 16.0))
	var y: float = c.y
	for h: float in [1.0, 0.0, -1.0, -2.0]:
		var q: Dictionary = w.ray(Vector3(from.x, c.y + h, from.z), Vector3(from.x, c.y + h - 3.0, from.z))
		if not q.is_empty():
			y = q.position.y
			break
	rig.begin({"pos": [from.x, y + 0.02, from.z], "dir": [0.0, 0.0, e.side], "speed": [5.0, 6.0, 7.0][rng.randi() % 3]}, 120.0)
	var pops := [rng.randi_range(10, 70), rng.randi_range(110, 300)]
	var dirs := [Skills.FLICKS[rng.randi() % Skills.FLICKS.size()], Skills.FLICKS[rng.randi() % Skills.FLICKS.size()]]
	for i in 120 * 6:
		rig.inp.clear()
		rig.inp.y = 1.0
		for j in 2:
			var t: int = i - int(pops[j])
			rig.inp.pop = rig.inp.pop or t >= 0 and t < 30
			if t >= 34 and t < 50:
				rig.inp.flip = true
				rig.inp.x = dirs[j][0]
				rig.inp.y = dirs[j][1]
		rig.step()
		if rig.bails > 0 or rig.score.over:
			break
	rig.inp.clear()
	rig.inp.y = -1.0


func _one(g: Dictionary, e: Dictionary, sk) -> void:
	if e.how == "rim":
		_airs(g, e)
		return
	if e.how == "through":
		_rides(e)
		for k in 120 * 6:
			if rig.score.over or not rig.score.open or rig.bails > 0:
				break
			rig.step()
		return
	var prm: Dictionary = Skills.draw(e, rng)
	var n: Dictionary = g.need
	match n.k:
		"whole":
			prm.exit = "end"
			prm.flip = -1
			prm.spin = 0.0
			prm.ride = 30.0
			prm.v = [6.6, 7.4, 8.2][rng.randi() % 3]
		"grind":
			prm.exit = "end"
			prm.ride = 30.0
			prm.flip = -1
			prm.spin = 0.0
		"into":
			prm.flip = rng.randi() % 3
			prm.load = maxf(float(prm.load), 0.38)
		"manual":
			prm.dur = 2.4
		"air":
			prm.do = "air"
			prm.v = [7.4, 8.5, 9.5][rng.randi() % 3]
			if n.get("grab", false):
				prm.grab = rng.randi() % Skills.GRABS.size()
			if n.get("flip", false):
				prm.flip = rng.randi() % Skills.FLICKS.size()
				prm.grab = -1
		"gap":
			if opt.side == "1" and e.how == "grind":
				# (off to the side of it)
				prm.exit = "pop"
				prm.side = [-1.0, 1.0][rng.randi() % 2]
				prm.ride = rng.randf_range(0.1, 0.9)
				prm.flip = -1
				prm.spin = 0.0
				# (LOCK let go of with the jump: held, he goes up along the edge)
				var was := [false]
				rig.hands = func() -> void:
					if rig.sim.state == SkaterSim.S.GRIND and was[0] and not rig.inp.pop:
						rig.inp.lock = false
						rig.inp.x = prm.side
					was[0] = rig.inp.pop
			if n.get("flip", false):
				prm.flip = rng.randi() % Skills.FLICKS.size()
				prm.grab = -1
				prm.spin = 0.0
			elif n.get("grab", false):
				prm.grab = rng.randi() % Skills.GRABS.size()
				prm.flip = -1
			elif n.has("spin"):
				prm.spin = float(n.spin) * (1.0 if rng.randf() < 0.5 else -1.0)
				prm.flip = -1
				prm.grab = -1
			if e.how in ["lip", "up"]:
				prm.do = ["air", "over", "pop"][rng.randi() % 3]
				prm.v = [7.4, 8.5, 9.5][rng.randi() % 3]
	# begin before the straight, going at it
	var at: Vector3 = e.gate
	var start := {"pos": [at.x, at.y + 0.02, at.z], "dir": [e.d.x, 0.0, e.d.z], "speed": float(prm.get("v", 7.0))}
	if n.get("switch", false):
		start.vars = {"switched": true}
	rig.begin(start, 120.0)
	var r: Dictionary = sk.run(e, prm)
	rig.hands = Callable()
	rig.inp.clear()
	if n.k == "manual":
		for f: Dictionary in goals._facts:
			if f.k == "manual":
				for i: int in goals._ids(n):
					most[g.id] = maxf(float(most.get(g.id, 0.0)), float((f.on as Dictionary).get(i, 0.0)))
	for k in 120 * 4:
		if rig.score.over or (not rig.score.open and rig.sim.state == SkaterSim.S.RIDE):
			break
		rig.step()
