extends TestCase
## Who falls over the border of the place is put back inside it. (The prover of round 5: 20 of 90,348 falls got up outside; that was the simulation alone, which does not change. In the
## game the body says where it lies, and it never says that it lies outside.) The starts are the prover's own: flung, or riding steep, high up beside the border. Written before it.

const Where := preload("res://tests/t26_where.gd")
const STARTS := [
	[Vector3(0.442, 14.49, -50.828), Vector3(-4.343, 4.582, -3.399)], [Vector3(55.95, 9.007, -51.713), Vector3(0.341, 5.238, -4.792)],
	[Vector3(-51.529, 9.646, -49.5), Vector3(-3.037, 4.772, -5.657)], [Vector3(-51.244, 11.77, 27.313), Vector3(-12.944, -0.84, -0.381)],
	[Vector3(-48.432, 7.314, -49.532), Vector3(-7.501, 7.858, -7.434)], [Vector3(0.465, 14.939, -54.667), Vector3(-5.548, -0.427, -4.963)],
	[Vector3(-31.974, 9.827, -41.617), Vector3(-4.244, 8.479, -7.354)], [Vector3(-35.0, 5.0, -35.0), Vector3(-9.0, 4.5, 0.0)], [Vector3(-30.0, 5.0, -48.0), Vector3(0.0, 5.5, -9.0)],
]


func test_he_is_put_back_inside() -> void:
	var w := Where.new()
	await w.open(holder, tree)
	var s: Session = w.session
	var polys: Array = []
	for z: Dictionary in w.stage.meta.zones:
		if z.has("area"):
			var p := PackedVector2Array()
			for c: Array in z.area:
				p.append(Vector2(c[0], c[1]))
			polys.append(p)
	check(polys.size() >= 8, "%d areas" % polys.size())
	var over := 0
	var ends: Array = []
	for e: Array in STARTS:
		var at: Vector3 = e[0]
		var v: Vector3 = e[1]
		var d := Vector3(v.x, 0, v.z).normalized()
		s.begin({"pos": [at.x, at.y, at.z], "dir": [d.x, d.y, d.z], "speed": 4.0}, 9999.0)
		s.listening = false
		s.sim.pos = at
		s.sim.up = Vector3.UP
		s.sim.vel = v
		s.sim._to_air("drop")
		s.sim.events.clear()
		s.anim.teleport()
		var began := _in(polys, at)
		var done := false
		s.ext = func(inp: SimInput, _dt: float) -> void:
			inp.clear()
			if s.sim.state != SkaterSim.S.BAIL and not done:
				done = true
				s.sim._bail("Came down crooked")
		var out := 0.0
		var told := 0.0
		for i in 60 * 8:
			await tree.process_frame
			if s.sim.state == SkaterSim.S.BAIL and s.fall.active:
				out = maxf(out, _off(polys, s.fall.part_pos(0)))
				if i % 6 == 0:
					told = maxf(told, _off(polys, s.fall.lies_at()))
			elif done and i > 30:
				break
		s.ext = Callable()
		over += int(out > 1.0)
		var rolls := _off(polys, s.sim.pos)
		ends.append([at.snapped(Vector3.ONE * 0.1), began, snappedf(out, 0.1), snappedf(told, 0.1), snappedf(rolls, 0.1)])
		if began:
			check(told <= 1.0, "from %s: he says that he lies %.1f m outside the place" % [str(at), told])
			check(rolls <= 1.0, "from %s: he rolls on %.1f m outside the place" % [str(at), rolls])
	check(over >= 1, "nobody fell over the border")
	info["start_inside_out_told_rolls"] = ends


func _in(polys: Array, p: Vector3) -> bool:
	return _off(polys, p) == 0.0


func _off(polys: Array, p: Vector3) -> float:
	if not p.is_finite():
		return 0.0
	var q := Vector2(p.x, p.z)
	var best := 1e9
	for poly: PackedVector2Array in polys:
		if Geometry2D.is_point_in_polygon(q, poly):
			return 0.0
		for i in poly.size():
			best = minf(best, Geometry2D.get_closest_point_to_segment(q, poly[i], poly[(i + 1) % poly.size()]).distance_to(q))
	return best


## ... and not under the thing he lies on or beside: from how he is drawn there is a way to where he is told to lie, in every picture. (The prover of round 6: three of 1,200 players, drawn
## on the rim of a planter, on a step, on a parapet, and told to lie on the ground under it.) Every fourteenth place. Written before it.
func test_he_lies_where_he_is_drawn() -> void:
	var w := Where.new()
	await w.open(holder, tree)
	var s: Session = w.session
	var bad: Array = []
	var pics := [0]
	var over := [0]
	w.seen = func(_s: Session, c: Dictionary) -> void:
		var f: Fall = s.fall
		if not f.active or f.walk != null or s.sim.state != SkaterSim.S.BAIL or f.t < 0.10:
			return
		var drawn: Vector3 = s.anim.global_transform * s.anim.rig.g[RiderRig.HIPS].origin
		# (who has fallen over the border of the place is told to lie inside it, where he went over: the decision of round 6, test_he_is_put_back_inside. He lies elsewhere than he is drawn by it)
		if not f.in_place(drawn, 1.0):
			over[0] += 1
			return
		pics[0] += 1
		var told: Vector3 = s.sim.lies_at
		if told.is_finite() and s.sim.wq.ray(drawn, told + Vector3.UP * 0.03):
			bad.append([int(c.id), c.name, snappedf(f.t, 0.01), drawn.snapped(Vector3.ONE * 0.01), told.snapped(Vector3.ONE * 0.01), s.sim.wq.hit_pos.snapped(Vector3.ONE * 0.01)])
	for c: Dictionary in w.cases():
		if int(c.id) % 14 == 3:
			await w.play(c, 2.6)
	w.seen = Callable()
	info["pictures_blocked_over_the_border"] = [pics[0], bad.size(), over[0]]
	check(pics[0] > 3000, "only %d pictures" % pics[0])
	check(bad.size() <= pics[0] * 0.001, "told to lie where he is not: in %d of %d pictures: %s" % [bad.size(), pics[0], str(bad.slice(0, 6))])


## ... the prover's own three: how he was drawn, and where he was told to lie. And a fourth (Penstocks, in final6 as in round 7's): under a thing, nothing a metre and a half below him, and told to
## lie on top of it, for twelve pictures.
func test_not_under_it() -> void:
	var w := Where.new()
	await w.open(holder, tree)
	var s: Session = w.session
	for e: Array in [[Vector3(-25.308, 5.569, -26.564), Vector3(-25.297, 5.0, -26.571)], [Vector3(-38.845, 2.62, -6.27), Vector3(-38.832, 2.307, -6.221)], [Vector3(1.804, 3.845, 36.606), Vector3(1.852, 3.2, 36.594)], [Vector3(15.91, 4.75, -23.2), Vector3(15.52, 5.04, -23.24)]]:
		s.fall._shown = e[0]
		check(s.sim.wq.ray(e[0], (e[1] as Vector3) + Vector3.UP * 0.03), "there is something between %s and %s" % e)
		var q: Vector3 = s.fall._under_him(e[1])
		check(not s.sim.wq.ray(e[0], q + Vector3.UP * 0.03), "still between: %s" % q)
		check(absf(q.x - e[0].x) < 0.1 and absf(q.z - e[0].z) < 0.1, "somewhere else: %s" % q)
