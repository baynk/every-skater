extends TestCase
## What lies between a person's hands and the simulation (aim_help.gd): what a key is worth, and the grind help. Ryan, Nov 29: "I'm not able to go where I want" and
## "if I roll up to a ledge, like, how do I grind?". The simulation is frozen: it gets other hands, and the tape keeps the hands it got.
## Never anybody's but a player's: a tape, a bot and a replay have theirs already.

const F := Vector3(0, 0, -1)
const TRY := preload("res://tests/aim_try.gd")
const DT := 1.0 / 120.0


# ---- keys -------------------------------------------------------------------------------------

func test_a_key_grows() -> void:
	for sp: float in [0.0, 2.0, 5.0, 8.4]:
		for s: float in [1.0, -1.0]:
			var was := 0.0
			for k in 240:
				var x := AimHelp.steer(s, k * DT, sp)
				check(signf(x) == s and absf(x) <= 1.0 and absf(x) >= AimHelp.KEY_LEAST - 1e-6, "%.1f after %.2f s" % [x, k * DT])
				check(absf(x) >= was - 1e-6, "never less for being held: %.2f" % x)
				# (gently: no more than a twelfth of a stick from one picture to the next at sixty a second)
				check(k == 0 or absf(x) - was <= 0.045, "in no steps: %.3f after %.3f" % [x, was])
				was = absf(x)
			var rate := minf(165.0, rad_to_deg(SkaterSim.GRIP / maxf(sp, 0.1)))
			# (it was the whole stick at every speed. Ryan on m48, NOTES.md, Nov 29 00:38: "the desired direction that I want to go ... I'm not able to do it". The screen pilot (rounds/02/handoff/cam.md, "Before and after", n172 and n172 law): with the whole stick he steers the wrong way in 18.9 % and the picture turns against the press in 21.9, with the keys' law, "140 after 0.6 s", 13.5 and 14.3; against it: there in 1.5 of the true time 83 and 81 %, the picture against the press 1.5 and 2.0 s a minute. The number stands here, so that it is not changed in the code alone: 130 became 140 so in b32864f0)
			# (140 became 88, and at least 0.75 of the stick 0.5, on Dec 1: Ryan, final10, "when I'm turning and stuff, the camera is just like whipping around at an incredible breakneck speed". The picture follows with at most 89 degrees a second; with 110 and 140 he turned away from it: pilot with n353m 29 of 100 there, the picture over 60 degrees off in 29 % of the steering, with 85 and 100 49 and 8.5)
			check(is_equal_approx(was, minf(88.0 / rate, 1.0)) and was > 0.5, "and at last as much as turns him 88 degrees a second, or the whole stick: %.3f" % was)
			check(absf(AimHelp.steer(s, 0.55, sp)) <= minf(75.0 / rate, 1.0) + 1e-6, "at first no more than turns him 75: %.3f" % AimHelp.steer(s, 0.55, sp))
			# a tap turns him, and less than a stick does
			check(absf(AimHelp.steer(s, 0.0, sp)) < 0.75, "a press: %.2f" % AimHelp.steer(s, 0.0, sp))


func _flat() -> SkaterSim:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	return await make_sim(k)


