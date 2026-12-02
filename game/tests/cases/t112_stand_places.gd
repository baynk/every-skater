extends TestCase
## The prover's 300 places (walls, corners, the foot and the top of kerbs, open ground; stand_places.json), each at 30, 60 and 120 pictures a second: whoever is
## braked to a standstill there stands, also with a truck on another slab or over an edge, and whatever he then does but W or Shift, nobody pushes by himself.
## (Nov 28: 42 of the 300 stood at 0.00 m/s and were off by themselves when S was let go, 16 stopped standing in turning round.)
## Written before the code.

const TRY := preload("res://tests/stand_try.gd")


func _go(fps: int) -> void:
	var lv := Level.new()
	lv.auto_load = false
	lv.visuals = false
	holder.add_child(lv)
	lv.load_level()
	await tree.physics_frame
	await tree.physics_frame
	var sim := SkaterSim.new()
	sim.setup(WorldQuery.new(holder.get_world_3d()), lv.edges)
	sim.water = lv.meta.get("water", [])
	var n := {"places": 0, "stood": 0, "turned right round": 0, "went over an edge": 0}
	var worst := []
	var bad := {"own": [], "ended": [], "fell": [], "not away": [], "did not stand": [], "wandered": []}
	for p: Dictionary in TRY.places():
		var r := TRY.go(sim, p, fps)
		var w := "%d %s" % [p.i, p.kind]
		n.places += 1
		worst.append(r.worst)
		n.stood += int(r.stood)
		if not r.stood: bad["did not stand"].append("%s: %s" % [w, r.why])
		if r.own > 0: bad.own.append(w)
		for e: String in r.ended:
			if not e.begins_with("air"): bad.ended.append("%s: %s" % [w, e])
		n["went over an edge"] += int(r.ended.any(func(e): return e.begins_with("air")))
		if r.fell != "": bad.fell.append("%s: %s" % [w, r.fell])
		if r.stood and r.fell == "":
			n["turned right round"] += int(absf(r.yaw[0]) > 359.0 and absf(r.yaw[1]) > 359.0)
			if r.away < 1.5: bad["not away"].append(w)
			if r.moved > 0.6 and r.ended.is_empty(): bad.wandered.append("%s: %.2f m" % [w, r.moved])
	info["of them"] = n
	worst.sort()
	info["dearest tick of each (us): middle, 90 %, 99 %, most"] = [worst[worst.size() / 2], worst[int(worst.size() * 0.9)], worst[int(worst.size() * 0.99)], worst[-1]]
	info["did not stand"] = bad["did not stand"]
	check(n.stood >= 297, "stood at %d of %d: %s" % [n.stood, n.places, "; ".join(bad["did not stand"].slice(0, 8))])
	check(bad.own.is_empty(), "%d pushed by themselves: %s" % [bad.own.size(), ", ".join(bad.own.slice(0, 20))])
	check(bad.ended.is_empty(), "%d stopped standing by themselves: %s" % [bad.ended.size(), ", ".join(bad.ended.slice(0, 20))])
	check(bad.fell.is_empty(), "%d fell: %s" % [bad.fell.size(), bad.fell])
	check(bad.wandered.is_empty(), "%d wandered: %s" % [bad.wandered.size(), bad.wandered])
	check(bad["not away"].size() <= 1, "%d did not get away: %s" % [bad["not away"].size(), bad["not away"]])
	# (the rest is stopped by an edge or a wall on one side, and turns the other way)
	check(n["turned right round"] >= 280, "%d turned right round both ways" % n["turned right round"])


func test_at_30() -> void:
	await _go(30)


func test_at_60() -> void:
	await _go(60)


func test_at_120() -> void:
	await _go(120)
