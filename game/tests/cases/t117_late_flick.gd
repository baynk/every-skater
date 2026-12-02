extends TestCase
## A flick that comes in the last tenth of a second before the wheels are down (prover, Nov 29): nobody can have a flip in the air there (the shortest takes 0.19 s), and
## the simulation takes no notice of it (the last 0.07 s) or lets him fall with the board still turning. The hands' layer (aim_help.gd, `flick`; a player's hands only, its
## own switch, not under the grind help) keeps it with its stick until the wheels are down: the quick flip after the landing. Without such a press no tick is another.
## Written before the code.

const DT := 1.0 / 120.0
const F := Vector3(0, 0, -1)


func _sim() -> SkaterSim:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	k.box("granite", Vector3(-20, 0, -60), Vector3(0, 0.45, 60), true)
	return await make_sim(k)


## An ollie at 5 m/s, and a press of FLIP: `before` ticks before the wheels would be down as they are (from the second one on it is known when).
func _ollie(sim: SkaterSim, press: int, x := 0.0, y := 0.0, helped := true, frames := 60, hold := 6) -> Dictionary:
	sim.reset(Vector3(20, 0, 60), F, 5.0, 3)
	sim.push_rest = 9.0
	var a := AimHelp.new()
	a.setup(sim)
	var r := {"ev": [], "bail": false, "flip": 0, "catch": 0, "land": [], "pop": 0, "ids": [], "pressed": -1, "at": -1}
	var per := int(120.0 / frames)
	var down := false
	for i in 300:
		var inp := SimInput.new()
		inp.pop = i > 12 and i < 48
		var on: bool = press >= 0 and i / per * per >= press and i / per * per < press + hold
		inp.flip = on
		if on:
			inp.x = x
			inp.y = y
		if helped: a.hands(inp)
		sim.push_rest = 9.0
		sim.tick(inp, DT)
		for e in sim.events:
			match e.e:
				"flip":
					r.flip += 1
					r.ids.append(e.get("id", ""))
				"catch": r.catch += 1
				"bail": r.bail = true
				"land": r.land.append(i)
				"pop": r.pop += 1
		sim.events.clear()
	return r


## When he comes down from such an ollie (ticks).
func _down(sim: SkaterSim) -> int:
	var r: Dictionary = _ollie(sim, -1, 0.0, 0.0, false)
	return r.land[0] if not r.land.is_empty() else -1


## Who presses no FLIP has his very hands.
func test_without_flip_nothing_is_changed() -> void:
	var sim := await _sim()
	for i in 60:
		var rng := RandomNumberGenerator.new()
		rng.seed = 17 + i
		sim.reset(Vector3(20, 0, 60), F, 5.0, 3)
		var a := AimHelp.new()
		a.setup(sim)
		var changed := 0
		for t in 500:
			var inp := SimInput.new()
			inp.x = [-1.0, 0.0, 0.0, 1.0][(t / 37 + i) % 4]
			inp.y = [0.0, 0.0, 1.0, -1.0][(t / 53 + i) % 4]
			inp.pop = (t / 41 + i) % 3 == 0
			inp.grab = (t / 67 + i) % 5 == 0
			inp.left = (t / 59) % 7 == 0
			var was := [inp.x, inp.y, inp.bits()]
			a.flick(inp)
			changed += int(was != [inp.x, inp.y, inp.bits()])
			sim.tick(inp, DT)
			sim.events.clear()
		check(changed == 0, "%d: %d ticks" % [i, changed])


## Pressed at any time but in the last 0.12 s before the wheels are down, or on the ground, it is as it was: the same run, and it answers in the very tick.
func test_everywhere_else_as_before() -> void:
	var sim := await _sim()
	var down := _down(sim)
	check(down > 60, "he comes down at %d" % down)
	for press: int in [0, 5, 20, 55, 60, 70, 80, down - 60, down - 40, down - 24, down - 18, down + 6, down + 30]:
		for x: float in [0.0, 1.0, -1.0]:
			var was := _ollie(sim, press, x, 0.0, false)
			var p0 := sim.pos
			var r := _ollie(sim, press, x, 0.0, true)
			check(p0 == sim.pos and was.ids == r.ids and was.land == r.land, "pressed at %d (down at %d), stick %.0f: %s against %s" % [press, down, x, r, was])
	# the ground answers in the same tick as without it (no pop from the kept flick either)
	sim.reset(Vector3(20, 0, 60), F, 5.0, 3)
	var a := AimHelp.new()
	a.setup(sim)
	var at := []
	for helped in 2:
		sim.reset(Vector3(20, 0, 60), F, 5.0, 3)
		a.reset()
		var t := -1
		for i in 60:
			var inp := SimInput.new()
			inp.flip = i >= 20 and i < 26
			if helped == 1: a.hands(inp)
			sim.tick(inp, DT)
			for e in sim.events:
				if e.e == "pop_start" and t < 0: t = i
			sim.events.clear()
		at.append(t)
	check(at[0] == at[1] and at[1] >= 20 and at[1] <= 24, "a flick on the ground pops at %s, with and without" % [at])


