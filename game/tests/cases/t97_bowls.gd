extends TestCase
## Bowls give air, and let go of him (rounds/02/critic/verdict.md 9.3: "rolling into the basin from its rim, with nothing but Space held down the wall and let go at the lip, gives
## 1.5 m above the lip three times in a row; every bowl can be left by W from rest within three walls"). On the level itself. Written before the code: 0 of 23 and 2 of 23.

const TRY := preload("res://tests/bowl_try.gd")
const DT_ := 1.0 / 120.0
const BOWLS := ["Basin", "Pit One", "Pit Two", "Gate Pier", "Intake Nose"]


func test_bowls() -> void:
	var lv := Level.new()
	lv.auto_load = false
	lv.visuals = false
	holder.add_child(lv)
	lv.load_level()
	await tree.physics_frame
	await tree.physics_frame
	var wq := WorldQuery.new(holder.get_world_3d())
	var sim := SkaterSim.new()
	sim.setup(wq, lv.edges)
	sim.water = lv.meta.get("water", [])
	var rows := {}
	var three := 0
	var first := 0
	var n := 0
	for P: EdgeSet.Poly in lv.edges.polys:
		if P.kind != "coping" or P.length < 2.5 or not BOWLS.any(func(b): return String(P.name).begins_with(b)):
			continue
		var c: Vector3 = lv.edges.at(P.id, P.length * 0.5)[0]
		var o := P.out_at(P.length * 0.5)
		var foot := TRY._floor(wq, c, o)
		if o.length() < 0.5 or not foot.is_finite() or not wq.ray(c - o * 1.4 + Vector3.UP * 0.5, c - o * 1.4 - Vector3.UP * 0.5) or wq.hit_n.y < 0.97 or absf(wq.hit_pos.y - c.y) > 0.12:
			continue
		var deck := wq.hit_pos
		n += 1
		var r := TRY._drop(sim, lv, deck, o, 0)
		var w := TRY._w(sim, foot, o, c)
		rows["%d %s" % [P.id, P.name]] = [r.airs, r.how, "W: %d walls%s" % [w.walls, w.how]]
		first += int(not r.airs.is_empty() and float(r.airs[0]) >= 1.5)
		three += int(r.airs.size() >= 3 and float(r.airs.slice(0, 3).min()) >= 1.5)
		check(w.out and w.walls <= 3, "%s: by W, from rest: %s after %d walls%s" % [P.name, "out" if w.out else "not out", w.walls, w.how])
		check(r.airs.is_empty() or float(r.airs.max()) <= 4.0, "%s: %s" % [P.name, r.airs])
		check(not r.airs.is_empty() and float(r.airs[0]) >= 0.8, "%s: the first: %s %s" % [P.name, r.airs, r.how])
	info["rows"] = rows
	info["first air 1.5 m and more; three of them"] = [first, three, n]
	check(n >= 8, "%d bowls" % n)
	# (the critic: three in a row out of every bowl with nothing but Space. One start of each is luck, the next test has the share of them)
	check(first >= int(n * 0.65), "a first air of 1.5 m at %d of %d: %s" % [first, n, str(rows).left(600)])
	check(three >= 8, "three in a row at %d of %d: %s" % [three, n, str(rows).left(600)])


