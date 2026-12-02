extends TestCase
## The score rewards long, hard, varied lines; a fall loses the line; cheap points do not add up.
## Written before the score.

const F := Vector3(0, 0, -1)


func _kit() -> TestKit:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -200, 80, 80)
	# four ledges in a row, 12 m apart, each its own obstacle
	for i in 4:
		k.group = i + 1
		k.box("granite", Vector3(0.0, 0, -20.0 - i * 18.0), Vector3(0.6, 0.42, -14.0 - i * 18.0), true)
	k.group = 0
	return k


func _score(sim: SkaterSim) -> LineScore:
	var sc := LineScore.new()
	sc.setup(sim, {})
	sc.start(120.0)
	return sc


func _go(sim: SkaterSim, sc: LineScore, secs: float, script: Array = []) -> Array:
	var ev: Array = []
	run(sim, secs, script, 60, func(s):
		for e in s.events:
			ev.append(e)
			sc.on_event(e)
		s.events.clear()
		sc.tick(1.0 / 120.0))
	return ev


func test_flat_ollie_is_worth_little_and_banks() -> void:
	var sim := await make_sim(_kit())
	var sc := _score(sim)
	sim.reset(Vector3(20, 0, 60), F, 6.0)
	_go(sim, sc, 1.6, [[0.1, "pop", true], [0.4, "pop", false]])
	check(sc.open, "a landed ollie should open a line")
	_go(sim, sc, 4.0)
	check(not sc.open, "nothing done for four seconds: the line banks itself")
	between(sc.total, 1, 40, "a flat ollie")


func test_repeats_pay_less_each_time() -> void:
	var sim := await make_sim(_kit())
	var sc := _score(sim)
	var pts: Array = []
	for i in 5:
		sim.reset(Vector3(20, 0, 60), F, 6.0)
		var before := sc.total
		_go(sim, sc, 1.7, [[0.1, "pop", true], [0.4, "pop", false], [0.46, "flip", true], [0.55, "flip", false]])
		_go(sim, sc, 4.0)
		pts.append(sc.total - before)
	check(pts[0] > 80, "a kickflip on flat pays: %d" % pts[0])
	# (was 0.6, 0.3 and 0.12: the first critic had nothing left to do after a minute; the cheap loops below are still closed)
	near(float(pts[1]) / pts[0], 0.7, 0.08, "second time")
	near(float(pts[2]) / pts[0], 0.5, 0.08, "third time")
	check(float(pts[4]) / pts[0] <= 0.22, "fifth time pays little: %d of %d" % [pts[4], pts[0]])
	check(pts[4] >= 10, "but something: %d" % pts[4])
	info["kickflips"] = pts


func test_obstacles_multiply() -> void:
	var sim := await make_sim(_kit())
	var sc := _score(sim)
	# synthetic events: three different ledges in one line, each ground in another way, and the same way
	sim.reset(Vector3(20, 0, 60), F, 6.0)
	for g in [1, 2, 3]:
		_fake_grind(sc, g, 2.5, ["5050", "nose", "smith"][g - 1])
	check(sc.mult == 3, "three obstacles, times three: %d" % sc.mult)
	var one := _score(sim)
	for g in [1, 2, 3]:
		_fake_grind(one, g, 2.5)
	var same := _score(sim)
	for g in [1, 1, 1]:
		_fake_grind(same, g, 2.5)
	check(same.mult == 1, "one obstacle three times, times one: %d" % same.mult)
	check(sc.value() > same.value() * 4, "varied line %d should be worth far more than the same ledge three times %d" % [sc.value(), same.value()])
	check(one.value() > same.value() * 3 and sc.value() > one.value(), "three ledges in one way %d: more than one ledge three times %d, less than in three ways %d" % [one.value(), same.value(), sc.value()])
	info["varied"] = sc.value()
	info["same"] = same.value()


func _fake_grind(sc: LineScore, g: int, length: float, type := "5050") -> void:
	sc.on_event({"e": "air", "t": 0.0, "pos": Vector3.ZERO, "kind": "pop", "vert": false})
	sc.on_event({"e": "lock", "t": 0.5, "pos": Vector3.ZERO, "type": type, "fs": true, "group": g, "kind": "ledge", "speed": 5.0, "spin": 0.0, "poly": g, "ground": false})
	sc.on_event({"e": "grind_end", "t": 1.0, "pos": Vector3.ZERO, "why": "pop", "type": type, "dur": 0.5, "len": length, "poly": g, "fs": true, "group": g})
	sc.on_event({"e": "air", "t": 1.0, "pos": Vector3.ZERO, "kind": "pop", "vert": false})
	sc.on_event({"e": "land", "t": 1.5, "pos": Vector3.ZERO, "quality": 2, "spin": 0.0, "air": 0.5, "height": 0.4, "dist": 2.0, "kind": "pop", "vert": false, "fakie": false, "drop": 0.0})


func test_fall_loses_the_line_and_only_the_line() -> void:
	var sim := await make_sim(_kit())
	var sc := _score(sim)
	_fake_grind(sc, 1, 3.0)
	sc.bank()
	var t := sc.total
	check(t > 0, "banked something")
	_fake_grind(sc, 2, 3.0)
	_fake_grind(sc, 3, 3.0)
	sc.on_event({"e": "bail", "t": 3.0, "pos": Vector3.ZERO, "why": "Hit the wall"})
	check(sc.total == t, "a fall must not touch what is banked")
	check(not sc.open and sc.value() == 0, "a fall empties the line")