## In the last 0.12 s: without the help nothing comes of it or he falls; with it the flip is there after the landing, in its own way, and he catches it.
func test_kept_for_the_landing() -> void:
	var sim := await _sim()
	var down := _down(sim)
	var n := [0, 0, 0, 0]
	for frames: int in [60, 120]:
		# (to 11 ticks, 0.09 s, of when he does come down: a tick or two of it are the picture's, and what is foretold is 0.12 s. From there to 0.19 s before the
		# ground he falls with it, as he always did: nothing fits in there either way)
		for before in range(1, 12):
			for s: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(-1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1), Vector2(-1, -1)]:
				var was := _ollie(sim, down - before, s.x, s.y, false, frames)
				var r := _ollie(sim, down - before, s.x, s.y, true, frames)
				n[0] += 1
				n[1] += int(was.flip >= 1 and was.catch >= 1 and not was.bail)
				n[2] += int(r.flip == 1 and r.catch == 1 and not r.bail and r.pop == 2)
				n[3] += int(r.bail)
				check(not r.bail, "%d ticks before, stick %s, %d a second: fell" % [before, s, frames])
				if r.flip == 1 and not was.bail and was.flip == 0:
					check(r.ids[0] == SkaterSim.flick_for(s.x, s.y), "%d ticks before, stick %s: %s" % [before, s, r.ids[0]])
	info["presses, came to a flip and its catch without, with it (after the landing), fell with it"] = n
	check(n[2] >= 0.9 * n[0], "%s" % [n])


## Three quick flips in a row, each pressed too early by 8 ticks: three flips, three catches, no fall.
func test_three_in_a_row() -> void:
	var sim := await _sim()
	for helped: bool in [false, true]:
		sim.reset(Vector3(20, 0, 70), F, 5.0, 3)
		sim.push_rest = 9.0
		var a := AimHelp.new()
		a.setup(sim)
		var flips := 0
		var catches := 0
		var fell := false
		var down := 0
		var press := -1
		var left := 4
		for i in 900:
			sim.push_rest = 9.0
			var inp := SimInput.new()
			inp.pop = i > 12 and i < 48
			# each time as he comes down: 8 ticks before he would be
			if left > 0 and press < 0 and sim.state == SkaterSim.S.AIR and sim.vel.y < 0.0 and sim.land_known and sim.land_t < 8.5 * DT:
				press = i
				left -= 1
			inp.flip = press >= 0 and i - press < 5
			if press >= 0 and i - press > 20: press = -1
			if helped: a.hands(inp)
			sim.tick(inp, DT)
			for e in sim.events:
				flips += int(e.e == "flip")
				catches += int(e.e == "catch")
				fell = fell or e.e == "bail"
			sim.events.clear()
		info["helped %s: flips, catches, fell" % helped] = [flips, catches, fell]
		if helped:
			check(flips >= 3 and catches >= 3 and not fell, "with it: %d flips, %d catches, fell %s" % [flips, catches, fell])


## A grab on, a flip on, L and an edge he comes down on: it is the simulation's as before. And kept with the snapshot.
func test_left_alone_and_kept() -> void:
	var sim := await _sim()
	var down := _down(sim)
	var a := AimHelp.new()
	a.setup(sim)
	for what: String in ["grab", "flip", "lock on an edge", "a bank"]:
		sim.reset(Vector3(20, 0, 60), F, 5.0, 3)
		a.reset()
		for i in down - 8:
			var inp := SimInput.new()
			inp.pop = i > 12 and i < 48
			a.hands(inp)
			sim.tick(inp, DT)
			sim.events.clear()
		match what:
			"grab": sim.grab_id = "indy"
			"flip": sim.flip_id = "kickflip"
			"lock on an edge": sim.aim_poly = 0
			"a bank": sim.land_n = Vector3(0, 0.6, 0.8)
		var inp := SimInput.new()
		inp.flip = true
		inp.lock = what == "lock on an edge"
		a.flick(inp)
		check(inp.flip and not a.f_kept, "%s: kept %s" % [what, a.f_kept])
	# (kept with the rest of the state)
	sim.reset(Vector3(20, 0, 60), F, 5.0, 3)
	a.reset()
	for i in down - 8:
		var inp := SimInput.new()
		inp.pop = i > 12 and i < 48
		a.hands(inp)
		sim.tick(inp, DT)
		sim.events.clear()
	var inp2 := SimInput.new()
	inp2.flip = true
	inp2.x = 1.0
	a.hands(inp2)
	check(a.f_kept and not inp2.flip, "it is kept")
	var kept := [sim.save(), a.save()]
	var runs := []
	for again in 2:
		sim.restore(kept[0])
		a.restore(kept[1])
		for i in 120:
			var inp := SimInput.new()
			a.hands(inp)
			sim.tick(inp, DT)
			sim.events.clear()
		runs.append([sim.pos, sim.vel, sim.flip_id])
	check(runs[0] == runs[1], "the same from there: %s" % [runs])


