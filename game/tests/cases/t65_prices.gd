extends TestCase
## What the rehearsal and the review of the worklist found wrong with the prices (rounds/02/rehearsal/verdict.md, worst thing 10 and section 2;
## rounds/02/worklist_truth). Written before the code.

const F := Vector3(0, 0, -1)
const DT := 1.0 / 120.0


func _score(meta := {}) -> LineScore:
	var sc := LineScore.new()
	sc.start(120.0)
	return sc


func _air(sc: LineScore, flips: Array, a := {}, l := {}) -> void:
	var e := {"e": "air", "t": 0.0, "pos": Vector3.ZERO, "kind": "pop", "vert": false, "group": 0, "late": false}
	e.merge(a, true)
	sc.on_event(e)
	for k: String in ["slope", "climb", "stance", "up"]:
		if a.has(k) and not sc.air.is_empty():
			sc.air[k] = a[k]
	for f in flips:
		sc.on_event({"e": "catch", "t": 0.4, "pos": Vector3.ZERO, "id": f, "n": 1, "clean": false, "to_land": 0.1})
	var d := {"e": "land", "t": 0.6, "pos": Vector3.ZERO, "quality": 2, "spin": 0.0, "air": 0.6, "height": 0.4, "dist": 3.0, "kind": e.kind, "vert": e.vert, "fakie": false, "drop": 0.0, "group": 0, "up": Vector3.UP, "over": []}
	d.merge(l, true)
	sc.on_event(d)


func _grind(sc: LineScore, g: int, length: float, type := "5050", out_flips: Array = [], out := {}) -> void:
	sc.on_event({"e": "air", "t": 0.0, "pos": Vector3.ZERO, "kind": "pop", "vert": false, "group": 0, "late": false})
	sc.on_event({"e": "lock", "t": 0.5, "pos": Vector3.ZERO, "type": type, "fs": true, "group": g, "kind": "ledge", "speed": 5.0, "spin": 0.0, "poly": g, "ground": false, "over": [], "height": 0.4, "dist": 2.0, "drop": -0.4, "up": Vector3.UP, "vert": false})
	sc.on_event({"e": "grind_end", "t": 1.2, "pos": Vector3.ZERO, "why": "pop", "type": type, "dur": 0.8, "len": length, "poly": g, "surf": "granite", "fs": true, "kind": "ledge", "group": g})
	var a := {"t": 1.2, "group": g}
	var l := {"drop": 0.42}
	l.merge(out, true)
	_air(sc, out_flips, a, l)


## A flip out of a grind is the best-looking thing to do with a ledge: it is not "same spot" for the grind before it.
func test_a_flip_out_is_paid_whole() -> void:
	var sc := _score()
	_grind(sc, 7, 3.0, "5050", ["kickflip"])
	var flip: Dictionary = sc.items[-1]
	check(String(flip.name).contains("Kickflip") and int(flip.spot) == 7, "what it is: %s" % flip)
	check(int(flip.pts) >= int(0.95 * int(flip.full)), "paid %d of %d" % [flip.pts, flip.full])
	info["flip out"] = [flip.pts, flip.full]
	# the same ledge again in a later line is worn, flip out and all
	sc.bank()
	_grind(sc, 7, 3.0, "nose", ["heelflip"])
	check(int(sc.items[-1].pts) <= int(0.75 * int(sc.items[-1].full)), "the ledge again: %d of %d" % [sc.items[-1].pts, sc.items[-1].full])
	# and hopping off and on the same ledge with no grind in between is the same spot as ever
	var s2 := _score()
	for i in 2:
		_air(s2, ["kickflip"] if i == 0 else ["heelflip"], {"group": 9}, {"drop": 0.5})
	check(int(s2.items[1].pts) <= int(0.75 * int(s2.items[1].full)), "off it twice: %d of %d" % [s2.items[1].pts, s2.items[1].full])


## Flat ground is worn down fast, but a flip is never nothing: five points, however often and however fast.
func test_flat_ground_has_a_floor() -> void:
	for gap: float in [1.2, 1.5, 2.0]:
		var sc := _score()
		var least := 999
		var sum := 0
		for i in 40:
			_air(sc, [["kickflip", "heelflip", "shove"][i % 3]])
			least = mini(least, int(sc.items[-1].pts))
			sum += int(sc.items[-1].pts)
			for k in int(gap / DT):
				sc.tick(DT)
		check(least >= 5, "every %.1f s: %d points" % [gap, least])
		info["every %.1f s" % gap] = [least, sum]
		check(sum <= 900, "every %.1f s: %d points for forty on flat ground" % [gap, sum])
	# an ollie is nothing much
	var s3 := _score()
	for i in 20:
		_air(s3, [])
	check(s3.base <= 25.0, "twenty ollies: %d" % int(s3.base))


