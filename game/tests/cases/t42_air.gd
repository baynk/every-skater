extends TestCase
## Time in the air. Ryan: "And he also seems to float in the air a little bit too long at times as well."
##
## Measured before anything was changed (game/tests/air_times.gd, tools/measure/ollies.py, rounds/01/air/):
## - tracked skaters (six jumps filmed from a fixed camera): the board goes up 0.32 to 0.72 m and is down again 0.44 to 0.54 s after the
##   pop, the four plain ollies after 0.61 to 0.79 of the time of a stone thrown as high. The difference is legs: hips rise only 0.19 to
##   0.32 m, and fall as anything falls; the board is brought up under them.
## - ours: the board went up as a stone does, 0.88 m in 0.85 s, and the whole body with it.
## - a pop pressed after the edge started a whole new jump in the air (up to 0.46 s longer than the jump it was meant to be);
## - knees drawn up over one step after another carried him up a whole flight of stairs.

const F := Vector3(0, 0, -1)
const DT := 1.0 / 120.0
const G := 9.81


func _flat() -> TestKit:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	return k


## One jump: POP held for `hold` seconds at `v` m/s. What the board and the body under it did.
func _jump(sim: SkaterSim, at: Vector3, v: float, hold: float, secs := 2.4) -> Dictionary:
	sim.reset(at, F, v)
	var inp := SimInput.new()
	var r := {"t": 0.0, "top": -9.0, "t_top": 0.0, "y0": 0.0, "y1": 0.0, "n": 0, "g_lo": 99.0, "g_hi": -99.0, "step": 0.0, "said": -1.0, "impact": 0.0, "body": 0.0, "end": ""}
	var vb := 0.0
	var was_v := 0.0
	for i in int(secs / DT):
		var t := i * DT
		inp.pop = t > 0.05 and t < 0.05 + hold
		inp.y = 0.0
		sim.push_rest = 99.0
		was_v = sim.vel.y
		sim.tick(inp, DT)
		for e in sim.events:
			if e.e == "land":
				r.impact = e.impact
		sim.events.clear()
		if sim.state == SkaterSim.S.AIR:
			if r.n == 0:
				r.y0 = sim.takeoff_pos.y
				r.said = sim.land_t
			else:
				var g: float = (vb - (sim.vel.y - sim.legs_v())) / DT
				r.g_lo = minf(r.g_lo, g)
				r.g_hi = maxf(r.g_hi, g)
				r.step = maxf(r.step, absf(sim.vel.y - was_v) / DT)
			vb = sim.vel.y - sim.legs_v()
			r.n += 1
			r.t = r.n * DT
			r.body = maxf(r.body, sim.pos.y - sim.legs() - r.y0)
			if sim.pos.y > r.top:
				r.top = sim.pos.y
				r.t_top = r.t
		elif r.n > 0:
			r.y1 = sim.pos.y
			r.end = SkaterSim.S.keys()[sim.state]
			break
	return r


## The board is back when a tracked skater's is, from as high as it went.
func test_a_jump_takes_as_long_as_a_tracked_one() -> void:
	var sim := await make_sim(_flat())
	for hold: float in [0.02, 0.08, 0.14, 0.20, 0.40]:
		var r := _jump(sim, Vector3(0, 0, 30), 5.5, hold)
		var h: float = r.top - r.y0
		var stone := 2.0 * sqrt(2.0 * h / G)
		info["%.2f" % hold] = "%.2f m in %.2f s (a stone %.2f), top after %.2f s, body up %.2f m, impact %.1f" % [h, r.t, stone, r.t_top, r.body, r.impact]
		# (the tracked ones: 0.61 to 0.79 of the stone's time, flips and barrels up to 0.94)
		between(r.t / stone, 0.63, 0.82, "%.2f s held: %.2f of the time a stone takes to %.2f m" % [hold, r.t / stone, h])
		between(r.t_top / r.t, 0.38, 0.56, "%.2f s held: at the top after %.2f of it" % [hold, r.t_top / r.t])
		check(r.body > 0.14 and r.body < 0.50, "%.2f s held: his body went up %.2f m" % [hold, r.body])
		check(r.impact < 3.5, "%.2f s held: came down at %.1f m/s from his own jump" % [hold, r.impact])
		if hold > 0.35:
			check(h > 0.85, "the whole jump is only %.2f m" % h)
			check(r.t < 0.66, "the whole jump takes %.2f s" % r.t)
		if hold < 0.03:
			between(h, 0.28, 0.45, "the smallest jump")
			check(r.t < 0.47, "the smallest jump takes %.2f s" % r.t)