## A tape of it is the run it was, with the switch on or off; a bot and a tape never have it.
func test_a_tape_of_it() -> void:
	var st: Stage = (load("res://tests/stage_lot.gd") as GDScript).new()
	holder.add_child(st)
	await st.build()
	var s := Session.new()
	holder.add_child(s)
	s.setup(st, Hero.build())
	check(s.late_flick == true, "it is on")
	Controls.install()
	var key := func(code: int, down: bool) -> void:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	var ends := []
	var kept := PackedByteArray()
	# (when he comes down from it, and FLIP 8 ticks before that)
	var down := -1
	s.begin({"pos": [0.6, 0.0, 30.0], "dir": [0, 0, -1], "speed": 5.0}, 60.0)
	s.listening = true
	for i in 300:
		if i == 20: key.call(KEY_SPACE, true)
		if i == 55: key.call(KEY_SPACE, false)
		var was := s.sim.state
		s.step(DT, false)
		if was == SkaterSim.S.AIR and s.sim.state == SkaterSim.S.RIDE and down < 0: down = i
	check(down > 60, "he comes down at %d" % down)
	var plan := [[20, KEY_SPACE, true], [55, KEY_SPACE, false], [down - 8, KEY_J, true], [down - 3, KEY_J, false]]
	for what: String in ["keys, on", "tape, on", "tape, off", "keys, off"]:
		s.begin({"pos": [0.6, 0.0, 30.0], "dir": [0, 0, -1], "speed": 5.0}, 60.0)
		s.listening = true
		s.late_flick = what.ends_with("on")
		var p := 0
		if what.begins_with("tape"): s.play(kept, [])
		for i in 300:
			while not what.begins_with("tape") and p < plan.size() and plan[p][0] == i:
				key.call(plan[p][1], plan[p][2])
				p += 1
			s.step(DT, false)
		for e in [KEY_SPACE, KEY_J]: key.call(e, false)
		if what == "keys, on": kept = s.tape.duplicate()
		ends.append([s.sim.pos, s.sim.vel, s.sim.fwd, s.sim.state, s.aim.f_gave])
	check(ends[0].slice(0, 4) == ends[1].slice(0, 4) and ends[0].slice(0, 4) == ends[2].slice(0, 4), "a tape is the run it was: %s" % [ends])
	info["flicks given with keys on, tape on, tape off, keys off"] = ends.map(func(e): return e[4])
	check(ends[0][4] == 1 and ends[1][4] == 0 and ends[2][4] == 0 and ends[3][4] == 0 and ends[0] != ends[3], "the flick is kept with it on, by keys and nowhere else: %s" % [ends])
	holder.remove_child(s)
	s.free()


