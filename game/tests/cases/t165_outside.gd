extends TestCase
## Nobody who comes over the edge of the place falls out of the world (the prover's 16 runs of Nov 29: eleven fell below it, four lay inside the Gatehouse's open shell, and somebody could have
## come over the low wall by the levee). Written before the level: the Gatehouse is a house (a roof as it is drawn, a back), behind every wall there is ground as it is drawn, the side walls are
## as high as their coping all along. What cannot be met from the place is what is asked for here; what is ridden may not move (tools/level/same.py says so).

const UP := Vector3.UP


func _level() -> Array:
	var lv := Level.new()
	lv.auto_load = false
	lv.visuals = false
	holder.add_child(lv)
	lv.load_level()
	await tree.physics_frame
	await tree.physics_frame
	return [lv, WorldQuery.new(holder.get_world_3d())]


func test_ground_behind_every_wall() -> void:
	var l := await _level()
	var wq: WorldQuery = l[1]
	var none := 0
	var n := 0
	# a ring round the place, 30 metres wide: west, east, and north of it
	var x := -81.0
	while x < 97.0:
		var z := -88.0
		while z < 35.5:
			if x < -52.2 or x > 67.7 or z < (-58.2 if x > -36.2 and x < 0.2 else (-50.8 if x <= -36.2 else (-55.8 if x < 47.2 else -53.8))):
				n += 1
				if not wq.ray(Vector3(x + 0.013, 60.0, z + 0.017), Vector3(x + 0.11, -80.0, z + 0.07)):
					none += 1
					if none < 6:
						info["nothing at %d" % none] = Vector3(x, 0, z)
				elif z > -70.0 and x > -70.0 and x < 80.0:
					# near the walls it is ground, lower than their tops, and level enough to lie on
					check(wq.hit_pos.y > -4.0 and (wq.hit_pos.y < 7.3 or wq.hit_n.y > 0.5), "at (%.1f, %.1f): %.2f" % [x, z, wq.hit_pos.y])
			z += 1.7
		x += 1.7
	check(n > 3000, "%d places" % n)
	check(none == 0, "nothing under %d of %d places behind the walls" % [none, n])


## From the ground behind them nobody comes under the walls (they end a hand's breadth under the plaza, the land outside is lower): along all of them, a metre before their outer side.
func test_nobody_comes_under_the_walls() -> void:
	var l := await _level()
	var wq: WorldQuery = l[1]
	var probes: Array = []
	for k in 124:
		var z := -50.0 + k * 0.7
		if z < 36.3:
			probes.append([Vector3(-53.1, 0, z), Vector3.RIGHT])
			probes.append([Vector3(68.6, 0, z), Vector3.LEFT])
	for k in 68:
		for q: Array in [[-51.3 + k * 0.22, -51.6], [-35.7 + k * 0.52, -59.0], [0.5 + k * 0.685, -56.6], [47.9 + k * 0.28, -54.6], [47.9 + k * 0.28, -53.75]]:
			probes.append([Vector3(q[0], 0, q[1]), Vector3.BACK])
	for k in 14:
		probes.append([Vector3(-37.0, 0, -57.8 + k * 0.5), Vector3.RIGHT])
		if k < 5:
			probes.append([Vector3(1.0, 0, -57.8 + k * 0.45), Vector3.LEFT])
		probes.append([Vector3(48.6, 0, -55.4 + k * 0.12), Vector3.LEFT])
	var open := 0
	for q: Array in probes:
		var p: Vector3 = q[0]
		if not wq.ray(Vector3(p.x + 0.013, 4.95 if p.z < -50.0 else 60.0, p.z + 0.011), Vector3(p.x + 0.013, -30.0, p.z + 0.011)):
			open += 1
			continue
		var g := wq.hit_pos
		for h: float in [0.04, 0.2, 0.45]:
			if not wq.ray(g + UP * h, g + UP * h + (q[1] as Vector3) * 1.95):
				open += 1
				if open < 8:
					info["open %d" % open] = g + UP * h
	check(open == 0, "%d of %d ways under the walls" % [open, probes.size() * 3])