## Not one line of each bowl that happens to come off: from both sides of the middle of its coping, straight in and 8 degrees off, Space and nothing else.
## (Nov 28: 14 of 100 such starts had three airs of 1.5 m before he went straight up a wall with the stick left alone and kept some of what a landing takes.)
func test_three_airs_from_anywhere_on_a_rim() -> void:
	var lv := Level.new()
	lv.auto_load = false
	lv.visuals = false
	holder.add_child(lv)
	lv.load_level()
	await tree.physics_frame
	await tree.physics_frame
	var wq := WorldQuery.new(holder.get_world_3d())
	var sim := SkaterSim.new()
	sim.setup(wq, lv.edges)
	sim.water = lv.meta.get("water", [])
	var n := 0
	var got := [0, 0, 0]
	var by := {}
	for P: EdgeSet.Poly in lv.edges.polys:
		if P.kind != "coping" or P.length < 2.5 or not BOWLS.any(func(b): return String(P.name).begins_with(b)):
			continue
		var c: Vector3 = lv.edges.at(P.id, P.length * 0.5)[0]
		var o := P.out_at(P.length * 0.5)
		if o.length() < 0.5 or not TRY._floor(wq, c, o).is_finite() or not wq.ray(c - o * 1.4 + Vector3.UP * 0.5, c - o * 1.4 - Vector3.UP * 0.5) or wq.hit_n.y < 0.97 or absf(wq.hit_pos.y - c.y) > 0.12:
			continue
		var deck := wq.hit_pos
		var three := 0
		for sx: float in [-0.7, 0.7]:
			for deg: float in [-8.0, 0.0, 8.0]:
				var r := TRY._drop(sim, lv, deck + o.cross(Vector3.UP) * sx, o.rotated(Vector3.UP, deg_to_rad(deg)), 0)
				n += 1
				for k in 3:
					got[k] += int(r.airs.size() > k and float(r.airs.slice(0, k + 1).min()) >= 1.5)
				three += int(r.airs.size() >= 3 and float(r.airs.slice(0, 3).min()) >= 1.5)
				check(r.airs.is_empty() or float(r.airs.max()) <= 4.2, "%s: %s" % [P.name, r.airs])
		by["%d %s" % [P.id, P.name]] = three
	info["starts; one, two, three airs of 1.5 m"] = [n, got]
	info["three, of six starts"] = by
	check(n >= 48, "%d starts" % n)
	check(got[0] >= int(n * 0.75) and got[1] >= int(n * 0.5) and got[2] >= int(n * 0.4), "of %d starts: one %d, two %d, three %d: %s" % [n, got[0], got[1], got[2], by])


## Straight up: whoever is crouched on a wall with a coping over him and leaves the stick alone leaves the lip square to it, from 30 degrees off; with the stick he goes where he steers.
func test_straight_up_a_wall_with_the_stick_left_alone() -> void:
	var k := TestKit.new(holder)
	k.plane("smooth", -60, -60, 60, 40)
	k.quarter("smooth", Vector3(0, 0, -10), Vector3(0, 0, -1), 60.0, 2.4, 86.0, 3.0)
	var sim := await make_sim(k)
	for deg: float in [0.0, 15.0, 30.0]:
		for hold: bool in [true, false]:
			var d := deg_to_rad(deg)
			sim.reset(Vector3(-4.0, 0, -4.0), Vector3(sin(d), 0, -cos(d)), 8.0)
			sim.push_rest = 9.0
			var at := [INF]
			run(sim, 2.5, [[0.1, "pop", hold]], 60, func(s):
				for e in s.events:
					if e.e == "air" and at[0] == INF:
						at[0] = rad_to_deg(atan2(absf(s.vel.x), s.vel.y))
				s.events.clear())
			info["%.0f degrees off, %s" % [deg, "crouched" if hold else "standing"]] = snappedf(at[0], 0.1)
			if hold:
				check(at[0] < maxf(deg * 0.3, 1.0), "%.0f degrees off: leaves the lip %.1f degrees off straight up" % [deg, at[0]])
			elif deg > 0.0:
				check(at[0] > deg * 0.8, "standing, %.0f degrees off: nobody turns him (%.1f)" % [deg, at[0]])


