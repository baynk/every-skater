extends SceneTree
## What the score made of a saved run, event by event.
##   godot --headless --fixed-fps 60 --path game -s res://tests/tape_feed.gd -- --tape ABS [--from S --to S] [--all]
## Positions, obstacle numbers and names at take-off and landing, what was paid and why. --all prints every event of the sim.

func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _run() -> void:
	await process_frame
	var lv := Level.new()
	lv.auto_load = false
	root.add_child(lv)
	lv.load_level()
	await physics_frame
	await physics_frame
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_arg("--tape", "")))
	var buf := Marshalls.base64_to_raw(d.tape)
	var sim := SkaterSim.new()
	sim.setup(WorldQuery.new(root.get_world_3d()), lv.edges)
	sim.water = lv.meta.get("water", [])
	var at: Dictionary = d.at
	sim.reset(Vector3(at.pos[0], at.pos[1], at.pos[2]), Vector3(at.dir[0], at.dir[1], at.dir[2]), float(at.get("speed", 0.0)), int(at.get("seed", 1)))
	var sc := LineScore.new()
	sc.setup(sim, lv.meta)
	sc.start(float(d.seconds))
	var inp := SimInput.new()
	var t0 := float(_arg("--from", "0"))
	var t1 := float(_arg("--to", "1e9"))
	# (a tape says when and where he was up again after each fall; one from before does not)
	var downs: Array = d.downs if d.get("downs") is Array else []
	var down_i := 0
	sim.waits = d.get("downs") is Array
	var all := "--all" in OS.get_cmdline_user_args()
	var names := func(g: int) -> String: return "%d %s" % [g, String(lv.meta.groups.get(str(g), {}).get("name", "-"))]
	var v0 := Vector3.ZERO
	for i in buf.size() / 3:
		Session.unpack(buf, 3 * i, inp)
		v0 = sim.vel
		if sim.waits and sim.state == SkaterSim.S.BAIL:
			var up: Array = downs[down_i] if down_i < downs.size() else []
			sim.is_up = not up.is_empty() and i + 1 >= int(up[0])
			sim.lies_at = Vector3(int(up[1]) / 1000.0, int(up[2]) / 1000.0, int(up[3]) / 1000.0) if up.size() >= 4 else Vector3.INF
			sim.lies_dir = Vector3(sin(int(up[4]) / 1000.0), 0, cos(int(up[4]) / 1000.0)) if up.size() >= 5 and int(up[4]) != Session.NO_WAY else Vector3.ZERO
			sim.lies_still = up.size() >= 6
			sim.taped = true
		sim.tick(inp, 1.0 / 120.0)
		var t := i / 120.0
		for e in sim.events:
			if e.e == "respawn":
				down_i += 1
			sc.on_event(e)
			if t >= t0 and t <= t1:
				if all or e.e in ["air", "land", "lock", "grind_end", "wall", "bail", "stumble", "clip", "hop", "respawn"]:
					var q: Dictionary = e.duplicate()
					for k in ["t"]:
						q.erase(k)
					for k in ["e", "pos"]:
						q.erase(k)
					print("%7.2f  %-10s at (%.2f %.2f %.2f) v (%.1f %.1f %.1f) -> (%.1f %.1f %.1f) up.y %.2f  group %s  %s" % [t, e.e, sim.pos.x, sim.pos.y, sim.pos.z, v0.x, v0.y, v0.z, sim.vel.x, sim.vel.y, sim.vel.z, sim.up.y, names.call(int(e.get("group", sim.surf_group))), q])
		sim.events.clear()
		sc.tick(1.0 / 120.0)
		for f in sc.feed:
			if t >= t0 and t <= t1:
				print("%7.2f      >>> %s   base %.1f x %d" % [t, f, sc.base, sc.mult])
		sc.feed.clear()
		if sim.state == SkaterSim.S.BAIL and sim.bail_t > SkaterSim.DOWN_T:
			pass
	print("total ", sc.total, " tape said ", d.total)
	quit(0)
