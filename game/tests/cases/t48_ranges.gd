extends TestCase
## Levels of detail: wherever the lens comes from in one step (a cut, a marker, a fresh start), one of them is drawn, and hardly ever two.

const A := preload("res://src/art/art_director.gd")


## What the engine does with a thing that has a range (its swap has some play: RendererSceneCull::_visibility_range_check).
func _seen(n: GeometryInstance3D, d: float, was: bool) -> bool:
	var b := -n.visibility_range_begin_margin if was else n.visibility_range_begin_margin
	var e := n.visibility_range_end_margin if was else -n.visibility_range_end_margin
	if n.visibility_range_end > 0.0 and d > n.visibility_range_end + e:
		return false
	return not (n.visibility_range_begin > 0.0 and d < n.visibility_range_begin + b)


func _chain(lods: Array) -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	for l: Array in lods:
		var n := MeshInstance3D.new()
		holder.add_child(n)
		A.ranges(n, l[0], l[1])
		out.append(n)
	return out


func test_one_is_always_there() -> void:
	for lods: Array in [[[0.0, 26.0], [26.0, 50.0], [50.0, 78.0], [78.0, 0.0]], [[0.0, 30.0], [30.0, 0.0]], [[0.0, 9.0], [9.0, 24.0]]]:
		var c := _chain(lods)
		var last: float = lods[-1][1]
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var was: Array = c.map(func(_n: Variant) -> bool: return false)
		var none := 0
		var two := 0
		for k in 4000:
			var near: float = lods[rng.randi() % lods.size()][0] + rng.randf_range(-2.5, 2.5) if rng.randf() < 0.7 else rng.randf_range(0.0, 120.0)
			var d := absf(near)
			for i in c.size():
				was[i] = _seen(c[i], d, was[i])
			var n := was.count(true)
			if n == 0 and (last == 0.0 or d < last - 0.01):
				none += 1
			if n > 1:
				two += 1
				var at := 1e9
				for l: Array in lods:
					if l[0] > 0.0:
						at = minf(at, absf(d - l[0]))
				check(at < 0.8, "two levels at once %.2f m from the swap" % at)
		check(none == 0, "%d of 4000 cuts with nothing drawn, levels %s" % [none, lods])
		check(two < 1400, "%d of 4000 cuts (most of them to a swap) with two drawn" % two)


func test_no_flutter_at_the_swap() -> void:
	var c := _chain([[0.0, 26.0], [26.0, 50.0]])
	var was: Array = [false, false]
	var turns := 0
	for k in 600:
		var d := 26.0 + 0.2 * sin(k * 0.7)
		for i in 2:
			var s := _seen(c[i], d, was[i])
			turns += int(s != was[i])
			was[i] = s
	check(turns <= 4, "%d changes while the lens sways at the swap" % turns)


func test_built_levels_meet() -> void:
	if not ResourceLoader.exists("res://art/props/props.res"):
		return
	var r: Resource = load("res://art/props/props.res")
	for g: Dictionary in r.get_meta("groups"):
		for i in range(1, g.lods.size()):
			near(float(g.lods[i][1]), float(g.lods[i - 1][2]), 0.001, "%s: level %d begins where level %d ends" % [g.name, i, i - 1])