## Keys of one who rolls: at once less at first, off at once when let go, from the beginning when the other one is pressed.
func test_keys_and_sticks() -> void:
	var sim := await _flat()
	var a := AimHelp.new()
	a.setup(sim)
	sim.reset(Vector3(0, 0, 40), F, 5.0)
	var inp := SimInput.new()
	var held := func(keyed: bool, x: float, n: int) -> Array:
		var out := []
		for i in n:
			inp.x = x
			a.keys(inp, keyed)
			out.append(inp.x)
		return out
	var r: Array = held.call(true, 1.0, 60)
	check(r[0] == AimHelp.steer(1.0, 0.0, 5.0) and r[59] > r[0], "grows: %s" % [r[0]])
	r = held.call(true, 0.0, 1)
	check(r[0] == 0.0, "let go is let go in that tick: %.2f" % r[0])
	r = held.call(true, -1.0, 1)
	check(r[0] == -AimHelp.steer(1.0, 0.0, 5.0), "the other one begins anew: %.2f" % r[0])
	held.call(true, 1.0, 60)
	r = held.call(true, -1.0, 1)
	check(r[0] == -AimHelp.steer(1.0, 0.0, 5.0), "... from a whole one too: %.2f" % r[0])
	held.call(true, 0.0, 1)
	# (a stick was what it is; since Dec 1 all of it turns him as a key that is held does, the coordinator for Ryan's "whipping around": 75 degrees a second, 88 when it has been held; as finely as it is pushed)
	r = held.call(false, 1.0, 30)
	var whole := 75.0 / rad_to_deg(SkaterSim.GRIP / 5.0)
	check(r.all(func(x): return is_equal_approx(x, whole)), "a stick is worth as much as a held key: %.3f (%.3f)" % [r[0], whole])
	r = held.call(false, 1.0, 120)
	check(is_equal_approx(r[119], 88.0 / rad_to_deg(SkaterSim.GRIP / 5.0)), "... as one that has been held: %.3f" % r[119])
	r = held.call(false, 0.3, 3)
	check(r.all(func(x): return is_equal_approx(x, 0.3 * whole)), "... a little of it too: %.3f" % r[0])
	sim.vel = sim.vel.normalized() * 8.4
	r = held.call(false, 1.0, 30)
	check(r.all(func(x): return x == 1.0), "... at 8.4 m/s the whole of it: %.3f" % r[0])


## In the air, on two wheels, standing, up a wall: the key is the whole stick.
func test_only_on_the_ground() -> void:
	var sim := await _flat()
	var a := AimHelp.new()
	a.setup(sim)
	for what: String in ["air", "manual", "grind", "wall", "stands", "slide", "steep", "crouched", "bail", "ride"]:
		sim.reset(Vector3(0, 0, 40), F, 5.0)
		match what:
			"air": sim.state = SkaterSim.S.AIR
			"grind": sim.state = SkaterSim.S.GRIND
			"wall": sim.state = SkaterSim.S.WALL
			"bail": sim.state = SkaterSim.S.BAIL
			"manual": sim.manual = 1
			"stands": sim.stands = true
			"slide": sim.slide_dir = 1
			"steep": sim.up = Vector3(0, 0.6, 0.8)
			"crouched": sim.loading = true
		var inp := SimInput.new()
		inp.x = 1.0
		a.reset()
		a.keys(inp, true)
		check((inp.x < 1.0) == (what == "ride"), "%s: %.2f" % [what, inp.x])


# ---- the grind help -----------------------------------------------------------------------------

func _level() -> Array:
	var lv := Level.new()
	lv.auto_load = false
	lv.visuals = false
	holder.add_child(lv)
	lv.load_level()
	await tree.physics_frame
	await tree.physics_frame
	var sim := SkaterSim.new()
	var wq := WorldQuery.new(holder.get_world_3d())
	sim.setup(wq, lv.edges)
	sim.water = lv.meta.get("water", [])
	return [sim, lv, wq]


## A person who jumps with L held near an edge grinds it: 0 to 1.1 m beside where he would come down on it, 0 to 35 degrees to it, 3.5 to 9 m/s, L pressed from 0.6 s
## before to 0.1 s after, the jump 0.15 s early to 0.15 s late, every ledge and rail of the level that has room. The 600 hands of the first table (aim_try.gd, seed 1,
## drawn before there was a help: without it 24 of 100) and the 300 that this test had before (--base 700000), of which 84 % are: all 900 together; an edge no further than 0.3 m from it, the same way, is told beside it (it counted as it until it was seen that none of the 900 ends there).
func test_with_l_held_he_takes_the_edge() -> void:
	var w := await _level()
	var places := TRY.edges_with_room(w[1].edges, w[2])
	var n := {"tries": 0, "on it": 0, "right beside it": 0, "another": 0, "fell": 0, "on it without (of the first 600)": 0, "fell without": 0}
	for i in 900:
		var rng := RandomNumberGenerator.new()
		rng.seed = 100003 + i if i < 600 else 700000 + i - 600
		var t := TRY.make(rng, places, w[2], w[1].edges)
		if t.is_empty():
			continue
		var r := TRY.go(w[0], t, true)
		var r0 := TRY.go(w[0], t, false) if i < 600 else {"lock": false, "why": "", "other": false}
		n.tries += 1
		n["on it"] += int(r.lock)
		n["right beside it"] += int(r.near)
		n.another += int(r.other)
		n.fell += int(r.why.begins_with("bail"))
		n["on it without (of the first 600)"] += int(r0.lock)
		n["fell without"] += int(r0.why.begins_with("bail") and not r0.lock and not r0.other)
	info["of them"] = n
	check(n["on it"] >= 0.85 * n.tries, "%s" % n)
	check(n.fell <= 0.03 * n.tries and n.another <= 0.02 * n.tries, "%s" % n)


