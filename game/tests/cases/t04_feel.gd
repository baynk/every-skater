extends TestCase
## One press, one result. Nollies are a gesture, late presses wait for the ground, the aim never tugs,
## and a board put on the coping stays there. Written before the code.

const F := Vector3(0, 0, -1)


func _watch(sim: SkaterSim, secs: float, script: Array = [], fps := 60) -> Dictionary:
	var r := {"events": [], "bail": "", "by": {}}
	run(sim, secs, script, fps, func(s):
		for e in s.events:
			r.events.append(e)
			if not r.by.has(e.e):
				r.by[e.e] = []
			r.by[e.e].append(e)
			if e.e == "bail": r.bail = e.why
		s.events.clear())
	return r


## Holding forward to keep rolling must not turn every ollie into a nollie.
func test_nollie_is_a_gesture() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	var sim := await make_sim(k)
	sim.reset(Vector3(0, 0, 20), F, 5.0)
	var r := _watch(sim, 2.0, [[0.0, "y", 1.0], [0.5, "pop", true], [0.8, "pop", false]])
	check(r.by.has("pop") and not r.by.pop[0].get("nose", false), "forward held the whole time gave a nollie")
	sim.reset(Vector3(0, 0, 20), F, 5.0)
	r = _watch(sim, 2.0, [[0.0, "y", 0.0], [0.4, "pop", true], [0.55, "y", 1.0], [0.8, "pop", false]])
	check(r.by.has("pop") and r.by.pop[0].get("nose", false), "forward pressed while loading gave no nollie")
	sim.reset(Vector3(0, 0, 20), F, 5.0)
	r = _watch(sim, 2.0, [[0.0, "y", 1.0], [0.35, "pop", true], [0.5, "y", 0.0], [0.6, "y", 1.0], [0.8, "pop", false]])
	check(r.by.has("pop") and r.by.pop[0].get("nose", false), "a second press of forward while loading gave no nollie")
	# and it does not stick to what comes after
	sim.reset(Vector3(0, 0, 20), F, 5.0)
	r = _watch(sim, 4.0, [[0.4, "pop", true], [0.55, "y", 1.0], [0.8, "pop", false], [1.0, "y", 0.0], [2.6, "pop", true], [2.9, "pop", false]])
	check(r.by.pop.size() == 2 and not r.by.pop[1].get("nose", false), "the ollie after a nollie was a nollie too")


## A flick at any moment of an ollie, let go at once, is answered: while there is time for it it is landed, after that the board is
## still turning when it comes down and that is a fall. (Until the first critic it waited for the ground and popped again by
## itself, so that nobody could miss a flip. "A flip begun too late lands primo.") Once it is too late it is too late for good.
func test_flick_at_any_moment_is_answered() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	var sim := await make_sim(k)
	# how long that jump is (0.85 s once, 0.60 s since jumps are as quick as tracked ones: the moments below go by it)
	sim.reset(Vector3(0, 0, 20), F, 5.0)
	var flat := _watch(sim, 2.0, [[0.4, "pop", true], [0.8, "pop", false]])
	var gone: float = flat.by.land[0].air
	info["air"] = snappedf(gone, 0.001)
	for dir in [[0.0, 0.0], [1.0, 0.0], [-1.0, -1.0], [1.0, -1.0], [0.0, -1.0], [-1.0, 1.0]]:
		var late := false
		for i in 40:
			var t: float = 0.84 + i * 0.02
			sim.reset(Vector3(0, 0, 20), F, 5.0)
			var r := _watch(sim, 2.6, [[0.4, "pop", true], [0.8, "pop", false], [t - 0.02, "x", dir[0]], [t - 0.02, "y", dir[1]], [t, "flip", true], [t + 0.05, "flip", false], [t + 0.1, "x", 0.0], [t + 0.1, "y", 0.0]])
			var when := t - 0.8
			if when > gone + 0.05:
				break
			if when > gone - 0.05:
				# wheels as good as on the ground: too late to begin anything
				check(r.bail in ["", "Board still turning"], "flick %.2f s after the pop, stick %s: %s" % [when, str(dir), r.bail])
				continue
			check(r.by.has("flip"), "flick %.2f s after the pop, stick %s did nothing" % [when, str(dir)])
			check(r.bail in ["", "Landed before the catch", "Board still turning"], "flick %.2f s after the pop, stick %s: %s" % [when, str(dir), r.bail])
			if when <= gone - 0.45:
				check(r.bail == "", "flick %.2f s after the pop, stick %s: %s" % [when, str(dir), r.bail])
			check(not late or r.bail != "", "flick %.2f s after the pop, stick %s: landed, though one before it was too late" % [when, str(dir)])
			late = late or r.bail != ""
		check(late, "stick %s: no flick is ever too late" % str(dir))


