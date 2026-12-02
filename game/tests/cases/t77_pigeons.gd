extends TestCase
## Pigeons sit in quiet places, go up when he comes near and come down somewhere else; never through the hall, never under the ground.

const P := preload("res://src/art/pigeons.gd")


func test_they_stay_while_nobody_comes() -> void:
	var p := P.new()
	holder.add_child(p)
	for i in 600:
		p.step(1.0 / 60.0, Vector3(0, 60, 0))
	for b: Dictionary in p.birds:
		check(b.t < 0.0, "one is in the air for no reason")
		var home: Vector3 = P.SPOTS[p.at[b.c]]
		check(Vector2(b.p.x - home.x, b.p.z - home.z).length() < 2.4, "one has walked %.1f m away" % Vector2(b.p.x - home.x, b.p.z - home.z).length())
		near(b.p.y, home.y, 0.001, "it stands on the ground")


func test_they_go_up_together_and_come_down_elsewhere() -> void:
	var p := P.new()
	holder.add_child(p)
	for k in 14:
		var c: int = k % P.COMPANIES
		var home: Vector3 = P.SPOTS[p.at[c]]
		var was: int = p.at[c]
		for i in 40:
			# he rides past at six metres a second
			p.step(1.0 / 60.0, home + Vector3(4.0 - 0.1 * i, 0.9, 0.3))
		var up := 0
		for b: Dictionary in p.birds:
			if b.c == c and b.t >= 0.0:
				up += 1
		check(up == P.EACH, "%d of %d went up" % [up, P.EACH])
		check(p.at[c] != was, "they mean to come down where they were")
		var last := {}
		for i in 1200:
			p.step(1.0 / 60.0, Vector3(0, 60, 0))
			for j in p.birds.size():
				var b: Dictionary = p.birds[j]
				if b.c != c:
					continue
				check(b.p.y > 0.39, "under the ground: %s" % b.p)
				if b.t >= 0.0:
					for r: Rect2 in P.HIGH:
						check(not r.grow(-1.0).has_point(Vector2(b.p.x, b.p.z)), "through a house at %s" % b.p)
				if last.has(j):
					check((b.p - (last[j] as Vector3)).length() < 0.6, "one jumped %.2f m in a picture" % (b.p - (last[j] as Vector3)).length())
				last[j] = b.p
		for b: Dictionary in p.birds:
			if b.c == c:
				check(b.t < 0.0, "one never came down")
				near(b.p.y, (P.SPOTS[p.at[c]] as Vector3).y, 0.01, "on the ground again")


func test_no_two_companies_in_one_place() -> void:
	var p := P.new()
	holder.add_child(p)
	for k in 60:
		p._alarm(k % P.COMPANIES, Vector3(0, 1, 0))
		var seen := {}
		for i in p.at:
			check(not seen.has(i), "two companies at one place")
			seen[i] = true


func test_it_is_a_bird_of_its_size_and_every_face_looks_out() -> void:
	var m := P.body()
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var box := m.get_aabb()
	check(box.size.y > 0.20 and box.size.y < 0.26, "%.2f m high" % box.size.y)
	check(box.size.z > 0.33 and box.size.z < 0.42, "%.2f m long" % box.size.z)
	check(box.size.x > 0.60 and box.size.x < 0.72, "%.2f m from tip to tip" % box.size.x)
	check(box.position.y > -0.001, "it stands in the ground")
	check(ix.size() / 3 < 1400, "%d triangles" % (ix.size() / 3))
	var wrong := 0
	var all := 0
	for k in range(0, ix.size(), 3):
		if absf(uv[ix[k]].x) > 0.01:
			continue
		var g := (v[ix[k + 2]] - v[ix[k]]).cross(v[ix[k + 1]] - v[ix[k]])          # (Godot's front: clockwise)
		if g.length() < 1e-9:
			continue
		all += 1
		if g.dot(n[ix[k]] + n[ix[k + 1]] + n[ix[k + 2]]) < 0.0:
			wrong += 1
	check(wrong * 50 < all, "%d of %d faces look the wrong way" % [wrong, all])


func test_they_fly_round_him_and_round_the_lens() -> void:
	var p := P.new()
	holder.add_child(p)
	var least := 9.0
	for k in 12:
		var c: int = k % P.COMPANIES
		var home: Vector3 = P.SPOTS[p.at[c]]
		for i in 360:
			# he rides through where they were, the camera behind him
			var he := home + Vector3(5.0 - 0.1 * minf(i, 90), 0.9, 0.2)
			p.step(1.0 / 60.0, he, he + Vector3(2.6, 0.9, 0.3))
			for b: Dictionary in p.birds:
				if b.t > 0.05:
					least = minf(least, minf((b.p as Vector3).distance_to(he), (b.p as Vector3).distance_to(he + Vector3(2.6, 0.9, 0.3))))
	check(least > 1.0, "one came as near as %.2f m" % least)


func test_what_throws_their_shadows_is_as_big_and_has_few_triangles() -> void:
	var m := P.body(true)
	var b := P.body().get_aabb()
	var q := m.get_aabb()
	check(q.size.distance_to(b.size) < 0.03, "%s as against %s" % [q.size, b.size])
	var t := (m.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	check(t < 180 and t > 60, "%d triangles" % t)
	var p := P.new()
	holder.add_child(p)
	p.step(1.0 / 60.0, Vector3.INF)
	for i in p.multimesh.instance_count:
		check(p.multimesh.get_instance_transform(i).is_equal_approx(p.shade.multimesh.get_instance_transform(i)), "where it is")
	check(p.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "the bird itself throws none")
