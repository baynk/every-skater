extends TestCase
## Round 4: what a fresh critic and a fresh player tried at edges (rounds/03/critic, rounds/03/player; game/tests/tries.gd has their own approaches) and what of it can be mended in the hands' layer
## inside "a believable angle, never pulled from a distance":
##  - he who rolls slowly (a walk) beside a ledge and hops with L held was not seen to;
##  - nor he who jumps down past the end of something along a ledge lower down (2 m);
##  - the direction that asks for a grind, held as he jumps and let go before the wood is down, was forgotten: "try: boardslide" came as a 50-50 (2 of 8). W alone is his push, not that.
## Written before the code.

const F := Vector3(0, 0, -1)
const DT := 1.0 / 120.0


## A ledge along z at x from `x0` on (its near face), `h` high, so long, from z 0 to -len.
func _ledge(x0: float, h: float, length := 30.0, deck := 0.0) -> SkaterSim:
	for c in holder.get_children(): c.free()
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(x0, 0, -length), Vector3(x0 + 0.5, h, 0.0), true)
	if deck > 0.0: k.box("concrete", Vector3(-8, 0, 0.6), Vector3(8, deck, 40), false)
	return await make_sim(k)


## Hands: [[tick, what, value]]. Returns {lock, type, at, off: how far the board's middle was from the edge as he left the ground}.
func _go(sim: SkaterSim, at: Vector3, v: float, script: Array, helped := true, ticks := 260) -> Dictionary:
	sim.reset(at, F, v, 3)
	sim.events.clear()
	var a := AimHelp.new()
	a.setup(sim)
	var r := {"lock": false, "type": "", "at": -1, "pop": -1, "gave": 0, "bail": ""}
	var held := {}
	for i in ticks:
		for s: Array in script:
			if int(s[0]) == i: held[s[1]] = s[2]
		var inp := SimInput.new()
		for k: String in held: inp.set(k, held[k])
		sim.push_rest = 9.0
		if helped: a.hands(inp, false)
		sim.tick(inp, DT)
		for e in sim.events:
			if e.e == "pop" and r.pop < 0: r.pop = i
			if e.e == "bail" and r.bail == "": r.bail = e.why
			if e.e == "lock" and not r.lock:
				r.lock = true
				r.type = e.type
				r.at = i
		sim.events.clear()
	return r


## At a walk beside a ledge, Space and L: up on to it. Without the help he comes down beside it.
func test_at_a_walk() -> void:
	var n := [0, 0, 0]
	for off: float in [0.30, 0.40, 0.50]:
		for v: float in [1.0, 1.2, 1.4, 1.6, 2.0]:
			var sim := await _ledge(off, 0.45)
			var hands := [[10, "pop", true], [10, "lock", true], [60, "pop", false]]
			var with := _go(sim, Vector3(0, 0, -3), v, hands)
			var without := _go(sim, Vector3(0, 0, -3), v, hands, false)
			n[0] += 1
			n[1] += int(with.lock)
			n[2] += int(without.lock)
			check(with.lock and with.bail == "", "%.2f m beside it at %.1f m/s: %s" % [off, v, with])
	info["tries, on it with the help, without"] = n


## Off the end of a deck along a ledge 1 to 2 m lower, a quarter of a metre to the side: he comes down on it, also who jumps in the very last moment, rolling off it (the critic's frame 3470: Space and L
## in the tick after the wheels have left). Never from further than legs send him with a little steering: 2.3 m beside it nothing happens.
func test_down_to_a_lower_one() -> void:
	var n := [0, 0, 0]
	for deck: float in [1.4, 2.0, 2.6]:
		for off: float in [0.15, 0.27, 0.40, 2.3]:
			for v: float in [4.0, 5.5, 7.0]:
				var sim := await _ledge(off, 0.45, 30.0, deck)
				var hands := [[10, "pop", true], [50, "lock", true], [int(1.0 * 120), "pop", false]]
				var with := _go(sim, Vector3(0, deck, 0.9 + v * 1.03), v, hands, true, 340)
				var without := _go(sim, Vector3(0, deck, 0.9 + v * 1.03), v, hands, false, 340)
				n[0] += 1
				n[1] += int(with.lock)
				n[2] += int(without.lock)
				if off < 0.9: check(with.lock, "a deck of %.1f m, %.2f m beside it, %.1f m/s: %s" % [deck, off, v, with])
				else: check(not with.lock, "a deck of %.1f m, %.2f m beside it, %.1f m/s: pulled on to it: %s" % [deck, off, v, with])
				# (both keys in the tick in which he is off it)
				if off < 0.4:
					var sim2 := sim
					sim2.reset(Vector3(0, deck, 1.6), F, v, 3)
					var left := -1
					for i in 200:
						sim2.push_rest = 9.0
						sim2.tick(SimInput.new(), DT)
						sim2.events.clear()
						if sim2.state == SkaterSim.S.AIR and left < 0: left = i
					var late := _go(sim, Vector3(0, deck, 1.6), v, [[left + 1, "pop", true], [left + 1, "lock", true], [left + 20, "pop", false]], true, 300)
					n[0] += 1
					n[1] += int(late.lock)
					check(late.lock, "a deck of %.1f m, %.2f m beside it, %.1f m/s, both keys as he is off it: %s" % [deck, off, v, late])
	info["tries, on it with the help, without"] = n