## A second line at new places pays half of the first, whatever kind of line it is; who banks one trick at a time gets nothing back.
func test_a_second_line_at_new_places() -> void:
	var rows := {}
	for mix: Array in [
			["6 grinds of 3 kinds", ["g5050", "gnose", "gcrook", "g5050", "gnose", "gcrook"]],
			["6 grinds of 2 kinds", ["g5050", "gnose", "g5050", "gnose", "g5050", "gnose"]],
			["three 50-50s", ["g5050", "g5050", "g5050"]],
			["6 flips of 3 kinds over 6 things", ["fkickflip", "fheelflip", "ftreflip", "fkickflip", "fheelflip", "ftreflip"]],
			["grind flip grind flip", ["g5050", "fkickflip", "gnose", "fheelflip"]],
			["2 kickflips", ["fkickflip", "fkickflip"]],
			["grinds with flips out", ["o5050", "onose", "ocrook"]]]:
		var sc := _score()
		var pay: Array = []
		var g := 10
		for line in 3:
			for t: String in mix[1]:
				g += 1
				sc.patience = 3.0
				if t[0] == "g":
					_grind(sc, g, 3.0, t.substr(1))
				elif t[0] == "o":
					_grind(sc, g, 3.0, t.substr(1), ["kickflip"])
				else:
					_air(sc, [t.substr(1)], {"pos": Vector3(g, 0, 0)}, {"over": [g], "dist": 4.0})
			pay.append(sc.value())
			sc.bank()
		rows[mix[0]] = [pay, snappedf(float(pay[1]) / pay[0], 0.01), snappedf(float(pay[2]) / pay[0], 0.01)]
		# (two times the same flip over two things is no line to speak of: a line of three places and more is what gives something back)
		check(pay[1] >= (0.45 if mix[0] == "2 kickflips" else 0.5) * pay[0], "%s: second line %.2f of the first" % [mix[0], float(pay[1]) / pay[0]])
		check(pay[2] >= 0.35 * pay[0], "%s: third line %.2f of the first" % [mix[0], float(pay[2]) / pay[0]])
	info["lines"] = rows
	# one trick a line, at a new place every time: worn as ever
	var s1 := _score()
	var got: Array = []
	for i in 8:
		_air(s1, ["kickflip"], {"pos": Vector3(i, 0, 0)}, {"over": [100 + i], "dist": 4.0})
		got.append(s1.value())
		s1.bank()
	info["one kickflip a line"] = got
	check(got[7] <= 0.40 * got[0], "a kickflip over something new, line after line: %s" % [got])


## Off a tread of a flight on to the floor, over the treads below it: that is the flight (worklist 104). Up a bank's foot on to its face too.
func test_off_a_tread_is_the_flight() -> void:
	var sc := _score()
	_air(sc, ["kickflip"], {"group": 151}, {"over": [151], "drop": 0.29})
	check(int(sc.items[-1].spot) == 151, "popped off a tread, over the next: spot %d" % int(sc.items[-1].spot))
	_air(sc, ["heelflip"], {"group": 40, "slope": 1.0}, {"group": 40, "drop": -0.05, "up": Vector3(0, 0.9, 0.43)})
	check(int(sc.items[-1].spot) == 40, "from the foot of a bank on to its face: spot %d" % int(sc.items[-1].spot))
	_air(sc, ["shove"], {"group": 41, "slope": 1.0}, {"group": 41, "drop": 0.0})
	check(int(sc.items[-1].spot) == 0, "on the flat of one thing: no place")


