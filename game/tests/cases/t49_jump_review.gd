extends TestCase
## The jump law of Nov 26 (a body that leaves slower and falls at 9.81, and legs that bring the board up under it) read and played by eight
## reviewers who had not written it (workflow "jump-law-review"). Each finding two of them agreed on has its test here; the numbers in the
## comments are what they measured before it was mended.

const F := Vector3(0, 0, -1)
const DT := 1.0 / 120.0
const G := 9.81
const AIR := SkaterSim.S.AIR
const RIDE := SkaterSim.S.RIDE
const GRIND := SkaterSim.S.GRIND
const BAIL := SkaterSim.S.BAIL


## Landing: what the knees lift the board with is the board's, not the body's. Up onto a ledge with the stick held the landing was told with a
## speed below nothing (294 of 3,328), made him faster (102) and turned him away from where the board points (100).
func test_a_landing_takes_and_never_gives() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -100, 60, 60)
	var hs := [0.30, 0.36, 0.42, 0.48]
	for i in hs.size():
		k.box("granite", Vector3(-40.0 + 20.0 * i - 5.0, 0, -30), Vector3(-40.0 + 20.0 * i + 5.0, hs[i], 0), true)
	var sim := await make_sim(k)
	var inp := SimInput.new()
	var n := 0
	var ups := 0
	var below := 0
	var faster := 0
	var away := 0
	var worst := ""
	for hi in hs.size():
		for sp: float in [4.0, 5.0, 6.0]:
			for load_n: int in [1, 6, 15]:
				for q in 12:
					for lean: float in [-1.0, 1.0]:
						inp.clear()
						sim.reset(Vector3(-40.0 + 20.0 * hi, 0, 0.45 + 0.17 * q + (3 + load_n) * DT * sp), F, sp)
						for i in 140:
							sim.push_rest = 99.0
							inp.pop = i >= 2 and i < 2 + load_n
							inp.x = lean if sim.state == AIR else 0.0
							var h0 := Vector3(sim.vel.x, 0, sim.vel.z)
							var f0 := sim.fwd
							sim.tick(inp, DT)
							var done := false
							for e: Dictionary in sim.events:
								if e.e == "land":
									done = true
									n += 1
									if sim.pos.y > hs[hi] - 0.05 and sim.state == RIDE:
										ups += 1
										below += int(e.impact < -0.001)
										var h1 := Vector3(sim.vel.x, 0, sim.vel.z)
										faster += int(h1.length() > h0.length() + 0.03)
										var bd := Vector3(f0.x, 0, f0.z).normalized()
										if bd.dot(h0) < 0.0:
											bd = -bd
										var off := rad_to_deg(h0.signed_angle_to(bd, Vector3.UP))
										var turn := rad_to_deg(h0.signed_angle_to(h1, Vector3.UP))
										if absf(off) > 3.0 and turn * signf(off) < -0.5:
											away += 1
											worst = "ledge %.2f, %.0f m/s: impact %.2f, board %.1f degrees off his way, turned %.1f" % [hs[hi], sp, e.impact, off, turn]
								elif e.e == "bail":
									done = true
							sim.events.clear()
							if done or sim.state == GRIND or sim.state == BAIL:
								break
	info["landings, on the ledge"] = [n, ups]
	check(ups > 300, "came down on a ledge: %d" % ups)
	check(below == 0, "told with a speed below nothing: %d of %d" % [below, ups])
	check(faster == 0, "made faster by a landing: %d" % faster)
	check(away == 0, "turned away from where the board points: %d (%s)" % [away, worst])


## A pop let go after the edge has little left; LOCK gave it all back, in the air, with nothing under him (body +0.5 m/s, 0.07 s later +3.4).
func test_lock_gives_a_late_pop_nothing_back() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -30, -60, 30, 60)
	k.box("concrete", Vector3(-4, 0, 10), Vector3(4, 1.0, 40), false)
	k.rail("steel", PackedVector3Array([Vector3(0.24, 1.20, 30.0), Vector3(0.24, 1.20, -14)]), 0.025)
	var sim := await make_sim(k)
	var inp := SimInput.new()
	for d: float in [0.085, 0.10, 0.115]:
		var top := {}
		var jump := {}
		for lock: bool in [false, true]:
			inp.clear()
			sim.reset(Vector3(0, 1, 14.0), F, 6.0)
			var done := false
			var gone := -1.0
			top[lock] = -9.0
			jump[lock] = 0.0
			for i in 260:
				sim.push_rest = 99.0
				if sim.state == RIDE and sim.grounded and sim._contact_prev:
					gone = -1.0
				else:
					gone = 0.0 if gone < 0.0 else gone + DT
				if not done:
					inp.pop = sim.time > 0.1
					if gone >= d - 1e-6:
						done = true
						inp.pop = false
						inp.lock = lock
				sim.tick(inp, DT)
				sim.events.clear()
				if done:
					top[lock] = maxf(top[lock], sim.pos.y - 1.0)
					jump[lock] = maxf(jump[lock], sim.pop_v)
				if sim.state != RIDE and sim.state != AIR:
					break
		info["%.3f s late: without LOCK, with (m over the edge)" % d] = [snappedf(top[false], 0.01), snappedf(top[true], 0.01)]
		check(top[true] <= top[false] + 0.10, "let go %.3f s late: %.2f m over the edge with LOCK held, %.2f without" % [d, top[true], top[false]])


