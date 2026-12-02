extends SceneTree
## "now" (aim_help.would_take): what then comes? Rolling up to and along the edges of the level on all sorts of slants, nothing pressed; at every third tick at which it says yes, from there: Space and L
## pressed and held for 0.25 s (or 0.12 s, or already crouched with L and let go now), Space let go, L held: is he on an edge within a second?
##   godot --headless --path game -s res://tests/now_true.gd -- [--n 600] [--seed 1] [--secs 120] [--aim FILE.gd]
## And how long it says yes at a stretch, and how often it goes and comes again.
const DT := 1.0 / 120.0
const KINDS := ["ledge", "rail", "hubba", "pipe"]
var sim: SkaterSim
var lv: Level
var layer: GDScript = null


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--" + k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _new() -> RefCounted:
	var a: RefCounted = layer.new() if layer != null else AimHelp.new()
	a.call("setup", sim)
	return a


func _run() -> void:
	await process_frame
	lv = Level.new()
	lv.auto_load = false
	lv.visuals = false
	root.add_child(lv)
	lv.load_level()
	await physics_frame
	await physics_frame
	sim = SkaterSim.new()
	sim.setup(WorldQuery.new(root.get_world_3d()), lv.edges)
	sim.water = lv.meta.get("water", [])
	if _arg("aim", "") != "":
		layer = GDScript.new()
		layer.source_code = FileAccess.get_file_as_string(_arg("aim", ""))
		layer.reload()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_arg("seed", "1"))
	var t0 := Time.get_ticks_msec()
	var most := float(_arg("secs", "120")) * 1000.0
	var polys := lv.edges.polys.filter(func(p): return p.kind in KINDS and p.length > 3.0)
	var n := {"approaches": 0, "with now": 0, "asked": 0, "yes": 0}
	var got := {"0.25 s": [0, 0], "0.12 s": [0, 0], "let go": [0, 0], "fell": 0}
	var stretches := []
	var shown := 0
	var cost := []
	var blinks := 0
	var last_no := -99
	var by := {}
	var kinds := {}
	var lasts := {"yes": 0, "yes and still yes 0.25 s on": 0}
	while int(n.approaches) < int(_arg("n", "600")) and Time.get_ticks_msec() - t0 < most:
		var P: EdgeSet.Poly = polys[rng.randi() % polys.size()]
		var e: Array = lv.edges.at(P.id, P.length * rng.randf_range(0.25, 0.75))
		var tan := Vector3(e[1].x, 0, e[1].z).normalized() * (1.0 if rng.randf() < 0.5 else -1.0)
		var out := tan.cross(Vector3.UP) * (1.0 if rng.randf() < 0.5 else -1.0)
		var a := deg_to_rad(rng.randf_range(-12.0, 50.0))
		var d := (tan * cos(a) - out * sin(a)).normalized()
		var v := rng.randf_range(2.0, 7.5)
		var p: Vector3 = (e[0] as Vector3) + out * rng.randf_range(0.3, 1.6) - d * v * rng.randf_range(0.2, 0.9)
		if not sim.wq.ray(p + Vector3.UP * 1.2, p - Vector3.UP * 1.6) or sim.wq.hit_n.y < 0.985: continue
		sim.reset(sim.wq.hit_pos, d, v, 3)
		sim.events.clear()
		n.approaches += 1
		var aim := _new()
		var was := false
		var run := 0
		last_no = -99
		var any := false
		var said := []
		for i in 240:
			sim.push_rest = 9.0
			var inp := SimInput.new()
			if i % 3 == 0 and sim.state == SkaterSim.S.RIDE:
				n.asked += 1
				var us := Time.get_ticks_usec()
				var said_: Dictionary = aim.call("would_take")
				if i % 3 == 0: cost.append(Time.get_ticks_usec() - us)
				var yes: bool = not said_.is_empty()
				said.append(yes)
				if yes:
					any = true
					n.yes += 1
					run += 1
					if i % 9 == 0:
						var here := sim.save()
						for k: Array in [["0.25 s", 30, 0], ["0.12 s", 14, 0], ["let go", 0, 40]]:
							var r := _jump(here, int(k[1]), int(k[2]))
							got[k[0]][0] += 1
							got[k[0]][1] += int(r.lock)
							if k[0] == "0.25 s":
								got.fell += int(r.fell)
								var ki: String = "%s, %s, %s, %s" % ["steered" if said_.get("steered", false) else "straight", lv.edges.polys[said_.poly].kind, "under 3.5 m/s" if v < 3.5 else ("under 5.5" if v < 5.5 else "faster"), "along" if absf(rad_to_deg(a)) < 12.0 else ("under 25" if rad_to_deg(a) < 25.0 else "steeper")]
								if not kinds.has(ki): kinds[ki] = [0, 0, {}]
								kinds[ki][0] += 1
								kinds[ki][1] += int(r.lock)
								if not r.lock: kinds[ki][2][r.why] = int(kinds[ki][2].get(r.why, 0)) + 1
								if not r.lock:
									by[r.why] = int(by.get(r.why, 0)) + 1
									if shown < int(_arg("show", "0")) and (_arg("only", "") == "" or ki.begins_with(_arg("only", "")) and shown < i + 200):
										shown += 1
										var P2: EdgeSet.Poly = lv.edges.polys[said_.poly]
										sim.restore(here)
										print("    %s: %s of %s, %.0f degrees, %.1f m/s, ground %.3f, edge %.2f up; said: t %.2f, side %d; %s" % [r.why, P2.kind, lv.group_name(P2.group), rad_to_deg(a), v, sim.up.y, said_.h, said_.t, said_.side, str(r.ev).left(330)])
						sim.restore(here)
				elif was:
					stretches.append(run * 3 * DT)
					run = 0
					last_no = i
				if yes and not was and i - last_no < 24 and last_no >= 0: blinks += 1
				was = yes
			sim.tick(inp, DT)
			sim.events.clear()
			if sim.state != SkaterSim.S.RIDE: break
		for i in said.size():
			if said[i]:
				lasts.yes += 1
				lasts["yes and still yes 0.25 s on"] += int(i + 10 < said.size() and said[i + 10])
		if run > 0: stretches.append(run * 3 * DT)
		n["with now"] += int(any)
	stretches.sort()
	cost.sort()
	print("  a question: middle %.3f ms, 99 %% %.3f, most %.3f; blinks (yes, no, yes within 0.2 s): %d" % [cost[cost.size() / 2] / 1000.0, cost[int(cost.size() * 0.99)] / 1000.0, cost[-1] / 1000.0, blinks])
	print("%s" % n)
	for k: String in ["0.25 s", "0.12 s", "let go"]: print("  said yes; Space %s: on an edge %d of %d (%.1f %%)" % [{"0.25 s": "and L held 0.25 s, let go", "0.12 s": "and L held 0.12 s, let go", "let go": "already held 0.33 s, L too, let go now"}[k], got[k][1], got[k][0], 100.0 * got[k][1] / maxf(1, got[k][0])])
	print("  fell (0.25 s): %d; not on an edge: %s" % [got.fell, by])
	if _arg("kinds", "0") == "1":
		var ks := kinds.keys()
		ks.sort()
		for k: String in ks: print("    %s: %d of %d %s" % [k, kinds[k][1], kinds[k][0], kinds[k][2]])
	if stretches.size() > 0: print("  a stretch of it: middle %.2f s, shortest tenth %.2f; %d stretches; still yes a quarter of a second on: %.0f %%" % [stretches[stretches.size() / 2], stretches[stretches.size() / 10], stretches.size(), 100.0 * lasts["yes and still yes 0.25 s on"] / maxf(1, lasts.yes)])
	quit(0)