## Straight at a ledge with L and Space: he gets up on it also when he lets go of Space too early (0.5 m early: he waits for the moment), never into it.
func test_straight_at_a_ledge() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(-20, 0, -30), Vector3(20, 0.45, -10), true)
	var sim := await make_sim(k)
	var n := [0, 0, 0]
	for v: float in [4.5, 6.0, 7.5]:
		for early: float in [0.0, 0.25, 0.5, 0.8]:
			for yaw: float in [0.0, 15.0, -25.0]:
				var T := SkaterSim.jump_down(SkaterSim.POP_V_MAX * 0.97, 0.45)
				var d := F.rotated(Vector3.UP, deg_to_rad(yaw))
				var at := v * T - 0.5 + early          # (he lets go so far before it)
				sim.reset(Vector3(0, 0, -10 + at + v * 0.5), d, v, 3)
				var a := AimHelp.new()
				a.setup(sim)
				var fell := false
				for i in 200:
					sim.push_rest = 9.0
					var inp := SimInput.new()
					inp.pop = i > 5 and i < 60
					inp.lock = i > 20 and i < 120
					a.step(inp)
					sim.tick(inp, DT)
					for e in sim.events: fell = fell or e.e == "bail"
					sim.events.clear()
				n[0] += 1
				n[1] += int(sim.pos.y > 0.4 and not fell)
				n[2] += int(fell)
	info["tries, on it, fell"] = n
	check(n[1] >= 0.85 * n[0] and n[2] <= 0.06 * n[0], "%s" % [n])


## L and Space held along a ledge and never let go: before the ledge ends he jumps, full points and on it; and where nothing is meant (no L), as ever he only rolls on.
func test_held_too_long() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(-20, 0, -8), Vector3(0, 0.45, 4), true)
	var sim := await make_sim(k)
	var n := [0, 0, 0, 0]
	var not_on := []
	for v: float in [4.0, 5.5, 7.5]:
		for off: float in [0.25, 0.45, 0.6]:
			for l: int in [5, 45]:
				for lock: bool in [true, false]:
					sim.reset(Vector3(off, 0, 8), F, v, 3)
					var a := AimHelp.new()
					a.setup(sim)
					var on := false
					var late := false
					for i in 400:
						sim.push_rest = 9.0
						var inp := SimInput.new()
						inp.pop = i > 5 and i < 330
						inp.lock = lock and i > l
						a.step(inp)
						sim.tick(inp, DT)
						for e in sim.events:
							on = on or e.e == "lock" and e.kind != "kerb"
						late = late or sim.pop_late
						sim.events.clear()
					if lock:
						n[0] += 1
						n[1] += int(on)
						n[2] += int(late)
						if not on: not_on.append("%.1f m/s, %.2f m, L at %d" % [v, off, l])
					else:
						n[3] += int(on or a.gave + a.popped + a.waited > 0)
	info["with L: tries, on the ledge, popped by the simulation instead; without L: something done"] = n
	check(n[1] >= 0.85 * n[0] and n[2] == 0 and n[3] == 0, "%s: %s" % [n, not_on])


