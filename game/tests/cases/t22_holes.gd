extends TestCase
## Cheap ways to score, and tricks that were not paid what they should be, found by somebody who read the score for holes (night of
## 25 to 26 November). Each was shown on the simulation or on the level before it was closed, and written down here before that.

const F := Vector3(0, 0, -1)
const DT := 1.0 / 120.0


func _kit() -> TestKit:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -200, 80, 80)
	return k


func _score(sim: SkaterSim, meta := {}) -> LineScore:
	var sc := LineScore.new()
	sc.setup(sim, meta)
	_roll(sim)
	sc.start(120.0)
	return sc


## The simulation stands in as somebody who rolls along.
func _roll(sim: SkaterSim) -> void:
	sim.state = SkaterSim.S.RIDE
	sim.vel = F * 5.0
	sim.manual = 0
	sim.grind_len = 0.0
	sim.grind_t = 0.0


func _ticks(sc: LineScore, sim: SkaterSim, secs: float) -> void:
	for i in int(round(secs / DT)):
		sim.pos += sim.vel * DT
		sc.tick(DT)


## An air from start to landing. `a` changes what it begins with, `l` the landing.
func _air(sc: LineScore, flips: Array, a := {}, l := {}, grabs: Array = []) -> void:
	var e := {"e": "air", "t": 0.0, "pos": Vector3.ZERO, "kind": "pop", "vert": false, "group": 0}
	e.merge(a, true)
	sc.on_event(e)
	for k: String in ["slope", "climb", "stance", "up"]:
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


## Popped on to an edge, along it with the clock running, popped off and down beside it.
func _grind(sc: LineScore, sim: SkaterSim, g: int, length: float, type := "5050", flips: Array = [], secs := 0.5, off := "pop", late := false) -> void:
	sc.on_event({"e": "air", "t": 0.0, "pos": sim.pos, "kind": "pop", "vert": false, "group": 0, "late": late})
	for f in flips:
		sc.on_event({"e": "catch", "t": 0.4, "pos": sim.pos, "id": f, "n": 1, "clean": true, "to_land": 0.1})
	sc.on_event({"e": "lock", "t": 0.5, "pos": sim.pos, "type": type, "fs": true, "group": g, "kind": "ledge", "speed": 5.0, "spin": 0.0, "poly": g, "ground": false})
	if secs > 0.0:
		_on(sc, sim, length, secs)
	sc.on_event({"e": "grind_end", "t": 1.0, "pos": sim.pos, "why": off, "type": type, "dur": secs, "len": length, "poly": g, "fs": true, "group": g})
	_roll(sim)
	sc.on_event({"e": "air", "t": 1.0, "pos": sim.pos, "kind": off, "vert": false, "group": g})
	sc.on_event({"e": "land", "t": 1.5, "pos": sim.pos, "quality": 2, "spin": 0.0, "air": 0.3, "height": 0.2, "dist": 1.5, "kind": off, "vert": false, "fakie": false, "drop": 0.42, "group": 0})


func _on(sc: LineScore, sim: SkaterSim, length: float, secs: float) -> void:
	sim.state = SkaterSim.S.GRIND
	var n := maxi(1, int(round(secs / DT)))
	for i in n:
		sim.grind_len = length * (i + 1) / n
		sim.grind_t = secs * (i + 1) / n
		sim.pos += F * length / n
		sc.tick(DT)


## Something in hand, not finished.
func _in_hand(sc: LineScore, sim: SkaterSim, what: String) -> void:
	match what:
		"air", "grind":
			sc.on_event({"e": "air", "t": 0.0, "pos": sim.pos, "kind": "pop", "vert": false, "group": 0})
			sc.on_event({"e": "catch", "t": 0.4, "pos": sim.pos, "id": "treflip", "n": 1, "clean": true, "to_land": 0.1})
			if what == "grind":
				sc.on_event({"e": "lock", "t": 0.5, "pos": sim.pos, "type": "5050", "fs": true, "group": 1, "kind": "ledge", "speed": 5.0, "spin": 0.0, "poly": 1, "ground": false})
				_on(sc, sim, 2.0, 0.4)
		"manual":
			sc.on_event({"e": "manual", "t": 0.0, "nose": false, "group": 0})
			sim.manual = 1
			_ticks(sc, sim, 0.6)
		"wall":
			sc.on_event({"e": "wall", "t": 0.0, "group": 3, "plant": false})
			sim.state = SkaterSim.S.WALL
			_ticks(sc, sim, 0.5)
	_roll(sim)


