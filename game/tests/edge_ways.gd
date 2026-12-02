extends SceneTree
## Every edge of the level, from the ground beside it as a skater comes to it: along it with LOCK at the pop or a fifth of a second after it,
## leaning to it from further away, at 15 and 30 degrees; and once on it, popped along it with LOCK held.
##   godot --headless --fixed-fps 60 --path game -s res://tests/edge_ways.gd -- [--json ABS] [--points 1]
## A way counts where there is level ground to come from and nothing in the way. Also how much faster to the side than he came the drawn board
## went after a lock, at most (m/s).

const DT := 1.0 / 120.0
const SP := 5.2
var by := {}
var worst := 0.0
var worst_at := ""
var unasked := 0.0
var unasked_at := ""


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
	var pts := int(_arg("--points", "1"))
	var rows: Array = []
	var none := 0
	for P in lv.edges.polys:
		if P.kind == "coping" or P.length < 1.2:
			continue
		var row := {"poly": P.id, "name": P.name, "kind": P.kind, "n": 0, "got": 0, "bad": []}
		for k in pts:
			var s := P.length * (0.35 if pts == 1 else (k + 0.5) / pts)
			_at(sim, wq, lv.edges, P, s, row)
		if row.n == 0:
			none += 1
		rows.append(row)
	var keys := by.keys()
	keys.sort()
	var n := 0
	var g := 0
	for k in keys:
		print("%-44s %4d of %4d  %5.1f %%" % [k, by[k][1], by[k][0], 100.0 * by[k][1] / by[k][0]])
		n += by[k][0]
		g += by[k][1]
	var ws: Array = rows.filter(func(r): return r.got < r.n)
	ws.sort_custom(func(x, y): return float(x.got) / x.n < float(y.got) / y.n)
	for r: Dictionary in ws.slice(0, 14):
		print("   %3d %-8s %-24s %d of %d  %s" % [r.poly, r.kind, r.name, r.got, r.n, str(r.bad).left(150)])
	var most := 0.0
	var over := 0
	var types := {}
	for r: Dictionary in rows:
		most = maxf(most, float(r.get("moved", 0.0)))
		over += int(float(r.get("moved", 0.0)) > 0.12)
		for t: String in r.get("types", {}):
			types[t] = int(types.get(t, 0)) + int(r.types[t])
	print("what a lock moved to the side: at most %.3f m; edges with more than 0.12 m: %d; grinds %s; with no stick towards it, flight and all, at most %.3f m (%s)" % [most, over, types, unasked, unasked_at])
	print("all %d of %d; edges with no way to come from: %d; faster to the side than he came at most %.2f m/s (%s)" % [g, n, none, worst, worst_at])
	var f := _arg("--json", "")
	if f != "":
		var fa := FileAccess.open(f, FileAccess.WRITE)
		fa.store_string(JSON.stringify({"by": by, "rows": rows, "worst": worst}, " "))
		fa.close()
	quit(0)


func _at(sim: SkaterSim, wq: WorldQuery, edges: EdgeSet, P: EdgeSet.Poly, s: float, row: Dictionary) -> void:
	var q := edges.at(P.id, s)
	var c: Vector3 = q[0]
	var t: Vector3 = q[1]
	if absf(t.y) > 0.12:
		return                       # (hubbas and handrails are come to from above)
	t.y = 0.0
	t = t.normalized()
	var outs: Array = [P.out_at(s)] if P.out_at(s) != Vector3.ZERO else [t.cross(Vector3.UP), -t.cross(Vector3.UP)]
	for out: Vector3 in outs:
		for dir: float in [1.0, -1.0]:
			var d := t * dir
			var T := 0.44                # from the pop to the edge's height again, near enough
			for way: Array in [["along it, 0.25 m, leaning to it", 0.25, 0.0, 0.0, 1.0], ["along it, 0.40 m, leaning to it", 0.40, 0.0, 0.0, 1.0], ["along it, 0.55 m, leaning to it", 0.55, 0.0, 0.0, 1.0],
					["along it, 0.25 m, leaning to it, LOCK 0.2 s after", 0.25, 0.0, 0.2, 1.0],
					["at 15 degrees, LOCK with the pop", 0.0, 15.0, 0.0, 0.0], ["at 30 degrees, LOCK with the pop", 0.0, 30.0, 0.0, 0.0], ["at 15 degrees, LOCK 0.2 s after", 0.0, 15.0, 0.2, 0.0]]:
				var a := deg_to_rad(float(way[2]))
				var v := (d * cos(a) - out * sin(a)).normalized()
				# where he pops, and half a second's way back from there
				var pop := c + out * float(way[1]) - v * SP * T
				var from := pop - v * SP * 0.45
				if not wq.ray(from + Vector3.UP * 0.5, from - Vector3.UP * 1.6) or wq.hit_n.y < 0.985:
					continue
				from = wq.hit_pos
				var h := c.y - from.y
				if h < 0.10 or h > 0.75:
					continue
				# level all the way to the pop, and nothing in the way of him
				var ok := true
				for f: float in [0.35, 0.7, 1.0]:
					var g := from.lerp(Vector3(pop.x, from.y, pop.z), f)
					if not wq.ray(g + Vector3.UP * 0.3, g - Vector3.UP * 0.3) or absf(wq.hit_pos.y - from.y) > 0.02:
						ok = false
				var u := Vector3(c.x, from.y, c.z) + out * maxf(float(way[1]), 0.25)
				if not ok or wq.ray(from + Vector3.UP * 0.9, Vector3(u.x, from.y + 0.9, u.z)) or wq.ray(from + Vector3.UP * 0.3 , Vector3(pop.x, from.y + 0.3, pop.z)) or wq.ray(from + out * 0.25 + Vector3.UP * 0.9, u + out * 0.25 + Vector3.UP * 0.9):
					continue
				_play(sim, P, from, v, way, out, row)