## The side walls stand on something where the ground behind them is lower than they reach down (the prover's two "below" at (-51.7, -2.6, 32.4)).
func test_the_side_walls_stand_on_something() -> void:
	var l := await _level()
	var wq: WorldQuery = l[1]
	for x: float in [-52.0, -51.8, -51.6, 67.1, 67.3, 67.5]:
		for k in 11:
			var z := 28.6 + k * 0.78
			for y: float in [-0.9, -1.8, -2.6, -3.6]:
				# in solid: a wall within 0.6 m to both sides
				check(wq.ray(Vector3(x, y, z), Vector3(x - 0.6, y, z)) and wq.ray(Vector3(x, y, z), Vector3(x + 0.6, y, z)), "nothing at (%.1f, %.1f, %.1f)" % [x, y, z])


func test_the_gatehouse_is_a_house() -> void:
	var l := await _level()
	var wq: WorldQuery = l[1]
	# from above: a roof everywhere over its walls (its eaves stand out half a metre and are as thin as a hair: not solid since the prover's "inside" under one, Nov 30), steeper than 35 degrees
	var x := -35.9
	while x < -0.1:
		var z := -57.9
		while z < -50.05:
			var hit := wq.ray(Vector3(x + 0.013, 40.0, z + 0.017), Vector3(x + 0.013, -20.0, z + 0.017))
			check(hit and wq.hit_pos.y > 15.45 and wq.hit_pos.y < 18.6 and wq.hit_n.y < cos(deg_to_rad(35.0)), "no roof at (%.1f, %.1f): %s" % [x, z, wq.hit_pos if hit else "nothing"])
			z += 0.73
		x += 1.9
	# a middle of it can be met from nowhere outside: from all sides, all heights
	var m := Vector3(-18.0, 10.0, -54.0)
	var open := 0
	for a in 48:
		for y: float in [5.4, 7.0, 9.0, 11.0, 13.0, 14.95, 15.04, 17.0, 22.0]:
			var from := m + Vector3(cos(TAU * a / 48.0) * 60.0, y - m.y, sin(TAU * a / 48.0) * 60.0)
			for d: Vector3 in [Vector3.ZERO, Vector3(12, 1.5, 0), Vector3(-12, -3, 2), Vector3(5, 4.9, -2)]:
				if not wq.ray(from, m + d):
					open += 1
	check(open == 0, "%d ways into it" % open)
	# and who is in there has a floor
	check(wq.ray(m, m + Vector3.DOWN * 20.0) and wq.hit_pos.y > 4.8, "a floor")


func test_the_side_walls_are_as_high_as_their_coping() -> void:
	var l := await _level()
	var wq: WorldQuery = l[1]
	for side: Array in [[-51.5, 1.0], [67.0, -1.0]]:
		var z := -48.0
		while z < 36.6:
			for y: float in [7.0, 7.6, 8.3, 9.0, 9.5]:
				var a := Vector3(side[0] + side[1] * 1.4, y, z)
				check(wq.ray(a, a - Vector3(side[1] * 1.7, 0, 0)) and absf(wq.hit_pos.x - side[0]) < 0.02, "open at x %.1f y %.1f z %.1f" % [side[0], y, z])
			z += 1.3


## Where somebody came over a wall of the border, or could (the prover's search for ways out, Nov 30: a pop on a curve and a ride on the wall are worth up to 2.9 m more than the keys' "needs"), something stands on it, and
## nobody stands on that: its inner face is so high, and its top leans back and falls to the inside, steeper than 45 degrees.
##   from, to (x, z, on the wall's inner face), which way it looks (x, z), how high it is at the least at the inner face (upright to there) and at the outer, and how far back that is
const CLOSED := [[Vector2(-51.5, 22.5), Vector2(-51.5, 36.7), Vector2(1, 0), 11.8, 12.6, 0.6],              # ends of the Outfall: 283 tries came over at (-52.1, 30), 10.32 m up
	[Vector2(67.0, 9.5), Vector2(67.0, 25.5), Vector2(-1, 0), 11.8, 12.6, 0.6],
	[Vector2(-51.5, 21.5), Vector2(-51.5, -39.5), Vector2(1, 0), 9.6, 11.0, 0.6],                          # the west wall
	[Vector2(-51.5, -40.5), Vector2(-51.5, -49.4), Vector2(1, 0), 9.6, 11.8, 1.4],                        # the corner at the top of the fish ladder: 342 of 14,400 came over
	[Vector2(-50.4, -50.0), Vector2(-44.5, -50.0), Vector2(0, 1), 9.6, 11.8, 1.4],
	[Vector2(-43.5, -50.0), Vector2(-36.8, -50.0), Vector2(0, 1), 9.6, 11.0, 0.6]]