## A run begun again is begun again: nothing of the run before is paid in it, shown in it, or keeps it open.
func test_a_restart_starts_from_nothing() -> void:
	var sim := await make_sim(_kit())
	var honest := _score(sim)
	_air(honest, [])
	_grind(honest, sim, 2, 3.0)
	var worth := honest.value()
	for what: String in ["air", "grind", "manual", "wall"]:
		for times: int in [1, 3]:
			var sc := _score(sim)
			for i in times:
				_in_hand(sc, sim, what)
				sc.start(120.0)
			check(sc.value() == 0 and sc.live().is_empty() and not sc.open, "%s in hand, begun again: %s is on the screen" % [what, sc.live()])
			_ticks(sc, sim, 2.0)
			check(sc.items.is_empty() and sc.live().is_empty() and not sc.open, "%s in hand, begun again: %s after two seconds" % [what, sc.live()])
			_air(sc, [])
			_grind(sc, sim, 2, 3.0)
			check(sc.value() == worth, "%s in hand, begun again %d times: the first grind pays %d, %d without" % [what, times, sc.value(), worth])
		var sh := _score(sim)
		_in_hand(sh, sim, what)
		sh.start(5.0)
		_ticks(sh, sim, 5.2)
		check(sh.over, "%s in hand, begun again: a run of 5 s still goes on" % what)


func _play(sim: SkaterSim, sc: LineScore, secs: float, keys: Callable) -> Dictionary:
	var inp := SimInput.new()
	var r := {"opened": -1.0, "closed": -1.0, "at": -1.0}
	for i in int(secs / DT):
		var t := i * DT
		keys.call(t, inp)
		sim.tick(inp, DT)
		for e in sim.events:
			sc.on_event(e)
		sim.events.clear()
		sc.tick(DT)
		if sc.open and r.opened < 0.0:
			r.opened = t
		if r.opened > 0.0 and not sc.open and r.closed < 0.0:
			r.closed = t
			break
	return r


func _tap(how: String, t: float, inp: SimInput, sim: SkaterSim) -> void:
	match how:
		"pop", "pop and push":
			inp.pop = fmod(t, 0.66) < 0.10
			inp.push = how == "pop and push"
		"lock":
			inp.lock = fmod(t, 0.2) < 0.10
		"lock long":
			inp.lock = fmod(t, 0.7) < 0.35
		"turn":
			inp.left = fmod(t, 0.5) < 0.10
		"balanced":
			inp.lock = true
			inp.y = clampf(2.4 * sim.bal + 1.2 * sim.bal_v, -1.0, 1.0) * (1.0 if sim.manual == 1 else -1.0)


## One kickflip and then a key tapped over and over: the line banks itself. A manual really balanced is skating.
func test_taps_hold_no_line_open() -> void:
	var sim := await make_sim(_kit())
	for how: String in ["nothing", "pop", "pop and push", "lock", "lock long", "turn", "balanced"]:
		sim.reset(Vector3(0, 0, 60), F, 6.0)
		var sc := LineScore.new()
		sc.setup(sim, {})
		sc.start(120.0)
		var r := _play(sim, sc, 60.0, func(t: float, inp: SimInput):
			inp.pop = t > 0.2 and t < 0.5
			inp.flip = t > 0.52 and t < 0.60
			inp.x = 0.35 if t > 2.2 and how != "balanced" else 0.0
			inp.y = 0.0
			inp.push = false
			inp.lock = false
			inp.left = false
			if t > 1.8:
				_tap(how, t, inp, sim))
		info[how] = snappedf(r.closed - r.opened, 0.1) if r.closed > 0.0 else "open to the end"
		if how == "balanced":
			check(r.opened > 0.0 and (r.closed < 0.0 or r.closed - r.opened > 7.0), "a manual balanced by hand holds a line open: %s" % [info[how]])
		else:
			check(r.opened > 0.0 and r.closed > 0.0 and r.closed - r.opened < 10.0, "%s: one kickflip's line stays open %s s" % [how, info[how]])