## A button answers: L is the manual it was, in the very tick and with the same balance, with the help and without, beside an edge and in the open; Space is the crouch
## in the very tick, whatever the help does with the jump (it only ever lets go of it later). Two pictures are 4 ticks.
func test_buttons_answer_at_once() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	k.box("granite", Vector3(-20, 0, -60), Vector3(0, 0.45, 60), true)
	var sim := await make_sim(k)
	for at: Vector3 in [Vector3(0.5, 0, 50), Vector3(40, 0, 50)]:
		for both: bool in [false, true]:
			var got := []
			for helped in 2:
				sim.reset(at, F, 6.0, 3)
				var a := AimHelp.new()
				a.setup(sim)
				var man := -1
				var bal := 0.0
				var crouch := -1
				for i in 60:
					sim.push_rest = 9.0
					var inp := SimInput.new()
					inp.lock = i >= 5
					inp.pop = both and i >= 30
					if helped == 1: a.hands(inp)
					sim.tick(inp, DT)
					if sim.manual != 0 and man < 0:
						man = i
						bal = sim.bal
					if sim.loading and crouch < 0: crouch = i
					sim.events.clear()
				got.append([man, bal, crouch])
			check(got[0] == got[1], "%s: with the help %s, without %s" % [at, got[1], got[0]])
			check(got[1][0] <= 5 + 4 and (not both or got[1][2] <= 30 + 1), "%s: L answers at tick %d (pressed at 5), Space at %d (pressed at 30)" % [at, got[1][0], got[1][2]])
	# (and over the hands of the level's table: the most it ever was)
	var w := await _level()
	var places: Array = TRY.edges_with_room(w[1].edges, w[2])
	var most := 0
	for i in 200:
		var rng := RandomNumberGenerator.new()
		rng.seed = 100003 + i
		var t := TRY.make(rng, places, w[2], w[1].edges)
		if not t.is_empty():
			most = maxi(most, int(TRY.go(w[0], t, true).answer))
	info["ticks from Space pressed to the crouch, most of 200"] = most
	check(most <= 1, "Space's answer after %d ticks" % most)


## "Hold L, then jump": L down before Space is pressed, or before it is let go: on the edge as well as with Space first.
func test_l_first() -> void:
	var w := await _level()
	var places: Array = TRY.edges_with_room(w[1].edges, w[2])
	TRY.lead = 0.75
	for before: String in ["let go", "pressed"]:
		var n := [0, 0, 0]
		for i in 150:
			var rng := RandomNumberGenerator.new()
			rng.seed = 4100123 + i
			var t := TRY.make(rng, places, w[2], w[1].edges)
			if t.is_empty():
				continue
			t.l = -rng.randf_range(0.05, 0.6) - (0.0 if before == "let go" else float(t.load))
			var r := TRY.go(w[0], t, true)
			n[0] += 1
			n[1] += int(r.lock)
			n[2] += int(r.bail or r.stum)
		info[before] = n
		check(n[1] >= 0.80 * n[0] and n[2] <= 0.06 * n[0], "L before Space is %s: on the edge %d of %d, lines lost %d" % [before, n[1], n[0], n[2]])
	TRY.lead = 0.45


## Who takes the edge by himself (no stick; or the lean tapped or held around the jump as the page taught it): in a line, after a grind, a wallride or a flip in the last three
## seconds, he is left alone as far as the help can tell by the formula: 7 in 10 of such jumps that lock without it have their very hands with it. At the first jump of a line what is
## asked for with the stick towards the edge comes first (main, Nov 29): there 4 in 10 have them, and nearly all are on the edge all the same.
func test_skilled_hands() -> void:
	var w := await _level()
	var places: Array = TRY.edges_with_room(w[1].edges, w[2])
	for line: bool in [true, false]:
		var n := {"lock without": 0, "the same hands": 0, "still on it": 0, "held back": 0}
		for i in 600:
			var rng := RandomNumberGenerator.new()
			rng.seed = 51 * 100003 + i
			var t := TRY.make(rng, places, w[2], w[1].edges)
			if t.is_empty() or n["lock without"] >= 100:
				continue
			TRY.skilled_hands(rng, t)
			t.in_line = line
			if not TRY.go(w[0], t, false).lock:
				continue
			var r := TRY.go(w[0], t, true)
			n["lock without"] += 1
			n["the same hands"] += int(r.changed == 0)
			n["still on it"] += int(r.lock)
			n["held back"] += int(r.get("held", 0) > 0)
		info["in a line" if line else "the first jump"] = n
		if line:
			check(n["the same hands"] >= 0.65 * n["lock without"] and n["still on it"] >= 0.96 * n["lock without"] and n["held back"] <= 0.05 * n["lock without"], "in a line: %s" % n)
		else:
			check(n["the same hands"] >= 0.30 * n["lock without"] and n["still on it"] >= 0.94 * n["lock without"], "the first: %s" % n)