func test_nobody_comes_over_the_border() -> void:
	var l := await _level()
	var wq: WorldQuery = l[1]
	for w: Array in CLOSED:
		var a: Vector2 = w[0]
		var b: Vector2 = w[1]
		var n := Vector3(w[2].x, 0.0, w[2].y)
		var lo: float = w[3]
		var hi: float = w[4]
		var depth: float = w[5]
		var steps := int(ceil(a.distance_to(b) / 0.7))
		for k in steps + 1:
			var q := a.lerp(b, float(k) / steps)
			var f := Vector3(q.x, 0.0, q.y)
			var y := 9.7
			while y < lo - 0.05:
				var from := f + n * 1.4 + UP * y
				check(wq.ray(from, from - n * 1.7) and absf((wq.hit_pos - f).dot(n)) < 0.02, "open at (%.1f, %.1f, %.1f)" % [f.x, y, f.z])
				y += 0.3
			for share: float in [0.05, 0.25, 0.5, 0.75, 0.95]:
				var d := share * depth
				var top := f - n * d + UP * 30.0
				var hit := wq.ray(top, top + Vector3.DOWN * 30.0)
				var want := lo + (hi - lo) * share - 0.04
				check(hit and wq.hit_pos.y > want and wq.hit_n.y < cos(deg_to_rad(45.0)) and wq.hit_n.dot(n) > 0.5, "top of it at (%.1f, %.1f), %.2f behind its face: %s %s, at least %.2f" % [f.x, f.z, d, wq.hit_pos if hit else "nothing", wq.hit_n if hit else Vector3.ZERO, want])


## The round edge over the spillway ends at the parapet's ramp: beside the ramp's side nothing is left of it that one could stand on (the prover's fall at (60.03, 4.49, -40.47)).
func test_no_sliver_at_the_upper_haul_gap() -> void:
	var l := await _level()
	var wq: WorldQuery = l[1]
	var bad := 0
	var z := -41.45
	while z < -39.98:
		var x := 60.003
		var y0 := -INF
		var deg0 := 90.0
		while x < 60.22:
			if wq.ray(Vector3(x, 6.5, z), Vector3(x, 2.0, z)):
				# (something that is not steep, and a step up of more than half a hand's breadth a finger further on: that is the sliver before the ramp's side)
				if deg0 < 60.0 and wq.hit_pos.y - y0 > 0.05:
					bad += 1
					if bad < 5:
						info["sliver %d" % bad] = [Vector3(x, y0, z).snapped(Vector3.ONE * 0.001), "%.0f degrees, then %.2f up" % [deg0, wq.hit_pos.y - y0]]
				y0 = wq.hit_pos.y
				deg0 = rad_to_deg(wq.hit_n.angle_to(UP))
			x += 0.004
		z += 0.047
	check(bad == 0, "%d places where a wall stands on the round edge" % bad)


## (they were 0.90 m high, higher than anybody pops, with a number all the same)
func test_the_crates_can_be_landed_on() -> void:
	var l := await _level()
	var lv: Level = l[0]
	var wq: WorldQuery = l[1]
	check(wq.ray(Vector3(42.6, 5.0, -18.2), Vector3(42.6, 2.7, -18.2)) and absf(wq.hit_pos.y - 3.03) < 0.01, "0.43 m high")
	check(lv.group_name(wq.hit_group) == "Crates", "with their number")


## The slab over the mouth of the draft trench is not hollow to who looks down in it from just under it (SkaterSim._meet takes what it sees from 0.22 m over his board for the top of something low).
func test_the_slab_over_the_trench_is_not_hollow() -> void:
	var l := await _level()
	var wq: WorldQuery = l[1]
	var bad := 0
	var n := 0
	for a in 40:
		for d: float in [0.06, 0.1, 0.16, 0.3, 0.6]:
			var at := Vector3(29.0, 0.0, -9.0) + Vector3(sin(TAU * (a - 20) / 160.0), 0, cos(TAU * (a - 20) / 160.0)) * (4.8 + d)
			if at.x < 24.1 or at.x > 33.9 or at.z > 0.4 or at.z < -6.5:
				continue
			for y: float in [2.12, 2.14, 2.17, 2.18, 2.20, 2.23, 2.249]:
				var b := Vector3(at.x, y, at.z)
				n += 1
				if wq.ray(b + UP * 0.22, b - UP * 0.05) and wq.hit_n.y > 0.8 and wq.hit_pos.y - y < 0.14:
					bad += 1
	check(n > 300, "%d places" % n)
	check(bad == 0, "in %d of %d places the soffit looks like the top of something low" % [bad, n])