## The stick as he jumps, let go 4 to 20 ticks later or just before the wood is down, gives the grind that holding it gives. W alone does not; another direction in the air is another grind.
func test_the_direction_he_jumped_with_is_kept() -> void:
	var rows := {}
	for side: float in [1.0, -1.0]:
		# (the ledge on his right, on his left)
		var sim := await _ledge(0.35 if side > 0.0 else -0.85, 0.45)
		for s: Array in [["back", 0.0, -1.0], ["towards", side, 0.0], ["towards and back", side, -1.0], ["away and back", -side, -1.0]]:
			var base := [[10, "pop", true], [10, "lock", true], [60, "pop", false], [40, "x", s[1]], [40, "y", s[2]]]
			var held := _go(sim, Vector3(0, 0, -3), 5.0, base)
			var kinds := []
			# (a side alone has to be held for a quarter of a second in the air: shorter it is a lean, and comes as a 50-50)
			for let: int in ([64, 72, 80, 90, 100] if s[2] != 0.0 else [92, 100, 110]):
				var r := _go(sim, Vector3(0, 0, -3), 5.0, base + [[let, "x", 0.0], [let, "y", 0.0]])
				kinds.append(r.type)
				check(held.lock and r.type == held.type, "%s, the ledge on his %s, let go at tick %d (jumps at %d, on it at %d): %s, held: %s" % [s[0], "right" if side > 0 else "left", let, held.pop, held.at, r.type, held.type])
			rows["%s, %s" % [s[0], side]] = [held.type, kinds]
			if s[2] == 0.0:
				for let: int in [64, 70, 78]:
					var r := _go(sim, Vector3(0, 0, -3), 5.0, base + [[let, "x", 0.0]])
					check(r.type == "5050", "a lean, let go at %d: %s" % [let, r.type])
		# a tap to the side is a lean, or steering
		for tap: Array in [[40, 44], [56, 61]]:
			var t := _go(sim, Vector3(0, 0, -3), 5.0, [[10, "pop", true], [10, "lock", true], [60, "pop", false], [tap[0], "x", side], [tap[1], "x", 0.0]])
			check(t.type == "5050", "a tap to the side, ticks %d to %d: %s" % [tap[0], tap[1], t.type])
		# W is his push
		var w := _go(sim, Vector3(0, 0, -3), 5.0, [[0, "y", 1.0], [10, "pop", true], [10, "lock", true], [60, "pop", false], [64, "y", 0.0]])
		check(w.type == "5050", "W let go as he jumps: %s" % w.type)
		var own := _go(sim, Vector3(0, 0, -3), 5.0, [[10, "pop", true], [10, "lock", true], [40, "y", -1.0], [60, "pop", false], [66, "y", 1.0]])
		check(own.type == "nose", "back as he jumps, forward as he comes down: %s" % own.type)
		# nobody who lets go of L is given anything
		var off := _go(sim, Vector3(0, 0, -3), 5.0, [[10, "pop", true], [10, "lock", true], [40, "y", -1.0], [60, "pop", false], [66, "y", 0.0], [66, "lock", false]])
		check(not off.lock, "L let go in the air: %s" % off)
	info["held, let go at 64, 72, 80, 90, 100"] = rows


## Where there is no edge, and for who does not hold L, the hands are the hands.
func test_nothing_where_there_is_no_edge() -> void:
	for c in holder.get_children(): c.free()
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(6, 0, -60), Vector3(7, 0.4, 60), true)
	var sim := await make_sim(k)
	var a := AimHelp.new()
	a.setup(sim)
	var changed := 0
	for lock: bool in [true, false]:
		for s: Array in [[0.0, -1.0], [1.0, 0.0], [-1.0, -1.0]]:
			sim.reset(Vector3(0, 0, 40), F, 5.0, 3)
			a.reset()
			for i in 200:
				var inp := SimInput.new()
				inp.pop = i > 10 and i < 60
				inp.lock = lock and i > 10
				if i > 40 and i < 66:
					inp.x = s[0]
					inp.y = s[1]
				var was := [inp.x, inp.y, inp.bits()]
				a.hands(inp, false)
				changed += int(was != [inp.x, inp.y, inp.bits()])
				sim.tick(inp, DT)
				sim.events.clear()
	check(changed == 0, "%d ticks are others" % changed)
