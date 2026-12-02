extends SceneTree
## Can it be done, and how? Tries one thing many times from a start and tells what came of it; what landed goes into a book.
## --falls DIR: the tries that end in a fall, two of every kind, as tapes (record_fall.gd makes of them what the game keeps of a fall);
## --off N: hands that are N ticks off (a fall is something that goes wrong).
##   godot --headless --path SNAP -s res://tests/director/probe.gd -- --on "gap Off the Slip" --start Headworks [--pos x,y,z --dir x,z --speed v]
##        [--n 200] [--how lip] [--seed 1] [--kind air] [--secs 1.3] [--book ABS.bin] [--cache DIR] [--sure 3] [--show 12] [--falls ABS_DIR] [--off 0] [--tell 5]
## --tell N: of N tries that stumble, where and how he was.

const World := preload("res://tests/prove/lib/world.gd")
const Places := preload("res://tests/director/lib/dplaces.gd")
const Search := preload("res://tests/director/lib/search.gd")
const DRig := preload("res://tests/director/lib/drig.gd")
const Book := preload("res://tests/director/lib/book.gd")
const TapeFile := preload("res://tests/director/lib/tapefile.gd")

var opt := {"on": "", "start": "", "pos": "", "dir": "1,0", "speed": "6.0", "n": "200", "how": "", "seed": "1", "kind": "", "secs": "", "full": "", "book": "", "cache": "", "level": "res://level/", "sure": "3", "show": "12", "falls": "", "off": "0", "beat": "2", "tell": "0"}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i + 1 < a.size():
		opt[a[i].trim_prefix("--")] = a[i + 1]
		i += 2
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var w = World.new()
	w.load_dir(root, opt.level)
	await physics_frame
	await physics_frame
	w.ready()
	var pl := Places.new()
	pl.setup_kept(w, opt.cache)
	var s := Search.new()
	s.setup(w, pl)
	s.secs = 120.0
	s.beat = int(opt.beat)
	var start = opt.start
	if opt.pos != "":
		var p: PackedStringArray = opt.pos.split(",")
		var d: PackedStringArray = opt.dir.split(",")
		start = {"pos": [float(p[0]), float(p[1]), float(p[2])], "dir": [float(d[0]), 0.0, float(d[1])], "speed": float(opt.speed)}
	var at := s.begin({"name": "probe", "start": start, "goals": []}, int(opt.seed))
	var first := s.rig.save()
	var want := {}
	for k: String in ["kind", "secs", "full"]:
		if opt[k] != "":
			want[k] = opt[k] if k == "kind" else float(opt[k])
	var ids: Array = pl.ways_of(opt.on).filter(func(id): return opt.how == "" or pl.entries[id].how == opt.how)
	print("%s: %d ways onto it, booked as %d" % [opt.on, ids.size(), pl.booked_as(pl.group_named(opt.on))])
	var g := pl.booked_as(pl.group_named(opt.on))
	var why := {}
	var good: Array = []
	var found := Book.new()
	var fit := 0
	var fell := {}
	for k in int(opt.n):
		s.rig.restore(first)
		var list: Array = ids.filter(func(id): return pl.fits(pl.entries[id], s.rig.sim.pos, s.heading(), s.rig.sim.vel.length(), s.rig.sim.up.y))
		fit = maxi(fit, list.size())
		if list.is_empty():
			break
		var e: Dictionary = pl.entries[list[s.rng.randi() % list.size()]]
		var p := s.draw(e)
		var before := s._before_step()
		s.rig.hand.jit = int(opt.off)
		s.rig.hand.seed_(k * 17 + 3)
		var r := s.make({"k": "go", "e": e.id, "p": p})
		s.rig.hand.jit = 0
		if opt.falls != "" and s.rig.bails > 0:
			var key: String = String(r.why).to_lower().replace("fell: ", "").replace(" ", "_")
			fell[key] = int(fell.get(key, 0)) + 1
			if int(fell[key]) <= 2:
				DirAccess.make_dir_recursive_absolute(opt.falls)
				TapeFile.write(String(opt.falls).path_join("%s_%s_%d.json" % [String(opt.on).to_lower().replace(" ", "_"), key, fell[key]]), s.rig, {"fell": r.why, "fell_at": float(s.rig.fell[-1][1]) / 120.0, "speed_then": s.rig.sim.vel.length()})
		var hit := {}
		for q: Dictionary in s.rig.landed.slice(int(before[0])):
			if (int(q.on) == g or int(q.spot) == g) and Search.good_for(want, q, s.rig):
				hit = q
		if "stumbled" in String(r.why) and int(opt.tell) > 0:
			opt.tell = str(int(opt.tell) - 1)
			print("   %s at %.2f s: %s, velocity %s, up %s, state %d, air before it %s; %s %s" % [r.why, s.rig.sim.time, s.rig.sim.pos, s.rig.sim.vel, s.rig.sim.up, s.rig.sim.state, s.rig.airs[-1] if not s.rig.airs.is_empty() else [], e.how, p])
		var t: String = "landed it" if not hit.is_empty() and not r.fell else ("other: " if r.ok else "") + String(r.why)
		why[t] = int(why.get(t, 0)) + 1
		if not hit.is_empty() and not r.fell:
			var gain := DRig.fresh_worth(hit, s.rig.airs[-1] if not s.rig.airs.is_empty() else [], s.rig.grinds[-1] if not s.rig.grinds.is_empty() else [], 0)
			var t1: float = s.rig.sim.time
			var sturdy := 0
			for q in int(opt.sure):
				s.rig.restore(first)
				s.rig.hand.jit = 4
				s.rig.hand.seed_(k * 31 + q * 7)
				var m := s.make({"k": "go", "e": e.id, "p": p})
				sturdy += int(m.ok and not m.fell)
			s.rig.hand.jit = 0
			good.append([gain, float(sturdy) / int(opt.sure), hit, e, p, s.rig.airs.duplicate(), t1])
			if e.how != "":
				e.key = Book.key_of(e, pl.name_of(int(e.group)))
				found.add(e.key, gain, float(sturdy) / int(opt.sure), t1 - float(before[4]), p)
	print("%d could be gone for; %s" % [fit, why])
	good.sort_custom(func(a, b): return a[0] * (0.3 + a[1]) > b[0] * (0.3 + b[1]))
	for q: Array in good.slice(0, int(opt.show)):
		print("  %.1f sturdy %.2f  %s %d (%.2f-%.2f)  %s at %s d %s  air %s  %s" % [q[0], q[1], q[2].name, q[2].full, q[2].t0, q[2].t1, q[3].how, q[3].at, q[3].d, q[5][-1] if not q[5].is_empty() else [], q[4]])
	if opt.book != "":
		var b := Book.new()
		b.read(opt.book)
		b.merge(found)
		b.save(opt.book)
		print("%d in the book" % b.recs.size())
	quit(0)
