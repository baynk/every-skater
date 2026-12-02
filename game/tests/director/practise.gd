extends SceneTree
## He learns the place: every obstacle is skated by itself, many times and in many ways, from a natural run-up; what lands, also with
## hands that are up to 33 ms off, is written into a book (lib/book.gd), which the searches look into first.
##   godot --headless --path SNAP -s res://tests/director/practise.gd -- --out ABS.bin [--text ABS.txt] [--cache DIR] [--only "A|B"] [--hows "lip|gap"]
##        [--ways 5] [--draws 12] [--sure 3] [--seed 1] [--ticks 20000000] [--shard i/n] [--more ABS.bin]
## --more: what is known already is taken along (and tried once more: what does not land any more is left out).
## The text tells the best of every obstacle.

const World := preload("res://tests/prove/lib/world.gd")
const Places := preload("res://tests/director/lib/dplaces.gd")
const Search := preload("res://tests/director/lib/search.gd")
const DRig := preload("res://tests/director/lib/drig.gd")
const Book := preload("res://tests/director/lib/book.gd")
const Plan := preload("res://tests/director/lib/plan.gd")

const HOWS: Array[String] = ["lip", "up", "gap", "wall", "grind", "pad", "over"]

var opt := {"out": "", "text": "", "cache": "", "only": "", "hows": "", "ways": "5", "draws": "12", "sure": "3", "seed": "1", "ticks": "20000000", "shard": "0/1", "beat": "2", "more": "", "level": "res://level/"}
var s: Search
var pl: Places


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i + 1 < a.size():
		opt[a[i].trim_prefix("--")] = a[i + 1]
		i += 2
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var t0 := Time.get_ticks_msec()
	var w = World.new()
	w.load_dir(root, opt.level)
	await physics_frame
	await physics_frame
	w.ready()
	pl = Places.new()
	pl.setup_kept(w, opt.cache)
	s = Search.new()
	s.setup(w, pl)
	s.secs = 60.0
	s.beat = int(opt.beat)
	s.begin({"name": "practice", "start": 0, "goals": []}, int(opt.seed))
	var known := Book.new()
	known.read(opt.more)
	var by := {}                      # name -> how -> ids
	for id in pl.entries.size():
		var e: Dictionary = pl.entries[id]
		var n := pl.name_of(int(e.group))
		if not by.has(n):
			by[n] = {}
		if not by[n].has(e.how):
			by[n][e.how] = []
		by[n][e.how].append(id)
	var names: Array = by.keys()
	names.sort()
	var q: PackedStringArray = String(opt.shard).split("/")
	var book := Book.new()
	var told: Array = []
	for k in names.size():
		var n: String = names[k]
		if k % int(q[1]) != int(q[0]) or opt.only != "" and not (n in String(opt.only).split("|")):
			continue
		if s.mv.total_ticks > int(opt.ticks):
			break
		for how: String in HOWS:
			if opt.hows != "" and not (how in String(opt.hows).split("|")) or not by[n].has(how):
				continue
			var t := _learn(n, how, by[n][how], book, known)
			told.append_array(t)
			for l: String in t:
				print(l)
		book.save(opt.out)
	if opt.text != "":
		var f := FileAccess.open(opt.text, FileAccess.WRITE)
		f.store_string("\n".join(told) + "\n")
		f.close()
	print("%s: %d ways known, %.1f M ticks in %.0f s" % [opt.out, book.recs.size(), s.mv.total_ticks / 1e6, (Time.get_ticks_msec() - t0) / 1000.0])
	quit(0)


## Some of these ways, far from one another: the longest edges and the highest walls first.
func _some(ids: Array, n: int) -> Array:
	var all: Array = []
	for id: int in ids:
		var e: Dictionary = pl.entries[id]
		if float(e.run) < 2.0 and e.how != "wall":
			continue
		all.append([float(e.get("left", 0.0)) + float(e.get("h", 0.0)) + 0.05 * float(e.run), id])
	all.sort_custom(func(a, b): return a[0] > b[0] or a[0] == b[0] and a[1] < b[1])
	var out: Array = []
	var apart := 4.0
	while out.size() < n and apart > 0.2:
		for q: Array in all:
			if out.size() >= n:
				break
			var e: Dictionary = pl.entries[q[1]]
			var near := out.has(q[1])
			for o: int in out:
				var f: Dictionary = pl.entries[o]
				near = near or Vector3(e.at).distance_to(f.at) < apart and Vector3(e.d).angle_to(f.d) < 0.6
			if not near:
				out.append(q[1])
		apart *= 0.5
	return out


