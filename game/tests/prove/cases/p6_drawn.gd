extends TestCase
## What is seen beside what is solid (prove_drawn.gd): made-up places where something is solid and not drawn, or drawn
## and not solid, which must be reported by name and by how much, and sound places, which must not.

const Synth := preload("res://tests/prove/lib/synth.gd")
const Drawn := preload("res://tests/prove/lib/drawn.gd")


func _world(s: Synth):
	for c in holder.get_children():
		c.free()
	var w = s.world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	return w


## `seen`: the picture, made like a level; a part's surf is the slot it is drawn with.
func _look(s: Synth, seen: Synth, step := 0.15) -> Dictionary:
	var w = await _world(s)
	var d := Drawn.new()
	var list: Array = []
	for p: Dictionary in seen.parts:
		list.append({"name": p.name, "slot": p.surf, "tris": p.tris})
	d.setup(w, list, holder)
	await tree.physics_frame
	await tree.physics_frame
	d.ready()
	var a := d.solid_not_drawn(step)
	var b := d.drawn_not_solid(step)
	return {"solid": a, "drawn": b, "invisible": _by(a), "hollow": _by(b), "lines": d.lines_not_drawn(0.2)}


## name -> [m2, how far off at most]
func _by(r: Dictionary) -> Dictionary:
	var out := {}
	for q: Dictionary in r.bad:
		if not out.has(q.who):
			out[q.who] = [0.0, 0.0]
		out[q.who][0] += float(q.m2)
		out[q.who][1] = maxf(out[q.who][1], float(q.off))
	return out


func _place(top := 0.5) -> Synth:
	var s := Synth.new()
	s.part("Floor")
	s.floor_(-15, -15, 15, 15)
	s.part("Ledge")
	s.box(Vector3(-4, -0.05, -3), Vector3(-2, top, 3))
	s.part("Wall")
	s.box(Vector3(8, -0.05, -10), Vector3(8.4, 3.0, 10))
	s.meta.zones = [{"name": "lot", "area": [[-14, -14], [14, -14], [14, 14], [-14, 14]]}]
	s.meta.spawns = [{"name": "Start", "pos": [0, 0, 0], "dir": [0, 0, 1], "speed": 4.0}]
	return s


func test_what_is_drawn_as_it_is_solid_is_fine() -> void:
	var r := await _look(_place(), _place())
	info["n"] = [r.solid.samples, r.drawn.samples]
	check(int(r.solid.samples) > 3000 and int(r.drawn.samples) > 3000, "it looked: %s" % [info.n])
	check(r.invisible.is_empty(), "nothing invisible: %s" % [r.invisible])
	check(r.hollow.is_empty(), "nothing hollow: %s" % [r.hollow])


func test_a_solid_thing_without_a_picture_is_found() -> void:
	var s := _place()
	s.part("Ghost")
	s.box(Vector3(2, -0.05, 2), Vector3(3, 0.8, 3))
	var r := await _look(s, _place())
	info["invisible"] = r.invisible
	check(r.invisible.keys() == ["lot/Ghost"], "only the ghost: %s" % [r.invisible])
	# four sides of 0.8 m2 and a top of 1 m2, without the strips near the floor that is drawn
	check(float(r.invisible.get("lot/Ghost", [0.0])[0]) > 3.2 and float(r.invisible.get("lot/Ghost", [9.0])[0]) < 4.3, "by its size: %s" % [r.invisible])
	check(r.hollow.is_empty(), "nothing hollow: %s" % [r.hollow])


func test_a_drawn_thing_that_is_not_solid_is_found() -> void:
	var seen := _place()
	seen.part("Bin", "steel")
	seen.box(Vector3(2, 0, 2), Vector3(3, 0.8, 3))
	seen.part("Bar", "rail_top")
	seen.bar(Vector3(-8, 0.5, -3), Vector3(-8, 0.5, 3), 0.03)
	var r := await _look(_place(), seen)
	info["hollow"] = r.hollow
	check(r.hollow.keys().size() == 2 and r.hollow.has("Bin [steel]") and r.hollow.has("Bar [rail_top]"), "the bin and the bar: %s" % [r.hollow])
	check(r.invisible.is_empty(), "nothing invisible: %s" % [r.invisible])


