extends SceneTree
## Finds whole runs along routes and writes them as tapes the game plays.
##   godot --headless --path SNAP -s res://tests/director/find_runs.gd -- --routes ABS.json --out ABS_DIR [--only NAME|NAME] [--shard i/n]
##        [--seed 1] [--ticks 3000000] [--polish 1500000] [--width 5] [--sure 3] [--keep 2] [--secs 120] [--cache ABS_DIR]
##        [--book ABS.bin] [--elites ABS_DIR] [--unlike ABS_DIR]
## A route: {"name", "start", "goals": [...], "ban": [...], "ticks", "polish", "secs"} (lib/search.gd). Of each the best few are written:
##   OUT/<name>_s<seed>_<k>.json   the tape (the game's own form, and what happens in it: lib/dress.gd, and the plan it was made by)
##   OUT/<name>_s<seed>_<k>.txt    the same in words
##   OUT/book_<name>_s<seed>.bin   what has been learned on the way (lib/book.gd)
##   OUT/outcome_<name>_s<seed>.json   what was tried on which obstacle, how often it landed, and why not
## --unlike: the runs of other routes in there: what they skate is worth half as much here (a third when two of them do).
## --ticks 0: nothing is looked for, the best plan of --elites is only made better (--polish).
## --from: so many seconds of it stay as they are when it is polished; --look: ticks for ten seconds of a run that are looked for again.
## --book: what is known already. --elites: plans of earlier runs (files <name>_*.json in there go along with the route <name>).
## --beat: ticks in which what his hands do is seen together (2: the run can be pressed in a game at 60 pictures a second).
## --piece: seconds (with the loading): a search that is not over then is put into OUT/<name>_s<seed>.ck, and the program ends with 3; called again
## it goes on from there, and finds what it would have found in one piece. Making better (--polish) ends at that time with what it has.
## --aids on: his hands go through the game's grind help and late flick before the simulation gets them (aim_help.gd): the tape has what the simulation got, "pressed" what
## was pressed on a pad (ten_runs.py presses that and looks whether the game keeps the tape).
## --hands keys: the hands are on keys (hands.gd): what is pressed is a direction or none, and the help is on (the game's: what it makes of keys). The file says "hands": "keys".
## --judge old: the taste of Nov 26 (drig.gd), to compare; --judge pairs: that of Nov 27 before the pairs were judged.
## Every tape has been played once more from nothing; one that is not the same run again is told and not written.
## What is there already is not looked for again.

const World := preload("res://tests/prove/lib/world.gd")
const Watch := preload("res://tests/prove/lib/watch.gd")
const Places := preload("res://tests/director/lib/dplaces.gd")
const Search := preload("res://tests/director/lib/search.gd")
const Polish := preload("res://tests/director/lib/polish.gd")
const Book := preload("res://tests/director/lib/book.gd")
const Plan := preload("res://tests/director/lib/plan.gd")
const Ways := preload("res://tests/director/lib/ways.gd")
const Dress := preload("res://tests/director/lib/dress.gd")
const TapeFile := preload("res://tests/director/lib/tapefile.gd")

var opt := {"routes": "", "out": "", "only": "", "shard": "0/1", "seed": "1", "ticks": "3000000", "polish": "0", "width": "5", "sure": "3", "keep": "2", "secs": "120", "cache": "", "level": "res://level/", "say": "1", "book": "", "elites": "", "unlike": "", "aids": "off", "hands": "stick", "from": "0", "look": "160000", "beat": "2", "piece": "0", "judge": "new"}
var watch := Watch.new()
var ways: Ways
var until := 0                    # ms
var left := 0                     # routes that were put aside


func _initialize() -> void:
	OS.add_logger(watch)
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i + 1 < a.size():
		opt[a[i].trim_prefix("--")] = a[i + 1]
		i += 2
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var t0 := Time.get_ticks_msec()
	if float(opt.piece) > 0.0:
		until = int(float(opt.piece) * 1000.0)
	if opt.judge == "pairs":
		Search.DRig.taste_before_pairs()
	if opt.aids == "on":
		Search.DRig.AIDED = true
	if opt.hands == "keys":
		Search.DRig.AIDED = true
		Search.DRig.KEYS = true
	if opt.judge == "moments":
		Search.DRig.taste_moments()
	if opt.judge == "old":
		Search.DRig.old_taste()
	var w = World.new()
	w.load_dir(root, opt.level)
	await physics_frame
	await physics_frame
	w.ready()
	var pl := Places.new()
	pl.setup_kept(w, opt.cache)
	var book: Book = null
	if opt.book != "":
		book = Book.new()
		if not book.read(opt.book):
			book = null
	ways = Ways.new()
	ways.setup_kept(w, opt.cache)
	print("%d cells to roll on (%d ms)" % [ways.pos.size(), Time.get_ticks_msec() - t0])
	print("%s: %d ways onto things (%d ms); %s" % [w.key, pl.entries.size(), Time.get_ticks_msec() - t0, "no book" if book == null else "%d known" % book.recs.size()])
	DirAccess.make_dir_recursive_absolute(opt.out)
	var routes: Array = JSON.parse_string(FileAccess.get_file_as_string(opt.routes))
	var q: PackedStringArray = String(opt.shard).split("/")
	for k in routes.size():
		var r: Dictionary = routes[k]
		if k % int(q[1]) != int(q[0]) or opt.only != "" and not (String(r.name) in String(opt.only).split("|")):
			continue
		var first := String(opt.out).path_join("%s_s%s_0.json" % [r.name, opt.seed])
		if FileAccess.file_exists(first):
			print("%s is there" % first)
			continue
		_one(w, pl, book, r)
		if left > 0:
			break
	if watch.errors > 0:
		print("%d engine errors; the first: %s" % [watch.errors, watch.texts.slice(0, 3)])
	quit(3 if left > 0 else (0 if watch.errors == 0 else 1))