## Nothing holds his body up and nothing pulls it down: 9.81, every tick, whatever the legs do; and the legs do it without a jerk.
func test_his_body_falls_as_anything_falls() -> void:
	var k := _flat()
	k.box("concrete", Vector3(-4, 0, 10), Vector3(4, 2.0, 40), false)
	var sim := await make_sim(k)
	for at: Vector3 in [Vector3(20, 0, 30), Vector3(0, 2.0, 12.4)]:
		for hold: float in [0.02, 0.14, 0.40]:
			var r := _jump(sim, at, 5.5, hold)
			info["%.1f %.2f" % [at.y, hold]] = "%.2f s, %.2f to %.2f m/s2, legs at most %.0f m/s2" % [r.t, r.g_lo, r.g_hi, r.step]
			near(r.g_lo, G, 0.35, "%.1f m up, %.2f s held: least" % [at.y, hold])
			near(r.g_hi, G, 0.35, "%.1f m up, %.2f s held: most" % [at.y, hold])
			check(r.step < 45.0, "%.1f m up, %.2f s held: the board is thrown about at %.0f m/s2" % [at.y, hold, r.step])
			near(r.said, r.t, 0.035, "%.1f m up, %.2f s held: when he comes down was said %.2f s, it was %.2f" % [at.y, hold, r.said, r.t])
	# off the height: no longer than his body takes
	var d := _jump(sim, Vector3(0, 2.0, 12.4), 5.5, 0.40)
	check(absf(d.y0 - d.y1 - 2.0) < 0.1, "did not go off the edge (%.2f)" % (d.y0 - d.y1))
	check(d.t < 1.08, "two metres down took %.2f s" % d.t)
	check(d.impact < 7.2, "two metres down: %.1f m/s" % d.impact)


## Up onto something he lands with his knees bent, sooner than on the flat, and what he said about it is right.
func test_up_onto_a_ledge() -> void:
	var k := _flat()
	k.box("concrete", Vector3(-3, 0, -8), Vector3(3, 0.45, 8), false)
	var sim := await make_sim(k)
	var r := {}
	for z: float in [10.9, 11.2, 11.5]:
		r = _jump(sim, Vector3(0, 0, z), 5.5, 0.36)
		info["%.1f" % z] = "%s after %.2f s at %.2f, said %.2f, impact %.1f" % [r.end, r.t, r.y1, r.said, r.impact]
		check(r.end == "RIDE" and absf(r.y1 - 0.45) < 0.03, "from %.1f: %s at %.2f" % [z, r.end, r.y1])
		check(r.t < 0.60, "up onto 0.45 m took %.2f s" % r.t)


