extends TestCase
## What the critic of round 2 found wrong with what pays (rounds/02/critic/verdict.md, sections 2, 5, 7 and 9: "flips rule"; "a knock pays"; "Ollie 0 and Kickflip 3
## are insults"; "obstacle = any bank touched at the landing"). Written before the code.
## Who is paid for what (rounds/02/play/cheap_ways.md has the table and the command): players of little skill who go nowhere, or time nothing (flicking on the spot, POP and LOCK held,
## seeker, poor timing) make under 40 % of the skater who varies, 2 to 20 % most of them and 40 % whoever jumps anywhere and flicks. The linker makes 59 %: it looks ahead, steers to the
## next place, times every pop and holds every grind as a machine does, with one flick and one grind: no player of little skill, and no cheap way.

const DT := 1.0 / 120.0


func _score() -> LineScore:
	var sc := LineScore.new()
	sc.start(120.0)
	return sc


func _air(sc: LineScore, flips: Array, a := {}, l := {}, grabs: Array = []) -> void:
	var e := {"e": "air", "t": 0.0, "pos": Vector3.ZERO, "kind": "pop", "vert": false, "group": 0, "late": false}
	e.merge(a, true)
	sc.on_event(e)
	for k: String in ["slope", "climb", "stance", "up"]:
		if a.has(k) and not sc.air.is_empty():
			sc.air[k] = a[k]
	for f in flips:
		sc.on_event({"e": "catch", "t": 0.4, "pos": Vector3.ZERO, "id": f, "n": 1, "clean": false, "to_land": 0.1})
	for g in grabs:
		sc.on_event({"e": "grab", "t": 0.2, "pos": Vector3.ZERO, "id": g})
		sc.on_event({"e": "grab_end", "t": 0.6, "pos": Vector3.ZERO, "id": g, "dur": 0.4})
	var d := {"e": "land", "t": 0.6, "pos": Vector3.ZERO, "quality": 2, "spin": 0.0, "air": 0.6, "height": 0.4, "dist": 3.0, "kind": e.kind, "vert": e.vert, "fakie": false, "drop": 0.0, "group": 0, "up": Vector3.UP, "over": []}
	d.merge(l, true)
	sc.on_event(d)


func _lock(sc: LineScore, g: int, type: String) -> void:
	sc.on_event({"e": "lock", "t": 0.5, "pos": Vector3.ZERO, "type": type, "fs": true, "group": g, "kind": "ledge", "speed": 5.0, "spin": 0.0, "poly": g, "ground": false, "over": [], "height": 0.4, "dist": 2.0, "drop": -0.4, "up": Vector3.UP, "vert": false})


func _end(sc: LineScore, g: int, type: String, length: float, dur: float) -> void:
	sc.on_event({"e": "grind_end", "t": 1.2, "pos": Vector3.ZERO, "why": "pop", "type": type, "dur": dur, "len": length, "poly": g, "surf": "granite", "fs": true, "kind": "ledge", "group": g})


func _grind(sc: LineScore, g: int, length: float, dur: float, type := "5050") -> Dictionary:
	sc.on_event({"e": "air", "t": 0.0, "pos": Vector3.ZERO, "kind": "pop", "vert": false, "group": 0, "late": false})
	_lock(sc, g, type)
	_end(sc, g, type, length, dur)
	return sc.items[-1]


## Five seconds on an edge are worth the dearest flip there is (a switch laser flip over a thing), and three of them more than a 360 flip; a second on an edge, as ever, more than a kickflip.
func test_a_long_grind_is_worth_the_dearest_flip() -> void:
	var dear := _score()
	_air(dear, ["laser"], {"stance": "Switch"}, {"over": [9], "dist": 4.0})
	var laser := int(dear.items[-1].full)
	var got := {}
	for v: float in [3.0, 5.0, 7.0]:
		for secs: float in [1.0, 3.0, 5.0]:
			var it := _grind(_score(), 3, v * secs, secs)
			got["%.0f s at %.0f m/s" % [secs, v]] = int(it.full)
	info["50-50s"] = got
	info["switch laser flip over a thing"] = laser
	for v: float in [3.0, 5.0, 7.0]:
		check(got["5 s at %.0f m/s" % v] >= laser, "5 s at %.0f m/s: %d against %d" % [v, got["5 s at %.0f m/s" % v], laser])
		check(got["1 s at %.0f m/s" % v] >= 140, "1 s at %.0f m/s: %d" % [v, got["1 s at %.0f m/s" % v]])
	check(got["3 s at 5 m/s"] >= 350, "3 s at 5 m/s: %d" % got["3 s at 5 m/s"])