## A long slide across the way has a name.
func test_a_powerslide_has_a_name() -> void:
	var sim := SkaterSim.new()
	var sc := LineScore.new()
	sc.sim = sim
	sc.start(60.0)
	sim.vel = F * 5.0
	for c: Array in [[0.2, false], [0.55, true], [1.0, true]]:
		var was := sc.items.size()
		sc.on_event({"e": "slide", "t": 0.0, "pos": Vector3.ZERO, "dir": 1})
		for i in int(float(c[0]) / DT):
			sc.tick(DT)
		sc.on_event({"e": "slide_end", "t": c[0], "pos": Vector3.ZERO, "dur": c[0]})
		check((sc.items.size() > was) == bool(c[1]), "%.2f s: %s" % [c[0], sc.items])
		if sc.items.size() > was:
			check(String(sc.items[-1].name) == "Powerslide" and int(sc.items[-1].pts) > 3 and int(sc.items[-1].pts) < 60, "%s" % sc.items[-1])
	sc.on_event({"e": "slide", "t": 0.0, "pos": Vector3.ZERO, "dir": 1})
	sc.on_event({"e": "revert", "t": 0.1, "pos": Vector3.ZERO, "dir": 1, "fs": true})
	sc.on_event({"e": "revert_end", "t": 0.3, "pos": Vector3.ZERO})
	check(String(sc.items[-1].name) == "Revert", "a revert is a revert: %s" % sc.items[-1])


## The clock of a line waits for who is crouched for the next jump, a second at the most; whoever just rolls it runs out on.
func test_the_line_waits_for_a_crouch() -> void:
	var sim := SkaterSim.new()
	var sc := LineScore.new()
	sc.sim = sim
	sim.state = SkaterSim.S.RIDE
	sim.vel = F * 5.0
	var lived := {}
	for crouch: float in [0.0, 0.6, 9.0]:
		sc.start(60.0)
		_air(sc, ["kickflip"])
		var t := 0.0
		while sc.open and t < 9.0:
			sim.loading = crouch > 0.0 and t > 1.0 and t < 1.0 + crouch
			sc.tick(DT)
			t += DT
		lived[crouch] = snappedf(t, 0.01)
	sim.loading = false
	info["seconds"] = lived
	check(lived[0.6] > lived[0.0] + 0.5, "crouched for 0.6 s: %s" % lived)
	check(lived[9.0] < lived[0.0] + 1.3, "crouched for ever: %s" % lived)


## A wall that is no obstacle of its own is the wall of its district: a place once in a line, by name. (The rehearsal, 2667: "Wallride 132, no obstacle".)
func test_a_wallride_is_a_place() -> void:
	var sq := func(x: float, w: float) -> Array: return [[x, -w], [x + w * 2.0, -w], [x + w * 2.0, w], [x, w]]
	var sc := LineScore.new()
	var sim := SkaterSim.new()
	sc.setup(sim, {"gaps": [], "zones": [
		{"name": "hall", "display": "Turbine hall", "area": sq.call(0.0, 20.0)},
		{"name": "pit", "display": "Pit", "area": sq.call(5.0, 2.0)},
		{"name": "yard", "display": "Yard", "area": sq.call(100.0, 20.0)}, {"name": "bounds", "display": "Boundaries", "area": []}]})
	var ride := func(at: Vector3, g: int, secs: float) -> void:
		sc.on_event({"e": "air", "t": 0.0, "pos": at, "kind": "pop", "vert": false, "group": 0, "late": false})
		sc.on_event({"e": "wall", "t": 0.2, "pos": at, "speed": 5.0, "group": g, "spin": 0.0, "plant": false})
		sim.state = SkaterSim.S.WALL
		sim.vel = F * 5.0
		for i in int(secs / DT):
			sc.tick(DT)
		sc.on_event({"e": "wall_end", "t": 0.2 + secs, "pos": at, "why": "fall", "dur": secs})
		sim.state = SkaterSim.S.RIDE
	sc.start(120.0)
	ride.call(Vector3(30, 0, 0), 0, 0.5)
	check(sc.items.size() == 1 and String(sc.items[0].name) == "Wallride", "%s" % [sc.items])
	check(sc.mult == 1 and sc.spots.size() == 1, "a place: %s" % [sc.spots])
	check(sc.wall_name(int(sc.spots.keys()[0])) == "Turbine Hall Wall", "its name: %s" % sc.wall_name(int(sc.spots.keys()[0])))
	ride.call(Vector3(34, 0, 5), 0, 0.5)
	check(sc.spots.size() == 1, "the same district's: no other place: %s" % [sc.spots])
	ride.call(Vector3(7, 0, 0), 0, 0.5)
	check(sc.spots.size() == 2 and sc.spots.keys().any(func(k): return sc.wall_name(int(k)) == "Pit Wall"), "of two over each other the smaller: %s" % [sc.spots])
	ride.call(Vector3(120, 0, 0), 0, 0.5)
	check(sc.mult == 3, "another district's: %s" % [sc.spots])
	ride.call(Vector3(120, 0, 0), 44, 0.5)
	check(sc.mult == 4 and sc.spots.has(44), "a wall that is an obstacle is that one: %s" % [sc.spots])
	ride.call(Vector3(500, 0, 0), 0, 0.5)
	check(sc.mult == 4, "out there is none: %s" % [sc.spots])
	# a touch of a wall is none
	sc.start(120.0)
	ride.call(Vector3(30, 0, 0), 0, 0.1)
	check(sc.spots.is_empty(), "a touch: %s %s" % [sc.items, sc.spots])
	check(sc.wall_name(7) == "" and sc.wall_name(10003) == "" and sc.wall_name(20099) == "", "what is none has no such name")


