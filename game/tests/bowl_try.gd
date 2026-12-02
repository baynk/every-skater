extends SceneTree
## What a beginner gets out of a bowl of the level (the critic of round 2: "bowls that look so good give half a metre of air", "Pit Two … 30 s without coming out").
##   godot --headless --fixed-fps 60 --path game -s res://tests/bowl_try.gd -- [--only NAME] [--no-drop] [--no-w] [--when]
## drop: over every coping of the level with a floor behind it and a wall under it, straight in at 4.5 m/s from its deck; POP held in the bowl, let go at the lip, nothing
##   else: metres over the coping he leaves by, three airs in a row.
## w: from rest on the floor before it, W held: how many walls until he rolls on its deck.
## when: the same as drop, POP let go so many frames (of 60) before (-) or after the lip.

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
	var args := OS.get_cmdline_user_args()
	var only := _arg("--only", "")
	var good := 0
	var tried := 0
	var out3 := 0
	var tried_w := 0
	var by_when := {}
	for P in lv.edges.polys:
		if P.kind != "coping" or P.length < 2.5 or only != "" and not String(P.name).contains(only):
			continue
		var s: float = P.length * 0.5
		var c: Vector3 = lv.edges.at(P.id, s)[0]
		var o := P.out_at(s)
		if o.length() < 0.5:
			continue
		var foot := _floor(wq, c, o)
		if not foot.is_finite():
			continue
		var deck := Vector3.INF
		if wq.ray(c - o * 1.4 + Vector3.UP * 0.5, c - o * 1.4 - Vector3.UP * 0.5) and wq.hit_n.y > 0.97 and absf(wq.hit_pos.y - c.y) < 0.12:
			deck = wq.hit_pos
		var line := "%3d %-24s rise %.2f" % [P.id, P.name, c.y - foot.y]
		if not args.has("--no-drop") and deck.is_finite():
			var r := _drop(sim, lv, deck, o, 0)
			tried += 1
			good += int(r.airs.size() >= 3 and float(r.airs.slice(0, 3).min()) >= 1.5)
			line += " | rim: %s %s" % [r.airs, r.how]
		if args.has("--when") and deck.is_finite():
			for f: int in [-14, -10, -8, -6, -4, -2, 0, 2, 4, 6, 8]:
				var r := _drop(sim, lv, deck, o, f)
				if not by_when.has(f):
					by_when[f] = [0, 0, 0, []]
				by_when[f][0] += 1
				by_when[f][1] += int(not r.airs.is_empty() and float(r.airs[0]) > 0.35)
				by_when[f][2] += int(r.how.begins_with("fell"))
				if not r.airs.is_empty():
					by_when[f][3].append(r.airs[0])
		if not args.has("--no-w") and (deck.is_finite()):
			var r := _w(sim, foot, o, c)
			tried_w += 1
			out3 += int(r.out and r.walls <= 3)
			line += " | W: %s after %d walls, %.1f s%s" % ["out" if r.out else "not out", r.walls, r.t, r.how]
		print(line)
	print("three airs of 1.5 m: %d of %d; out by W within three walls: %d of %d" % [good, tried, out3, tried_w])
	for f: int in by_when:
		var q: Array = by_when[f][3]
		q.sort()
		print("POP let go %+3d frames of the lip: an air at %d of %d, falls %d, middle height %.2f" % [f, by_when[f][1], by_when[f][0], by_when[f][2], q[q.size() / 2] if not q.is_empty() else 0.0])
	quit(0)


static func _floor(wq: WorldQuery, c: Vector3, o: Vector3) -> Vector3:
	for far: float in [6.0, 5.0, 4.2, 3.6, 3.0, 2.4]:
		var p := c + o * far
		if wq.ray(p + Vector3.UP * 0.2, p - Vector3.UP * 4.5) and wq.hit_n.y > 0.98 and c.y - wq.hit_pos.y > 1.0:
			return wq.hit_pos
	return Vector3.INF