## An air is paid by its height: a metre over the coping is a kickflip's worth, and being done before does not take most of that.
func test_an_air_is_paid_by_its_height() -> void:
	var kf := _score()
	_air(kf, ["kickflip"])
	var flip := int(kf.items[-1].full)
	var by := {}
	for h: float in [0.3, 0.6, 1.0, 1.5, 2.0, 2.8]:
		var sc := _score()
		_air(sc, [], {"vert": true, "group": 5, "slope": 0.1}, {"group": 5, "height": h, "vert": true, "up": Vector3(0, 0.1, 0.99)})
		by[h] = int(sc.items[-1].pts) if not sc.items.is_empty() else 0
	info["over the coping"] = by
	check(by[1.0] >= flip, "a metre: %d, a kickflip %d" % [by[1.0], flip])
	check(by[2.0] >= by[1.0] * 1.6 and by[2.8] >= 330, "higher is more: %s" % [by])
	check(by[0.3] < flip * 0.5, "a hop at the lip: %s" % [by])
	# the third of its kind, at the same wall
	var sc := _score()
	var got: Array = []
	for i in 3:
		sc.patience = 3.0
		_air(sc, [], {"vert": true, "group": 5, "slope": 0.1}, {"group": 5, "height": 2.8, "vert": true, "up": Vector3(0, 0.1, 0.99)})
		got.append(int(sc.items[-1].pts))
	info["2.8 m, three times at one wall"] = got
	check(got[2] >= 110, "the third: %s (it was 68)" % [got])
	# off the flat there is nothing for it
	var fl := _score()
	_air(fl, [], {}, {"height": 1.0})
	check(fl.items.is_empty() or int(fl.items[-1].pts) <= 12, "an ollie: %s" % [fl.items])


## A bank is in the line if something is done on it or across it: coming down on it is not.
func test_a_bank_come_down_on_does_not_count() -> void:
	var bank := Vector3(0, 0.88, 0.47)
	var sc := _score()
	_air(sc, ["kickflip"], {}, {"group": 40, "drop": -0.1, "up": bank, "dist": 4.0})
	check(sc.spots.is_empty(), "a flip from the flat down on to a bank: %s" % [sc.spots])
	_air(sc, ["heelflip"], {"group": 12, "slope": 1.0}, {"group": 41, "drop": -0.2, "up": bank})
	check(sc.spots.is_empty(), "off something level, popped up on to a bank's face: %s" % [sc.spots])
	# out of it, up it and down it again, over it, on top of it: yes
	_air(sc, ["shove"], {"group": 42, "slope": 0.88}, {"group": 0, "dist": 3.0})
	check(sc.spots.has(42), "popped out of a bank: %s" % [sc.spots])
	_air(sc, ["treflip"], {"group": 43, "slope": 0.88}, {"group": 43, "up": bank})
	check(sc.spots.has(43), "on a bank: %s" % [sc.spots])
	_air(sc, ["hardflip"], {}, {"group": 0, "over": [44], "dist": 4.0})
	check(sc.spots.has(44), "over a bank: %s" % [sc.spots])
	_air(sc, ["inward"], {}, {"group": 45, "drop": -0.35})
	check(sc.spots.has(45), "up on to a thing: %s" % [sc.spots])


## What pays nothing is not told, and is not in the line.
func test_nothing_is_not_told() -> void:
	var sc := _score()
	for i in 30:
		sc.patience = 3.0
		_air(sc, [] if i % 2 else ["kickflip"])
	info["told"] = sc.feed.filter(func(f): return f.k == "trick").map(func(f): return f.pts)
	check(sc.feed.all(func(f): return f.k != "trick" or int(f.pts) >= 10), "told: %s" % [info["told"]])
	check(sc.items.all(func(it): return int(it.pts) >= 10), "in the line: %s" % [sc.items.map(func(it): return it.pts)])
	check(sc.tricks_landed == 30, "landed: %d" % sc.tricks_landed)


## A knock pays nothing and takes nothing (t170 has the rule): it is no way to end a line either. Two in a row are: what is paid then is what riding out of it pays.
func test_a_knock_pays_no_more_than_riding_out() -> void:
	for why: String in ["Knocked the wall", "Clipped the ledge", "Came down crooked"]:
		var sc := _score()
		for g in 3:
			_grind(sc, 1 + g, 5.0, 1.0, ["5050", "nose", "crook"][g])
		var v := sc.value()
		for k in 2:
			sc.on_event({"e": "stumble", "t": 1.0 + k, "pos": Vector3.ZERO, "why": why, "n": Vector3.RIGHT, "dv": 2.0})
			check(sc.total == (0 if k == 0 else v) and sc.open == (k == 0), "%s, touch %d: %d of %d, open %s" % [why, k + 1, sc.total, v, sc.open])
	# ridden out of, it is whole
	var sc := _score()
	_grind(sc, 1, 5.0, 1.0)
	var v := sc.value()
	sc.bank()
	check(sc.total == v, "ridden out of: %d of %d" % [sc.total, v])


## Up from an edge and down on it again, as something else, is one go at it.
func test_the_next_stretch_of_a_rail_is_paid() -> void:
	var sc := _score()
	var got: Array = []
	sc.on_event({"e": "air", "t": 0.0, "pos": Vector3.ZERO, "kind": "pop", "vert": false, "group": 0, "late": false})
	for i in 3:
		var type: String = ["5050", "nose", "crook"][i]
		_lock(sc, 7, type)
		_end(sc, 7, type, 6.0, 1.2)
		got.append([int(sc.items[-1].pts), int(sc.items[-1].full)])
		sc.on_event({"e": "air", "t": 1.2, "pos": Vector3.ZERO, "kind": "pop", "vert": false, "group": 7, "late": false})
	info["three stretches, three grinds"] = got
	check(got.all(func(x): return x[0] > 0.9 * x[1]), "three stretches of one rail: %s" % [got])
	check(sc.spots.size() == 1, "one place: %s" % [sc.spots])
