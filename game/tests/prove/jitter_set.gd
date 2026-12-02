extends SceneTree
## The windows of single presses, and how much of a fixed set of lines lands with hands that are up to 0.1 s off, on the
## simulation as it is now. The lines stay the same; each is skated again as it can be: by its tape, else by place (every
## press when he gets to where it was), else by what was gone for (lib/again.gd); else it is dropped, and said so.
##   tools/prove/windows.sh      runs it in shards and prints the table
##   godot --headless --path game -s res://tests/prove/jitter_set.gd -- --out ABS_DIR [--set ABS] [--level DIR] [--shard i/n] [--samples 20] [--practise 1]
## One line of jitter_<level>_<sim>_v<programs>_<i>of<n>.jsonl a line of the set, as find_lines.gd --mode jitter writes them.
## One play laid open, event by event beside the line as it is on its tape:
##   ... -- --mode show --key "146>147>148>149>150>151>135" [--play 3 | --trick 2 (the first play that goes wrong there)] (several: --key "KEY:TRICK,KEY:TRICK") [--hands sight|steered]
## --help 1 (or the path of another file that does as AimHelp does: setup(sim), step(inp)): the hands of the plays go through the game's help first, as a player's do (game/src/game/aim_help.gd, by its own file in the tree; the line itself
## stays as it is on record). Its rows are another version of the programs; the windows of single presses are not measured again. (jitter_set.gd --shard 0/8: every eighth line)
##   ... -- --mode still --help 1 [--key "KEY,KEY"]     the lines of the set with nothing moved, through the help: where it gives something else than the hands, and what goes wrong first
## The set is made once and never edited:
##   ... -- --mode make --lines DIR_OF_find_lines --set ABS.json.gz --commit HASH [--n 91] [--sure 6 --left 1.0 --each 12 (as the
##   lines were searched for; planned again on another simulation, every move has to be as sure as that)]

const World := preload("res://tests/prove/lib/world.gd")
const LineFile := preload("res://tests/prove/lib/linefile.gd")
const Jitter := preload("res://tests/prove/lib/jitter.gd")
const Again := preload("res://tests/prove/lib/again.gd")
const Places := preload("res://tests/prove/lib/places.gd")
const Rig := preload("res://tests/prove/lib/rig.gd")
const Watch := preload("res://tests/prove/lib/watch.gd")
const Shares := preload("res://tests/prove/lib/shares.gd")
const TRIED := [-12, -6, 6, 12]

var opt := {"mode": "run", "out": "", "set": "", "level": "res://level/", "shard": "0/1", "samples": "20", "lines": "", "n": "91", "commit": "", "begin": "1", "practise": "0", "key": "", "play": "0", "hands": "sight", "trick": "0", "sure": "0", "left": "0", "each": "0", "turn": "0", "help": "0"}
var more := false                       # (the turn was over, and there is more to do)
var watch := Watch.new()
var w
var sim_key := ""
var help: Script = null


func _initialize() -> void:
	OS.add_logger(watch)
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i + 1 < args.size():
		opt[args[i].trim_prefix("--")] = args[i + 1]
		i += 2
	if opt.set == "":
		opt.set = ProjectSettings.globalize_path("res://").path_join("../research/prove/jitter_set.json.gz").simplify_path()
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
	if opt.help != "0":
		help = Rig.game_help() if opt.help == "1" else load(opt.help)
		if help == null:
			print("no %s in this tree: the hands cannot go through it" % Rig.HELP)
			quit(1)
			return
	if opt.mode == "make":
		_make()
	elif opt.mode == "show":
		_show()
	elif opt.mode == "still":
		_still()
	else:
		_play()
	if watch.errors > 0:
		print("%d engine errors; the first: %s" % [watch.errors, watch.texts.slice(0, 3)])
	quit((Shares.MORE if more else 0) if watch.errors == 0 else 1)


