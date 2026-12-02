extends TestCase
## Round 4 (main, after the fresh critic and the fresh player: "A light touch takes half of the line"; "Touching something has four different prices and I could not learn which comes when"):
## a touch that leaves him on the board keeps the line. It costs speed, and always the same part of the time that the line has left; it never halves what was earned; a second touch inside two
## seconds ends it, and it is paid. A brush (a hand to the wall) costs no points and says nothing. A fall takes the line, as ever.
## Written before the code.

const DT := 1.0 / 120.0


func _score() -> LineScore:
	var sc := LineScore.new()
	sc.start(120.0)
	return sc


func _grind(sc: LineScore, g: int, length := 5.0, dur := 1.0, type := "5050") -> void:
	sc.on_event({"e": "air", "t": 0.0, "pos": Vector3.ZERO, "kind": "pop", "vert": false, "group": 0, "late": false})
	sc.on_event({"e": "lock", "t": 0.5, "pos": Vector3.ZERO, "type": type, "fs": true, "group": g, "kind": "ledge", "speed": 5.0, "spin": 0.0, "poly": g, "ground": false, "over": [], "height": 0.4, "dist": 3.0, "air": 0.5})
	sc.on_event({"e": "grind_end", "t": 1.2, "pos": Vector3.ZERO, "why": "pop", "type": type, "dur": dur, "len": length, "poly": g, "surf": "granite", "fs": true, "kind": "ledge", "group": g})


func _line() -> LineScore:
	var sc := _score()
	for g in 3:
		_grind(sc, 1 + g, 5.0, 1.0, ["5050", "nose", "crook"][g])
	sc.feed.clear()
	return sc


func _touch(sc: LineScore, why := "Knocked the ledge") -> void:
	sc.on_event({"e": "stumble", "t": sc.now, "pos": Vector3(1, 2, 3), "why": why, "n": Vector3.RIGHT, "dv": 2.0})


func _of(sc: LineScore, k: String) -> Array:
	return sc.feed.filter(func(f): return f.k == k)


## The line goes on, worth what it was worth; half of the time that it had left is gone, however much that was.
func test_a_touch_keeps_the_line() -> void:
	for left: float in [3.0, 2.2, 1.0, 0.4, 0.1]:
		for why: String in ["Knocked the wall", "Clipped the ledge", "Came down crooked", "Rattled on the stairs"]:
			var sc := _line()
			var v := sc.value()
			sc.patience = left
			_touch(sc, why)
			check(sc.open and sc.value() == v and sc.total == 0 and sc.lost == 0, "%s, %.1f s left: open %s, %d of %d, %d paid, %d lost" % [why, left, sc.open, sc.value(), v, sc.total, sc.lost])
			near(sc.patience, left * (1.0 - LineScore.TOUCH_TAKES), 1e-6, "%s, %.1f s left: what is left" % [why, left])
			check(_of(sc, "bank").is_empty(), "nothing is banked")
			var t := _of(sc, "touch")
			check(t.size() == 1 and int(t[0].n) == 1 and is_equal_approx(float(t[0].share), LineScore.TOUCH_TAKES) and t[0].why == why, "told: %s" % [t])
			if t.size() == 1:
				check(is_equal_approx(float(t[0].had), left) and is_equal_approx(float(t[0].left), sc.patience), "told what it had and has: %s" % [t])
				check(t[0].what == {"Knocked the wall": "wall", "Clipped the ledge": "ledge", "Came down crooked": "", "Rattled on the stairs": "stairs"}[why], "the thing: '%s'" % t[0].what)
	near(LineScore.TOUCH_TAKES, 0.5, 0.001, "what a touch takes of the time")


## A second one inside two seconds ends it, and all of it is paid.
func test_a_second_touch_ends_it_whole() -> void:
	for gap: float in [0.3, 1.0, 1.9, 2.1, 3.0]:
		var sc := _line()
		var v := sc.value()
		_touch(sc)
		var t := 0.0
		while t < gap:
			sc.patience = 3.0
			sc.tick(DT)
			t += DT
		sc.patience = 2.0
		sc.feed.clear()
		_touch(sc, "Knocked the wall")
		if gap < 2.0:
			check(not sc.open and sc.total == v and sc.lost == 0, "%.1f s after: open %s, %d of %d" % [gap, sc.open, sc.total, v])
			var b := _of(sc, "bank")
			var k := _of(sc, "touch")
			check(k.size() == 1 and int(k[0].n) == 2 and b.size() == 1 and is_equal_approx(float(b[0].share), 1.0) and int(b[0].value) == v and b[0].cause == "Knocked the wall", "told: %s" % [sc.feed])
			check(sc.feed.find(k[0]) < sc.feed.find(b[0]), "the touch is told first")
		else:
			check(sc.open and sc.value() == v and is_equal_approx(sc.patience, 1.0), "%.1f s after: open %s, %d of %d, %.2f s left" % [gap, sc.open, sc.value(), v, sc.patience])


