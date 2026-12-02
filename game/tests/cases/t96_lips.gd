extends TestCase
## Lips and steering on walls, as the critic of round 2 met them (rounds/02/critic/verdict.md, 6 and 9.4): "D held while going up a wall ends in Landed sideways without any
## spin key"; "Space let go a moment too late at the lip: Past the edge, no pop; after a small wobble: Off balance, no pop"; "a K that is let go before is lost"; "holding
## Space over the top of stairs does not jump them". Written before the code.

const F := Vector3(0, 0, -1)
const DT := 1.0 / 120.0


func _wall(h: float) -> TestKit:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.quarter("smooth", Vector3(0, 0, -8), F, 60.0, h / (1.0 - cos(deg_to_rad(84.0))), 84.0, 6.0)
	return k


## Straight or aslant at the wall; `keys`: [when, action, value], when counted from the start. What happened.
func _go(sim: SkaterSim, v: float, deg: float, secs: float, keys: Array, each: Callable = Callable()) -> Dictionary:
	var d := F.rotated(Vector3.UP, deg_to_rad(deg))
	sim.reset(Vector3(0, 0, -8) - d * (v * 0.45), d, v, 5)
	sim.push_rest = 99.0
	var inp := SimInput.new()
	var r := {"bail": "", "by": {}, "top": -9.0, "air": 0.0}
	var t := 0.0
	var i := 0
	keys.sort_custom(func(a, b): return a[0] < b[0])
	for f in int(secs / DT):
		t = f * DT
		while i < keys.size() and float(keys[i][0]) <= t:
			inp.set(keys[i][1], keys[i][2])
			i += 1
		if each.is_valid():
			each.call(sim, inp, t)
		sim.tick(inp, DT)
		for e in sim.events:
			if not r.by.has(e.e):
				r.by[e.e] = []
			r.by[e.e].append(e)
			if e.e == "bail":
				r.bail = e.why
		sim.events.clear()
		if sim.state == SkaterSim.S.AIR:
			r.air += DT
			r.top = maxf(r.top, sim.pos.y)
		if r.bail != "":
			break
	return r


## A or D and nothing else on a wall, whenever it goes down, whatever he does with POP: never a fall.
func test_the_stick_alone_is_no_fall() -> void:
	var sim := await make_sim(_wall(2.0))
	var bad := {}
	var n := 0
	for v: float in [5.6, 6.6, 7.6, 8.6, 9.6]:
		for deg: float in [0.0, 20.0, -20.0, 45.0]:
			for x: float in [1.0, -1.0, 0.6]:
				for from: float in [0.0, 0.30, 0.45, 0.60, 0.75, 0.95]:
					for pop: bool in [false, true]:
						var keys: Array = [[from, "x", x]]
						var each := Callable()
						if pop:
							keys.append([0.1, "pop", true])
							each = func(s: SkaterSim, inp: SimInput, _t: float):
								if s.state == SkaterSim.S.RIDE and s.up.y < 0.5 and s.vel.y > 0.0 and s.pos.y > 2.0 - s.vel.y * 0.03:
									inp.pop = false
								elif s.state == SkaterSim.S.AIR:
									inp.pop = false
						var r := _go(sim, v, deg, 3.4, keys, each)
						n += 1
						if r.bail != "":
							bad["%.1f m/s, %+.0f deg, stick %.1f from %.2f s%s" % [v, deg, x, from, ", popped" if pop else ""]] = r.bail
	info["falls"] = "%d of %d" % [bad.size(), n]
	check(bad.is_empty(), "%d of %d fall: %s" % [bad.size(), n, str(bad).left(700)])


## POP let go ten frames before the lip to six after it: a jump, less the further off; never nothing.
func test_a_pop_around_the_lip() -> void:
	var h := 2.0
	var sim := await make_sim(_wall(h))
	for v: float in [6.9, 7.6, 8.6]:
		# (with POP held all the way, and never let go: when he is at the lip, and how high he rolls out of it)
		var none := _go(sim, v, 0.0, 2.4, [[0.05, "pop", true]])
		var got := {}
		for f: int in [-12, -10, -8, -6, -4, -2, 0, 2, 4, 6]:
			var st := {"at": -1.0}
			var each := func(s: SkaterSim, inp: SimInput, t: float):
				# (from the time he was at the lip with nothing held)
				inp.pop = t >= 0.05 and t < none_t(none) + f / 60.0
			var r := _go(sim, v, 0.0, 2.4, [], each)
			got[f] = [snappedf(r.top - h, 0.01), r.by.has("pop"), r.bail]
			check(r.by.has("pop"), "%.1f m/s, %+d frames: no jump (%s)" % [v, f, r.by.keys()])
			check(r.bail == "", "%.1f m/s, %+d frames: %s" % [v, f, r.bail])
			check(r.top >= none.top - 0.02, "%.1f m/s, %+d frames: %.2f m over the lip, %.2f with nothing pressed" % [v, f, r.top - h, none.top - h])
		info["%.1f m/s, nothing: %.2f" % [v, none.top - h]] = got
		check(got[0][0] >= none.top - h + 0.20, "%.1f m/s: at the lip %.2f, nothing %.2f" % [v, got[0][0], none.top - h])
		check(got[-10][0] <= got[0][0] + 0.02 and got[6][0] <= got[0][0] + 0.02, "%.1f m/s: it fades: %s" % [v, got])


func none_t(r: Dictionary) -> float:
	return float(r.by.air[0].t) if r.by.has("air") else 9.0