## Half of them the shortest line over an obstacle (each obstacle at most once), half of them any; drawn once for all by
## the sum of their names.
func _make() -> void:
	if FileAccess.file_exists(opt.set):
		print(opt.set, " is there already: the set is never edited")
		return
	var m := LineFile.merge(opt.lines, "lines_%s_%s" % [w.key, sim_key])
	var keys: Array = m.lines.keys()
	keys.sort_custom(func(a, b): return String(a).md5_text() < String(b).md5_text())
	var first := {}
	for k: String in keys:
		for s in m.lines[k].seq:
			if not first.has(int(s)) or int(m.lines[k].ticks) < int(m.lines[first[int(s)]].ticks):
				first[int(s)] = k
	var covering := {}
	for s: int in first:
		covering[first[s]] = true
	var a: Array = keys.filter(func(k): return covering.has(k))
	var b: Array = keys.filter(func(k): return not covering.has(k))
	var n := int(opt.n)
	var take: Array = a.slice(0, (n + 1) / 2)
	take.append_array(b.slice(0, n - take.size()))
	var rep := Rig.new()
	rep.setup(w)
	var out: Array = []
	var not_exact := 0
	for k: String in take:
		var l: Dictionary = m.lines[k]
		# (what was skated before the line began is not the line)
		var c: Dictionary = LineFile.cut(rep, m, l)
		var t: PackedByteArray = c.tape
		var got := rep.replay(c.start, 120.0, t)
		if got.best_seq != LineFile.ints(l.seq) or got.bails > 0 or got.stumbles > 0:
			not_exact += 1
			continue
		var j := Jitter.new()
		j.rig = rep
		j._record(c.start, t)
		out.append({"key": k, "cover": covering.has(k), "seq": LineFile.ints(l.seq), "start": c.start, "line_tick": int(c.line_tick), "cut": int(c.at), "value": int(l.value), "ticks": t.size() / 3, "secs": l.secs, "tricks": l.tricks.map(func(q): return q.name), "tape": Marshalls.raw_to_base64(t.compress(FileAccess.COMPRESSION_GZIP)), "way": j.pack_way(0, j.path.size()), "plan": Marshalls.raw_to_base64(var_to_bytes(c.plan).compress(FileAccess.COMPRESSION_GZIP))})
	var d := {"made": Time.get_date_string_from_system(), "commit": opt.commit, "sure": int(opt.sure), "left": float(opt.left), "each": int(opt.each), "level": w.key, "sim": sim_key, "found": keys.size(), "lines": out}
	var f := FileAccess.open(opt.set, FileAccess.WRITE)
	f.store_buffer(JSON.stringify(d, "", true, true).to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP))
	f.close()
	print("%d lines of %d found (%d covering), %d not the same when played again" % [out.size(), keys.size(), a.size(), not_exact])