## TURN held through a whole jump off the flat gives half a turn when nobody was wound up for more: what a whole one needs is said (the rehearsal,
## 5147: "spin key held through a jump: 360 expected, 180 got"); twice in a run, and to nobody who did something else.
func test_a_half_turn_that_was_meant_for_a_whole_one() -> void:
	var sim := SkaterSim.new()
	var sc := LineScore.new()
	sc.setup(sim, {})
	var told := func() -> int: return sc.feed.filter(func(f): return f.k == "tell" and String(f.get("tip", "")) == "turn").size()
	var jump := func(spin: float, rel: float, wound: float, kind := "pop", up := Vector3.UP) -> int:
		sc.feed.clear()
		sim.takeoff_kind = kind
		sim.takeoff_up = up
		sim.spin_total = spin
		sim.turn_rel = rel
		sim.spin_wound = wound
		_air(sc, [], {"kind": kind}, {"spin": spin, "kind": kind})
		return told.call()
	sc.start(120.0)
	check(jump.call(228.0, 0.0, 0.0) == 1, "held to the ground: said")
	check(jump.call(-200.0, 0.05, 0.0) == 1, "the other way, let go of just before it: said")
	check(jump.call(228.0, 0.0, 0.0) == 0, "not a third time in a run")
	sc.start(120.0)
	check(jump.call(228.0, 0.3, 0.0) == 0, "let go of for half a turn")
	check(jump.call(228.0, 0.0, 1.0) == 0, "wound up it was")
	check(jump.call(330.0, 0.0, 0.0) == 0, "it came round")
	check(jump.call(150.0, 0.0, 0.0) == 0, "half a turn and no more")
	check(jump.call(228.0, 0.0, 0.0, "roll") == 0, "no jump")
	check(jump.call(228.0, 0.0, 0.0, "pop", Vector3(0, 0.6, 0.8)) == 0, "off a ramp")
	sc.start(120.0)
	check(jump.call(228.0, 0.0, 0.0) == 1, "in the next run again")


