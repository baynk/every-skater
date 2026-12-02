extends SceneTree
## Reproductions laid open in short: every run of a file of them (a list of {run, fault, ...}), what it did from start to end: changes of state, events, how long and how far it fell, and all
## that the driver finds in it, with its tick and how deep the board and the body are in what is solid around that tick.
##   godot --headless --path game -s res://tests/prove/trace_rows.gd -- --file F.json [--level DIR]

const World := preload("res://tests/prove/lib/world.gd")
const Driver := preload("res://tests/prove/lib/driver.gd")
const Repro := preload("res://tests/prove/repro.gd")

var opt := {"file": "", "level": "res://level/"}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i + 1 < args.size():
		opt[args[i].trim_prefix("--")] = args[i + 1]
		i += 2
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var w := World.new()
	w.load_dir(root, opt.level)
	await physics_frame
	await physics_frame
	w.ready()
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string(opt.file))
	for q: Dictionary in list:
		var d := Driver.new()
		d.setup(w)
		d.keep_events = true
		var r: Dictionary = q.run
		d.start_again({"kind": r.kind, "pos": Repro.vec(r.pos), "vel": Repro.vec(r.vel), "up": Repro.vec(r.up), "fwd": Repro.vec(r.fwd), "seed": int(r.seed), "legs": Repro.vec(r.get("legs", [0, 0, 0])), "pop": float(r.get("pop", SkaterSim.POP_V_MIN))})
		print("=== %s | %s | chunk %s patch %s, %s, seed %s, start (%s), %.1f m/s, %s ticks; fault at tick %s" % [q.fault.check, q.fault.get("object", r.get("toward", "")), q.get("chunk", "?"), r.get("patch", "?"), r.run, r.seed, r.pos, Repro.vec(r.vel).length(), r.ticks, q.fault.tick])
		var k := 0
		var was := -1
		var lowest := 1e9
		var inside_ticks := 0
		var told := 0
		for t in int(r.ticks):
			while k < r.tape.size() and int(r.tape[k][0]) <= t:
				d.inp.x = float(r.tape[k][1])
				d.inp.y = float(r.tape[k][2])
				d.inp.set_bits(int(r.tape[k][3]))
				k += 1
			d.tick()
			var s := d.sim
			lowest = minf(lowest, s.pos.y)
			inside_ticks += int(w.inside(s.pos + s.up * 0.12))
			var ev := ""
			for x in d.events:
				if x[0] == d.ticks and not (x[1].e in ["push", "foot"]):
					ev += " " + String(x[1].e) + (":" + String(x[1].why) if x[1].has("why") else "")
			if (s.state != was or ev != "") and told < 24:
				told += 1
				print("  %3d %-5s (%.2f, %.2f, %.2f) %.1f m/s%s" % [d.ticks, SkaterSim.S.keys()[s.state], s.pos.x, s.pos.y, s.pos.z, s.vel.length(), ev])
				was = s.state
		print("  end: tick %d at (%.2f, %.2f, %.2f), %s, %.1f m/s; lowest y %.2f; ticks with the board's middle in something solid: %d" % [d.ticks, d.sim.pos.x, d.sim.pos.y, d.sim.pos.z, SkaterSim.S.keys()[d.sim.state], d.sim.vel.length(), lowest, inside_ticks])
		for f in d.found:
			print("  found: tick %s %s %s at %s n %s high %s by %s" % [f.get("tick", ""), f.check, f.get("object", ""), f.get("at", f.get("pos", "")), f.get("n", ""), f.get("high", ""), f.get("by", "")])
	quit(0)