## A tap of POP on a bank with LOCK held got the legs of a whole jump (0.34 m without LOCK, 0.92 with).
func test_lock_on_a_bank_is_no_bigger_jump() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -200, -60, 200, 60, -3.0)
	var angs := [38.0, 45.0, 50.0]
	var ups := [0.42, 0.54]
	for i in angs.size():
		for j in ups.size():
			var x0 := 30.0 * i + 10.0 * j - 60.0
			var tn := tan(deg_to_rad(angs[i]))
			k.quad("concrete", Vector3(x0, -3.0, 40), Vector3(x0 + 8.0, -3.0 + 8.0 * tn, 40), Vector3(x0 + 8.0, -3.0 + 8.0 * tn, -40), Vector3(x0, -3.0, -40))
			k.rail("steel", PackedVector3Array([Vector3(x0 + 4.0 - 0.22, -3.0 + 4.0 * tn + ups[j], -0.9), Vector3(x0 + 4.0 - 0.22, -3.0 + 4.0 * tn + ups[j], -14.0)]), 0.025, false)
	var sim := await make_sim(k)
	var inp := SimInput.new()
	for i in angs.size():
		for j in ups.size():
			var x0 := 30.0 * i + 10.0 * j - 60.0
			var tn := tan(deg_to_rad(angs[i]))
			var top := {}
			for lock: bool in [false, true]:
				sim.reset(Vector3(x0 + 4.0, -3.0 + 4.0 * tn, 0.6), F, 6.0)
				top[lock] = 0.0
				var y0 := 999.0
				for q in 160:
					sim.push_rest = 99.0
					inp.clear()
					inp.pop = q * DT > 0.01 and q * DT < 0.03
					inp.lock = lock
					sim.tick(inp, DT)
					var end := false
					for e: Dictionary in sim.events:
						if e.e == "pop":
							y0 = sim.pos.y
						elif e.e in ["lock", "bail"] or e.e == "land" and y0 < 900.0:
							end = true
					sim.events.clear()
					if y0 < 900.0:
						top[lock] = maxf(top[lock], sim.pos.y - y0)
					if end:
						break
			info["bank %.0f, rail %.2f: without LOCK, with" % [angs[i], ups[j]]] = [snappedf(top[false], 0.01), snappedf(top[true], 0.01)]
			check(top[true] <= top[false] + 0.06, "bank of %.0f degrees, rail %.2f m up, a tap of POP: %.2f m with LOCK, %.2f without" % [angs[i], ups[j], top[true], top[false]])


## The lens kept the legs of the last jump through a cut: put back on the marker out of a jump, the picture began 0.31-0.36 m too low.
func test_a_cut_of_the_lens_forgets_the_jump() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	var sim := await make_sim(k)
	var at := {}
	for jump: bool in [false, true]:
		var cam := FilmerCam.new()
		cam.sim = sim
		holder.add_child(cam)
		sim.reset(Vector3(0, 0, 50), F, 6.0)
		cam.snap()
		var inp := SimInput.new()
		for i in 90:
			inp.pop = jump and i > 40 and i < 61
			for q in 2:
				sim.push_rest = 99.0
				sim.tick(inp, DT)
				sim.events.clear()
			cam.update(1.0 / 60.0, sim.pos + sim.snap_off, sim.up)
			if jump and sim.state == AIR and sim.air_t > 0.28:
				break
		inp.clear()
		sim.reset(Vector3(10, 0, 50), F, 6.0)
		cam.snap()
		var ys: Array = []
		for i in 12:
			for q in 2:
				sim.push_rest = 99.0
				sim.tick(inp, DT)
				sim.events.clear()
			cam.update(1.0 / 60.0, sim.pos + sim.snap_off, sim.up)
			ys.append(cam.eye.y - sim.pos.y)
		at[jump] = ys
	for i in 12:
		check(absf(float(at[true][i]) - float(at[false][i])) < 0.02, "picture %d after the cut: lens %.3f m over the deck out of a jump, %.3f out of rolling" % [i, at[true][i], at[false][i]])


## A pop that came by itself was told for the pops after it too, and a well timed kickflip out of the grind was paid as a late one (79 for 158).
func test_only_the_pop_that_came_by_itself_is_told_late() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -80, 60, 60)
	k.group = 1
	k.box("granite", Vector3(0.0, 0, -30), Vector3(0.8, 0.42, 4), true)
	k.group = 0
	var sim := await make_sim(k)
	sim.reset(Vector3(0.10, 0, 10.0), F, 6.0)
	var script := [[0.35, "pop", true], [0.60, "lock", true], [1.15, "pop", false], [1.60, "pop", true], [1.95, "pop", false], [1.96, "flip", true], [1.97, "lock", false], [2.06, "flip", false]]
	var inp := SimInput.new()
	var kk := 0
	var told := []
	for i in int(3.6 / DT):
		while kk < script.size() and script[kk][0] <= i * DT + 1e-6:
			inp.set(script[kk][1], script[kk][2])
			kk += 1
		sim.push_rest = 99.0
		sim.tick(inp, DT)
		for e: Dictionary in sim.events:
			if e.e == "air" and e.kind == "pop":
				told.append(e.late)
		sim.events.clear()
	check(told.size() >= 2 and told[0] == true, "the first pop came by itself: %s" % [told])
	check(told.size() >= 2 and told[1] == false, "the second, by hand, is told late: %s" % [told])