## From there: Space down (for `before` ticks already, L too), held `hold` ticks, let go; L held.
func _jump(here: Array, hold: int, before: int) -> Dictionary:
	sim.restore(here)
	sim.events.clear()
	var aim := _new()
	var r := {"lock": false, "fell": false, "why": "nothing", "ev": []}
	if before > 0:
		# (as if he had been crouched for so long: the crouch is put on him, the way is the same)
		sim.loading = true
		sim.load_t = before * DT
	for i in 230:
		sim.push_rest = 9.0
		var inp := SimInput.new()
		inp.pop = i < hold
		inp.lock = true
		aim.call("hands", inp, false)
		sim.tick(inp, DT)
		for e in sim.events:
			if e.e in ["pop", "aim", "land", "missed", "lock", "manual", "clip", "brush", "bump", "hop", "no_pop"]: r.ev.append("%d %s %s" % [i, e.e, e.get("off", "")])
			if e.e == "lock": r.lock = true
			if e.e == "bail":
				r.fell = true
				r.why = "fell: " + String(e.why)
			if e.e == "missed": r.why = "missed: " + String(e.why)
			if e.e == "manual" and r.why == "nothing": r.why = "a manual"
			if e.e == "land" and r.why == "nothing": r.why = "came down beside it"
		sim.events.clear()
		if r.lock or r.fell: break
	return r
