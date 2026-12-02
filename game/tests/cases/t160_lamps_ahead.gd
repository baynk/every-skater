extends TestCase
## The lamps of the draft trench and of the place before the rectifier: off until somebody comes, then on one after the other ahead of him, and off again behind him.

const L := preload("res://src/art/lamps_ahead.gd")
const Way := preload("res://tests/cases/t97_rectifier.gd")


func _make() -> Node3D:
	var l := L.new()
	holder.add_child(l)
	return l


func test_they_hang_where_their_rings_are() -> void:
	var f := ProjectSettings.globalize_path("res://").path_join("../tools/art/lamps.py").simplify_path()
	if not FileAccess.file_exists(f):
		return
	var x := RegEx.create_from_string("(?s)AHEAD = \\[(.*?)\\]").search(FileAccess.get_file_as_string(f))
	check(x != null, "no AHEAD in lamps.py")
	if x == null:
		return
	var n := 0
	for m in RegEx.create_from_string("\\(([-0-9.]+), ([-0-9.]+)\\)").search_all(x.get_string(1)):
		check(n < L.AT.size() and absf(L.AT[n].x - float(m.get_string(1))) < 1e-4 and absf(L.AT[n].z - float(m.get_string(2))) < 1e-4, "number %d" % n)
		n += 1
	check(n == L.AT.size(), "%d rings, %d lamps" % [n, L.AT.size()])
	# flush: nothing of them hangs lower than the other bulkhead lamps
	var l := _make()
	for g: MeshInstance3D in l.find_children("*", "MeshInstance3D", true, false):
		check((g.transform * g.mesh.get_aabb()).position.y > L.CEILING - 0.05, "%s hangs down" % g.name)


func test_they_go_on_ahead_of_him_one_after_the_other() -> void:
	var l := _make()
	var on: Array = []
	l.lit.connect(func(k: int, _at: Vector3) -> void: on.append([k, l.t]))
	var dark := 0
	var n := 0
	for i in 60 * 3:
		var p: Vector3 = Way.at(i / 60.0)
		l.him = p
		l.step(1.0 / 60.0)
		if i / 60.0 > 0.35 and i / 60.0 < 2.2:
			# the nearest lamp burns
			var best := -1
			for k in L.AT.size():
				if best < 0 or _plan(L.AT[k], p) < _plan(L.AT[best], p):
					best = k
			n += 1
			dark += 1 if l.how_bright(best) < 0.6 else 0
	check(dark < n * 0.08, "the nearest one was off in %d of %d pictures" % [dark, n])
	check(on.size() >= 6, "%d of them went on" % on.size())
	for k in range(1, on.size()):
		check(on[k][1] - on[k - 1][1] >= L.APART - 0.02, "two at once: %.2f s apart" % (on[k][1] - on[k - 1][1]))
	# each is on before he is under it
	for q: Array in on:
		check(_plan(L.AT[q[0]], Way.at(q[1])) > 0.8 or q[1] < 0.4, "number %d went on over his head" % q[0])
	for i in 60 * 7:
		l.him = Vector3(60, 1, 20)
		l.step(1.0 / 60.0)
	for k in L.AT.size():
		check(l.how_bright(k) < 0.02, "number %d still burns" % k)
	for s: Light3D in l.find_children("*", "Light3D", true, false):
		check(not s.visible, "%s burns for nobody" % s.name)


func _plan(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func test_not_for_who_rides_over_them() -> void:
	var l := _make()
	for p: Vector3 in [Vector3(29, 6.2, -3), Vector3(29, 4.0, 6), Vector3(-30, 6, -37)]:
		for i in 60:
			l.him = p
			l.step(1.0 / 60.0)
		for k in L.AT.size():
			check(l.how_bright(k) == 0.0, "number %d burns for who is at %s" % [k, p])


func test_warm_and_no_neon() -> void:
	var l := _make()
	for s: Light3D in l.find_children("*", "Light3D", true, false):
		check(s.light_color.s <= 0.60 and s.light_color.r >= s.light_color.g and s.light_color.g > s.light_color.b, "%s: %s" % [s.name, s.light_color])
		check(not s.shadow_enabled, "%s throws shadows" % s.name)


## A lamp only gets lighter while it goes on, and not from one picture to the next.
func test_they_do_not_flicker() -> void:
	var l := _make()
	var last: Array[float] = []
	last.resize(L.AT.size())
	last.fill(0.0)
	for i in 60 * 3:
		l.him = Way.at(i / 60.0)
		l.step(1.0 / 60.0)
		for k in L.AT.size():
			var b: float = l.how_bright(k)
			check(b - last[k] < 0.25, "number %d jumps by %.2f" % [k, b - last[k]])
			if l._on[k] >= 0.0:
				check(b >= last[k] - 0.001, "number %d falters" % k)
			last[k] = b


func test_warm_not_amber() -> void:
	# (three judges: an amber of 0.53 is a mustard stain on the green paint where the arc is not in the picture; a third less of it)
	check(L.COLOR.s > 0.28 and L.COLOR.s < 0.40, "saturation %.2f" % L.COLOR.s)
	check(L.COLOR.h > 0.06 and L.COLOR.h < 0.12, "hue %.3f" % L.COLOR.h)
	# and as bright as it was: 1.9 of (1, 0.75, 0.47)
	var lum := func(c: Color) -> float: return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
	check(absf(L.ENERGY * lum.call(L.COLOR.srgb_to_linear()) / (1.9 * lum.call(Color(1.0, 0.75, 0.47).srgb_to_linear())) - 1.0) < 0.03, "not as bright as before")