## A ceiling: the head met it with the board's speed (body and legs), and the body was thrown down faster than it had come up.
func test_a_head_under_something_low() -> void:
	for H: float in [1.80, 1.90, 2.05, 2.20, 2.30]:
		var k := TestKit.new(holder)
		k.plane("concrete", -30, -60, 30, 60)
		k.plane("brick", -4, -40, 4, 6, H)
		var sim := await make_sim(k)
		for sp: float in [3.5, 5.5, 7.0]:
			var inp := SimInput.new()
			sim.reset(Vector3(0, 0, 9.0), F, sp)
			var popped := false
			var gain := 0.0
			var stumble := ""
			var top := 0.0
			for i in 400:
				sim.push_rest = 99.0
				inp.clear()
				var until: float = sim.pos.z - 4.0
				inp.pop = not popped and until < 40 * DT * sp and until > 0.0
				if until <= 0.0:
					popped = true
				var b0 := sim.body_vel().y
				var st: int = sim.state
				sim.tick(inp, DT)
				var end := false
				for e: Dictionary in sim.events:
					if e.e == "stumble":
						stumble = String(e.get("why", "?"))
					elif e.e in ["land", "bail"] and popped:
						end = true
				sim.events.clear()
				if st == AIR and sim.state == AIR:
					top = maxf(top, sim.pos.y)
					var b1 := sim.body_vel().y
					if b1 < b0 - G * DT - 0.2:
						gain = maxf(gain, 0.5 * (b1 * b1 - b0 * b0))
				if end:
					break
			info["%.2f m, %.1f m/s: up, gained" % [H, sp]] = [snappedf(top, 0.01), snappedf(gain, 0.01)]
			check(gain <= 0.05, "ceiling at %.2f m, %.1f m/s: thrown down faster than he came up (%.2f J/kg)" % [H, sp, gain])
			check(stumble == "" or sp < 5.0 or H < 1.85, "ceiling at %.2f m, %.1f m/s: %s" % [H, sp, stumble])
		for c in holder.get_children():
			c.queue_free()
		await tree.physics_frame
		await tree.physics_frame


## What the practice page, the sound and the rumble are told of a pop is what is left of it (they were told 100 % of one that lifts 0.01 m).
func test_a_faded_pop_says_so() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -30, -90, 30, 60)
	k.box("concrete", Vector3(-4, 0, 10), Vector3(4, 2.0, 40), false)
	var sim := await make_sim(k)
	var inp := SimInput.new()
	var rows := {}
	for d: float in [-0.05, 0.04, 0.07, 0.10, 0.12]:
		inp.clear()
		sim.reset(Vector3(0, 2, 14.0), F, 6.0)
		var done := false
		var gone := -1.0
		var pow := -1.0
		var rise := 0.0
		for i in 260:
			sim.push_rest = 99.0
			if sim.state == RIDE and sim.grounded and sim._contact_prev:
				gone = -1.0
			else:
				gone = 0.0 if gone < 0.0 else gone + DT
			if not done:
				inp.pop = sim.time > 0.1
				if d < 0.0 and (sim.pos.z - SkaterSim.AXLE - 10.0) / 6.0 <= -d or d >= 0.0 and gone >= d - 1e-6:
					done = true
					inp.pop = false
			sim.tick(inp, DT)
			for e: Dictionary in sim.events:
				if e.e == "pop":
					pow = e.pow
			sim.events.clear()
			if pow >= 0.0:
				rise = maxf(rise, sim.pos.y - 2.0)
		rows[d] = [snappedf(pow, 0.01), snappedf(rise, 0.01)]
		check(pow >= 0.0 or d > 0.11, "let go %.2f s after the edge: no pop" % d)
		if d < 0.0:
			check(pow > 0.95, "a whole pop in time is told as %.2f" % pow)
		elif rise < 0.15:
			check(pow <= 0.10, "a pop that rose %.2f m is told as %.2f" % [rise, pow])
		elif rise < 0.5:
			check(pow <= 0.5, "a pop that rose %.2f m is told as %.2f" % [rise, pow])
	info["late by: told, rose"] = rows


## Shoulders wound up before an edge stayed wound through the air and did half the work of the next pop (365 degrees for 255 and a fall).
func test_what_is_wound_up_runs_out_in_the_air() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -40, -80, 40, 60)
	k.box("concrete", Vector3(-4, 0, 2), Vector3(4, 0.40, 40), false)
	var sim := await make_sim(k)
	var inp := SimInput.new()
	sim.reset(Vector3(0, 0.40, 8.0), F, 5.0)
	var was_air := false
	var seen := 0.0
	for i in 300:
		sim.push_rest = 99.0
		inp.clear()
		inp.pop = i > 2
		inp.left = sim.state == RIDE and not was_air and i > 2
		was_air = was_air or sim.state == AIR
		if not was_air:
			seen = maxf(seen, absf(sim.wound))
		sim.tick(inp, DT)
		var landed := false
		for e: Dictionary in sim.events:
			landed = landed or e.e == "land"
		sim.events.clear()
		if landed:
			break
	check(seen > 0.95, "wound up before the edge: %.2f" % seen)
	check(absf(sim.wound) < 0.05, "still wound up (%.2f) when he came down, with TURN let go of in the air" % absf(sim.wound))
	# and a fall leaves nothing wound up
	sim.reset(Vector3(0, 0, -10.0), F, 5.0)
	inp.clear()
	for i in 60:
		inp.pop = true
		inp.left = true
		sim.tick(inp, DT)
		sim.events.clear()
	check(absf(sim.wound) > 0.9, "wound up on the flat: %.2f" % absf(sim.wound))
	sim._bail("a test")
	check(sim.wound == 0.0 and sim.wind_t == 0.0, "wound up (%.2f, %.3f s) in a fall" % [sim.wound, sim.wind_t])