## The touch before a line is not this line's: what is begun after one begins anew.
func test_a_new_line_begins_anew() -> void:
	var sc := _score()
	_touch(sc)
	check(_of(sc, "touch").is_empty() and not sc.open and sc.total == 0, "no line is open: nothing: %s" % [sc.feed])
	_grind(sc, 1)
	var v := sc.value()
	_touch(sc)
	check(sc.open and sc.value() == v, "the first touch of a line keeps it")
	# (banked, and the next line within the two seconds)
	sc.bank()
	_grind(sc, 2)
	_touch(sc)
	check(sc.open, "the first touch of the next line keeps that")


## A brush is nothing: no points, no word, no time.
func test_a_brush_is_nothing() -> void:
	var paid := {}
	for brush: bool in [false, true]:
		var sc := _line()
		sc.patience = 2.0
		if brush:
			for i in 3:
				sc.on_event({"e": "brush", "t": 0.5 + 0.5 * i, "pos": Vector3.ZERO, "dv": 2.2, "what": "the ledge", "right": true, "low": true})
		_grind(sc, 7, 4.0, 0.8, "feeble")
		paid[brush] = [sc.value(), sc.patience, sc.feed.map(func(f): return str(f))]
	check(paid[true] == paid[false], "with and without: %s" % [paid])


## A fall takes it all, after a touch too.
func test_a_fall_takes_it() -> void:
	var sc := _line()
	_touch(sc)
	var v := sc.value()
	sc.on_event({"e": "bail", "t": 1.0, "pos": Vector3.ZERO, "why": "Hit the wall"})
	check(sc.total == 0 and not sc.open and sc.lost == v, "%d paid, %d lost of %d" % [sc.total, sc.lost, v])


## What he was in the middle of is off (as before): a flip that comes down against a wall is none. What was paid before stays.
func test_what_he_was_in_the_middle_of_is_off() -> void:
	var sc := _line()
	var v := sc.value()
	sc.on_event({"e": "manual", "t": 1.0, "pos": Vector3.ZERO, "nose": false, "group": 0})
	sc.man.d = 0.4
	sc.man.t = 0.1
	_touch(sc)
	check(sc.man.is_empty() and sc.air.is_empty() and sc.value() == v, "%s, %d of %d" % [sc.man, sc.value(), v])


## Rolled into a wall for real, on a slant, with a line open: he stays on the board, the line goes on, and it is banked whole when nothing more comes.
func test_into_a_wall_for_real() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("concrete", Vector3(4, 0, -60), Vector3(6, 4, 60), false)
	var sim := await make_sim(k)
	var n := [0, 0, 0, 0]
	for a: float in [20, 30, 40, 50, 60]:
		for v: float in [3.5, 5.0, 6.5]:
			var sc := LineScore.new()
			sc.setup(sim, {})
			sc.start(120.0)
			for g in 3:
				_grind(sc, 1 + g, 5.0, 1.0, ["5050", "nose", "crook"][g])
			var worth := sc.value()
			var d := Vector3(sin(deg_to_rad(a)), 0, -cos(deg_to_rad(a)))
			sim.reset(Vector3(4, 0, 0) - d * v * 0.5, d, v, 3)
			sim.events.clear()
			var touches := 0
			var fell := false
			var v_in := 0.0
			var slower := false
			for i in 600:
				sim.push_rest = 9.0
				var before := sim.vel.length()
				sim.tick(SimInput.new(), DT)
				for e in sim.events:
					sc.on_event(e)
					if e.e == "stumble":
						touches += 1
						v_in = before
					fell = fell or e.e == "bail"
				sim.events.clear()
				sc.tick(DT)
				if touches > 0 and v_in > 0.0 and sim.stumble_t <= 0.1 and sim.vel.length() < v_in * 0.8: slower = true
			n[0] += 1
			n[1] += int(touches > 0)
			n[2] += int(fell)
			if touches > 0 and not fell:
				n[3] += 1
				check(sc.total == worth, "%.0f degrees at %.1f m/s, %d touches: %d of %d paid" % [a, v, touches, sc.total, worth])
				check(slower, "%.0f degrees at %.1f m/s: it costs speed" % [a, v])
	info["rolled at it, touched it, fell, kept it"] = n
	check(n[3] >= 3, "%s" % [n])