## The lip over him on a wall he goes up: seconds until he is there (9: none).
static func _to_lip(sim: SkaterSim) -> float:
	if sim.state != SkaterSim.S.RIDE or sim.vel.y < 0.4 or sim.up.y > 0.85:
		return 9.0
	var h := Vector3(-sim.up.x, 0, -sim.up.z).normalized()
	var best := 9.0
	for id in sim.edges.in_box(sim.pos - Vector3(0.8, 0.2, 0.8), sim.pos + Vector3(0.8, 2.5, 0.8)):
		var P := sim.edges.polys[sim.edges.seg_poly[id]]
		if P.kind != "coping":
			continue
		var f := clampf(EdgeSet.closest_t(sim.edges.seg_a[id], sim.edges.seg_b[id], Vector3(sim.pos.x, sim.edges.seg_a[id].y, sim.pos.z)), 0.0, 1.0)
		var c := (sim.edges.seg_a[id] as Vector3).lerp(sim.edges.seg_b[id], f)
		var d := c - sim.pos
		if Vector2(d.x, d.z).length() < 0.9 and d.y > -0.05 and d.dot(h) > -0.2:
			best = minf(best, d.y / sim.vel.y)
	return best


static func _drop(sim: SkaterSim, lv: Level, deck: Vector3, o: Vector3, off: int) -> Dictionary:
	sim.reset(deck, o, 4.5, 5)
	sim.push_rest = 99.0
	var inp := SimInput.new()
	var airs: Array = []
	var how := ""
	var lip := deck.y
	var top := 0.0
	var air := 0.0
	var due := -1.0
	var was_lip := false
	for i in int(16.0 / DT):
		if i % 2 == 0:
			var in_bowl: bool = sim.pos.y < deck.y - 0.15
			var t := _to_lip(sim)
			if sim.state == SkaterSim.S.RIDE and in_bowl:
				if off <= 0:
					inp.pop = t > -off / 60.0 + 0.025
				else:
					inp.pop = true
				if t < 0.025 and due < 0.0:
					due = sim.time + off / 60.0
			elif sim.state == SkaterSim.S.AIR:
				inp.pop = inp.pop and off > 0 and due >= 0.0 and sim.time < due
			if due >= 0.0 and sim.time >= due + 0.3:
				due = -1.0
		sim.tick(inp, DT)
		for e in sim.events:
			if e.e == "bail":
				how = "fell: " + String(e.why)
			elif e.e == "stumble" and how == "":
				how = "stumbled: " + String(e.why)
		sim.events.clear()
		if sim.state == SkaterSim.S.BAIL:
			break
		if sim.state == SkaterSim.S.AIR:
			if air == 0.0:
				var e := sim._coping_at(sim.pos, 1.2, 1.5)
				lip = e.c.y if not e.is_empty() else 99.0
				top = -9.0
			air += DT
			top = maxf(top, sim.pos.y - lip)
		else:
			# (over the coping on the way in is none)
			if air > 0.10 and i > 60 and lip < 90.0 and (top > 0.08 or not airs.is_empty()):
				airs.append(snappedf(top, 0.01))
				if sim.pos.y > lip - 0.1:
					how = "on the deck"
					break
			air = 0.0
		if airs.size() >= 3:
			break
	return {"airs": airs, "how": how}


static func _w(sim: SkaterSim, foot: Vector3, o: Vector3, c: Vector3) -> Dictionary:
	sim.reset(foot, -o, 0.0, 5)
	var inp := SimInput.new()
	inp.y = 1.0
	var walls := 0
	var rising := false
	for i in int(24.0 / DT):
		sim.tick(inp, DT)
		var how := ""
		for e in sim.events:
			if e.e == "bail":
				how = " fell: " + String(e.why)
		sim.events.clear()
		if how != "":
			return {"out": false, "walls": walls, "t": i * DT, "how": how}
		if sim.state == SkaterSim.S.RIDE and sim.up.y < 0.8 and sim.vel.y > 0.3:
			if not rising:
				walls += 1
			rising = true
		elif sim.vel.y < -0.2:
			rising = false
		# (over a lower side of it is out too)
		if sim.state == SkaterSim.S.RIDE and sim.up.y > 0.95 and sim.pos.y > foot.y + 1.0:
			return {"out": true, "walls": walls, "t": i * DT, "how": ""}
		if walls > 9:
			break
	return {"out": false, "walls": walls, "t": 24.0, "how": ""}