func _play() -> void:
	var t0 := Time.get_ticks_msec()
	var d = JSON.parse_string(FileAccess.get_file_as_bytes(opt.set).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8())
	if not (d is Dictionary):
		print("no set in ", opt.set)
		return
	var q: PackedStringArray = String(opt.shard).split("/")
	DirAccess.make_dir_recursive_absolute(opt.out)
	var prog := FileAccess.get_md5("res://src/score/line_score.gd")
	for f: String in ["world", "rig", "places", "skills", "jitter", "again"]:
		prog += FileAccess.get_md5("res://tests/prove/lib/%s.gd" % f)
	if help != null:
		prog += FileAccess.get_md5(help.resource_path)
	var head := "jitter_%s_%s_v%s" % [w.key, sim_key, prog.md5_text().substr(0, 4)]
	var path := String(opt.out).path_join("%s_%sof%s.jsonl" % [head, q[0], q[1]])
	var ag := Again.new()
	ag.setup(w)
	ag.sure = int(d.get("sure", 0))
	ag.left = float(d.get("left", 0.0))
	ag.each = int(d.get("each", 0))
	var how := {}
	# (what is there already is not played again)
	var done := Shares.done(opt.out, head, "i")
	for i in d.lines.size():
		if i % int(q[1]) != int(q[0]) or done.has(i):
			continue
		if not how.is_empty() and Shares.over(opt.turn):
			more = true
			break
		var l: Dictionary = d.lines[i]
		var t := Marshalls.base64_to_raw(l.tape).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
		var plan: Array = bytes_to_var(Marshalls.base64_to_raw(l.plan).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP))
		var r := {"key": l.key, "i": i, "cover": l.cover, "seq": l.seq, "secs": l.secs, "of": {"commit": d.get("commit", ""), "sure": int(d.get("sure", 0)), "left": float(d.get("left", 0.0)), "each": int(d.get("each", 0)), "lines": d.lines.size()}}
		var a: Dictionary = ag.again(l.start, t, l.way, plan, l.seq, String(l.key).hash())
		r.again = a.how
		how[a.how] = int(how.get(a.how, 0)) + 1
		if a.how == "":
			r.why = a.why
		else:
			var j := Jitter.new()
			j.setup(w)
			j.help_script = help
			j.line_of(l.seq)
			j._record(l.start, a.tape)
			if opt.begin == "1":
				# (the hands are off from the last quiet moment before the line; what is before that is the way to it)
				j.begin_at = j.begin_of(j.rig.line_tick)
				j._record(l.start, a.tape)
			r.begin = j.begin_at
			r.still = {}
			for mode: int in [Jitter.STEERED, Jitter.SIGHT]:
				r.still[Jitter.MODES[mode]] = int(j._play(l.start, a.tape, mode).line)
			j.quick = true
			r.merge(j.shake(l, l.start, a.tape, int(opt.samples), String(l.key).hash(), Jitter.MOST, [Jitter.STEERED, Jitter.SIGHT], []))
			j.quick = false
			r.merge({"exact": a.how == "by tape", "value": l.value, "ticks": a.tape.size() / 3, "kinds": j.truth_kinds, "names": j.truth, "left": j.truth_left, "fragile": j.fragile, "broke_on": j.broke_on})
			if help != null:
				r.help = {"file": help.resource_path, "md5": FileAccess.get_md5(help.resource_path), "gave": j.gave}
			if opt.practise == "1":
				# and as somebody skates it who has practised it: every press in the middle of its window
				var t2 := j.practise(l.start, a.tape, 1)
				j.fragile = {}
				j.broke_on = {}
				j._record(l.start, t2)
				if opt.begin == "1":
					j.begin_at = 0
					j.begin_at = j.begin_of(j.rig.line_tick)
				j.quick = true
				var p: Dictionary = j.shake(l, l.start, t2, int(opt.samples), String(l.key).hash() + 1, Jitter.MOST, [Jitter.STEERED, Jitter.SIGHT], [])
				j.quick = false
				p.merge({"fragile": j.fragile, "broke_on": j.broke_on, "names": j.truth, "kinds": j.truth_kinds, "half": [0, 0]})
				p.windows = Jitter.table(j.windows(l.start, t2, TRIED)) if help == null else {}
				r.practised = p
				j.begin_at = int(r.begin)
			r.windows = Jitter.table(j.windows(l.start, a.tape, TRIED)) if help == null else {}
		var f := Shares.open(path)
		f.store_line(JSON.stringify(r))
		f.close()
	print("%s lines in %.0f s" % [how, (Time.get_ticks_msec() - t0) / 1000.0])


