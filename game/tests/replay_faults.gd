extends SceneTree
## Plays every reproduction in a surface checker's .jsonl again with today's sim and says which faults are left.
##   godot --headless --path game -s res://tests/replay_faults.gd -- --file F.jsonl [--level DIR] [--show 6] [--match STR]

const World := preload("res://tests/prove/lib/world.gd")
const Driver := preload("res://tests/prove/lib/driver.gd")
const Repro := preload("res://tests/prove/repro.gd")

var opt := {"file": "", "level": "res://level/", "show": "4", "match": "", "max": "100000"}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		opt[args[i].trim_prefix("--")] = args[i + 1]
		i += 2
	_run.call_deferred()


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
	for line in FileAccess.get_file_as_string(opt.file).split("\n", false):
		_collect(JSON.parse_string(line), all)
	var w := World.new()
	w.load_dir(root, opt.level)
	await physics_frame
	await physics_frame
	w.ready()
	var d := Driver.new()
	d.setup(w)
	var was := {}
	var now := {}
	var left := {}
	var hist := {}
	var n := 0
	for e in all:
		var f: Dictionary = e.fault
		var name := "%s|%s|%s" % [f.check, f.get("object", e.run.get("toward", "")), f.state]
		if opt.match != "" and not name.contains(opt.match):
			continue
		n += 1
		if n > int(opt.max):
			break
		was[f.check] = int(was.get(f.check, 0)) + 1
		var r: Dictionary = e.run
		d.start_again({"kind": r.kind, "pos": Repro.vec(r.pos), "vel": Repro.vec(r.vel), "up": Repro.vec(r.up), "fwd": Repro.vec(r.fwd), "seed": int(r.seed)})
		var k := 0
		for t in int(r.ticks):
			while k < r.tape.size() and int(r.tape[k][0]) <= t:
				d.inp.x = float(r.tape[k][1])
				d.inp.y = float(r.tape[k][2])
				d.inp.set_bits(int(r.tape[k][3]))
				k += 1
			var e0: Vector3 = d.sim.pos + d.sim.snap_off
			var v0: Vector3 = d.sim.vel + d.sim.snap_v
			var s0: int = d.sim.state
			d.tick()
			var e1: Vector3 = d.sim.pos + d.sim.snap_off
			# anything between the motion it had and the motion it has now is no jump
			var va: Vector3 = v0 / 120.0
			var vb: Vector3 = (d.sim.vel + d.sim.snap_v) / 120.0
			var dev := (e1 - e0 - Geometry3D.get_closest_point_to_segment(e1 - e0, va, vb)).length()
			if dev > 0.03 and d.sim.state != SkaterSim.S.BAIL and s0 != SkaterSim.S.BAIL:
				d.found.append({"check": "eye jump", "by": snappedf(dev, 0.001), "tick": d.ticks, "state": "%s>%s" % [SkaterSim.S.keys()[s0], SkaterSim.S.keys()[d.sim.state]], "pos": d.sim.pos, "vel": d.sim.vel, "events": ""})
		for g in d.found:
			now[g.check] = int(now.get(g.check, 0)) + 1
			var hk := "%s|%s|%s|%s" % [g.check, g.get("state", ""), g.get("events", ""), g.get("object", "")]
			hist[hk] = int(hist.get(hk, 0)) + 1
			var key: String = g.check
			if not left.has(key):
				left[key] = []
			if opt.has("json"):
				left[key].append({"f": g, "kind": r.kind, "pos": r.pos, "vel": r.vel, "up": r.up, "fwd": r.fwd, "seed": int(r.seed), "mode": r.get("mode", ""), "tape": r.tape, "ticks": r.ticks, "up1": d.sim.up})
				continue
			left[key].append("%s|%s|%s tick %d %s  START %s pos %s vel %s up %s fwd %s seed %d %s" % [g.check, g.get("object", ""), g.get("state", ""), g.get("tick", -1), JSON.stringify(g), r.kind, r.pos, r.vel, r.up, r.fwd, int(r.seed), r.get("mode", "")])
	print("%d reproductions" % n)
	var checks := {}
	for c in was:
		checks[c] = true
	for c in now:
		checks[c] = true
	for c in checks:
		print("  %-18s was %4d   now %4d" % [c, was.get(c, 0), now.get(c, 0)])
	var keys := hist.keys()
	keys.sort_custom(func(a, b): return hist[a] > hist[b])
	for key in keys.slice(0, 40):
		print("  %5d %s" % [hist[key], key])
	if opt.has("json"):
		var fa := FileAccess.open(opt.json, FileAccess.WRITE)
		fa.store_string(JSON.stringify(left))
		fa.close()
	for c in left:
		for s in left[c].slice(0, int(opt.show)):
			print("   ", s)
	quit()
