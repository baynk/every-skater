extends TestCase
## Distances for somebody on a board: round a wall, not up a wall, down a drop, and the way to the goal is one.

const Synth := preload("res://tests/prove/lib/synth.gd")
const Ways := preload("res://tests/director/lib/ways.gd")


func _world():
	for c in holder.get_children():
		c.free()
	var s := Synth.new()
	s.part("floor")
	s.floor_(-20, -20, 20, 20)
	s.part("wall")
	s.box(Vector3(-0.3, 0, -14), Vector3(0.3, 3, 20))
	s.part("deck")
	s.box(Vector3(10, 0, 10), Vector3(16, 2.0, 16))
	s.part("ramp")
	s.slope_x(4, 10, 11, 15, 0.0, 2.0)
	s.meta.zones = [{"name": "lot", "area": [[-20, -20], [20, -20], [20, 20], [-20, 20]]}]
	s.meta.spawns = [{"name": "start", "zone": "lot", "pos": [-6, 0, 10], "dir": [1, 0, 0], "speed": 5.0}]
	var w = s.world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	return w


func test_round_a_wall_and_up_a_ramp() -> void:
	var w = await _world()
	var g := Ways.new()
	g.setup(w)
	check(g.pos.size() > 3000, "%d cells" % g.pos.size())
	var d := g.field("x", [Vector3(6, 0, 4)])
	var straight := Vector2(12, 6).length()
	var far := g.dist(d, Vector3(-6, 0, 10))
	check(far > 40.0 and far < 60.0, "round the wall %.0f m (straight through it %.0f)" % [far, straight])
	check(g.dist(d, Vector3(6, 0, -10)) < 16.0, "with nothing in between %.0f m" % g.dist(d, Vector3(6, 0, -10)))
	var up := g.field("deck", [Vector3(13, 2, 13)])
	var by_ramp := g.dist(up, Vector3(2, 0, 13))
	check(by_ramp > 9.0 and by_ramp < 22.0, "up the ramp %.0f m" % by_ramp)
	check(g.dist(up, Vector3(18, 0, 13)) > 18.0, "not up the wall of the deck: %.0f m" % g.dist(up, Vector3(18, 0, 13)))
	var down := g.field("foot", [Vector3(18, 0, 13)])
	check(g.dist(down, Vector3(13, 2, 13)) < 9.0, "but down from it: %.0f m" % g.dist(down, Vector3(13, 2, 13)))


func test_the_way_is_one() -> void:
	var w = await _world()
	var g := Ways.new()
	g.setup(w)
	var d := g.field("x", [Vector3(6, 0, 4)])
	var p := Vector3(-6, 0, 10)
	var n := 0
	while g.dist(d, p) > 2.0 and n < 40:
		var q := g.on_the_way(d, p, 3.0)
		check(q != Vector3.INF, "there is a way")
		if q == Vector3.INF:
			return
		check(w.clear(p + Vector3.UP * 0.4, q + Vector3.UP * 0.4), "nothing in between %s and %s" % [p, q])
		p = q
		n += 1
	check(g.dist(d, p) <= 2.0, "it gets there in %d pieces" % n)
