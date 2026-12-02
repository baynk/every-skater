extends TestCase
## What the first critic could not believe in the score: it paid for rolling and not for skating, it called a trick off a bank
## "flat ground", a fall took the run and not the line, and the sums were off by two. Written before the score was mended.

const F := Vector3(0, 0, -1)


func _kit() -> TestKit:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -200, 80, 80)
	return k


func _score(sim: SkaterSim, meta := {}) -> LineScore:
	var sc := LineScore.new()
	sc.setup(sim, meta)
	sc.start(120.0)
	return sc


func _grind(sc: LineScore, g: int, length: float, type := "5050", at := Vector3.ZERO) -> void:
	sc.on_event({"e": "air", "t": 0.0, "pos": at, "kind": "pop", "vert": false})
	sc.on_event({"e": "lock", "t": 0.5, "pos": at, "type": type, "fs": true, "group": g, "kind": "ledge", "speed": 5.0, "spin": 0.0, "poly": g, "ground": false})
	sc.on_event({"e": "grind_end", "t": 1.0, "pos": at, "why": "pop", "type": type, "dur": 0.5, "len": length, "poly": g, "fs": true, "group": g})
	sc.on_event({"e": "air", "t": 1.0, "pos": at, "kind": "pop", "vert": false})
	sc.on_event({"e": "land", "t": 1.5, "pos": at, "quality": 2, "spin": 0.0, "air": 0.5, "height": 0.4, "dist": 2.0, "kind": "pop", "vert": false, "fakie": false, "drop": 0.0})


## An air from start to landing. `a` changes what it begins with, `l` the landing.
func _air(sc: LineScore, flips: Array, a := {}, l := {}, grabs: Array = []) -> void:
	var e := {"e": "air", "t": 0.0, "pos": Vector3.ZERO, "kind": "pop", "vert": false, "group": 0}
	e.merge(a, true)
	sc.on_event(e)
	for k: String in ["slope", "climb", "stance"]:
		if a.has(k) and not sc.air.is_empty():
			sc.air[k] = a[k]
	for f in flips:
		sc.on_event({"e": "catch", "t": 0.4, "pos": Vector3.ZERO, "id": f, "n": 1, "clean": true, "to_land": 0.1})
	for g in grabs:
		sc.on_event({"e": "grab", "t": 0.3, "pos": Vector3.ZERO, "id": g})
		sc.on_event({"e": "grab_end", "t": 0.5, "pos": Vector3.ZERO, "id": g, "dur": 0.4})
	var d := {"e": "land", "t": 0.6, "pos": Vector3.ZERO, "quality": 2, "spin": 0.0, "air": 0.6, "height": 0.4, "dist": 3.0, "kind": e.kind, "vert": e.vert, "fakie": false, "drop": 0.0, "group": 0}
	d.merge(l, true)
	sc.on_event(d)


func _bail(sc: LineScore) -> void:
	sc.on_event({"e": "bail", "t": 9.0, "pos": Vector3.ZERO, "why": "Hit the wall"})


func _last(sc: LineScore, k: String) -> Dictionary:
	for i in range(sc.feed.size() - 1, -1, -1):
		if sc.feed[i].k == k:
			return sc.feed[i]
	return {}


## A fall takes the line. What was in it has not been done: the same line is worth the same again. (The critic lost 16,784
## points and was paid 2, 3 and 0 for the same tricks afterwards.)
func test_tricks_of_a_lost_line_are_fresh_again() -> void:
	var sim := await make_sim(_kit())
	var sc := _score(sim)
	_grind(sc, 1, 3.0)
	sc.bank()
	var worth: Array = []
	for go in 4:
		_grind(sc, 1, 3.0, "nose")
		_grind(sc, 2, 3.0)
		_air(sc, ["treflip"])
		_air(sc, ["kickflip"])
		worth.append(sc.value())
		_bail(sc)
	check(worth[0] > 0 and worth[1] == worth[0] and worth[3] == worth[0], "the same line after falling out of it: %s" % [worth])
	_grind(sc, 1, 3.0, "nose")
	var v := sc.value()
	sc.bank()
	_grind(sc, 1, 3.0, "nose")
	check(sc.value() < v, "what was banked is worn: %d then %d" % [v, sc.value()])