## What is counted stays counted: a knock keeps the line (since round 4; from Nov 27 to 29 it ended it at half of it, and "a light touch takes half of the line" was the worst thing for the fresh
## critic), a second one at once ends it and pays it. (More of it in t170.)
func test_a_stumble_keeps_the_line() -> void:
	var sim := await make_sim(_kit())
	var a := _score(sim)
	_fake_grind(a, 1, 3.0)
	_fake_grind(a, 2, 3.0)
	var v := a.value()
	a.feed.clear()
	a.on_event({"e": "stumble", "t": 3.0, "pos": Vector3.ZERO, "why": "Knocked the edge"})
	check(a.open and a.value() == v and a.total == 0, "a stumble keeps the line: %d of %d" % [a.value(), v])
	a.on_event({"e": "stumble", "t": 3.5, "pos": Vector3.ZERO, "why": "Knocked the edge"})
	near(a.total, v, 0.5, "what was in the line at the second")
	check(not a.open, "a second one ends the line")
	var told := ""
	for f in a.feed:
		if f.k == "bank":
			told = String(f.get("cause", ""))
	check(told == "Knocked the edge", "the screen is told what ended it: '%s'" % told)


func test_sketchy_pays_less() -> void:
	var sim := await make_sim(_kit())
	var v := []
	for q in [2, 1, 0]:
		var sc := _score(sim)
		sc.on_event({"e": "air", "t": 0.0, "pos": Vector3.ZERO, "kind": "pop", "vert": false})
		sc.on_event({"e": "flip", "t": 0.1, "pos": Vector3.ZERO, "id": "kickflip"})
		sc.on_event({"e": "catch", "t": 0.4, "pos": Vector3.ZERO, "id": "kickflip", "n": 1, "clean": false, "to_land": 0.1})
		sc.on_event({"e": "land", "t": 0.5, "pos": Vector3.ZERO, "quality": q, "spin": 0.0, "air": 0.5, "height": 0.4, "dist": 2.0, "kind": "pop", "vert": false, "fakie": false, "drop": 0.0})
		v.append(sc.value())
	check(v[0] > v[1] and v[1] > v[2], "landing quality orders the pay: %s" % [v])
	near(float(v[2]) / v[0], 0.4, 0.08, "sketchy landing")


func test_real_line_over_three_ledges() -> void:
	var sim := await make_sim(_kit())
	var sc := _score(sim)
	sim.reset(Vector3(-0.42, 0, -2.5), Vector3(sin(deg_to_rad(2.0)), 0, -cos(deg_to_rad(2.0))), 6.5)
	var script: Array = []
	# (0.15 s later than it was: jumps are as quick as tracked ones now, t42_air.gd)
	var ev := _go(sim, sc, 3.2, [[0.90, "pop", true], [1.30, "pop", false], [1.42, "lock", true], [2.6, "lock", false]])
	var locked := false
	for e in ev:
		if e.e == "lock": locked = true
	check(locked, "reached the first ledge")
	check(sc.mult >= 1 and sc.value() > 100, "a ledge pays: %d x %d" % [sc.value(), sc.mult])


func test_horn_lets_the_trick_finish_but_not_start_another() -> void:
	var sim := await make_sim(_kit())
	var sc := _score(sim)
	sc.start(1.0)
	sim.reset(Vector3(20, 0, 60), F, 6.0)
	_go(sim, sc, 3.0, [[0.5, "pop", true], [0.85, "pop", false], [0.9, "flip", true], [1.0, "flip", false]])
	check(sc.over, "the run is over once the last trick is down")
	check(sc.total > 50, "the trick in the air at the horn counts: %d" % sc.total)
	var t := sc.total
	_go(sim, sc, 3.0, [[0.1, "pop", true], [0.5, "pop", false], [0.55, "flip", true], [0.65, "flip", false]])
	check(sc.total == t, "nothing counts after that")


func test_names() -> void:
	var sim := await make_sim(_kit())
	var sc := _score(sim)
	check(sc.air_name({"stance": "", "spin": 180, "fs": true, "flips": [["kickflip", 1]], "grabs": [], "vert": false, "kind": "pop"}) == "Frontside Flip", "fs flip")
	check(sc.air_name({"stance": "", "spin": 0, "fs": true, "flips": [], "grabs": [], "vert": false, "kind": "pop"}) == "Ollie", "ollie")
	check(sc.air_name({"stance": "Nollie", "spin": 0, "fs": true, "flips": [["heelflip", 1]], "grabs": [], "vert": false, "kind": "pop"}) == "Nollie Heelflip", "nollie heelflip")
	check(sc.air_name({"stance": "Switch", "spin": 360, "fs": false, "flips": [], "grabs": ["indy"], "vert": false, "kind": "pop"}) == "Switch Backside 360 Indy", "switch bs 360 indy")
	check(sc.air_name({"stance": "", "spin": 0, "fs": false, "flips": [["kickflip", 2]], "grabs": [], "vert": false, "kind": "pop"}) == "Double Kickflip", "double kickflip")
	check(sc.air_name({"stance": "", "spin": 180, "fs": false, "flips": [["shove", 1]], "grabs": [], "vert": false, "kind": "pop"}) == "Backside Bigspin", "bigspin")