func _learn(name: String, how: String, ids: Array, book: Book, known: Book) -> Array:
	var told: Array = []
	var best: Array = []
	var tries := 0
	var landed := 0
	var why := {}
	for id: int in _some(ids, int(opt.ways)):
		var e: Dictionary = pl.entries[id]
		var key := Book.key_of(e, name)
		var old: Array = known.recs.get(key, [])
		var good: Array = []
		var gate: Vector3 = e.gate
		var run := Vector2(gate.x - e.from.x, gate.z - e.from.z).length()
		for k in int(opt.draws) + old.size():
			# six to nine metres of run-up, as fast as one is there
			var back := minf(run, 6.0 + float(k % 4))
			var at: Vector3 = e.from - e.d * back
			if back > 0.1:
				at.y = lerpf(e.from.y, gate.y, back / maxf(run, 0.1))
			var low: bool = e.from.y < 3.0 and how in ["lip", "up"]
			var v: float = ([8.0, 8.8, 7.2] if low else [6.4, 7.2, 5.4])[k % 3]
			s.rig.begin({"pos": [at.x, at.y + 0.05, at.z], "dir": [e.d.x, 0.0, e.d.z], "speed": v}, 60.0)
			for t in 6:
				s.rig.step()
			if s.rig.sim.state != SkaterSim.S.RIDE or s.rig.bails > 0:
				break
			var from := s.rig.save()
			var p: Dictionary = old[k][3].duplicate() if k < old.size() else s.draw(e)
			if k >= old.size() and how in ["grind", "gap", "pad", "wall"] and k % 3 != 0:
				p.way = ""
			var before := s._before_step()
			var r := s.make({"k": "go", "e": id, "p": p})
			tries += 1
			if r.fell or not r.ok and int(r.new) == 0:
				why[r.why] = int(why.get(r.why, 0)) + 1
				continue
			landed += 1
			var gain := 0.0
			var what := {}
			for i in range(int(before[0]), s.rig.landed.size()):
				var it: Dictionary = s.rig.landed[i]
				var g := DRig.fresh_worth(it, s.rig.airs[-1] if not s.rig.airs.is_empty() else [], s.rig.grinds[-1] if not s.rig.grinds.is_empty() else [], 0)
				if what.is_empty() or g > float(what.worth):
					what = {"worth": g, "name": it.name + ("" if r.ok else " (%s)" % pl.name_of(int(it.on))), "full": int(it.full), "t0": it.t0, "t1": it.t1}
				gain += g
			for a: Array in s.rig.airs:
				gain -= DRig.POOR[int(a[4])]
			good.append([gain - 0.35 * s.rig.sim.time, gain, p, s.rig.sim.time - 0.05, from, what, s.rig.airs.duplicate(), s.rig.grinds.duplicate(), r.ok])
		good.sort_custom(func(a, b): return a[0] > b[0])
		var n := 0
		for g: Array in good:
			if n >= 4 or float(g[1]) < 1.0:
				break
			n += 1
			var ok := 0
			for k in int(opt.sure):
				s.rig.restore(g[4])
				s.rig.hand.jit = Search.JIT
				s.rig.hand.seed_(id * 31 + k * 7 + n)
				var r := s.make({"k": "go", "e": id, "p": g[2]})
				ok += int(Plan.came_off({"k": "go", "as": g[8]}, r))
			s.rig.hand.jit = 0
			var sturdy := float(ok) / maxf(float(opt.sure), 1.0)
			if sturdy > 0.3:
				book.add(key, g[1], sturdy, g[3], g[2])
				best.append([g[0] * (0.4 + 0.6 * sturdy), sturdy, g, e])
	best.sort_custom(func(a, b): return a[0] > b[0])
	told.append("%s, %s: %d of %d landed; %s" % [name, how, landed, tries, why])
	for b: Array in best.slice(0, 3):
		var g: Array = b[2]
		told.append("    %.1f, sturdy %.2f: %s %d %.1f s at (%.1f, %.1f, %.1f); air %s; grind %s" % [g[1], b[1], g[5].get("name", ""), g[5].get("full", 0), float(g[5].get("t1", 0.0)) - float(g[5].get("t0", 0.0)), b[3].at.x, b[3].at.y, b[3].at.z, g[6][-1].slice(1, 4) if not g[6].is_empty() else [], g[7][-1].slice(1, 3) if not g[7].is_empty() else []])
	return told
