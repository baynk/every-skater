extends TestCase
## What read as small beside the games (rounds/02/pairs/verdict.md): wallrides that last, a spine that is crossed. Written before the code.

const F := Vector3(0, 0, -1)
const DT := 1.0 / 120.0


## A skater who jumps at a wall at a believable angle with LOCK rides it, whenever LOCK goes down, and stays on it for 0.7 s and more while he has the speed for it; then he comes
## off it on his wheels, and POP takes him off it.
func test_a_wallride_is_got_and_lasts() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -120, 60, 60)
	k.box("brick", Vector3(0, 0, -110), Vector3(1.0, 5.0, 50), false)
	var sim := await make_sim(k)
	var n := 0
	var got := 0
	var durs: Array = []
	var falls := {}
	var bad := {}
	for deg: float in [12.0, 20.0, 30.0, 40.0, 50.0]:
		for v: float in [4.5, 6.0, 7.5, 8.5]:
			for when: float in [-0.10, 0.02, 0.12, 0.22]:
				for off: float in [0.0, 0.5, 1.0]:
					var d := F.rotated(Vector3.UP, deg_to_rad(-deg))
					# (popped so far before the wall that he is at it half way through the jump, sooner or later)
					var t_wall := 0.16 + 0.10 * off * 2.0
					var pop_at := Vector3(0, 0, 0) - d * ((v * (t_wall + 0.03) * sin(deg_to_rad(deg)) + 0.06) / sin(deg_to_rad(deg)))
					sim.reset(pop_at - d * (v * 0.5), d, v, 5)
					sim.push_rest = 9.0
					var inp := SimInput.new()
					var on := -1.0
					var dur := 0.0
					var bail := ""
					for i in int(2.6 / DT):
						var t := i * DT
						sim.push_rest = 9.0
						inp.pop = t > 0.06 and t < 0.5
						inp.lock = t > 0.5 + when and (on < 0.0 or t < on + 1.2)
						sim.tick(inp, DT)
						for e in sim.events:
							if e.e == "wall" and on < 0.0:
								on = t
							elif e.e == "wall_end" and dur == 0.0:
								dur = float(e.dur)
							elif e.e == "bail":
								bail = e.why
						sim.events.clear()
					n += 1
					got += int(on >= 0.0)
					if on >= 0.0 and v >= 6.0 and deg <= 30.0:
						durs.append(snappedf(dur, 0.01))
					if on < 0.0:
						bad["%.0f deg %.1f m/s LOCK %+.2f s, at it %.2f s after the pop" % [deg, v, when, t_wall]] = bail
					if bail != "":
						falls[bail] = int(falls.get(bail, 0)) + 1
	durs.sort()
	info["ridden"] = "%d of %d" % [got, n]
	info["seconds on it, shortest, middle, longest (6 m/s and more, to 30 degrees)"] = [durs[0], durs[durs.size() / 2], durs[-1]]
	info["falls"] = falls
	check(got >= int(n * 0.92), "%d of %d: %s" % [got, n, str(bad).left(600)])
	check(durs[durs.size() / 2] >= 0.7, "on it for %.2f s in the middle" % durs[durs.size() / 2])
	check(falls.values().reduce(func(a, b): return a + b, 0) <= n / 25, "falls: %s of %d" % [falls, n])
	# off it with POP
	sim.reset(Vector3(0, 0, 0) - F.rotated(Vector3.UP, deg_to_rad(-20.0)) * 5.5, F.rotated(Vector3.UP, deg_to_rad(-20.0)), 6.5, 5)
	var inp := SimInput.new()
	var on := -1.0
	var popped := false
	var down := false
	for i in int(2.6 / DT):
		var t := i * DT
		sim.push_rest = 9.0
		inp.lock = t > 0.5
		inp.pop = t > 0.1 and t < 0.5 or on >= 0.0 and t > on + 0.25 and t < on + 0.45
		sim.tick(inp, DT)
		for e in sim.events:
			if e.e == "wall" and on < 0.0:
				on = t
			elif e.e == "pop" and on >= 0.0:
				popped = true
			elif e.e == "land" and popped:
				down = true
		sim.events.clear()
	check(on >= 0.0 and popped and down, "popped off it: on %s popped %s down %s" % [on >= 0.0, popped, down])