## The cheapest loops: each must pay less per minute than one plain line over three obstacles.
func test_cheap_loops_do_not_pay() -> void:
	var sim := await make_sim(_kit())
	var good := _score(sim)
	for g in [1, 2, 3]:
		_fake_grind(good, g, 3.0, ["5050", "nose", "crook"][g - 1])
	good.bank()
	# ollies for a whole run, one every 0.9 s
	var ol := _score(sim)
	for i in 130:
		ol.on_event({"e": "air", "t": i * 0.9, "pos": Vector3.ZERO, "kind": "pop", "vert": false})
		ol.on_event({"e": "land", "t": i * 0.9 + 0.6, "pos": Vector3.ZERO, "quality": 2, "spin": 0.0, "air": 0.5, "height": 0.4, "dist": 2.0, "kind": "pop", "vert": false, "fakie": false, "drop": 0.0})
	ol.bank()
	check(ol.total < good.total * 0.25, "ollies all run: %d against %d" % [ol.total, good.total])
	# every flip there is, over and over, on flat
	var fl := _score(sim)
	var ids: Array = SkaterSim.FLIPS.keys()
	for i in 100:
		var id: String = ids[i % ids.size()]
		fl.on_event({"e": "air", "t": i * 1.2, "pos": Vector3.ZERO, "kind": "pop", "vert": false})
		fl.on_event({"e": "flip", "t": i * 1.2, "pos": Vector3.ZERO, "id": id})
		fl.on_event({"e": "catch", "t": i * 1.2 + 0.4, "pos": Vector3.ZERO, "id": id, "n": 1, "clean": true, "to_land": 0.1})
		fl.on_event({"e": "land", "t": i * 1.2 + 0.6, "pos": Vector3.ZERO, "quality": 2, "spin": 0.0, "air": 0.5, "height": 0.4, "dist": 2.0, "kind": "pop", "vert": false, "fakie": false, "drop": 0.0})
	fl.bank()
	check(fl.total < good.total * 2.5, "flat flips all run %d against one three-obstacle line %d" % [fl.total, good.total])
	info["line"] = good.total
	info["ollies"] = ol.total
	info["flat_flips"] = fl.total


## A stall on the coping is a trick with a name, it counts the coping as an obstacle, and bobbing on one lip pays less and less.
func test_stalls() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.group = 7
	k.quarter("smooth", Vector3(0, 0, -8), F, 12.0, 1.8, 84.0, 3.0)
	k.group = 0
	var sim := await make_sim(k)
	var sc := _score(sim)
	var got: Array = []
	for n in 4:
		sim.reset(Vector3(0, 0, -2), F, 7.0)
		sim.push_rest = 9.0
		var before := sc.total + int(sc.base)
		var inp := SimInput.new()
		var t := 0.0
		for f in int(6.5 * 120):
			t += 1.0 / 120.0
			inp.lock = t > 0.45 and t < 2.4
			inp.x = clampf(-sim.bal * 2.0 - sim.bal_v, -1.0, 1.0) if sim.state == SkaterSim.S.GRIND else 0.0
			sim.tick(inp, 1.0 / 120.0)
			for e in sim.events:
				sc.on_event(e)
			sim.events.clear()
			sc.tick(1.0 / 120.0)
		got.append(sc.total - before)
	var named := false
	for l in sc.lines:
		for it in l.items:
			named = named or it.name == "Axle Stall"
	check(named, "a stall has its name: %s" % str(sc.lines[0].items if sc.lines.size() > 0 else []))
	check(got[0] >= 90 and got[0] <= 320, "a one-second stall pays %d" % got[0])
	check(got[3] < got[0] * 0.2, "the fourth on the same lip still pays %d of %d" % [got[3], got[0]])
	check(LineScore.grind_name({"type": "board", "fs": true, "stall": true}) == "Rock to Fakie", LineScore.grind_name({"type": "board", "fs": true, "stall": true}))


func _fake_air(sc: LineScore, at: Vector3, flips: Array, grabs: Array, spin: float, stance := "", land := {}) -> void:
	sc.on_event({"e": "air", "t": 0.0, "pos": at, "kind": "pop", "vert": false})
	sc.air.stance = stance
	for f in flips:
		sc.on_event({"e": "catch", "t": 0.4, "pos": at, "id": f[0], "n": f[1], "clean": true, "to_land": 0.1})
	for g in grabs:
		sc.on_event({"e": "grab", "t": 0.3, "pos": at, "id": g})
		sc.on_event({"e": "grab_end", "t": 0.5, "pos": at, "id": g, "dur": 0.2})
	var e := {"e": "land", "t": 0.6, "pos": at, "quality": 2, "spin": spin, "air": 0.6, "height": 0.4, "dist": 2.0, "kind": "pop", "vert": false, "fakie": false, "drop": 0.0, "group": 0}
	e.merge(land, true)
	sc.on_event(e)


## Found by a program: a new mix of stance, turn, flip and grab at every landing, all on one patch of ground.
func test_mixing_names_on_flat_does_not_pay() -> void:
	var sim := await make_sim(_kit())
	var good := _score(sim)
	for g in [1, 2, 3]:
		_fake_grind(good, g, 3.0, ["5050", "nose", "crook"][g - 1])
	good.bank()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var ids: Array = SkaterSim.FLIPS.keys()
	var gr: Array = SkaterSim.GRABS.keys()
	for banks in 2:
		var sc := _score(sim)
		var names := {}
		for i in 90:
			var flips := [[ids[rng.randi() % ids.size()], 1 + rng.randi() % 2]] if rng.randf() < 0.8 else []
			var grabs := [gr[rng.randi() % gr.size()]] if rng.randf() < 0.4 else []
			_fake_air(sc, Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2)), flips, grabs, 180.0 * (rng.randi() % 4), ["", "Switch", "Nollie", "Fakie"][rng.randi() % 4])
			for it in sc.items:
				names[it.name] = true
			if banks:
				sc.bank()
		sc.bank()
		info["mash%d" % banks] = sc.total
		check(sc.total < good.total, "90 tricks on one spot, %d different: %d against one three-obstacle line %d" % [names.size(), sc.total, good.total])
	info["line"] = good.total


