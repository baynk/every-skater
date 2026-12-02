extends SceneTree
## Is the second run of a session the same as the first? Plays a tape twice with one sim and one score (reset and start in between, as
## Session.begin does) and tells which variables were not put back, and where the two first differ.
##   godot --headless --path SNAP -s res://tests/director/again_twice.gd -- --tape ABS [--secs 120]

const World := preload("res://tests/prove/lib/world.gd")


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _initialize() -> void:
	_run.call_deferred()


static func vars(o: Object) -> Dictionary:
	var out := {}
	for p: Dictionary in o.get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.type != TYPE_OBJECT:
			var v = o.get(p.name)
			out[p.name] = var_to_str(v).substr(0, 300) if p.name != "events" else ""
	return out


func _run() -> void:
	await process_frame
	var w = World.new()
	w.load_dir(root, "res://level/")
	await physics_frame
	await physics_frame
	w.ready()
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_arg("--tape", "")))
	var buf := Marshalls.base64_to_raw(d.tape)
	var sim := SkaterSim.new()
	sim.setup(WorldQuery.new(w.node.get_world_3d()), w.edges)
	sim.water = w.meta.get("water", [])
	var sc := LineScore.new()
	sc.setup(sim, w.meta)
	var inp := SimInput.new()
	var at: Dictionary = d.at
	var n := mini(buf.size() / 3, int(float(_arg("--secs", "120")) * 120.0))
	var first: Array = []
	var zero: Array = []
	for k in 2:
		sim.reset(Vector3(at.pos[0], at.pos[1], at.pos[2]), Vector3(at.dir[0], at.dir[1], at.dir[2]).normalized(), float(at.get("speed", 0.0)))
		sim.events.clear()
		sc.start(float(d.seconds))
		var now := [vars(sim), vars(sc), sim.rng.state]
		if k == 0:
			zero = now
		else:
			for i in 2:
				for p: String in now[i]:
					if now[i][p] != zero[i][p]:
						print("%s.%s: first %s, now %s" % [["sim", "score"][i], p, String(zero[i][p]).substr(0, 90), String(now[i][p]).substr(0, 90)])
			if now[2] != zero[2]:
				print("rng state differs")
		var told := false
		for i in n:
			Session.unpack(buf, 3 * i, inp)
			sim.tick(inp, 1.0 / 120.0)
			var ev := 0
			for e in sim.events:
				sc.on_event(e)
				ev += 1
			sim.events.clear()
			sc.tick(1.0 / 120.0)
			sc.feed.clear()
			if k == 0:
				first.append([sim.pos, sim.vel, sim.state, sc.total, sc.value(), sim.bal])
			elif not told:
				var f: Array = first[i]
				if f[0] != sim.pos or f[1] != sim.vel or f[2] != sim.state or f[3] != sc.total or f[4] != sc.value() or f[5] != sim.bal:
					told = true
					print("first different at tick %d (%.3f s): pos %s / %s, vel %s / %s, state %d / %d, total %d / %d, line %d / %d, bal %s / %s" % [i, i / 120.0, f[0], sim.pos, f[1], sim.vel, f[2], sim.state, f[3], sc.total, f[4], sc.value(), f[5], sim.bal])
		print("run %d: total %d, at %s" % [k + 1, sc.total, sim.pos])
	quit(0)