## What a person holds together with L before he lets go of Space is the grind, slides and crooked too (the help takes him to where the board lies in it).
func test_what_is_asked_for_is_what_comes() -> void:
	var w := await _level()
	var places: Array = TRY.edges_with_room(w[1].edges, w[2])
	for id: String in TRY.RECIPES:
		if id == "lip":
			continue             # (away alone says no before the jump)
		var on := 0
		var it := 0
		var n := 0
		for i in 60:
			var rng := RandomNumberGenerator.new()
			rng.seed = 5000000 + i
			var t := TRY.make(rng, places, w[2], w[1].edges)
			if t.is_empty():
				continue
			t.k0 = rng.randf_range(-0.25, -0.05)
			t.l = t.k0 + rng.randf_range(-0.05, 0.05)
			t.load = maxf(t.load, 0.3)
			t.e = t.e * 0.85
			t.kx = float(TRY.RECIPES[id][0]) * t.side
			t.ky = float(TRY.RECIPES[id][1])
			var r := TRY.go(w[0], t, true)
			n += 1
			on += int(r.lock)
			it += int(r.lock and r.type == ("feeble" if id == "smith" and t.bar else id))
		info[id] = [n, on, it]
		check(on >= 55, "%s: on the edge %d of %d" % [id, on, n])
		check(it >= 0.85 * on, "%s: %d of %d on the edge are it" % [id, it, on])


## It picks no grind: what he holds at the lock is what it is. (A direction held through the jump is no lean but his own stick.)
func test_the_grind_is_his() -> void:
	var w := await _level()
	var places := TRY.edges_with_room(w[1].edges, w[2])
	var bad := []
	var n := 0
	for i in 200:
		var rng := RandomNumberGenerator.new()
		rng.seed = 810000 + i
		var t := TRY.make(rng, places, w[2], w[1].edges)
		if t.is_empty():
			continue
		t.k0 = rng.randf_range(0.10, 0.22)
		t.kx = 0.0
		t.ky = [0.0, 1.0, -1.0][i % 3]
		var r := TRY.go(w[0], t, true)
		if not r.lock or r.x == 0:
			continue
		n += 1
		var want: String = {0.0: "5050", 1.0: "nose", -1.0: "50"}[float(t.ky)]
		# (what lies where the board is may be another of the same end: the simulation's law)
		if r.type != want and not r.type in ["crook", "smith", "noseslide", "tailslide", "feeble"]:
			bad.append("%s instead of %s" % [r.type, want])
	info["grinds in which it had leaned"] = n
	check(n > 60 and bad.size() <= 0.02 * n, "%d of %d: %s" % [bad.size(), n, bad.slice(0, 6)])