## A flat trick between two obstacles is what links a line: it pays in full there.
func test_flat_tricks_link_a_line() -> void:
	var sim := await make_sim(_kit())
	var sc := _score(sim)
	var flat := []
	for g in [1, 2, 3]:
		_fake_grind(sc, g, 3.0, ["5050", "nose", "crook"][g - 1])
		var b := sc.base
		_fake_air(sc, Vector3.ZERO, [[["kickflip", "heelflip", "treflip"][g - 1], 1]], [], 0.0)
		flat.append(sc.base - b)
	check(flat[0] > 100 and flat[1] > 100 and flat[2] > 200, "linking tricks pay %s" % [flat])
	# one after another with nothing between them they do not
	var b1 := sc.base
	_fake_air(sc, Vector3.ZERO, [["inward", 1]], [], 0.0)
	var b2 := sc.base
	_fake_air(sc, Vector3.ZERO, [["hardflip", 1]], [], 0.0)
	_fake_air(sc, Vector3.ZERO, [["laser", 1]], [], 0.0)
	check(sc.base - b2 < (b2 - b1) * 1.6, "the second and third in a row pay %d, %d" % [b2 - b1, sc.base - b2])


## The same basic grind on a new ledge is still something new.
func test_a_new_obstacle_always_counts() -> void:
	var sim := await make_sim(_kit())
	var sc := _score(sim)
	var pay := []
	for g in [1, 2, 3, 4]:
		sc.patience = 0.2
		_fake_grind(sc, g, 2.5)
		# (the grind of it: the hop out of it, done before, is nothing)
		pay.append(float(sc.items.filter(func(it): return int(it.spot) == g)[0].pts))
		near(sc.patience, LineScore.PATIENCE, 0.01, "a new ledge keeps the line alive (%d)" % g)
	# (0.45 until a fresh place kept six tenths of a trick however often it was done: one trick at many places paid as much as many)
	check(pay[3] >= pay[0] * (LineScore.FRESH_SPOT - 0.01), "the same 50-50 on four ledges: %s" % [pay])


## What has been done to death does not hold a line open.
func test_worn_tricks_do_not_hold_a_line_open() -> void:
	var sim := await make_sim(_kit())
	var sc := _score(sim)
	sim.reset(Vector3(20, 0, 60), F, 6.0)
	var script: Array = []
	for i in 24:
		script.append([0.2 + i * 1.1, "pop", true])
		script.append([0.5 + i * 1.1, "pop", false])
	var ends := [0]
	run(sim, 26.0, script, 60, func(s):
		for e in s.events:
			sc.on_event(e)
			if OS.has_environment("SHOW") and e.e in ["land", "pop", "air", "stumble", "bail"]:
				print("%.2f %s patience %.2f slack %.2f open %s items %d pos %s v %.1f" % [s.time, e.e, sc.patience, sc.slack, sc.open, sc.items.size(), s.pos, s.vel.length()])
		s.events.clear()
		var was := sc.lines.size()
		sc.tick(1.0 / 120.0)
		if sc.lines.size() > was:
			ends[0] += 1)
	check(ends[0] >= 1, "ollies one after another kept one line open for 26 seconds")


## Off a bank: the bank is an obstacle in the line.
func test_a_pop_off_a_bank_counts_the_bank() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.group = 5
	k.bank("concrete", Vector3(0, 0, -6), F, 12.0, 1.2, 30.0, 4.0)
	k.group = 0
	var sim := await make_sim(k)
	var sc := _score(sim)
	sim.reset(Vector3(0, 0, 0), F, 7.0)
	_go(sim, sc, 2.4, [[0.5, "pop", true], [0.98, "pop", false], [1.06, "flip", true], [1.12, "flip", false]])
	check(sc.spots.has(5) or (sc.lines.size() > 0 and sc.lines[0].items.any(func(it): return it.spot == 5)), "the bank is not in the line: %s" % str(sc.items if sc.open else sc.lines))


## Put back on a marker in the middle of something: nothing of it is left over.
func test_putting_him_back_forgets_what_he_was_doing() -> void:
	var sim := await make_sim(_kit())
	var sc := _score(sim)
	sc.on_event({"e": "air", "t": 0.0, "pos": Vector3.ZERO, "kind": "pop", "vert": false})
	sc.on_event({"e": "lock", "t": 0.5, "pos": Vector3.ZERO, "type": "5050", "fs": true, "group": 1, "kind": "ledge", "speed": 5.0, "spin": 0.0, "poly": 1, "ground": false})
	sc.forget_parts()
	check(sc.live().is_empty(), "a grind goes on after he was put back")