## The lines with nothing moved, through the help. (To the tick as on the tape, so what it gave stands beside what the hands did.)
func _still() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_bytes(opt.set).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8())
	var q: PackedStringArray = String(opt.shard).split("/")
	var only: PackedStringArray = String(opt.key).split(",", false)
	for i in d.lines.size():
		var l: Dictionary = d.lines[i]
		if not (only.has(l.key) if only.size() > 0 else i % int(q[1]) == int(q[0])):
			continue
		var t := Marshalls.base64_to_raw(l.tape).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
		var j := Jitter.new()
		j.setup(w)
		j.line_of(l.seq)
		j._record(l.start, t)
		j.begin_at = j.begin_of(j.rig.line_tick)
		j._record(l.start, t)
		j.help_script = help
		var told: Array = []
		j.tell = func(tick: int, e: Dictionary) -> void: if e.e in ["lock", "missed", "pop_start", "manual", "bail", "stumble"]: told.append([tick, e.e])
		var g: Dictionary = j._play(l.start, t, Jitter.PLAIN)
		print("%d %s: %s; the help gave something else in %d ticks" % [i, l.key, "lands" if g.line else "does not land: on the way to trick %d (%s, tick %d on the tape), tick %d, %s: %s" % [int(g.first[0]) + 1, j.truth[g.first[0]], j.truth_ticks[g.first[0]], g.first[3], g.first[1], g.first[2]], j.gave])
		if j.gave == 0:
			continue
		var out: PackedByteArray = j.rig.tape
		var k := j.begin_at
		while k < mini(out.size(), t.size()) / 3:
			if not _other(out, t, k):
				k += 1
				continue
			var a := k
			while k < mini(out.size(), t.size()) / 3 and (_other(out, t, k) or k + 1 < mini(out.size(), t.size()) / 3 and _other(out, t, k + 1)):
				k += 1
			var before := ""
			for x: Array in told:
				if int(x[0]) < a:
					before = "%s %d ticks before" % [x[1], a - int(x[0])]
			var after := ""
			for x: Array in told:
				if int(x[0]) >= a:
					after = "%s %d ticks after" % [x[1], int(x[0]) - a]
					break
			var s0: int = int(j.states[a]) & 15
			print("   ticks %d to %d (%d): hands %s, given %s; %s at (%.2f, %.2f, %.2f), %.1f m/s; %s; %s" % [a, k - 1, k - a, _bits(t, a), _bits(out, a), SkaterSim.S.keys()[s0], j.path[a].x, j.path[a].y, j.path[a].z, j.speeds[a], before, after])


static func _other(a: PackedByteArray, b: PackedByteArray, k: int) -> bool:
	return a[k * 3] != b[k * 3] or a[k * 3 + 1] != b[k * 3 + 1] or a[k * 3 + 2] != b[k * 3 + 2]


static func _bits(t: PackedByteArray, k: int) -> String:
	var s := PackedStringArray()
	for b in 7:
		if t[k * 3 + 2] & (1 << b):
			s.append(Jitter.BITS[b])
	return "(%+.2f %+.2f %s)" % [(t[k * 3] - 128) / 100.0, (t[k * 3 + 1] - 128) / 100.0, " ".join(s) if s.size() > 0 else "-"]


## One play of a line of the set, what happens in it beside what is on the line's tape.
func _show() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_bytes(opt.set).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8())
	var ag := Again.new()
	ag.setup(w)
	ag.sure = int(d.get("sure", 0))
	ag.left = float(d.get("left", 0.0))
	ag.each = int(d.get("each", 0))
	for one: String in String(opt.key).split(",", false):
		var kt := one.split(":")
		_show_one(d, ag, kt[0], int(kt[1]) if kt.size() > 1 else int(opt.trick))


