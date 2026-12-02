extends SceneTree
## What a skilled player makes of two minutes, and what others make of them.
##   godot --headless --path SNAP -s res://tests/director/people.gd -- --out ABS.jsonl [--tapes A.json,B.json] [--n 12] [--most 4]
##        [--bots "mash,mash slowly,..."] [--each 4] [--improvise 12] [--book ABS.bin] [--shard i/n] [--cache DIR] [--keep DIR]
## practised   somebody who knows a run (a tape with its plan) skates it: lib/practised.gd
## improvises  somebody who skates well and knows the place, without a plan, from any of the starts: lib/improviser.gd
## the bots    of the provers (prove/lib/bots.gd): mashers, beginners with poor timing, a varied skater who misses now and then.
## --keep: the runs of the first two in which he fell once to three times, as tapes (for the pictures of somebody who falls and gets up).
## One line of --out.i a run: {who, key, total, best_line, best_mult, falls, stumbles, tricks, ...}; what is there is not done again.

const World := preload("res://tests/prove/lib/world.gd")
const Watch := preload("res://tests/prove/lib/watch.gd")
const Bots := preload("res://tests/prove/lib/bots.gd")
const Places := preload("res://tests/director/lib/dplaces.gd")
const Improviser := preload("res://tests/director/lib/improviser.gd")
const Book := preload("res://tests/director/lib/book.gd")
const Ways := preload("res://tests/director/lib/ways.gd")
const Practised := preload("res://tests/director/lib/practised.gd")
const Dress := preload("res://tests/director/lib/dress.gd")
const TapeFile := preload("res://tests/director/lib/tapefile.gd")

var opt := {"tapes": "", "out": "", "n": "12", "most": "4", "bots": "", "each": "4", "improvise": "0", "book": "", "shard": "0/1", "cache": "", "level": "res://level/", "keep": ""}
var watch := Watch.new()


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
	var w = World.new()
	w.load_dir(root, opt.level)
	await physics_frame
	await physics_frame
	w.ready()
	var pl := Places.new()
	pl.setup_kept(w, opt.cache)
	var q: PackedStringArray = String(opt.shard).split("/")
	var done := _done()
	var jobs: Array = []
	for p in String(opt.tapes).split(",", false):
		for k in int(opt.n):
			jobs.append(["practised", p, k])
	for b in String(opt.bots).split(",", false):
		for k in int(opt.each):
			jobs.append(["bot", b.strip_edges(), k])
	for k in int(opt.improvise):
		jobs.append(["improvises", "", k])
	var bots: Bots = null
	var im: Improviser = null
	var pr := Practised.new()
	pr.setup(w, pl)
	pr.most = int(opt.most)
	for i in jobs.size():
		if i % int(q[1]) != int(q[0]):
			continue
		var j: Array = jobs[i]
		var key := "%s|%s|%d" % [j[0], String(j[1]).get_file(), j[2]]
		if done.has(key):
			continue
		var r := {}
		if j[0] == "practised":
			r = pr.play(TapeFile.read(j[1]), int(j[2]))
			_keep(r, key, w, pl)
			r.who = "practised"
			r.run = String(j[1]).get_file()
		elif j[0] == "improvises":
			if im == null:
				im = Improviser.new()
				var book: Book = null
				if opt.book != "":
					book = Book.new()
					if not book.read(opt.book):
						book = null
				im.setup(w, pl, book, null)
			r = im.play(w.meta.spawns[(int(j[2]) * 5) % w.meta.spawns.size()], 120.0, int(j[2]))
			_keep(r, key, w, pl)
			r.who = "improvises"
		else:
			if bots == null:
				bots = Bots.new()
				bots.setup(w, Callable(), pl)
			var vs: Array = bots.variants(j[1])
			var s: Dictionary = bots.play(j[1], vs[(int(j[2]) * 7 + 3) % vs.size()], 4000 + int(j[2]))
			r = {"who": j[1], "total": s.total, "best_line": s.best_line, "best_mult": s.best_mult, "falls": s.falls, "stumbles": s.stumbles, "tricks": s.tricks, "spots": s.spots}
		r.key = key
		_append(r)
		print("%-40s %6d  best line %6d x%d  %d falls" % [key, r.total, r.best_line, r.best_mult, r.falls])
	quit(0 if watch.errors == 0 else 1)


func _keep(r: Dictionary, key: String, w, pl: Places) -> void:
	if opt.keep != "" and int(r.falls) in [1, 2, 3]:
		DirAccess.make_dir_recursive_absolute(opt.keep)
		var d := Dress.play(w, r.rig.start, r.rig.seconds, r.tape, pl)
		d.erase("state")
		d.route = {"name": key}
		TapeFile.write(String(opt.keep).path_join(key.replace("|", "_").replace(".json", "").replace(" ", "_") + ".json"), r.rig, d)
	r.erase("tape")
	r.erase("rig")


func _append(r: Dictionary) -> void:
	var q: PackedStringArray = String(opt.shard).split("/")
	var path := "%s.%s" % [opt.out, q[0]]
	var f := FileAccess.open(path, FileAccess.READ_WRITE) if FileAccess.file_exists(path) else FileAccess.open(path, FileAccess.WRITE)
	f.seek_end()
	f.store_line(JSON.stringify(r))
	f.close()


func _done() -> Dictionary:
	var out := {}
	for k in 8:
		var path := "%s.%d" % [opt.out, k]
		if FileAccess.file_exists(path):
			for l in FileAccess.get_file_as_string(path).split("\n", false):
				var d = JSON.parse_string(l)
				if d is Dictionary:
					out[d.key] = true
	return out