## LOCK held close beside a rail: the push to the side brought the board against the rail before it was over it (96 of 700 missed; 55 before).
func test_lock_beside_a_rail_goes_over_it() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -60, 90, 60)
	var hs := [0.32, 0.38, 0.44, 0.50, 0.53, 0.56, 0.59, 0.62]
	for i in hs.size():
		k.rail("steel", PackedVector3Array([Vector3(-70.0 + 18.0 * i, hs[i] - 0.025, 30), Vector3(-70.0 + 18.0 * i, hs[i] - 0.025, -40)]), 0.025)
	var sim := await make_sim(k)
	var inp := SimInput.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var locked := 0
	var bumped := 0
	for q in 500:
		var hi: int = rng.randi() % hs.size()
		var beside := rng.randf_range(0.16, 0.26)
		var ang := deg_to_rad(rng.randf_range(0.0, 2.0))
		var load_n: int = [1, 3, 6, 9, 12, 16, 22, 30, 40][rng.randi() % 9]
		var sp := rng.randf_range(2.5, 7.5)
		inp.clear()
		var dir := Vector3(sin(ang), 0, -cos(ang))
		sim.reset(Vector3(-70.0 + 18.0 * hi - beside, 0, 10.0) - dir * sp * (8 + load_n) * DT, dir, sp)
		var end := ""
		var popped := false
		for i in 220:
			sim.push_rest = 99.0
			inp.pop = i >= 4 and i < 4 + load_n
			inp.lock = i >= 4 + load_n - 1
			# (it is 0.16 to 0.26 m to his right, and nobody is pulled to it: who wants it leans to it as he jumps)
			inp.x = 1.0 if i >= 4 + load_n + 2 else 0.0
			sim.tick(inp, DT)
			for e: Dictionary in sim.events:
				if e.e in ["lock", "land", "bail"] and end == "":
					end = e.e
				elif e.e == "bump" and e.speed > 0.5:
					bumped += 1
			sim.events.clear()
			popped = popped or sim.state == AIR
			if end != "" or popped and sim.state == RIDE:
				break
		locked += int(end == "lock")
	info["locked of 500, bumps"] = [locked, bumped]
	check(locked >= 460, "close beside a rail with LOCK held: %d of 500 locked (460)" % locked)


## Down on a bar without LOCK: whether he stays on the board was judged by the board's speed with the legs in it: 123 of 240 fell, 65 before.
func test_hung_up_is_judged_by_his_body() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	var hs := [0.25, 0.35, 0.45, 0.55]
	for i in hs.size():
		k.rail("steel", PackedVector3Array([Vector3(20.0 * i, hs[i], 0.0), Vector3(20.0 * i, hs[i], -12.0)]), 0.03)
	var sim := await make_sim(k)
	var inp := SimInput.new()
	var falls := 0
	var n := 0
	for i in hs.size():
		for hold: float in [0.02, 0.06, 0.10, 0.16, 0.40]:
			for q in 6:
				for x: float in [0.0, 0.04]:
					sim.reset(Vector3(20.0 * i + x, 0, 0.55 + 0.15 * q + 4.0 * (0.075 + hold)), F, 4.0)
					n += 1
					var air := 0
					for j in 300:
						var t := j * DT
						inp.clear()
						inp.pop = t > 0.05 and t < 0.05 + hold
						sim.push_rest = 99.0
						sim.tick(inp, DT)
						for e: Dictionary in sim.events:
							if e.e == "bail" and String(e.why).begins_with("Hung up"):
								falls += 1
						sim.events.clear()
						if sim.state == AIR:
							air += 1
						elif air > 0:
							break
	info["falls 'Hung up' of %d" % n] = falls
	check(falls <= 65, "down on a bar without LOCK: %d of %d fell (65, as before the legs)" % [falls, n])
	check(falls >= 15, "nobody hangs up any more: %d of %d" % [falls, n])


## A wall takes the jump as it is: what the legs had still to bring the board up was lost there (a ride 0.92 m high for 1.25).
func test_a_wall_ride_is_as_high_as_it_was() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("concrete", Vector3(4.0, 0, -50), Vector3(5.0, 6.0, 50), false)
	var sim := await make_sim(k)
	var inp := SimInput.new()
	for ang: float in [20.0, 35.0]:
		var a := deg_to_rad(ang)
		var dir := Vector3(sin(a), 0, -cos(a))
		var best := 0.0
		var long := 0.0
		for q in 24:
			var v := 6.0
			var hold := 0.30
			sim.reset(Vector3(4.0, 0, 0) - dir * (0.4 + 0.1 * q) - dir * v * 0.6, dir, v)
			var pop := -1.0
			var on := 0.0
			var top := 0.0
			for j in 480:
				var t := j * DT
				sim.push_rest = 99.0
				inp.clear()
				inp.pop = t > 0.6 - hold and t < 0.6
				inp.lock = pop >= 0.0 and t - pop >= 0.03
				sim.tick(inp, DT)
				var end := false
				for e: Dictionary in sim.events:
					if e.e == "pop" and pop < 0.0:
						pop = t
					elif e.e == "bail" or e.e == "land" and pop >= 0.0:
						end = true
				sim.events.clear()
				if sim.state == SkaterSim.S.WALL:
					top = maxf(top, sim.pos.y)
					on += DT
				if end:
					break
			best = maxf(best, top)
			long = maxf(long, on)
		info["%.0f degrees: highest, longest" % ang] = [snappedf(best, 0.01), snappedf(long, 0.01)]
		check(best >= 1.18, "wall at %.0f degrees, a whole jump: the highest ride %.2f m (1.25 before the legs)" % [ang, best])
		check(best <= 1.32, "wall at %.0f degrees: the highest ride %.2f m, more than the jump has" % [ang, best])