## A trick popped from a slope is done on that slope, whichever way he rides it. (It used to count only on the way up, because the
## proving programs made 34,522 points by mashing flips while rolling past slopes; but then a 360 Indy off a pier paid 3 points for
## "flat ground". What closes the mashing now: a flick begun too late is a fall, and a plain hop has no place in a line.)
func test_a_pop_off_a_slope_counts_it_whichever_way_he_rides_it() -> void:
	for how: String in ["up", "down", "across"]:
		var k := TestKit.new(holder)
		k.plane("concrete", -60, -60, 60, 60)
		k.group = 5
		k.bank("concrete", Vector3(0, 0, -6), F, 24.0, 2.4, 26.0, 8.0)
		k.group = 0
		var sim := await make_sim(k)
		var sc := _score(sim)
		match how:
			"up":
				sim.reset(Vector3(0, 0, 0), F, 7.5)
				_go(sim, sc, 2.4, [[0.6, "pop", true], [0.98, "pop", false], [1.06, "flip", true], [1.12, "flip", false]])
			"down":
				sim.reset(Vector3(0, 2.4, -12.5), -F, 4.0)
				_go(sim, sc, 2.6, [[0.2, "pop", true], [0.75, "pop", false], [0.83, "flip", true], [0.88, "flip", false]])
			"across":
				var a := deg_to_rad(26.0)
				sim.reset(Vector3(-6.0, 1.2, -6.0 - 1.2 / tan(a)), Vector3(1, 0, 0), 5.0)
				_go(sim, sc, 1.6, [[0.1, "pop", true], [0.3, "pop", false], [0.36, "flip", true], [0.42, "flip", false]])
		var its: Array = sc.items if sc.open else (sc.lines[0]["items"] if sc.lines.size() > 0 else [])
		var on := its.any(func(it): return it.spot == 5)
		check(its.size() > 0, "%s: nothing was landed" % how)
		check(on, "%s the bank: %s" % [how, its])
		k.root.queue_free()
		await tree.physics_frame


## Time in the air is time: a line with nothing new in it does not live longer for being spent in the air.
func test_air_costs_what_the_ground_costs() -> void:
	var sim := await make_sim(_kit())
	var sc := _score(sim)
	sim.reset(Vector3(20, 0, 60), F, 6.0)
	_fake_grind(sc, 1, 2.5)
	var p := sc.patience
	sim.state = SkaterSim.S.AIR
	for i in 120:
		sc.tick(1.0 / 120.0)
	near(p - sc.patience, 1.0, 0.02, "a second in the air")
	for i in 360:
		sc.tick(1.0 / 120.0)
	check(sc.open, "but it waits for the landing")


## One pop, one flip. Every further flip of the same air pays half, and there is no bonus for several.
func test_a_second_flip_in_one_air_pays_half() -> void:
	var sim := await make_sim(_kit())
	var one := _score(sim)
	_fake_air(one, Vector3.ZERO, [["hardflip", 1]], [], 0.0)
	var two := _score(sim)
	_fake_air(two, Vector3.ZERO, [["hardflip", 1], ["kickflip", 1]], [], 0.0)
	near(two.base - one.base, float(SkaterSim.FLIPS.kickflip.pts) * 0.5, 14.0, "the second flip")
	check(two.base < one.base * 1.4, "two flips %d against one %d" % [two.base, one.base])


## Something new gives back two steps of the wear of plain ground, not all of it.
func test_flat_wear_is_given_back_a_step_at_a_time() -> void:
	var sim := await make_sim(_kit())
	var sc := _score(sim)
	var ids := ["kickflip", "heelflip", "treflip", "hardflip", "inward", "laser"]
	for i in 6:
		_fake_air(sc, Vector3.ZERO, [[ids[i], 1]], [], 0.0)
	_fake_grind(sc, 1, 2.5)
	var b := sc.base
	_fake_air(sc, Vector3.ZERO, [["shove", 1]], [], 0.0)
	var got := sc.base - b
	check(got < float(SkaterSim.FLIPS.shove.pts) * 0.25, "after six flat tricks one ledge does not make the seventh new: %d" % got)


## A landing whose trick was worn out does not give time to settle.
func test_a_worn_landing_does_not_settle() -> void:
	var sim := await make_sim(_kit())
	var sc := _score(sim)
	for i in 8:
		_fake_air(sc, Vector3.ZERO, [["kickflip", 1]], [], 0.0)
	sc.patience = 0.1
	_fake_air(sc, Vector3.ZERO, [["kickflip", 1]], [], 0.0)
	check(sc.patience < 0.25, "a ninth kickflip left %.2f s" % sc.patience)


## A string of grabs in one air: the best in full, others half, the same again nothing, and a name one can read.
## Found by a program on a big ramp: eight dabs at the board in one air named eight grabs and paid for all of them.
func test_a_string_of_grabs_in_one_air() -> void:
	var sim := await make_sim(_kit())
	var got := {}
	for k: Array in [["one", ["method"]], ["two", ["method", "indy"]], ["again", ["method", "method", "method"]], ["five", ["method", "indy", "method", "indy", "method"]], ["many", ["indy", "stale", "method", "nose", "tail", "crail", "mute"]]]:
		var sc := _score(sim)
		_fake_air(sc, Vector3.ZERO, [], k[1], 0.0)
		# what holding on longer pays is something else
		got[k[0]] = sc.base - 14.0 * (k[1] as Array).size()
		info[k[0]] = [int(got[k[0]]), sc.items[0].name]
	var indy := float(SkaterSim.GRABS.indy.pts) * 0.6 * 0.5
	near(got.two - got.one, indy, 2.0, "a second grab")
	near(got.again, got.one, 2.0, "the same grab three times")
	near(got.five, got.two, 2.0, "two grabs, back and forth")
	check(got.many < got.one * 3.2, "seven grabs %d against one %d" % [got.many, got.one])
	var sc2 := _score(sim)
	_fake_air(sc2, Vector3.ZERO, [], ["indy", "stale", "method", "nose", "tail", "crail", "mute"], 0.0)
	check(String(sc2.items[0].name).split(" ").size() <= 3, "the name stays short: " + sc2.items[0].name)