## Flat ground gets old when it is hammered, it never becomes nothing, and it recovers.
func test_flat_ground_is_never_nothing() -> void:
	var sim := await make_sim(_kit())
	var sc := _score(sim)
	var ids: Array = SkaterSim.FLIPS.keys()
	var pays: Array = []
	for i in 24:
		_air(sc, [ids[i % ids.size()]], {"stance": ["", "Switch", "Nollie"][i / 8]})
		pays.append(int(_last(sc, "trick").pts))
		# what a player does: something every four seconds
		for t in 480:
			sc.tick(1.0 / 120.0)
	info["pays"] = pays
	check(pays.min() >= 8, "24 flat tricks, one every four seconds: %s" % [pays])
	# left alone for a minute (in a run long enough for it)
	for t in 60 * 120:
		sc.time_left = 100.0
		sc.tick(1.0 / 120.0)
	var tricks := sc.tricks_landed
	_air(sc, ["treflip"], {"stance": "Fakie"})
	check(sc.tricks_landed == tricks + 1 and int(_last(sc, "trick").pts) >= 40, "the first one after a minute: %s" % [_last(sc, "trick")])


## Another district, as many new places, the same tricks: a second line is worth at least half of the first.
func test_a_second_line_at_new_places_pays_half() -> void:
	var sim := await make_sim(_kit())
	var sc := _score(sim)
	var pay: Array = []
	for line in 3:
		for i in 6:
			_grind(sc, 1 + line * 10 + i, 3.0, ["5050", "nose", "crook"][i % 3])
			if i % 2 == 0:
				_air(sc, [["kickflip", "treflip", "heelflip"][i / 2]])
		pay.append(sc.value())
		sc.bank()
	info["pay"] = pay
	check(pay[1] >= 0.5 * pay[0], "second line at new places: %s" % [pay])
	check(pay[2] >= 0.35 * pay[0], "third: %s" % [pay])


## Rolling is not skating: nothing is paid, nothing is ticked, whatever the shape under it does. Popping, turning, grabbing is.
func test_rolling_is_worth_nothing() -> void:
	var sim := await make_sim(_kit())
	var gaps := [{"name": "Eight", "group": 16, "pts": 100, "from_box": [[-1, -1, -1], [1, 1, 1]], "to_box": [[9, -3, -1], [11, 1, 1]]},
		{"name": "Hip", "pts": 100, "from_group": 5, "to_group": 6}]
	var far := {"pos": Vector3(10, -1.2, 0), "dist": 10.0, "drop": 1.2}
	for c: Array in [
			[{"kind": "roll"}, far, 0.0, [], false],
			[{"kind": "roll", "slope": 0.9, "climb": 3.0}, far, 0.0, [], false],
			[{"kind": "roll", "vert": true, "group": 5, "slope": 0.1, "climb": 5.0}, {"height": 1.6, "group": 5}, 0.0, [], false],
			[{"kind": "roll", "vert": true, "group": 5, "slope": 0.1, "climb": 5.0}, {"height": 1.6, "group": 6}, 0.0, [], false],
			[{"kind": "pop", "vert": true, "group": 5, "slope": 0.1, "climb": 5.0}, {"height": 1.6, "group": 5}, 0.0, [], true],
			[{"kind": "pop", "vert": true, "group": 5, "slope": 0.1, "climb": 5.0}, {"height": 1.6, "group": 6}, 0.0, [], true],
			[{"kind": "pop"}, far, 0.0, [], true],
			[{"kind": "roll"}, far, 180.0, [], true],
			[{"kind": "roll", "slope": 0.9, "climb": 3.0}, far, 0.0, ["indy"], true]]:
		var sc := _score(sim, {"gaps": gaps})
		var l: Dictionary = c[1].duplicate()
		l.spin = c[2]
		_air(sc, [], c[0], l, c[3])
		check(sc.items.is_empty() != c[4], "%s spin %.0f grabs %s: %s" % [c[0], c[2], c[3], sc.items])
		check(sc.gaps_landed.is_empty() == not (c[4] and (c[1].has("drop") or c[1].get("group", 0) == 6)), "%s: gaps %s" % [c[0], sc.gaps_landed])
		check(sc.open == c[4], "%s: a line is open: %s" % [c[0], sc.open])