func test_a_picture_may_be_a_little_smaller_and_not_much() -> void:
	for by: float in [0.03, 0.12]:
		var s := _place()
		s.part("Post")
		s.box(Vector3(2, -0.05, 2), Vector3(2.6, 1.2, 2.6))
		var seen := _place()
		seen.part("Post", "steel")
		seen.box(Vector3(2 + by, -0.05, 2 + by), Vector3(2.6 - by, 1.2, 2.6 - by))
		var r := await _look(s, seen)
		info["by %.2f" % by] = [r.invisible, r.hollow]
		if by < 0.05:
			check(r.invisible.is_empty() and r.hollow.is_empty(), "3 cm is let pass: %s %s" % [r.invisible, r.hollow])
		else:
			check(r.invisible.keys() == ["lot/Post"], "12 cm of air that is solid: %s" % [r.invisible])
			# (12 cm before its sides, 17 at its corners)
			between(float(r.invisible.get("lot/Post", [0.0, 0.0])[1]), 0.12, 0.175, "and it is told how far it is at most")
			check(r.hollow.is_empty(), "what is drawn inside something solid is no fault: %s" % [r.hollow])
	# and the other way round: drawn 12 cm bigger than it is solid, all round, is ridden into
	var s2 := _place()
	s2.part("Post")
	s2.box(Vector3(2, -0.05, 2), Vector3(2.6, 1.2, 2.6))
	var seen2 := _place()
	seen2.part("Post", "steel")
	seen2.box(Vector3(1.88, -0.05, 1.88), Vector3(2.72, 1.32, 2.72))
	var r2 := await _look(s2, seen2)
	info["bigger"] = [r2.invisible, r2.hollow]
	check(r2.hollow.keys() == ["Post [steel]"], "the hull is hollow: %s" % [r2.hollow])
	check(r2.invisible.keys() == ["lot/Post"], "and what is solid in it is not what is seen: %s" % [r2.invisible])


func test_a_line_to_grind_is_drawn_where_it_is() -> void:
	for low: float in [0.0, 0.015, 0.045]:
		var s := _place()
		s.edge([Vector3(-2, 0.5, -3), Vector3(-2, 0.5, 3)], Vector3(1, 0, 0), "Ledge front")
		s.part("Rail")
		s.bar(Vector3(5, 0.5, -3), Vector3(5, 0.5, 3), 0.03, true, "Rail")
		# (out of the place: nobody grinds it)
		s.edge([Vector3(40, 1, 40), Vector3(44, 1, 40)], Vector3(1, 0, 0), "Far")
		var seen := _place(0.5 - low)
		seen.part("Rail", "steel")
		seen.bar(Vector3(5, 0.5, -3), Vector3(5, 0.5, 3), 0.03)
		var r := await _look(s, seen)
		var by := _by(r.lines)
		info["%.3f" % low] = [by, r.lines.points, r.lines.lines, r.lines.most]
		check(int(r.lines.points) >= 60 and int(r.lines.lines) == 2, "it looked at both of them: %d points, %d lines" % [r.lines.points, r.lines.lines])
		check(r.invisible.is_empty(), "nothing else is wrong with it: %s" % [r.invisible])
		if low < 0.02:
			check(by.is_empty(), "a centimetre and a half is let pass: %s" % [by])
			between(float(r.lines.most), low - 0.004, low + 0.006, "and how far off it is at most is told")
		else:
			check(by.keys() == ["Ledge front"], "drawn lower than it is ground: %s" % [by])
			between(float(by.get("Ledge front", [0.0])[0]), 5.5, 6.5, "all six metres of it: %s" % [by])
			between(float(by.get("Ledge front", [0.0, 0.0])[1]), 0.040, 0.051, "by 4.5 cm: %s" % [by])


