extends SceneTree
## What level.gd must do, written before it:  godot --headless --path game -s res://level/test_level.gd [-- --level=DIR]

const SURFS := ["smooth", "concrete", "asphalt", "brick", "granite", "tile", "wood", "steel", "gravel", "grass", "leaves", "rough", "bark"]

var bad := 0
var n := 0


func check(ok: bool, msg: String) -> void:
	n += 1
	if not ok:
		bad += 1
		print("FAIL ", msg)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var dir := "res://level/"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--level="):
			dir = a.trim_prefix("--level=").trim_suffix("/") + "/"
	var col: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "col.json"))
	var ej: Array = JSON.parse_string(FileAccess.get_file_as_string(dir + "edges.json"))
	var t0 := Time.get_ticks_usec()
	var lv: Node3D = load("res://src/level/level.gd").new()
	lv.dir = dir
	root.add_child(lv)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	await physics_frame
	await physics_frame
	print("loaded in %.0f ms, %d bodies, %d edges" % [ms, lv.bodies.size(), lv.edges.polys.size()])
	check(ms < 3000.0, "loading took %.0f ms" % ms)
	# bodies
	var tris := 0
	var groups := {}
	for b: StaticBody3D in lv.bodies:
		check(SURFS.has(b.get_meta("surf", "")), "surface of " + str(b.name))
		check(b.get_meta("group", -1) is int and int(b.get_meta("group", -1)) >= 0, "group of " + str(b.name))
		check(b.collision_layer == 1, "layer")
		groups[int(b.get_meta("group"))] = true
		var sh: ConcavePolygonShape3D = (b.get_child(0) as CollisionShape3D).shape
		check(sh.backface_collision, "backface collision")
		tris += sh.get_faces().size() / 3
	check(tris == int(col.tris), "triangles %d of %d" % [tris, int(col.tris)])
	check(groups.has(0), "there is plain ground")
	# edges
	check(lv.edges.polys.size() == ej.size(), "edges %d of %d" % [lv.edges.polys.size(), ej.size()])
	check(lv.edges.seg_a.size() > 0, "edge grid is built")
	for p: EdgeSet.Poly in lv.edges.polys:
		check(p.group > 0 and lv.meta.groups.has(str(p.group)), "edge %d has a known group" % p.id)
		check(p.name != "", "edge has a name")
		check(p.pts.size() >= 2 and p.length >= 0.4, "edge %s is long enough (%.2f)" % [p.name, p.length])
		if p.has_meta("outs"):
			check((p.get_meta("outs") as PackedVector3Array).size() == p.pts.size(), "outs per point on " + p.name)
		check(absf(p.out.length() - 1.0) < 1e-3 or p.out.length() < 1e-3, "out is a unit vector or nothing")
		check(absf(p.out.y) < 1e-4, "out is horizontal")
	# edges cut into several obstacles say what they carry on into
	var joined := 0
	for p: EdgeSet.Poly in lv.edges.polys:
		var jn: Array = p.get_meta("joins", [null, null])
		for k in 2:
			if jn[k] == null:
				continue
			joined += 1
			var o: EdgeSet.Poly = lv.edges.polys[int(jn[k][0])]
			var a := p.pts[0] if k == 0 else p.pts[-1]
			var b := o.pts[0] if int(jn[k][1]) == 0 else o.pts[-1]
			check(a.distance_to(b) < 0.021, "%s carries on into %s without a gap" % [p.name, o.name])
			var back: Array = o.get_meta("joins", [null, null])[int(jn[k][1])]
			check(back != null and int(back[0]) == p.id and int(back[1]) == k, "%s and %s agree" % [p.name, o.name])
	check(joined >= 20, "edges are joined where obstacles meet (%d)" % joined)
	# places
	var q := WorldQuery.new(lv.get_world_3d())
	check(lv.meta.spawns.size() >= 10, "spawns")
	for s in lv.meta.spawns:
		var p := Level.v3(s.pos)
		check(q.ray(p + Vector3.UP * 0.5, p + Vector3.DOWN * 0.5), "ground at spawn " + s.name)
		check(absf(q.hit_pos.y - p.y) < 0.02, "spawn %s stands on the ground (%.3f)" % [s.name, q.hit_pos.y - p.y])
		check(q.hit_n.y > 0.99, "spawn %s is level" % s.name)
	# an obstacle by name, its surface and its group
	var pad := Vector3(-12.31, 5.22, -36.23)           # off the line two triangles share: a ray exactly on it can miss both
	check(q.ray(pad + Vector3.UP * 0.4, pad + Vector3.DOWN * 0.4), "the Weighbridge is there")
	# 0.22 in the design; 0.18 so that the simulation rolls up it without a button (0.19 at most): it lies straight on from the first start
	check(absf(q.hit_pos.y - 5.18) < 0.005, "the Weighbridge is 0.18 high")
	check(lv.group_name(q.hit_group) == "The Weighbridge", "its group is " + lv.group_name(q.hit_group))
	check(lv.object_at(q.hit_pos, q.hit_n) == "The Weighbridge", "its object is " + lv.object_at(q.hit_pos, q.hit_n))
	check(q.ray(Vector3(-30, 6, -30), Vector3(-30, 4, -30)) and q.hit_group == 0 and q.hit_surf == "brick", "plaza paving is plain brick ground")
	# edges and surfaces of one obstacle share their number
	var found := false
	for p: EdgeSet.Poly in lv.edges.polys:
		if p.name == "The Weighbridge":
			found = true
			check(lv.group_name(p.group) == "The Weighbridge", "edge group name")
	check(found, "the Weighbridge has edges")
	check(lv.spawn("Headworks").has("pos"), "spawn by name")
	check(lv.zone_at(Vector3(-20, 5, -36)) == "Headworks plaza", "zone at plaza is " + lv.zone_at(Vector3(-20, 5, -36)))
	check(lv.zone_at(Vector3(20, 2.6, -9)) == "Turbine hall", "zone in hall is " + lv.zone_at(Vector3(20, 2.6, -9)))
	check(lv.place_at(Vector3(10, -0.6, 5)).get("name", "") == "Undercroft", "the undercroft is not the terrace: " + str(lv.place_at(Vector3(10, -0.6, 5))))
	check(lv.place_at(Vector3(17, 3.0, -23.5)).get("reverb", "") == "pipe", "a penstock sounds like a pipe")
	check(lv.place_at(Vector3(17, 3.6, 9.0)).get("zone", "") == "terrace", "the terrace is the terrace: " + str(lv.place_at(Vector3(17, 3.6, 9.0))))
	for z in lv.meta.zones:
		check(z.has("reverb"), "zone %s says how it echoes" % z.name)
	# what the scorer reads
	check(lv.meta.gaps.size() >= 20, "gaps")
	var stands_for := {}
	for g in lv.meta.gaps:
		for k in ["from", "to"]:
			var has := 0
			if g.has(k + "_group"):
				has += 1
				check(lv.meta.groups.has(str(int(g[k + "_group"]))), "gap %s: the obstacle it goes %s is known" % [g.name, k])
			if g.has(k + "_box"):
				has += 1
				var b: Array = g[k + "_box"]
				check(b[0][0] < b[1][0] and b[0][1] < b[1][1] and b[0][2] < b[1][2], "gap %s: its %s box" % [g.name, k])
			check(has > 0, "gap %s has a %s" % [g.name, k])
		if g.has("group"):
			check(lv.meta.groups.has(str(int(g.group))), "gap %s stands for a known obstacle" % g.name)
			stands_for[int(g.group)] = true
	for k in lv.meta.groups:
		if lv.meta.groups[k].kind == "stairs":
			check(stands_for.has(int(k)), "%s is jumped by a gap" % lv.meta.groups[k].name)
	check(lv.meta.spawns[0].id == "start", "the first spawn is the start")
	check(lv.meta.title_cams.size() >= 4, "title cameras")
	check(lv.meta.water.size() >= 1, "water")
	for w in lv.meta.water:
		check(w.has("name") and w.has("level") and w.has("area") and w.has("min") and w.has("max"), "water says where it is")
		var lo := Vector2.INF
		var hi := -Vector2.INF
		for a in w.area:
			lo = lo.min(Vector2(a[0], a[1]))
			hi = hi.max(Vector2(a[0], a[1]))
		check(lo.is_equal_approx(Vector2(w.min[0], w.min[1])) and hi.is_equal_approx(Vector2(w.max[0], w.max[1])), "%s: area and box agree" % w.name)
		check(q.ray(Vector3(lo.x + 5.0, 20.0, lo.y + 5.0), Vector3(lo.x + 5.0, -20.0, lo.y + 5.0)) and q.hit_pos.y < float(w.level), "%s has a bed under it" % w.name)
	# the ground the proving programs found outside every area (their list of 25 November)
	for p: Vector3 in [Vector3(-22, 0.4, 9), Vector3(63.5, 5.0, -49), Vector3(45.5, 5.0, -24.5)]:
		check(lv.zone_at(p) != "", "there is a name for %s" % p)
	check(lv.get_node_or_null("Visuals") == null or lv.get_node("Visuals").get_child_count() == 0, "no visuals headless")
	_wound(lv)
	print("LEVEL TESTS: %d checks, %d failed" % [n, bad])
	quit(1 if bad else 0)


