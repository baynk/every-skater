extends SceneTree
## Bots' whole runs with many dice, every one's hands kept: for looking for prices (price_try.gd counts them again under other rules).
##   godot --headless --path game -s res://tests/prove/bots_tapes.gd -- --out FILE.jsonl --plan "varied*40;linker*30;varied@0.6*20" [--secs 130] [--shard i/n]
## name*COUNT: so many runs of it, places in an order drawn once, then the next dice; name@SKILL: with other hands than its own.
## What is in FILE.jsonl already is not played again. A row a run: {key, bot, at, skill, bank, secs, total, ms, start, tape}.

const World := preload("res://tests/prove/lib/world.gd")
const Bots := preload("res://tests/prove/lib/bots.gd")
const Places := preload("res://tests/prove/lib/places.gd")

var opt := {"out": "", "plan": "", "secs": "130", "level": "res://level/", "shard": "0/1"}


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
	var pl := Places.new()
	pl.setup(w)
	var b := Bots.new()
	b.setup(w, Callable(), pl)
	var done := {}
	if FileAccess.file_exists(opt.out):
		for l in FileAccess.get_file_as_string(opt.out).split("\n", false):
			var d = JSON.parse_string(l)
			if d is Dictionary:
				done[d.key] = true
	var q: PackedStringArray = String(opt.shard).split("/")
	var lists: Array = []
	var most := 0
	for part: String in String(opt.plan).split(";", false):
		var who := part.get_slice("*", 0)
		var name := who.get_slice("@", 0)
		var skill := float(who.get_slice("@", 1)) if who.contains("@") else -1.0
		var vs: Array = b.variants(name)
		var ks: Array = range(vs.size())
		ks.sort_custom(func(x, y): return ("%s|%d" % [name, x]).md5_text() < ("%s|%d" % [name, y]).md5_text())
		var n := int(part.get_slice("*", 1))
		var jobs: Array = []
		for j in n:
			jobs.append([who, name, skill, ks[j % ks.size()], j / ks.size()])
		lists.append([jobs, vs])
		most = maxi(most, n)
	var made := 0
	var c := 0
	for j in most:
		for L: Array in lists:
			if j >= (L[0] as Array).size():
				continue
			c += 1
			if c % int(q[1]) != int(q[0]):
				continue
			var job: Array = L[0][j]
			var key := "%s|%d|%d" % [job[0], job[3], job[4]]
			if done.has(key):
				continue
			if Time.get_ticks_msec() - t0 > int(opt.secs) * 1000:
				print("time is over: %d made" % made)
				quit()
				return
			var v: Dictionary = (L[1][job[3]] as Dictionary).duplicate()
			if float(job[2]) >= 0.0:
				v["skill"] = job[2]
			var t1 := Time.get_ticks_msec()
			var r: Dictionary = b.play(job[1], v, 1000 * int(job[4]) + int(job[3]) + 1)
			var row := {"key": key, "bot": job[0], "at": r.get("at", v.get("at", "")), "skill": v.get("skill", 1.0), "bank": v.get("bank", -1), "secs": r.get("secs", 120.0), "total": r.total, "ms": Time.get_ticks_msec() - t1,
				"start": b.pl.rig.start, "tape": Marshalls.raw_to_base64(b.pl.rig.tape.compress(FileAccess.COMPRESSION_GZIP))}
			var f := FileAccess.open(opt.out, FileAccess.READ_WRITE) if FileAccess.file_exists(opt.out) else FileAccess.open(opt.out, FileAccess.WRITE)
			f.seek_end()
			f.store_line(JSON.stringify(row))
			f.close()
			made += 1
	print("all made: %d" % made)
	quit()
