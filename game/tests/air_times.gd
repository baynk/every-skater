extends SceneTree
## How long he is in the air, against what 9.81 gives for that height (Ryan: "he also seems to float in the air a little bit too long at times").
##   godot --headless --fixed-fps 60 --path game -s res://tests/air_times.gd -- [--tapes ABS,ABS] [--bots N --secs 45] [--show 20] [--json ABS]
## Every air of 0.2 s and more: seconds, height over where he left and over where he came down, the seconds a thrown body takes for these
## heights, and the least and most downward acceleration met on the way (9.81 means nothing holds him up and nothing pulls him down).

const DT := 1.0 / 120.0

var rows: Array = []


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
	var plays: Array = []
	for p in _arg("--tapes", "").split(",", false):
		plays.append(["tape", p])
	for i in int(_arg("--bots", "0")):
		plays.append(["bot", i])
	var secs := float(_arg("--secs", "45"))
	for pl: Array in plays:
		var sim := SkaterSim.new()
		sim.setup(WorldQuery.new(root.get_world_3d()), lv.edges)
		sim.water = lv.meta.get("water", [])
		var inp := SimInput.new()
		var buf := PackedByteArray()
		var nm := ""
		var n := int(secs * 120.0)
		var rng := RandomNumberGenerator.new()
		var plan := {}
		if pl[0] == "tape":
			var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(pl[1]))
			buf = Marshalls.base64_to_raw(d.tape)
			nm = String(pl[1]).get_file().get_basename()
			var at: Dictionary = d.at
			sim.reset(Vector3(at.pos[0], at.pos[1], at.pos[2]), Vector3(at.dir[0], at.dir[1], at.dir[2]), float(at.get("speed", 0.0)), int(at.get("seed", 1)))
			n = buf.size() / 3
		else:
			var sp: Dictionary = lv.meta.spawns[int(pl[1]) % lv.meta.spawns.size()]
			rng.seed = 4000 + int(pl[1]) * 31
			nm = "bot %d" % int(pl[1])
			sim.reset(Vector3(sp.pos[0], sp.pos[1], sp.pos[2]), Vector3(sp.dir[0], sp.dir[1], sp.dir[2]), 4.0, int(pl[1]) + 1)
		var air := {}
		var was := SkaterSim.S.RIDE
		var vy := 0.0
		for i in n:
			if pl[0] == "tape":
				Session.unpack(buf, 3 * i, inp)
			else:
				_wander(sim, inp, rng, plan)
			vy = sim.vel.y
			sim.tick(inp, DT)
			var land := {}
			for e in sim.events:
				if e.e == "land":
					land = e
			sim.events.clear()
			if sim.state == SkaterSim.S.AIR:
				if was != SkaterSim.S.AIR:
					air = {"run": nm, "tick": i, "kind": sim.takeoff_kind, "vert": sim.vert_air, "y0": sim.takeoff_pos.y, "vy": sim.vel.y, "sp": sim.vel.length(), "top": sim.pos.y, "n": 1, "g_lo": 99.0, "g_hi": -99.0, "off": 0, "at": sim.takeoff_pos, "lift": 0.0}
				else:
					air.n += 1
					air.top = maxf(air.top, sim.pos.y)
					var g := (vy - sim.vel.y) / DT
					air.g_lo = minf(air.g_lo, g)
					air.g_hi = maxf(air.g_hi, g)
					if absf(g - 9.81) > 0.6:
						air.off += 1
						air.lift += (9.81 - g) * DT
			elif was == SkaterSim.S.AIR and not air.is_empty():
				air.y1 = sim.pos.y
				air.end = SkaterSim.S.keys()[sim.state]
				air.t = air.n * DT
				air.flip = sim.flip_id
				var up := sqrt(2.0 * maxf(air.top - air.y0, 0.0) / 9.81)
				var down := sqrt(2.0 * maxf(air.top - air.y1, 0.0) / 9.81)
				# (one that leaves already going down, or comes down still going up, has no full half)
				if air.vy < 0.0:
					up = 0.0
					down = (-absf(air.vy) + sqrt(air.vy * air.vy + 2.0 * 9.81 * maxf(air.top - air.y1, 0.0))) / 9.81
				air.ball = up + down
				if air.t >= 0.2:
					rows.append(air)
				air = {}
			was = sim.state
			if sim.state == SkaterSim.S.BAIL and sim.bail_t > 1.2:
				sim.respawn()
				sim.events.clear()
	_tell()
	quit(0)