## A gap over a stair is the stair; the same gap by another way is the same gap.
func test_gaps_know_what_they_go_over() -> void:
	var sim := await make_sim(_kit())
	var box := [[-1, -1, -1], [1, 1, 1]]
	var far := [[9, -1, -1], [11, 1, 1]]
	var sc := LineScore.new()
	sc.setup(sim, {"gaps": [
		{"name": "Eight", "group": 16, "pts": 100, "from_box": box, "to_box": far},
		{"name": "Terrace", "pts": 100, "from_group": 5, "to_box": far},
		{"name": "Terrace", "pts": 100, "from_group": 6, "to_box": far}]})
	sc.start(120.0)
	var at := Vector3(10, 0, 0)
	var ids: Array = []
	for g: Array in [[Vector3.ZERO, 0], [Vector3(50, 0, 0), 5], [Vector3(50, 0, 0), 6]]:
		var got: Dictionary = sc._gap(g[0], at, g[1], 0)
		ids.append(got.get("id", -1))
	info.ids = ids
	check(ids[0] == 16, "the gap over the stair is the stair: %s" % [ids])
	check(ids[1] >= 10000 and ids[1] == ids[2], "two ways over the same gap are one spot: %s" % [ids])


## Rolling off the top of a stair with nothing done is not a gap, however far it carries; a pop, a turn or a grab is. A ramp that
## throws him over it by itself is not either (it was, until the first critic held nothing but PUSH and was paid 5,611 points).
func test_rolling_off_is_not_a_gap() -> void:
	var sim := await make_sim(_kit())
	var box := [[-1, -1, -1], [1, 1, 1]]
	var far := [[9, -3, -1], [11, 1, 1]]
	for c: Array in [["roll", {}, 0.0, false], ["pop", {}, 0.0, true], ["roll", {}, 180.0, true], ["roll", {"climb": 2.0, "slope": 0.9}, 0.0, false], ["roll", {"grabs": ["indy"]}, 0.0, true], ["roll", {"climb": 0.3}, 0.0, false]]:
		var sc := LineScore.new()
		sc.setup(sim, {"gaps": [{"name": "Eight", "group": 16, "pts": 100, "from_box": box, "to_box": far}]})
		sc.start(120.0)
		sc.on_event({"e": "air", "t": 0.0, "pos": Vector3.ZERO, "kind": c[0], "vert": false})
		sc.air.merge(c[1], true)
		sc.on_event({"e": "land", "t": 0.6, "pos": Vector3(10, -1.2, 0), "quality": 2, "spin": c[2], "air": 0.6, "height": 0.1, "dist": 10.0, "kind": c[0], "vert": false, "fakie": false, "drop": 1.2, "group": 0})
		check(sc.gaps_landed.has("Eight") == c[3], "%s %s spin %.0f: gap %s" % [c[0], c[1], c[2], sc.gaps_landed])
		check(sc.items.is_empty() != c[3], "%s %s spin %.0f: %s" % [c[0], c[1], c[2], sc.items])


## Popping up onto a block is done on the block, and off it down to the ground too: neither is "flat ground".
func test_up_onto_a_block_is_the_block() -> void:
	var sim := await make_sim(_kit())
	for c: Array in [[0, 7, -0.40, 7], [0, 7, -0.10, 0], [7, 0, 0.45, 7], [7, 0, 0.12, 0], [7, 8, -0.4, 8], [7, 7, 0.0, 0], [0, 0, -0.4, 0]]:
		var sc := _score(sim)
		sc.flat_n = 3
		sc.on_event({"e": "air", "t": 0.0, "pos": Vector3.ZERO, "kind": "pop", "vert": false, "group": c[0]})
		sc.on_event({"e": "catch", "t": 0.4, "pos": Vector3.ZERO, "id": "kickflip", "n": 1, "clean": true, "to_land": 0.1})
		sc.on_event({"e": "land", "t": 0.6, "pos": Vector3(2, -c[2], 0), "quality": 2, "spin": 0.0, "air": 0.6, "height": 0.5, "dist": 2.0, "kind": "pop", "vert": false, "fakie": false, "drop": c[2], "group": c[1]})
		check(sc.items.size() == 1 and int(sc.items[0].spot) == c[3], "from %d to %d, %.2f m lower: %s" % [c[0], c[1], c[2], sc.items])
		for f in sc.feed:
			if f.k == "trick":
				check((f.why == "flat ground") == (c[3] == 0), "from %d to %d: why '%s'" % [c[0], c[1], f.why])