## Ten ledges far apart are ten lines, whatever is tapped on the way.
func test_one_trick_per_place_with_taps_between() -> void:
	var sim := await make_sim(_kit())
	var totals := {}
	for how: String in ["rolled", "pop", "lock"]:
		var sc := _score(sim)
		sim.pos = Vector3(0, 0, 70)
		for n in 10:
			_grind(sc, sim, n + 1, 3.0)
			for i in int(8.5 / DT):
				sim.pos += sim.vel * DT
				sc.tick(DT)
				if how == "pop" and i % 60 == 20:
					_air(sc, [], {}, {"dist": 2.5})
				if how == "lock" and i % 84 == 20:
					sc.on_event({"e": "manual", "t": 0.0, "nose": false, "group": 0})
				if how == "lock" and i % 84 == 62:
					sc.on_event({"e": "manual_end", "t": 0.35, "why": "let go", "dur": 0.35, "nose": false})
		sc.bank()
		totals[how] = [sc.total, sc.lines.size()]
	info["totals, lines"] = totals
	for how: String in ["pop", "lock"]:
		check(totals[how][0] < totals.rolled[0] * 1.6, "with %s tapped in between %d, rolled in between %d" % [how, totals[how][0], totals.rolled[0]])


## A plain hop has no place in a line: on to something, off it, over it, out of a bank or down a few steps. Something done in it has.
func test_a_plain_ollie_is_no_place() -> void:
	var sim := await make_sim(_kit())
	var meta := {"gaps": [
		{"name": "Five", "from_box": [[-2, 0.7, 0], [2, 2, 3]], "to_box": [[-2, 0, -9], [2, 1, -2]], "group": 16, "pts": 150},
		{"name": "Eight", "from_box": [[8, 1.1, 0], [12, 3, 3]], "to_box": [[8, 0, -9], [12, 1, -3]], "group": 17, "pts": 150}]}
	for c: Array in [
			["up on to a block", {}, {"group": 5, "drop": -0.45}, 5, false],
			["off a block", {"group": 7}, {"drop": 0.6}, 7, false],
			["over a bench", {}, {"over": [8], "dist": 4.0}, 8, false],
			["out of a bank", {"group": 6, "slope": 0.9, "climb": 2.0}, {"height": 0.8}, 6, false],
			["up a bank by popping on it", {"group": 6, "slope": 0.9}, {"group": 9, "drop": -1.0, "up": Vector3(0, 0.9, 0.43)}, 9, false],
			["down five steps", {"pos": Vector3(0, 0.8, 1)}, {"pos": Vector3(0, 0, -4), "drop": 0.8, "dist": 5.0}, 16, false],
			["down eight stairs", {"pos": Vector3(10, 1.3, 1)}, {"pos": Vector3(10, 0, -5), "drop": 1.3, "dist": 6.2}, 17, true]]:
		for flip: bool in [false, true]:
			var sc := _score(sim, meta)
			_air(sc, ["kickflip"] if flip else [], c[1], c[2])
			var is_place: bool = sc.spots.has(c[3])
			check(is_place == (flip or bool(c[4])), "%s%s: %s" % [c[0], " with a kickflip" if flip else "", "a place" if is_place else "no place"])
			if not flip and not c[4]:
				check(sc.value() < 110, "%s, a plain ollie: %d" % [c[0], sc.value()])
			if c[3] in [16, 17]:
				check(sc.gaps_landed.size() == 1, "%s: the gap has its name (%s)" % [c[0], sc.gaps_landed])
	# a plain hop wears nothing that it does not count for
	for before: int in [0, 1, 3]:
		var sc := _score(sim)
		for i in before:
			_air(sc, [], {}, {"group": 5, "drop": -0.25})
			sc.bank()
		_air(sc, ["kickflip"], {}, {"group": 5, "drop": -0.25})
		info["kickflip after %d hops" % before] = sc.value()
		check(sc.value() == int(info["kickflip after 0 hops"]), "after %d plain hops on to it a kickflip on to it pays %d, %d without" % [before, sc.value(), info["kickflip after 0 hops"]])