## Without L, or with L only after the top of the jump, hands are what they were and the run is the same tick for tick.
func test_it_is_no_hand_of_its_own() -> void:
	var w := await _level()
	var sim: SkaterSim = w[0]
	var spawns: Array = w[1].meta.spawns
	var with_l := 0
	var odd := []
	for i in 300:
		var rng := RandomNumberGenerator.new()
		rng.seed = 31000 + i
		var sp: Dictionary = spawns[i % spawns.size()]
		var l_ok: bool = i % 2 == 1
		# the hands: what is held, changed every 0.05 to 0.6 s
		var plan := []
		var t := 0.0
		while t < 7.0:
			plan.append([t, rng.randi() % 8, [-1.0, 0.0, 0.0, 1.0][rng.randi() % 4], rng.randf() < 0.5])
			t += rng.randf_range(0.05, 0.6)
		var ends := []
		for helped in 2:
			sim.reset(Vector3(sp.pos[0], sp.pos[1], sp.pos[2]), Vector3(sp.dir[0], sp.dir[1], sp.dir[2]), 4.6, 3 + i)
			var a := AimHelp.new()
			a.setup(sim)
			var inp := SimInput.new()
			var k := 0
			var changed := 0
			for tick in 7 * 120:
				while k < plan.size() and plan[k][0] <= tick * DT:
					match plan[k][1]:
						0: inp.x = plan[k][2]
						1: inp.y = plan[k][2]
						2: inp.pop = plan[k][3]
						3: inp.flip = plan[k][3]
						4: inp.grab = plan[k][3]
						5: inp.left = plan[k][3]
						6: inp.right = plan[k][3]
						7: inp.push = plan[k][3]
					k += 1
				# (L, in half of them, only where it is no jump to an edge: after the top of an air, or on the ground with POP up)
				inp.lock = l_ok and (sim.state == SkaterSim.S.AIR and sim.vel.y < -0.3 or sim.state == SkaterSim.S.GRIND) and tick % 40 < 30
				with_l += int(inp.lock)
				if helped == 1:
					var was := [inp.x, inp.y, inp.bits()]
					a.step(inp)
					changed += int(was != [inp.x, inp.y, inp.bits()])
				sim.tick(inp, DT)
				sim.events.clear()
			ends.append([sim.pos, sim.vel, sim.fwd, sim.state, changed])
		if ends[0].slice(0, 4) != ends[1].slice(0, 4) or ends[1][4] > 0:
			odd.append("%d: changed %d ticks" % [i, ends[1][4]])
	info["ticks with L in them"] = with_l
	check(with_l > 500, "L is in it: %d" % with_l)
	check(odd.is_empty(), "%d: %s" % [odd.size(), odd.slice(0, 6)])


## One plain entry for who has no session (the prover's lines): hands() a tick, reset() at a start, save() and restore() beside the simulation's: the same run.
func test_a_plain_entry() -> void:
	var w := await _level()
	var sim: SkaterSim = w[0]
	var places: Array = TRY.edges_with_room(w[1].edges, w[2])
	var one := AimHelp.new()
	one.setup(sim)
	var n := [0, 0]
	for i in 40:
		var rng := RandomNumberGenerator.new()
		rng.seed = 100003 + i
		var t := TRY.make(rng, places, w[2], w[1].edges)
		if t.is_empty():
			continue
		var ends := []
		for cut: int in [-1, 70, 100, 118]:
			sim.reset(t.pos, t.dir, t.v, 3)
			one.reset()
			var kept := []
			var inp := SimInput.new()
			var k := 0
			while k < 260:
				var s := k * DT
				inp.clear()
				inp.pop = s >= 0.45 and s < 0.45 + t.load
				inp.lock = s >= 0.45 + t.load + t.l and s < 0.45 + t.load + t.l + 2.2
				sim.push_rest = 9.0
				one.hands(inp)
				sim.tick(inp, DT)
				sim.events.clear()
				k += 1
				if k == cut and kept.is_empty():
					kept = [sim.save(), one.save(), k]
					# (something else happens ...)
					for q in 25:
						inp.clear()
						inp.lock = true
						one.hands(inp)
						sim.tick(inp, DT)
						sim.events.clear()
					# (... and he is back where he was)
					sim.restore(kept[0])
					one.restore(kept[1])
			ends.append([sim.pos, sim.vel, sim.state])
		n[0] += 1
		n[1] += int(ends.all(func(e): return e == ends[0]))
	info["tries, the same with a way out and back at three moments"] = n
	check(n[0] >= 30 and n[1] == n[0], "%s" % [n])


## What the screen asks: the edge that a jump with L from here would go to, on which side of him; nothing in the open, or out of reach, or on his way away from it.
func test_would_take() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(-20, 0, -20), Vector3(0, 0.45, 20), true)
	var sim := await make_sim(k)
	var a := AimHelp.new()
	a.setup(sim)
	for c: Array in [[Vector3(0.3, 0, 15), F, true, -1], [Vector3(0.8, 0, 15), F, true, -1], [Vector3(0.6, 0, -15), -F, true, 1], [Vector3(2.4, 0, 15), F, false, 0], [Vector3(15, 0, 15), F, false, 0], [Vector3(0.3, 0, 15), F.rotated(Vector3.UP, -1.4), false, 0]]:
		sim.reset(c[0], c[1], 6.0)
		var b := a.would_take()
		check(not b.is_empty() == c[2], "%s: %s" % [c[0], b])
		if c[2] and not b.is_empty():
			check(b.side == c[3], "%s: on the %s: %s" % [c[0], "right" if c[3] > 0 else "left", b])


