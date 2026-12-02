extends SceneTree
## Does the cue at the board (hud.gd, catch_cue and spin_cue) help? On a flat floor: he pops and holds a turn, or a flip, and lets go (a) never, (b) at some moment in the air, (c) when the cue comes and `react` seconds later, as a hand
## does. How often he lands, and how often "Landed sideways" or "Landed before the catch".   godot --headless --path game -s res://tests/cue_try.gd [-- --n 200]

const DT := 1.0 / 120.0
var sim: SkaterSim
var H: GDScript
var root3d: Node3D


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--" + k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	H = load("res://src/ui/hud.gd")
	root3d = Node3D.new()
	root.add_child(root3d)
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(600, 2, 600)
	c.shape = box
	b.position = Vector3(0, -1, 0)
	b.add_child(c)
	root3d.add_child(b)
	await physics_frame
	await physics_frame
	var es := EdgeSet.new()
	es.build()
	var wq := WorldQuery.new(root.get_world_3d())
	var n := int(_arg("n", "200"))
	for what: String in ["spin", "flip"]:
		for how: String in ["held all the way", "let go at some moment", "cue, 0.15 s after", "cue, 0.25 s after", "cue, 0.35 s after"]:
			var rng := RandomNumberGenerator.new()
			rng.seed = 11
			var ok := 0
			var sideways := 0
			var other := 0
			var cued := 0
			var turned := 0.0
			for i in n:
				sim = SkaterSim.new()
				sim.setup(wq, es)
				var v := rng.randf_range(2.5, 6.5)
				sim.reset(Vector3(0, 0.0, 0), Vector3(0, 0, -1), v, 1)
				var load_ := int(rng.randf_range(0.15, 0.85) * 120.0)
				var react := int((0.0 if not how.begins_with("cue") else how.get_slice(" ", 1).to_float()) * 120.0)
				var at_any := int(rng.randf_range(0.1, 0.8) * 120.0)
				var turn_from := load_
				var release := -1
				var air := -1
				var said := false
				var done := ""
				for t in 900:
					var inp := SimInput.new()
					inp.pop = t < load_
					if what == "spin":
						inp.right = t >= load_ - 1 and (air < 0 or release < 0 or t < release) and (how == "held all the way" or how.begins_with("cue") or t < air + at_any or air < 0)
					else:
						inp.flip = t >= load_ + 4 and (release < 0 or t < release) and (how != "let go at some moment" or t < load_ + 4 + at_any)
					sim.tick(inp, DT)
					if sim.state == SkaterSim.S.AIR and air < 0:
						air = t
						if what == "spin" and release < 0 and how == "let go at some moment":
							release = air + at_any
					if sim.state == SkaterSim.S.AIR and release < 0 and how.begins_with("cue"):
						var c1: bool = what == "flip" and sim.flip_id != "" and sim.flip_held and H.call("catch_cue", sim.flip_phase, float(SkaterSim.FLIPS[sim.flip_id].dur), sim.flip_rate, true, sim.land_known, sim.land_t)
						var c2: bool = what == "spin" and H.call("spin_cue", H_psi(sim), sim.spin_v, sim.land_known, sim.land_t)
						if c1 or c2:
							release = t + react
							said = true
							cued += 1
					for e in sim.events:
						if e.e == "land":
							done = "land"
						elif e.e == "bail":
							done = String(e.get("why", "bail"))
					sim.events.clear()
					if done != "":
						break
				turned += absf(sim.spin_total)
				if done == "land":
					ok += 1
				elif done in ["Landed sideways", "Landed before the catch", "Board still turning"]:
					sideways += 1
				else:
					other += 1
			print("%s, %s: landed %d of %d; %s %d; other %d; the cue came %d times" % [what, how, ok, n, "sideways" if what == "spin" else "before the catch", sideways, other, cued])
	quit(0)


func H_psi(s: SkaterSim) -> float:
	var v := Vector3(s.vel.x, 0.0, s.vel.z)
	var f := Vector3(s.fwd.x, 0.0, s.fwd.z)
	return 0.0 if v.length() < 0.8 or f.length() < 0.1 else -rad_to_deg(v.signed_angle_to(f, Vector3.UP))