## The level is wound one way: the corners of every triangle run counter-clockwise seen from outside, which the engine takes for a face's back. WorldQuery.inner()
## relies on it. From open places (a man's height over every start, knee height over every edge) rays look for upright and level faces; at each a ray that finds
## fronts only finds nothing from the open side, and the face from behind. Left out: sheets thinner than 4 cm, and faces that lie against each other.
func _wound(lv: Node3D) -> void:
	var sp := lv.get_world_3d().direct_space_state
	var from := PackedVector3Array()
	for s in lv.meta.spawns:
		from.append(Level.v3(s.pos) + Vector3.UP * 1.2)
	for p: EdgeSet.Poly in lv.edges.polys:
		from.append((p.pts[(p.pts.size() - 1) / 2] + p.pts[p.pts.size() / 2]) * 0.5 + Vector3.UP * 0.6)
	var r := PhysicsRayQueryParameters3D.new()
	var look := func(a: Vector3, b: Vector3, backs: bool) -> Dictionary:
		r.from = a
		r.to = b
		r.hit_back_faces = backs
		return sp.intersect_ray(r)
	var right := 0
	var left_out := 0
	var wrong := {}
	var of := {}
	for i in from.size():
		for k in 48:
			var y := 1.0 - (2.0 * k + 1.0) / 48.0
			var d := Vector3(sqrt(1.0 - y * y), 0.0, 0.0).rotated(Vector3.UP, 2.399963 * k + 0.7 * i) + Vector3.UP * y
			var h: Dictionary = look.call(from[i], from[i] + d * 60.0, true)
			if h.is_empty():
				continue
			var m: Vector3 = h.normal if h.normal.dot(d) < 0.0 else -h.normal       # towards the open
			if (absf(m.y) < 0.99 and absf(m.y) > 0.05) or m.dot(d) > -0.2:
				continue
			var q: Vector3 = h.position
			var front: bool = not look.call(q + m * 0.02, q - m * 0.02, false).is_empty()
			var back: bool = not look.call(q - m * 0.02, q + m * 0.02, false).is_empty()
			if front == back or not look.call(q - m * 0.002, q - m * 0.04, true).is_empty():
				left_out += 1
			elif back:
				right += 1
				of[h.collider.get_meta("group")] = true
			else:
				var nm: String = "%s, group %d" % [lv.object_at(q, m), int(h.collider.get_meta("group"))]
				wrong[nm] = wrong.get(nm, []) + [q.snapped(Vector3.ONE * 0.01)]
	print("winding: %d faces right, %d wrong, %d left out; %d obstacles' numbers" % [right, wrong.size(), left_out, of.size()])
	check(wrong.is_empty(), "wound the other way: %s" % str(wrong).left(600))
	check(right > 3000 and of.size() > 100 and left_out < right / 5, "the rays found faces enough")