## What a ramp throws is thrown: legs do not shorten that.
func test_a_ramp_jump_is_what_the_ramp_makes_of_it() -> void:
	var k := _flat()
	k.bank("concrete", Vector3(0, 0, 0), F, 4.0, 1.1, 20.0, 0.3)
	var sim := await make_sim(k)
	var best := {}
	for z: float in [4.5, 4.8, 5.1, 5.4]:
		sim.reset(Vector3(0, 0, z), F, 8.0)
		var inp := SimInput.new()
		var r := {"n": 0, "top": -9.0, "y0": 0.0, "y1": 0.0, "vy": 0.0}
		for i in int(3.0 / DT):
			sim.push_rest = 99.0
			inp.pop = sim.state == SkaterSim.S.RIDE and sim.pos.z > -2.3 and i > 5
			sim.tick(inp, DT)
			sim.events.clear()
			if sim.state == SkaterSim.S.AIR:
				if r.n == 0:
					r.y0 = sim.pos.y
					r.vy = sim.vel.y
				r.n += 1
				r.top = maxf(r.top, sim.pos.y)
			elif r.n > 0:
				r.y1 = sim.pos.y
				break
		var stone: float = (r.vy + sqrt(maxf(0.0, r.vy * r.vy + 2.0 * G * (r.y0 - r.y1)))) / G
		info["%.1f" % z] = "left at %.1f m/s up, %.2f m high in %.2f s (a stone %.2f)" % [r.vy, r.top - r.y0, r.n * DT, stone]
		if best.is_empty() or r.top > best.top:
			best = r
			best["stone"] = stone
	check(best.top - best.y0 > 1.1, "off the ramp only %.2f m" % (best.top - best.y0))
	check(best.n * DT / best.stone > 0.93, "off the ramp %.2f of a stone's time" % (best.n * DT / best.stone))


## A pop pressed after the edge is what is left of the jump, and the later the less.
func test_a_late_pop_is_what_is_left_of_it() -> void:
	var k := _flat()
	k.box("concrete", Vector3(-4, 0, 10), Vector3(4, 1.0, 40), false)
	var sim := await make_sim(k)
	# (the last wheel leaves 0.03 s after his middle is over the edge)
	# POP held over the edge is a jump at the edge since Nov 27 (t59), however late it is let go: it was a faded one until then, or none. What is
	# asked of it is what was asked before (Ryan: he floats): no jump begins in the air, later than the last wheel has had the edge under it
	for late: float in [-0.03, 0.04, 0.08, 0.11]:
		var r := _off_the_edge(sim, func(_t: float, left: float) -> bool: return left > -late)
		info["held, let go at %.2f" % late] = "%.2f m over the edge, %.2f s from the edge to the ground" % [r.top, r.air]
		check(r.top > (0.80 if late < 0.0 else 0.60), "let go at %.2f: %.2f m" % [late, r.top])
		check(r.popped <= 0.03 + 0.045, "let go at %.2f: the jump began %.3f s after his middle was over the edge" % [late, r.popped])
	# pressed after the edge it is what is left of it, the later the less
	var tops: Array = []
	for late: float in [0.02, 0.05, 0.08, 0.11]:
		var r := _off_the_edge(sim, func(_t: float, left: float) -> bool: return left <= -late and left > -late - 0.10)
		tops.append(r.top)
		info["pressed at %.2f" % late] = "%.2f m over the edge, %.2f s from the edge to the ground" % [r.top, r.air]
	for i in 3:
		check(tops[i + 1] < tops[i] + 0.01, "later is not less: %s" % str(tops))
	check(tops[1] < 0.65, "0.02 s after the last wheel still %.2f m" % tops[1])
	check(tops[2] < 0.42, "0.05 s after it still %.2f m" % tops[2])
	check(tops[3] < 0.25, "0.08 s after it still %.2f m" % tops[3])


## Rolled off the edge of a box a metre high at 6 m/s; `pop` says whether POP is down (time, seconds until his middle is over the edge).
func _off_the_edge(sim: SkaterSim, pop: Callable) -> Dictionary:
	sim.reset(Vector3(0, 1.0, 13.0), F, 6.0)
	var inp := SimInput.new()
	var r := {"top": 0.0, "air": 0.0, "popped": -9.0}
	var n := 0
	for i in int(2.4 / DT):
		var t := i * DT
		sim.push_rest = 99.0
		var left: float = (sim.pos.z - 10.0) / 6.0
		inp.pop = t > 0.02 and pop.call(t, left)
		sim.tick(inp, DT)
		for e: Dictionary in sim.events:
			if e.e == "pop" and r.popped < -8.0:
				r.popped = -left
		sim.events.clear()
		if sim.pos.z < 10.0:
			r.top = maxf(r.top, sim.pos.y - 1.0)
			if sim.state == SkaterSim.S.AIR:
				n += 1
			elif n > 0 and sim.pos.y < 0.5:
				break
	r.air = n * DT
	return r