## A trick over, off, onto or out of a shaped thing is never "flat ground", and is worth more than the same on flat.
func test_a_shape_is_never_flat_ground() -> void:
	var sim := await make_sim(_kit())
	var fl := _score(sim)
	fl.flat_n = 4
	_air(fl, ["kickflip"])
	var worn := int(_last(fl, "trick").pts)
	var fr := _score(sim)
	_air(fr, ["kickflip"])
	var fresh := int(_last(fr, "trick").pts)
	for c: Array in [
			["up a bank", {"group": 5, "slope": 0.9, "climb": 2.0}, {"group": 5}, 5],
			["across a bank", {"group": 5, "slope": 0.9, "climb": 0.0}, {"group": 5}, 5],
			["down a bank", {"group": 5, "slope": 0.9, "climb": -2.0}, {"group": 0, "drop": 0.5}, 5],
			["into a bank", {"group": 0}, {"group": 5, "up": Vector3(0, 0.9, 0.43), "drop": 0.2}, 0],
			["up onto a block", {"group": 0}, {"group": 7, "drop": -0.14}, 7],
			["down off a block", {"group": 7}, {"group": 0, "drop": 0.32}, 7],
			["over a block", {"group": 0}, {"group": 0, "over": [7]}, 7],
			["over a stair", {"group": 0}, {"group": 0, "over": [16], "drop": 1.2}, 16],
			["out of a wall", {"group": 5, "vert": true, "slope": 0.2, "climb": 4.0}, {"group": 5, "vert": true, "height": 1.0}, 5]]:
		var sc := _score(sim)
		sc.flat_n = 4
		_air(sc, ["kickflip"], c[1], c[2])
		var t := _last(sc, "trick")
		check(not t.is_empty(), "%s: nothing was paid" % c[0])
		if t.is_empty():
			continue
		check(int(sc.items[0].spot) == c[3], "%s: it was done on %d" % [c[0], sc.items[0].spot])
		# (come down on it, it is a trick like any other on plain ground; the bank is in the line when something is done on it or across it: the critic of round 2)
		check(t.why != "flat ground" or c[3] == 0, "%s: called flat ground" % c[0])
		check(int(t.pts) > worn and int(t.pts) > fresh or c[3] == 0, "%s: %d, on flat %d (worn %d)" % [c[0], t.pts, fresh, worn])
		check(sc.spots.has(c[3]) == (c[3] != 0), "%s: the place is in the line: %s" % [c[0], sc.spots])


## The higher the thing, the more it is worth to get up on it.
func test_height_gained_pays() -> void:
	var sim := await make_sim(_kit())
	var pay: Array = []
	for h: float in [0.12, 0.25, 0.45, 0.7]:
		var sc := _score(sim)
		_air(sc, ["kickflip"], {}, {"group": 7, "drop": -h})
		pay.append(int(_last(sc, "trick").pts))
	check(pay[0] < pay[1] and pay[1] < pay[2] and pay[2] < pay[3], "kickflips up onto things: %s" % [pay])
	check(pay[3] >= pay[0] + 30, "0.7 m against 0.12 m: %s" % [pay])


## A place multiplies a line when something is done on it. A plain hop is not something: it has no place in the line.
func test_only_a_trick_multiplies() -> void:
	var sim := await make_sim(_kit())
	for c: Array in [["an ollie up onto a block", [], {}, {"group": 7, "drop": -0.3}, false], ["an ollie over a kerb", [], {}, {"over": [7]}, false],
			["a kickflip up onto a block", ["kickflip"], {}, {"group": 7, "drop": -0.3}, true], ["an ollie off a block", [], {"group": 7}, {"drop": 0.4}, false],
			["a shove-it over it", ["shove"], {}, {"over": [7]}, true]]:
		var sc := _score(sim)
		_grind(sc, 1, 3.0)
		_air(sc, c[1], c[2], c[3])
		check(sc.spots.has(7) == c[4], "%s: places %s" % [c[0], sc.spots.keys()])
		check(sc.mult == (2 if c[4] else 1), "%s: times %d" % [c[0], sc.mult])
	# a manual on a pad, a wallride and a stall are
	var m := _score(sim)
	_grind(m, 1, 3.0)
	sim.vel = Vector3(5, 0, 0)
	m.on_event({"e": "manual", "t": 0.0, "pos": Vector3.ZERO, "nose": false, "group": 9})
	for i in 120:
		m.tick(1.0 / 120.0)
	m.on_event({"e": "manual_end", "t": 1.0, "pos": Vector3.ZERO, "why": "pop", "dur": 1.0, "nose": false})
	check(m.spots.has(9) and m.mult == 2, "a manual on a pad: %s" % [m.spots.keys()])