## An obstacle grinded for the first time in a line is something new, whether the clock ran in the grind or not: it gives the wear of
## plain ground back and keeps the line open. One visit wears it once.
func test_a_new_ledge_is_something_new() -> void:
	var sim := await make_sim(_kit())
	var worth := {}
	for how: String in ["no time", "time"]:
		var sc := _score(sim)
		sim.pos = Vector3(0, 0, 70)
		for n in 8:
			_air(sc, ["kickflip"] if n % 2 == 0 else ["heelflip"])
			_ticks(sc, sim, 1.0)
			_air(sc, ["hardflip"] if n % 2 == 0 else ["treflip"])
			_ticks(sc, sim, 1.0)
			_grind(sc, sim, n + 1, 5.5, ["5050", "nose", "50", "tailslide", "noseslide", "crook", "board", "smith"][n], [], 0.0 if how == "no time" else 0.9)
			_ticks(sc, sim, 1.6)
		worth[how] = [sc.value(), sc.lines.size(), sc.mult]
		check(sc.lines.is_empty() and sc.mult == 8, "two flips and a new ledge, eight times over, clock %s: %d lines, x%d" % [how, sc.lines.size() + 1, sc.mult])
	info["worth, lines, places"] = worth
	# (the clock that gives plain ground back stands elsewhere in the two: a step of it here or there)
	check(absf(float(worth["time"][0]) - float(worth["no time"][0])) < 0.05 * float(worth["no time"][0]), "the same line is worth %s" % [worth])
	# visits to one ledge
	var sc := _score(sim)
	var pays: Array = []
	for n in 3:
		_grind(sc, sim, 4, 4.0, ["5050", "nose", "board"][n])
		pays.append(sc.value())
		sc.bank()
		_ticks(sc, sim, 5.0)
	check(int(sc.used_spot.get(4, 0)) == 3, "three visits are %d: %s" % [int(sc.used_spot.get(4, 0)), pays])


## A gap is what was jumped: not a hop up a step of the flight, not a tap beside it, not from the thing back on to the same thing.
func test_a_gap_is_what_was_jumped() -> void:
	var sim := await make_sim(_kit())
	var meta := {"gaps": [
		{"name": "Flight", "from_box": [[-2, 1.1, 0], [2, 3, 3]], "to_box": [[-2, 0, -9], [2, 1, -3]], "group": 17, "pts": 150},
		{"name": "Weir", "from_box": [[20, 0, 0], [24, 2, 4]], "to_box": [[20, 0, -8], [24, 2, -2]], "group": 98, "over": 98, "pts": 150},
		{"name": "Hip", "from_group": 32, "to_group": 33, "to_box": [[40, 0, 0], [50, 3, 9]], "steep": true, "pts": 150},
		{"name": "Road", "from_box": [[60, 3, 0], [66, 6, 4]], "to_group": 110, "to_box": [[50, 0, -9], [60, 5, 9]], "pts": 150}]}
	for c: Array in [
			["up a step of the flight", {"pos": Vector3(0, 0.0, -5)}, {"pos": Vector3(0, 0.3, -3.5), "over": [17], "group": 17, "drop": -0.3}, ""],
			["up beside it, along its top", {"pos": Vector3(-3.5, 1.2, 2)}, {"pos": Vector3(0, 1.2, 2), "over": [17]}, ""],
			["down the flight", {"pos": Vector3(0, 1.2, 1)}, {"pos": Vector3(0, 0, -5), "over": [17], "drop": 1.2, "dist": 6.0}, "Flight"],
			["down the flight, popped early", {"pos": Vector3(0, 1.2, 4.6)}, {"pos": Vector3(0, 0, -4), "over": [17], "drop": 1.2, "dist": 8.6}, "Flight"],
			["over the weir", {"pos": Vector3(22, 0.4, 1)}, {"pos": Vector3(22, 0.4, -3), "over": [98], "dist": 4.0}, "Weir"],
			["past the end of the weir", {"pos": Vector3(22, 0.4, 1)}, {"pos": Vector3(22, 0.4, -3), "over": [], "dist": 4.0}, ""],
			["on to the weir", {"pos": Vector3(22, 0.4, 1)}, {"pos": Vector3(22, 0.9, -2.2), "group": 98, "over": [], "drop": -0.5}, ""],
			["over the hip", {"group": 32, "vert": true, "kind": "lip"}, {"pos": Vector3(45, 1, 5), "group": 33, "vert": true}, "Hip"],
			["a tap on the floor of the basin", {"group": 32, "slope": 1.0}, {"pos": Vector3(45, 0, 5), "group": 33}, ""],
			["down the chute on the chute", {"pos": Vector3(59.5, 4.6, 2), "group": 110}, {"pos": Vector3(57.3, 4.5, 2), "group": 110, "dist": 2.2}, ""],
			["off the road on to the chute", {"pos": Vector3(62, 4.6, 2)}, {"pos": Vector3(57.3, 3.5, 2), "group": 110, "dist": 5.0, "drop": 1.1}, "Road"]]:
		var sc := _score(sim, meta)
		_air(sc, ["kickflip"], c[1], c[2])
		check((sc.gaps_landed == [c[3]]) if c[3] != "" else sc.gaps_landed.is_empty(), "%s: %s" % [c[0], sc.gaps_landed])
	# the far edge of it is no way over it
	var sc := _score(sim, meta)
	sc.on_event({"e": "air", "t": 0.0, "pos": Vector3(22, 0.4, 1), "kind": "pop", "vert": false, "group": 0})
	sc.on_event({"e": "lock", "t": 0.5, "pos": Vector3(22, 0.9, -2.2), "type": "5050", "fs": true, "group": 98, "kind": "ledge", "speed": 5.0, "spin": 0.0, "poly": 1, "ground": false, "over": []})
	check(sc.gaps_landed.is_empty(), "locked on the weir itself: %s" % [sc.gaps_landed])