## Right after a small wobble, too.
func test_a_wobble_is_no_wall() -> void:
	var sim := await make_sim(_wall(2.0))
	var n := 0
	for left: float in [0.20, 0.12, 0.04]:
		var each := func(s: SkaterSim, inp: SimInput, t: float):
			if t < 0.12:
				s.stumble_t = 0.0
			if s.state == SkaterSim.S.RIDE and s.up.y < 0.75 and s.stumble_t <= 0.0 and s.pos.y > 1.0 and t < 2.0 and not s.has_meta("w"):
				s.set_meta("w", true)
				s.stumble_t = left
			inp.pop = t > 0.05 and not (s.state == SkaterSim.S.RIDE and s.up.y < 0.5 and s.vel.y > 0.0 and s.pos.y > 2.0 - s.vel.y * 0.03) and s.state == SkaterSim.S.RIDE
		if sim.has_meta("w"):
			sim.remove_meta("w")
		var r := _go(sim, 8.0, 0.0, 2.2, [], each)
		n += int(r.by.has("pop"))
		check(r.by.has("pop"), "%.2f s of a wobble left on the wall: no jump (%s)" % [left, r.by.keys()])


## GRAB or FLIP pressed on the ramp is done in the air, also if it was let go of before.
func test_what_is_pressed_on_the_ramp_is_done() -> void:
	var sim := await make_sim(_wall(2.0))
	var base := _go(sim, 8.6, 0.0, 2.4, [])
	var lip := none_t(base)
	for what: Array in [["grab", -1.0, "tail"], ["grab", 0.0, "indy"], ["flip", 0.0, "kickflip"], ["flip", -1.0, ""]]:
		for before: float in [0.45, 0.30, 0.15, 0.05]:
			for held: float in [0.08, 0.30, 2.0]:
				for pop: bool in [true, false]:
					var each := func(s: SkaterSim, inp: SimInput, t: float):
						inp.pop = pop and t > 0.05 and t < lip - 0.01
						inp.set(what[0], t >= lip - before and t < lip - before + held and t < lip + 0.75)
						inp.y = what[1] if t >= lip - before - 0.02 and t < lip - before + minf(held, 0.3) else 0.0
					var r := _go(sim, 8.6, 0.0, 2.6, [], each)
					var key := "%s (%s) %.2f s before the lip for %.2f s%s" % [what[0], what[2], before, held, ", POP" if pop else ""]
					var done: bool = r.by.has("grab") if what[0] == "grab" else r.by.has("flip")
					check(done, "%s: not done (%s)" % [key, r.by.keys()])
					check(r.bail == "", "%s: %s" % [key, r.bail])
					if done and what[2] != "":
						check(r.by[what[0]][0].id == what[2], "%s: %s" % [key, r.by[what[0]][0].id])
					if what[0] == "grab" and done and r.by.has("grab_end"):
						check(float(r.by.grab_end[0].dur) >= 0.25, "%s: held for %.2f s" % [key, r.by.grab_end[0].dur])


## POP held over the top of a flight: he jumps it there, as at any edge of a drop.
func test_held_over_the_stairs() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, 0, 60, 60, 1.36)
	k.stairs("concrete", Vector3(0, 1.36, 0), F, 8.0, 8, 0.17, 0.32)
	k.plane("concrete", -60, -60, 60, -0.32 * 7)
	var sim := await make_sim(k)
	for v: float in [3.2, 4.0, 5.0, 6.0, 7.5, 8.5]:
		for load: float in [1.2, 0.5, 0.2]:
			var t0 := 6.0 / v
			sim.reset(Vector3(0, 1.36, 6.0), F, v, 5)
			sim.push_rest = 99.0
			var inp := SimInput.new()
			var bail := ""
			var pop := -1.0
			var far := 0.0
			for f in int((t0 + 1.6) / DT):
				inp.pop = f * DT > t0 - load and sim.pos.z > -1.5
				sim.push_rest = 99.0
				sim.tick(inp, DT)
				for e in sim.events:
					if e.e == "pop" and pop < 0.0:
						pop = sim.pos.z
					elif e.e == "bail":
						bail = e.why
					elif e.e == "land" and far == 0.0:
						far = -sim.pos.z
				sim.events.clear()
			check(pop != -1.0 and pop > -1.0 and pop < 0.8, "%.1f m/s, held for %.1f s: no jump at the top (%.2f)" % [v, load, pop])
			if v >= 5.0 and load >= 0.5:
				check(bail == "" and far > 2.0, "%.1f m/s, held for %.1f s: %s, down at %.1f m" % [v, load, bail, far])


## PUSH held on the flat: eight metres a second.
func test_push_gives_eight() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -260, 60, 60)
	var sim := await make_sim(k)
	sim.reset(Vector3(0, 0, 50), F, 0.0, 5)
	var inp := SimInput.new()
	inp.push = true
	var sum := 0.0
	var n := 0
	var t6 := -1.0
	var low := 99.0
	for f in int(14.0 / DT):
		sim.tick(inp, DT)
		sim.events.clear()
		var v := sim.vel.length()
		if v >= 6.0 and t6 < 0.0:
			t6 = f * DT
		if f * DT > 8.0:
			sum += v
			n += 1
			low = minf(low, v)
	info["mean after 8 s, least, 6 m/s after"] = [snappedf(sum / n, 0.01), snappedf(low, 0.01), t6]
	check(sum / n >= 8.0 and low >= 7.6, "with PUSH held %.2f m/s in the mean, %.2f at the least" % [sum / n, low])
	check(t6 > 0.0 and t6 < 4.0, "6 m/s after %.1f s" % t6)