## The first place is listed like every other, and the number of places listed is the number the line is multiplied by.
func test_every_place_is_told() -> void:
	var sim := await make_sim(_kit())
	var sc := _score(sim)
	_air(sc, ["kickflip"])
	for g in [1, 2, 1, 3]:
		_grind(sc, g, 3.0)
	var told: Array = []
	for f in sc.feed:
		if f.k == "mult":
			told.append(int(f.spot))
			check(int(f.n) == told.size(), "place %d is told as number %d" % [told.size(), f.n])
	check(told == [1, 2, 3], "places told: %s" % [told])
	check(sc.mult == told.size(), "times %d with %d places told" % [sc.mult, told.size()])


## Points times places is what is banked, to the point, and the points are the sum of what the tricks were said to pay.
func test_the_sums_are_right() -> void:
	var sim := await make_sim(_kit())
	var sc := _score(sim)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var ids: Array = SkaterSim.FLIPS.keys()
	for line in 12:
		var said := 0
		sc.feed.clear()
		for i in rng.randi_range(2, 9):
			if rng.randf() < 0.5:
				_grind(sc, rng.randi_range(1, 30), rng.randf_range(0.8, 7.0), ["5050", "nose", "crook", "smith"][rng.randi() % 4])
			else:
				_air(sc, [ids[rng.randi() % ids.size()]], {"stance": ["", "Switch", "Nollie", "Fakie"][rng.randi() % 4], "group": rng.randi_range(0, 12), "slope": 0.9}, {"dist": rng.randf_range(2, 7), "quality": rng.randi_range(0, 2)})
		for f in sc.feed:
			if f.k == "trick":
				said += int(f.pts)
		check(int(sc.base) == said, "base %s, said %d" % [sc.base, said])
		check(sc.value() == said * sc.mult, "shown %d, said %d x %d" % [sc.value(), said, sc.mult])
		sc.bank()
		check(int(sc.lines[-1].value) == int(sc.lines[-1].base) * int(sc.lines[-1].mult), "banked %s = %s x %s" % [sc.lines[-1].value, sc.lines[-1].base, sc.lines[-1].mult])


## The first trick of a line is never "same place", however long he rolled about before it.
func test_rolling_about_is_not_the_same_place() -> void:
	var sim := await make_sim(_kit())
	var sc := _score(sim)
	sim.reset(Vector3(20, 0, 60), F, 1.0)
	for i in 120 * 9:
		sc.tick(1.0 / 120.0)
	_air(sc, ["kickflip"])
	var t := _last(sc, "trick")
	check(not t.tight and t.why == "", "the first trick after nine seconds in one place: %s" % [t])
	# but a line that goes round in one place does stop growing
	for i in 120 * 9:
		sc.patience = 3.0
		sc.tick(1.0 / 120.0)
	_grind(sc, 1, 3.0)
	var ground: Array = sc.feed.filter(func(f): return f.k == "trick" and f.name.contains("50-50"))
	check(ground.size() == 1 and ground[0].tight and ground[0].why == "same place", "nine seconds of a line in one place: %s" % [sc.feed])
	var tight := int(ground[0].pts) if ground.size() == 1 else 0
	# and one that goes on does not
	sc = _score(sim)
	sim.reset(Vector3(20, 0, 60), F, 1.0)
	_air(sc, ["kickflip"])
	for i in 120 * 9:
		sc.patience = 3.0
		sim.pos += F * 5.0 / 120.0
		sc.tick(1.0 / 120.0)
	_grind(sc, 1, 3.0)
	ground = sc.feed.filter(func(f): return f.k == "trick" and f.name.contains("50-50"))
	check(ground.size() == 1 and not ground[0].tight and int(ground[0].pts) > tight * 2, "forty-five metres on: %s, in one place %d" % [ground, tight])


