extends TestCase
## Other people: they are there, they move, they look after him no farther than a neck turns, and some clap when a good line was near.

const P := preload("res://src/art/people.gd")


func test_they_move_and_look_after_him() -> void:
	var p := P.new()
	holder.add_child(p)
	if p.all.is_empty():
		return                        # (a copy without the built files)
	check(p.all.size() >= 5, "only %d" % p.all.size())
	for b: Dictionary in p.all:
		var m: MeshInstance3D = b.node
		check(m.mesh.get_surface_count() >= 1 and float(b.e.high) > 0.8 and float(b.e.high) < 2.2, "%s is %.2f high" % [b.e.id, b.e.high])
		var t0: float = b.t
		p.step(0.2, Vector3.INF)
		check(absf(b.t - t0) > 0.5, "%s stands still" % b.e.id)
		# he rides by before it, from one side to the other
		var side := m.transform.basis.x
		var ahead := m.transform.basis.z
		var last := 99.0
		for k in 41:
			p.step(0.1, m.position + ahead * 6.0 + side * (12.0 - 0.6 * k))
			check(absf(b.look) <= P.TURN + 0.001, "%s turns its head by %.2f" % [b.e.id, b.look])
			last = b.look
		check(last < -0.3, "%s does not look after him: %.2f" % [b.e.id, last])
		# and when he is behind it or far away it looks ahead again
		for k in 60:
			p.step(0.1, m.position - ahead * 8.0)
		check(absf(b.look) < 0.05, "%s looks behind itself: %.2f" % [b.e.id, b.look])


func test_they_clap_for_a_good_line_and_are_done() -> void:
	var p := P.new()
	holder.add_child(p)
	var can := p.all.filter(func(b: Dictionary) -> bool: return b.e.clips.has("glad"))
	if can.is_empty():
		return
	var b: Dictionary = can[0]
	var at: Vector3 = (b.node as Node3D).position + Vector3(5, 0, 0)
	p.saw(P.WORTH - 1, at)
	for i in 120:
		p.step(1.0 / 60.0, at)
	check(b.g == 0.0, "for a small line")
	p.saw(P.WORTH, at + Vector3(300, 0, 0))
	for i in 120:
		p.step(1.0 / 60.0, at)
	check(b.g == 0.0, "for one far away")
	p.saw(P.WORTH, at)
	var most := 0.0
	for i in 600:
		p.step(1.0 / 60.0, at)
		most = maxf(most, b.g)
	near(most, 1.0, 0.01, "it claps")
	near(b.g, 0.0, 0.001, "and is done")


func test_each_stands_on_something_and_out_of_reach() -> void:
	var p := P.new()
	holder.add_child(p)
	for b: Dictionary in p.all:
		check(float(b.e.away) > 1.3, "%s can be ridden into" % b.e.id)


func test_far_off_they_throw_no_shadows_and_near_by_coarse_ones() -> void:
	var p := P.new()
	holder.add_child(p)
	for b: Dictionary in p.all:
		var m: MeshInstance3D = b.node
		var h: MeshInstance3D = b.shade
		check(m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and h.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "%s: who throws it" % b.e.id)
		var n := [0, 0]
		for k in 2:
			var q: Mesh = [m.mesh, h.mesh][k]
			for s in q.get_surface_count():
				n[k] += (q.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		check(n[1] * 2 < n[0] and n[1] > 150, "%s: %d triangles of %d" % [b.e.id, n[1], n[0]])
		check(h.mesh.get_aabb().size.distance_to(m.mesh.get_aabb().size) < 0.25, "%s: as large as it" % b.e.id)
		check(h.get_surface_override_material(0) is ShaderMaterial, "%s: moves as it does" % b.e.id)
		for w: Array in [[60.0, false], [P.CASTS + 1.0, false], [P.CASTS - 1.0, true], [P.CASTS + 1.0, true], [P.CASTS + 3.0, false]]:
			p.step(0.02, m.position + Vector3(w[0], 0, 0))
			check(h.visible == w[1], "%s with him %.0f m away" % [b.e.id, w[0]])
