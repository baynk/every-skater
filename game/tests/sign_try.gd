extends SceneTree
## What the sign at an edge promised, and what came: a run is played up to a moment, then from there the keys that the sign says are pressed (the grind it names, with the help), and what the simulation makes of it is written.
## Why a grind was not the one that was named, or none at all. (The fresh player of round 5: "now is up, Space+L+S pressed exactly, 'Just missed'".)
##   godot --headless --fixed-fps 60 --path game -s res://tests/sign_try.gd -- --nosave --of ABS.json --at 2.22 --id 50 [--hold 0.19]

const Prompts := preload("res://src/ui/prompts.gd")
const Recipes := preload("res://src/ui/recipes.gd")
const Aim := preload("res://src/game/aim_help.gd")


func opt(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--" + k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var main: Node = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("save_scores", false)
	root.add_child(main)
	for i in 20000:
		if main.mode == "title":
			break
		await process_frame
	main.play_tape(opt("of", ""))
	main.tape_wait = 0.0
	var at := float(opt("at", "0"))
	while main.session.sim.time < at and not main.session.score.over:
		await physics_frame
	var sim: SkaterSim = main.session.sim
	var h: Hud = main.hud
	var P: int = int(h.prompts.say.get("poly", -1))
	print("at %.2f s: pos %s vel %s state %d, up %.2f; prompt %s %s; takes %s, why '%s', sign '%s'; edge ahead %s" % [sim.time, str(sim.pos.snapped(Vector3(0.01, 0.01, 0.01))), str(sim.vel.snapped(Vector3(0.1, 0.1, 0.1))), sim.state, sim.up.y, str(h.prompts.say.get("id", "")), str(h.prompts.say.get("parts", [])), str(h.prompts.takes), h.why_not.said, h.sign.word, str(h.prompts.say)])
	for h_ in [0.1, 0.3, 0.5]:
		for side_ in [-0.2, 0.0, 0.2]:
			var f := sim.vel
			f.y = 0.0
			var r2 := f.normalized().cross(Vector3.UP)
			var o: Vector3 = sim.pos + Vector3.UP * h_ + r2 * side_
			if sim.wq.ray(o, o + f.normalized() * f.length() * 0.35):
				print("  ahead at %.1f m up, %.1f aside: %.2f m, group %d, normal %s; the edge: poly %d group %s" % [h_, side_, (sim.wq.hit_pos - o).length(), sim.wq.hit_group, str(sim.wq.hit_n.snapped(Vector3(0.1, 0.1, 0.1))), P, str(sim.edges.polys[P].group if P >= 0 else -1)])
	for P2 in sim.edges.polys:
		var f2: Dictionary = Prompts.of(sim, P2.id, 1)
		var rel := Vector3(sim.pos.x - (f2.at as Vector3).x, 0.0, sim.pos.z - (f2.at as Vector3).z)
		if rel.length() < 1.4 and absf((f2.at as Vector3).y - sim.pos.y) < 1.0 and P2.kind != "coping":
			var cl := -sim.vel.dot(rel.normalized()) if rel.length() > 0.02 else 0.0
			print("  edge %d (%s, group %d): %.2f m beside him, closing %.2f m/s, %.2f s to it, %.2f up" % [P2.id, P2.kind, P2.group, rel.length(), cl, rel.length() / cl if cl > 0.2 else 9.0, (f2.at as Vector3).y - sim.pos.y])
	var here := sim.save()
	var side := int(h.prompts.say.get("side", 1))
	var keys: Array = Recipes.stick(opt("id", "50"), side) if opt("keys", "") == "" else Array(opt("keys", "").split(","))
	print("keys of '%s' on this side: %s" % [opt("id", ""), str(keys)])
	for hold_: String in opt("hold", "0.12,0.19,0.3").split(","):
		for press_first in [0.0, 0.1]:
			var s := SkaterSim.new()
			s.setup(sim.wq, sim.edges)
			s.water = sim.water
			s.restore(here)
			s.events.clear()
			var aim := Aim.new()
			aim.setup(s)
			var out := []
			for t in 360:
				var inp := SimInput.new()
				var secs := t / 120.0
				inp.pop = secs >= press_first and secs < press_first + float(hold_)
				inp.lock = secs >= press_first
				for k: String in keys:
					match k:
						"fwd": inp.y = 1.0
						"back": inp.y = -1.0
						"left": inp.x = -1.0
						"right": inp.x = 1.0
				if secs < press_first - 0.05:
					inp.x = 0.0
					inp.y = 0.0
				aim.hands(inp, false)
				s.tick(inp, 1.0 / 120.0)
				for e in s.events:
					if e.e in ["lock", "bail", "land", "brush", "bump", "missed", "pop", "grind_end", "aim"]:
						out.append("%.2f %s%s" % [secs, e.e, " " + str(e.get("type", e.get("why", e.get("kind", "")))) if e.e != "pop" else ""])
				s.events.clear()
				if out.any(func(x): return x.contains("lock") or x.contains("land") or x.contains("bail")):
					break
			print("  hold %s, first %.1f s later: %s" % [hold_, press_first, ", ".join(out)])
	quit(0)