func _one(w, pl: Places, book: Book, r: Dictionary) -> void:
	var t1 := Time.get_ticks_msec()
	var s := Search.new()
	s.setup(w, pl)
	s.say = opt.say == "1"
	s.book = book
	s.ways = ways
	s.width = int(r.get("width", opt.width))
	s.sure = int(opt.sure)
	s.sure_min = maxi(1, int(opt.sure) - 1)
	s.ticks_all = int(float(r.get("ticks", opt.ticks)))
	s.secs = float(r.get("secs", opt.secs))
	s.beat = int(opt.beat)
	s.elites = _elites(String(r.name), pl, s.secs)
	s.rig.less = _unlike(String(r.name), pl)
	var at := s.begin(r, int(opt.seed))
	var list: Array = []
	if s.ticks_all > 0 or s.elites.is_empty():
		var aside := String(opt.out).path_join("%s_s%s.ck" % [r.name, opt.seed])
		if s.go_on(aside):
			print("%s: gone on with from %.1f M ticks" % [r.name, s.mv.total_ticks / 1e6])
		s.stop_at = until
		if not s.run():
			s.put_aside(aside)
			print("%s: put aside at second %d, %.1f of %.1f M ticks (%d ms)" % [r.name, s._b, s.mv.total_ticks / 1e6, s.ticks_all / 1e6, Time.get_ticks_msec()])
			left += 1
			return
		s.stop_at = 0
		if FileAccess.file_exists(aside):
			DirAccess.remove_absolute(aside)
		list = s.finals
	else:
		# (what is there already is only made better)
		list = [{"plan": s.elites[0], "total": -1, "v": 0.0, "goal": 0, "save": {}}]
	print("%s: %d runs to the end, %d tries (%d landed, %d fell; %d from the book, %d landed), sure %d of %d %s, %d elites kept %d times, %.1f M ticks in %.0f s" % [r.name, s.finals.size(), s.stats.tries, s.stats.ok, s.stats.fell, s.stats.booked, s.stats.booked_ok, s.stats.sure_ok, s.stats.sure_tries, s.stats.sure_by, s.elites.size(), s.elite_kept, s.mv.total_ticks / 1e6, (Time.get_ticks_msec() - t1) / 1000.0])
	var wrote := 0
	var totals := {}
	for f: Dictionary in list:
		if wrote >= int(opt.keep):
			break
		# (not the same run with another last trick)
		var key := str(f.total / 400)
		if totals.has(key):
			continue
		totals[key] = true
		var plan: Array = f.plan if f.has("plan") else s.plan_of(f)
		var value: float = f.v
		var goal: int = f.goal
		var save: Dictionary = f.save
		var polish := int(float(r.get("polish", opt.polish)))
		if polish > 0 and wrote == 0:
			var p := Polish.new()
			p.say = s.say
			p.first = float(opt.from)
			p.look = int(opt.look)
			p.stop_at = until
			p.setup(s, at, plan)
			if absf(p.value - value) > 0.6 and not f.has("plan"):
				print("   (the plan again is worth %.1f, not %.1f)" % [p.value, value])
			var from := p.value
			if until > 0:
				p.stop_at = until - int(0.2 * maxi(until - Time.get_ticks_msec(), 0))
			p.windows(int(polish * 0.8), int(opt.seed) * 17 + 3)
			p.stop_at = until
			p.run(polish - int(polish * 0.8), int(opt.seed) * 17 + 4)
			print("   polished: value %.1f -> %.1f, %d tried, %d kept %s" % [from, p.value, p.tried, p.kept, p.by])
			plan = p.steps
			value = p.value
			save = p.end
			goal = int(p.marks[-1][0]) if not p.marks.is_empty() else 0
		s.rig.restore(save)
		var d := Dress.play(w, at, s.secs, s.rig.tape, pl)
		if d.state != s.rig.state_text():
			print("NOT THE SAME RUN AGAIN\n  %s\n  %s" % [d.state, s.rig.state_text()])
			continue
		var path := String(opt.out).path_join("%s_s%s_%d" % [r.name, opt.seed, wrote])
		d.erase("state")
		d.route = r
		d.seed = int(opt.seed)
		d.beat = s.beat
		d.judge = opt.judge
		d.goals_done = goal
		d.value = value
		d.judged_by = _judged_by(w)
		d.plan = plan.map(func(p): return _plain(p, pl))
		TapeFile.write(path + ".json", s.rig, d)
		var fa := FileAccess.open(path + ".txt", FileAccess.WRITE)
		fa.store_string("%s, seed %s, value %.1f, goals %d of %d\n%s" % [r.name, opt.seed, value, goal, s.goal_pos.size(), Dress.tell(d)])
		fa.close()
		wrote += 1
		print("%s: value %.1f, %d points, show %.1f, longest wait %.1f, goals %d of %d (%.0f s)" % [path, value, d.total, d.worth, d.idle_most, goal, s.goal_pos.size(), (Time.get_ticks_msec() - t1) / 1000.0])
	s.found.save(String(opt.out).path_join("book_%s_s%s.bin" % [r.name, opt.seed]))
	var fo := FileAccess.open(String(opt.out).path_join("outcome_%s_s%s.json" % [r.name, opt.seed]), FileAccess.WRITE)
	fo.store_string(JSON.stringify({"outcome": s.outcome, "sure_by": s.stats.sure_by, "sure_why": s.stats.sure_why, "stats": {"tries": s.stats.tries, "ok": s.stats.ok, "fell": s.stats.fell}}))
	fo.close()


