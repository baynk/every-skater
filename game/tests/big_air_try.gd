extends SceneTree
## How big an air every coping of the level gives, and how fast the level lets him roll.
##   godot --headless --fixed-fps 60 --path game -s res://tests/big_air_try.gd -- [--json ABS] [--only NAME] [--roll]
## A coping: straight at it from its foot at so many m/s, POP held, let go at the lip: metres over it, seconds in the air, how he came down.
## --roll: from every start of the level, PUSH held, twelve ways: the fastest he gets in 12 s, and where.

const DT := 1.0 / 120.0
const SPEEDS := [7.4, 8.5, 9.5, 10.2, 10.8, 11.5]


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
	var wq := WorldQuery.new(root.get_world_3d())
	var sim := SkaterSim.new()
	sim.setup(wq, lv.edges)
	sim.water = lv.meta.get("water", [])
	var out := {"lips": [], "roll": []}
	if OS.get_cmdline_user_args().has("--roll"):
		_roll(sim, lv, out)
	else:
		_lips(sim, wq, lv, out)
	var f := _arg("--json", "")
	if f != "":
		var fa := FileAccess.open(f, FileAccess.WRITE)
		fa.store_string(JSON.stringify(out, " "))
		fa.close()
	quit(0)


func _foot(wq: WorldQuery, c: Vector3, o: Vector3) -> Vector3:
	for far: float in [6.5, 5.5, 4.5, 3.6, 3.0]:
		var p := c + o * far
		if wq.ray(p + Vector3.UP * 0.2, p - Vector3.UP * 4.5) and wq.hit_n.y > 0.98:
			var q := wq.hit_pos
			if not wq.ray(q + Vector3.UP * 0.8, Vector3(c.x, q.y + 0.8, c.z) + o * 1.2) and c.y - q.y > 1.0:
				return q
	return Vector3.INF


func _lips(sim: SkaterSim, wq: WorldQuery, lv: Level, out: Dictionary) -> void:
	var only := _arg("--only", "")
	var three := 0
	var n := 0
	print("%-28s %5s | metres over the coping (seconds in the air) from %s m/s at the foot" % ["coping", "rise", SPEEDS])
	for P in lv.edges.polys:
		if P.kind != "coping" or only != "" and not String(P.name).contains(only):
			continue
		var s: float = P.length * 0.5
		var c: Vector3 = lv.edges.at(P.id, s)[0]
		var o := P.out_at(s)
		var p := _foot(wq, c, o)
		if not p.is_finite():
			continue
		n += 1
		var row := {"poly": P.id, "name": P.name, "rise": snappedf(c.y - p.y, 0.01), "tries": []}
		var line := ""
		var big := false
		for v: float in SPEEDS:
			sim.reset(p, -o, v, 5)
			sim.push_rest = 99.0
			var inp := SimInput.new()
			var top := -9.0
			var air := 0.0
			var how := "on"
			var flew := false
			for i in int(4.0 / DT):
				var up_it: bool = sim.state == SkaterSim.S.RIDE and sim.vel.y > 0.3
				inp.pop = sim.state == SkaterSim.S.RIDE and not flew and (not up_it or sim.pos.y < c.y - 0.30)
				sim.tick(inp, DT)
				for e in sim.events:
					if e.e == "bail":
						how = e.why
					elif e.e == "stumble":
						how = "stumbled: " + String(e.why)
				sim.events.clear()
				if sim.state == SkaterSim.S.AIR:
					flew = true
					air += DT
					top = maxf(top, sim.pos.y - c.y)
				elif flew:
					if how == "on":
						how = "back" if sim.pos.y < c.y - 0.1 else "deck"
					break
			row.tries.append({"v": v, "m": snappedf(top, 0.01), "s": snappedf(air, 0.01), "how": how})
			line += "  %s" % ("-" if not flew else "%.2f (%.2f)%s" % [top, air, "" if how == "back" else " " + how.left(14)])
			big = big or flew and top >= 3.0 and how == "back"
		three += int(big)
		out.lips.append(row)
		print("%3d %-24s %5.2f |%s" % [P.id, P.name, row.rise, line])
	print("%d copings, 3 m and more and back on the wall at %d" % [n, three])


func _roll(sim: SkaterSim, lv: Level, out: Dictionary) -> void:
	for s: Dictionary in lv.meta.get("spawns", []):
		var best := {"v": 0.0}
		for k in 12:
			var d := Vector3(sin(TAU * k / 12.0), 0, -cos(TAU * k / 12.0))
			sim.reset(Vector3(s.pos[0], s.pos[1], s.pos[2]), d, 4.6, 3)
			var inp := SimInput.new()
			inp.push = true
			inp.y = 1.0
			for i in int(12.0 / DT):
				sim.tick(inp, DT)
				sim.events.clear()
				if sim.state == SkaterSim.S.BAIL:
					break
				if sim.state == SkaterSim.S.RIDE and sim.vel.length() > best.v:
					best = {"v": snappedf(sim.vel.length(), 0.01), "at": [snappedf(sim.pos.x, 0.1), snappedf(sim.pos.y, 0.1), snappedf(sim.pos.z, 0.1)], "way": k * 30, "t": snappedf(i * DT, 0.1)}
		best["start"] = s.id
		out.roll.append(best)
		print("%-26s %5.2f m/s after %4.1f s at %s, heading %d" % [s.id, best.v, best.get("t", 0.0), best.get("at", []), best.get("way", 0)])