func _wander(sim: SkaterSim, inp: SimInput, rng: RandomNumberGenerator, plan: Dictionary) -> void:
	plan.t = float(plan.get("t", 0.0)) - DT
	if plan.t <= 0.0:
		plan.t = rng.randf_range(0.5, 1.6)
		plan.x = rng.randf_range(-0.7, 0.7) if rng.randf() < 0.6 else 0.0
		plan.pop = rng.randf_range(0.06, 0.6) if rng.randf() < 0.75 else 0.0
		plan.flip = rng.randf() < 0.4
		plan.grab = rng.randf() < 0.3
	inp.x = plan.x
	inp.push = true
	inp.pop = plan.pop > 0.0 and sim.state == SkaterSim.S.RIDE
	plan.pop -= DT
	inp.flip = plan.flip and sim.state == SkaterSim.S.AIR and sim.air_t < 0.1
	inp.grab = plan.grab and sim.state == SkaterSim.S.AIR and sim.air_t > 0.12
	inp.lock = sim.state == SkaterSim.S.AIR and sim.vel.y < 0.0 and not plan.grab


func _q(x: Array, f: float) -> float:
	if x.is_empty():
		return 0.0
	x.sort()
	return x[mini(x.size() - 1, int(f * x.size()))]


func _tell() -> void:
	var by := {}
	for r: Dictionary in rows:
		var drop: float = r.y0 - r.y1
		var k := "vert" if r.vert else ("pop, level" if r.kind == "pop" and absf(drop) < 0.25 else ("pop, down" if r.kind == "pop" and drop >= 0.25 else ("pop, up" if r.kind == "pop" else "rolled off / lip")))
		if not by.has(k):
			by[k] = {"t": [], "h": [], "over": [], "v": []}
		by[k].t.append(r.t)
		by[k].h.append(r.top - r.y0)
		by[k].over.append(r.t - r.ball)
		by[k].v.append(r.sp)
	print("%d airs of 0.2 s and more" % rows.size())
	for k in by:
		var b: Dictionary = by[k]
		print("  %-18s %4d   seconds p10 %.2f  middle %.2f  p90 %.2f  most %.2f   height over take-off middle %.2f p90 %.2f most %.2f   longer than a thrown body: middle %+.3f  p95 %+.3f  most %+.3f s   speed %.1f" % [k, b.t.size(), _q(b.t, 0.1), _q(b.t, 0.5), _q(b.t, 0.9), _q(b.t, 1.0), _q(b.h, 0.5), _q(b.h, 0.9), _q(b.h, 1.0), _q(b.over, 0.5), _q(b.over, 0.95), _q(b.over, 1.0), _q(b.v, 0.5)])
	var held: Array = rows.filter(func(r): return r.off > 0)
	print("  %d of them met another acceleration than 9.81 for a tick or more" % held.size())
	held.sort_custom(func(a, b): return absf(a.lift) > absf(b.lift))
	for r in held.slice(0, int(_arg("--show", "12"))):
		print("    %s tick %d (%.2f s) %s%s at (%.1f %.1f %.1f): %.2f s, thrown %.2f; acceleration %.1f to %.1f, %d ticks off, adds %+.2f m/s; ends %s" % [r.run, r.tick, r.tick * DT, r.kind, " vert" if r.vert else "", r.at.x, r.at.y, r.at.z, r.t, r.ball, r.g_lo, r.g_hi, r.off, r.lift, r.end])
	rows.sort_custom(func(a, b): return a.t > b.t)
	print("  longest:")
	for r in rows.slice(0, int(_arg("--show", "12"))):
		print("    %s tick %d (%.2f s) %s%s at (%.1f %.1f %.1f): %.2f s, thrown %.2f, up %.2f down %.2f, %.1f m/s, ends %s" % [r.run, r.tick, r.tick * DT, r.kind, " vert" if r.vert else "", r.at.x, r.at.y, r.at.z, r.t, r.ball, r.top - r.y0, r.top - r.y1, r.sp, r.end])
	var js := _arg("--json", "")
	if js != "":
		var fa := FileAccess.open(js, FileAccess.WRITE)
		fa.store_string(JSON.stringify(rows))
		fa.close()