## A line alive at the horn is banked as soon as what was in hand is over. (The critic's line was dropped: a manual in hand at the
## horn ended a second later, and nobody looked.)
func test_the_line_alive_at_the_horn_is_banked() -> void:
	var sim := await make_sim(_kit())
	for how: String in ["nothing", "manual", "air", "grind", "wall"]:
		var sc := _score(sim)
		sc.start(1.0)
		sim.reset(Vector3(20, 0, 60), F, 5.0)
		_grind(sc, 1, 3.0)
		match how:
			"manual":
				sc.on_event({"e": "manual", "t": 0.0, "pos": Vector3.ZERO, "nose": false, "group": 0})
			"air":
				sc.on_event({"e": "air", "t": 0.0, "pos": Vector3.ZERO, "kind": "pop", "vert": false})
			"grind":
				sc.on_event({"e": "air", "t": 0.0, "pos": Vector3.ZERO, "kind": "pop", "vert": false})
				sc.on_event({"e": "lock", "t": 0.5, "pos": Vector3.ZERO, "type": "5050", "fs": true, "group": 2, "kind": "ledge", "speed": 5.0, "spin": 0.0, "poly": 2, "ground": false})
			"wall":
				sc.on_event({"e": "air", "t": 0.0, "pos": Vector3.ZERO, "kind": "pop", "vert": false})
				sc.on_event({"e": "wall", "t": 0.4, "pos": Vector3.ZERO, "speed": 5.0, "group": 8, "spin": 0.0, "plant": false})
		var v := sc.value()
		for i in 150:
			sc.tick(1.0 / 120.0)
		check(sc.horn, "the clock has run out")
		check(sc.over == (how == "nothing"), "%s: over %s" % [how, sc.over])
		match how:
			"manual":
				sc.on_event({"e": "manual_end", "t": 2.0, "pos": Vector3.ZERO, "why": "end", "dur": 1.2, "nose": false})
			"air":
				sc.on_event({"e": "land", "t": 0.6, "pos": Vector3.ZERO, "quality": 2, "spin": 0.0, "air": 0.6, "height": 0.4, "dist": 3.0, "kind": "pop", "vert": false, "fakie": false, "drop": 0.0, "group": 0})
			"grind":
				sc.on_event({"e": "grind_end", "t": 1.0, "pos": Vector3.ZERO, "why": "end", "type": "5050", "dur": 1.0, "len": 4.0, "poly": 2, "fs": true, "group": 2})
				sc.on_event({"e": "air", "t": 1.0, "pos": Vector3.ZERO, "kind": "roll", "vert": false})
				sc.on_event({"e": "land", "t": 1.2, "pos": Vector3.ZERO, "quality": 2, "spin": 0.0, "air": 0.2, "height": 0.0, "dist": 1.0, "kind": "roll", "vert": false, "fakie": false, "drop": 0.4, "group": 0})
			"wall":
				sc.on_event({"e": "wall_end", "t": 2.0, "pos": Vector3.ZERO, "why": "end", "dur": 1.2})
		sc.tick(1.0 / 120.0)
		sc.tick(1.0 / 120.0)
		check(sc.over, "%s: the run goes on after the last thing is over" % how)
		check(sc.total >= v and v > 0, "%s: the line of %d is banked: %d" % [how, v, sc.total])
		# and a fall after that takes nothing
		_bail(sc)
		check(sc.total >= v, "%s: a fall after the end" % how)


## A grind that ends in a fall shows what it was worth, not 0.
func test_a_lost_grind_shows_what_it_was_worth() -> void:
	var sim := await make_sim(_kit())
	for before in 2:
		var sc := _score(sim)
		if before:
			_grind(sc, 1, 3.0)
		var v := sc.value()
		sim.grind_len = 5.0
		sim.grind_t = 1.0
		sc.on_event({"e": "air", "t": 0.0, "pos": Vector3.ZERO, "kind": "pop", "vert": false})
		sc.on_event({"e": "lock", "t": 0.5, "pos": Vector3.ZERO, "type": "nose", "fs": true, "group": 2, "kind": "ledge", "speed": 5.0, "spin": 0.0, "poly": 2, "ground": false})
		for i in 30:
			sc.tick(1.0 / 120.0)
		var shown := int(round((sc.base + float(sc.live().got)) * sc.mult))
		sc.on_event({"e": "grind_end", "t": 1.0, "pos": Vector3.ZERO, "why": "bail", "type": "nose", "dur": 1.0, "len": 5.0, "poly": 2, "fs": true, "group": 2})
		_bail(sc)
		var l := _last(sc, "lost")
		check(not l.is_empty() and shown > v + 100, "lost: %s" % [l])
		near(float(l.get("value", 0)), shown, 1.5, "what stood there when he fell")
		near(float(sc.lost), shown, 1.5, "lost in falls")