## Two faces back to back: POP let go at the lip with forward pressed crosses, and comes down on the other side.
func test_a_spine_is_crossed() -> void:
	var n := 0
	var got := 0
	var bad := {}
	# (faces that go up steeply: off one of 60 degrees at that speed he flies over the whole of it whatever he does)
	for c: Array in [[2.2, 76.0, 0.15], [2.0, 84.0, 0.2], [1.8, 70.0, 0.15]]:
		var k := TestKit.new(holder)
		k.plane("concrete", -60, -60, 60, 60)
		var far: float = float(c[0]) * sin(deg_to_rad(c[1])) + float(c[2])
		k.quarter("smooth", Vector3(0, 0, -6), F, 20.0, c[0], c[1], c[2])
		k.quarter("smooth", Vector3(0, 0, -6 - far * 2.0), -F, 20.0, c[0], c[1], c[2])
		var sim := await make_sim(k)
		var h: float = float(c[0]) * (1.0 - cos(deg_to_rad(c[1])))
		# (so fast that he leaves the lip with a metre a second and more)
		for more: float in [1.0, 1.8, 2.6]:
			var v := sqrt(2.0 * 9.81 * h) + more
			for press: float in [-0.5, -0.15, 0.0, 0.08]:
				for pop: bool in [true, false]:
					sim.reset(Vector3(0, 0, -2), F, v, 5)
					var inp := SimInput.new()
					var lip := -1.0
					var bail := ""
					var over := false
					for i in int(3.6 / DT):
						var t := i * DT
						sim.push_rest = 9.0
						var near: bool = sim.state == SkaterSim.S.RIDE and sim.up.y < 0.8 and sim.pos.z > -6 - far
						var left: float = (h - sim.pos.y) / maxf(sim.vel.y, 0.5) if near and sim.vel.y > 0.0 else 9.0
						if lip < 0.0 and left < 0.02:
							lip = t
						inp.pop = pop and lip < 0.0 and t > 0.05
						inp.y = 1.0 if lip >= 0.0 and t >= lip + maxf(press, 0.0) and t < lip + 0.4 or press < 0.0 and left < -press else 0.0
						sim.tick(inp, DT)
						for e in sim.events:
							if e.e == "bail":
								bail = e.why
							elif e.e == "land" and sim.pos.z < -6 - far - 0.05 and sim.pos.y < h + 0.02 and sim.up.y < 0.97:
								over = true
						sim.events.clear()
						if over or bail != "":
							break
					n += 1
					got += int(over)
					if not over:
						bad["%.1f m %.0f deg, %.1f m/s, forward %+.2f s of the lip%s" % [c[0], c[1], v, press, ", POP" if pop else ""]] = bail if bail != "" else "%s z %.2f y %.2f" % [SkaterSim.S.keys()[sim.state], sim.pos.z, sim.pos.y]
		k.root.free()
	info["crossed"] = "%d of %d" % [got, n]
	check(got >= int(n * 0.9), "%d of %d: %s" % [got, n, str(bad).left(900)])


## A gap a storey down and five metres across: at speed, with a whole jump from its edge, he is over it and rides away.
func test_a_gap_a_storey_down() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -90, 60, -5.0)
	k.box("concrete", Vector3(-10, 0, 0), Vector3(10, 3.0, 40), true)
	# (five metres of nothing, then ground again)
	k.plane("concrete", -60, -5.0, 60, 0.0, -4.0)
	var sim := await make_sim(k)
	var n := 0
	var ok := 0
	var bad := {}
	for v: float in [6.5, 7.5, 8.5]:
		for early: float in [0.0, 0.04, 0.08, 0.12, 0.16]:
			for deg: float in [0.0, 12.0]:
				var d := F.rotated(Vector3.UP, deg_to_rad(deg))
				sim.reset(Vector3(0, 3.0, 0) - d * (v * 1.0), d, v, 5)
				var inp := SimInput.new()
				var got := ""
				for i in int(4.0 / DT):
					var t := i * DT
					sim.push_rest = 9.0
					inp.pop = t > 0.5 and t < 1.0 - early - SkaterSim.POP_DELAY
					sim.tick(inp, DT)
					for e in sim.events:
						if e.e in ["bail", "stumble"] and got == "":
							got = String(e.get("why", e.e))
						elif e.e == "land" and got == "":
							got = "landed" if sim.pos.z < -5.0 and sim.pos.y < 0.1 else "landed at %.1f, %.1f" % [sim.pos.y, sim.pos.z]
					sim.events.clear()
					if got != "" and t > 3.2:
						break
				n += 1
				ok += int(got == "landed")
				if got != "landed":
					bad["%.1f m/s, %.2f s before the edge, %.0f deg" % [v, early, deg]] = got
	info["over it"] = "%d of %d" % [ok, n]
	check(ok >= int(n * 0.9), "%d of %d: %s" % [ok, n, str(bad).left(700)])
