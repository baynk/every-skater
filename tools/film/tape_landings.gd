extends SceneTree
## A saved run (a tape the game plays, .json) replayed in the real level with the animator: a line for every landing: when, how long the air was, the flip and the grab in it, and
## the knees (mean of both, deg), the higher and the lower hand over the shoulders (m) 0.4 ... 0 s before the wheels touch. TAPE = the json, UNTIL = seconds (100 by default).
##   TAPE=ABS.json UNTIL=100 godot --headless --fixed-fps 60 --path SNAP -s res://tests/tape_landings.gd        (copy it into SNAP/tests)
## It is right when the times and the airs are the tape's own ("airs" in the json: landing, length).
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var lv := Level.new()
	lv.auto_load = false
	lv.visuals = false
	root.add_child(lv)
	lv.load_level()
	await physics_frame
	await physics_frame
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("TAPE")))
	var bytes := Marshalls.base64_to_raw(d.tape)
	var sim := SkaterSim.new()
	sim.setup(WorldQuery.new(root.get_world_3d()), lv.edges)
	sim.water = lv.meta.get("water", [])
	var named: Dictionary = lv.meta.get("groups", {})
	for k: String in named:
		sim.kinds[int(k)] = String(named[k].get("kind", ""))
	sim.waits = true
	sim.reset(Vector3(d.at.pos[0], d.at.pos[1], d.at.pos[2]), Vector3(d.at.dir[0], d.at.dir[1], d.at.dir[2]).normalized(), float(d.at.get("speed", 4.5)))
	sim.events.clear()
	var an := RiderAnimator.new()
	root.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	var inp := SimInput.new()
	var ring: Array = []
	var air0 := -1.0
	var flip := ""
	var grab := ""
	var most := int(float(OS.get_environment("UNTIL")) * 120.0) if OS.has_environment("UNTIL") else bytes.size() / 3
	var start := -1
	var i := 0
	while i < most and i * 3 + 2 < bytes.size():
		inp.x = (bytes[i * 3] - 128) / 100.0
		inp.y = (bytes[i * 3 + 1] - 128) / 100.0
		inp.set_bits(bytes[i * 3 + 2])
		sim.tick(inp, 1.0 / 120.0)
		an.record_tick()
		var landed := false
		for e in sim.events:
			an.on_event(e)
			match e.e:
				"air":
					air0 = i / 120.0
					flip = ""
					grab = ""
				"flip":
					flip = String(e.get("id", ""))
				"grab":
					grab = String(e.get("id", ""))
				"land":
					landed = true
				"bail":
					print("TT fell at %.2f" % (i / 120.0))
		sim.events.clear()
		if i % 2 == 1:
			an.update(1.0 / 60.0, 1.0)
			var kn := 0.0
			var hands: Array = []
			for s in 2:
				var a := an.rig.g[RiderRig.LUL if s == 0 else RiderRig.RUL].origin
				var b := an.rig.g[RiderRig.LLL if s == 0 else RiderRig.RLL].origin
				var c := an.rig.g[RiderRig.LF if s == 0 else RiderRig.RF].origin
				kn += rad_to_deg((a - b).angle_to(c - b)) * 0.5
				var G := an.global_transform.basis
				hands.append((G * (an.rig.g[RiderRig.LH if s == 0 else RiderRig.RH].origin - an.rig.g[RiderRig.LUA if s == 0 else RiderRig.RUA].origin)).y)
			ring.append([kn, maxf(hands[0], hands[1]), minf(hands[0], hands[1])])
			if ring.size() > 40:
				ring.pop_front()
		if landed and air0 >= 0.0 and ring.size() > 26:
			var n := ring.size() - 1
			var row := ""
			for q: Array in [[0.4, 24], [0.3, 18], [0.2, 12], [0.1, 6], [0.0, 0]]:
				var f: Array = ring[n - int(q[1])]
				row += " | -%.1f knees %3.0f hands %+.2f %+.2f" % [q[0], f[0], f[1], f[2]]
			print("LAND %.2f T %.2f %-10s %-8s%s" % [i / 120.0, i / 120.0 - air0, flip if flip != "" else "-", grab if grab != "" else "-", row])
			air0 = -1.0
		i += 1
	quit(0)