## A lock that missed says what was wrong, once, in a few words.
func test_a_lock_that_missed_is_told() -> void:
	var sim := await make_sim(_kit())
	var words := {}
	for c: Array in [["wide", "ledge"], ["low", "rail"], ["late", "coping"], ["angle", "ledge"], ["unlocked", "rail"]]:
		var sc := _score(sim)
		sc.on_event({"e": "missed", "t": 1.0, "pos": Vector3.ZERO, "why": c[0], "kind": c[1], "off": 0.8})
		var t := _last(sc, "tell")
		check(not t.is_empty() and String(t.get("text", "")).length() in range(6, 34), "%s %s: %s" % [c[0], c[1], t])
		words[c[0]] = t.get("text", "")
		check(not sc.open, "that is no trick")
	info["words"] = words
	check(words.values().size() == 5 and String(words.get("wide", "")) != String(words.get("low", "")), "different words: %s" % words)


## Gaps: he who pops a little early, or a little to the side, has jumped it too; and whoever flies over the thing from further
## back certainly has.
func test_a_gap_popped_early_is_the_gap() -> void:
	var sim := await make_sim(_kit())
	var gaps := [{"name": "Eight", "group": 16, "pts": 100, "from_box": [[-2, -0.2, -3], [2, 1.6, 0]], "to_box": [[-2, -2, 2], [2, 0.4, 10]]}]
	for c: Array in [[Vector3(0, 0, -1), [], true], [Vector3(0, 0, -3.6), [], true], [Vector3(2.5, 0, -1), [], true], [Vector3(0, 0, -5.0), [], false], [Vector3(0, 0, -5.0), [16], true], [Vector3(6, 0, -1), [], false]]:
		var sc := _score(sim, {"gaps": gaps})
		_air(sc, [], {"pos": c[0], "from": c[0]}, {"pos": Vector3(0, -1.2, 4), "over": c[1], "drop": 1.2, "dist": 5.0})
		check((sc.gaps_landed == ["Eight"]) == c[2], "from %s over %s: %s" % [c[0], c[1], sc.gaps_landed])


## The simulation tells what he flew over: the block between take-off and landing, and not the one he landed on.
func test_the_landing_tells_what_was_flown_over() -> void:
	var k := _kit()
	k.group = 7
	k.box("granite", Vector3(-3, 0, -6.6), Vector3(3, 0.2, -6.2), false)
	k.group = 8
	k.rail("steel", PackedVector3Array([Vector3(-3, 0.22, -10.0), Vector3(3, 0.22, -10.0)]))
	k.group = 0
	var sim := await make_sim(k)
	var told: Array = []
	for c: Array in [[0.0, 0.62], [-7.0, 0.30]]:
		var z: float = c[0]
		sim.reset(Vector3(0, 0, z), F, 6.0)
		sim.push_rest = 9.0
		var got := {}
		run(sim, 2.2, [[0.02, "pop", true], [c[1], "pop", false]], 60, func(s):
			for e in s.events:
				if e.e == "land" and got.is_empty():
					got.merge(e)
				if e.e == "bail" or e.e == "stumble":
					got["fell"] = e.why
			s.events.clear())
		told.append([snappedf(z, 0.1), got.get("over", []), got.get("group", -1), got.get("fell", "")])
	info["told"] = told
	check(told[0][1] == [7], "an ollie over the block: %s" % [told])
	check(told[1][1] == [8], "an ollie over the rail: %s" % [told])


## One melon is one melon: a grab still held after a touch of the coping is not begun again.
func test_a_grab_held_through_a_touch_is_not_a_second_grab() -> void:
	var k := _kit()
	k.group = 5
	k.box("granite", Vector3(-3, 0, -30.0), Vector3(3, 0.95, -8.0), false)
	k.group = 6
	k.box("granite", Vector3(-3, 0, -8.0), Vector3(3, 0.94, -4.4), false)
	k.group = 0
	var sim := await make_sim(k)
	# off one block on to the end of the next: down, and off it again at once
	# (from 1.3 m nearer than before: the jump is down 0.22 s sooner)
	sim.reset(Vector3(0, 0.95, -9.7), -F, 6.0)
	sim.push_rest = 9.0
	var grabs := [0]
	var lands := [0]
	var seen: Array = []
	run(sim, 2.2, [[0.1, "pop", true], [0.22, "pop", false], [0.26, "grab", true]], 60, func(s):
		for e in s.events:
			seen.append("%s%s %.2f" % [e.e, (" " + String(e.why)) if e.has("why") else "", s.pos.z])
			if e.e == "grab":
				grabs[0] += 1
			elif e.e == "land":
				lands[0] += 1
		s.events.clear())
	check(lands[0] >= 2, "he came down %d times: %s" % [lands[0], seen])
	check(grabs[0] == 1, "%d grabs of one press, %d landings" % [grabs[0], lands[0]])