## Knees lift the board over one edge; they do not carry him up a flight of stairs.
func test_knees_do_not_climb() -> void:
	var k := _flat()
	for i in 12:
		k.box("concrete", Vector3(-3, 0, -0.34 * i - 8.0), Vector3(3, 0.16 * (i + 1), -0.34 * i), false)
	var sim := await make_sim(k)
	var worst := 0.0
	for v: float in [4.0, 5.5, 7.0]:
		for z: float in [1.4, 1.8, 2.2, 2.6]:
			sim.reset(Vector3(0, 0, z + 1.2), F, v)
			var inp := SimInput.new()
			var body := 0.0
			var first := true
			for i in int(1.6 / DT):
				sim.push_rest = 99.0
				inp.pop = i > 4 and sim.pos.z > z * 0.4 + 0.3
				sim.tick(inp, DT)
				sim.events.clear()
				if sim.state == SkaterSim.S.AIR:
					# where his jump alone would have the board by now
					if first:
						body = sim.pos.y
						first = false
					worst = maxf(worst, sim.knees_dy)
				elif not first:
					break
	info["most"] = snappedf(worst, 0.001)
	check(worst < 0.22, "knees had him %.2f m higher than his jump" % worst)


## A whole turn on the flat is for who winds up for it: TURN held in the crouch, a whole jump, let go in time. A beginner's TURN with the
## pop comes three quarters round at most. (In 0.85 s everybody's did. A jump takes 0.60 s now.)
func test_a_whole_turn_is_for_who_winds_up() -> void:
	var sim := await make_sim(_flat())
	var inp := SimInput.new()
	var go := func(turn_on: float, turn_off: float, hold: float, dir: int) -> Dictionary:
		sim.reset(Vector3(0, 0, 40), F, 6.0)
		var r := {"spun": 0.0, "end": "", "q": -1, "most": 0.0, "acc": 0.0}
		var was := 0.0
		for i in int(2.4 / DT):
			var t := i * DT
			inp.clear()
			inp.pop = t > 0.05 and t < 0.05 + hold
			var on := t > 0.05 + hold + turn_on and t < 0.05 + hold + turn_off
			inp.left = on and dir < 0
			inp.right = on and dir > 0
			sim.push_rest = 99.0
			sim.tick(inp, DT)
			if sim.state == SkaterSim.S.AIR:
				r.spun = maxf(r.spun, absf(sim.spin_total))
				r.most = maxf(r.most, absf(sim.spin_v))
				r.acc = maxf(r.acc, absf(sim.spin_v - was) / DT)
				was = sim.spin_v
			for e in sim.events:
				if e.e == "land":
					r.q = e.quality
					r.end = "land"
				elif e.e == "bail":
					r.end = String(e.why)
			sim.events.clear()
			if r.end != "":
				break
		return r
	for dir: int in [-1, 1]:
		var best := 0
		for off: float in [0.40, 0.44, 0.48, 0.52]:
			var r: Dictionary = go.call(-0.25, off, 0.35, dir)
			if r.end == "land" and r.q >= 1 and r.spun >= 320.0:
				best += 1
			check(r.acc <= 9700.0 and r.most <= 665.0, "wound up, TURN let go after %.2f s: %.0f degrees a second, %.0f more every second" % [off, r.most, r.acc])
		check(best >= 2, "%d: a whole turn, wound up, landed with %d of 4 releases" % [dir, best])
		var late: Dictionary = go.call(0.0, 0.60, 0.35, dir)
		check(late.spun < 300.0, "%d: TURN pressed with the pop turned %.0f degrees" % [dir, late.spun])
		var small: Dictionary = go.call(-0.25, 0.60, 0.05, dir)
		check(small.spun < 300.0, "%d: a tap of POP, wound up, turned %.0f degrees" % [dir, small.spun])
	# half a turn is as it was: press it with the pop, let go a third of a second later
	var half: Dictionary = go.call(0.0, 0.33, 0.35, 1)
	check(half.end == "land" and half.q >= 1 and half.spun > 150.0 and half.spun < 215.0, "half a turn: %s" % [half])