## A clean landing back in the wall takes half of what it took: never more speed than he came down with.
func test_a_landing_in_the_wall_keeps_half() -> void:
	var k := TestKit.new(holder)
	k.plane("smooth", -60, -60, 60, 40)
	k.quarter("smooth", Vector3(0, 0, -10), Vector3(0, 0, -1), 60.0, 2.2, 86.0, 3.0)
	var sim := await make_sim(k)
	var seen := 0
	for v: float in [7.5, 8.5, 9.3]:
		sim.reset(Vector3(0, 0, -3.0), Vector3(0, 0, -1), v)
		sim.push_rest = 9.0
		var got: Array = [[]]
		for i in 400:
			var was := sim.vel
			sim.tick(SimInput.new(), 1.0 / 120.0)
			for e in sim.events:
				if e.e == "land" and got[0].is_empty() and sim.up.y > 0.15 and sim.up.y < 0.97:
					got[0] = [was.length(), 0.0, was.slide(sim.up).length(), sim.pos.y]
			sim.events.clear()
			if not got[0].is_empty():
				# (given back over a fifth of a second: what he has then, at the height he landed at)
				for j in 26:
					sim.tick(SimInput.new(), 1.0 / 120.0)
				got[0][1] = sqrt(maxf(sim.vel.length_squared() + 2.0 * SkaterSim.G * (sim.pos.y - float(got[0][3])), 0.0))
				break
		info["%.1f m/s" % v] = got[0].map(func(x): return snappedf(x, 0.01))
		if got[0].is_empty():
			continue
		seen += 1
		check(got[0][1] <= got[0][0] + 0.05, "%.1f m/s: comes out of the landing with %.2f of %.2f m/s" % [v, got[0][1], got[0][0]])
		check(got[0][1] >= lerpf(got[0][2], got[0][0], 0.3), "%.1f m/s: keeps %.2f between %.2f and %.2f" % [v, got[0][1], got[0][2], got[0][0]])
	check(seen >= 2, "only %d landings in the wall" % seen)


## Off a wall he comes back nose first by himself, whatever the curve is (main, Nov 28: "a player gets one or the other by a centimetre of curve, which nobody can understand"); with the
## back (S) held from before he leaves until the top he comes to fakie. Curves of 1.8 to 3.0 m, three speeds, straight and drifting.
func test_he_comes_back_nose_first() -> void:
	var k := TestKit.new(holder)
	k.plane("smooth", -60, -60, 360, 60)
	var rs := [1.8, 2.0, 2.2, 2.5, 3.0]
	for i in rs.size():
		k.quarter("smooth", Vector3(70.0 * i, 0, -10), Vector3(0, 0, -1), 60.0, rs[i], 86.0, 3.0)
	var sim := await make_sim(k)
	var n := 0
	var flats := 0
	for i in rs.size():
		for extra: float in [0.6, 1.4, 2.4]:
			for deg: float in [0.0, 14.0]:
				for way: int in [0, 1, 2]:
					# 0: nothing; 1: S from before the pop to the top; 2: S let go of half way up
					var v := sqrt(2.0 * SkaterSim.G * (float(rs[i]) + extra))
					var d := deg_to_rad(deg)
					sim.reset(Vector3(70.0 * i - 6.0, 0, -6.0), Vector3(sin(d), 0, -cos(d)), v)
					sim.push_rest = 9.0
					var inp := SimInput.new()
					var got := {}
					var out := {}
					for t in 420:
						if sim.state == SkaterSim.S.RIDE and sim.up.y < 0.7 and sim.vel.y > 0.0:
							inp.pop = sim.pos.y < float(rs[i]) * 0.93 - 0.10
							inp.y = -1.0 if way > 0 and sim.up.y < 0.5 else 0.0
						elif sim.state == SkaterSim.S.AIR:
							inp.pop = false
							if way == 2 and sim.air_t > 0.12 or sim.vel.y < -0.2:
								inp.y = 0.0
						sim.tick(inp, DT_)
						for e in sim.events:
							if e.e == "air" and bool(e.vert) and out.is_empty():
								out = e
							elif e.e == "land" and not out.is_empty() and got.is_empty():
								got = e
						sim.events.clear()
						if not got.is_empty() or sim.state == SkaterSim.S.BAIL:
							break
					var what := "%.1f m, %.1f m over it, %.0f degrees, %s" % [rs[i], extra, deg, ["nothing", "S held", "S let go"][way]]
					if out.is_empty() or got.is_empty():
						check(false, what + ": no air off it, or no landing")
						continue
					n += 1
					if (got.up as Vector3).y > 0.93:
						flats += 1
						continue
					info[what] = "%s, air %.2f s, down on n.y %.2f" % ["fakie" if got.fakie else "nose first", got.air, (got.up as Vector3).y]
					if float(got.air) < 0.50:
						continue
					check(bool(got.fakie) == (way == 1), what + ": comes down %s" % ["fakie" if got.fakie else "nose first"])
					check(bool(got.get("to_fakie", false)) == (way == 1), what + ": and is%s told so" % [" not" if way == 1 else ""])
	check(n >= 80 and flats < 12, "%d airs, %d of them past it on to the flat" % [n, flats])