## He comes down a little before where the ground ends (a step down of 0.15 to 0.9 m) or before a kerb he hops up (0.08 to 0.14 m; minus here), FLIP pressed too early: the kept flick is no fall that
## was not there without it (given at a kerb, it went off in the hop up it: "Board still turning", spawn 0, heading 1). Where the ground goes on far enough for its pop, it is given as ever.
func test_never_a_fall_more() -> void:
	var n := {"presses": 0, "kept": 0, "given": 0, "fell with it alone": 0, "fell without it alone": 0, "fell both": 0, "flip and catch": 0}
	var ex := []
	for h: float in [0.15, 0.3, 0.45, 0.9, -0.08, -0.11, -0.14]:
		for c in holder.get_children(): c.free()
		var k := TestKit.new(holder)
		k.plane("concrete", -60, -60, 60, 60)
		if h > 0.0: k.box("concrete", Vector3(-20, 0, 0), Vector3(20, h, 60), false)
		else: k.box("concrete", Vector3(-20, 0, -60), Vector3(20, -h, 0), false)
		var y0 := maxf(h, 0.0)
		var sim := await make_sim(k)
		var a := AimHelp.new()
		a.setup(sim)
		for v: float in [3.0, 5.0, 7.0]:
			# where he comes down from an ollie begun at z0 (flat): so far before
			var d0 := 0.0
			for q in 2:
				sim.reset(Vector3(0, y0, 40), F, v, 3)
				for i in 200:
					var inp := SimInput.new()
					inp.pop = i > 12 and i < 48
					sim.push_rest = 9.0
					sim.tick(inp, DT)
					if sim.state == SkaterSim.S.RIDE and i > 60 and d0 == 0.0: d0 = 40.0 - sim.pos.z
					sim.events.clear()
			for end: float in [0.05, 0.1, 0.15, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 1.0, 1.2, 1.6]:
				for before: int in [2, 5, 8, 11]:
					var got := []
					for helped: bool in [false, true]:
						sim.reset(Vector3(0, y0, d0 + end), F, v, 3)
						sim.events.clear()
						a.reset()
						var press := -1
						var r := {"bail": "", "flip": 0, "catch": 0, "kept": false, "gave": 0}
						for i in 330:
							var inp := SimInput.new()
							inp.pop = i > 12 and i < 48
							if press < 0 and sim.state == SkaterSim.S.AIR and sim.vel.y < 0.0 and sim.land_known and sim.land_t <= before * DT + 0.001: press = i
							inp.flip = press >= 0 and i - press < (20 if before == 5 or before == 11 else 6)      # (a key that is held longer than it is kept is no second press)
							var gave: int = a.f_gave
							if helped: a.flick(inp)
							r.kept = r.kept or a.f_kept
							r.gave += a.f_gave - gave
							sim.push_rest = 9.0
							sim.tick(inp, DT)
							for e in sim.events:
								r.flip += int(e.e == "flip")
								r["catch"] += int(e.e == "catch")
								if e.e == "bail" and r.bail == "": r.bail = e.why
							sim.events.clear()
						got.append(r)
					n.presses += 1
					n.kept += int(got[1].kept)
					n.given += int(got[1].gave > 0)
					n["flip and catch"] += int(got[1].flip > 0 and got[1]["catch"] > 0 and got[1].bail == "")
					var w: bool = got[1].bail != ""
					var o: bool = got[0].bail != ""
					n["fell both"] += int(w and o)
					n["fell without it alone"] += int(o and not w)
					if w and not o:
						n["fell with it alone"] += 1
						if ex.size() < 5: ex.append("%.2f m down, %.0f m/s, %.2f m before the end, %d ticks before: %s" % [h, v, end, before, got[1].bail])
					if end >= 1.6 and v <= 5.0 and got[1].kept: check(got[1].gave > 0, "%.2f m down, %.0f m/s, the ground goes on for %.2f m: not given" % [h, v, end])
	info["n"] = n
	check(n["fell with it alone"] == 0, "%d of %d: %s" % [n["fell with it alone"], n.kept, ex])
	check(n.kept >= 300, "%d kept presses" % n.kept)


## What is played ahead leaves no mark: the hands that came of it, given to a simulation that was never asked, are the very same run. And what it costs.
func test_played_ahead_leaves_no_mark() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("concrete", Vector3(-20, 0, -60), Vector3(20, 0.14, 0), false)
	k.box("granite", Vector3(6, 0, 4), Vector3(8, 0.4, 20), true)
	var sim := await make_sim(k)
	var plain := await make_sim(k)
	var a := AimHelp.new()
	a.setup(sim)
	var n := [0, 0]
	var worst := 0
	var all := []
	for q in 60:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5 + q
		var at := Vector3(rng.randf_range(-3, 7), 0, rng.randf_range(2, 12))
		var v := rng.randf_range(3.0, 8.0)
		for s: SkaterSim in [sim, plain]:
			s.reset(at, F, v, 3 + q)
			s.events.clear()
		a.reset()
		var press := -1
		var before := rng.randi_range(1, 13) * DT
		var same := true
		for i in 400:
			var inp := SimInput.new()
			inp.pop = i > 12 and i < 12 + 20 + q % 30
			inp.lock = q % 3 == 0 and i > 60
			inp.x = [0.0, 0.3, -0.4][(i / 60 + q) % 3]
			if press < 0 and sim.state == SkaterSim.S.AIR and sim.vel.y < 0.0 and sim.land_known and sim.land_t <= before: press = i
			inp.flip = press >= 0 and i - press < 6
			var t := Time.get_ticks_usec()
			a.flick(inp)
			t = Time.get_ticks_usec() - t
			if a.f_kept or t > 300: all.append(t)
			n[0] += int(a.f_kept)
			sim.tick(inp, DT)
			plain.tick(inp, DT)
			same = same and sim.pos == plain.pos and sim.vel == plain.vel and sim.up == plain.up and sim.state == plain.state and sim.events.size() == plain.events.size() and sim.save().hash() == plain.save().hash()
			sim.events.clear()
			plain.events.clear()
			if not same: break
		n[1] += int(not same)
		check(same, "try %d: another run" % q)
	all.sort()
	info["ticks with a flick kept, tries that are another run; what such a tick costs, middle and most (ms)"] = [n, all[all.size() / 2] / 1000.0, all[-1] / 1000.0]