## Who leaves from a gap's own place has jumped that gap, whatever else he flew over on the way (Parapet Drop, 0 of 25 clean flights
## of the level's own test were called that: they pass over the second flight of the fish steps).
func test_a_gap_is_called_by_where_it_begins() -> void:
	var sim := await make_sim(_kit())
	var meta := {"gaps": [
		{"name": "Steps Two", "from_box": [[-42, 4, -27], [-37, 6, -24]], "to_box": [[-42, 3, -23], [-37, 5, -15]], "group": 147},
		{"name": "Parapet Drop", "from_box": [[-37, 4.8, -38], [-35, 6.6, -24]], "to_box": [[-51, -0.2, -33], [-37, 4.6, 20]]},
	]}
	var sc := _score(sim, meta)
	_air(sc, ["kickflip"], {"pos": Vector3(-36, 5.0, -26), "group": 46}, {"pos": Vector3(-39, 3.8, -20), "drop": 1.2, "over": [147]})
	check(sc.gaps_landed == ["Parapet Drop"], "off the parapet: %s" % [sc.gaps_landed])
	_air(sc, ["heelflip"], {"pos": Vector3(-39, 4.6, -25)}, {"pos": Vector3(-39, 3.4, -20), "drop": 1.2, "over": [147]})
	check(sc.gaps_landed == ["Parapet Drop", "Steps Two"], "down the steps: %s" % [sc.gaps_landed])
	_air(sc, ["shove"], {"pos": Vector3(-44, 4.6, -25)}, {"pos": Vector3(-39, 3.4, -20), "drop": 1.2, "over": [147]})
	check(sc.gaps_landed.size() == 2, "over the steps from the side, nothing new: %s" % [sc.gaps_landed])


## A transfer goes from one wall to another that faces another way, or across a real space; drifting along one coping is none.
func test_a_transfer_changes_walls() -> void:
	var sim := await make_sim(_kit())
	for c: Array in [
			["along one coping", Vector3(0, 0.1, 1), Vector3(0, 0.1, 1), 1.0, 2.5, false],
			["along a curve of it", Vector3(0, 0.1, 1), Vector3(0.4, 0.1, 0.9), 1.0, 2.5, false],
			["round a corner", Vector3(0, 0.1, 1), Vector3(1, 0.1, 0.1), 1.0, 2.0, true],
			["over a spine", Vector3(0, 0.1, 1), Vector3(0, 0.1, -1), 1.0, 2.0, true],
			["across a gap in it", Vector3(0, 0.1, 1), Vector3(0, 0.1, 1), 1.2, 5.0, true]]:
		var sc := _score(sim)
		_air(sc, [], {"vert": true, "kind": "lip", "group": 20, "up": c[1], "slope": 0.1}, {"group": 21, "vert": true, "up": c[2], "height": c[3], "dist": c[4]}, ["melon"])
		var nm: String = sc.items[-1].name if not sc.items.is_empty() else ""
		check(nm.contains("Transfer") == c[5], "%s: '%s'" % [c[0], nm])


## What is flush with the ground is not flown over.
func test_flush_things_are_not_flown_over() -> void:
	var k := _kit()
	k.group = 5
	k.box("steel", Vector3(-3, -0.2, -3), Vector3(3, 0.01, 0.6), false)
	k.group = 6
	k.box("granite", Vector3(17, 0, -1.4), Vector3(23, 0.30, -0.9), false)
	k.group = 0
	var sim := await make_sim(k)
	for c: Array in [[0.0, false], [20.0, true]]:
		sim.reset(Vector3(c[0], 0, 4.2), F, 6.0)
		sim.push_rest = 9.0
		var over := [[]]
		var took := [false]
		run(sim, 1.6, [[0.05, "pop", true], [0.45, "pop", false]], 60, func(s):
			for e in s.events:
				if e.e == "land" and e.kind == "pop":
					over[0] = e.over
					took[0] = true
			s.events.clear())
		check(took[0] and (not (over[0] as Array).is_empty()) == c[1], "over %s: %s" % ["a bench" if c[1] else "a plate flush with the ground", over[0]])