## The lean onto an edge is small and the meeting is smaller.
func test_aim_is_a_lean_not_a_pull() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.rail("steel", PackedVector3Array([Vector3(0, 0.5, 10), Vector3(0, 0.5, -12)]), 0.025)
	var sim := await make_sim(k)
	# LOCK with the pop is a jump sideways off both feet, and legs give that much (the first outside player popped beside
	# edges with LOCK held and nothing met: 1 of 2 tries missed). LOCK in the air is only a lean: that limit is as it was.
	# (since Nov 27 who does not hold the stick to it is moved no further than a hand's breadth: here he does)
	for late: Array in [[0.36, 0.60, "with the pop"], [0.54, 0.35, "in the air"]]:
		var worst_aim := 0.0
		var worst_d := 0.0
		var locks := 0
		for i in 41:
			var x := -0.8 + i * 0.04
			for deg in [-12.0, 0.0, 12.0]:
				var d := Vector3(sin(deg_to_rad(deg)), 0, -cos(deg_to_rad(deg)))
				# aim the path so that it would come down x to the side of the rail at z = 4
				var start := Vector3(x, 0, 4.0) - d * 4.0
				if start.x < 0.2 and start.x > -0.2:
					start.x = 0.2 * signf(start.x + 0.001)
				sim.reset(start + Vector3(0, 0, 0), d, 6.0)
				sim.pos.y = 0.0
				var r := _watch(sim, 1.6, [[0.0, "pop", true], [0.30, "pop", false], [minf(float(late[0]) - 0.04, 0.30) if late[0] < 0.5 else 0.50, "x", -signf(x + 0.001)], [float(late[0]), "lock", true], [0.95, "x", 0.0]])
				if r.by.has("lock"):
					locks += 1
					check(float(r.by.lock[0].moved) <= 0.12, "LOCK %s: the lock moved him %.3f m" % [late[2], r.by.lock[0].moved])
					worst_aim = maxf(worst_aim, float(r.by.lock[0].aim))
					worst_d = maxf(worst_d, float(r.by.lock[0].dist))
		info["locks " + str(late[2])] = locks
		info["worst_aim " + str(late[2])] = worst_aim
		info["worst_dist " + str(late[2])] = worst_d
		check(locks > 20, "LOCK %s: the rail was hardly met at all (%d)" % [late[2], locks])
		check(worst_aim <= float(late[1]), "LOCK %s: leaned %.2f m onto the rail (%.2f)" % [late[2], worst_aim, late[1]])
		# (the deck is 0.205 m wide, the bar 0.05: from 0.1275 m wood meets steel; with its nose, or turned across for a slide, from further)
		check(worst_d <= 0.34, "LOCK %s: joined the rail from %.3f m" % [late[2], worst_d])


## A push begun is finished: PUSH let go a moment too soon (the prover, Nov 27: the press that most often breaks a line played by the clock) is the same push. The next one is
## not made.
func test_a_push_begun_is_finished() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -120, 60, 60)
	var sim := await make_sim(k)
	for v: float in [2.0, 4.5, 5.6, 6.3]:
		var got: Array = []
		for hold: float in [9.0, 0.02, 0.10, 0.25]:
			sim.reset(Vector3(0, 0, 40), F, v)
			sim.push_rest = 0.0
			sim.foot_t = 0.0
			var inp := SimInput.new()
			inp.push = true
			var at := -1.0
			var pushes := 0
			var end := 0.0
			var later := 0
			for i in int(1.6 * 120):
				sim.tick(inp, 1.0 / 120.0)
				for e in sim.events:
					if e.e == "push":
						if at < 0.0:
							at = sim.time
							end = at + float(e.len)
						else:
							later += 1
				sim.events.clear()
				if at >= 0.0 and sim.time - at >= hold:
					inp.push = false
				if at >= 0.0 and end > 0.0 and sim.time >= end:
					pushes = 1
					got.append(snappedf(sim.vel.length(), 0.001))
					end = -1.0
			check(pushes == 1, "%.1f m/s, held %.2f s: no push" % [v, hold])
			if v > 5.0 and hold < 1.0:
				check(later == 0, "%.1f m/s, held %.2f s: %d pushes more" % [v, hold, later])
		info["%.1f m/s" % v] = got
		check(got.size() == 4 and got.all(func(x): return absf(x - got[0]) < 0.03), "%.1f m/s: held, and let go after 0.02, 0.10, 0.25 s: %s" % [v, got])