## Shoulders wound up make up for a flight that is shorter than a stone's. Off kickers nothing is shorter, and 720s and 900s came of it.
func test_the_wind_up_is_for_the_flight_that_was_shortened() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -200, -190, 200, 60)
	var degs := [20.0, 26.0, 34.0]
	var hs := [1.0, 1.2, 1.2]
	for j in 3:
		k.bank("concrete", Vector3(-80 + 40 * j, 0, 10.0 + hs[j] / tan(deg_to_rad(degs[j]))), F, 8.0, hs[j], degs[j], 0.0)
	var sim := await make_sim(k)
	var inp := SimInput.new()
	for j in 3:
		var at := Vector3(-80 + 40 * j, 0, 10.0 + hs[j] / tan(deg_to_rad(degs[j])) + 5.4)
		sim.reset(at, F, 9.0)
		inp.clear()
		var te := -1.0
		for i in 480:
			sim.push_rest = 99.0
			sim.tick(inp, DT)
			sim.events.clear()
			if sim.pos.z < 11.5 and not sim.grounded:
				te = sim.time
				break
		var got := {}
		for on: float in [0.0, -0.30]:
			sim.reset(at, F, 9.0)
			var most := 0.0
			var pop := te - 0.05
			for i in int((te + 2.8) / DT):
				var t := i * DT
				sim.push_rest = 99.0
				inp.clear()
				inp.pop = t > pop - 0.40 and t <= pop
				inp.right = t > pop + on
				sim.tick(inp, DT)
				if sim.state == AIR:
					most = maxf(most, absf(sim.spin_v))
				var end := false
				for e: Dictionary in sim.events:
					end = end or e.e in ["land", "bail"]
				sim.events.clear()
				if end and t > pop + 0.1:
					break
			got[on] = most
		info["kicker %.0f: degrees a second, not wound and wound" % degs[j]] = [roundf(got[0.0]), roundf(got[-0.30])]
		check(got[-0.30] <= got[0.0] * 1.06, "kicker of %.0f degrees: %.0f degrees a second wound up, %.0f not" % [degs[j], got[-0.30], got[0.0]])


## Off a kerb of a hand's height the tail has the road under it: a pop let go a little after it is a pop (rises under 0.1 m for 9 of 60 hands).
func test_a_pop_just_after_a_kerb_is_a_pop() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -200, -190, 200, 60)
	var hs := [0.06, 0.10, 0.15, 0.22]
	for j in hs.size():
		k.box("concrete", Vector3(-4 + 20 * j, 0, 10), Vector3(4 + 20 * j, hs[j], 40), false)
	var sim := await make_sim(k)
	var inp := SimInput.new()
	for j in hs.size():
		for v: float in [3.5, 6.0]:
			var at := Vector3(20 * j, hs[j], 10.0 + v * 0.9)
			# the first tick without a wheel on anything
			sim.reset(at, F, v)
			inp.clear()
			var k0 := -1
			for i in 480:
				sim.push_rest = 99.0
				sim.tick(inp, DT)
				sim.events.clear()
				if sim.pos.z < 10.4 and not sim.grounded:
					k0 = i
					break
			if k0 < 0:
				continue        # (so low that his legs keep the wheels on the ground)
			var line := ""
			var least := 9.0
			for n in range(-4, 18):
				sim.reset(at, F, v)
				var y := 0.0
				var pop := false
				var rise := 0.0
				for i in k0 + n + 160:
					sim.push_rest = 99.0
					inp.clear()
					inp.pop = i >= k0 + n - 54 and i < k0 + n
					sim.tick(inp, DT)
					for e: Dictionary in sim.events:
						if e.e == "pop" and not pop:
							pop = true
							y = sim.pos.y
					sim.events.clear()
					if pop:
						rise = maxf(rise, sim.pos.y - y)
				least = minf(least, rise)
				line += " %+d:%.2f" % [n, rise]
			info["kerb %.2f, %.1f m/s" % [hs[j], v]] = line
			check(least >= 0.40, "kerb %.2f m, %.1f m/s: a whole pop rises %.2f m at one of the releases:%s" % [hs[j], v, least, line])


## A quick tap begun just before an edge was worth less than one begun after it (mean rise 0.09 m, 33 of 40 under 0.25).
func test_a_tap_about_an_edge() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -200, -190, 200, 60)
	k.box("concrete", Vector3(-4, 0, 10), Vector3(4, 1.0, 40), false)
	var sim := await make_sim(k)
	var inp := SimInput.new()
	var low := []
	for sp: float in [4.0, 6.0]:
		for press: float in [-0.14, -0.11, -0.08, -0.05, -0.03, -0.01, 0.01, 0.03, 0.05]:
			for hold: float in [0.07, 0.12, 0.18]:
				sim.reset(Vector3(0, 1.0, 10.0 + sp * 0.9), F, sp)
				var te := 0.9 - SkaterSim.AXLE / sp            # (the front wheels leave first; the last ones a wheelbase later)
				var y := 0.0
				var pop := false
				var rise := 0.0
				for i in 300:
					var t := i * DT - te - 2.0 * SkaterSim.AXLE / sp
					sim.push_rest = 99.0
					inp.clear()
					inp.pop = t >= press and t < press + hold
					sim.tick(inp, DT)
					for e: Dictionary in sim.events:
						if e.e == "pop" and not pop:
							pop = true
							y = sim.pos.y
					sim.events.clear()
					if pop:
						rise = maxf(rise, sim.pos.y - y)
				if rise < 0.25:
					low.append("%.0f m/s, pressed %+.2f s, held %.2f: %.2f m" % [sp, press, hold, rise])
	check(low.size() <= 3, "taps about an edge that lift him under 0.25 m: %d of 54: %s" % [low.size(), low.slice(0, 8)])


