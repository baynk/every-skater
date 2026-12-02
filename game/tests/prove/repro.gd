extends SceneTree
## Runs a reproduction again and prints what happens round the fault, tick by tick.
##   godot --headless --path game -s res://tests/prove/repro.gd -- --file F.jsonl|F.json --match "through legs|fishladder/Eel Rail"
##        [--nth 0] [--around 6] [--level DIR] [--all 1]
## --all 1: every one that matches, one line each: does the same check find something again, and what else is found? What only the program it was found by judges (B: a lean that did not
##        come, pulled, moved aside, an angle; A: stuck) is not judged here: the line says "not here" and whether the board locks on to anything.
## F is a program's .jsonl, a merged report, or one reproduction on its own.

const World := preload("res://tests/prove/lib/world.gd")
const Driver := preload("res://tests/prove/lib/driver.gd")

var opt := {"file": "", "match": "", "nth": "0", "around": "5", "all": "0", "level": "res://level/"}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		opt[args[i].trim_prefix("--")] = args[i + 1]
		i += 2
	_run.call_deferred()


static func vec(x) -> Vector3:
	if x is Vector3:
		return x
	if x is Array:
		return Vector3(x[0], x[1], x[2])
	var p := String(x).trim_prefix("(").trim_suffix(")").split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))


func _collect(x, out: Array) -> void:
	if x is Dictionary:
		if x.has("run") and x.has("fault") and x.run is Dictionary and x.run.has("tape"):
			out.append(x)
			return
		for k in x:
			_collect(x[k], out)
	elif x is Array:
		for q in x:
			_collect(q, out)


func _run() -> void:
	await process_frame
	var all: Array = []
	var text := FileAccess.get_file_as_string(opt.file)
	if opt.file.ends_with(".jsonl"):
		for line in text.split("\n", false):
			_collect(JSON.parse_string(line), all)
	else:
		_collect(JSON.parse_string(text), all)
	var pick: Array = []
	for e in all:
		var f: Dictionary = e.fault
		var name := "%s|%s|%s" % [f.check, f.get("object", e.run.get("toward", "")), f.state]
		if opt.match == "" or name.contains(opt.match):
			pick.append([name, e])
	print(pick.size(), " reproductions match")
	if pick.is_empty():
		quit(1)
		return
	if int(opt.all) > 0:
		await _all(pick)
		quit(0)
		return
	var e: Dictionary = pick[clampi(int(opt.nth), 0, pick.size() - 1)][1]
	print(pick[clampi(int(opt.nth), 0, pick.size() - 1)][0], "  ", JSON.stringify(e.fault))
	var w := World.new()
	w.load_dir(root, opt.level)
	await physics_frame
	await physics_frame
	w.ready()
	var d := Driver.new()
	d.setup(w)
	var r: Dictionary = e.run
	d.start_again({"kind": r.kind, "pos": vec(r.pos), "vel": vec(r.vel), "up": vec(r.up), "fwd": vec(r.fwd), "seed": int(r.seed), "legs": vec(r.get("legs", [0, 0, 0])), "pop": float(r.get("pop", SkaterSim.POP_V_MIN))})
	print("start ", r.kind, " pos ", r.pos, " vel ", r.vel, " up ", r.up, " fwd ", r.fwd, " seed ", r.seed, " ", r.get("mode", ""), " ", r.get("fps", ""), " fps, toward ", r.get("toward", ""))
	var at := int(e.fault.tick)
	var k := 0
	d.keep_events = true
	for t in int(r.ticks):
		while k < r.tape.size() and int(r.tape[k][0]) <= t:
			d.inp.x = float(r.tape[k][1])
			d.inp.y = float(r.tape[k][2])
			d.inp.set_bits(int(r.tape[k][3]))
			k += 1
		d.tick()
		if absi(d.ticks - at) <= int(opt.around):
			var s := d.sim
			var ev := ""
			for q in d.events:
				if q[0] == d.ticks:
					ev += " " + String(q[1].e) + (":" + String(q[1].why) if q[1].has("why") else "")
					if q[1].e == "lock":
						ev += "(%s dist %.3f moved %.3f dy %.3f)" % [q[1].type, q[1].dist, q[1].moved, q[1].dy]
			print("%3d %-5s pos %s vel %s |%.2f| up %s fwd %s in %.1f,%.1f,%d g%d%s%s%s" % [d.ticks, SkaterSim.S.keys()[s.state], s.pos, s.vel, s.vel.length(), s.up, s.fwd, d.inp.x, d.inp.y, d.inp.bits(), int(s.grounded), " %s lies %.3f beside bal %.2f %.2f s %.2f" % [s.grind_type, s.grind_lie.length(), s.bal, s.bal_v, s.grind_s] if s.state == SkaterSim.S.GRIND else "", ev, "   <<<" if d.ticks == at else ""])
	for f in d.found:
		print("found: ", JSON.stringify(f))
	quit(0)


## Does the driver look for it, or does only the program know it that found it (B's edges, A's stuck, ...)?
static func judged(check: String) -> bool:
	var t := FileAccess.get_file_as_string("res://tests/prove/lib/driver.gd")
	for head: String in ["through ", "graze ", "tree's top"]:
		if check.begins_with(head):
			return true
	return t.contains("\"%s\"" % check)


## Every one of them, as far as its hands go: "again" when the same check finds something, "no more" when it does not (and what is found instead).
func _all(pick: Array) -> void:
	var w := World.new()
	w.load_dir(root, opt.level)
	await physics_frame
	await physics_frame
	w.ready()
	var d := Driver.new()
	d.setup(w)
	var by := {}
	d.keep_events = true
	for q: Array in pick:
		var r: Dictionary = q[1].run
		d.start_again({"kind": r.kind, "pos": vec(r.pos), "vel": vec(r.vel), "up": vec(r.up), "fwd": vec(r.fwd), "seed": int(r.seed), "legs": vec(r.get("legs", [0, 0, 0])), "pop": float(r.get("pop", SkaterSim.POP_V_MIN))})
		var k := 0
		for t in int(r.ticks):
			while k < r.tape.size() and int(r.tape[k][0]) <= t:
				d.inp.x = float(r.tape[k][1])
				d.inp.y = float(r.tape[k][2])
				d.inp.set_bits(int(r.tape[k][3]))
				k += 1
			d.tick()
		var check: String = q[1].fault.check
		var now := {}
		for f: Dictionary in d.found:
			now["%s|%s" % [f.check, f.get("object", "")]] = f
		var same: Array = now.keys().filter(func(x: String) -> bool: return x.begins_with(check + "|"))
		if not by.has(check):
			by[check] = [0, 0]
		by[check][0] += 1
		if not judged(check):
			var locks := d.events.any(func(x: Array) -> bool: return x[1].e == "lock")
			by[check][1] += int(locks)
			print("%-8s %s  seed %s  %s%s" % ["not here", q[0], r.seed, "locks" if locks else "no lock", "" if now.is_empty() else "  now: " + ", ".join(now.keys())])
			continue
		by[check][1] += int(not same.is_empty())
		print("%-8s %s  seed %s%s" % ["again" if not same.is_empty() else "no more", q[0], r.seed, "" if now.is_empty() else "  now: " + ", ".join(now.keys())])
	for c: String in by:
		print("%s: %d of %d %s" % [c, by[c][1], by[c][0], "again" if judged(c) else "lock (it is judged by the program that found it, not here)"])