## Down from a jump he rides away from it for a moment before he pushes by himself (people about a second; "no moment to ride away before the next"); with PUSH held he does as he is told.
func test_he_rides_away_from_a_landing_first() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -40, -120, 40, 60)
	var sim := await make_sim(k)
	for held: bool in [false, true]:
		for v: float in [2.5, 3.5, 4.5]:
			sim.reset(Vector3(0, 0, 40), Vector3(0, 0, -1), v)
			sim.push_rest = 0.6
			var at := [-1.0, -1.0]
			run(sim, 3.0, [[0.05, "pop", true], [0.35, "pop", false], [0.5, "push", held]], 60, func(s):
				for e in s.events:
					if e.e == "land" and at[0] < 0.0: at[0] = e.t
					if e.e == "push" and at[0] >= 0.0 and at[1] < 0.0: at[1] = e.t
				s.events.clear())
			var gap: float = at[1] - at[0]
			info["%.1f m/s%s" % [v, ", PUSH held" if held else ""]] = snappedf(gap, 0.01)
			check(at[0] > 0.0 and at[1] > 0.0, "%.1f m/s: no landing, or no push after it" % v)
			check(gap < 0.65 if held else gap > 0.78 and gap < 1.3, "%.1f m/s%s: the next push begins %.2f s after the landing" % [v, ", PUSH held" if held else "", gap])



## Straight up a ramp with LOCK held: the board is set down on the coping and stays there until let go.
func test_stall_on_coping() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.quarter("smooth", Vector3(0, 0, -8), F, 12.0, 1.8, 84.0, 3.0)
	var sim := await make_sim(k)
	# 7.4 m/s is the fastest anyone pushes. Faster than that at the lip is an air, whatever is held: see below.
	for sp in [6.2, 6.8, 7.4]:
		for mode in ["let go", "pop"]:
			sim.reset(Vector3(0, 0, -2), F, sp)
			sim.push_rest = 9.0
			var script := [[0.0, "lock", false], [0.45, "lock", true], [3.0, "lock", false]]
			if mode == "pop":
				script = [[0.45, "lock", true], [2.7, "pop", true], [2.95, "pop", false], [3.05, "lock", false]]
			var held := [0.0]
			var inp_bal := [0.0]
			var r := {"events": [], "bail": "", "by": {}}
			var inp := SimInput.new()
			var t := 0.0
			var si := 0
			for f in int(6.0 * 120):
				t += 1.0 / 120.0
				while si < script.size() and script[si][0] <= t:
					inp.set(script[si][1], script[si][2])
					si += 1
				inp.x = clampf(-sim.bal * 2.0 - sim.bal_v, -1.0, 1.0) if sim.state == SkaterSim.S.GRIND else 0.0
				sim.tick(inp, 1.0 / 120.0)
				if sim.state == SkaterSim.S.GRIND:
					held[0] += 1.0 / 120.0
				for e in sim.events:
					if not r.by.has(e.e):
						r.by[e.e] = []
					r.by[e.e].append(e)
					if e.e == "bail": r.bail = e.why
				sim.events.clear()
			check(r.by.has("lock") and r.by.lock[0].get("stall", false), "%.1f m/s: no stall" % sp)
			check(held[0] > 1.0, "%.1f m/s: held only %.2f s" % [sp, held[0]])
			check(r.bail == "", "%.1f m/s, %s: %s" % [sp, mode, r.bail])
			check(sim.pos.z > -9.0, "%.1f m/s, %s: did not come back down the ramp (z %.2f)" % [sp, mode, sim.pos.z])
			if r.by.has("land"):
				var l: Dictionary = r.by.land[0]
				check(float(l.err) < 30.0, "%.1f m/s, %s: came back %.0f degrees off" % [sp, mode, float(l.err)])


## Too fast for the coping: LOCK held is an air that comes home, not a dead stop and not a fall.
func test_fast_at_the_lip_is_an_air() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.quarter("smooth", Vector3(0, 0, -8), F, 12.0, 1.8, 84.0, 3.0)
	var sim := await make_sim(k)
	for sp in [8.6, 9.6]:
		sim.reset(Vector3(0, 0, -2), F, sp)
		sim.push_rest = 9.0
		var r := _watch(sim, 4.0, [[0.3, "lock", true], [1.2, "lock", false]])
		check(not r.by.has("lock") or not r.by.lock[0].get("stall", false), "%.1f m/s: stopped dead on the coping" % sp)
		check(r.bail == "", "%.1f m/s: %s" % [sp, r.bail])
		check(r.by.has("air"), "%.1f m/s: no air" % sp)