## LOCK tapped while pushing cut the way back of the foot short and the next push came at once: 7 m/s 1.9 s sooner, for nothing.
func test_nothing_makes_pushing_quicker() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -390, 60, 60)
	var sim := await make_sim(k)
	var inp := SimInput.new()
	var when := func(T: float, first: float, key: String) -> float:
		sim.reset(Vector3(0, 0, 50), F, 0.0)
		for i in int(9.0 / DT):
			var t := i * DT
			inp.clear()
			inp.push = true
			if T > 0.0 and t >= first:
				inp.set(key, fmod(t - first, T) < 0.06)
			sim.tick(inp, DT)
			sim.events.clear()
			if sim.vel.length() >= 7.0:
				return sim.time
		return 99.0
	var plain: float = when.call(0.0, 0.0, "lock")
	var best := 99.0
	var how := ""
	for j in 12:
		for first: float in [0.30, 0.42, 0.54, 0.66]:
			var t: float = when.call(0.42 + 0.06 * j, first, "lock")
			if t < best:
				best = t
				how = "every %.2f s from %.2f s" % [0.42 + 0.06 * j, first]
	info["7 m/s after: plain, LOCK tapped at best"] = [snappedf(plain, 0.01), snappedf(best, 0.01), how]
	check(best >= plain - 0.06, "PUSH held: 7 m/s after %.2f s; with LOCK tapped %s after %.2f s" % [plain, how, best])


## A beam across the way: his head is where his body is, not a man's height over a board that his legs have pulled up (falls 3 to 35 cm over it).
func test_a_beam_over_his_head() -> void:
	var hs := [1.90, 2.00, 2.10, 2.20]
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	for i in hs.size():
		k.box("concrete", Vector3(-40.0 + i * 10.0, hs[i], -2.0), Vector3(-32.0 + i * 10.0, hs[i] + 1.0, 0), false)
		k.plane("concrete", -40.0 + i * 10.0, -2.0, -32.0 + i * 10.0, 0, hs[i])
	var sim := await make_sim(k)
	var inp := SimInput.new()
	var unfair := 0
	var tries := 0
	var fair := 0
	var said := []
	for sp: float in [4.0, 5.5, 7.0]:
		for i in hs.size():
			for d: float in [0.3, 0.6, 0.9, 1.2, 1.5, 1.8, 2.1]:
				for hold: float in [0.10, 0.36]:
					tries += 1
					inp.clear()
					sim.reset(Vector3(-36.0 + i * 10.0, 0, d + sp * (0.075 + hold)), F, sp)
					var head := 0.0
					var air := 0
					var hit := ""
					for q in 240:
						var t := q * DT
						sim.push_rest = 99.0
						inp.pop = t > 0.05 and t < 0.05 + hold
						var st: int = sim.state
						var z := sim.pos.z
						var y := sim.pos.y + 1.43 - sim.legs()
						sim.tick(inp, DT)
						for e: Dictionary in sim.events:
							if e.e in ["bail", "stumble"]:
								hit = String(e.get("why", ""))
						sim.events.clear()
						if st == AIR:
							air += 1
							if z < 0.35 and z > -2.3:
								head = maxf(head, y)
						if air > 0 and sim.state != AIR:
							break
					if hit.begins_with("Hit") or hit.begins_with("Knocked"):
						if head < float(hs[i]) - 0.04:
							unfair += 1
							said.append("beam %.2f, %.1f m/s, off %.1f m before it, held %.2f: %s, his head at most at %.2f" % [hs[i], sp, d, hold, hit, head])
						else:
							fair += 1
	info["jumps at beams, heads that met one, falls and stumbles under one that his head is under"] = [tries, fair, unfair]
	check(unfair == 0, "%d of %d: %s" % [unfair, tries, said.slice(0, 6)])


## The face of something low clipped on the way down: the board is lifted over it, and he is not thrown up by his own legs (8 of 27, by up to 3.45 m/s).
func test_a_clip_lifts_the_board_and_not_him() -> void:
	var hs := [0.28, 0.40, 0.52, 0.64]
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -80, 80, 80)
	for i in hs.size():
		k.box("concrete", Vector3(-45.0 + i * 16.0, 0, -14), Vector3(-35.0 + i * 16.0, hs[i], 0), false)
	var sim := await make_sim(k)
	var inp := SimInput.new()
	var n := 0
	var thrown := 0
	var most := 0.0
	for i in hs.size():
		for deg: float in [0.0, 35.0, 62.0]:
			for sp: float in [2.2, 3.5, 5.0, 7.0]:
				for hold: float in [0.06, 0.36]:
					var dir := Vector3(sin(deg_to_rad(deg)), 0, -cos(deg_to_rad(deg)))
					var d := 0.15
					while d < sp * 0.62:
						inp.clear()
						sim.reset(Vector3(-40.0 + i * 16.0 - dir.x * d, 0, d * cos(deg_to_rad(deg))) - dir * sp * (0.075 + hold), dir, sp)
						var b0 := 0.0
						var was := 0
						var air := 0
						for q in 192:
							var t := q * DT
							sim.push_rest = 99.0
							inp.pop = t > 0.05 and t < 0.05 + hold
							sim.tick(inp, DT)
							sim.events.clear()
							if sim.state == AIR:
								air += 1
								if sim.lifts > was and sim.takeoff_kind == "pop":
									n += 1
									# (stopped from coming down is not thrown up)
									var dv: float = sim.body_vel().y - maxf(b0, 0.0)
									most = maxf(most, dv)
									thrown += int(dv > 0.3)
								was = sim.lifts
								b0 = sim.body_vel().y
							elif air > 0:
								break
						d += 0.07
	info["lifts, of them throw him up by more than 0.3 m/s, most"] = [n, thrown, snappedf(most, 0.01)]
	check(n > 5 and thrown == 0, "%d of %d lifts throw him up (most %.2f m/s)" % [thrown, n, most])