## Plain ground recovers with time, but not as fast as tricks can be done on it.
func test_plain_ground_is_no_living() -> void:
	var sim := await make_sim(_kit())
	var flips: Array = SkaterSim.FLIPS.keys()
	flips.sort_custom(func(a, b): return float(SkaterSim.FLIPS[a].pts) > float(SkaterSim.FLIPS[b].pts))
	var got := {}
	for every: float in [2.4, 3.2, 4.0, 5.0, 6.0, 8.0, 10.0, 12.0]:
		var sc := _score(sim)
		sim.pos = Vector3(0, 0, 70)
		var n := 0
		while not sc.over and n * every < 119.0:
			_air(sc, [flips[n % flips.size()]], {}, {"spin": 360.0 if n % 2 == 0 else -360.0})
			_ticks(sc, sim, every)
			n += 1
		sc.bank()
		got["%.1f" % every] = sc.total
	info["a flip with a whole turn every so many seconds, 120 s"] = got
	for k: String in got:
		check(got[k] < 5200, "every %s s: %d in a run on bare ground" % [k, got[k]])
	# but whoever comes back to it after a while finds it fresh
	var sc := _score(sim)
	for n in 8:
		_air(sc, [flips[n % 4]])
		_ticks(sc, sim, 1.5)
	_ticks(sc, sim, 40.0)
	check(sc.flat_n <= 1, "forty seconds later plain ground is still worn %d steps" % sc.flat_n)
	# a fall gives back what the line had, no more: the wear an obstacle took off in a lost line comes back with the obstacle
	var sf := _score(sim)
	for n in 12:
		_air(sf, [flips[n % flips.size()]])
		_ticks(sf, sim, 0.5)
	sf.bank()
	var worn := sf.flat_n
	for n in 4:
		_air(sf, ["heelflip"], {}, {"group": 5, "drop": -0.25})
		sf.on_event({"e": "bail", "t": 9.0, "pos": Vector3.ZERO, "why": "Hit the wall"})
	check(sf.flat_n >= worn - 1, "on to a pad and a fall, four times: plain ground was worn %d steps and is %d" % [worn, sf.flat_n])


## A place is where something was done that is worth it: not a manual of a metre and a half, not a brushed edge, not a trick botched.
func test_a_touch_is_no_place() -> void:
	var sim := await make_sim(_kit())
	var sc := _score(sim)
	sim.pos = Vector3(0, 0, 70)
	for n in 12:
		sc.on_event({"e": "manual", "t": 0.0, "nose": false, "group": n + 1})
		sim.manual = 1
		_ticks(sc, sim, 0.36)
		sc.on_event({"e": "manual_end", "t": 0.36, "why": "let go", "dur": 0.36, "nose": false})
		_roll(sim)
		_ticks(sc, sim, 1.0)
	sc.bank()
	info["twelve short manuals"] = sc.total
	check(sc.total < 500, "twelve taps of LOCK on twelve things: %d" % sc.total)
	var bad := _score(sim)
	sim.pos = Vector3(0, 0, 70)
	for n in 8:
		_air(bad, [], {}, {"group": n + 1, "drop": -0.2, "spin": 180.0, "quality": 0})
		_ticks(bad, sim, 1.0)
	check(bad.mult <= 1, "eight half turns landed badly on eight pads: x%d" % bad.mult)
	var br := _score(sim)
	br.on_event({"e": "air", "t": 0.0, "pos": sim.pos, "kind": "pop", "vert": false, "group": 0, "late": false})
	br.on_event({"e": "lock", "t": 0.5, "pos": sim.pos, "type": "5050", "fs": true, "group": 4, "kind": "ledge", "speed": 5.0, "spin": 0.0, "poly": 4, "ground": false, "over": [9], "height": 0.4, "dist": 4.5})
	_on(br, sim, 0.3, 0.06)
	br.on_event({"e": "grind_end", "t": 0.56, "pos": sim.pos, "why": "slip", "type": "5050", "dur": 0.06, "len": 0.3, "poly": 4, "fs": true, "group": 4})
	_roll(sim)
	check(br.mult <= 1, "an edge brushed after a plain hop: %s" % [br.spots])
	# what is worth it is one
	var ok := _score(sim)
	ok.on_event({"e": "manual", "t": 0.0, "nose": false, "group": 3})
	sim.manual = 1
	_ticks(ok, sim, 1.2)
	ok.on_event({"e": "manual_end", "t": 1.2, "why": "let go", "dur": 1.2, "nose": false})
	_roll(sim)
	check(ok.spots.has(3), "a manual of six metres on a pad is no place")