## Into a wall, up it and back off it: that is a trick too, and it says so.
func test_a_plant_on_a_wall_is_named() -> void:
	var sim := await make_sim(_kit())
	var sc := _score(sim)
	sc.on_event({"e": "air", "t": 0.0, "pos": Vector3.ZERO, "kind": "pop", "vert": false})
	sc.on_event({"e": "wall", "t": 0.4, "pos": Vector3.ZERO, "speed": 2.0, "group": 7, "spin": 0.0, "plant": true})
	for i in 14:
		sc.tick(1.0 / 120.0)
	sc.on_event({"e": "wall_end", "t": 0.5, "pos": Vector3.ZERO, "why": "plant", "dur": 0.12})
	sc.on_event({"e": "air", "t": 0.5, "pos": Vector3.ZERO, "kind": "wall", "vert": false})
	sc.on_event({"e": "land", "t": 0.9, "pos": Vector3.ZERO, "quality": 2, "spin": 0.0, "air": 0.4, "height": 0.1, "dist": 1.0, "kind": "wall", "vert": false, "fakie": true, "drop": 0.0, "group": 0})
	check(sc.items.size() == 1, "one trick: %s" % [sc.items])
	if sc.items.size() == 1:
		check(sc.items[0].name == "Wallride to Fakie", "its name: %s" % sc.items[0].name)
		check(sc.items[0].spot == 7, "on that wall: %s" % [sc.items[0]])
		between(sc.items[0].pts, 40, 90, "its pay")
	var ride := _score(sim)
	ride.on_event({"e": "air", "t": 0.0, "pos": Vector3.ZERO, "kind": "pop", "vert": false})
	ride.on_event({"e": "wall", "t": 0.4, "pos": Vector3.ZERO, "speed": 5.0, "group": 8, "spin": 0.0, "plant": false})
	sim.vel = Vector3(5, 0, 0)
	for i in 14:
		ride.tick(1.0 / 120.0)
	ride.on_event({"e": "wall_end", "t": 0.5, "pos": Vector3.ZERO, "why": "end", "dur": 0.12})
	check(ride.items.is_empty(), "a touch of a wall in passing is nothing: %s" % [ride.items])


# ---- a score that can be believed (the first outside player's first wish: "what is counted stays counted") ------------------

func _shown(sc: LineScore) -> float:
	var lv := sc.live()
	return (sc.base + (float(lv.got) if not lv.is_empty() else 0.0)) * sc.mult


## The number on the screen never goes down while a line is open, and what a grind or a manual shows last is what it is paid,
## worn or not.
func test_what_is_shown_is_what_is_paid() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -200, 80, 80)
	k.group = 3
	k.box("granite", Vector3(0.0, 0, -30.0), Vector3(1.2, 0.42, -6.0), true)
	k.group = 4
	k.box("smooth", Vector3(20.0, 0, -26.0), Vector3(24.0, 0.18, -6.0), true)
	k.group = 0
	var sim := await make_sim(k)
	var sc := _score(sim)
	var falls := 0
	var seen := 0
	var by := {}
	for go in 14:
		var what: String = ["grind", "flip grind", "manual", "pad manual", "brush", "manual", "grind"][go % 7]
		var inp := SimInput.new()
		match what:
			"grind", "flip grind", "brush":
				sim.reset(Vector3(0.05, 0, 4), F, 6.0)
			"manual":
				sim.reset(Vector3(50, 0, 20), F, 6.0)
			"pad manual":
				sim.reset(Vector3(22, 0, 4), F, 6.0)
		sim.push_rest = 99.0
		sc.forget_parts()
		var prev := 0.0
		var was_open := false
		var last := {}
		var lines := sc.lines.size()
		for f in int(4.6 * 120.0):
			var t := f / 120.0
			inp.clear()
			match what:
				"grind", "flip grind", "brush":
					inp.pop = t > 0.95 and t < 1.22
					inp.flip = what == "flip grind" and t > 1.27 and t < 1.35
					inp.lock = t > 1.1 and t < 3.0
					if sim.state == SkaterSim.S.GRIND:
						inp.x = clampf(-4.0 * sim.bal - 1.2 * sim.bal_v, -1.0, 1.0)
						if what == "brush" and sim.grind_t > 0.02:
							inp.pop = sim.grind_t < 0.05
				"manual":
					inp.pop = t > 0.3 and t < 0.5
					inp.lock = t > 0.6 and t < 2.6
					inp.y = clampf(4.0 * sim.bal + 1.2 * sim.bal_v, -1.0, 1.0) * sim.manual
				"pad manual":
					inp.pop = t > 0.95 and t < 1.15
					inp.lock = t > 1.3 and t < 3.4
					inp.y = clampf(4.0 * sim.bal + 1.2 * sim.bal_v, -1.0, 1.0) * sim.manual
			sim.tick(inp, 1.0 / 120.0)
			var fell := false
			for e in sim.events:
				fell = fell or e.e == "bail"
				sc.on_event(e)
			sim.events.clear()
			sc.tick(1.0 / 120.0)
			if fell:
				falls += 1
				break
			var now := _shown(sc)
			if sc.lines.size() > lines:
				# banked: what stood there
				near(float(sc.lines[-1].value), prev, 1.5, "%d %s: the line was paid %d, the screen said %.1f" % [go, what, sc.lines[-1].value, prev])
				lines = sc.lines.size()
				prev = 0.0
				continue
			check(now >= prev - 0.01, "%d %s at %.2f s: %.1f on the screen became %.1f (%s)" % [go, what, t, prev, now, str(last)])
			if now < prev - 0.01:
				break
			prev = now
			last = sc.live()
			if not last.is_empty():
				seen += 1
				by[last.name] = int(by.get(last.name, 0)) + 1
	check(falls == 0, "%d of the plays fell" % falls)
	check(by.size() >= 3, "shown while they went on: %s" % by)
	info["shown"] = by