## The filmer follows his body, which rises half as far as the board: the lens neither climbs with the board nor jumps when he is down.
func test_the_lens_follows_his_body() -> void:
	var sim := await make_sim(_flat())
	var cam := FilmerCam.new()
	cam.sim = sim
	holder.add_child(cam)
	sim.reset(Vector3(0, 0, 50), F, 6.0)
	cam.snap()
	var inp := SimInput.new()
	var base := 0.0
	var most := -9.0
	var look0 := 0.0
	var step := 0.0
	var was := 0.0
	var off := 0.0
	var board := 0.0
	for i in int(3.2 * 60.0):
		var t := i / 60.0
		inp.clear()
		inp.pop = t > 1.0 and t < 1.35
		sim.push_rest = 99.0
		for k in 2:
			sim.tick(inp, DT)
			sim.events.clear()
		cam.update(1.0 / 60.0, sim.pos + sim.snap_off, sim.up)
		if t < 1.30:
			base = cam.eye.y
			was = cam.eye.y
			continue
		off = maxf(off, absf(cam.legs_y - sim.legs()) if sim.state == SkaterSim.S.AIR else cam.legs_y * float(sim.since_land > 0.5))
		board = maxf(board, sim.pos.y)
		most = maxf(most, cam.eye.y - base)
		step = maxf(step, absf(cam.eye.y - was))
		was = cam.eye.y
	info["board up, lens up, most in a picture"] = [snappedf(board, 0.001), snappedf(most, 0.001), snappedf(step, 0.0001)]
	check(board > 0.80, "he jumped: %.2f m" % board)
	check(off < 0.035, "the lens knows how far the board is up under him: %.3f m wrong" % off)
	check(most < 0.5 * board, "the lens rose %.2f m for a board that rose %.2f m" % [most, board])
	check(step < 0.03, "the lens jumped %.3f m" % step)


## He comes down before his legs have let the board down again: on a bank, on the top of a ledge, on a curved wall. The lens goes on as
## it went. (His place, lowered by his legs, was under the ground then, and the line from there to the lens was cut at once: the lens
## was at his knees in one picture and behind him in the next, 14 times a minute on the real level.)
func test_the_lens_does_not_jump_when_he_comes_down_early() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	k.bank("concrete", Vector3(0, 0, 20), Vector3(0, 0, -1), 8, 1.8, 32.0, 6.0)
	k.box("concrete", Vector3(17.0, 0, 8), Vector3(23.0, 0.45, 20), true)
	k.quarter("concrete", Vector3(40, 0, 20), Vector3(0, 0, -1), 10, 2.4, 86.0, 3.0)
	var sim := await make_sim(k)
	var out := {}
	for place: Array in [["bank", 0.0], ["ledge", 20.0], ["quarter", 40.0]]:
		for before: float in [0.9, 1.3, 1.8, 2.3]:
			var cam := FilmerCam.new()
			cam.sim = sim
			holder.add_child(cam)
			sim.reset(Vector3(place[1], 0, 20.0 + 6.0 + before), F, 6.0)
			cam.snap()
			var inp := SimInput.new()
			var was := Vector3.ZERO
			var look := Vector3.ZERO
			var far := 0.0
			var turn := 0.0
			var left := -1.0
			var early := 0.0
			for i in int(2.4 * 60.0):
				var t := i / 60.0
				inp.clear()
				inp.pop = t > 0.55 and t < 1.0
				sim.push_rest = 99.0
				for n in 2:
					if sim.state == SkaterSim.S.AIR:
						early = sim.legs()
					sim.tick(inp, DT)
					sim.events.clear()
				if sim.state == SkaterSim.S.BAIL:
					break
				cam.update(1.0 / 60.0, sim.pos + sim.snap_off, sim.up)
				if t > 0.5:
					if was != Vector3.ZERO:
						far = maxf(far, cam.eye.distance_to(was))
						turn = maxf(turn, rad_to_deg(look.angle_to(-cam.global_transform.basis.z)))
					was = cam.eye
					look = -cam.global_transform.basis.z
				if sim.state == SkaterSim.S.AIR:
					left = t
			var what := "%s from %.1f m" % [place[0], before]
			out[what] = [snappedf(far, 0.001), snappedf(turn, 0.1), snappedf(early, 0.01)]
			check(left > 0.0, "%s: he jumped" % what)
			check(far < 0.25, "%s: the lens is %.2f m further on in one picture" % [what, far])
			check(turn < 8.0, "%s: the lens is turned by %.0f degrees in one picture" % [what, turn])
			cam.queue_free()
	info["lens, turn, board still up under him"] = out
	check(out.values().any(func(x: Array) -> bool: return x[2] > 0.15), "(some of them came down early)")