## Gaps dropped into off the end of a grind, the second edge of one grind, a manual that ends in a knock, gaps of lost lines.
func test_what_is_done_is_counted() -> void:
	var sim := await make_sim(_kit())
	var meta := {"gaps": [{"name": "Drop", "from_group": 46, "to_box": [[-9, -1, -99], [9, 1, 99]], "pts": 150}]}
	for off: String in ["pop", "end"]:
		var sc := _score(sim, meta)
		sim.pos = Vector3(0, 0, 5)
		_grind(sc, sim, 46, 3.0, "5050", [], 0.6, off)
		check(sc.gaps_landed == ["Drop"], "off the end by '%s': %s" % [off, sc.gaps_landed])
	# on along the next edge
	var g := _score(sim)
	g.on_event({"e": "air", "t": 0.0, "pos": sim.pos, "kind": "pop", "vert": false, "group": 0})
	g.on_event({"e": "lock", "t": 0.5, "pos": sim.pos, "type": "5050", "fs": true, "group": 141, "kind": "ledge", "speed": 5.0, "spin": 0.0, "poly": 1, "ground": false})
	_on(g, sim, 3.0, 0.5)
	g.on_event({"e": "grind_on", "t": 1.0, "pos": sim.pos, "group": 140, "poly": 2})
	_on(g, sim, 6.0, 0.5)
	check(g.spots.has(141) and g.spots.has(140), "one grind over two ledges: %s" % [g.spots.keys()])
	# and with the second new edge there is still one trick
	g.on_event({"e": "grind_end", "t": 2.0, "pos": sim.pos, "why": "pop", "type": "5050", "dur": 1.0, "len": 6.0, "poly": 2, "fs": true, "group": 140})
	check(g.items.size() == 1 and g.mult == 2, "%d tricks, x%d" % [g.items.size(), g.mult])
	_roll(sim)
	# a knock in a manual: what was on the screen is kept
	var m := _score(sim)
	_air(m, ["kickflip"])
	m.on_event({"e": "manual", "t": 0.0, "nose": false, "group": 0})
	sim.manual = 1
	_ticks(m, sim, 1.0)
	var shown := int(round((m.base + float(m.live().get("got", 0.0))) * m.mult))
	m.on_event({"e": "manual_end", "t": 1.0, "why": "stumble", "dur": 1.0, "nose": false})
	m.on_event({"e": "stumble", "t": 1.0, "pos": sim.pos, "why": "Knocked the wall"})
	_roll(sim)
	# (all of it, since round 4: half of it from Nov 27 to 29)
	check(absi(m.value() - shown) <= 1 and m.open, "the screen said %d, %d is in the line" % [shown, m.value()])
	# gaps of a line that was lost are not ticked off
	var l := _score(sim, meta)
	_grind(l, sim, 46, 3.0)
	l.on_event({"e": "bail", "t": 9.0, "pos": Vector3.ZERO, "why": "Hit the wall"})
	check(l.gaps_banked.is_empty(), "lost, and ticked off: %s" % [l.gaps_banked])
	_grind(l, sim, 46, 3.0)
	l.bank()
	check(l.gaps_banked == ["Drop"], "banked, and not ticked off: %s" % [l.gaps_banked])


## A pop that comes by itself, for somebody who keeps the key down, is worth half and no place, and so is the grind it leads into.
## It is told. Whoever lets go in time is paid in full.
func test_a_pop_that_came_by_itself() -> void:
	var sim := await make_sim(_kit())
	var pays := {}
	for late: bool in [false, true]:
		var sc := _score(sim)
		_air(sc, ["kickflip"], {"late": late}, {"over": [8], "dist": 4.0})
		pays["air %s" % late] = sc.value()
		check(sc.spots.has(8) == not late, "over a bench, %s: places %s" % ["late" if late else "let go", sc.spots.keys()])
		var told := ""
		for f in sc.feed:
			if f.k == "trick":
				told = f.why
		check((told == "late pop") == late, "%s: told '%s'" % ["late" if late else "let go", told])
		var g := _score(sim)
		_grind(g, sim, 4, 4.0, "5050", ["kickflip"], 0.6, "pop", late)
		pays["grind %s" % late] = g.value()
		check(g.spots.has(4) == not late, "a ledge, %s: places %s" % ["late" if late else "let go", g.spots.keys()])
	info["paid"] = pays
	check(absf(pays["air true"] - 0.5 * pays["air false"]) < 2.0, "an air that came by itself pays half: %s" % [pays])
	check(pays["grind true"] < 0.55 * pays["grind false"], "a grind that came by itself pays half: %s" % [pays])
	# on the simulation: POP held on to a ledge's end against POP let go
	var k := TestKit.new(holder)
	k.plane("concrete", 100, -200, 180, 80)
	k.box("granite", Vector3(138, 0, -30), Vector3(142, 0.35, 0), true)
	var real := await make_sim(k)
	for held: bool in [false, true]:
		real.reset(Vector3(140, 0, 8), F, 6.5)
		real.push_rest = 9.0
		var late := [[]]
		run(real, 2.5, [[0.2, "pop", true]] if held else [[0.2, "pop", true], [0.95, "pop", false]], 60, func(s):
			for e in s.events:
				if e.e == "air" and e.kind == "pop": late[0].append(e.get("late", false))
			s.events.clear())
		check(late[0].size() >= 1 and late[0][0] == held, "POP %s at a ledge of 0.35 m: late %s" % ["held" if held else "let go", late[0]])


