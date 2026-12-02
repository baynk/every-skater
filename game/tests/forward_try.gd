extends SceneTree
## W held from a start of the level: what comes of it, event by event.
##   godot --headless --fixed-fps 60 --path game -s res://tests/forward_try.gd -- --only "Terrace,Levee path" [--secs 14] [--turns "-10,0,10"]: turned so, when he fell

const DT := 1.0 / 120.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var only := a[a.find("--only") + 1] if a.has("--only") else ""
	var secs := float(a[a.find("--secs") + 1]) if a.has("--secs") else 14.0
	var lv := Level.new()
	lv.auto_load = false
	lv.visuals = false
	root.add_child(lv)
	lv.load_level()
	await physics_frame
	await physics_frame
	var sim := SkaterSim.new()
	sim.setup(WorldQuery.new(root.get_world_3d()), lv.edges)
	sim.water = lv.meta.get("water", [])
	for s: Dictionary in lv.meta.spawns:
		if only != "" and not only.split(",").has(String(s.name)):
			continue
		if a.has("--turns"):
			for deg in a[a.find("--turns") + 1].split(","):
				var row := "%s turned %s:" % [s.name, deg]
				for more: float in [-0.5, 0.0, 0.5]:
					sim.reset(Vector3(s.pos[0], s.pos[1], s.pos[2]), Vector3(s.dir[0], s.dir[1], s.dir[2]).normalized().rotated(Vector3.UP, -deg_to_rad(float(deg) + more)), float(s.get("speed", 4.6)))
					var go := SimInput.new()
					go.y = 1.0
					var how := "rolls"
					var first := -1.0
					var off := 0.0
					for i in int(secs / DT):
						sim.tick(go, DT)
						sim.events.clear()
						off = off + DT if sim.state == SkaterSim.S.AIR else 0.0
						if first < 0.0 and (off > 0.25 or sim.state == SkaterSim.S.RIDE and sim.up.y < 0.985 and sim.surf_group > 0):
							first = i * DT
						if sim.state == SkaterSim.S.BAIL:
							how = "fell at %.1f (%s)" % [i * DT, sim.bail_why]
							break
					row += "   %s, first thing %.1f" % [how, first]
				print(row)
			continue
		sim.reset(Vector3(s.pos[0], s.pos[1], s.pos[2]), Vector3(s.dir[0], s.dir[1], s.dir[2]).normalized(), float(s.get("speed", 4.6)))
		var inp := SimInput.new()
		inp.y = 1.0
		print("### ", s.name)
		var was := ""
		for i in int(secs / DT):
			sim.tick(inp, DT)
			for e in sim.events:
				if not e.e in ["push", "foot", "pump"]:
					print("   %5.2f %-8s %s" % [i * DT, e.e, str(e).left(150)])
			sim.events.clear()
			if i % 30 == 0:
				print("   %5.2f %s pos %.2f %.2f %.2f  v %.1f (%.1f %.1f %.1f) up %.2f on %s" % [i * DT, SkaterSim.S.keys()[sim.state], sim.pos.x, sim.pos.y, sim.pos.z, sim.vel.length(), sim.vel.x, sim.vel.y, sim.vel.z, sim.up.y, lv.group_name(sim.surf_group)])
			if sim.state == SkaterSim.S.BAIL:
				print("   fell: ", sim.bail_why)
				break
	quit()
