extends SceneTree
## Kept runs counted again under other prices: the same hands, every rule counts the same events. Changes nothing in the game.
##   godot --headless --path game -s res://tests/prove/price_try.gd -- --tapes "A.jsonl,B.jsonl" --rules DIR --out FILE.jsonl [--only "varied|linker"] [--show KEY] [--secs 130] [--shard i/n]
## DIR: whole copies of line_score.gd with something changed and without a class name (tools/prove/price_rules.py writes them); "as it is" is the game's own.
## A row a run: {key, bot, at, skill, secs, by: {rule: [points, best line, its multiplier, lines of five tricks and three places, first minute's points]}}.
## --show KEY: the lines and tricks of that run under every rule, instead.

const World := preload("res://tests/prove/lib/world.gd")
const Rig := preload("res://tests/prove/lib/rig.gd")
const DT := 1.0 / 120.0

var opt := {"tapes": "", "rules": "", "out": "", "only": "", "show": "", "secs": "130", "level": "res://level/", "shard": "0/1"}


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
	var rules := {"as it is": LineScore}
	if opt.rules != "":
		var fs := Array(DirAccess.get_files_at(opt.rules))
		fs.sort()
		for f: String in fs:
			if f.ends_with(".gd"):
				var g := GDScript.new()
				g.source_code = FileAccess.get_file_as_string(String(opt.rules).path_join(f))
				if g.reload() == OK:
					rules[f.trim_suffix(".gd")] = g
				else:
					print("no rule: ", f)
	var done := {}
	if opt.out != "" and FileAccess.file_exists(opt.out):
		for l in FileAccess.get_file_as_string(opt.out).split("\n", false):
			var d = JSON.parse_string(l)
			if d is Dictionary and (d.by as Dictionary).has_all(rules.keys()):
				done[d.key] = true
	var q: PackedStringArray = String(opt.shard).split("/")
	var rig := Rig.new()
	rig.setup(w)
	rig.keep = false
	var n := 0
	var made := 0
	for path: String in String(opt.tapes).split(",", false):
		for l in FileAccess.get_file_as_string(path).split("\n", false):
			var d = JSON.parse_string(l)
			if not d is Dictionary or done.has(d.key) or opt.only != "" and not (d.bot in String(opt.only).split("|")) or opt.show != "" and d.key != opt.show:
				continue
			n += 1
			if n % int(q[1]) != int(q[0]):
				continue
			if Time.get_ticks_msec() - t0 > int(opt.secs) * 1000:
				print("time is over: %d counted" % made)
				quit()
				return
			_count(rig, w, rules, d)
			made += 1
	print("all counted: %d" % made)
	quit()


func _count(rig: Rig, w, rules: Dictionary, d: Dictionary) -> void:
	var tape := Marshalls.base64_to_raw(d.tape).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	rig.begin(d.start, 120.0)
	var scores := {}
	var first := {}
	for r: String in rules:
		var sc = rules[r].new()
		sc.setup(rig.sim, w.meta)
		sc.start(120.0)
		scores[r] = sc
		first[r] = 0
	for i in tape.size() / 3:
		rig.inp.x = (tape[i * 3] - 128) / 100.0
		rig.inp.y = (tape[i * 3 + 1] - 128) / 100.0
		rig.inp.set_bits(tape[i * 3 + 2])
		rig.step()
		for r: String in scores:
			var sc = scores[r]
			for e: Dictionary in rig.events:
				sc.on_event(e)
			sc.tick(DT)
			sc.feed.clear()
			if i == 7200:
				first[r] = sc.total + sc.value()
	var by := {}
	for r: String in scores:
		var sc = scores[r]
		sc.bank()
		var five := 0
		for L: Dictionary in sc.lines:
			five += int((L.items as Array).size() >= 5 and (L.spots as Array).size() >= 3 and L.why != "bail")
		by[r] = [sc.total, int(sc.best.get("value", 0)), int(sc.best.get("mult", 0)), five, first[r]]
		if opt.show != "":
			print("== %s: %d" % [r, sc.total])
			for L: Dictionary in sc.lines:
				print("  %6d = %5d x %d %s %s" % [L.value, L.base, L.mult, L.why, L.cause])
				for it: Dictionary in L.items:
					print("        %5d of %5d  %-50s %d at %.1f" % [it.pts, it.full, it.name, it.spot, it.at])
	if opt.out != "":
		var f := FileAccess.open(opt.out, FileAccess.READ_WRITE) if FileAccess.file_exists(opt.out) else FileAccess.open(opt.out, FileAccess.WRITE)
		f.seek_end()
		f.store_line(JSON.stringify({"key": d.key, "bot": d.bot, "at": d.at, "skill": d.skill, "bank": d.get("bank", -1), "secs": d.secs, "was": d.total, "by": by}))
		f.close()
