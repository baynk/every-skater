extends TestCase
## What comes off an edge where iron goes along it: sparks off steel, grains and a breath of dust off stone, nothing off wood. And the dust of a fall.

var fx: Node3D


func _make() -> void:
	fx = load("res://src/art/fx.gd").new()
	holder.add_child(fx)


## How much of each comes off in `secs`.
func _grind(surface: String, v: Vector3, secs: float, at := PackedVector3Array()) -> Dictionary:
	var was: Dictionary = fx.thrown.duplicate()
	var p := Vector3(0, 1, 0)
	for i in int(secs * 60.0):
		fx.now += 1.0 / 60.0
		p += v / 60.0
		var pts := PackedVector3Array()
		for q in at:
			pts.append(q + p)
		fx.grinding(p, v, 1.0 / 60.0, surface, pts)
	var d := {}
	for k: String in fx.thrown:
		d[k] = fx.thrown[k] - was.get(k, 0)
	return d


func test_steel_throws_sparks() -> void:
	_make()
	for s: String in ["steel", "steel_coping"]:
		var d := _grind(s, Vector3(6, 0, 0), 4.0)
		between(d.spark / 4.0, 25.0, 130.0, "sparks a second off %s at 6 m/s" % s)
		check(d.grain == 0, "steel does not crumble: %d grains" % d.grain)
		check(d.puff == 0, "nor dust: %d puffs" % d.puff)


func test_fewer_when_slow() -> void:
	_make()
	var fast: int = _grind("steel", Vector3(7, 0, 0), 4.0).spark
	var slow: int = _grind("steel", Vector3(2.4, 0, 0), 4.0).spark
	check(slow < fast / 3, "%d sparks at 2.4 m/s beside %d at 7" % [slow, fast])
	check(_grind("steel", Vector3(0.9, 0, 0), 4.0).spark == 0, "sparks at a walking pace")


func test_stone_crumbles() -> void:
	_make()
	for s: String in ["granite", "concrete", "smooth", "tile"]:
		var d := _grind(s, Vector3(6, 0, 0), 4.0)
		between(d.grain / 4.0, 15.0, 120.0, "grains a second off %s" % s)
		between(d.puff / 4.0, 4.0, 30.0, "puffs a second off %s" % s)
		check(d.spark / 4.0 < 14.0, "%.0f sparks a second off %s" % [d.spark / 4.0, s])


func test_wood_gives_nothing() -> void:
	_make()
	var d := _grind("wood", Vector3(6, 0, 0), 4.0)
	check(d.spark == 0 and d.grain == 0, "wood: %s" % d)


func test_where_it_touches() -> void:
	_make()
	var two := PackedVector3Array([Vector3(0.19, 0, 0), Vector3(-0.19, 0, 0)])
	_grind("steel", Vector3(6, 0, 0), 1.0, two)
	var near_front := 0
	var near_back := 0
	for i in fx.NG:
		if fx.grit_when[i] > 0.0:
			# he was at 6 * when along
			var x: float = fx.grit_from[i].x - 6.0 * fx.grit_when[i]
			if absf(x - 0.19) < 0.14:
				near_front += 1
			elif absf(x + 0.19) < 0.14:
				near_back += 1
	check(near_front > 5 and near_back > 5, "from both trucks: %d and %d" % [near_front, near_back])


## They fly as thrown things do, and nothing that is out is still drawn.
func test_they_fly_and_go_out() -> void:
	_make()
	fx.now = 5.0
	fx._grit_at(Vector3(0, 2, 0), Vector3(3, 1, 0), 0.0015, 1.0, 0.016, 0.4, 5.0, Color.WHITE)
	var i: int = fx._g
	var top := 0.0
	for k in 18:
		fx._process(1.0 / 60.0)
		top = maxf(top, fx.grit_at[i].y)
	var t := 18.0 / 60.0
	between(top - 2.0, 0.02, 0.06, "how high it goes")
	near(fx.grit_at[i].x, 3.0 * (1.0 - exp(-1.6 * t)) / 1.6, 0.04, "how far it goes")
	check(fx.grit_at[i].y < 2.0, "it has not come down: %.2f" % fx.grit_at[i].y)
	for k in 12:
		fx._process(1.0 / 60.0)
	check(fx._gbright[i] == 0.0, "still lit after it is out")


func test_soon_over() -> void:
	_make()
	_grind("granite", Vector3(6, 0, 0), 1.0)
	fx._process(0.0)
	check(fx._grit.visible, "nothing to see while it lasts")
	for i in 90:
		fx._process(1.0 / 60.0)
	check(not fx._grit.visible, "still drawn a second and a half after it")


## From where the blow is, how far out the dust of it ever reaches.
func test_a_fall_hardly_dusts() -> void:
	_make()
	var worst := 0.0
	var all := 0
	for k in 60:
		var p := Vector3(10.0 * k, 0, 0)
		fx.now += 3.0
		var n0: int = fx.thrown.puff
		fx.fell(p, 1.0)
		for i in int(fx.thrown.puff) - n0:
			var j: int = posmod(fx._k - i, fx.N)
			worst = maxf(worst, fx.puff_from[j].distance_to(p) + fx.puff_reach[j])
			all += 1
	check(all >= 60, "no dust at all")
	between(worst, 0.1, 0.45, "how far out it reaches (the filmed one: 1.2 m)")