func _show_one(d: Dictionary, ag: Again, key: String, trick: int) -> void:
	for l: Dictionary in d.lines:
		if l.key != key:
			continue
		var t := Marshalls.base64_to_raw(l.tape).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
		var plan: Array = bytes_to_var(Marshalls.base64_to_raw(l.plan).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP))
		var a: Dictionary = ag.again(l.start, t, l.way, plan, l.seq, String(l.key).hash())
		print("%s: %s" % [l.key, a.how if a.how != "" else "dropped: " + String(a.why)])
		if a.how == "":
			return
		var j := Jitter.new()
		j.setup(w)
		j.line_of(l.seq)
		j._record(l.start, a.tape)
		j.begin_at = j.begin_of(j.rig.line_tick)
		j._record(l.start, a.tape)
		print("the line begins at tick %d; its tricks: %s" % [j.begin_at, range(j.truth.size()).map(func(i): return "%d %s @%d%s" % [i + 1, j.truth[i], j.truth_ticks[i], " (%d)" % j.truth_spots[i] if j.truth_spots[i] != 0 else ""])])
		var mode: int = Jitter.SIGHT if opt.hands == "sight" else Jitter.STEERED
		var rng := RandomNumberGenerator.new()
		rng.seed = String(l.key).hash()
		var t2 := PackedByteArray()
		var no := int(opt.play)
		j.help_script = help
		if trick > 0:
			j.quick = true
			for k in int(opt.samples):
				t2 = Jitter.move_presses(a.tape, rng, Jitter.MOST, j.begin_at)
				var g0: Dictionary = j._play(l.start, t2, mode)
				no = k
				if not g0.line and int(g0.first[0]) + 1 == trick:
					break
			j.quick = false
		else:
			for k in no + 1:
				t2 = Jitter.move_presses(a.tape, rng, Jitter.MOST, j.begin_at)
		# what the hands did
		var of := {}
		for q: Dictionary in Jitter.presses(a.tape):
			of.get_or_add([q.bit, q.down], []).append(q.k)
		var by: Array = []
		for q: Dictionary in Jitter.presses(t2):
			var k0: int = of[[q.bit, q.down]].pop_front()
			if k0 != int(q.k):
				by.append([k0, "%s %s %d%+d" % [Jitter.BITS[q.bit], "down" if q.down else "up", k0, int(q.k) - k0]])
		var say := func(list: Array, tick: int, e: Dictionary) -> void:
			if not (e.e in ["push", "aim", "bump", "foot"]):
				var sim := j.rig.sim
				list.append([tick, "%s%s" % [e.e, " " + String(e.get("why", e.get("name", e.get("id", "")))) if e.get("why", e.get("name", e.get("id", ""))) is String else ""], "(%.2f, %.2f, %.2f)" % [sim.pos.x, sim.pos.y, sim.pos.z], sim.vel.length()])
		var on_tape: Array = []
		j.tell = func(tick: int, e: Dictionary) -> void: say.call(on_tape, tick, e)
		j.help_script = null
		j._play(l.start, a.tape, Jitter.PLAIN)
		j.help_script = help
		var in_play: Array = []
		j.tell = func(tick: int, e: Dictionary) -> void: say.call(in_play, tick, e)
		var g: Dictionary = j._play(l.start, t2, mode)
		if help != null:
			print("the help gave something else than the hands in %d ticks" % j.gave)
		print("play %d by %s: the line %s%s" % [no, opt.hands, "lands" if g.line else "does not land", "" if g.line else "; first wrong: on the way to trick %d (%s) at tick %d, %s: %s" % [int(g.first[0]) + 1, j.truth[g.first[0]], g.first[3], g.first[1], g.first[2]]])
		var from: int = 0 if g.line else int(j.truth_ticks[maxi(int(g.first[0]) - 2, 0)]) - 120
		var to: int = 1 << 30 if g.line else maxi(int(g.first[3]), int(j.truth_ticks[g.first[0]])) + 40
		print("moved: ", ", ".join(by.filter(func(x): return int(x[0]) >= from and int(x[0]) <= to).map(func(x): return x[1])))
		for two: Array in [["on the tape", on_tape], ["in this play", in_play]]:
			print(two[0])
			for x: Array in two[1]:
				if int(x[0]) >= from and int(x[0]) <= to:
					print("  %5d %-26s %s %.2f m/s" % x)
		return
	print("no line %s in the set" % key)