## Obstacle -> what part of its worth it has, for somebody who wants a run that is not like the ones in --unlike.
func _unlike(name: String, pl: Places) -> Dictionary:
	var n := {}
	if opt.unlike == "":
		return n
	var best := {}
	for f: String in DirAccess.get_files_at(opt.unlike):
		if f.ends_with(".json") and not f.begins_with("outcome") and not f.begins_with(name + "_s"):
			var d := TapeFile.read(String(opt.unlike).path_join(f))
			if not d.is_empty() and d.has("route") and d.route.name != name:
				# (one run of each route: the best)
				if not best.has(d.route.name) or float(d.value) > float(best[d.route.name].value):
					best[d.route.name] = d
	for k: String in best:
		var seen := {}
		for p: Dictionary in best[k].get("plan", []):
			if p.k == "go" and p.has("what"):
				seen[pl.booked_as(pl.group_named(p.what.on))] = true
		for g: int in seen:
			n[g] = int(n.get(g, 0)) + 1
	var out := {}
	for g: int in n:
		if g != 0:
			out[g] = 0.5 if n[g] == 1 else 0.33
	return out


## What a value depends on: values of different ones of these cannot be compared.
static func _judged_by(w) -> String:
	var all := str(w.key)
	for f: String in ["res://tests/director/lib/drig.gd", "res://tests/director/lib/search.gd", "res://src/sim/skater_sim.gd", "res://src/score/line_score.gd"]:
		all += FileAccess.get_md5(f)
	return all.md5_text().substr(0, 8)


func _elites(name: String, pl: Places, secs: float) -> Array:
	var out: Array = []
	if opt.elites == "":
		return out
	var files := Array(DirAccess.get_files_at(opt.elites))
	files.sort()
	for f: String in files:
		if not f.ends_with(".json") or not (f.begins_with(name + "_s") or f == name + ".json"):
			continue
		var d := TapeFile.read(String(opt.elites).path_join(f))
		if d.is_empty() or not d.has("plan"):
			continue
		var plan: Array = []
		for p: Dictionary in d.plan:
			var q := Plan.resolve(p, pl)
			if not q.is_empty():
				plan.append(q)
		if not plan.is_empty():
			out.append([float(d.get("value", 0.0)), plan])
			print("   with %s: %d of %d steps are known here" % [f, plan.size(), d.plan.size()])
	# (the best first)
	out.sort_custom(func(a, b): return a[0] > b[0])
	return out.map(func(q): return q[1])


## A step of a plan with nothing in it but numbers and words; an entry is told by what it is, not by its place in a list.
static func _plain(p: Dictionary, pl) -> Dictionary:
	var out := p.duplicate(true)
	if p.k == "go":
		var e: Dictionary = pl.entries[int(p.e)]
		out.what = {"how": e.how, "on": pl.name_of(int(e.group)), "at": [snappedf(e.at.x, 0.01), snappedf(e.at.y, 0.01), snappedf(e.at.z, 0.01)], "d": [snappedf(e.d.x, 0.001), snappedf(e.d.z, 0.001)]}
	if p.k == "roll":
		out.to = [p.to.x, p.to.y, p.to.z]
	if p.k == "via":
		out.at = [p.at.x, p.at.y, p.at.z]
		out.d = [p.d.x, p.d.y, p.d.z]
	return out