## Down off the edge of something high, with hardly any speed: the edge comes between him and the lens behind him. The lens comes over it as
## fast as a lens can be carried; it is not over there from one picture to the next (seen on a wandering rider: 0.98 m in one picture), and he
## is out of sight for no more than six pictures (both the first critic's numbers).
func test_the_lens_comes_over_an_edge_behind_him() -> void:
	var out := {}
	for high: float in [1.2, 1.9, 2.8]:
		for shape: String in ["block", "quarter", "bank"]:
			for c in holder.get_children():
				c.free()
			var k := TestKit.new(holder)
			k.plane("concrete", -60, -60, 60, 60)
			match shape:
				"block":
					k.box("concrete", Vector3(-12, 0, 0), Vector3(12, high, 20), false)
				"quarter":
					k.quarter("concrete", Vector3(0, 0, -high), Vector3(0, 0, 1), 24, high / (1.0 - cos(deg_to_rad(78.0))), 78.0, 20.0)
				"bank":
					k.bank("concrete", Vector3(0, 0, -high / tan(deg_to_rad(52.0))), Vector3(0, 0, 1), 24, high, 52.0, 20.0)
			var sim := await make_sim(k)
			for v: float in [0.9, 1.6, 2.6, 4.0]:
				for hop: bool in [false, true]:
					var cam := FilmerCam.new()
					cam.sim = sim
					holder.add_child(cam)
					sim.reset(Vector3(0.3, high, 1.2 + v * 0.5), F, v)
					cam.snap()
					var inp := SimInput.new()
					var was := Vector3.ZERO
					var far := 0.0
					var hid := 0
					var hid_most := 0
					var fell := false
					for i in int(3.2 * 60.0):
						inp.clear()
						inp.pop = hop and sim.pos.z < 0.55 and sim.pos.z > 0.12 and sim.state == SkaterSim.S.RIDE
						sim.push_rest = 99.0
						for n in 2:
							sim.tick(inp, DT)
							sim.events.clear()
						if sim.state == SkaterSim.S.BAIL:
							fell = true
							break
						cam.update(1.0 / 60.0, sim.pos + sim.snap_off, sim.up)
						if i > 20:
							far = maxf(far, cam.eye.distance_to(was))
							# (hidden: neither his chest nor his head nor his hips are seen)
							var seen := false
							for h: float in [0.45, 0.95, 1.35]:
								seen = seen or not sim.wq.ray(cam.eye, sim.pos + sim.up * h)
							hid = 0 if seen else hid + 1
							hid_most = maxi(hid_most, hid)
						was = cam.eye
					var what := "%s %.1f m, %.1f m/s%s" % [shape, high, v, ", popped" if hop else ""]
					out[what] = [snappedf(far, 0.01), hid_most, fell]
					check(far < 0.25, "%s: the lens is %.2f m further on in one picture" % [what, far])
					check(hid_most <= 6, "%s: he is out of sight for %d pictures" % [what, hid_most])
					cam.queue_free()
			await tree.process_frame
	info["lens step, pictures hidden, fell"] = out