func _play(sim: SkaterSim, P: EdgeSet.Poly, from: Vector3, v: Vector3, way: Array, out: Vector3, row: Dictionary) -> void:
	sim.reset(from, v, SP, 3)
	sim.push_rest = 99.0
	var inp := SimInput.new()
	var side := v.cross(Vector3.UP)
	var to := -signf(side.dot(out))
	var got := false
	var why := ""
	var t_lock := -1.0
	var again := ""
	var v_side := 0.0
	var room := 0.0
	var o := out
	var flew: Array = []
	for i in 260:
		var tm := i * DT
		inp.pop = tm >= 0.10 and tm < 0.43 or t_lock > 0.0 and tm > t_lock + 0.25 and tm < t_lock + 0.45
		inp.lock = tm >= 0.43 + float(way[3])
		inp.x = -to * -1.0 * float(way[4]) if tm >= 0.40 and tm < 0.75 else 0.0
		if sim.state == SkaterSim.S.AIR and flew.is_empty():
			flew = [sim.pos, sim.vel, sim.time]
		var e0 := (sim.pos + sim.snap_off)
		var v0 := sim.vel
		var p0 := sim.pos
		sim.tick(inp, DT)
		for e in sim.events:
			match e.e:
				"lock":
					if not got:
						got = true
						t_lock = tm
						o = sim.fwd.cross(Vector3.UP).normalized()
						v_side = absf(v0.dot(o))
						var mv := absf((sim.board_mid() - (p0 + v0 * DT)).dot(o))
						row["moved"] = maxf(float(row.get("moved", 0.0)), mv)
						if float(way[4]) == 0.0 and not flew.is_empty():
							var all_ := absf((sim.board_mid() - (flew[0] as Vector3) - (flew[1] as Vector3) * (sim.time - float(flew[2]))).dot(o))
							if all_ > unasked:
								unasked = all_
								unasked_at = "%s %s" % [P.name, way[0]]
						row["types"] = row.get("types", {})
						row.types[e.type] = int(row.types.get(e.type, 0)) + 1
						why = "other" if int(e.poly) != P.id else ""
					elif again == "popped":
						again = "taken"
				"grind_end":
					if got and again == "":
						again = "popped" if e.why == "pop" else e.why
						var G := sim.edges.polys[int(e.poly)]
						room = 99.0 if G.closed else (G.length - sim.grind_s if sim.grind_dir > 0 else sim.grind_s)
				"land":
					if not got:
						why = "landed"
				"bail", "stumble":
					if not got or again == "popped":
						why = e.why
		sim.events.clear()
		if got and tm - t_lock < 0.2:
			var fast := absf((sim.pos + sim.snap_off - e0).dot(o)) / DT - v_side
			if fast > worst and P.kind != "rail" or fast > worst:
				worst = fast
				worst_at = "%s %s" % [P.name, way[0]]
		if why != "" and why != "other" and not got or got and tm > t_lock + 1.4:
			break
	_note(way[0], got, row)
	if not got:
		row.bad.append([way[0], why])
	elif again in ["popped", "taken"] and room > 3.6:
		_note("popped along it with LOCK (3.6 m of it left)", again == "taken", row)


func _note(key: String, ok: bool, row: Dictionary) -> void:
	if not by.has(key):
		by[key] = [0, 0]
	by[key][0] += 1
	by[key][1] += int(ok)
	row.n += 1
	row.got += int(ok)
