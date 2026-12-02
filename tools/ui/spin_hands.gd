extends SceneTree
## Somebody new does what the lesson on spins says: Pop held so long, TURN held from so long after Pop went down, and until the landing
## or let go of so long after the pop. What comes round, on the flat.
##   godot --headless --path game -s ABS/tools/ui/spin_hands.gd [-- early]
const DT := 1.0 / 120.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var holder := Node3D.new()
	root.add_child(holder)
	var k := TestKit.new(holder)
	k.plane("concrete", -200, -200, 200, 200)
	k.commit()
	await physics_frame
	await physics_frame
	var es := EdgeSet.new()
	es.build()
	for hold: float in ([0.10, 0.15, 0.20, 0.25, 0.30, 0.40, 0.60] if OS.get_cmdline_user_args().is_empty() else [0.25, 0.40, 0.60]):
		print("Pop held %.2f s; rows: TURN begun so long after Pop went down; columns: let go of so long after letting go of Pop" % hold)
		var head := "        "
		var helds := [0.20, 0.30, 0.40, 0.50, 9.0]
		for h: float in helds:
			head += "%-16s" % ("%.2f" % h if h < 5.0 else "at the landing")
		print(head)
		for d: float in ([-0.10, 0.0, 0.05, 0.10, 0.20, hold, hold + 0.1] if OS.get_cmdline_user_args().is_empty() else [-0.30, -0.20, -0.15, -0.10, -0.08, -0.06, -0.05, -0.04, -0.03, -0.02, -0.01, 0.0]):
			var row := "%6.2f  " % d
			for h: float in helds:
				row += "%-16s" % _one(holder, es, hold, d, h)
			print(row)
	quit()


func _one(holder: Node3D, es: EdgeSet, hold: float, d: float, h: float) -> String:
	var sim := SkaterSim.new()
	sim.setup(WorldQuery.new(holder.get_world_3d()), es)
	sim.reset(Vector3(0, 0, 60), Vector3(0, 0, -1), 5.5)
	var inp := SimInput.new()
	var a := 0.4
	var out := ""
	var air := false
	for i in int(3.2 / DT):
		var t := i * DT
		inp.pop = t > a and t < a + hold
		inp.right = t > a + d and t < a + hold + h and out == ""
		sim.push_rest = 99.0
		sim.tick(inp, DT)
		air = air or sim.state == SkaterSim.S.AIR
		for e in sim.events:
			match String(e.e):
				"land":
					if out == "":
						out = "%d%s%s" % [int(round(float(e.get("spin", 0.0)))), " w%.1f" % sim.spin_wound if sim.spin_wound > 0.0 else "", ["~", "", "!"][int(e.quality)]]
				"bail":
					if out == "":
						out = "FALL %d%s" % [int(round(sim.spin_total)), " w%.1f" % sim.spin_wound if sim.spin_wound > 0.0 else ""]
					elif not out.begins_with("FALL"):
						out += " then FALL"
		sim.events.clear()
	return out if out != "" else "nothing"