## A fall takes back what the line had given, not what time had: plain ground that has rested is rested. (In a review: twelve flat tricks,
## ten new ledges in 26 s, a fall, and the ground was as worn as before all that.)
func test_a_fall_does_not_take_the_clock_back() -> void:
	var sim := await make_sim(_kit())
	var flips := ["kickflip", "heelflip", "shove", "fs_shove", "treflip", "laser", "hardflip", "inward", "kickflip", "heelflip", "shove", "fs_shove"]
	var rested: Array = []
	for what: String in ["nothing", "a line and a fall"]:
		var sc := _score(sim)
		for f: String in flips:
			_air(sc, [f])
		sc.bank()
		var worn := sc.flat_n
		_roll(sim)
		if what == "nothing":
			_ticks(sc, sim, 26.0)
		else:
			for g in 10:
				sc.patience = 3.0
				_grind(sc, sim, 10 + g, 3.0)
				_roll(sim)
				sc.patience = 3.0
				_ticks(sc, sim, 1.0)
				sc.patience = 3.0
				_ticks(sc, sim, 1.0)
			sc.on_event({"e": "bail", "why": "Slipped out"})
		rested.append([worn, sc.flat_n, sc.flat_run])
	info["worn, after it"] = rested
	check(rested[0][1] < rested[0][0], "time gives nothing back: %s" % [rested])
	check(absi(int(rested[1][1]) - int(rested[0][1])) <= 2, "a lost line: %s" % [rested])


## Varied lines are what pays: the same trick at ten places is not half of ten different ones at the same ten. (The prover's "linker", one
## kickflip and one grind at every place, made 14,524 in a minute in its lot, two thirds of what a varied skater makes in two.)
func test_one_trick_everywhere_is_no_varied_line() -> void:
	var sim := await make_sim(_kit())
	var flips := ["kickflip", "heelflip", "shove", "fs_shove", "treflip", "laser", "hardflip", "inward"]
	var grinds := ["5050", "50", "nose", "crook", "smith", "feeble", "board", "lip", "noseslide", "tailslide"]
	var worth := {}
	for kind: String in ["flips on to pads", "grinds"]:
		for varied: bool in [false, true]:
			var sc := _score(sim)
			for g in 10:
				sc.patience = 3.0
				if kind == "grinds":
					_grind(sc, sim, 20 + g, 4.0, grinds[g] if varied else "5050")
				else:
					_air(sc, [flips[g % 8] if varied else "kickflip"], {"pos": Vector3(g, 0, 0)}, {"group": 20 + g, "drop": -0.4})
				_roll(sim)
				_ticks(sc, sim, 0.4)
			worth["%s, %s" % [kind, "varied" if varied else "one"]] = [int(sc.base), sc.spots.size()]
	info["points, places"] = worth
	for kind: String in ["flips on to pads", "grinds"]:
		var one: Array = worth["%s, one" % kind]
		var all: Array = worth["%s, varied" % kind]
		check(one[1] == 10 and all[1] == 10, "%s: places %s %s" % [kind, one, all])
		# (what each trick is worth by itself is not the same: the varied ones are dearer, so they are put on the dearness of the one)
		var share := float(one[0]) / float(all[0])
		info[kind] = snappedf(share, 0.01)
		check(share < 0.5, "%s: one trick at ten places is %.0f %% of ten tricks at ten places" % [kind, share * 100.0])