## Out of a stall it is a jump like any other: 0.33 m took 0.525 s, as long as a stone takes (0.32 m off a bar takes 0.41 s).
func test_a_pop_out_of_a_stall_is_a_jump() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.quarter("smooth", Vector3(0, 0, -8), F, 12.0, 1.8, 84.0, 3.0)
	var sim := await make_sim(k)
	var inp := SimInput.new()
	for hold: float in [0.02, 0.36]:
		inp.clear()
		sim.reset(Vector3(0, 0, -2), F, 6.8)
		var t0 := -1.0
		var y0 := 0.0
		var top := 0.0
		var back := -1.0
		var told := 0.0
		for q in 600:
			var t := q * DT
			sim.push_rest = 99.0
			inp.lock = t > 0.45
			inp.pop = t > 2.0 and t < 2.0 + hold
			inp.x = clampf(-sim.bal * 2.0 - sim.bal_v, -1.0, 1.0) if sim.state == GRIND else 0.0
			sim.tick(inp, DT)
			for e: Dictionary in sim.events:
				if e.e == "pop":
					told = e.v
					if t > 1.9:
						t0 = t
						y0 = sim.pos.y
			sim.events.clear()
			if t0 >= 0.0:
				top = maxf(top, sim.pos.y - y0)
				if back < 0.0 and t > t0 + 0.05 and (sim.pos.y <= y0 or sim.state != AIR):
					back = t - t0
					break
		var stone := 2.0 * sqrt(2.0 * maxf(top, 0.001) / G)
		info["held %.2f: told, up, back after, share of a stone's" % hold] = [snappedf(told, 0.01), snappedf(top, 0.001), snappedf(back, 0.001), snappedf(back / stone, 0.01)]
		check(t0 >= 0.0 and back > 0.0 and back / stone < 0.90, "held %.2f: %.3f m up takes %.3f s, %.2f of a stone's time" % [hold, top, back, back / stone])


## Where nobody can stand (60 to 62.6 degrees) legs add no more than elsewhere on a wall (0.46 m for a whole jump, 0.20 before the law changed).
func test_a_pop_on_a_wall_gives_little() -> void:
	for deg: float in [58.0, 61.0, 62.0]:
		var k := TestKit.new(holder)
		k.bank("concrete", Vector3(0, 0, 0), F, 60, 8.0, deg)
		var sim := await make_sim(k)
		var inp := SimInput.new()
		for hold: float in [0.02, 0.36]:
			inp.clear()
			# along the slope, half way up it
			var n := Vector3(0, cos(deg_to_rad(deg)), sin(deg_to_rad(deg)))
			var p := Vector3(-20, 4.0, -4.0 / tan(deg_to_rad(deg)))
			sim.reset(p + n * 0.02, Vector3(1, 0, 0), 4.0)
			sim.up = n
			sim.pos = p
			var top := 0.0
			var got := false
			for q in 130:
				var t := q * DT
				sim.push_rest = 99.0
				inp.pop = t < hold
				sim.tick(inp, DT)
				for e: Dictionary in sim.events:
					got = got or e.e == "pop"
				sim.events.clear()
				if sim.state == AIR and got:
					top = maxf(top, sim.pos.y - p.y)
				elif got:
					break
			info["%d degrees, held %.2f: up at most" % [deg, hold]] = snappedf(top, 0.01)
			check(deg < 60.0 or top < 0.30, "%d degrees, held %.2f: %.2f m up" % [deg, hold, top])


## A tap off a kerb is a tap to the end: pressed after the edge with the street already near it was thrown away on a pop that had faded (90 of 332
## under 0.30 m over the street, 32 after the first mend: 0.21 to 0.28 m at +70 to +110 ms). What comes that late is kept for the touchdown.
func test_a_tap_off_a_kerb_is_kept() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -200, -190, 200, 60)
	var hs := [0.06, 0.10, 0.15, 0.20, 0.30, 0.45]
	for j in hs.size():
		k.box("concrete", Vector3(-4 + 20 * j, 0, 10), Vector3(4 + 20 * j, hs[j], 40), false)
	var sim := await make_sim(k)
	var inp := SimInput.new()
	var low := []
	var n := 0
	for j in hs.size():
		for v: float in [3.5, 6.0]:
			var at := Vector3(20 * j, hs[j], 10.0 + v * 0.9)
			sim.reset(at, F, v)
			inp.clear()
			var k0 := -1
			for i in 480:
				sim.push_rest = 99.0
				sim.tick(inp, DT)
				sim.events.clear()
				if sim.pos.z < 10.4 and not sim.grounded:
					k0 = i
					break
			if k0 < 0:
				continue
			for hold: float in [0.05, 0.10]:
				for d in range(-8, 15, 2):
					sim.reset(at, F, v)
					var pops := 0
					var top := 0.0
					for i in k0 + d + 220:
						sim.push_rest = 99.0
						inp.clear()
						inp.pop = i >= k0 + d and i < k0 + d + int(hold / DT)
						sim.tick(inp, DT)
						for e: Dictionary in sim.events:
							if e.e == "pop":
								pops += 1
						sim.events.clear()
						if i > k0 + d:
							top = maxf(top, sim.pos.y)
					n += 1
					if top < 0.30 and pops > 0:
						low.append("kerb %.2f, %.1f m/s, held %.2f, pressed %+.0f ms: %.2f m over the street" % [hs[j], v, hold, d * DT * 1000.0, top])
	info["taps, of them under 0.30 m over the street"] = [n, low.size()]
	check(low.is_empty(), "%d of %d taps off kerbs lift him under 0.30 m over the street: %s" % [low.size(), n, low.slice(0, 6)])