## A trick asked for in the middle of a push waits for the foot and no longer. The body answers at once.
func test_tricks_wait_for_the_foot() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -200, -200, 200, 200)
	var sim := await make_sim(k)
	var inp := SimInput.new()
	for at in [0.06, 0.15, 0.25, 0.4, 0.55, 0.7, 0.8]:
		for what in ["flip", "pop", "lock"]:
			sim.reset(Vector3(0, 0, 20), F, 3.5)
			inp.clear()
			var pushing := 0.0
			for i in 400:
				sim.tick(inp, 1.0 / 120.0)
				sim.events.clear()
				if sim.push_t >= at:
					break
			check(sim.push_t >= at, "never pushed")
			var answer := -1.0
			var done := -1.0
			var foot := 9.0
			for i in 90:
				inp.set(what, i < 6 or what == "lock")
				sim.tick(inp, 1.0 / 120.0)
				for e in sim.events:
					if answer < 0.0 and e.e in ["pop_start", "load", "manual"]:
						answer = i / 120.0
					if done < 0.0 and e.e in ["pop", "manual"]:
						done = i / 120.0
						foot = sim.foot_t
				if answer < 0.0 and sim.push_t < 0.0 and sim.foot_t >= 0.0:
					answer = i / 120.0
				sim.events.clear()
			check(answer >= 0.0 and answer <= 2.0 / 60.0, "%s %.2f s into a push: the body answered after %.3f s" % [what, at, answer])
			check(done >= 0.0 and done <= 0.30, "%s %.2f s into a push happened after %.3f s" % [what, at, done])
			check(foot <= 0.026, "%s %.2f s into a push: the foot was still %.2f s away" % [what, at, foot])
	# with the foot already on the board nothing is slower than before
	sim.reset(Vector3(0, 0, 20), F, 6.5)
	var r := _watch(sim, 1.0, [[0.3, "flip", true], [0.35, "flip", false]])
	check(r.by.has("pop") and r.by.pop[0].t - 0.3 < 0.06, "a flick with both feet on was late")


## A pop asked for on touchdown waits until the legs have taken the landing, a tenth of a second at the most.
## One asked for later is at once, as ever, and a small drop asks for hardly any wait.
func test_legs_take_the_landing_first() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	var sim := await make_sim(k)
	sim.reset(Vector3(0, 0, 20), F, 5.0)
	var base := _watch(sim, 2.6, [[0.4, "pop", true], [0.85, "pop", false]])
	var t0: float = base.by.land[0].t
	var by := {}
	for late: float in [-0.08, -0.02, 0.0, 0.01, 0.025, 0.05, 0.10, 0.20, 0.40]:
		sim.reset(Vector3(0, 0, 20), F, 5.0)
		var r := _watch(sim, 2.6, [[0.4, "pop", true], [0.85, "pop", false], [1.2, "pop", true], [t0 + late, "pop", false]])
		check(r.by.has("pop") and r.by.pop.size() == 2, "let go %.3f s after touchdown: no second pop" % late)
		if not r.by.has("pop") or r.by.pop.size() < 2:
			continue
		var wait: float = r.by.pop[1].t - t0
		by[late] = wait
		check(wait >= 0.06, "let go %.3f s after touchdown: in the air again after %.3f s" % [late, wait])
		check(wait - maxf(late, 0.0) <= 0.11, "let go %.3f s after touchdown: %.3f s to the pop" % [late, wait - maxf(late, 0.0)])
		if late >= 0.10:
			check(wait - late <= 0.035, "let go %.3f s after touchdown: %.3f s to the pop" % [late, wait - late])
		check(r.bail == "", "let go %.3f s after touchdown: %s" % [late, r.bail])
	info["wait"] = by
	# a flick from the ground is the same
	for late: float in [0.0, 0.02, 0.05]:
		sim.reset(Vector3(0, 0, 20), F, 5.0)
		var r := _watch(sim, 2.6, [[0.4, "pop", true], [0.85, "pop", false], [t0 + late, "flip", true], [t0 + late + 0.05, "flip", false]])
		var wait: float = r.by.pop[1].t - t0
		check(wait >= 0.06 and wait - late <= 0.11, "flick %.3f s after touchdown: in the air after %.3f s" % [late, wait])
