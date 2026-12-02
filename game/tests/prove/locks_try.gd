extends SceneTree
## Does a layer between the hands and the simulation make a lock that nobody meant (or jumps, flips, falls)? What a file of lib/*_try.gd (or the game's help) changes:
##   godot --headless --path game -s res://tests/prove/locks_try.gd -- --help res://tests/prove/lib/lock_try.gd --level DIR --set A.json.gz,B.json.gz     the lines of the sets, nothing
##        moved: every lock and every flip of each as on its tape and through it
##   ... -- --help FILE --level DIR --plays 300 --secs 20 --lists OUT/wild_places_*.bin      so many plays of wild hands (lib/wild.gd), the same hands by seed, without and with it: how
##        often each thing happened, and how many locks came with the hands' LOCK up (for a tenth of a second or more) at that moment. (A play goes its own way after the first tick that is another.)

const World := preload("res://tests/prove/lib/world.gd")
const Wild := preload("res://tests/prove/lib/wild.gd")
const Jitter := preload("res://tests/prove/lib/jitter.gd")
const Watch := preload("res://tests/prove/lib/watch.gd")

var opt := {"level": "res://level/", "help": "", "set": "", "plays": "0", "secs": "20", "lists": "", "seed": "77"}
var watch := Watch.new()
var w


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
	var help: Script = load(opt.help)
	for s: String in String(opt.set).split(",", false):
		_lines(s, help)
	if int(opt.plays) > 0:
		_random(help)
	if watch.errors > 0:
		print("%d engine errors; the first: %s" % [watch.errors, watch.texts.slice(0, 3)])
	quit(1 if watch.errors > 0 else 0)


func _lines(set_: String, help: Script) -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_bytes(set_).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8())
	var n := {"lines": 0, "land": [0, 0], "locks": [0, 0], "flips": [0, 0], "pops": [0, 0], "the same locks": 0, "ticks given": 0}
	for l: Dictionary in d.lines:
		var t := Marshalls.base64_to_raw(l.tape).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
		var j := Jitter.new()
		j.setup(w)
		j.line_of(l.seq)
		j._record(l.start, t)
		var two: Array = []
		for k in 2:
			var told: Array = []
			j.tell = func(tick: int, e: Dictionary) -> void:
				if e.e in ["lock", "flip", "pop"]:
					told.append([e.e, tick, int(e.get("poly", -1))])
			j.help_script = help if k == 1 else null
			var g: Dictionary = j._play(l.start, t, Jitter.PLAIN)
			n.land[k] += int(g.line)
			for q: Array in [["lock", "locks"], ["flip", "flips"], ["pop", "pops"]]:
				n[q[1]][k] += told.filter(func(x): return x[0] == q[0]).size()
			two.append(told.filter(func(x): return x[0] == "lock"))
		n.lines += 1
		n["ticks given"] += j.gave
		n["the same locks"] += int(two[0] == two[1])
		if two[0] != two[1]:
			print("   %s: locks on the tape %s, through it %s" % [l.key, two[0].map(func(x): return [x[1], x[2]]), two[1].map(func(x): return [x[1], x[2]])])
	print("%s, nothing moved: %s" % [set_.get_file(), n])


func _random(help: Script) -> void:
	var wild := Wild.new()
	wild.setup(w)
	if opt.lists != "":
		wild.read(FileAccess.open(opt.lists, FileAccess.READ).get_var())
	else:
		wild.read()
	var sum := [{}, {}]
	var up := [0, 0]
	var up_long := [0, 0]
	var other := 0
	var given := SimInput.new()
	for p in int(opt.plays):
		var tapes: Array = []
		for k in 2:
			wild.fresh(int(opt.seed) * 100003 + p)
			var h = null
			if k == 1:
				h = help.new()
				h.setup(wild.sim)
			var total := int(float(opt.secs) * 120.0)
			var all := PackedByteArray()
			while wild.run_ticks < total:
				var n := mini(wild.rng.randi_range(720, 3000), total - wild.run_ticks)
				if n < 240:
					break
				wild.opened()
				if h != null:
					h = help.new()
					h.setup(wild.sim)
				var per := 120 / wild.fps
				var since := 999
				for q in n:
					if q % per == 0:
						wild._hands(per)
					wild._record()
					since = 0 if wild.inp.lock else since + 1
					given.copy_from(wild.inp)
					if h != null:
						h.step(given)
					wild.guard.before()
					wild.sim.tick(given, Wild.DT)
					wild.guard.after()
					wild.ticked(q)
					for e: Dictionary in wild.sim.events:
						if e.e in ["lock", "flip", "pop", "bail", "stumble", "land", "wall", "manual", "catch", "grind_end"]:
							sum[k][e.e] = int(sum[k].get(e.e, 0)) + 1
						if e.e == "lock" and since > 0:
							up[k] += 1
							up_long[k] += int(since >= 12)
					wild.sim.events.clear()
					wild.guard.events = []
				all.append_array(wild.tape)
			tapes.append(all)
		other += int(tapes[0] != tapes[1])
	print("%s plays of %s s of wild hands: in %d of them the hands themselves went another way (they look where they are)" % [opt.plays, opt.secs, other])
	for e: String in sum[0]:
		print("   %-10s without %5d   with %5d" % [e, sum[0][e], int(sum[1].get(e, 0))])
	print("   locks while the hands' LOCK was up: without %d, with %d; up for a tenth of a second or more: without %d, with %d" % [up[0], up[1], up_long[0], up_long[1]])