func test_what_nobody_can_come_near_is_not_judged() -> void:
	var s := _place()
	s.part("Beam")                       # solid, not drawn, four metres up
	s.box(Vector3(-10, 4.0, 5), Vector3(0, 4.4, 5.4))
	s.part("Cellar")                     # under the floor
	s.box(Vector3(-10, -3.0, 5), Vector3(0, -2.0, 6))
	var seen := _place()
	seen.part("Roof", "slate")           # drawn, not solid, four metres up
	seen.box(Vector3(-10, 4.0, -8), Vector3(0, 4.2, -5))
	seen.part("Block", "concrete")       # in the middle of the ledge
	seen.box(Vector3(-3.5, 0.05, -1), Vector3(-2.5, 0.4, 1))
	seen.part("Far", "steel")            # on ground that nobody can roll to: past the wall and out of the place
	seen.box(Vector3(40, 0, 40), Vector3(41, 1, 41))
	for x: Synth in [s, seen]:           # the border of the place, and what is seen over it, close behind it
		x.part("Border", "brick")
		x.box(Vector3(-15, -0.05, 14.0), Vector3(15, 1.2, 14.1))
	seen.part("Field", "land")
	seen.box(Vector3(-13, 0, 14.45), Vector3(13, 0.5, 18))
	var r := await _look(s, seen)
	check(r.invisible.is_empty(), "nothing invisible in reach: %s" % [r.invisible])
	check(r.hollow.is_empty(), "nothing hollow in reach: %s" % [r.hollow])


func test_what_lies_on_the_ground_is_no_obstacle() -> void:
	var seen := _place()
	seen.part("Stain", "x_stain")
	seen.floor_(0, 0, 2, 2, 0.002)
	seen.part("Twig", "bark")
	seen.box(Vector3(4, 0, 4), Vector3(4.6, 0.03, 4.03))
	seen.part("Seam", "gutter")          # a joint a centimetre deep
	seen.box(Vector3(-9, -0.01, -9), Vector3(-8.9, 0.0, 9))
	var r := await _look(_place(), seen)
	check(r.hollow.is_empty(), "all of it within 5 cm of the ground: %s" % [r.hollow])


func test_soft_things_are_counted_and_not_judged() -> void:
	var seen := _place()
	seen.part("Bush", "p_shrub_02")
	seen.box(Vector3(2, 0, 2), Vector3(3, 0.8, 3))
	seen.part("Trunk", "tree_bark")
	seen.box(Vector3(5, 0, 5), Vector3(5.3, 3.0, 5.3))
	# (a drift of leaves at the foot of the wall, as high as they are made)
	seen.part("Drift", "x_litter")
	seen.box(Vector3(7.3, 0, -6), Vector3(8, 0.11, -2))
	var r := await _look(_place(), seen)
	info["r"] = [r.hollow, r.drawn.soft]
	check(r.hollow.keys() == ["Trunk [tree_bark]"], "the trunk is not soft: %s" % [r.hollow])
	check(int(r.drawn.soft) > 0, "the bush was seen: %s" % [r.drawn.soft])


func test_what_a_picture_reads_from_the_game_is_all_of_it() -> void:
	# one model in two groups, each with its own places (the game's own way of keeping them)
	var m := ArrayMesh.new()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.UP, Vector3.RIGHT, Vector3.FORWARD])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_name(0, "wood")
	var far := ArrayMesh.new()
	far.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var at := func(x: float) -> Array: return [1, 0, 0, 0, 1, 0, 0, 0, 1, x, 0, 0]
	var list := Drawn.of_props([m, far], ["crate_0", "crate_1"], [
		{"name": "crate", "lods": [["crate_0", 0.0, 20.0], ["crate_1", 20.0, 0.0]], "xforms": [at.call(1.0), at.call(2.0)]},
		{"name": "crate", "lods": [["crate_0", 0.0, 20.0], ["crate_1", 20.0, 0.0]], "xforms": [at.call(5.0)]}])
	var n := 0
	var xs := {}
	for p: Dictionary in list:
		n += p.tris.size() / 3
		check(p.slot == "wood" and String(p.name) == "crate", "named: %s %s" % [p.name, p.slot])
		for v: Vector3 in p.tris:
			xs[v.x] = true
	check(n == 6, "two triangles in three places, of the nearest model only: %d" % n)
	check(xs.has(1.0) and xs.has(2.0) and xs.has(5.0) and xs.has(6.0), "where they stand: %s" % [xs.keys()])