## One sort of trick in the air after the other: the third in a row is told and pays less, the next less still; anything of another sort in between and it is whole again.
## (Nov 27, 218 runs of bots counted again: whoever jumps anywhere and flicks in every air got 53 % of what the varied skater gets; with it 37 %. The varied one 95 %, a beginner 98.)
func test_the_same_sort_in_a_row() -> void:
	var over := func(sc: LineScore, g: int, flips: Array) -> Dictionary:
		sc.patience = 3.0
		_air(sc, flips, {"pos": Vector3(g, 0, 0)}, {"over": [g], "dist": 4.0})
		return sc.items[-1]
	# six flips never seen before, over six things: whole, all of them
	var all6: Array = ["kickflip", "heelflip", "treflip", "shove", "hardflip", "laser"]
	var sc := _score()
	var got: Array = []
	for i in 6:
		var it: Dictionary = over.call(sc, 20 + i, [all6[i]])
		got.append(snappedf(float(it.pts) / float(it.full), 0.01))
	info["six flips, all new, over six things"] = got
	check(got.min() > 0.95, "new ones are in no row: %s" % [got])
	# the same six again, over six other things (with a run between that wears nothing: what is left of each is told against what one of them pays)
	sc = _score()
	for i in 6:
		sc.used_part["flip " + String(all6[i])] = 1
	got = []
	for i in 6:
		var it: Dictionary = over.call(sc, 20 + i, [all6[i]])
		got.append(snappedf(float(it.pts) / float(it.full) / 0.85, 0.01))
	info["six flips he has shown, over six things"] = got
	check(got[0] > 0.95 and got[1] > 0.95, "the first two are whole: %s" % [got])
	check(got[2] < 0.75 and got[2] > 0.6, "the third: %s" % [got])
	check(got[3] < got[2] and got[4] < got[3] and got[5] <= got[4] and got[5] >= 0.15, "then less and less, never nothing: %s" % [got])
	var told := sc.feed.filter(func(f): return f.k == "trick" and String(f.why).contains("in a row"))
	check(told.size() == 4 and String(told[0].why) == "3rd flip in a row", "and said: %s" % [told.map(func(f): return f.why)])
	# something else in between
	sc = _score()
	got = []
	for i in 3:
		over.call(sc, 30 + i * 3, [["kickflip", "heelflip", "treflip"][i]])
		got.append(float(sc.items[-1].pts) / float(sc.items[-1].full))
		_grind(sc, 31 + i * 3, 3.0, ["5050", "nose", "crook"][i])
		var g: Dictionary = sc.items.filter(func(x): return x.name.contains("50-50") or x.name.contains("grind") or x.name.contains("Crook"))[-1]
		got.append(float(g.pts) / float(g.full))
	check(got.all(func(x): return x > 0.95), "flip, grind, flip, grind: %s" % [got.map(func(x): return snappedf(x, 0.01))])
	# ... but not a wheel lifted for a moment
	sc = _score()
	got = []
	for i in 3:
		sc.used_part["flip " + String(["kickflip", "heelflip", "treflip"][i])] = 1
		over.call(sc, 40 + i, [["kickflip", "heelflip", "treflip"][i]])
		got.append(float(sc.items[-1].pts) / float(sc.items[-1].full))
		sc.on_event({"e": "manual", "t": 0.0, "pos": Vector3.ZERO, "nose": false, "group": 0})
		sc.man.d = 1.9
		sc.man.t = 0.3
		sc.on_event({"e": "manual_end", "t": 0.3, "pos": Vector3.ZERO, "why": "", "dur": 0.3, "nose": false})
	check(got[2] < 0.8, "taps between flips: %s" % [got.map(func(x): return snappedf(x, 0.01))])
	# grinds and slides, and flips into them, are sorts of their own
	var sorts := {}
	for q: Array in [["Frontside 50-50", [["grind 5050", 1.0]]], ["Boardslide", [["grind board", 1.0]]], ["Kickflip to 50-50", [["flip kickflip", 1.0], ["grind 5050", 1.0]]], ["Axle Stall", [["grind 5050", 1.0]]],
			["Kickflip", [["flip kickflip", 1.0]]], ["360", [["spin 360", 1.0]]], ["Kickflip 180", [["spin 180", 1.0], ["flip kickflip", 1.0]]], ["Indy", [["grab indy", 1.0]]], ["Manual", [["manual", 1.0]]], ["Wallride", [["wallride", 1.0]]]]:
		sorts[LineScore.sort_of(q[1], q[0])] = true
	check(sorts.size() == 10, "sorts: %s" % [sorts.keys()])
	# different grinds on different things are no row
	sc = _score()
	for i in 4:
		sc.patience = 3.0
		_grind(sc, 50 + i, 3.0, ["5050", "nose", "crook", "50"][i])
	check(sc.feed.all(func(f): return f.k != "trick" or not String(f.why).contains("in a row")), "four grinds: %s" % [sc.feed.filter(func(f): return f.k == "trick").map(func(f): return f.why)])
	# a new line forgets all but the last (and practice all of it)
	for prac: bool in [false, true]:
		sc = _score()
		sc.free = prac
		for i in 4:
			over.call(sc, 55 + i, [["kickflip", "heelflip", "treflip", "shove"][i]])
		sc.bank()
		if not prac:
			for f in ["hardflip", "inward"]:
				sc.used_part["flip " + f] = 1
		var it: Dictionary = over.call(sc, 60, ["hardflip"])
		check(float(it.pts) / float(it.full) > 0.80, "the first of a new line: %s" % [it])
		it = over.call(sc, 61, ["inward"])
		check((float(it.pts) / float(it.full) > 0.80) == prac, "practice %s, the second of it: %s" % [prac, it])
	# what is shown while it goes on is what is paid
	sc = _score()
	for i in 2:
		_grind(sc, 70 + i, 3.0, ["5050", "nose"][i])
	check(sc.mult == 2, "two places")