## An edge touched for less than counts shows nothing and opens nothing.
func test_a_touch_opens_no_line() -> void:
	var sim := await make_sim(_kit())
	var sc := _score(sim)
	sc.on_event({"e": "air", "t": 0.0, "pos": Vector3.ZERO, "kind": "pop", "vert": false})
	sc.on_event({"e": "lock", "t": 0.5, "pos": Vector3.ZERO, "type": "5050", "fs": true, "group": 1, "kind": "ledge", "speed": 5.0, "spin": 0.0, "poly": 1, "ground": false})
	check(not sc.open, "a line is open before anything counts")
	check(sc.live().is_empty(), "shows %s before it counts" % sc.live())


## Why something pays less is said in so many words, and nothing done for the first time is called old or pays nothing.
func test_why_a_trick_pays_less() -> void:
	var sim := await make_sim(_kit())
	var sc := _score(sim)
	var told := func() -> Dictionary:
		for i in range(sc.feed.size() - 1, -1, -1):
			if sc.feed[i].k == "trick":
				return sc.feed[i]
		return {}
	_fake_air(sc, Vector3.ZERO, [["kickflip", 1]], [], 0.0)
	check(told.call().why == "", "the first kickflip: '%s'" % told.call().why)
	_fake_grind(sc, 1, 3.0)
	_fake_grind(sc, 2, 3.0)
	_fake_air(sc, Vector3(30, 0, 0), [["kickflip", 1]], [], 0.0)
	check(told.call().why == "2nd time", "the second kickflip: '%s'" % told.call().why)
	# the same flip under a new name
	_fake_grind(sc, 3, 3.0)
	_fake_grind(sc, 4, 3.0)
	_fake_air(sc, Vector3(60, 0, 0), [["kickflip", 1]], [], 0.0, "Switch")
	check(told.call().why == "3rd Kickflip", "a switch kickflip after two kickflips: '%s'" % told.call().why)
	_fake_grind(sc, 1, 3.0, "nose")
	var w: String = sc.feed.filter(func(f): return f.k == "trick" and f.name.contains("Nosegrind"))[-1].why
	check(w == "same spot", "another grind on the first ledge: '%s'" % w)
	# flat, one after another, all new
	var fl := _score(sim)
	var least := 9999
	var called := {}
	for i in 24:
		var id: String = SkaterSim.FLIPS.keys()[i % 8]
		_fake_air(fl, Vector3(i * 9.0, 0, 0), [[id, 1]], [], 0.0, ["", "Switch", "Nollie"][i / 8])
		for f in fl.feed:
			if f.k == "trick":
				least = mini(least, int(f.pts))
				called[f.why] = int(called.get(f.why, 0)) + 1
		fl.feed.clear()
	check(least >= 1, "a trick done for the first time pays %d" % least)
	check(called.has("flat ground"), "twenty-four new tricks in a row on flat ground are called %s" % called)
	info["flat"] = called


## Practice has no run to wear out: every line starts fresh.
func test_practice_lines_start_fresh() -> void:
	var sim := await make_sim(_kit())
	var sc := _score(sim)
	sc.free = true
	var pays := []
	for i in 3:
		_fake_grind(sc, 1, 3.0)
		pays.append(sc.value())
		sc.bank()
	check(pays[0] > 0 and pays[1] == pays[0] and pays[2] == pays[0], "the same ledge in three lines of practice: %s" % [pays])


## On one long coping or ledge with five different grinds in a run, the fifth is still worth doing.
func test_new_grinds_on_an_old_spot_still_pay() -> void:
	var sim := await make_sim(_kit())
	var sc := _score(sim)
	var pay := []
	for ty in ["5050", "nose", "crook", "board", "tailslide"]:
		_fake_grind(sc, 1, 3.0, ty)
		var l: Array = sc.feed.filter(func(f): return f.k == "trick" and f.pts > 30)
		pay.append(int(l[-1].pts))
		sc.feed.clear()
		sc.bank()
	info["pay"] = pay
	check(pay[4] >= 0.3 * pay[0], "five grinds on one ledge pay %s" % [pay])


## A second run begins as a first one does: nothing of the last one is left in the score (its clock and the way he went were: the same tape paid
## 94,132 as the second run of a session and 89,680 as the first).
func test_a_second_run_begins_as_a_first() -> void:
	var sim := await make_sim(_kit())
	var used := _score(sim)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var inp := SimInput.new()
	sim.reset(Vector3(1.2, 0, 10), F, 6.0)
	for i in 60 * 120:
		if i % 30 == 0:
			inp.clear()
			inp.x = rng.randf_range(-1, 1)
			inp.pop = rng.randf() < 0.4
			inp.flip = rng.randf() < 0.2
			inp.lock = rng.randf() < 0.3
			inp.push = rng.randf() < 0.5
		sim.tick(inp, 1.0 / 120.0)
		for e in sim.events:
			used.on_event(e)
		sim.events.clear()
		used.tick(1.0 / 120.0)
	# (left in the middle of things, after the horn)
	used.time_left = 0.0
	for i in 30:
		used.tick(1.0 / 120.0)
	used.start(120.0)
	var fresh := _score(sim)
	var left := []
	for p in fresh.get_property_list():
		if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and not (String(p.name) in ["sim", "feed"]):
			if var_to_str(fresh.get(p.name)) != var_to_str(used.get(p.name)):
				left.append("%s: %s for %s" % [p.name, var_to_str(used.get(p.name)).left(60), var_to_str(fresh.get(p.name)).left(60)])
	check(left.is_empty(), "left of the last run: %s" % [left])