## The stick away from the edge says no; on a place with none, or at a wall, L does what it did.
func test_it_leaves_alone_what_is_meant_otherwise() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(-20, 0, -20), Vector3(0, 0.45, 20), true)
	k.box("concrete", Vector3(20, 0, -60), Vector3(30, 4, 60), false)
	var sim := await make_sim(k)
	for what: String in ["open ground", "wall beside him", "stick away", "held back"]:
		var a := AimHelp.new()
		a.setup(sim)
		sim.reset({"open ground": Vector3(10, 0, 18), "wall beside him": Vector3(18.6, 0, 18), "stick away": Vector3(0.6, 0, 15), "held back": Vector3(0.6, 0, 15)}[what], F, 6.0)
		sim.push_rest = 9.0
		var changed := 0
		for i in 180:
			var inp := SimInput.new()
			inp.pop = i > 12 and i < 60
			inp.lock = i > 20
			inp.x = 1.0 if what == "stick away" and i > 30 else 0.0
			var was := [inp.x, inp.y, inp.bits()]
			a.step(inp)
			changed += int(was != [inp.x, inp.y, inp.bits()])
			sim.tick(inp, DT)
			sim.events.clear()
		if what == "held back":
			check(changed > 0, "(and here it does something)")
		else:
			check(changed == 0, "%s: changed %d ticks" % [what, changed])


## The session: what the player's hands have become is on the tape, the tape plays the same with the help off, and nothing of it is done to a tape.
func test_the_session_and_its_tape() -> void:
	var st: Stage = (load("res://tests/stage_lot.gd") as GDScript).new()
	holder.add_child(st)
	await st.build()
	var s := Session.new()
	holder.add_child(s)
	s.setup(st, Hero.build())
	check(s.aim_help == true and s.soft_keys == true, "both are on")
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
	# [tick, key, down]
	# (past the ledge at x 1.0, 0.4 m beside it: a jump with L; then a carve)
	var plan := [[60, KEY_SPACE, true], [70, KEY_L, true], [120, KEY_SPACE, false], [250, KEY_L, false], [520, KEY_D, true], [560, KEY_D, false], [580, KEY_A, true], [588, KEY_A, false]]
	var left := 0
	for what: String in ["keys", "tape, help on", "tape, help off", "keys as a whole stick"]:
		s.begin({"pos": [0.6, 0.0, -4.0], "dir": [0, 0, -1], "speed": 5.0}, 60.0)
		s.listening = true
		s.soft_keys = what in ["keys", "tape, help on"]
		s.aim_help = what in ["keys", "tape, help on"]
		var p := 0
		if what.begins_with("tape"):
			s.play(kept, [])
		for i in 620:
			while not what.begins_with("tape") and p < plan.size() and plan[p][0] == i:
				key.call(plan[p][1], plan[p][2])
				p += 1
			s.step(DT, false)
		for e in [KEY_D, KEY_A, KEY_SPACE, KEY_L]: key.call(e, false)
		if what == "keys":
			kept = s.tape.duplicate()
			left = s.aim.gave
		ends.append([s.sim.pos, s.sim.vel, s.sim.fwd, s.sim.state, s.sim.ticks])
	check(ends[0] == ends[1] and ends[0] == ends[2], "a tape is the run it was, whatever the help is set to: %s" % [ends])
	check(ends[0] != ends[3], "a key as a whole stick is another")
	info["ticks of the stick that the help gave"] = left
	check(left > 0, "the help had something to do in it")
	var xs := []
	for i in 620:
		xs.append((kept[3 * i] - 128) / 100.0)
	check(xs.slice(0, 500).any(func(x): return absf(x) == 1.0), "its lean is on the tape")
	check(xs[519] == 0.0 and xs[521] >= 0.44 and xs[521] < 0.8 and xs[559] > xs[521] and xs[565] == 0.0, "the key on the tape: %s %s %s %s" % [xs[519], xs[521], xs[559], xs[565]])
	holder.remove_child(s)
	s.free()