## A hand is a moment late: the back wheels leave the edge a wheelbase after the front ones, and up to 0.04 s after that a pop is a whole one, with LOCK and
## without (0.04 s late a whole load was worth 3.09 m/s of 4.2 and a rail 0.25 m over the deck was out of its reach).
func test_a_pop_a_moment_late_is_whole() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -190, 60, 60)
	k.box("concrete", Vector3(-4, 0, 10), Vector3(4, 1.5, 40), false)
	k.rail("steel", PackedVector3Array([Vector3(0.0, 1.90, 8.6), Vector3(0.0, 1.90, -14)]), 0.025)
	k.box("concrete", Vector3(16, 0, 10), Vector3(24, 1.5, 40), false)
	var sim := await make_sim(k)
	var inp := SimInput.new()
	for v: float in [4.0, 6.0]:
		var whole := {}
		var when := {}
		for late: float in [-0.02, 0.0, 0.017, 0.033, 0.10]:
			sim.reset(Vector3(20, 1.5, 10.0 + v * 0.8), F, v)
			var gone := -1.0
			var top := 0.0
			var done := false
			when[late] = -1.0
			for i in 300:
				sim.push_rest = 99.0
				inp.clear()
				if sim.state == RIDE and sim.grounded and sim._contact_prev:
					gone = -1.0
				else:
					gone = 0.0 if gone < 0.0 else gone + DT
				if sim.pos.z < 10.0 + v * 0.035 and late < 0.0:
					done = true
				if gone >= late - 1e-6 and gone >= 0.0 and late >= 0.0:
					done = true
				inp.pop = sim.time > 0.1 and not done
				sim.tick(inp, DT)
				for e: Dictionary in sim.events:
					if e.e == "pop" and when[late] < 0.0: when[late] = maxf(gone, 0.0)
				sim.events.clear()
				top = maxf(top, sim.pos.y - 1.5)
			whole[late] = top
		info["%.0f m/s: rise over the deck by how late" % v] = whole
		check(whole[0.033] >= whole[0.0] * 0.93, "%.0f m/s: let go 0.033 s late it goes up %.2f m, at the edge %.2f" % [v, whole[0.033], whole[0.0]])
		# (until Nov 27 POP still held 0.10 s past the edge had to be worth little: "late pops fade", because a whole jump begun in the air is what Ryan
		# saw as floating. POP held over the edge of a drop is a jump AT the edge now (t59: at the edge of a step it was nothing, without a word, or
		# a tap): no jump begins any later than it did, which is what is asked)
		check(when[0.10] >= 0.0 and when[0.10] <= 0.05, "%.0f m/s: POP held over the edge jumped %.3f s after it" % [v, when[0.10]])
		# pressed after the edge there is little left of it, as ever
		sim.reset(Vector3(20, 1.5, 10.0 + v * 0.8), F, v)
		var off := -1.0
		var high := 0.0
		for i in 300:
			sim.push_rest = 99.0
			inp.clear()
			if sim.state == RIDE and sim.grounded and sim._contact_prev:
				off = -1.0
			else:
				off = 0.0 if off < 0.0 else off + DT
			inp.pop = off >= 0.07 and off < 0.20
			sim.tick(inp, DT)
			sim.events.clear()
			high = maxf(high, sim.pos.y - 1.5)
		check(high <= whole[0.0] * 0.5, "%.0f m/s: pressed 0.07 s after the edge it goes up %.2f m of %.2f" % [v, high, whole[0.0]])


## Legs that go off in the air (a bar met, an edge clipped) do not take his body with them in a tick: what lies between it and the board goes out of
## it as knees give (the drawn hips left their way by 0.20 m in one picture, what the lens looks at by 0.23).
func test_legs_that_go_off_do_not_move_him() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	var hs := [0.25, 0.35, 0.45, 0.55]
	for i in hs.size():
		k.rail("steel", PackedVector3Array([Vector3(20.0 * i, hs[i], 0.0), Vector3(20.0 * i, hs[i], -12.0)]), 0.03)
		k.box("concrete", Vector3(20.0 * i - 5.0, 0, -44), Vector3(20.0 * i + 5.0, hs[i] + 0.06, -30), false)
	var sim := await make_sim(k)
	var inp := SimInput.new()
	var n := 0
	var worst := 0.0
	var where := ""
	for i in hs.size():
		for z0: float in [0.0, -30.0]:
			for hold: float in [0.02, 0.10, 0.40]:
				for q in 8:
					sim.reset(Vector3(20.0 * i, 0, z0 + 0.35 + 0.15 * q + 4.0 * (0.075 + hold)), F, 4.0)
					var air := 0
					var was := 0.0
					var y0 := 0.0
					var v0 := 0.0
					for j in 260:
						var t := j * DT
						inp.clear()
						inp.pop = t > 0.05 and t < 0.05 + hold
						sim.push_rest = 99.0
						sim.tick(inp, DT)
						sim.events.clear()
						if sim.state != AIR:
							if air > 0:
								break
							continue
						air += 1
						var y := sim.pos.y + sim.snap_off.y - sim.legs_at(1.0)
						if air > 2:
							var v := (y - y0) / DT
							# (what a body does in a tick beyond falling: more than 3.2 m/s of change is no blow of these)
							if was > 0.03 and sim.legs_t < 0.0:
								n += 1
								var off := absf(y - y0 - v0 * DT)
								if off > worst:
									worst = off
									where = "bar/box %d z %.0f held %.2f q %d tick %d: was %.2f" % [i, z0, hold, q, j, was]
							v0 = v
						else:
							v0 = sim.body_vel().y
						y0 = y
						was = sim.legs() if sim.legs_t >= 0.0 else 0.0
	info["touches, worst move in a tick (m)"] = [n, snappedf(worst, 0.001), where]
	check(n >= 10, "only %d touches" % n)
	check(worst < 0.035, "his body moves %.3f m in a tick when the legs go off (%s)" % [worst, where])
