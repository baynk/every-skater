extends SceneTree
## From every start of the level with no hand on the stick: he rolls (and pushes) straight on by himself, and somewhere Space is let go and L is down.
##   godot --headless --fixed-fps 60 --path game -s res://tests/starts_try.gd -- [--only ID] [--secs 14] [--by X,Y,Z;X,Y,Z ...] [--turn DEG] [--json ABS]
## Told: which edges come along his way and how far beside it (m, at their height a jump reaches), in how many of the moments of letting Space go he is on one, and the first.
## LOCK with the pop or a fifth of a second after it; Space a tap, half or whole.

const DT := 1.0 / 120.0
var out: Array = []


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
	for s: Dictionary in lv.meta.spawns:
		if _arg("--only", "") != "" and s.id != _arg("--only", ""):
			continue
		for by: String in _arg("--by", "0,0,0").split(";"):
			var o: Dictionary = s.duplicate()
			var b := by.split(",")
			o.pos = [float(s.pos[0]) + float(b[0]), float(s.pos[1]) + float(b[1]), float(s.pos[2]) + float(b[2])]
			var d := Vector3(s.dir[0], s.dir[1], s.dir[2]).rotated(Vector3.UP, -deg_to_rad(float(_arg("--turn", "0"))))
			o.dir = [d.x, d.y, d.z]
			if by != "0,0,0":
				print("(moved by %s, turned by %s)" % [by, _arg("--turn", "0")])
			_start(sim, lv.edges, o)
	var f := _arg("--json", "")
	if f != "":
		var fa := FileAccess.open(f, FileAccess.WRITE)
		fa.store_string(JSON.stringify(out, " "))
		fa.close()
	quit()


func _start(sim: SkaterSim, es: EdgeSet, s: Dictionary) -> void:
	var p := Vector3(s.pos[0], s.pos[1], s.pos[2])
	var d := Vector3(s.dir[0], s.dir[1], s.dir[2]).normalized()
	sim.reset(p, d, float(s.get("speed", 4.6)))
	sim.events.clear()
	var inp := SimInput.new()
	# his way with nothing pressed, and what comes along it
	var saves: Array = []
	var way: Array = []
	var end := "14 s"
	var secs := float(_arg("--secs", "14"))
	for i in int(secs / DT):
		if i % 12 == 0 and i > 24 and sim.state == SkaterSim.S.RIDE:
			saves.append([i * DT, sim.save()])
		inp.clear()
		sim.tick(inp, DT)
		for e in sim.events:
			if e.e in ["bail", "stumble"]:
				end = "%s at %.1f s (%s)" % [e.e, i * DT, e.get("why", "")]
		sim.events.clear()
		way.append([sim.pos, sim.vel, sim.state])
		if sim.state == SkaterSim.S.BAIL or end != "14 s" or i > 360 and sim.vel.length() < 0.3:
			break
	var beside := {}
	for i in way.size():
		if i % 6 != 0 or way[i][2] != SkaterSim.S.RIDE:
			continue
		var q: Vector3 = way[i][0]
		var v: Vector3 = way[i][1]
		if v.length() < 1.0:
			continue
		for id in es.in_box(q - Vector3(1.6, 0.2, 1.6), q + Vector3(1.6, 1.2, 1.6)):
			var P := es.polys[es.seg_poly[id]]
			var a := es.seg_a[id]
			var b := es.seg_b[id]
			var f := EdgeSet.closest_t(a, b, q)
			if f < 0.0 or f > 1.0:
				continue
			var c := a.lerp(b, f)
			var t := (b - a).normalized()
			var flat := Vector3(v.x, 0, v.z).normalized()
			var ang := rad_to_deg(acos(clampf(absf(flat.dot(Vector3(t.x, 0, t.z).normalized())), 0.0, 1.0)))
			var h := c.y - q.y
			if ang > 35.0 or h < 0.1 or h > 0.85:
				continue
			var lat := Vector2(c.x - q.x, c.z - q.z).length()
			if not beside.has(P.id) or lat < float(beside[P.id][0]):
				beside[P.id] = [snappedf(lat, 0.01), snappedf(h, 0.01), snappedf(ang, 1.0), snappedf(i * DT, 0.1), P.name, P.kind]
	# letting Space go at every tenth of a second
	var n := 0
	var got := 0
	var first := {}
	var by := {}
	var how := {}
	var times: Array = []
	for k: Array in saves:
		for hold: float in [0.10, 0.22, 0.45]:
			for lag: float in [0.0, 0.20]:
				sim.restore(k[1])
				sim.events.clear()
				n += 1
				var popped := false
				for i in int((hold + 1.5) / DT):
					var t := i * DT
					inp.clear()
					inp.pop = t < hold
					inp.lock = t >= hold - 0.02 + lag
					sim.tick(inp, DT)
					var on := -1
					var off := ""
					for e in sim.events:
						if e.e == "lock":
							on = int(e.poly)
						elif e.e in ["bail"] or e.e == "land" and popped:
							off = e.e
						elif e.e == "pop":
							popped = true
					sim.events.clear()
					if on >= 0:
						got += 1
						var key := "%d %s" % [on, es.polys[on].name]
						by[key] = int(by.get(key, 0)) + 1
						var h := "Space %.2f s, L %+.2f" % [hold, lag]
						how[h] = int(how.get(h, 0)) + 1
						if not times.has(snappedf(float(k[0]), 0.1)):
							times.append(snappedf(float(k[0]), 0.1))
						if first.is_empty():
							first = {"t": snappedf(float(k[0]) + hold, 0.1), "edge": key, "hold": hold, "lag": lag}
						break
					if off != "":
						break
	var names: Array = beside.values()
	names.sort_custom(func(x, y): return x[3] < y[3])
	out.append({"id": s.id, "end": end, "n": n, "got": got, "first": first, "by": by, "beside": beside})
	print("%-24s rolls %s; on an edge in %d of %d tries, the first %s  %s" % [s.get("id", s.get("name", "")), end, got, n, first, by])
	if not times.is_empty():
		print("        from pressing Space at %s; %s" % [times, how])
	for b: Array in names.slice(0, 5):
		print("        %.1f s: %-22s %-7s %.2f m up, %.2f m beside his way, %d degrees to it" % [b[3], b[4], b[5], b[1], b[0], b[2]])
