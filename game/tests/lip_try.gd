extends SceneTree
## Every coping of the level, from how a skater does it: straight up it with LOCK held, popped at the lip with LOCK, and dropped in from its deck.
##   godot --headless --fixed-fps 60 --path game -s res://tests/lip_try.gd -- [--json ABS] [--only NAME] [--points 2]
## A row is a coping: how many tries got to it at a speed a person can take up (4.6 m/s at the lip), how many of them stood on it or ground it.

const DT := 1.0 / 120.0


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
	var only := _arg("--only", "")
	var pts := int(_arg("--points", "2"))
	var rows: Array = []
	var all := {"held": [0, 0], "popped": [0, 0], "drop": [0, 0]}
	for P in lv.edges.polys:
		if P.kind != "coping" or only != "" and not String(P.name).contains(only):
			continue
		var row := {"poly": P.id, "name": P.name, "length": snappedf(P.length, 0.1), "held": [0, 0], "popped": [0, 0], "drop": [0, 0], "bad": {}}
		for k in pts:
			var s := P.length * (k + 0.5) / pts
			var c: Vector3 = lv.edges.at(P.id, s)[0]
			var out := P.out_at(s)
			_up_it(sim, wq, c, out, row)
			_down_it(sim, wq, c, out, row)
		for w: String in ["held", "popped", "drop"]:
			for i in 2:
				all[w][i] += int(row[w][i])
		rows.append(row)
		print("%3d %-26s %5.1f m  held %d of %d  popped %d of %d  drop-in %d of %d  %s" % [P.id, P.name, P.length, row.held[0], row.held[1], row.popped[0], row.popped[1], row.drop[0], row.drop[1], row.bad])
	print(all)
	var f := _arg("--json", "")
	if f != "":
		var fa := FileAccess.open(f, FileAccess.WRITE)
		fa.store_string(JSON.stringify({"all": all, "rows": rows}, " "))
		fa.close()
	quit(0)


func _go(sim: SkaterSim, p: Vector3, d: Vector3, sp: float, secs: float, script: Array) -> Dictionary:
	sim.reset(p, d, sp, 3)
	sim.push_rest = 99.0
	var inp := SimInput.new()
	var r := {"lock": null, "drop": false, "bail": "", "stumble": "", "top": -99.0, "t_top": 0.0, "air": 0.0, "missed": ""}
	var k := 0
	for i in int(secs / DT):
		while k < script.size() and float(script[k][0]) <= i * DT:
			inp.set(script[k][1], script[k][2])
			k += 1
		sim.tick(inp, DT)
		if sim.state == SkaterSim.S.AIR:
			r.air += DT
		if sim.pos.y > float(r.top):
			r.top = sim.pos.y
		for e in sim.events:
			match e.e:
				"lock":
					if r.lock == null: r.lock = e
				"drop_in":
					r.drop = true
				"bail":
					if r.bail == "": r.bail = e.why
				"stumble":
					if r.stumble == "": r.stumble = e.why
				"missed":
					r.missed = e.why
		sim.events.clear()
		if r.lock != null or r.bail != "":
			break
	return r


## Level ground to roll at the wall from: out from it, five metres or less.
func _foot(wq: WorldQuery, c: Vector3, out: Vector3) -> Vector3:
	for far: float in [5.5, 4.5, 3.6, 3.0]:
		var p := c + out * far
		if wq.ray(p + Vector3.UP * 0.2, p - Vector3.UP * 4.0) and wq.hit_n.y > 0.98:
			var q := wq.hit_pos
			# nothing stands between
			if not wq.ray(q + Vector3.UP * 0.8, Vector3(c.x, q.y + 0.8, c.z) + out * 1.2) and c.y - q.y > 0.8:
				return q
	return Vector3.INF


func _up_it(sim: SkaterSim, wq: WorldQuery, c: Vector3, out: Vector3, row: Dictionary) -> void:
	var p := _foot(wq, c, out)
	if not p.is_finite():
		row.bad["no run-up"] = int(row.bad.get("no run-up", 0)) + 1
		return
	var rise := c.y - p.y
	for more: float in [0.5, 1.1, 1.8, 2.6]:
		# (so fast that this much is left at the lip, but for what rolling costs)
		var sp := sqrt(2.0 * 9.81 * rise + more * more) + 0.35
		if sp > 9.0:
			continue
		# when is he there?
		sim.reset(p, -out, sp, 3)
		sim.push_rest = 99.0
		var t_lip := -1.0
		var v_lip := 0.0
		var inp := SimInput.new()
		for i in 300:
			sim.tick(inp, DT)
			sim.events.clear()
			if sim.pos.y > c.y - 0.08:
				t_lip = sim.time
				v_lip = sim.vel.length()
				break
			if sim.state == SkaterSim.S.BAIL:
				break
		if t_lip < 0.0 or v_lip > 4.6:
			continue
		for way: String in ["held", "popped"]:
			if way == "popped" and v_lip > 2.6:
				continue
			var sc: Array = [[t_lip - 0.5, "lock", true]] if way == "held" else [[t_lip - 0.45, "pop", true], [t_lip - 0.06, "pop", false], [t_lip - 0.06, "lock", true]]
			var r := _go(sim, p, -out, sp, t_lip + 1.5, sc)
			if way == "popped" and r.lock == null and r.missed == "fast":
				continue
			row[way][1] += 1
			if r.lock != null and r.bail == "":
				row[way][0] += 1
			else:
				var key := "%s %.1f m/s (%.1f at the lip): %s%s %s" % [way, sp, v_lip, r.bail, r.stumble, r.missed]
				row.bad[key] = int(row.bad.get(key, 0)) + 1


func _down_it(sim: SkaterSim, wq: WorldQuery, c: Vector3, out: Vector3, row: Dictionary) -> void:
	var p := c - out * 1.1
	if not wq.ray(p + Vector3.UP * 0.4, p - Vector3.UP * 0.4) or wq.hit_n.y < 0.98 or absf(wq.hit_pos.y - c.y) > 0.12:
		return
	p = wq.hit_pos
	if wq.ray(p + Vector3.UP * 0.5, c + out * 0.4 + Vector3.UP * 0.5):
		return
	for sp: float in [1.2, 2.0, 2.8]:
		var r := _go(sim, p, out, sp, 2.2, [])
		row.drop[1] += 1
		if r.drop and r.bail == "" and r.air < 0.15:
			row.drop[0] += 1
		else:
			var key := "drop %.1f m/s: %s%s %s air %.2f" % [sp, r.bail, r.stumble, "" if r.drop else "no drop-in", r.air]
			row.bad[key] = int(row.bad.get(key, 0)) + 1
